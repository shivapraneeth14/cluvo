import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../utils/load_error.dart';
import '../providers/activity_provider.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/list_page_scaffold.dart';
import '../widgets/ui/app_empty_state.dart';
import '../widgets/ui/app_skeleton.dart';
import '../widgets/ui/app_icons.dart';

class MyPaymentsScreen extends ConsumerWidget {
  const MyPaymentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myPaymentsProvider);

    return ListPageScaffold(
      title: 'Payment history',
      onRefresh: () async {
        ref.invalidate(myPaymentsProvider);
        await ref.read(myPaymentsProvider.future);
      },
      child: async.when(
        data: (payments) {
          if (payments.isEmpty) {
            return AppEmptyState(
              icon: AppIcons.card,
              iconColor: CluvoTheme.accent,
              title: 'No payments yet',
              body:
                  'When you book a paid event, your payment history will '
                  'appear here.',
              actionLabel: 'Browse events',
              onAction: () => context.go('/events'),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SummaryCard(payments: payments),
              SizedBox(height: CluvoTheme.gap(context, 18)),
              for (final p in payments) _buildPayCard(context, p),
            ],
          );
        },
        loading: () => const _PaymentsSkeleton(),
        error: (e, _) => AppEmptyState(
          icon: AppIcons.offline,
          title: 'Could not load payments',
          body: loadErrorText(e),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(myPaymentsProvider),
        ),
      ),
    );
  }

  Widget _buildPayCard(BuildContext context, Map<String, dynamic> p) {
    final reg = p['registrations'] as Map<String, dynamic>?;
    final ev = reg?['events'] as Map<String, dynamic>?;
    final title = ev?['title'] as String? ?? 'Unknown Event';
    final amount = (p['amount'] as num?)?.toDouble() ?? 0;
    final organizerShare = (p['organizer_share'] as num?)?.toDouble();
    final refundedAmount = (p['refunded_amount'] as num?)?.toDouble();
    final status = p['status'] as String? ?? 'pending';
    final refundStatus = p['refund_status'] as String?;
    final date = (status == 'success' || status == 'refunded')
        ? (p['updated_at'] as String? ?? p['created_at'] as String?)
        : (p['created_at'] as String?);
    final paymentId = p['id'] as String?;
    final isHistory = p['is_refund_history'] == true;

    // A refunded row shows what the buyer gets back, not the gross payment:
    // the recorded refund when we have it; otherwise the ticket price
    // (organizer_share) if they were issued a ticket — the platform fee is kept
    // for a self-cancel and an organizer-cancelled event alike; a never-confirmed
    // capture (organizer_share null) is refunded in full.
    var displayAmount = amount;
    if (refundStatus != null && refundStatus != 'failed') {
      if (refundedAmount != null && refundedAmount > 0) {
        displayAmount = refundedAmount;
      } else if (organizerShare != null) {
        displayAmount = organizerShare;
      }
    }

    final refundLabels = {
      'processed': 'Refunded',
      'pending': 'Refund initiated',
      'queued': 'Refund queued',
      'requested': 'Refund requested',
      'failed': 'Refund failed',
    };
    final refundLabel = refundStatus != null
        ? refundLabels[refundStatus]
        : null;
    final chipLabel =
        refundLabel ?? status[0].toUpperCase() + status.substring(1);
    final (chipBg, chipFg) = _chipColors(status, refundStatus, refundLabel);

    final dateLine = [
      if (date != null) formatDate(date),
      if (isHistory) 'Previous refund',
    ].whereType<String>().join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          // An archived refund points at a payment row that has since been
          // reused for a NEW sale — navigate to its immutable refund history
          // detail view.
          onTap: paymentId != null
              ? () => context.push(isHistory ? '/refunds/$paymentId' : '/payments/$paymentId')
              : null,
          child: Padding(
            padding: CluvoTheme.inset(context, const EdgeInsets.all(14)),
            child: Row(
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
                      if (dateLine.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          dateLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CluvoTheme.body(
                            fontSize: 14,
                            color: CluvoTheme.muted,
                            height: 1.3,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: chipBg,
                          borderRadius: BorderRadius.circular(
                            CluvoTheme.radiusPill,
                          ),
                        ),
                        child: Text(
                          chipLabel,
                          style: CluvoTheme.body(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: chipFg,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      displayAmount == 0
                          ? 'Free'
                          : formatRupees(displayAmount),
                      style: CluvoTheme.heading(fontSize: 16),
                    ),
                    if (paymentId != null) ...[
                      const SizedBox(height: 10),
                      const Icon(
                        AppIcons.chevronRight,
                        size: 20,
                        color: CluvoTheme.muted,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  (Color, Color) _chipColors(
    String status,
    String? refundStatus,
    String? refundLabel,
  ) {
    if (refundLabel != null) {
      if (refundStatus == 'failed') {
        return (CluvoTheme.dangerTint, CluvoTheme.error);
      }
      if (refundStatus == 'processed') {
        return (CluvoTheme.successTint, CluvoTheme.success);
      }
      return (CluvoTheme.warningTint, CluvoTheme.warning);
    }
    if (status == 'success') {
      return (CluvoTheme.successTint, CluvoTheme.success);
    }
    if (status == 'failed') {
      return (CluvoTheme.dangerTint, CluvoTheme.error);
    }
    return (CluvoTheme.milkyFill, CluvoTheme.muted);
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.payments});

  final List<Map<String, dynamic>> payments;

  @override
  Widget build(BuildContext context) {
    final latest = payments.first;
    final reg = latest['registrations'] as Map<String, dynamic>?;
    final ev = reg?['events'] as Map<String, dynamic>?;
    final latestTitle = ev?['title'] as String? ?? 'Unknown Event';
    final latestAmount = (latest['amount'] as num?) ?? 0;
    final status = latest['status'] as String? ?? 'pending';
    final date = (latest['updated_at'] as String? ?? latest['created_at'] as String?);
    final statusLabel = latest['refund_status'] == 'processed'
        ? 'Refunded'
        : latest['refund_status'] != null
        ? 'Refund initiated'
        : (status == 'success'
              ? 'Paid'
              : status[0].toUpperCase() + status.substring(1));
    final lastLine = [
      'Last payment: ${formatRupees(latestAmount)} · $latestTitle',
      [
        if (date != null) formatDate(date),
        statusLabel,
      ].join(' · '),
    ];

    return Container(
      width: double.infinity,
      padding: CluvoTheme.inset(context, const EdgeInsets.all(18)),
      decoration: BoxDecoration(
        color: CluvoTheme.ink,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${payments.length} '
            '${payments.length == 1 ? 'payment' : 'payments'}',
            style: CluvoTheme.heading(
              context: context,
              fontSize: 24,
              color: CluvoTheme.white,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          for (final line in lastLine)
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CluvoTheme.body(
                fontSize: 14,
                color: CluvoTheme.white.withValues(alpha: 0.82),
                height: 1.45,
              ),
            ),
        ],
      ),
    );
  }
}

class _PaymentsSkeleton extends StatelessWidget {
  const _PaymentsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const AppSkeleton(
          height: 104,
          radius: CluvoTheme.radiusCard,
          width: double.infinity,
        ),
        SizedBox(height: CluvoTheme.gap(context, 18)),
        for (var i = 0; i < 4; i++) ...[
          const AppSkeleton(
            height: 112,
            radius: CluvoTheme.radiusCard,
            width: double.infinity,
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
