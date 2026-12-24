import 'package:flutter/material.dart';
import 'theme.dart';
import 'widgets/ui/app_icons.dart';

/// Removes characters that would break a PostgREST `or(...)` filter string.
String sanitizeSearchQuery(String q) => q
    .replaceAll('\\', '')
    .replaceAll('%', '')
    .replaceAll(',', ' ')
    .replaceAll('(', ' ')
    .replaceAll(')', ' ')
    .trim();

DateTime? safeParseDate(String? iso) {
  if (iso == null || iso.isEmpty) return null;
  try {
    final dt = DateTime.parse(iso);
    return dt.isUtc ? dt.toLocal() : dt;
  } catch (_) {
    return null;
  }
}

DateTime? getParsedDate(Map<String, dynamic> map, String key) {
  if (map['_parsed_$key'] is DateTime) return map['_parsed_$key'] as DateTime;
  final parsed = safeParseDate(map[key] as String?);
  if (parsed != null) map['_parsed_$key'] = parsed;
  return parsed;
}

void preParseEventDates(List<Map<String, dynamic>> events) {
  for (final e in events) {
    getParsedDate(e, 'start_date');
    getParsedDate(e, 'end_date');
    getParsedDate(e, 'created_at');
  }
}

String formatDate(String? iso) {
  final dt = safeParseDate(iso);
  if (dt == null) return '';
  return '${dt.day}/${dt.month}/${dt.year}';
}

String formatDateTime(DateTime? dt) {
  if (dt == null) return '';
  final local = dt.isUtc ? dt.toLocal() : dt;
  return '${local.day}/${local.month}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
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

String formatTime(DateTime? dt) {
  if (dt == null) return '';
  final local = dt.isUtc ? dt.toLocal() : dt;
  final h12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  return '$h12:$minute ${local.hour < 12 ? 'AM' : 'PM'}';
}

String formatDayDate(String? iso) {
  final dt = safeParseDate(iso);
  if (dt == null) return '';
  return '${_weekdays[dt.weekday - 1]}, ${dt.day} ${_months[dt.month - 1]} ${dt.year} · ${formatTime(dt)}';
}

/// Uppercase "SAT 21 DEC · 7:00 PM" label used on discovery cards.
String formatEventDateBanner(DateTime value) {
  final dt = value.isUtc ? value.toLocal() : value;
  const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
  const months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];
  return '${weekdays[dt.weekday - 1]} ${dt.day} ${months[dt.month - 1]}'
      ' · ${formatTime(dt)}';
}

String formatDayDateRange(String? startIso, String? endIso) {
  final start = safeParseDate(startIso);
  if (start == null) return '';
  final base =
      '${_weekdays[start.weekday - 1]}, ${start.day} ${_months[start.month - 1]} ${start.year} · ${formatTime(start)}';
  final end = safeParseDate(endIso);
  if (end != null && end.isAfter(start)) {
    return '$base – ${formatTime(end)}';
  }
  return base;
}

/// "1.2k" style compact member count used on community cards.
String formatMemberCount(int value) {
  if (value < 1000) return '$value';
  final thousands = value / 1000;
  final text = thousands >= 10
      ? thousands.toStringAsFixed(0)
      : thousands.toStringAsFixed(1).replaceAll('.0', '');
  return '${text}k';
}

// ── Fee-on-top money math (all paise) ─────────────────────────────────────
// Mirrors supabase/functions/_shared/fees.ts — display fallback only.
//   net = round(original ticket price * commission_percent / 100)
//   gst = round(net * gst_percent / 100)  (currently 0%)
//   total charged = discounted ticket + net + gst
const num kDefaultCommissionPercent = 6;
const num kDefaultGstPercent = 0;

