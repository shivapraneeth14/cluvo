import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../supabase_client.dart';

Future<List<Map<String, dynamic>>> _fetchMyRegistrations() async {
  final session = supabase.auth.currentSession;
  if (session == null) return [];
  final res = await supabase
      .from('registrations')
      .select(
        '*, events!inner(title, start_date, end_date, status, price, location, image_url, communities!inner(name)), payments(status, refund_status, refund_claim_state, amount, refunded_amount, platform_fee, organizer_share))',
      )
      .eq('user_id', session.user.id)
      .order('registered_at', ascending: false);
  return (res as List).cast<Map<String, dynamic>>();
}

final myRegistrationsProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) => _fetchMyRegistrations(),
);

/// Columns a customer may read. The server refuses the whole request if it asks
/// for any other (such as Chigzo's own coupon cost), so never use `*` here.
const paymentColumns =
    'id, registration_id, amount, platform_fee, platform_fee_gst, '
    'organizer_share, base_ticket_amount, customer_ticket_amount, '
    'discount_amount, coupon_code_snapshot, status, refund_status, '
    'refund_claim_state, refund_claim_at, refunded_amount, razorpay_order_id, '
    'razorpay_payment_id, razorpay_refund_id, created_at, updated_at';

/// The same for refunds archived from an earlier booking.
const refundHistoryColumns =
    'id, payment_id, registration_id, amount, payment_amount, platform_fee, '
    'refund_amount, organizer_clawed, refund_status, razorpay_payment_id, '
    'razorpay_refund_id, source, created_at, updated_at';

/// The sale an archived refund belongs to: never changed by a later booking.
const refundSaleColumns =
    'payment_sales(gross_amount, platform_fee, platform_fee_gst, '
    'base_ticket_amount, customer_ticket_amount, discount_amount, '
    'coupon_code_snapshot, razorpay_order_id, captured_at)';

Future<List<Map<String, dynamic>>> _fetchMyPayments() async {
  final session = supabase.auth.currentSession;
  if (session == null) return [];
  final res = await supabase
      .from('payments')
      .select(
        '$paymentColumns, registrations!inner(user_id, status, deleted_at, events(title, start_date, status))',
      )
      .eq('registrations.user_id', session.user.id)
      .order('created_at', ascending: false);
  final payments = (res as List).cast<Map<String, dynamic>>();

  // A payment row is REUSED across cancel -> rebook cycles, so a previous
  // refund would vanish from this list once the row is re-quoted for a new
  // sale. The server archives every issued refund in payment_refund_history.
  List<Map<String, dynamic>> history = [];
  try {
    final hres = await withoutSaleIfMissing(
      (columns) => supabase
          .from('payment_refund_history')
          .select(
            '$columns, registrations!inner(user_id, status, deleted_at, events(title, start_date, status))',
          )
          .eq('registrations.user_id', session.user.id)
          .order('created_at', ascending: false),
    );
    history = (hres as List).cast<Map<String, dynamic>>();
  } catch (_) {
    // Table missing on older backends — list still works without history.
  }
  return mergePaymentHistory(payments, history);
}

/// Reads refund history with each refund's own sale, or without it on a backend
/// that does not have those columns yet.
Future<T> withoutSaleIfMissing<T>(
  Future<T> Function(String columns) read,
) async {
  try {
    return await read('$refundHistoryColumns, $refundSaleColumns');
  } on PostgrestException catch (e) {
    const missing = {'42P01', '42703', '42501', 'PGRST200', 'PGRST204', 'PGRST205'};
    if (!missing.contains(e.code)) rethrow;
    return read(refundHistoryColumns);
  }
}

/// An archived refund in the shape of a payment, with the figures of the sale it
/// belongs to. The payment row itself may already describe a newer booking.
Map<String, dynamic> refundHistoryAsPayment(Map<String, dynamic> h) {
  final sale = h['payment_sales'] as Map<String, dynamic>?;
  // A second payment for the same ticket: payment_amount is then the booking's
  // price, not what was received, and all of it goes back.
  final extra = h['source'] == 'extra_capture';
  final refund = h['refund_amount'] ?? h['amount'];
  return {
    ...h,
    'status': 'refunded',
    // A ₹0 record without a status is not proof that nothing was owed.
    'refund_status':
        h['refund_status'] ?? (refund == 0 ? 'pending' : 'processed'),
    'refund_recorded_at': h['created_at'],
    'refunded_amount': refund,
    'amount': extra
        ? refund
        : sale?['gross_amount'] ?? h['payment_amount'] ?? h['amount'],
    'platform_fee': extra ? null : sale?['platform_fee'] ?? h['platform_fee'],
    'platform_fee_gst': sale?['platform_fee_gst'],
    'base_ticket_amount': sale?['base_ticket_amount'],
    'customer_ticket_amount': sale?['customer_ticket_amount'],
    'discount_amount': sale?['discount_amount'],
    'coupon_code_snapshot': sale?['coupon_code_snapshot'],
    'razorpay_order_id': sale?['razorpay_order_id'],
    'created_at': sale?['captured_at'] ?? h['created_at'],
    'is_refund_history': true,
  };
}

/// True for a finished cancellation where the ticket itself had cost the customer
/// nothing (a 100% coupon), so there was nothing to send back. The server marks
/// that ₹0 refund 'processed' too. Only a recorded ₹0 counts: a missing amount, or
/// a refund that is pending or failed, does not.
bool hasNoRefundDue(Map<String, dynamic> p) {
  final amount = p['amount'] as num?;
  final fee = p['platform_fee'] as num?;
  return p['refund_status'] == 'processed' &&
      p['refunded_amount'] == 0 &&
      p['razorpay_refund_id'] == null &&
      p['razorpay_payment_id'] != null &&
      amount != null &&
      fee != null &&
      amount <= fee;
}

