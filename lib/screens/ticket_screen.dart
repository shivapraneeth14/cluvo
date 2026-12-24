import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../utils/load_error.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../utils/cancellation_terms.dart';
import '../widgets/events/rescheduled_banner.dart';
import '../utils.dart';
import '../widgets/ui/app_empty_state.dart';
import '../widgets/ui/app_icons.dart';

// Warm dashboard palette used by the chigzo-web ticket surfaces.
const _ink = CluvoTheme.ink;
const _muted = CluvoTheme.muted;
const _line = CluvoTheme.line;
const _page = CluvoTheme.paper;
const _soft = CluvoTheme.milkyFill;
const _accent = CluvoTheme.accentDeep;
const _green = CluvoTheme.success;
const _greenBg = CluvoTheme.successTint;
const _danger = CluvoTheme.error;
const _dangerBg = CluvoTheme.dangerTint;

enum _BadgeTone { green, danger, neutral }

class _Badge {
  final String label;
  final _BadgeTone tone;
  const _Badge(this.label, this.tone);
}

/// Mirrors registrationBadge() from apps/chigzo-web/src/lib/tickets.ts.
_Badge _registrationBadge(
  String status,
  String? eventStatus,
  String? refundStatus,
) {
  final refunding =
      refundStatus != null &&
      refundStatus != 'processed' &&
      refundStatus != 'failed';
  if (status == 'cancelled') {
    return _Badge(
      refunding ? 'Refund processing' : 'Cancelled',
      _BadgeTone.danger,
    );
  }
  if (status == 'expired') {
    return const _Badge('Payment not completed', _BadgeTone.neutral);
  }
  // Only a real check-in counts as attended, never the end of the event.
  if (status == 'attended') {
    return const _Badge('Attended', _BadgeTone.green);
  }
  if (eventStatus == 'cancelled' || eventStatus == 'cancelling') {
    return const _Badge('Event cancelled', _BadgeTone.danger);
  }
  if (status == 'pending') {
    return const _Badge('Pending', _BadgeTone.neutral);
  }
  return const _Badge('Confirmed', _BadgeTone.green);
}

class TicketScreen extends StatefulWidget {
  final String registrationId;