/// Platform fee charged to the customer for one ticket, in paise.
/// Pass the ORIGINAL ticket price (before coupon); the fee is never discounted.
int platformFeeTotal(
  int ticketPaise,
  num? commissionPercent, [
  num? gstPercent,
]) {
  final pct = commissionPercent ?? kDefaultCommissionPercent;
  final gstPct = gstPercent ?? kDefaultGstPercent;
  // Rates have two decimals, so whole numbers give the exact half-up result the server charges.
  int share(int paise, num percent) =>
      (paise * (percent * 100).round() + 5000) ~/ 10000;
  final net = share(ticketPaise, pct);
  return net + share(net, gstPct);
}

/// ₹ for a paise amount — omits decimals only when the value is whole.
String formatRupees(num paise) {
  final value = paise / 100;
  return value == value.roundToDouble()
      ? '₹${value.toStringAsFixed(0)}'
      : '₹${value.toStringAsFixed(2)}';
}

/// True when a payment row records money actually moving — a capture, a
/// refund, or a refund the provider is still working on.
///
/// Mirrors the backend rule that decides whether a cancelled registration may
/// be silently reused (`supabase/functions/_shared/payments.ts`:
/// `paymentNonRequotableReason` + `refundFieldsPresent`), so the app never
/// hides a booking the server still treats as financially live.
bool paymentHasMoneyTrail(Map<String, dynamic>? payment) {
  if (payment == null) return false;
  final status = payment['status'] as String?;
  if (status == 'success' || status == 'refunded') return true;
  if (payment['refund_status'] != null) return true;
  final claim = payment['refund_claim_state'] as String?;
  if (claim != null && claim != 'none') return true;
  final refunded = payment['refunded_amount'] as num?;
  return refunded != null && refunded > 0;
}

/// The payment embedded on a registration, tolerating both the object and
/// array shapes PostgREST returns for an embedded one-to-many relation.
Map<String, dynamic>? embeddedPayment(Map<String, dynamic> registration) {
  final raw = registration['payments'];
  if (raw is Map<String, dynamic>) return raw;
  if (raw is List && raw.isNotEmpty) {
    return raw.first as Map<String, dynamic>?;
  }
  return null;
}

/// A registration is *noise* only when it is an abandoned checkout: soft
/// deleted, the event itself not cancelled, and no money ever captured.
///
/// A cancelled booking with a refund — or a free-event booking the user
/// cancelled — is history the owner must keep seeing.
bool isAbandonedCheckout({
  required Map<String, dynamic> registration,
  required Map<String, dynamic>? payment,
  required Map<String, dynamic>? event,
}) {
  if (registration['deleted_at'] == null) return false;
  if (['cancelled', 'cancelling'].contains(event?['status'])) return false;
  if (paymentHasMoneyTrail(payment)) return false;
  if (payment == null) {
    // No payment row: a free-event booking the user cancelled stays visible;
    // a paid event whose order never started is an abandoned checkout.
    return ((event?['price'] as num?) ?? 0) > 0;
  }
  // A payment row exists but never succeeded (failed/pending): abandoned.
  return true;
}

Color regStatusColor(BuildContext context, String status) {
  switch (status) {
    case 'confirmed':
      return CluvoTheme.success;
    case 'attended':
      return CluvoTheme.plum;
    case 'cancelled':
      return context.cluvoTextSecondary;
    default:
      return CluvoTheme.warning;
  }
}

IconData regStatusIcon(String status) {
  switch (status) {
    case 'confirmed':
      return AppIcons.checkCircle;
    case 'attended':
      return AppIcons.star;
    case 'cancelled':
      return AppIcons.cancel;
    default:
      return AppIcons.time;
  }
}

Color payStatusColor(String status) {
  switch (status) {
    case 'success':
      return CluvoTheme.success;
    case 'refunded':
      return CluvoTheme.warning;
    case 'failed':
      return CluvoTheme.error;
    default:
      return CluvoTheme.warning;
  }
}

IconData payStatusIcon(String status) {
  switch (status) {
    case 'success':
      return AppIcons.checkCircle;
    case 'refunded':
      return AppIcons.refund;
    case 'failed':
      return AppIcons.alert;
    default:
      return AppIcons.time;
  }
}
