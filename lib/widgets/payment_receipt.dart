import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../utils.dart';
import 'dotted_divider.dart';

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
  final String eventTitle;
  final String? eventImageUrl;
  final String? eventDateText;
  final String? paymentId;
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
    required this.eventTitle,
    this.eventImageUrl,
    this.eventDateText,
    this.paymentId,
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
  bool get _refundProcessed => refundStatus == 'processed';
  bool get _refundFailed => refundStatus == 'failed';
  bool get _refunding =>
      refundStatus != null &&
      refundStatus != 'processed' &&
      refundStatus != 'failed';

  @override
  Widget build(BuildContext context) {
    final color = _refundProcessed
        ? CluvoTheme.warning
        : _isSuccess
        ? CluvoTheme.success
        : status == 'failed' || _refundFailed
        ? CluvoTheme.error
        : CluvoTheme.warning;
    final tint = _refundProcessed
        ? CluvoTheme.warningTint
        : _isSuccess
        ? CluvoTheme.successTint
        : status == 'failed' || _refundFailed
        ? CluvoTheme.dangerTint
        : CluvoTheme.warningTint;
    final icon = _refundProcessed
        ? Icons.replay_circle_filled_outlined
        : _isSuccess
        ? Icons.check_circle
        : status == 'failed' || _refundFailed
        ? Icons.cancel
        : Icons.schedule;
    // A refunded row whose refund FAILED must never read "Refunded" — that
    // told customers money was coming back when the provider had refused it.
    final title = _refundProcessed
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
    final headlineAmount = (refundStatus != null && refundedAmountPaise != null)
        ? refundedAmountPaise!
        : amountPaise;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 24, 18, 20),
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
              const SizedBox(height: 14),
              Text(
                title,
                style: CluvoTheme.body(
                  fontSize: 15,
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
                  fontSize: 34,
                  height: 1.1,
                  letterSpacing: -0.8,
                ),
              ),
              if (refundStatus != null) ...[
                const SizedBox(height: 6),
                Text(
                  _refundProcessed
                      ? 'Refunded to you'
                      : (_refunding ? 'Refund in progress' : 'Refund failed'),
                  style: CluvoTheme.body(
                    fontSize: 12.5,
                    color: CluvoTheme.muted,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              const DottedDivider(color: CluvoTheme.line),
              const SizedBox(height: 16),
              _eventRow(context),
              const SizedBox(height: 16),
              const DottedDivider(color: CluvoTheme.line),
              const SizedBox(height: 16),
              _breakup(context),
              const SizedBox(height: 16),
              const DottedDivider(color: CluvoTheme.line),
              const SizedBox(height: 16),
              _details(context),
            ],
          ),
        ),
        if (timeline.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            decoration: _cardDecoration(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Activity',
                  style: CluvoTheme.heading(context: context, fontSize: 17, letterSpacing: -0.3),
                ),
                const SizedBox(height: 14),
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
          borderRadius: BorderRadius.circular(10),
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
                  fontSize: 15,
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
                    fontSize: 12.5,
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
        Icons.local_activity_rounded,
        color: CluvoTheme.plum,
        size: 22,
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
      }
      rows.add(const SizedBox(height: 10));
      rows.add(
        _amountRow(
          context,
          'Discounted ticket',
          formatRupees(customerTicket),
          muted: true,
        ),
      );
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
              _refundProcessed ? 'Refunded to you' : 'Refund (processing)',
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
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: muted ? CluvoTheme.muted : CluvoTheme.ink,
              height: 1.3,
            ),
          ),
        ),
        Text(
          value,
          style: CluvoTheme.body(
            fontSize: bold ? 16 : 13.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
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
    if (orderId != null) r.add(_detailRow(context, 'Order ID', orderId!));
    if (createdAtText != null) {
      r.add(_detailRow(context, 'Date', createdAtText!));
    }
    r.add(_statusRow(context, 'Status', _statusLabel()));
    if (refundStatus != null) {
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
    if (_isRefunded) return 'Refunded';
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
              fontSize: 13,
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
              fontSize: 13,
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
    final color = _refundProcessed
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
              fontSize: 13,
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
                _refundProcessed
                    ? Icons.replay
                    : _isSuccess
                    ? Icons.check_circle
                    : status == 'failed'
                    ? Icons.cancel
                    : Icons.schedule,
                size: 14,
                color: color,
              ),
              const SizedBox(width: 4),
              Text(
                value,
                style: CluvoTheme.body(
                  fontSize: 13,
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
                      fontSize: 13.5,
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
                        fontSize: 11.5,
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
