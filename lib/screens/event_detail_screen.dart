import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:math' show max;
import '../utils/load_error.dart';
import '../widgets/ui/app_empty_state.dart';
import '../widgets/checkout_actions.dart';
import '../theme.dart';
import '../widgets/ui/app_sheet.dart';
import '../widgets/chigzo_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../utils/cancellation_terms.dart';
import '../utils/external_links.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../config.dart';
import '../supabase_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/pending_payments.dart';
import '../services/razorpay_web.dart';
import '../widgets/community_photo_grid.dart';
import '../widgets/dotted_divider.dart';
import '../widgets/events/rescheduled_banner.dart';
import '../widgets/event_discussion.dart';
import '../widgets/lifecycle_ticker.dart';
import '../widgets/media/hero_video.dart';
import '../widgets/media/media_collection_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/wishlist_provider.dart';
import '../providers/activity_provider.dart';
import '../models/models.dart';
import '../utils.dart';
import '../legal_content.dart';
import '../widgets/ui/app_card.dart';
import '../widgets/ui/app_chip.dart';
import '../widgets/ui/heart_button.dart';
import '../widgets/ui/page_header.dart';
import '../widgets/ui/status_pill.dart';
import '../widgets/ui/app_icons.dart';
import '../widgets/ui/app_skeleton.dart';
import '../widgets/ui/motion.dart';

