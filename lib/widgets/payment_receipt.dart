import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../utils.dart';
import 'dotted_divider.dart';
import 'ui/app_icons.dart';

/// Shown instead of "Refunded" when a cancelled booking had nothing to give back.
const noRefundDueLabel = 'Cancelled — No refund due';

class PaymentReceipt extends StatelessWidget {
  final String status;
  final String? refundStatus;
  final int amountPaise;
  final int? platformFeePaise;
  final int? feeGstPaise;
  final int? baseTicketPaise;
  final int? customerTicketPaise;
  final int? discountPaise;
  final String? couponCode;
  final int? refundedAmountPaise;

  /// A finished cancellation with nothing to give back (see hasNoRefundDue).
  final bool noRefundDue;
  final String? cancelledAtText;
  final String eventTitle;
  final String? eventImageUrl;
  final String? eventDateText;
  final String? paymentId;
  final String? refundId;
  final String? orderId;
  final String? createdAtText;
  final List<Map<String, dynamic>> timeline;

  const PaymentReceipt({
    super.key,
    required this.status,
    this.refundStatus,
    required this.amountPaise,
    this.platformFeePaise,
    this.feeGstPaise,
    this.baseTicketPaise,
    this.customerTicketPaise,
    this.discountPaise,
    this.couponCode,
    this.refundedAmountPaise,
    this.noRefundDue = false,
    this.cancelledAtText,
    required this.eventTitle,
    this.eventImageUrl,
    this.eventDateText,
    this.paymentId,
    this.refundId,
    this.orderId,
    this.createdAtText,
    this.timeline = const [],
  });

  static const _refundLabels = {
    'processed': 'Refunded',
    'pending': 'Refund processing',
    'queued': 'Refund queued',
    'requested': 'Refund requested',
    'failed': 'Refund failed',
  };

  bool get _isSuccess =>
      const ['success', 'confirmed', 'processed'].contains(status);
  bool get _isRefunded => const ['refunded', 'reversed'].contains(status);

  // The refund only actually completed when Razorpay processed it. The payment
  // row is marked status=refunded the moment a refund is issued, so gating the
  // "Refunded" title on refundStatus (not status) avoids a receipt that reads
  // "Refunded" while the refund row still says "processing".
  bool get _refundProcessed => refundStatus == 'processed' && !noRefundDue;
  bool get _refundFailed => refundStatus == 'failed';
  bool get _refunding =>
      refundStatus != null &&
      !noRefundDue &&
      refundStatus != 'processed' &&
      refundStatus != 'failed';

