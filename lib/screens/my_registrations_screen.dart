import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/activity_provider.dart';
import '../theme.dart';
import '../utils.dart';

// Warm dashboard palette shared with the chigzo-web tickets surfaces.
const _ink = Color(0xFF171717);
const _muted = Color(0xFF77736F);
const _line = Color(0xFFE9E7E5);
const _page = Color(0xFFFAF9F8);
const _soft = Color(0xFFF5F1F2);
const _pink = Color(0xFFE91E73);
const _green = Color(0xFF17734B);
const _greenBg = Color(0xFFEAF7EF);
const _danger = Color(0xFFC72E56);
const _dangerBg = Color(0xFFFBE9EF);

enum _Tone { green, danger, neutral }

class _BadgeData {
  final String label;
  final _Tone tone;
  const _BadgeData(this.label, this.tone);
}

_BadgeData _registrationBadge(
  String status,
  String? eventStatus,
  String? refundStatus,
) {
  final refunding =
      refundStatus != null &&
      refundStatus != 'processed' &&
      refundStatus != 'failed';
  if (status == 'cancelled') {
    return _BadgeData(
      refunding ? 'Refund processing' : 'Cancelled',
      _Tone.danger,
    );
  }
  if (status == 'expired') {
    return const _BadgeData('Payment not completed', _Tone.neutral);
  }
  // Only a real check-in counts as attended, never the end of the event.
  if (status == 'attended') {
    return const _BadgeData('Attended', _Tone.green);
  }
  if (eventStatus == 'cancelled' || eventStatus == 'cancelling') {
    return const _BadgeData('Event cancelled', _Tone.danger);
  }
  if (status == 'pending') {
    return const _BadgeData('Pending', _Tone.neutral);
  }
  return const _BadgeData('Confirmed', _Tone.green);
}

enum _TicketTab { upcoming, past, cancelled }

_TicketTab _ticketTab(Map<String, dynamic> reg, DateTime now) {
  if (['cancelled', 'expired'].contains(reg['status'])) {
    return _TicketTab.cancelled;
  }
  final events = reg['events'] as Map<String, dynamic>?;
  if (['cancelled', 'cancelling'].contains(events?['status'])) {
    return _TicketTab.cancelled;
  }
  // A running event is still current: its ticket is needed at the door.
  final end = safeParseDate(
    (events?['end_date'] ?? events?['start_date']) as String?,
  );
  if (end != null && end.isBefore(now)) return _TicketTab.past;
  return _TicketTab.upcoming;
}

class MyRegistrationsScreen extends ConsumerStatefulWidget {
  const MyRegistrationsScreen({super.key});

  @override
  ConsumerState<MyRegistrationsScreen> createState() =>
      _MyRegistrationsScreenState();
}