/// What the customer gets back, or null when there is no refund. A recorded
/// amount always counts, also ₹0. Without one: the ticket price if they were
/// issued a ticket (organizer_share set; the platform fee is kept), and
/// everything if the payment never became a booking.
num? refundAmountOf(Map<String, dynamic> p) {
  if (p['refund_status'] == null) return null;
  final recorded = p['refunded_amount'] as num?;
  if (recorded != null) return recorded;
  final amount = p['amount'] as num? ?? 0;
  final share = p['organizer_share'] as num?;
  if (share == null) return amount;
  final ticket = p['customer_ticket_amount'] as num?;
  if (ticket != null) return ticket;
  final fee = p['platform_fee'] as num?;
  return fee == null ? share : (amount - fee).clamp(0, amount);
}

/// When the booking was cancelled. The refund is recorded in the same step,
/// except when the organizer cancels the event: then the ticket goes first. A
/// later cancellation of a newer booking on the same registration is never
/// earlier.
DateTime? cancelledAtOf(Map<String, dynamic> p) {
  final reg = p['registrations'] as Map<String, dynamic>?;
  final times = [
    p['refund_recorded_at'] ?? p['refund_claim_at'],
    if (reg?['status'] == 'cancelled') reg?['deleted_at'],
  ].whereType<String>().map(DateTime.tryParse).nonNulls.toList()..sort();
  return times.firstOrNull;
}

/// "2 paid · 5 refunded · 2 cancelled with no refund due"
String paymentCounts(List<Map<String, dynamic>> payments) {
  final counts = <String, int>{};
  for (final p in payments) {
    final label = hasNoRefundDue(p)
        ? 'cancelled with no refund due'
        : switch ((p['refund_status'], p['status'])) {
            ('processed', _) => 'refunded',
            ('failed', _) => 'refund failed',
            (String _, _) => 'refund processing',
            (_, 'success') => 'paid',
            (_, 'refunded') => 'refunded',
            (_, 'failed') => 'failed',
            _ => 'pending',
          };
    counts[label] = (counts[label] ?? 0) + 1;
  }
  return [
    for (final label in const [
      'paid',
      'refunded',
      'cancelled with no refund due',
      'refund processing',
      'refund failed',
      'failed',
      'pending',
    ])
      if (counts[label] != null) '${counts[label]} $label',
  ].join(' · ');
}

/// One entry per transaction, newest first: the payment rows, plus each refund
/// of an earlier booking that the reused row no longer describes.
List<Map<String, dynamic>> mergePaymentHistory(
  List<Map<String, dynamic>> payments,
  List<Map<String, dynamic>> history,
) {
  // A live refund must hide only ITSELF from the archive, not every archived
  // refund on the same reused payment row.
  final liveCaptures = <Object>{
    for (final p in payments) ?p['razorpay_payment_id'] as String?,
  };
  final liveRefundIds = <Object>{
    for (final p in payments) ?p['razorpay_refund_id'] as String?,
  };
  final liveIdlessPayments = <Object>{
    for (final p in payments)
      if (p['refund_status'] != null && p['razorpay_refund_id'] == null)
        p['id'] as String,
  };
  final skippedIdless = <String>{};
  final byCapture = <String, Map<String, dynamic>>{};
  for (final h in history) {
    final capture = h['razorpay_payment_id'] as String?;
    if (capture != null && liveCaptures.contains(capture)) continue;
    final refundId = h['razorpay_refund_id'] as String?;
    if (refundId != null && liveRefundIds.contains(refundId)) continue;
    final paymentId = h['payment_id'] as String?;
    if (capture == null &&
        refundId == null &&
        paymentId != null &&
        liveIdlessPayments.contains(paymentId) &&
        skippedIdless.add(paymentId)) {
      continue;
    }
    // Several records of one payment stay one entry; a completed refund wins.
    final key = capture ?? 'record:${h['id']}';
    final kept = byCapture[key];
    if (kept == null ||
        (kept['refund_status'] != 'processed' &&
            h['refund_status'] == 'processed')) {
      byCapture[key] = h;
    }
  }

  final merged = [
    ...payments,
    for (final h in byCapture.values) refundHistoryAsPayment(h),
  ];
  merged.sort(
    (a, b) => (b['created_at'] as String? ?? '').compareTo(
      a['created_at'] as String? ?? '',
    ),
  );
  return merged;
}

/// The notifications that belong to one booking. Every booking on a reused
/// payment row carries the same payment id, so its refund id decides, and
/// otherwise the time between this booking and the next one.
List<Map<String, dynamic>> timelineOfBooking(
  List<Map<String, dynamic>> entries, {
  required String? capture,
  required String? refundId,
  required String? startedAt,
  required List<Map<String, dynamic>> sales,
}) {
  DateTime? at(Object? v) => v is String ? DateTime.tryParse(v) : null;
  final starts = [
    for (final s in sales) (s['razorpay_payment_id'], at(s['created_at'])),
  ];
  final own = capture == null
      ? null
      : starts.where((s) => s.$1 == capture).firstOrNull?.$2;
  final from = own ?? at(startedAt);
  final later =
      starts
          .map((s) => s.$2)
          .nonNulls
          .where((d) => from != null && d.isAfter(from))
          .toList()
        ..sort();
  final until = later.firstOrNull;
  return [
    for (final e in entries)
      if (() {
        final id = (e['payload'] as Map?)?['refund_id'];
        if (id != null && refundId != null) return id == refundId;
        final when = at(e['created_at']);
        if (when == null || from == null) return true;
        return !when.isBefore(from) && (until == null || when.isBefore(until));
      }())
        e,
  ];
}

final myPaymentsProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) => _fetchMyPayments(),
);