  @override
  Widget build(BuildContext context) {
    final color = noRefundDue
        ? CluvoTheme.muted
        : _refundProcessed
        ? CluvoTheme.warning
        : _isSuccess
        ? CluvoTheme.success
        : status == 'failed' || _refundFailed
        ? CluvoTheme.error
        : CluvoTheme.warning;
    final tint = noRefundDue
        ? CluvoTheme.milkyFill
        : _refundProcessed
        ? CluvoTheme.warningTint
        : _isSuccess
        ? CluvoTheme.successTint
        : status == 'failed' || _refundFailed
        ? CluvoTheme.dangerTint
        : CluvoTheme.warningTint;
    final icon = noRefundDue
        ? AppIcons.cancel
        : _refundProcessed
        ? AppIcons.refund
        : _isSuccess
        ? AppIcons.checkCircle
        : status == 'failed' || _refundFailed
        ? AppIcons.cancel
        : AppIcons.time;
    // A refunded row whose refund FAILED must never read "Refunded" — that
    // told customers money was coming back when the provider had refused it.
    final title = noRefundDue
        ? noRefundDueLabel
        : _refundProcessed
        ? 'Refunded'
        : _refundFailed
        ? 'Refund failed'
        : _isSuccess
        ? 'Payment Successful'
        : status == 'failed'
        ? 'Payment Failed'
        : _refunding
        ? 'Refund in progress'
        : _isRefunded
        ? 'Refunded'
        : 'Payment Pending';
    // When a refund exists, the headline figure is what the customer actually
    // gets back: the ticket price only for a confirmed booking (platform fee
    // kept), including when the organizer cancelled the event.
    // With nothing to give back it stays what they paid.
    final headlineAmount =
        (!noRefundDue && refundStatus != null && refundedAmountPaise != null)
        ? refundedAmountPaise!
        : amountPaise;

    return ListView(
      padding: CluvoTheme.inset(context, const EdgeInsets.all(16)),
      children: [
        Container(
          padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(18, 24, 18, 20)),
          decoration: _cardDecoration(context),
          child: Column(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: tint,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              SizedBox(height: CluvoTheme.gap(context, 14)),
              Text(
                title,
                style: CluvoTheme.body(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: CluvoTheme.muted,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                formatRupees(headlineAmount),
                style: CluvoTheme.heading(
                  context: context,
                  fontSize: 32,
                  height: 1.1,
                ),
              ),
              if (refundStatus != null) ...[
                const SizedBox(height: 6),
                Text(
                  noRefundDue
                      ? 'You paid only the platform fee of ${formatRupees(amountPaise)}, which is not refundable, so no refund is due.'
                      : _refundProcessed
                      ? 'Refunded to you'
                      : (_refunding ? 'Refund in progress' : 'Refund failed'),
                  textAlign: TextAlign.center,
                  style: CluvoTheme.body(
                    fontSize: 14,
                    color: CluvoTheme.muted,
                    height: 1.35,
                  ),
                ),
              ],
              SizedBox(height: CluvoTheme.gap(context, 18)),
              const DottedDivider(color: CluvoTheme.line),
              SizedBox(height: CluvoTheme.gap(context, 16)),
              _eventRow(context),
              SizedBox(height: CluvoTheme.gap(context, 16)),
              const DottedDivider(color: CluvoTheme.line),
              SizedBox(height: CluvoTheme.gap(context, 16)),
              _breakup(context),
              SizedBox(height: CluvoTheme.gap(context, 16)),
              const DottedDivider(color: CluvoTheme.line),
              SizedBox(height: CluvoTheme.gap(context, 16)),
              _details(context),
            ],
          ),
        ),
        if (timeline.isNotEmpty) ...[
          SizedBox(height: CluvoTheme.gap(context, 14)),
          Container(
            padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(18, 16, 18, 8)),
            decoration: _cardDecoration(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Activity',
                  style: CluvoTheme.heading(context: context, fontSize: 18),
                ),
                SizedBox(height: CluvoTheme.gap(context, 14)),
                _activity(context),
              ],
            ),
          ),
        ],
      ],
    );
  }

  BoxDecoration _cardDecoration(BuildContext context) {
    return BoxDecoration(
      color: CluvoTheme.white,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
    );
  }

  Widget _eventRow(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 48,
            height: 48,
            child: (eventImageUrl != null && eventImageUrl!.isNotEmpty)
                ? CachedNetworkImage(
                    imageUrl: eventImageUrl!,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => _eventThumbFallback(),
                    placeholder: (_, _) =>
                        const ColoredBox(color: CluvoTheme.lilac),
                  )
                : _eventThumbFallback(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eventTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: CluvoTheme.body(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: CluvoTheme.ink,
                  height: 1.3,
                ),
              ),
              if (eventDateText != null && eventDateText!.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  eventDateText!,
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
    );
  }

  Widget _eventThumbFallback() {
    return Container(
      color: CluvoTheme.lilac,
      alignment: Alignment.center,
      child: const Icon(
        AppIcons.ticket,
        color: CluvoTheme.plum,
        size: 24,
      ),
    );
  }

  Widget _breakup(BuildContext context) {
    final rows = <Widget>[];
    if (platformFeePaise != null) {
      final baseTicket = baseTicketPaise ?? (amountPaise - platformFeePaise!);
      final discount = discountPaise ?? 0;
      final customerTicket = customerTicketPaise ?? (amountPaise - platformFeePaise!);
      rows.add(_amountRow(context, 'Ticket price', formatRupees(baseTicket)));
      if (discount > 0) {
        rows.add(const SizedBox(height: 10));
        rows.add(
          _amountRow(
            context,
            'Coupon discount${couponCode != null ? ' ($couponCode)' : ''}',
            '− ${formatRupees(discount)}',
            muted: true,
          ),
        );
        rows.add(const SizedBox(height: 10));
        rows.add(
          _amountRow(
            context,
            'Discounted ticket',
            formatRupees(customerTicket),
            muted: true,
          ),
        );
      }
      rows.add(const SizedBox(height: 10));
      rows.add(
        _amountRow(
          context,
          'Platform fee (on original ticket price)',
          feeGstPaise != null && feeGstPaise! > 0
              ? '${formatRupees(platformFeePaise! - feeGstPaise!)} + GST ${formatRupees(feeGstPaise!)}'
              : formatRupees(platformFeePaise!),
          muted: true,
        ),
      );
    } else {
      rows.add(
        _amountRow(context, 'Amount', formatRupees(amountPaise), muted: true),
      );
    }
    return Column(
      children: [
        ...rows,
        const SizedBox(height: 12),
        const Divider(height: 1, color: CluvoTheme.line),
        const SizedBox(height: 12),
        _amountRow(context, 'Total', formatRupees(amountPaise), bold: true),
        if (refundStatus != null && refundedAmountPaise != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _amountRow(
              context,
              noRefundDue
                  ? 'Refund due'
                  : _refundProcessed
                  ? 'Refunded to you'
                  : _refundFailed
                  ? 'Refund (failed)'
                  : 'Refund (processing)',
              formatRupees(refundedAmountPaise!),
              bold: true,
            ),
          ),
      ],
    );
  }

  Widget _amountRow(
    BuildContext context,
    String label,
    String value, {
    bool bold = false,
    bool muted = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: CluvoTheme.body(
              fontSize: bold ? 16 : 13.5,
              fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
              color: muted ? CluvoTheme.muted : CluvoTheme.ink,
              height: 1.3,
            ),
          ),
        ),
        Text(
          value,
          style: CluvoTheme.body(
            fontSize: bold ? 16 : 13.5,
            fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
            color: muted ? CluvoTheme.muted : CluvoTheme.ink,
            height: 1.3,
          ),
        ),
      ],
    );
  }

  Widget _details(BuildContext context) {
    final r = <Widget>[];
    if (paymentId != null) r.add(_detailRow(context, 'Payment ID', paymentId!));
    if (refundId != null) r.add(_detailRow(context, 'Refund ID', refundId!));
    if (orderId != null) r.add(_detailRow(context, 'Order ID', orderId!));
    if (createdAtText != null) {
      r.add(_detailRow(context, 'Date', createdAtText!));
    }
    if (noRefundDue && (cancelledAtText ?? '').isNotEmpty) {
      r.add(_detailRow(context, 'Cancelled on', cancelledAtText!));
    }
    r.add(_statusRow(context, 'Status', _statusLabel()));
    if (refundStatus != null && !noRefundDue) {
      final label = _refundLabels[refundStatus] ?? refundStatus!;
      final value = (refundedAmountPaise != null && refundedAmountPaise! > 0)
          ? '$label · ${formatRupees(refundedAmountPaise!)}'
          : label;
      r.add(_statusRow(context, 'Refund', value));
    }
    return Column(
      children: [
        for (var i = 0; i < r.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          r[i],
        ],
      ],
    );
  }

  String _statusLabel() {
    if (noRefundDue) return 'Cancelled';
    // The row says refunded as soon as a refund is sent; the Refund row below
    // tells how far it is.
    if (_isRefunded) {
      return refundStatus == null || _refundProcessed ? 'Refunded' : 'Paid';
    }
    switch (status) {
      case 'success':
      case 'confirmed':
      case 'processed':
        return 'Success';
      case 'failed':
        return 'Failed';
      default:
        return 'Pending';
    }
  }

  Widget _detailRow(BuildContext context, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: CluvoTheme.body(
              fontSize: 14,
              color: CluvoTheme.muted,
              height: 1.35,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: CluvoTheme.body(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: CluvoTheme.ink,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusRow(BuildContext context, String label, String value) {
    final color = noRefundDue
        ? CluvoTheme.muted
        : _refundProcessed
        ? CluvoTheme.warning
        : _isSuccess
        ? CluvoTheme.success
        : status == 'failed'
        ? CluvoTheme.error
        : CluvoTheme.warning;
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: CluvoTheme.body(
              fontSize: 14,
              color: CluvoTheme.muted,
              height: 1.35,
            ),
          ),
        ),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            mainAxisSize: MainAxisSize.max,
            children: [
              Icon(
                noRefundDue
                    ? AppIcons.cancel
                    : _refundProcessed
                    ? AppIcons.refund
                    : _isSuccess
                    ? AppIcons.checkCircle
                    : status == 'failed'
                    ? AppIcons.cancel
                    : AppIcons.time,
                size: 14,
                color: color,
              ),
              const SizedBox(width: 4),
              Text(
                value,
                style: CluvoTheme.body(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: color,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _activity(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < timeline.length; i++)
          _activityEntry(
            context,
            timeline[i],
            isLast: i == timeline.length - 1,
          ),
      ],
    );
  }

  Widget _activityEntry(
    BuildContext context,
    Map<String, dynamic> entry, {
    required bool isLast,
  }) {
    final type = entry['type'] as String? ?? '';
    final body = entry['body'] as String? ?? '';
    final rawDate = entry['created_at'] as String?;
    final isCompleted = type == 'refund_completed';
    final isRefund = type.startsWith('refund_');
    final color = isCompleted
        ? CluvoTheme.success
        : isRefund
        ? CluvoTheme.warning
        : CluvoTheme.accent;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 4),
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    color: CluvoTheme.line,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 12 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    body,
                    style: CluvoTheme.body(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: CluvoTheme.ink,
                      height: 1.4,
                    ),
                  ),
                  if (rawDate != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      formatDateTime(safeParseDate(rawDate)),
                      style: CluvoTheme.body(
                        fontSize: 12,
                        color: CluvoTheme.muted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