class _MyRegistrationsScreenState extends ConsumerState<MyRegistrationsScreen> {
  _TicketTab _tab = _TicketTab.upcoming;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myRegistrationsProvider);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 760;
    final titleSize = CluvoTheme.responsiveHeadingSize(context, wide ? 46 : 36);

    return Scaffold(
      backgroundColor: _page,
      body: SafeArea(
        bottom: false,
        child: async.when(
          data: (registrations) {
            final visible = registrations.where((r) {
              final events = r['events'] as Map<String, dynamic>?;
              return !isAbandonedCheckout(
                registration: r,
                payment: embeddedPayment(r),
                event: events,
              );
            }).toList();

            final now = DateTime.now();
            final counts = {
              for (final tab in _TicketTab.values)
                tab: visible.where((r) => _ticketTab(r, now) == tab).length,
            };
            final current = visible
                .where((r) => _ticketTab(r, now) == _tab)
                .toList();

            return Center(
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
                      child: _BackButton(
                        onTap: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/profile');
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(text: 'Your tickets'),
                          TextSpan(
                            text: '.',
                            style: TextStyle(color: _pink, fontSize: titleSize),
                          ),
                        ],
                      ),
                      style: TextStyle(
                        fontFamily: CluvoTheme.bodyFamily,
                        fontSize: titleSize,
                        fontWeight: FontWeight.w700,
                        height: 1.12,
                        letterSpacing: -2.0,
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
                    const SizedBox(height: 35),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 300,
                            child: _summaryCard(visible.length, counts),
                          ),
                          const SizedBox(width: 32),
                          Expanded(
                            child: _mainCard(
                              visible: current,
                              counts: counts,
                              wide: wide,
                            ),
                          ),
                        ],
                      )
                    else ...[
                      _summaryCard(visible.length, counts),
                      const SizedBox(height: 18),
                      _mainCard(visible: current, counts: counts, wide: wide),
                    ],
                  ],
                ),
              ),
            );
          },
          loading: () => const Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2, color: _ink),
            ),
          ),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_rounded, size: 40, color: _muted),
                  const SizedBox(height: 12),
                  const Text(
                    'Could not load your tickets.',
                    style: TextStyle(
                      fontFamily: CluvoTheme.bodyFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$e',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: CluvoTheme.bodyFamily,
                      fontSize: 12,
                      color: _muted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _inkButton(
                    'Retry',
                    () => ref.invalidate(myRegistrationsProvider),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _summaryCard(int total, Map<_TicketTab, int> counts) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 25),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'TICKETS',
            style: TextStyle(
              fontFamily: CluvoTheme.bodyFamily,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.3,
              height: 1.3,
              color: _ink,
            ),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${counts[_TicketTab.upcoming]}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.7,
                    color: _ink,
                  ),
                ),
                const TextSpan(
                  text: '  upcoming',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0,
                    color: _muted,
                  ),
                ),
              ],
            ),
            style: const TextStyle(
              fontFamily: CluvoTheme.bodyFamily,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${counts[_TicketTab.past]} past · '
            '${counts[_TicketTab.cancelled]} cancelled',
            style: const TextStyle(
              fontFamily: CluvoTheme.bodyFamily,
              fontSize: 11,
              height: 1.5,
              color: _muted,
            ),
          ),
          const SizedBox(height: 16),
          _whiteButton('Browse events', () => context.go('/events')),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.only(top: 20),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: _line)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total tickets',
                  style: TextStyle(
                    fontFamily: CluvoTheme.bodyFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _muted,
                  ),
                ),
                Text(
                  '$total',
                  style: const TextStyle(
                    fontFamily: CluvoTheme.bodyFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mainCard({
    required List<Map<String, dynamic>> visible,
    required Map<_TicketTab, int> counts,
    required bool wide,
  }) {
    final tabLabel = switch (_tab) {
      _TicketTab.upcoming => 'upcoming',
      _TicketTab.past => 'past',
      _TicketTab.cancelled => 'cancelled',
    };
    final emptyTitle = switch (_tab) {
      _TicketTab.upcoming => 'No upcoming tickets',
      _TicketTab.past => 'No past tickets',
      _TicketTab.cancelled => 'No cancelled tickets',
    };
    final emptyBody = switch (_tab) {
      _TicketTab.upcoming => "Book an event and it'll show up here.",
      _TicketTab.past => "Events you've attended will appear here.",
      _TicketTab.cancelled => 'Cancelled bookings will appear here.',
    };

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'YOUR TICKETS',
                style: TextStyle(
                  fontFamily: CluvoTheme.bodyFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                  height: 1.3,
                  color: _ink,
                ),
              ),
              const Spacer(),
              Text(
                '${counts[_tab]} $tabLabel',
                style: const TextStyle(
                  fontFamily: CluvoTheme.bodyFamily,
                  fontSize: 12,
                  height: 1.5,
                  color: _muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 3,
            runSpacing: 3,
            children: [
              _tabChip('Upcoming', _TicketTab.upcoming, counts),
              _tabChip('Past', _TicketTab.past, counts),
              _tabChip('Cancelled', _TicketTab.cancelled, counts),
            ],
          ),
          const SizedBox(height: 22),
          if (visible.isEmpty)
            _emptyState(emptyTitle, emptyBody)
          else
            Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _TicketRow(registration: visible[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _tabChip(String label, _TicketTab tab, Map<_TicketTab, int> counts) {
    final active = _tab == tab;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _tab = tab),
      child: Container(
        constraints: BoxConstraints(
          minHeight: CluvoTheme.scaledMinHeight(context, 34),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? _ink : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: CluvoTheme.bodyFamily,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : _muted,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${counts[tab]}',
              style: TextStyle(
                fontFamily: CluvoTheme.bodyFamily,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: active
                    ? Colors.white.withValues(alpha: 0.72)
                    : _muted.withValues(alpha: 0.72),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(String title, String body) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFE2E2DE)),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0F6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.confirmation_number_outlined,
              size: 22,
              color: _pink,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontFamily: CluvoTheme.bodyFamily,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: CluvoTheme.bodyFamily,
              fontSize: 12.5,
              height: 1.5,
              color: _muted,
            ),
          ),
          const SizedBox(height: 16),
          _inkButton('Explore events', () => context.go('/events')),
        ],
      ),
    );
  }

  Widget _inkButton(String label, VoidCallback onTap) {
    return Material(
      color: _ink,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: CluvoTheme.bodyFamily,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _whiteButton(String label, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFD9D5D2)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: CluvoTheme.bodyFamily,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _TicketRow extends StatelessWidget {
  const _TicketRow({required this.registration});

  final Map<String, dynamic> registration;

  @override
  Widget build(BuildContext context) {
    final events = registration['events'] as Map<String, dynamic>?;
    final payment = embeddedPayment(registration);
    final title = events?['title'] as String? ?? 'Unknown Event';
    final startIso = events?['start_date'] as String?;
    final eventsStatus = events?['status'] as String?;
    final locationRaw = (events?['location'] as String?)?.trim();
    final community = events?['communities'] as Map<String, dynamic>?;
    final communityName = (community?['name'] as String?)?.trim();
    final location = (locationRaw != null && locationRaw.isNotEmpty)
        ? locationRaw
        : (communityName != null && communityName.isNotEmpty
              ? communityName
              : 'Venue TBA');
    final imageUrl = events?['image_url'] as String?;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final status = registration['status'] as String? ?? 'pending';
    final refundStatus = payment?['refund_status'] as String?;
    final badge = _registrationBadge(status, eventsStatus, refundStatus);
    final paymentAmount = payment?['amount'] as num?;
    final priceText = paymentAmount != null && paymentAmount > 0
        ? formatRupees(paymentAmount)
        : 'Free';
    final dayTime = formatDayDate(startIso);
    final parts = dayTime.split(' · ');
    final day = parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : '';
    final time = parts.length > 1 ? parts.sublist(1).join(' · ') : '';
    final metaLine = [day, time].where((s) => s.isNotEmpty).join(' · ');

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: () => context.push('/ticket/${registration['id']}'),
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: _line),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Container(
                  width: 60,
                  height: 60,
                  color: _soft,
                  alignment: Alignment.center,
                  child: hasImage
                      ? CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          width: 60,
                          height: 60,
                          placeholder: (_, _) => const Icon(
                            Icons.confirmation_number_outlined,
                            size: 26,
                            color: _pink,
                          ),
                          errorWidget: (_, _, _) => const Icon(
                            Icons.confirmation_number_outlined,
                            size: 26,
                            color: _pink,
                          ),
                        )
                      : const Icon(
                          Icons.confirmation_number_outlined,
                          size: 26,
                          color: _pink,
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: CluvoTheme.bodyFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.15,
                        height: 1.3,
                        color: _ink,
                      ),
                    ),
                    if (metaLine.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        metaLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: CluvoTheme.bodyFamily,
                          fontSize: 12,
                          height: 1.4,
                          color: _muted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: _muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: CluvoTheme.bodyFamily,
                              fontSize: 12,
                              height: 1.4,
                              color: _muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Badge + price live under the title instead of in a
                    // fixed right-hand column, which used to leave ~33 px for
                    // the event title at 320 dp once the badge was wide.
                    Row(
                      children: [
                        Flexible(child: _ListBadge(badge)),
                        const SizedBox(width: 8),
                        Text(
                          priceText,
                          maxLines: 1,
                          style: const TextStyle(
                            fontFamily: CluvoTheme.bodyFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right,
                size: 19,
                color: Color(0xFF9A9490),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListBadge extends StatelessWidget {
  const _ListBadge(this.badge);

  final _BadgeData badge;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (badge.tone) {
      _Tone.green => (_greenBg, _green),
      _Tone.danger => (_dangerBg, _danger),
      _Tone.neutral => (_soft, _muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        badge.label.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: CluvoTheme.bodyFamily,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.45,
          height: 1.3,
          color: fg,
        ),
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
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border.all(color: _line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.arrow_back_rounded, size: 14, color: _ink),
              SizedBox(width: 8),
              Text(
                'Back',
                style: TextStyle(
                  fontFamily: CluvoTheme.bodyFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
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