  const TicketScreen({super.key, required this.registrationId});

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  Map<String, dynamic>? _registration;
  String? _attendeeName;
  CancellationTerms? _terms;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await supabase
          .from('registrations')
          .select(
            '*, profiles(first_name, last_name), events(title, price, start_date, end_date, location, image_url, status, communities(name, community_avatar_url)), payments(amount)',
          )
          .eq('id', widget.registrationId)
          .single();
      if (!mounted) return;
      setState(() {
        _registration = res;
        _attendeeName = _nameFrom(res['profiles'] as Map<String, dynamic>?);
        _loading = false;
        _error = null;
      });
      await _loadTerms(res['event_id'] as String?);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        // No row means a missing ticket, shown as such below.
        _error = isMissing(e) ? null : loadErrorText(e);
        _loading = false;
      });
    }
  }

  Future<void> _loadTerms(String? eventId) async {
    if (eventId == null) return;
    try {
      final terms = CancellationTerms.parse(
        await supabase
            .rpc('my_cancellation_terms', params: {'p_event_id': eventId})
            .timeout(const Duration(seconds: 15)),
      );
      if (mounted) setState(() => _terms = terms);
    } catch (_) {
      // The ticket itself still shows the current date.
    }
  }

  String? _nameFrom(Map<String, dynamic>? profile) {
    if (profile == null) return null;
    final first = (profile['first_name'] as String?)?.trim() ?? '';
    final last = (profile['last_name'] as String?)?.trim() ?? '';
    final full = '$first $last'.trim();
    return full.isEmpty ? null : full;
  }

  void _backToTickets() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/profile/registrations');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _page,
      body: SafeArea(bottom: false, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2, color: _ink),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: AppEmptyState(
          icon: AppIcons.offline,
          title: 'Could not load your ticket',
          body: _error!,
          actionLabel: 'Retry',
          onAction: () {
            setState(() {
              _loading = true;
              _error = null;
            });
            _load();
          },
        ),
      );
    }
    if (_registration == null) {
      return const Center(
        child: AppEmptyState(
          icon: AppIcons.ticket,
          title: 'Ticket not found',
          body: 'This booking may have been removed.',
        ),
      );
    }

    final reg = _registration!;
    final event = reg['events'] as Map<String, dynamic>?;
    final community = event?['communities'] as Map<String, dynamic>?;
    final title = event?['title'] as String? ?? 'Event';
    final startDate = event?['start_date'] as String?;
    final location = (event?['location'] as String?)?.trim();
    final imageUrl = event?['image_url'] as String?;
    final communityName = community?['name'] as String?;
    final qrCode = (reg['qr_code'] as String?)?.trim();
    final regStatus = reg['status'] as String? ?? 'pending';
    final eventStatus = event?['status'] as String? ?? 'published';
    final price = (event?['price'] as num?) ?? 0;
    final paidPaise = embeddedPayment(reg)?['amount'] as num?;
    final eventId = (reg['event_id'] as String?) ?? (event?['id'] as String?);
    final userEmail = supabase.auth.currentUser?.email ?? '';

    final isEventCancelled =
        eventStatus == 'cancelled' || eventStatus == 'cancelling';
    final status = (regStatus == 'cancelled' || isEventCancelled)
        ? 'cancelled'
        : (regStatus == 'attended'
              ? 'attended'
              // Never treat an unknown or expired booking as a valid ticket.
              : (regStatus == 'confirmed' ? 'confirmed' : regStatus));
    final badge = _registrationBadge(status, eventStatus, null);
    final showQr = status == 'confirmed' && qrCode != null && qrCode.isNotEmpty;

    final attendee =
        _attendeeName ??
        (userEmail.isNotEmpty ? userEmail.split('@').first : 'Explorer');
    final bookingId = widget.registrationId.split('-').first.toUpperCase();

    final dayTime = formatDayDate(startDate);
    final parts = dayTime.split(' · ');
    final day = parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : '—';
    final time = parts.length > 1 ? parts.sublist(1).join(' · ') : '—';

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        final content = Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1232),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                wide ? 32 : 20,
                wide ? 54 : 20,
                wide ? 32 : 20,
                wide ? 90 : 40,
              ),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: _BackButton(onTap: _backToTickets),
                ),
                SizedBox(height: CluvoTheme.gap(context, 22)),
                _intro(),
                SizedBox(height: CluvoTheme.gap(context, 35)),
                if (_terms != null &&
                    _terms!.rescheduled &&
                    eventStatus == 'published' &&
                    (status == 'confirmed' || status == 'attended')) ...[
                  RescheduledBanner(
                    terms: _terms!,
                    paid: (paidPaise ?? 0) > 0,
                    // The event page asks for confirmation and shows the refund.
                    onCantAttend:
                        status == 'confirmed' &&
                            eventId != null &&
                            !cancellationIsClosed(
                              _terms,
                              _terms!.start,
                              DateTime.now(),
                            )
                        ? () => context.push('/events/$eventId')
                        : null,
                  ),
                  SizedBox(height: CluvoTheme.gap(context, 20)),
                ],
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 300,
                        child: _eventSummary(
                          title: title,
                          communityName: communityName,
                          imageUrl: imageUrl,
                          day: day,
                          time: time,
                          location: location,
                          badge: badge,
                          eventId: eventId,
                          wide: wide,
                        ),
                      ),
                      const SizedBox(width: 32),
                      Expanded(
                        child: _passCard(
                          badge: badge,
                          showQr: showQr,
                          qrCode: qrCode,
                          status: status,
                          attendee: attendee,
                          day: day,
                          time: time,
                          location: location,
                          price: price,
                          paidPaise: paidPaise,
                          bookingId: bookingId,
                          wide: wide,
                        ),
                      ),
                    ],
                  )
                else ...[
                  // On phones the pass comes first, then the event summary.
                  _passCard(
                    badge: badge,
                    showQr: showQr,
                    qrCode: qrCode,
                    status: status,
                    attendee: attendee,
                    day: day,
                    time: time,
                    location: location,
                    price: price,
                    paidPaise: paidPaise,
                    bookingId: bookingId,
                    wide: wide,
                  ),
                  SizedBox(height: CluvoTheme.gap(context, 18)),
                  _eventSummary(
                    title: title,
                    communityName: communityName,
                    imageUrl: imageUrl,
                    day: day,
                    time: time,
                    location: location,
                    badge: badge,
                    eventId: eventId,
                    wide: wide,
                  ),
                ],
              ],
            ),
          ),
        );
        return content;
      },
    );
  }

  Widget _intro() {
    final titleSize = CluvoTheme.responsiveHeadingSize(
      context,
      MediaQuery.sizeOf(context).width >= 1024 ? 44 : 32,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Your ticket'),
            ],
          ),
          style: TextStyle(
            fontFamily: CluvoTheme.bodyFamily,
            fontSize: titleSize,
            fontWeight: FontWeight.w600,
            height: 1.12,
            color: _ink,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Everything you need for the door.',
          style: TextStyle(
            fontFamily: CluvoTheme.bodyFamily,
            fontSize: 14,
            height: 1.5,
            color: _muted,
          ),
        ),
      ],
    );
  }

  Widget _eventSummary({
    required String title,
    required String? communityName,
    required String? imageUrl,
    required String day,
    required String time,
    required String? location,
    required _Badge badge,
    required String? eventId,
    required bool wide,
  }) {
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: wide ? 24 : 20,
        vertical: wide ? 25 : 20,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Eyebrow('Event', bottomGap: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                color: _soft,
                alignment: Alignment.center,
                child: hasImage
                    ? CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        placeholder: (_, _) => const _PinkTicketIcon(),
                        errorWidget: (_, _, _) => const _PinkTicketIcon(),
                      )
                    : const _PinkTicketIcon(),
              ),
            ),
          ),
          SizedBox(height: CluvoTheme.gap(context, 14)),
          Text(
            title,
            style: const TextStyle(
              fontFamily: CluvoTheme.bodyFamily,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              height: 1.3,
              color: _ink,
            ),
          ),
          if (communityName != null && communityName.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              communityName,
              style: const TextStyle(
                fontFamily: CluvoTheme.bodyFamily,
                fontSize: 12,
                height: 1.5,
                color: _muted,
              ),
            ),
          ],
          const SizedBox(height: 10),
          _TicketBadge(badge),
          SizedBox(height: CluvoTheme.gap(context, 16)),
          Container(
            padding: const EdgeInsets.only(top: 14),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: _line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _metaRow(AppIcons.events, '$day · $time'),
                const SizedBox(height: 8),
                _metaRow(
                  AppIcons.place,
                  (location != null && location.isNotEmpty)
                      ? location
                      : 'Venue TBA',
                ),
              ],
            ),
          ),
          if (eventId != null && eventId.isNotEmpty) ...[
            SizedBox(height: CluvoTheme.gap(context, 16)),
            _secondaryButton(
              'View event',
              () => context.push('/events/$eventId'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metaRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 14, color: _muted),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontFamily: CluvoTheme.bodyFamily,
              fontSize: 12,
              height: 1.5,
              color: _muted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _secondaryButton(String label, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: CluvoTheme.line),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: CluvoTheme.bodyFamily,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _ink,
            ),
          ),
        ),
      ),
    );
  }

  Widget _passCard({
    required _Badge badge,
    required bool showQr,
    required String? qrCode,
    required String status,
    required String attendee,
    required String day,
    required String time,
    required String? location,
    required num price,
    required num? paidPaise,
    required String bookingId,
    required bool wide,
  }) {
    final qrSize = wide ? 224.0 : CluvoTheme.fit(context, 184, 204);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: wide ? 30 : 16,
        vertical: wide ? 27 : 20,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _Eyebrow('Ticket', bottomGap: 0),
              const Spacer(),
              _TicketBadge(badge),
            ],
          ),
          if (showQr) ...[
            SizedBox(height: CluvoTheme.gap(context, 22)),
            Center(
              child: Container(
                width: qrSize,
                height: qrSize,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: _line),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: QrImageView(
                  data: qrCode!,
                  version: QrVersions.auto,
                  backgroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Color(0xFF111111),
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Color(0xFF111111),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Show this at the door to check in.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: CluvoTheme.bodyFamily,
                fontSize: 12,
                height: 1.5,
                color: _muted,
              ),
            ),
          ] else ...[
            SizedBox(height: CluvoTheme.gap(context, 22)),
            _statusNote(status),
          ],
          SizedBox(height: CluvoTheme.gap(context, 18)),
          Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: _line)),
            ),
            child: Column(
              children: [
                _detailRow('Attendee', attendee),
                _detailRow('Date', day),
                _detailRow('Time', time),
                _detailRow(
                  'Venue',
                  (location != null && location.isNotEmpty)
                      ? location
                      : 'Venue TBA',
                ),
                _detailRow(
                  paidPaise == null ? 'Price' : 'Ticket price',
                  price > 0 ? formatRupees(price) : 'Free',
                ),
                if (paidPaise != null)
                  _detailRow('You paid', formatRupees(paidPaise)),
                _detailRow('Booking ID', bookingId, tabular: true, last: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusNote(String status) {
    final (Color bg, Color fg, IconData icon, String text) = switch (status) {
      'attended' => (
        _greenBg,
        _green,
        AppIcons.checkCircle,
        'Checked in — thanks for coming!',
      ),
      'cancelled' => (
        _dangerBg,
        _danger,
        AppIcons.cancel,
        'This ticket was cancelled.',
      ),
      'confirmed' => (
        _soft,
        _muted,
        AppIcons.time,
        "Your QR code isn't ready yet.",
      ),
      _ => (_soft, _muted, AppIcons.time, 'Payment is still being confirmed.'),
    };
    return Container(
      padding: CluvoTheme.inset(context, const EdgeInsets.all(18)),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: CluvoTheme.bodyFamily,
                fontSize: 14,
                height: 1.5,
                color: _ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(
    String label,
    String value, {
    bool tabular = false,
    bool last = false,
  }) {
    return Container(
      padding: EdgeInsets.only(top: 13, bottom: last ? 0 : 13),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: _line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: CluvoTheme.bodyFamily,
              fontSize: 14,
              height: 1.5,
              color: _muted,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: CluvoTheme.bodyFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.5,
                letterSpacing: tabular ? 0.04 * 13 : null,
                fontFeatures: tabular
                    ? const [FontFeature.tabularFigures()]
                    : null,
                color: _ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border.all(color: _line),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.back, size: 14, color: _ink),
              SizedBox(width: 8),
              Text(
                'Back to tickets',
                style: TextStyle(
                  fontFamily: CluvoTheme.bodyFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text, {required this.bottomGap});

  final String text;
  final double bottomGap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottomGap),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: CluvoTheme.bodyFamily,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          height: 1.3,
          color: _ink,
        ),
      ),
    );
  }
}

class _PinkTicketIcon extends StatelessWidget {
  const _PinkTicketIcon();

  @override
  Widget build(BuildContext context) {
    return const Icon(AppIcons.ticket, size: 28, color: _accent);
  }
}

class _TicketBadge extends StatelessWidget {
  const _TicketBadge(this.badge);

  final _Badge badge;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (badge.tone) {
      _BadgeTone.green => (_greenBg, _green),
      _BadgeTone.danger => (_dangerBg, _danger),
      _BadgeTone.neutral => (_soft, _muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        badge.label,
        style: TextStyle(
          fontFamily: CluvoTheme.bodyFamily,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          height: 1.3,
          color: fg,
        ),
      ),
    );
  }
}