class EventDetailScreen extends StatefulWidget {
  final String id;
  const EventDetailScreen({super.key, required this.id});

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen>
    with LifecycleTickerMixin<EventDetailScreen>, WidgetsBindingObserver {
  Map<String, dynamic>? _event;
  List<Map<String, dynamic>> _media = [];
  final GlobalKey _posterKey = GlobalKey();
  bool _loading = true;

  /// The two rates checkout charges, as the website shows them; null if unknown.
  Map<String, dynamic>? _feeRates;
  String? _error;
  bool _isRegistered = false;
  String? _registrationStatus;
  String? _registrationId;
  CancellationTerms? _cancellationTerms;
  bool _checkingRegistration = true;
  bool _registering = false;
  bool _processingPayment = false;
  bool _pollActive = false;
  bool _paidButUnconfirmed = false;
  bool _refundInFlight = false;
  // An unpaid checkout whose seat is still held: the customer may go back to it.
  DateTime? _heldUntil;
  Timer? _refundPollTimer;
  int _refundPollTicks = 0;
  bool _discussionEnabled = false;
  bool _discussionRestricted = false;
  bool _isAdmin = false;
  bool _heroVideoFailed = false;
  bool _heroMuted = true;
  String? _heroVideoUrl;
  final PageController _heroPageController = PageController();
  int _heroPage = 0;
  String _selectedSection = 'discussion';
  int _descTabIndex = 0;
  Razorpay? _razorpay;
  RealtimeChannel? _eventChannel;
  RealtimeChannel? _regChannel;
  Timer? _realtimeDebounce;
  Timer? _paymentSafetyTimer;
  bool _paymentAttemptActive = false;
  bool _paymentResolving = false;
  bool _paymentAppLeft = false;
  bool _paymentConfirmedNotified = false;
  // The app was stopped during this event's payment and now asks the server.
  bool _recoveringPayment = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) {
      _razorpay = Razorpay();
      _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
      _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
      _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    }
    _load();
    startLifecycleTick();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _eventChannel?.unsubscribe();
    _regChannel?.unsubscribe();
    _realtimeDebounce?.cancel();
    _refundPollTimer?.cancel();
    _paymentSafetyTimer?.cancel();
    _heroPageController.dispose();
    if (!kIsWeb) _razorpay?.clear();
    if (_paymentAttemptActive) PendingPayments.checkoutOpen = false;
    super.dispose();
  }

  // 60s tick: the action button flips Pay/Register -> Live -> Event Closed as
  // start/end dates pass, without any refresh.
  @override
  void onLifecycleTick() {
    if (!mounted) return;
    setState(() {});
  }

  // A UPI/bank app is opened in front of chigzo during checkout. When the
  // customer comes back, the SDK callback may be delayed or lost entirely —
  // re-check the payment with the server instead of trusting the last local
  // state. Only acts when we actually left the app for a payment.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_paymentAttemptActive) {
      _paymentAppLeft = false;
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _paymentAppLeft = true;
      return;
    }
    if (state != AppLifecycleState.resumed || !_paymentAppLeft) return;
    _paymentAppLeft = false;
    if (!mounted || _pollActive || _paymentResolving) return;
    unawaited(_resolveAfterCheckout(cancelled: false, attempts: 2));
  }

  void _subscribeRealtime() {
    _eventChannel = supabase
        .channel('event-detail-${widget.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'events',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.id,
          ),
          callback: (payload) {
            final newRow = payload.newRecord;
            if (!mounted || _event == null) return;
            setState(() {
              _event = Map<String, dynamic>.from(_event!)
                ..addAll(Map<String, dynamic>.from(newRow));
            });
          },
        )
        .subscribe();

    final session = supabase.auth.currentSession;
    if (session == null) return;
    _regChannel = supabase
        .channel('event-detail-reg-${session.user.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'registrations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: session.user.id,
          ),
          callback: (payload) {
            final row = Map<String, dynamic>.from(payload.newRecord);
            if (row['event_id'] != widget.id) return;
            _realtimeDebounce?.cancel();
            _realtimeDebounce = Timer(const Duration(milliseconds: 500), () {
              if (mounted) _load();
            });
          },
        )
        .subscribe();
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    if (kDebugMode) debugPrint('Razorpay payment success');
    if (!mounted) return;
    setState(() => _processingPayment = true);
    _pollRegistrationStatus();
  }

  // Returns the message plus whether it is a *hard* failure. Only a definitive
  // failed payment is a hard failure; success/pending/refund/unknown states are
  // informational, so the caller must not paint them red (a slow network used
  // to make a successful payment look like an error).
  Future<(String, bool)> _getPaymentFailureMessage(
    String? registrationId,
  ) async {
    try {
      final session = supabase.auth.currentSession;
      if (session == null) return ('Payment failed. Try again.', true);
      String? regId = registrationId;
      if (regId == null) {
        final reg = await supabase
            .from('registrations')
            .select('id')
            .eq('event_id', widget.id)
            .eq('user_id', session.user.id)
            .maybeSingle();
        regId = reg?['id'] as String?;
      }
      if (regId == null) return ('Payment failed. Try again.', true);
      final payment = await supabase
          .from('payments')
          .select('status, failure_reason, refund_status')
          .eq('registration_id', regId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      final status = payment?['status'] as String?;
      final failureReason = payment?['failure_reason'] as String?;
      final refundStatus = payment?['refund_status'] as String?;
      return (
        paymentStatusMessage(
          status: status,
          failureReason: failureReason,
          refundStatus: refundStatus,
        ),
        isPaymentHardFailure(
          status: status,
          failureReason: failureReason,
          refundStatus: refundStatus,
        ),
      );
    } catch (_) {}
    // The lookup itself failed (network/timeout) — we do not know the outcome,
    // so report a neutral "still confirming" state instead of a red failure.
    return (
      'We could not confirm your payment yet. If money was debited, your booking will confirm automatically — check Your tickets in a few minutes.',
      false,
    );
  }

  // An SDK error after checkout is not proof that the payment failed: UPI
  // redirects can produce a spurious error even after the money was captured.
  // Always let the server (which checks Razorpay directly) decide.
  void _handlePaymentError(PaymentFailureResponse response) {
    if (kDebugMode) debugPrint('Razorpay error code=${response.code}');
    if (!mounted) return;
    final cancelled = response.code == Razorpay.PAYMENT_CANCELLED;
    unawaited(_resolveAfterCheckout(cancelled: cancelled));
  }

  void _clearPaymentAttempt() {
    PendingPayments.checkoutOpen = false;
    _paymentAttemptActive = false;
    _paymentAppLeft = false;
    _paymentSafetyTimer?.cancel();
    _paymentSafetyTimer = null;
  }

  void _notifyPaymentConfirmed() {
    if (_paymentConfirmedNotified || !mounted) return;
    _paymentConfirmedNotified = true;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Registration confirmed!'),
        backgroundColor: CluvoTheme.success,
      ),
    );
  }

  // Single recovery path for every "checkout finished but the result is
  // unclear" case: the SDK error callback, return from the UPI app, and the
  // safety timeout. Never shows failure until the server says so.
  Future<void> _resolveAfterCheckout({
    required bool cancelled,
    int attempts = 3,
  }) async {
    if (_paymentResolving || !_paymentAttemptActive) return;
    _paymentResolving = true;
    _pollActive = false;
    _paymentSafetyTimer?.cancel();
    _paymentSafetyTimer = null;
    if (mounted) {
      setState(() => _processingPayment = true);
    }

    var confirmed = false;
    String? state;
    try {
      if (cancelled) {
        // cleanup-booking asks Razorpay before cancelling, so a captured
        // payment is reconciled instead of dropped.
        confirmed = await _cleanupPendingBooking();
      }
      if (!confirmed) {
        for (var i = 0; i < attempts; i++) {
          if (!mounted || !_paymentAttemptActive) break;
          state = await _verifyPayment();
          if (!mounted) break;
          if (state == 'confirmed' || _isRegistered) {
            confirmed = true;
            break;
          }
          if (state == 'paid_needs_repair' ||
              state == 'needs_repair' ||
              state == 'refunded') {
            break;
          }
          // Nobody paid: let the customer continue or start again.
          if (_recoveringPayment &&
              (state == 'none' || (i >= 2 && _heldUntil != null))) {
            break;
          }
          if (i < attempts - 1) {
            await Future.delayed(const Duration(seconds: 2));
          }
        }
      }
    } catch (_) {
      // Best effort — the server reconcile job is the final backstop.
    }

    _paymentResolving = false;
    // Without a final answer the note stays, so the next start asks again.
    if (confirmed ||
        state == 'refunded' ||
        state == 'none' ||
        (cancelled && state == 'awaiting')) {
      await PendingPayments.clear(widget.id);
    }
    if (!mounted) return;

    if (confirmed) {
      _clearPaymentAttempt();
      setState(() {
        _isRegistered = true;
        _registrationStatus = 'confirmed';
        _processingPayment = false;
        _registering = false;
        _paidButUnconfirmed = false;
      });
      _notifyPaymentConfirmed();
      return;
    }

    _clearPaymentAttempt();
    setState(() {
      _processingPayment = false;
      _registering = false;
    });

    // Money captured but the booking could not be finalised yet: the server
    // repairs it, so never imply that the customer should pay again.
    if (_paidButUnconfirmed) return;

    if (cancelled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payment cancelled. You can try again.'),
          backgroundColor: CluvoTheme.warning,
        ),
      );
      return;
    }

    if (_recoveringPayment && _heldUntil != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payment not completed. You can continue it here.'),
          backgroundColor: CluvoTheme.warning,
        ),
      );
      return;
    }

    final (msg, isFailure) = await _getPaymentFailureMessage(_registrationId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isFailure ? CluvoTheme.error : CluvoTheme.warning,
      ),
    );
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    if (kDebugMode) debugPrint('Razorpay external wallet used');
    if (!mounted) return;
    setState(() => _processingPayment = true);
    _pollRegistrationStatus();
  }

  Future<void> _pollRegistrationStatus() async {
    _pollActive = true;
    for (var i = 0; i < 30; i++) {
      if (!_pollActive) return;
      await Future.delayed(const Duration(seconds: 2));
      try {
        final session = supabase.auth.currentSession;
        if (session == null) continue;
        final res = await supabase
            .from('registrations')
            .select('id, status')
            .eq('event_id', widget.id)
            .eq('user_id', session.user.id)
            .maybeSingle();
        if (res != null && res['status'] == 'confirmed') {
          _pollActive = false;
          unawaited(PendingPayments.clear(widget.id));
          _clearPaymentAttempt();
          setState(() {
            _isRegistered = true;
            _registrationId = res['id'] as String?;
            _processingPayment = false;
            _registering = false;
          });
          _notifyPaymentConfirmed();
          return;
        }
        if (res != null && res['status'] == 'cancelled') {
          _pollActive = false;
          unawaited(PendingPayments.clear(widget.id));
          _clearPaymentAttempt();
          setState(() => _processingPayment = false);
          if (mounted) {
            final (msg, isFailure) = await _getPaymentFailureMessage(
              res['id'] as String?,
            );
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(msg),
                backgroundColor: isFailure
                    ? CluvoTheme.error
                    : CluvoTheme.warning,
              ),
            );
          }
          return;
        }
      } catch (_) {
        // Retry on next iteration
      }
    }
    _pollActive = false;
    if (!mounted) return;
    if (_isRegistered) {
      _clearPaymentAttempt();
      setState(() => _processingPayment = false);
      _notifyPaymentConfirmed();
      return;
    }
    // Poll exhausted without a confirmed registration — resolve with the
    // server (it checks Razorpay directly, so a lost payment.captured webhook
    // can still be resolved here instead of leaving the user stuck).
    await _resolveAfterCheckout(cancelled: false, attempts: 2);
  }

  // Server-side verification: resolves a payment whose status transition may
  // have been lost (webhook miss). Confirms against Razorpay directly. It only
  // confirms — refunds stay server-side. Never throws; state is best-effort.
  // Also surfaces the refund state after a cancellation: while the refund is
  // in flight the Pay button stays hidden and a 10s poll unlocks rebooking
  // the moment the server says the refund settled.
  Future<String?> _verifyPayment() async {
    try {
      final session = supabase.auth.currentSession;
      if (session == null) return null;
      final res = await supabase.functions
          .invoke('verify-payment', body: {'event_id': widget.id})
          .timeout(const Duration(seconds: 15));
      if (!mounted) return null;
      final state = res.data['state'] as String?;
      final rebookable = res.data['rebookable'] as bool?;
      setState(() {
        _heldUntil = res.data['can_continue'] == true
            ? DateTime.tryParse('${res.data['expires_at']}')?.toLocal()
            : null;
      });
      if (state == 'confirmed') {
        setState(() {
          _isRegistered = true;
          _registrationStatus = 'confirmed';
          _processingPayment = false;
          _registering = false;
          _refundInFlight = false;
        });
        _refundPollTimer?.cancel();
      } else if (state == 'paid_needs_repair' || state == 'needs_repair') {
        // Money was captured but the booking row is unconfirmed — a legacy
        // stuck row. Never show Pay for it again; the server repairs it.
        setState(() {
          _paidButUnconfirmed = true;
          _processingPayment = false;
          _registering = false;
        });
      } else if (state == 'refunded') {
        // The previous payment was refunded (or is refunding). Never show a
        // Pay action for a refunded row; unlock rebooking only when the
        // server says the refund is no longer in flight.
        setState(() {
          _processingPayment = false;
          _registering = false;
          _refundInFlight = rebookable == false;
        });
        if (rebookable == false) {
          _startRefundPoll();
        } else {
          _refundPollTimer?.cancel();
        }
      }
      return state;
    } catch (_) {
      // Best-effort — the poll/reload will retry.
      return null;
    }
  }

  // Poll verify-payment every 10s while a refund is in flight so the rebook
  // action unlocks (and the customer is told) as soon as the refund settles —
  // no manual refresh needed. Stops after 30 minutes.
  void _startRefundPoll() {
    if (_refundPollTimer != null) return;
    _refundPollTicks = 0;
    _refundPollTimer = Timer.periodic(const Duration(seconds: 10), (
      timer,
    ) async {
      if (!mounted || !_refundInFlight || _refundPollTicks >= 180) {
        timer.cancel();
        _refundPollTimer = null;
        return;
      }
      _refundPollTicks++;
      await _verifyPayment();
      if (mounted && !_refundInFlight) {
        timer.cancel();
        _refundPollTimer = null;
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Your refund is complete — you can rebook now.'),
              backgroundColor: CluvoTheme.success,
            ),
          );
        }
      }
    });
  }

  Future<void> _openTicket() async {
    var id = _registrationId;
    if (id == null) {
      final session = supabase.auth.currentSession;
      if (session == null) return;
      try {
        final res = await supabase
            .from('registrations')
            .select('id')
            .eq('event_id', widget.id)
            .eq('user_id', session.user.id)
            .maybeSingle();
        id = res?['id'] as String?;
        if (id != null && mounted) setState(() => _registrationId = id);
      } catch (_) {
        return;
      }
    }
    if (id == null || !mounted) return;
    context.push('/ticket/$id');
  }

  // Read, never counted here: the live update may already include this booking,
  // and counting it again showed "61 of 60 tickets left".
  Future<void> _refreshBookedCount() async {
    try {
      final row = await supabase
          .from('events')
          .select('booked_count')
          .eq('id', widget.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 15));
      if (!mounted || row == null || _event == null) return;
      setState(() => _event!['booked_count'] = row['booked_count']);
    } catch (_) {
      // The live update or the next load corrects it.
    }
  }

  Future<void> _load() async {
    try {
      final session = supabase.auth.currentSession;
      final eventFuture = supabase
          .from('events')
          .select(
            '*, communities!inner(name, community_avatar_url, commission_percent)',
          )
          .eq('id', widget.id)
          .eq('communities.is_hidden', false)
          .inFilter('status', [
            'published',
            'completed',
            'cancelling',
            'cancelled',
          ])
          .single();
      final mediaFuture = supabase
          .from('media')
          .select('*')
          .eq('mediable_type', 'event')
          .eq('mediable_id', widget.id)
          .order('sort_order');

      final feeRatesFuture = _fetchFeeRates();

      bool registered = false;
      bool isAdmin = false;
      if (session != null) {
        final results = await Future.wait([
          eventFuture,
          mediaFuture,
          supabase
              .from('registrations')
              .select('id, status')
              .eq('event_id', widget.id)
              .eq('user_id', session.user.id)
              .maybeSingle(),
        ]).timeout(const Duration(seconds: 30));
        if (!mounted) return;
        final regData = results[2] as Map<String, dynamic>?;
        registered = ['confirmed', 'attended'].contains(regData?['status']);
        _registrationStatus = regData?['status'] as String?;
        _registrationId = regData?['id'] as String?;
        final event = results[0] as Map<String, dynamic>?;
        if (event != null) {
          getParsedDate(event, 'start_date');
          getParsedDate(event, 'end_date');
          final communityId = event['community_id'] as String?;
          if (communityId != null) {
            // Staff permissions live in one place on the server.
            isAdmin =
                await supabase.rpc(
                  'has_event_permission',
                  params: {
                    'p_event_id': widget.id,
                    'p_permission': 'discussions.moderate',
                  },
                ) ==
                true;
          }
        }
        final feeRates = await feeRatesFuture;
        if (!mounted) return;
        setState(() {
          _event = event;
          _feeRates = feeRates;
          _media = (results[1] as List).cast<Map<String, dynamic>>();
          _isRegistered = registered;
          _registrationStatus = _registrationStatus;
          _isAdmin = isAdmin;
          _paidButUnconfirmed = false;
          _discussionEnabled = (event?['discussion_enabled'] as bool?) ?? false;
          _discussionRestricted =
              (event?['discussion_restricted'] as bool?) ?? false;
          _loading = false;
          _checkingRegistration = false;
        });
        unawaited(_loadCancellationTerms());
        final interrupted = await PendingPayments.interrupted(session.user.id);
        if (!mounted) return;
        if (interrupted.contains(widget.id)) {
          unawaited(_recoverPayment());
          return;
        }
        if (registered) unawaited(PendingPayments.clear(widget.id));
        if (regData != null && regData['status'] == 'pending') {
          _verifyPayment();
        }
        if (regData != null &&
            (regData['status'] == 'cancelled' ||
                regData['status'] == 'expired')) {
          // Surface an in-flight refund (and start the unlock-poll) instead
          // of showing an apparently active Pay action.
          _verifyPayment();
        }
      } else {
        final results = await Future.wait([
          eventFuture,
          mediaFuture,
        ]).timeout(const Duration(seconds: 30));
        if (!mounted) return;
        final event = results[0] as Map<String, dynamic>?;
        if (event != null) {
          getParsedDate(event, 'start_date');
          getParsedDate(event, 'end_date');
        }
        final feeRates = await feeRatesFuture;
        if (!mounted) return;
        setState(() {
          _event = event;
          _feeRates = feeRates;
          _media = (results[1] as List).cast<Map<String, dynamic>>();
          _loading = false;
          _checkingRegistration = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = isMissing(e) ? null : loadErrorText(e);
        _loading = false;
        _checkingRegistration = false;
      });
    }
  }

  /// Finds out what happened to a payment that was cut off when the app was
  /// stopped, then shows the ticket or the way to continue.
  Future<void> _recoverPayment() async {
    if (_recoveringPayment) return;
    setState(() => _recoveringPayment = true);
    if (_isRegistered) {
      await PendingPayments.clear(widget.id);
      _notifyPaymentConfirmed();
    } else {
      _paymentAttemptActive = true;
      await _resolveAfterCheckout(cancelled: false, attempts: 10);
    }
    if (!mounted) return;
    setState(() => _recoveringPayment = false);
    if (_isRegistered) {
      await _openTicket();
    } else if (!(await PendingPayments.interrupted(
      supabase.auth.currentUser?.id,
    )).contains(widget.id)) {
      // Closed without a payment: show the page as it is now.
      unawaited(_load());
    }
  }

  /// Never stops the page from loading: without it the price falls back to the
  /// community's own rate.
  Future<Map<String, dynamic>?> _fetchFeeRates() async {
    try {
      return await supabase
          .rpc('event_fee_rates', params: {'p_event_id': widget.id})
          .maybeSingle()
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      return null;
    }
  }

  // Returns true when Razorpay says the payment actually landed and the
  // server confirmed the booking (cleanup-booking refuses to cancel a paid
  // order). A genuine cancellation returns false.
  Future<bool> _cleanupPendingBooking() async {
    var confirmed = false;
    try {
      final res = await supabase.functions
          .invoke('cleanup-booking', body: {'event_id': widget.id})
          .timeout(const Duration(seconds: 15));
      final data = res.data;
      if (data is Map) {
        if (data['reconciled'] == true || data['reason'] == 'confirmed') {
          confirmed = true;
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Cleanup booking failed: $e');
    }
    if (!confirmed && mounted) {
      setState(() {
        _registrationStatus = null;
      });
    }
    return confirmed;
  }

  Future<void> _payForEvent() async {
    if (_registering || _processingPayment) return;
    _paymentConfirmedNotified = false;
    setState(() => _registering = true);
    try {
      final session = supabase.auth.currentSession;
      if (session == null) {
        setState(() => _registering = false);
        return;
      }

      if (AppConfig.razorpayKeyId.isEmpty) {
        _showError('Payment is not configured. Please contact support.');
        setState(() => _registering = false);
        return;
      }

      // Payment review — server-priced breakdown, optional coupon and policy.
      // Previewing/applying a coupon never reserves usage. No order exists
      // until the attendee confirms.
      final ticketPaise = ((_event?['price'] as num?) ?? 0).toInt();
      final sheetResult = await showAppSheet<Map<String, dynamic>>(
        context: context,
        backgroundColor: context.cluvoBackground,
        builder: (ctx) => CheckoutSheet(
          ticketPaise: ticketPaise,
          platformFeePaise: _feeAmountPaise(ticketPaise),
          event: _event,
        ),
      );
      if (!mounted) return;
      if (sheetResult == null || sheetResult['acknowledged'] != true) {
        setState(() => _registering = false);
        return;
      }
      final appliedCoupon = sheetResult['coupon_code'] as String?;
      final reviewedTotal = (sheetResult['total'] as num?)?.toInt();

      // Create booking + payment order in a single call. The server recomputes
      // every amount from DB state; client values are never trusted.
      final paymentRes = await supabase.functions
          .invoke(
            'create-payment',
            body: {
              'event_id': widget.id,
              'coupon_code': ?appliedCoupon,
              'policy_acknowledged': true,
              'policy_version': transactionPolicyVersion,
              'source': 'mobile',
            },
          )
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;

      // Path C: the server discovered the money already landed (webhook was
      // lost) and confirmed the booking — no checkout step needed.
      final existsResponse = paymentRes.data['exists'] == true;
      final serverPaymentStatus = paymentRes.data['payment_status'] as String?;
      if (existsResponse && serverPaymentStatus == 'confirmed') {
        setState(() {
          _isRegistered = true;
          _registrationStatus = 'confirmed';
          _registering = false;
        });
        _notifyPaymentConfirmed();
        return;
      }

      final errorCode = paymentRes.data['code'] as String?;
      if (errorCode == 'already_paid' || errorCode == 'refund_in_progress') {
        // Payment already captured — the Pay button must never re-surface.
        // Resolve with the server and mirror its real state.
        setState(() => _registering = false);
        await _verifyPayment();
        return;
      }
      if (errorCode == 'capacity_held') {
        setState(() => _registering = false);
        _showError(
          'All available tickets are currently held in checkout. Please try again in a few minutes.',
        );
        return;
      }
      if (errorCode == 'high_demand_try_again') {
        setState(() => _registering = false);
        _showError('High booking demand — please try again in a moment.');
        return;
      }

      final registrationId = paymentRes.data['registration_id'] as String?;
      final orderId = paymentRes.data['razorpay_order_id'] as String?;
      final amount = paymentRes.data['amount'] as int?;
      if (registrationId == null || orderId == null || amount == null) {
        _showError(
          paymentRes.data['error'] as String? ?? 'Failed to create payment.',
        );
        setState(() => _registering = false);
        return;
      }
      final serverDiscount =
          (paymentRes.data['discount_amount'] as num?)?.toInt() ?? 0;
      final reviewedDiscount = (sheetResult['discount'] as num?)?.toInt() ?? 0;
      if (reviewedTotal != null &&
          (amount != reviewedTotal || serverDiscount != reviewedDiscount)) {
        _showError(
          'The price was updated. Please review the new total and confirm again.',
        );
        setState(() => _registering = false);
        return;
      }
      _registrationId = registrationId;
      final expiresAt = DateTime.tryParse(
        paymentRes.data['expires_at'] as String? ?? '',
      );

      // Open Razorpay Checkout
      final userEmail = session.user.email ?? '';
      final userPhone = session.user.phone ?? '';

      setState(() {
        _registering = false;
        _processingPayment = true;
        _paymentAttemptActive = true;
      });
      _paymentResolving = false;
      _paymentAppLeft = false;

      final options = {
        'key': AppConfig.razorpayKeyId,
        'amount': amount,
        'currency': 'INR',
        'order_id': orderId,
        'name': 'chigzo',
        'description': _event?['title'] ?? 'Event Registration',
        'prefill': {'contact': userPhone, 'email': userEmail},
        'theme': {'color': '#111111'},
        // The seat is held until expires_at; no payment may start after it.
        if (expiresAt != null)
          'timeout': max(1, expiresAt.difference(DateTime.now()).inSeconds),
      };

      // Safety timer: if checkout never calls back (lost callback after a UPI
      // redirect), ask the server what really happened instead of leaving the
      // Pay button stuck on "Processing…" forever.
      _paymentSafetyTimer?.cancel();
      _paymentSafetyTimer = Timer(const Duration(seconds: 90), () {
        if (!mounted || !_paymentAttemptActive || _pollActive) return;
        unawaited(_resolveAfterCheckout(cancelled: false, attempts: 2));
      });

      if (kIsWeb) {
        await openRazorpayCheckoutWeb(
          options: options,
          onSuccess: _handlePaymentSuccess,
          onError: _handlePaymentError,
        );
      } else {
        await PendingPayments.save(widget.id, session.user.id);
        if (!mounted) return;
        PendingPayments.checkoutOpen = true;
        _razorpay?.open(options);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Payment flow error: $e');
      if (!mounted) return;
      _clearPaymentAttempt();
      // The server refuses re-quotes with 409 + a machine-readable code
      // (already_paid / refund_in_progress). Never leave the customer stuck
      // on a Pay button that can only fail — resolve the real state and say
      // what is happening.
      final code = _functionErrorCode(e);
      if (code == 'already_paid' || code == 'refund_in_progress') {
        setState(() {
          _registering = false;
          _processingPayment = false;
        });
        await _verifyPayment();
        _showError(
          code == 'already_paid'
              ? 'You have already paid for this event.'
              : 'A refund for your previous booking is being processed. Rebooking unlocks automatically once it completes.',
        );
        return;
      }
      _showError(_functionErrorMessage(e, _noAnswerMessage));
      // Checkout may have been opened on the server: offer to continue it.
      unawaited(_load());
      setState(() {
        _registering = false;
        _processingPayment = false;
      });
    }
  }

  Future<void> _register() async {
    if (_registering) return;
    setState(() => _registering = true);
    try {
      final session = supabase.auth.currentSession;
      if (session == null) {
        setState(() => _registering = false);
        return;
      }
      final res = await supabase.functions
          .invoke('register-for-event', body: {'event_id': widget.id})
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      if (res.data != null && res.data["success"] == true) {
        setState(() {
          _isRegistered = true;
          _registrationStatus = 'confirmed';
        });
        unawaited(_refreshBookedCount());
      } else {
        _showError(res.data['error'] ?? 'Registration failed.');
      }
    } catch (e) {
      if (!mounted) return;
      _showError(_functionErrorMessage(e, _noAnswerMessage));
      // It may have gone through all the same: show the real state.
      unawaited(_load());
    }
    if (mounted) setState(() => _registering = false);
  }

  bool get _rescheduled => _cancellationTerms?.rescheduled == true;

  bool _cancellationClosed() {
    final e = _event;
    if (e == null) return false;
    return cancellationIsClosed(
      _cancellationTerms,
      getParsedDate(e, 'start_date'),
      DateTime.now(),
    );
  }

  // Until when this booking may be cancelled is the server's decision.
  Future<void> _loadCancellationTerms() async {
    CancellationTerms? terms;
    if (_isRegistered) {
      try {
        terms = CancellationTerms.parse(
          await supabase
              .rpc('my_cancellation_terms', params: {'p_event_id': widget.id})
              .timeout(const Duration(seconds: 15)),
        );
      } catch (_) {
        terms = null; // the ordinary 24 hours, and the server still decides
      }
    }
    if (mounted) setState(() => _cancellationTerms = terms);
  }

  Future<void> _cancelRegistration() async {
    if (_registering) return;
    // The booking may be newer than the last answer (just booked, just rescheduled).
    await _loadCancellationTerms();
    if (!mounted) return;
    if (_cancellationClosed()) {
      _showError(
        _rescheduled
            ? 'This event has started, so the ticket can no longer be refunded.'
            : 'Cancellations close 24 hours before the event starts.',
      );
      return;
    }

    final reg = supabase.auth.currentUser != null
        ? await supabase
              .from('registrations')
              .select('payments(amount, platform_fee, refund_status)')
              .eq('event_id', widget.id)
              .eq('user_id', supabase.auth.currentUser!.id)
              .eq('status', 'confirmed')
              .maybeSingle()
              .catchError((_) => null)
        : null;
    final payRaw = reg?['payments'];
    Map<String, dynamic>? payment;
    if (payRaw is Map<String, dynamic>) {
      payment = payRaw;
    } else if (payRaw is List && payRaw.isNotEmpty) {
      payment = payRaw.first as Map<String, dynamic>?;
    }
    final paid = (payment?['amount'] as num?)?.toInt() ?? 0;
    // Self-cancel refunds the ticket; the fee (persisted at order creation)
    // stays with the platform.
    final feeKept = paid > 0
        ? ((payment?['platform_fee'] as num?)?.toInt() ?? 0)
        : 0;
    final expectedRefund = paid > 0 ? (paid - feeKept).clamp(0, paid) : 0;

    final confirmed = !mounted
        ? null
        : await showDialog<bool>(
            context: context,
            animationStyle: Motion.overlay(context),
            builder: (ctx) => CancelRegistrationDialog(
              rescheduled: _rescheduled,
              paid: paid,
              feeKept: feeKept,
              expectedRefund: expectedRefund,
            ),
          );
    if (confirmed != true) return;

    setState(() => _registering = true);
    try {
      final res = await supabase.functions
          .invoke(
            'cancel-registration',
            body: {
              'event_id': widget.id,
              'policy_acknowledged': true,
              'policy_version': transactionPolicyVersion,
              'source': 'mobile',
            },
          )
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      if (res.data != null && res.data["success"] == true) {
        final refundRaw = res.data['refund'];
        final refund = refundRaw is Map<String, dynamic> ? refundRaw : null;
        final refundedAmount = refund?['amount'] as num?;
        final refundInitiated = refund?['initiated'] == true;
        final refundReason = refund?['reason'] as String?;
        final refundStatus = refund?['status'] as String?;
        final refundStillOwed =
            (refundInitiated && refundStatus != 'processed') ||
            refundReason == 'in_flight' ||
            refundReason == 'failed';
        setState(() {
          _isRegistered = false;
          _registrationStatus = 'cancelled';
          _refundInFlight = refundStillOwed;
        });
        unawaited(_refreshBookedCount());
        if (refundStillOwed) {
          _startRefundPoll();
        } else {
          _refundPollTimer?.cancel();
        }
        // Refresh the activity lists so the cancelled/refund state is visible
        // immediately instead of only after a cold app restart.
        final container = ProviderScope.containerOf(context, listen: false);
        container.invalidate(myRegistrationsProvider);
        container.invalidate(myPaymentsProvider);
        // Never say "cancelled" alone when a refund was expected: an
        // initiated:false response means the money side needs attention, and
        // hiding that left customers believing a refund was coming.
        final String message;
        final Color bg;
        if (refundInitiated && refundedAmount != null && refundedAmount > 0) {
          message = refundStatus == 'processed'
              ? 'Registration cancelled. Refund of ${formatRupees(refundedAmount)} completed.'
              : 'Registration cancelled. Refund of ${formatRupees(refundedAmount)} is processing — we\'ll notify you when it completes.';
          bg = CluvoTheme.success;
        } else if (refundReason == 'failed') {
          message =
              'Registration cancelled. Your refund could not be started yet — we\'ll keep retrying automatically and will notify you.';
          bg = CluvoTheme.warning;
        } else if (refundReason == 'in_flight') {
          message =
              'Registration cancelled. Your refund is already being processed.';
          bg = CluvoTheme.warning;
        } else {
          message = 'Registration cancelled.';
          bg = CluvoTheme.success;
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message), backgroundColor: bg));
      } else {
        _showError(res.data['error'] ?? 'Cancellation failed.');
      }
    } catch (e) {
      if (!mounted) return;
      _showError(_functionErrorMessage(e, _noAnswerMessage));
      // It may have gone through all the same: show the real state.
      unawaited(_load());
    }
    if (mounted) setState(() => _registering = false);
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: CluvoTheme.error),
    );
  }

  static const _noAnswerMessage =
      'We could not get an answer. This page now shows where your booking stands. Please check it before trying again.';

  String _functionErrorMessage(Object error, String fallback) {
    if (error is FunctionException) {
      final details = error.details;
      if (details is Map) {
        final msg = details['error'];
        if (msg is String && msg.trim().isNotEmpty) return msg;
      }
    }
    return fallback;
  }

  String? _functionErrorCode(Object error) {
    if (error is FunctionException) {
      final details = error.details;
      if (details is Map) {
        final code = details['code'];
        if (code is String && code.isNotEmpty) return code;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _checkingRegistration) {
      return AnnotatedRegion(
        value: PosterFlight.imageFor(widget.id) == null
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        child: Scaffold(body: _buildSkeleton()),
      );
    }

    if (_error != null || _event == null) {
      return Scaffold(
        backgroundColor: context.cluvoBackground,
        appBar: PageHeader.appBar(
          context: context,
          titleWidget: const ChigzoLogo(height: 18),
          backIcon: AppIcons.back,
          onBack: _goBack,
        ),
        body: Center(
          child: SingleChildScrollView(
            child: _error == null
                ? AppEmptyState(
                    icon: AppIcons.eventBusy,
                    title: 'Event unavailable',
                    body:
                        'This event isn’t available right now. Your tickets '
                        'are still in your profile.',
                    actionLabel: 'Explore events',
                    onAction: () => context.go('/events'),
                  )
                : AppEmptyState(
                    icon: AppIcons.offline,
                    title: 'Could not load this event',
                    body: _error!,
                    actionLabel: 'Retry',
                    onAction: () {
                      setState(() {
                        _loading = true;
                        _checkingRegistration = true;
                        _error = null;
                      });
                      _load();
                    },
                  ),
          ),
        ),
      );
    }

    final e = _event!;
    final price = (e['price'] as num?) ?? 0;
    final capacity = e['capacity'] as int?;
    final booked = (e['booked_count'] as num?) ?? 0;
    final isFull = capacity != null && booked >= capacity;
    final eventStatus = e['status'] as String? ?? 'published';
    final lifecycle = _lifecycleOf(e);
    final communityName =
        (e['communities'] as Map<String, dynamic>?)?['name'] as String?;
    final communityAvatarUrl =
        (e['communities'] as Map<String, dynamic>?)?['community_avatar_url']
            as String?;
    final showRefundNote =
        price > 0 &&
        !_isRegistered &&
        eventStatus != 'cancelled' &&
        eventStatus != 'cancelling';
    // Landscape phone: the refund note sits beside the price, so the bar does
    // not cover half of the page.
    final screen = MediaQuery.sizeOf(context);
    final oneLineBar =
        showRefundNote && screen.height < 500 && screen.width >= 560;

    return AnnotatedRegion(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: context.cluvoBackground,
        body: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: CustomScrollView(
                  slivers: [
                    // ── Hero: floating rounded image, title set into photo ─
                    // Light clock and battery while the photo is behind them.
                    SliverToBoxAdapter(
                      child: AnnotatedRegion(
                        value: SystemUiOverlayStyle.light,
                        child: _posterTarget(_buildHero(e)),
                      ),
                    ),

                    // ── Content sheet ──────────────────────────────────────
                    SliverToBoxAdapter(
                      child: FadeIn(
                        child: _readable(
                          _buildSheet(
                            e,
                            communityName,
                            communityAvatarUrl,
                            price,
                          ),
                        ),
                      ),
                    ),

                    // ── Section body ───────────────────────────────────────
                    SliverPadding(
                      padding: CluvoTheme.inset(
                        context,
                        const EdgeInsets.fromLTRB(20, 0, 20, 32),
                      ),
                      sliver: _selectedSection == 'photos'
                          ? SliverToBoxAdapter(
                              child: _readable(
                                CommunityPhotoGrid(
                                  media: _media,
                                  previewLimit: kEventMediaPreviewLimit,
                                  onSeeAll: _openEventMediaScreen,
                                ),
                              ),
                            )
                          : SliverToBoxAdapter(
                              child: _readable(_buildDiscussionSection()),
                            ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Sticky bottom bar: price + action ───────────────────────────
            DecoratedBox(
              decoration: const BoxDecoration(
                color: CluvoTheme.white,
                border: Border(top: BorderSide(color: CluvoTheme.line)),
              ),
              child: ClipRect(
                child: SafeArea(
                  top: false,
                  child: _readable(
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isRegistered)
                          _registeredActionArea(
                            price,
                            _registrationStatus == 'attended',
                          )
                        else
                          Padding(
                            padding: CluvoTheme.inset(
                              context,
                              const EdgeInsets.fromLTRB(16, 12, 16, 8),
                            ),
                            child: LayoutBuilder(
                              builder: (context, box) =>
                                  !oneLineBar &&
                                      _payNeedsOwnRow(price, box.maxWidth)
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _priceLine(price),
                                        const SizedBox(height: 8),
                                        _buildActionButton(
                                          price,
                                          isFull,
                                          eventStatus,
                                          lifecycle,
                                        ),
                                      ],
                                    )
                                  : Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        _priceColumn(price),
                                        const SizedBox(width: 12),
                                        if (oneLineBar) ...[
                                          Expanded(
                                            flex: 2,
                                            child: _buildRefundDisclosure(),
                                          ),
                                          const SizedBox(width: 12),
                                        ],
                                        Expanded(
                                          child: Align(
                                            alignment: Alignment.centerRight,
                                            child: _buildActionButton(
                                              price,
                                              isFull,
                                              eventStatus,
                                              lifecycle,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        if (showRefundNote && !oneLineBar) ...[
                          const SizedBox(height: 8),
                          Padding(
                            padding: CluvoTheme.inset(
                              context,
                              const EdgeInsets.fromLTRB(16, 0, 16, 8),
                            ),
                            child: _buildRefundDisclosure(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Keeps lines readable and controls together on tablets and laptops.
  Widget _readable(Widget child) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: child,
    ),
  );

  /// Opens this event's complete media list in the lazy full-screen grid.
  /// Only `_media` (loaded with mediable_type = event and this event's id) is
  /// passed, so community or other-event media can never appear here.
  void _openEventMediaScreen() {
    final title = (_event?['title'] as String?)?.trim() ?? '';
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => MediaCollectionScreen(
          media: _media,
          title: title,
          gridCrossAxisCount: 3,
          gridChildAspectRatio: 1.0,
        ),
      ),
    );
  }

  // ── HERO — floating rounded image with title set into the photo ─────────

  /// Paper edge that rounds over the bottom of the photo.
  static const _heroLip = Positioned(
    left: 0,
    right: 0,
    bottom: 0,
    height: 24,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: CluvoTheme.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
  );

  double _heroHeight() {
    final screen = MediaQuery.sizeOf(context).height;
    // On a landscape phone the photo leaves room for the title below it.
    final height = screen < 500
        ? screen * 0.5
        : (screen * CluvoTheme.fit(context, 0.36, 0.44)).clamp(
            CluvoTheme.fit(context, 220, 320),
            460.0,
          );
    // Whole pixels, or the photo shows as a hairline under its rounded edge.
    final pixels = MediaQuery.devicePixelRatioOf(context);
    return (height * pixels).floorToDouble() / pixels;
  }

  /// Where the tapped card's poster lands. The key keeps the landing spot when
  /// the loaded page replaces the placeholder halfway through.
  Widget _posterTarget(Widget child) {
    final poster = PosterFlight.imageFor(widget.id);
    return HeroMode(
      key: _posterKey,
      enabled: poster != null,
      child: Hero(
        tag: PosterFlight.tag(widget.id),
        // Fly the picture alone, without the buttons drawn over it.
        flightShuttleBuilder: (_, animation, _, _, _) =>
            PosterShuttle(url: poster!, animation: animation, bottom: 24),
        child: child,
      ),
    );
  }

  Widget _buildHero(Map<String, dynamic> e) {
    final imageUrl = e['image_url'] as String?;
    final videoUrl = e['video_url'] as String?;
    final title = e['title'] as String;
    final topInset = MediaQuery.paddingOf(context).top;
    final height = _heroHeight();

    // Reset the failure flag whenever the hero video URL changes so a newly
    // added/replaced video gets a fresh attempt.
    if (videoUrl != _heroVideoUrl) {
      _heroVideoUrl = videoUrl;
      _heroVideoFailed = false;
      _heroMuted = true;
      _heroPage = 0;
      if (_heroPageController.hasClients) _heroPageController.jumpToPage(0);
    }

    final showVideo =
        videoUrl != null && videoUrl.isNotEmpty && !_heroVideoFailed;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;

    // Slides, video first. The image slide is only included when there is a real
    // image, so a video-only event stays a single slide (no carousel/dots).
    final slides = <Widget>[
      if (showVideo)
        HeroVideoView(
          key: ValueKey(videoUrl),
          url: videoUrl,
          muted: _heroMuted,
          active: _heroPage == 0,
          onFailed: () {
            if (mounted) setState(() => _heroVideoFailed = true);
          },
        ),
      if (hasImage)
        _HeroPoster(
          url: imageUrl,
          fallback: _buildBannerFallback(title),
          bottom: 24,
        ),
      if (!showVideo && !hasImage) _buildBannerFallback(title),
    ];
    final showPager = slides.length > 1;
    final videoOnPage = showVideo && _heroPage == 0;

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _heroPageController,
            physics: showPager
                ? const PageScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            itemCount: slides.length,
            onPageChanged: (i) => setState(() => _heroPage = i),
            itemBuilder: (_, i) => slides[i],
          ),

          // Light top scrim so the floating controls stay legible on photos.
          IgnorePointer(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black38, Colors.transparent],
                  stops: [0.0, 0.32],
                ),
              ),
            ),
          ),

          // Status badge (Live / Ended / Cancelled) when relevant
          Positioned(top: topInset + 14, left: 72, child: _heroStatusBadge(e)),

          // Floating circle controls over the photo (p12)
          Positioned(
            top: topInset + 8,
            left: 16,
            child: _HeroCircleButton(
              icon: AppIcons.back,
              tooltip: 'Back',
              onTap: _goBack,
            ),
          ),
          Positioned(
            top: topInset + 8,
            right: 16,
            child: Row(
              children: [
                AppHeartButton(type: wishlistEvent, id: widget.id, size: 44),
                const SizedBox(width: 8),
                _HeroCircleButton(
                  icon: AppIcons.share,
                  tooltip: 'Share event',
                  onTap: () => _shareEvent(title),
                ),
              ],
            ),
          ),

          // Compact mute toggle for the hero video. Placed last (after the
          // scrim) so it is never covered and always receives taps.
          if (videoOnPage)
            Positioned(
              right: 16,
              bottom: 40,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _heroMuted = !_heroMuted),
                child: Semantics(
                  button: true,
                  label: _heroMuted ? 'Unmute' : 'Mute',
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _heroMuted ? AppIcons.soundOff : AppIcons.soundOn,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),

          // Page dots — only when there is a second slide.
          if (showPager)
            Positioned(
              left: 0,
              right: 0,
              bottom: 40,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(slides.length, (i) {
                    final selected = i == _heroPage;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: selected ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(
                          alpha: selected ? 0.95 : 0.45,
                        ),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                ),
              ),
            ),

          _heroLip,
        ],
      ),
    );
  }

  // Compact glass badge over the hero for non-active lifecycle states.
  Widget _heroStatusBadge(Map<String, dynamic> e) {
    final lifecycle = _lifecycleOf(e);
    final Color color;
    final String label;
    final IconData icon;
    switch (lifecycle) {
      case EventLifecycle.cancelled:
        color = CluvoTheme.error;
        label = 'Cancelled';
        icon = AppIcons.eventBusy;
      case EventLifecycle.closed:
        color = CluvoTheme.neutral;
        label = 'Ended';
        icon = AppIcons.eventConfirmed;
      case EventLifecycle.live:
        color = CluvoTheme.live;
        label = 'Live';
        icon = Icons.circle;
      case EventLifecycle.active:
        return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ── CONTENT SHEET — chips, description, segmented control ───────────────

  Widget _buildSheet(
    Map<String, dynamic> e,
    String? communityName,
    String? communityAvatarUrl,
    num price,
  ) {
    final location = e['location'] as String?;
    final lat = (e['latitude'] as num?)?.toDouble();
    final lng = (e['longitude'] as num?)?.toDouble();
    final start = e['start_date'] as String?;
    final category = e['category'] as String?;
    final capacity = e['capacity'] as int?;
    final booked = (e['booked_count'] as num?)?.toInt() ?? 0;
    final description = e['description'] as String?;
    final hasEndDate = e['end_date'] != null;
    final communityId = e['community_id'] as String?;
    final hasCommunity = communityName != null && communityName.isNotEmpty;

    final remaining = capacity == null ? null : capacity - booked;
    // A cancelled or finished event has no tickets on offer.
    final lifecycle = _lifecycleOf(e);
    final onSale =
        lifecycle == EventLifecycle.active || lifecycle == EventLifecycle.live;
    final sellingFast =
        onSale &&
        capacity != null &&
        capacity > 0 &&
        remaining! > 0 &&
        remaining <= (capacity * 0.25).ceil();
    final showLocation =
        (location != null && location.trim().isNotEmpty) ||
        (lat != null && lng != null);

    return Container(
      decoration: const BoxDecoration(color: CluvoTheme.paper),
      child: Padding(
        padding: CluvoTheme.inset(
          context,
          const EdgeInsets.fromLTRB(20, 18, 20, 0),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sellingFast || (category != null && category.isNotEmpty)) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (sellingFast)
                    const AppStatusPill(kind: AppStatusKind.sellingFast),
                  if (category != null && category.isNotEmpty)
                    AppTag(label: category),
                ],
              ),
              const SizedBox(height: 12),
            ],
            Text(
              e['title'] as String? ?? '',
              style: CluvoTheme.heading(
                context: context,
                fontSize: 32,
                height: 1.12,
              ),
            ),
            SizedBox(height: CluvoTheme.gap(context, 18)),
            if (start != null)
              Builder(
                builder: (context) {
                  final dt = getParsedDate(e, 'start_date');
                  if (dt == null) return const SizedBox.shrink();
                  const weekdays = [
                    'Monday',
                    'Tuesday',
                    'Wednesday',
                    'Thursday',
                    'Friday',
                    'Saturday',
                    'Sunday',
                  ];
                  const months = [
                    'Jan',
                    'Feb',
                    'Mar',
                    'Apr',
                    'May',
                    'Jun',
                    'Jul',
                    'Aug',
                    'Sep',
                    'Oct',
                    'Nov',
                    'Dec',
                  ];
                  String clock(DateTime v) {
                    final h = v.hour % 12 == 0 ? 12 : v.hour % 12;
                    final m = v.minute.toString().padLeft(2, '0');
                    return '$h:$m ${v.hour < 12 ? 'AM' : 'PM'}';
                  }

                  final dateStr =
                      '${weekdays[dt.weekday - 1]}, ${dt.day} ${months[dt.month - 1]}';
                  String? endTimeStr;
                  if (hasEndDate) {
                    final edt = getParsedDate(e, 'end_date');
                    if (edt != null) endTimeStr = clock(edt);
                  }
                  final timeStr = endTimeStr != null
                      ? '${clock(dt)} – $endTimeStr'
                      : clock(dt);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          AppIcons.events,
                          size: 18,
                          color: CluvoTheme.ink,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '$dateStr · $timeStr',
                          style: CluvoTheme.body(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: CluvoTheme.ink,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            if (showLocation) ...[
              SizedBox(height: CluvoTheme.gap(context, 14)),
              Builder(
                builder: (context) {
                  final locValue = (location != null && location.isNotEmpty)
                      ? location.trim()
                      : 'View on map';
                  final tappable = lat != null && lng != null;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(
                        AppIcons.place,
                        size: 20,
                        color: CluvoTheme.ink,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          locValue,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CluvoTheme.body(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: CluvoTheme.ink,
                            height: 1.35,
                          ),
                        ),
                      ),
                      if (tappable) ...[
                        const SizedBox(width: 10),
                        Material(
                          color: CluvoTheme.white,
                          borderRadius: BorderRadius.circular(
                            CluvoTheme.radiusPill,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _openInGoogleMaps(locValue, lat, lng),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              child: Text(
                                'Directions',
                                style: CluvoTheme.body(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: CluvoTheme.ink,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
            if (hasCommunity) ...[
              SizedBox(height: CluvoTheme.gap(context, 16)),
              AppCard(
                padding: const EdgeInsets.all(12),
                onTap: communityId == null
                    ? null
                    : () => context.push('/communities/$communityId'),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: CluvoTheme.lilac,
                        shape: BoxShape.circle,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child:
                          communityAvatarUrl != null &&
                              communityAvatarUrl.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: communityAvatarUrl,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Text(
                                communityName
                                    .trim()
                                    .split(RegExp(r'\s+'))
                                    .take(2)
                                    .map((w) => w[0].toUpperCase())
                                    .join(),
                                style: CluvoTheme.heading(
                                  fontSize: 14,
                                  color: CluvoTheme.plum,
                                ),
                              ),
                            )
                          : Text(
                              communityName
                                  .trim()
                                  .split(RegExp(r'\s+'))
                                  .take(2)
                                  .map((w) => w[0].toUpperCase())
                                  .join(),
                              style: CluvoTheme.heading(
                                fontSize: 14,
                                color: CluvoTheme.plum,
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            communityName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CluvoTheme.body(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: CluvoTheme.ink,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Organizer',
                            style: CluvoTheme.body(
                              fontSize: 14,
                              color: CluvoTheme.muted,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (communityId != null)
                      const Icon(
                        AppIcons.chevronRight,
                        size: 20,
                        color: CluvoTheme.muted,
                      ),
                  ],
                ),
              ),
            ],
            if (capacity != null && onSale) ...[
              const SizedBox(height: 12),
              AppCard(
                padding: CluvoTheme.inset(context, const EdgeInsets.all(14)),
                child: Builder(
                  builder: (context) {
                    final isSoldOut = booked >= capacity && capacity > 0;
                    final progress = capacity > 0
                        ? (booked / capacity).clamp(0.0, 1.0)
                        : 0.0;
                    final label = isSoldOut
                        ? 'Sold out'
                        : '$remaining of $capacity tickets left';
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: CluvoTheme.body(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: CluvoTheme.ink,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(
                            CluvoTheme.radiusPill,
                          ),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 8,
                            backgroundColor: CluvoTheme.milkyFill,
                            valueColor: const AlwaysStoppedAnimation(
                              CluvoTheme.accent,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
            if (description != null) ...[
              SizedBox(height: CluvoTheme.gap(context, 20)),
              ..._buildDescSection(description),
            ],
            SizedBox(height: CluvoTheme.gap(context, 20)),
            _buildSegmentedControl(),
          ],
        ),
      ),
    );
  }

  Future<void> _openInGoogleMaps(String label, double lat, double lng) async {
    final url = 'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
    final labelSheet = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );
    if (!mounted) return;
    final open = await showAppSheet<bool>(
      context: context,
      backgroundColor: context.cluvoBackground,
      builder: (ctx) => AppSheet(
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Open location',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: context.cluvoPrimaryText,
              ),
            ),
            const SizedBox(height: 8),
            labelSheet,
            SizedBox(height: CluvoTheme.gap(context, 20)),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: CluvoTheme.deepNavy,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(AppIcons.map, size: 18),
                    SizedBox(width: 8),
                    Text('Open in Google Maps'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (open == true) {
      await openExternalLink(url);
    }
  }

  // ── SEGMENTED CONTROL — animated underline instead of pill toggle ───────

  Widget _buildSegmentedControl() {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: CluvoTheme.line)),
      ),
      child: Row(
        children: [
          _segmentTab('Discussion', 'discussion'),
          const SizedBox(width: 24),
          _segmentTab('Photos', 'photos'),
        ],
      ),
    );
  }

  Widget _segmentTab(String label, String section) {
    final selected = _selectedSection == section;
    return GestureDetector(
      onTap: () => setState(() => _selectedSection = section),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? CluvoTheme.accent : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Text(
          label,
          style: CluvoTheme.body(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: selected ? CluvoTheme.ink : CluvoTheme.muted,
            height: 1.25,
          ),
        ),
      ),
    );
  }

  // Platform fee and its GST for this event, in paise, shown until the server's
  // quote replaces it.
  int _feeAmountPaise(int ticketPaise) {
    final community = _event?['communities'] as Map<String, dynamic>?;
    return platformFeeTotal(
      ticketPaise,
      (_feeRates?['commission_percent'] ?? community?['commission_percent'])
          as num?,
      _feeRates?['gst_percent'] as num?,
    );
  }

  static const _refundPolicyText =
      'Cancel more than 24 hours before the event starts for a refund. '
      'Ticket refunds exclude the non-refundable platform fee. If the '
      'organizer cancels, you receive a refund of the ticket price only; '
      'the platform fee is kept. If the date changes after you booked, you may '
      'cancel until the new start time.';

  void _showRefundPolicy() {
    showAppSheet<void>(
      context: context,
      builder: (ctx) => AppSheet(
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Refund policy',
              style: CluvoTheme.heading(context: ctx, fontSize: 18),
            ),
            const SizedBox(height: 10),
            Text(
              _refundPolicyText,
              style: CluvoTheme.body(
                fontSize: 14,
                height: 1.5,
                color: CluvoTheme.ink,
              ),
            ),
            SizedBox(height: CluvoTheme.gap(context, 16)),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: TextButton.styleFrom(
                  backgroundColor: CluvoTheme.ink,
                  foregroundColor: CluvoTheme.white,
                  minimumSize: const Size.fromHeight(46),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontFamily: CluvoTheme.bodyFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Got it'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Compact one/two-line notice; the full policy opens in a bottom sheet so
  // the sticky bottom bar does not eat half the screen on small phones.
  Widget _buildRefundDisclosure() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: CluvoTheme.lilac,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(AppIcons.time, size: 16, color: CluvoTheme.plum),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Refunds exclude the non-refundable platform fee.',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: CluvoTheme.body(
                fontSize: 12,
                height: 1.45,
                color: CluvoTheme.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _showRefundPolicy,
            behavior: HitTestBehavior.opaque,
            child: Semantics(
              button: true,
              label: 'Refund policy details',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Text(
                  'Details',
                  style: CluvoTheme.body(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: CluvoTheme.accentDeep,
                    height: 1.45,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Shared tinted panel for non-interactive event/booking states.
  Widget _statusPanel({
    required Color color,
    required IconData icon,
    required String title,
    String? subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      color: context.cluvoTextSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(
    num price,
    bool isFull,
    String eventStatus,
    EventLifecycle lifecycle,
  ) {
    if (eventStatus == 'cancelled' || eventStatus == 'cancelling') {
      return _statusPanel(
        color: CluvoTheme.error,
        icon: AppIcons.eventBusy,
        title: 'Event cancelled',
        subtitle: _registrationStatus == 'confirmed'
            ? 'Any eligible refund will appear in your payments.'
            : 'Bookings are closed for this event.',
      );
    }

    if (eventStatus == 'completed') {
      final attended = _registrationStatus == 'attended';
      return _statusPanel(
        color: attended ? CluvoTheme.success : CluvoTheme.neutral,
        icon: attended ? AppIcons.celebrate : AppIcons.eventConfirmed,
        title: attended ? 'Thank you for attending!' : 'Event ended',
      );
    }

    if (_isRegistered) {
      // Rendered by _registeredActionArea() in the bottom bar; never reached via
      // _buildActionButton, which only handles the non-registered states.
      return const SizedBox.shrink();
    }

    // A live event stays bookable until its official end. Without an end time,
    // the start is the end.
    if (lifecycle == EventLifecycle.live && _event?['end_date'] == null) {
      return _statusPanel(
        color: CluvoTheme.live,
        icon: Icons.circle,
        title: 'Live now',
        subtitle: 'Bookings are closed for this event.',
      );
    }

    if (lifecycle == EventLifecycle.closed) {
      return _statusPanel(
        color: CluvoTheme.neutral,
        icon: AppIcons.eventConfirmed,
        title: 'Event closed',
        subtitle: 'This event is no longer taking bookings.',
      );
    }

    if (_event?['cancellation_requested_at'] != null) {
      return _statusPanel(
        color: CluvoTheme.neutral,
        icon: AppIcons.pauseCircle,
        title: 'Bookings paused',
        subtitle: 'The organizer has paused bookings for this event.',
      );
    }

    if (isFull && !_isRegistered) {
      return _statusPanel(
        color: CluvoTheme.neutral,
        icon: AppIcons.ticket,
        title: 'Event full',
        subtitle: 'All seats have been taken.',
      );
    }

    if (_paidButUnconfirmed) {
      return _statusPanel(
        color: CluvoTheme.primary,
        icon: AppIcons.pending,
        title: 'Payment received',
        subtitle:
            'We are confirming your booking — you will not be charged twice.',
      );
    }

    // An existing pending registration means a booking attempt is still being
    // resolved by the server (payment verification, webhook or reconciliation).
    // Show that state instead of an apparently active Pay action.
    // The exception is a checkout nobody has paid yet: its seat is still held,
    // so the customer can go back and finish it.
    final canContinue =
        _registrationStatus == 'pending' &&
        price > 0 &&
        (_heldUntil?.isAfter(DateTime.now()) ?? false);
    if (_recoveringPayment ||
        (_registrationStatus == 'pending' && !canContinue)) {
      return _statusPanel(
        color: CluvoTheme.primary,
        icon: AppIcons.pending,
        title: 'Checking your payment',
        subtitle:
            'We are checking with Razorpay whether a payment went through. '
            'This usually takes a few minutes. If you paid, your booking is confirmed automatically. '
            'If not, you can book again after that.',
      );
    }

    // A refund from a previous cancelled booking is still moving at the
    // provider. Rebooking is blocked until it settles (money-safety rule) —
    // say so, and unlock automatically via the 10s poll.
    if (_refundInFlight) {
      return _statusPanel(
        color: CluvoTheme.warning,
        icon: AppIcons.refund,
        title: 'Refund in progress',
        subtitle:
            'Your refund is being processed. Rebooking unlocks automatically once it completes — we\'ll notify you.',
      );
    }

    if (price > 0) {
      final busy = _registering || _processingPayment;
      return SizedBox(
        height: CluvoTheme.control(context),
        child: PressScale(
          enabled: !busy,
          child: ElevatedButton.icon(
            onPressed: busy ? null : _payForEvent,
            icon: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(AppIcons.card, size: 18),
            label: Text(
              busy
                  ? 'Processing…'
                  : canContinue
                  ? 'Continue payment'
                  : _payLabel(price),
              maxLines: 1,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: CluvoTheme.primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor: CluvoTheme.primary.withValues(
                alpha: 0.6,
              ),
              disabledForegroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 22),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: CluvoTheme.control(context),
      child: PressScale(
        enabled: !_registering,
        child: ElevatedButton.icon(
          onPressed: _registering ? null : _register,
          icon: _registering
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(AppIcons.events, size: 18),
          label: const Text(
            'Register',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: CluvoTheme.primary,
            foregroundColor: Colors.white,
            disabledBackgroundColor: CluvoTheme.primary.withValues(alpha: 0.6),
            disabledForegroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 22),
          ),
        ),
      ),
    );
  }

  /// The ticket plus the platform fee, as on the website. Checkout confirms the
  /// final amount.
  String _payLabel(num price) =>
      'Pay ${formatRupees(price + _feeAmountPaise(price.toInt()))}';

  String _feeNote(num price) =>
      '+ ${formatRupees(_feeAmountPaise(price.toInt()))} platform fee';

  TextStyle get _feeStyle =>
      CluvoTheme.body(fontSize: 12, color: CluvoTheme.muted, height: 1.3);

  /// With large text on a small phone the price and the pay button do not fit
  /// side by side; the button then takes the full width below.
  bool _payNeedsOwnRow(num price, double available) {
    if (price <= 0) return false;
    double width(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final result = painter.width;
      painter.dispose();
      return result;
    }

    // Icon, its gap and the button's side padding.
    const around = 18.0 + 8 + 22 * 2 + 4;
    return width(_feeNote(price), _feeStyle) +
            12 +
            around +
            width(
              _payLabel(price),
              const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ) >
        available;
  }

  Widget _priceText(num price) => Text(
    price > 0 ? formatRupees(price) : 'Free',
    style: CluvoTheme.heading(context: context, fontSize: 24, height: 1.1),
  );

  Widget _priceColumn(num price) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _priceText(price),
        if (price > 0) Text(_feeNote(price), style: _feeStyle),
      ],
    );
  }

  Widget _priceLine(num price) => Wrap(
    spacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      _priceText(price),
      Text(_feeNote(price), style: _feeStyle),
    ],
  );

  Widget _statusPill(bool isAttended) {
    final color = isAttended ? CluvoTheme.plum : CluvoTheme.success;
    final label = isAttended ? 'Attended' : 'Registered';
    final icon = isAttended ? AppIcons.verified : AppIcons.checkCircle;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // Two-row "ticket stub" bottom bar shown once the user is registered: status +
  // paid amount on top, a dotted perforation with semicircular edge notches, then
  // the View ticket / Cancel actions. When the organizer cancels the event the
  // Cancel action is withdrawn — the refund is handled by the platform.
  Widget _registeredActionArea(num price, bool isAttended) {
    final cancellationClosed = _cancellationClosed();
    final eventCancelled = [
      'cancelled',
      'cancelling',
    ].contains(_event?['status']);

    final cancelButton = OutlinedButton(
      onPressed: (_registering || cancellationClosed || eventCancelled)
          ? null
          : _cancelRegistration,
      style: OutlinedButton.styleFrom(
        foregroundColor: CluvoTheme.error,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(
          color: cancellationClosed || eventCancelled
              ? context.cluvoBorder
              : CluvoTheme.error,
        ),
      ),
      child: _registering
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: CluvoTheme.error,
              ),
            )
          : Text(
              _rescheduled ? 'Can\'t attend' : 'Cancel',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: cancellationClosed || eventCancelled
                    ? context.cluvoTextSecondary
                    : null,
              ),
            ),
    );

    final ticketPrice = Text(
      price > 0 ? 'Ticket ${formatRupees(price)}' : 'Free',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: context.cluvoTextSecondary,
      ),
    );
    // Landscape phone: status, price and buttons share one row, so the bar
    // leaves the page visible.
    final screen = MediaQuery.sizeOf(context);
    final oneRow =
        screen.height < 500 &&
        screen.width >= 560 &&
        MediaQuery.textScalerOf(context).scale(1) <= 1.2 &&
        !eventCancelled &&
        !_rescheduled;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!oneRow) ...[
          Padding(
            padding: CluvoTheme.inset(
              context,
              const EdgeInsets.fromLTRB(16, 12, 16, 0),
            ),
            child: Row(
              children: [_statusPill(isAttended), const Spacer(), ticketPrice],
            ),
          ),
          _TicketPerforation(
            lineColor: context.cluvoBorder,
            notchColor: context.cluvoBackground,
          ),
        ],
        if (_rescheduled && !eventCancelled)
          Padding(
            padding: CluvoTheme.inset(
              context,
              const EdgeInsets.fromLTRB(16, 0, 16, 10),
            ),
            child: RescheduledBanner(
              terms: _cancellationTerms!,
              paid: price > 0,
            ),
          ),
        if (eventCancelled) ...[
          Padding(
            padding: CluvoTheme.inset(
              context,
              const EdgeInsets.fromLTRB(16, 0, 16, 10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FilledButton.icon(
                  onPressed: _openTicket,
                  icon: const Icon(AppIcons.ticket, size: 18),
                  label: const Text('View ticket'),
                  style: FilledButton.styleFrom(
                    backgroundColor: CluvoTheme.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(AppIcons.info, size: 14, color: CluvoTheme.error),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'This event was cancelled by the organizer. '
                        'Cancellation is disabled — any refund follows the '
                        'platform policy.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: context.cluvoTextSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ] else
          Padding(
            padding: EdgeInsets.fromLTRB(16, oneRow ? 10 : 0, 16, 10),
            child: Row(
              children: [
                if (oneRow) ...[
                  _statusPill(isAttended),
                  const SizedBox(width: 10),
                  ticketPrice,
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _openTicket,
                    icon: const Icon(AppIcons.ticket, size: 18),
                    label: const Text('View ticket'),
                    style: FilledButton.styleFrom(
                      backgroundColor: CluvoTheme.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                if (!isAttended) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: cancellationClosed
                        ? Tooltip(
                            message:
                                'Cancellations close 24 hours before the event starts.',
                            child: cancelButton,
                          )
                        : cancelButton,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBannerFallback(String title) {
    return Container(
      color: CluvoTheme.plum,
      alignment: Alignment.center,
      child: Text(
        title.isNotEmpty ? title[0].toUpperCase() : 'E',
        style: CluvoTheme.heading(
          context: context,
          color: CluvoTheme.white.withValues(alpha: 0.85),
          fontSize: 72,
        ),
      ),
    );
  }

  Widget _buildSkeleton() {
    final poster = PosterFlight.imageFor(widget.id);
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: poster == null ? null : EdgeInsets.zero,
      children: [
        if (poster != null)
          _posterTarget(
            SizedBox(
              height: _heroHeight(),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _HeroPoster(
                    url: poster,
                    fallback: const ColoredBox(color: CluvoTheme.lilac),
                    bottom: 24,
                  ),
                  _heroLip,
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 8,
                    left: 16,
                    child: _HeroCircleButton(
                      icon: AppIcons.back,
                      tooltip: 'Back',
                      onTap: _goBack,
                    ),
                  ),
                ],
              ),
            ),
          )
        else ...[
          Container(
            height: CluvoTheme.control(context),
            color: context.cluvoBackground,
            child: Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: const Icon(AppIcons.back),
                onPressed: _goBack,
              ),
            ),
          ),
          Padding(
            padding: CluvoTheme.inset(
              context,
              const EdgeInsets.fromLTRB(16, 4, 16, 0),
            ),
            child: Container(
              height: 300,
              decoration: BoxDecoration(
                color: context.cluvoChipFill,
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
        ],
        SkeletonPulse(
          child: Padding(
            padding: CluvoTheme.inset(
              context,
              const EdgeInsets.fromLTRB(16, 20, 16, 24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Share the available width instead of three fixed 90 px chips
                // (3 × 98 px overflowed a 320 dp screen by 6 px).
                Row(
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          height: CluvoTheme.scaledMinHeight(context, 36),
                          decoration: BoxDecoration(
                            color: context.cluvoChipFill,
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: CluvoTheme.gap(context, 20)),
                Container(
                  height: 14,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: context.cluvoChipFill,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: Container(
                      height: 14,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: context.cluvoChipFill,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: CluvoTheme.gap(context, 24)),
                ...List.generate(
                  4,
                  (_) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      height: 14,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: context.cluvoChipFill,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDiscussionSection() {
    final session = supabase.auth.currentSession;
    if (session == null) {
      return Padding(
        padding: CluvoTheme.inset(
          context,
          const EdgeInsets.symmetric(vertical: 40),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.lock, size: 40, color: context.cluvoTextSecondary),
              const SizedBox(height: 12),
              Text(
                'Sign in to join the discussion.',
                style: TextStyle(color: context.cluvoTextSecondary),
              ),
            ],
          ),
        ),
      );
    }
    // Give the composer room on tall screens without letting a fixed 400 px
    // box run off the bottom on short / large-font devices. When the keyboard
    // is open, size against the remaining height so the composer stays
    // reachable instead of using a stale full-screen fraction.
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final topInset = MediaQuery.paddingOf(context).top;
    final availableHeight = screenHeight - viewInsets.bottom - topInset;
    final preferredMax = availableHeight * 0.6;
    final maxHeight = preferredMax < 0 ? 0.0 : preferredMax;
    final minHeight = maxHeight < 320 ? maxHeight : 320.0;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: minHeight,
        maxHeight: maxHeight < minHeight ? minHeight : maxHeight,
      ),
      child: EventDiscussion(
        eventId: widget.id,
        communityId: _event?['community_id'] as String?,
        discussionEnabled: _discussionEnabled,
        discussionRestricted: _discussionRestricted,
        currentUserId: session.user.id,
        isAdmin: _isAdmin,
      ),
    );
  }

  List<MapEntry<String, String>> _parseDescSections(String description) {
    final sections = <MapEntry<String, String>>[];
    final lines = description.split('\n');
    String? currentTitle;
    final buf = StringBuffer();
    for (final line in lines) {
      if (line.startsWith('## ')) {
        if (currentTitle != null) {
          sections.add(MapEntry(currentTitle, buf.toString().trim()));
        }
        currentTitle = line.substring(3).trim();
        buf.clear();
      } else if (currentTitle != null) {
        if (buf.isNotEmpty) buf.write('\n');
        buf.write(line);
      }
    }
    if (currentTitle != null) {
      sections.add(MapEntry(currentTitle, buf.toString().trim()));
    }
    return sections;
  }

  List<Widget> _buildDescSection(String description) {
    final sections = _parseDescSections(description);
    final bodyStyle = CluvoTheme.body(
      color: CluvoTheme.muted,
      fontSize: 16,
      height: 1.55,
    );
    if (sections.isEmpty) {
      return [Text(description, style: bodyStyle)];
    }
    if (sections.length == 1) {
      return [Text(sections[0].value, style: bodyStyle)];
    }
    return [
      _buildDescTabBar(sections),
      SizedBox(height: CluvoTheme.gap(context, 16)),
      Text(
        sections[_descTabIndex.clamp(0, sections.length - 1)].value,
        style: bodyStyle,
      ),
    ];
  }

  Widget _buildDescTabBar(List<MapEntry<String, String>> sections) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: CluvoTheme.line)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: sections.asMap().entries.map((entry) {
            final idx = entry.key;
            final label = entry.value.key;
            final selected = _descTabIndex == idx;
            return GestureDetector(
              onTap: () => setState(() => _descTabIndex = idx),
              behavior: HitTestBehavior.opaque,
              child: Container(
                margin: const EdgeInsets.only(right: 22),
                padding: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: selected ? CluvoTheme.accent : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                ),
                child: Text(
                  label,
                  style: CluvoTheme.body(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: selected ? CluvoTheme.ink : CluvoTheme.muted,
                    height: 1.25,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ── NAVIGATION + LIFECYCLE HELPERS ───────────────────────────────────────

  void _shareEvent(String title) {
    final url = buildShareUrl('events', widget.id);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    Share.share(
      'Check out $title on chigzo!\n$url',
      subject: 'Check out $title on chigzo',
      sharePositionOrigin: origin,
    );
  }

  void _goBack() {
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/events');
    }
  }

  // Derives the display lifecycle from the raw event row. Order matters:
  // explicit cancellation/completion wins, then a passed end time, otherwise the
  // event is either upcoming (active) or has started (live).
  EventLifecycle _lifecycleOf(Map<String, dynamic> e) {
    final status = (e['status'] as String?)?.toLowerCase();
    if (status == 'cancelled' || status == 'cancelling') {
      return EventLifecycle.cancelled;
    }
    if (status == 'completed') return EventLifecycle.closed;

    final now = DateTime.now();
    final end = getParsedDate(e, 'end_date') ?? getParsedDate(e, 'start_date');
    if (end != null && now.isAfter(end)) return EventLifecycle.closed;

    final start = getParsedDate(e, 'start_date');
    if (start == null || now.isBefore(start)) return EventLifecycle.active;
    return EventLifecycle.live;
  }
}

/// Price review before payment: fees, optional coupon and the policy tick.
@visibleForTesting
class CheckoutSheet extends StatefulWidget {
  final int ticketPaise;
  final int platformFeePaise;
  final Map<String, dynamic>? event;

  const CheckoutSheet({
    super.key,
    required this.ticketPaise,
    required this.platformFeePaise,
    this.event,
  });

  @override
  State<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<CheckoutSheet> {
  bool _acknowledged = false;
  final TextEditingController _couponController = TextEditingController();
  String? _appliedCoupon;
  Map<String, dynamic>? _quote;
  bool _quoteLoading = false;
  bool _couponChecking = false;
  String? _quoteError;

  @override
  void initState() {
    super.initState();
    unawaited(_loadQuote(null));
  }

  @override
  void dispose() {
    _couponController.dispose();
    super.dispose();
  }

  String _functionErrorMessage(Object error, String fallback) {
    if (error is FunctionException) {
      final details = error.details;
      if (details is Map) {
        final msg = details['error'];
        if (msg is String && msg.trim().isNotEmpty) return msg;
      }
    }
    return fallback;
  }

  Future<Map<String, dynamic>?> _loadQuote(String? code) async {
    final eventId = widget.event?['id'] as String?;
    if (eventId == null || eventId.isEmpty) {
      setState(
        () => _quoteError = 'Event details are missing. Close and try again.',
      );
      return null;
    }
    setState(() {
      _quoteLoading = true;
      _quoteError = null;
    });
    try {
      final res = await supabase.functions
          .invoke(
            'quote-payment',
            body: {
              'event_id': eventId,
              if (code != null && code.isNotEmpty) 'coupon_code': code,
            },
          )
          .timeout(const Duration(seconds: 20));
      final data = res.data;
      if (data is Map && data['quote'] is Map) {
        final quote = Map<String, dynamic>.from(data['quote'] as Map);
        if (mounted) setState(() => _quote = quote);
        return quote;
      }
      final message =
          (data is Map ? data['error'] as String? : null) ??
          'We could not calculate the price. Please try again.';
      if (mounted) setState(() => _quoteError = message);
    } catch (e) {
      if (mounted) {
        setState(() {
          _quoteError = _functionErrorMessage(
            e,
            'We could not calculate the price. Please check your connection and try again.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _quoteLoading = false);
    }
    return null;
  }

  Future<void> _applyCoupon() async {
    final code = _couponController.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _quoteError = 'Enter a coupon code first.');
      return;
    }
    setState(() => _couponChecking = true);
    final quote = await _loadQuote(code);
    if (!mounted) return;
    setState(() {
      _couponChecking = false;
      if (quote != null) {
        _appliedCoupon = (quote['coupon_code'] as String?) ?? code;
        _couponController.text = _appliedCoupon!;
      }
    });
  }

  Future<void> _removeCoupon() async {
    setState(() {
      _appliedCoupon = null;
      _couponController.clear();
    });
    await _loadQuote(null);
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: bold ? 4 : 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: CluvoTheme.body(
                fontSize: bold ? 16 : 13.5,
                fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
                color: CluvoTheme.ink,
                height: 1.3,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: CluvoTheme.body(
              fontSize: bold ? 16 : 13.5,
              fontWeight: bold ? FontWeight.w600 : FontWeight.w600,
              color: CluvoTheme.ink,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  String _summaryLine(Map<String, dynamic> e) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final parts = <String>[];
    final dt = getParsedDate(e, 'start_date');
    if (dt != null) {
      final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final m = dt.minute.toString().padLeft(2, '0');
      parts.add(
        '${weekdays[dt.weekday - 1]} ${dt.day} ${months[dt.month - 1]} · '
        '$h:$m ${dt.hour < 12 ? 'AM' : 'PM'}',
      );
    }
    final loc = e['location'] as String?;
    if (loc != null && loc.trim().isNotEmpty) {
      parts.add(loc.trim().split(',').first.trim());
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final quote = _quote;
    final baseTicket =
        (quote?['base_ticket_price'] as num?)?.toInt() ?? widget.ticketPaise;
    final discount = (quote?['discount_amount'] as num?)?.toInt() ?? 0;
    final feeNet =
        (quote?['platform_fee_net'] as num?)?.toInt() ??
        widget.platformFeePaise;
    final gst = (quote?['platform_fee_gst'] as num?)?.toInt() ?? 0;
    final gstPercent = (quote?['gst_percent'] as num?)?.toDouble() ?? 0;
    final commissionPercent =
        (quote?['commission_percent'] as num?)?.toDouble() ?? 6;
    final total =
        (quote?['total_payable'] as num?)?.toInt() ??
        (widget.ticketPaise + widget.platformFeePaise);
    final event = widget.event;
    final title = event?['title'] as String? ?? 'Your ticket';
    final imageUrl = event?['image_url'] as String?;
    final summary = event == null ? '' : _summaryLine(event);

    return AppSheet(
      header: Text(
        'Book your ticket',
        style: CluvoTheme.heading(context: context, fontSize: 24, height: 1.1),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 52,
                  height: CluvoTheme.control(context),
                  child: imageUrl != null && imageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          placeholder: (_, _) =>
                              const ColoredBox(color: CluvoTheme.lilac),
                          errorWidget: (_, _, _) =>
                              const ColoredBox(color: CluvoTheme.lilac),
                        )
                      : const ColoredBox(color: CluvoTheme.lilac),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CluvoTheme.body(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: CluvoTheme.ink,
                        height: 1.3,
                      ),
                    ),
                    if (summary.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 14,
                          color: CluvoTheme.muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: CluvoTheme.gap(context, 16)),
          Container(
            width: double.infinity,
            padding: CluvoTheme.inset(context, const EdgeInsets.all(14)),
            decoration: BoxDecoration(
              color: CluvoTheme.paper,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: CluvoTheme.ink,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'One ticket per booking',
                        style: CluvoTheme.body(
                          fontSize: 14,
                          color: CluvoTheme.muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  formatRupees(widget.ticketPaise),
                  style: CluvoTheme.heading(fontSize: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _row('Ticket price', formatRupees(baseTicket)),
          _row(
            'Platform fee (${commissionPercent.toStringAsFixed(commissionPercent == commissionPercent.roundToDouble() ? 0 : 2)}% of original ticket price)',
            formatRupees(feeNet),
          ),
          if (gst > 0)
            _row(
              'GST on platform fee (${gstPercent.toStringAsFixed(gstPercent == gstPercent.roundToDouble() ? 0 : 2)}%)',
              formatRupees(gst),
            ),
          if (discount > 0)
            _row(
              'Coupon discount${_appliedCoupon != null ? ' ($_appliedCoupon)' : ''}',
              '− ${formatRupees(discount)}',
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Divider(height: 1, color: CluvoTheme.line),
          ),
          _row('Total payable', formatRupees(total), bold: true),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: CluvoTheme.paper,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Coupon code',
                  style: CluvoTheme.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: CluvoTheme.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _couponController,
                        enabled: !_quoteLoading,
                        textCapitalization: TextCapitalization.characters,
                        onChanged: (value) {
                          final upper = value.toUpperCase();
                          if (upper != value) {
                            _couponController.value = TextEditingValue(
                              text: upper,
                              selection: TextSelection.collapsed(
                                offset: upper.length,
                              ),
                            );
                          }
                          if (_quoteError != null) {
                            setState(() => _quoteError = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: 'Enter code',
                          isDense: true,
                          filled: true,
                          fillColor: CluvoTheme.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: CluvoTheme.line,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: CluvoTheme.line,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_couponChecking)
                      const _CouponChecking()
                    else
                      TextButton(
                        onPressed: _quoteLoading
                            ? null
                            : (_appliedCoupon != null
                                  ? _removeCoupon
                                  : _applyCoupon),
                        child: Text(
                          _appliedCoupon != null ? 'Remove' : 'Apply',
                        ),
                      ),
                  ],
                ),
                if (_appliedCoupon != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '$_appliedCoupon applied. One coupon per booking.',
                      style: CluvoTheme.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: CluvoTheme.ink,
                      ),
                    ),
                  ),
                if (quote?['locked_existing_order'] == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Your reserved checkout price is held until the checkout timer expires.',
                      style: CluvoTheme.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: CluvoTheme.plum,
                      ),
                    ),
                  ),
                if (_quoteError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _quoteError!,
                      style: CluvoTheme.body(
                        fontSize: 12,
                        color: CluvoTheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  'The platform fee is calculated on the original ticket price before any coupon discount. '
                  'A coupon counts as used once your booking is confirmed, even if the booking is cancelled later.',
                  style: CluvoTheme.body(
                    fontSize: 12,
                    color: CluvoTheme.muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: CluvoTheme.gap(context, 14)),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: CluvoTheme.lilac,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(AppIcons.time, size: 16, color: CluvoTheme.plum),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Cancel more than 24 hours before the event starts for '
                    'a ticket refund. The platform fee is not refunded.',
                    style: CluvoTheme.body(
                      fontSize: 14,
                      color: CluvoTheme.ink,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: CluvoTheme.gap(context, 14)),
          Text(
            'Cancellation and refund policy · v$transactionPolicyVersion',
            style: CluvoTheme.body(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: CluvoTheme.ink,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            cancellationPolicyText,
            style: CluvoTheme.body(
              fontSize: 14,
              color: CluvoTheme.muted,
              height: 1.5,
            ),
          ),
        ],
      ),
      confirm: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => _acknowledged = !_acknowledged),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: _acknowledged ? CluvoTheme.ink : CluvoTheme.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _acknowledged ? CluvoTheme.ink : CluvoTheme.line,
                      width: 1.5,
                    ),
                  ),
                  child: _acknowledged
                      ? const Icon(
                          AppIcons.check,
                          size: 16,
                          color: CluvoTheme.white,
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'I understand the cancellation policy',
                    style: CluvoTheme.body(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: CluvoTheme.ink,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      footer: CheckoutActions(
        amount: formatRupees(total),
        onLater: () => Navigator.of(context).pop(null),
        onContinue:
            _acknowledged &&
                !_quoteLoading &&
                _quoteError == null &&
                _quote != null
            ? () => Navigator.of(context).pop({
                'acknowledged': true,
                'coupon_code': _appliedCoupon,
                'total': _quote?['total_payable'],
                'discount': _quote?['discount_amount'] ?? 0,
              })
            : null,
      ),
    );
  }
}

// Full-width ticket perforation: a dotted line with a semicircular bite at each
// edge. The bites are circles centred on the bar's left/right edges; the parent
// ClipRRect slices them into half-circles.
class _TicketPerforation extends StatelessWidget {
  final Color lineColor;
  final Color notchColor;

  const _TicketPerforation({required this.lineColor, required this.notchColor});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 22,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DottedDivider(color: lineColor),
          ),
          Positioned(left: -11, child: _notch()),
          Positioned(right: -11, child: _notch()),
        ],
      ),
    );
  }

  Widget _notch() => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(color: notchColor, shape: BoxShape.circle),
  );
}

/// Cancel-registration confirmation. Shows the refund breakdown and REQUIRES
/// the user to tick "I understand the cancellation and refund policy" before
/// the Confirm button is enabled. The acknowledgment is sent to the
/// cancel-registration edge function (policy_acknowledged) for the audit log.
@visibleForTesting
class CancelRegistrationDialog extends StatefulWidget {
  final bool rescheduled;
  final int paid;
  final int feeKept;
  final int expectedRefund;

  const CancelRegistrationDialog({
    super.key,
    required this.rescheduled,
    required this.paid,
    required this.feeKept,
    required this.expectedRefund,
  });

  @override
  State<CancelRegistrationDialog> createState() =>
      _CancelRegistrationDialogState();
}

class _CancelRegistrationDialogState extends State<CancelRegistrationDialog> {
  bool _acknowledged = false;

  @override
  Widget build(BuildContext context) {
    final paid = widget.paid;
    final feeKept = widget.feeKept;
    final expectedRefund = widget.expectedRefund;
    final media = MediaQuery.of(context);
    final visible =
        media.size.height - media.padding.vertical - media.viewInsets.bottom;
    // On a very short screen the tick box scrolls with the text; otherwise it
    // stays beside the buttons it unlocks.
    final short = AppSheet.isShort(context, visible);
    final tick = CheckboxListTile(
      value: _acknowledged,
      onChanged: (v) => setState(() => _acknowledged = v ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: const Text(
        'I understand the cancellation and refund policy',
        style: TextStyle(fontSize: 14),
      ),
    );
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: EdgeInsets.symmetric(
        horizontal: 20,
        vertical: short ? 12 : 24,
      ),
      titlePadding: EdgeInsets.fromLTRB(20, short ? 12 : 20, 20, 0),
      titleTextStyle: CluvoTheme.heading(context: context, fontSize: 20),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      actionsPadding: EdgeInsets.fromLTRB(16, 4, 16, short ? 8 : 16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: CluvoTheme.error.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              AppIcons.eventBusy,
              size: 20,
              color: CluvoTheme.error,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              widget.rescheduled
                  ? 'Can\'t attend the new date?'
                  : 'Cancel registration?',
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Your registration will be cancelled. The ticket cannot be used at the door afterwards.',
                    style: TextStyle(fontSize: 14),
                  ),
                  if (paid > 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.cluvoChipFill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'You will be refunded',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.cluvoTextSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatRupees(expectedRefund),
                            style: TextStyle(
                              fontSize: CluvoTheme.responsiveHeadingSize(
                                context,
                                20,
                              ),
                              fontWeight: FontWeight.w600,
                              color: CluvoTheme.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Platform fee ${formatRupees(feeKept)} is not refundable on self-cancel.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.3,
                              color: context.cluvoTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Cancellation and refund policy · v$transactionPolicyVersion',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      cancellationPolicyText,
                      style: TextStyle(fontSize: 12, color: CluvoTheme.muted),
                    ),
                  ],
                  if (short) tick,
                ],
              ),
            ),
          ),
          if (!short) tick,
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Keep registration'),
        ),
        FilledButton(
          onPressed: _acknowledged
              ? () => Navigator.of(context).pop(true)
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: CluvoTheme.error,
            foregroundColor: Colors.white,
            disabledBackgroundColor: CluvoTheme.disabledFill,
            disabledForegroundColor: CluvoTheme.muted,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(paid > 0 ? 'Cancel & refund' : 'Cancel booking'),
        ),
      ],
    );
  }
}

/// Message shown after an unclear checkout result. Deliberately never calls a
/// pending/uncaptured payment "failed": a debited amount can still confirm
/// moments later via the webhook or the reconcile job.
String paymentStatusMessage({
  required String? status,
  required String? failureReason,
  required String? refundStatus,
}) {
  if (status == 'success') {
    return 'Payment received — we are confirming your booking. It will appear in Your tickets shortly.';
  }
  if (refundStatus != null && refundStatus != 'failed') {
    return refundStatus == 'processed'
        ? 'This payment was refunded. Check your payment details for the refund status.'
        : 'A refund for this payment is being processed. Check your payment details for the latest status.';
  }
  if (status == 'refunded') {
    return 'This payment was refunded. Check your payment details for the refund status.';
  }
  if (failureReason == 'event_cancelled') {
    return 'This event was cancelled while you were paying. Your money will be refunded automatically.';
  }
  if (failureReason == 'capacity_full') {
    return 'This event just sold out. Your money will be refunded automatically.';
  }
  if (failureReason == 'registration_cancelled') {
    return 'Your booking was cancelled before the payment completed. If money was debited, it will be refunded automatically.';
  }
  if (status == 'pending' || status == null) {
    return 'We have not received confirmation from the bank yet. If money was debited, your booking will confirm automatically — check Your tickets in a few minutes.';
  }
  return 'Payment failed. Try again.';
}

/// True only when the payment is definitively failed with no automatic refund
/// on the way — the single case a red "failed" banner is accurate. Success,
/// pending, refunded, and auto-refund states (capacity_full / event_cancelled /
/// registration_cancelled) are informational, never a customer-facing failure.
bool isPaymentHardFailure({
  required String? status,
  required String? failureReason,
  required String? refundStatus,
}) {
  return status == 'failed' &&
      failureReason == null &&
      (refundStatus == null || refundStatus == 'failed');
}

/// White circular floating control used over the event hero photo.
/// The whole poster, over a dimmed, soft copy of itself that fills the sides.
class _HeroPoster extends StatelessWidget {
  const _HeroPoster({
    required this.url,
    required this.fallback,
    required this.bottom,
  });

  final String url;
  final Widget fallback;

  /// Height covered by the page's rounded edge.
  final double bottom;

  @override
  Widget build(BuildContext context) => CachedNetworkImage(
    imageUrl: url,
    placeholder: (_, _) => fallback,
    errorWidget: (_, _, _) => fallback,
    imageBuilder: (_, image) => Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: CluvoTheme.ink),
        // Decoded a few pixels wide: soft without a costly blur.
        Image(
          image: ResizeImage(image, width: 12),
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          color: Colors.black38,
          colorBlendMode: BlendMode.darken,
        ),
        Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: Image(image: image, fit: BoxFit.contain),
        ),
      ],
    ),
  );
}

class _HeroCircleButton extends StatelessWidget {
  const _HeroCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: CluvoTheme.white,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 20, color: CluvoTheme.ink),
          ),
        ),
      ),
    );
  }
}

/// Takes the place of "Apply" while the server checks a coupon code.
class _CouponChecking extends StatelessWidget {
  const _CouponChecking();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: CluvoTheme.ink,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Checking…',
              style: CluvoTheme.body(
                fontWeight: FontWeight.w600,
                color: CluvoTheme.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
