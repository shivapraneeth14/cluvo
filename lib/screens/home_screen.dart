import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/community_provider.dart';
import '../providers/event_provider.dart';
import '../providers/home_provider.dart';
import '../providers/location_provider.dart';
import '../theme.dart';
import '../widgets/home/home_discovery.dart';
import '../widgets/ui/app_card.dart';
import '../widgets/ui/app_skeleton.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// Desktop breakpoint used by the redesign. Below it the page is a single
  /// scrolling column with the phone layout and two-up grids.
  static const double _desktopBreakpoint = 1024;
  static const double _maxContentWidth = 1200;

  Future<void> _refresh() async {
    ref.invalidate(featuredEventProvider);
    ref.invalidate(freeEventsProvider);
    ref.invalidate(categoryCountsProvider);
    ref.invalidate(categoryImagesProvider);
    ref.invalidate(trendingProvider);
    ref.invalidate(locationOptionsProvider);
    await ref.read(eventsProvider.notifier).refresh();
    await ref.read(communitiesProvider.notifier).refresh();
  }

  void _openSearch([String? query]) {
    if (query == null || query.trim().isEmpty) {
      context.push('/search');
    } else {
      context.push('/search?q=${Uri.encodeComponent(query.trim())}');
    }
  }

  void _openLocation() => context.push('/location');

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final isDesktop = media.width >= _desktopBreakpoint;

    final pagePadding = isDesktop ? 32.0 : CluvoTheme.screenPadding;
    final contentWidth = math.min(media.width, _maxContentWidth);
    final innerWidth = contentWidth - pagePadding * 2;

    const gap = 12.0;
    final eventColumns = isDesktop ? 4 : 2;
    final eventCardWidth =
        (innerWidth - gap * (eventColumns - 1)) / eventColumns;

    final communityColumns = isDesktop ? 2 : 1;
    final communityCardWidth =
        (innerWidth - gap * (communityColumns - 1)) / communityColumns;

    final events = ref.watch(eventsProvider);
    final communities = ref.watch(communitiesProvider);
    final moods = ref.watch(moodCardsProvider);
    final locState = ref.watch(locationControllerProvider);

    final locationLabel =
        (locState.status == LocationStatus.detecting && !locState.hasCity)
        ? 'Locating…'
        : (locState.city ?? 'Near you');

    final featuredEvents = events.items.take(4).toList();
    final circle = communities.items.take(communityColumns).toList();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: CluvoTheme.paper,
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: CluvoTheme.accent,
            onRefresh: _refresh,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    pagePadding,
                    isDesktop ? 24 : 8,
                    pagePadding,
                    40,
                  ),
                  children: [
                    HomeHeader(showWordmark: !isDesktop),
                    SizedBox(height: isDesktop ? 28 : 20),
                    Text(
                      'Good plans start here.',
                      style: CluvoTheme.heading(
                        fontSize: isDesktop ? 40 : 30,
                        height: 1.1,
                        letterSpacing: isDesktop ? -1.2 : -0.9,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _LocationLine(city: locationLabel, onTap: _openLocation),
                    const SizedBox(height: 16),
                    _SearchPill(onTap: () => _openSearch()),
                    const SizedBox(height: 24),
                    AppSectionHeader(
                      title: 'Discover by mood',
                      actionLabel: 'See all',
                      onAction: () => context.go('/events'),
                      fontSize: isDesktop ? 22 : 20,
                    ),
                    const SizedBox(height: 12),
                    HomeMoodGrid(
                      moods: moods,
                      columns: isDesktop ? 4 : 1,
                      events: events.items,
                      onTap: (mood) => _openSearch(mood.query),
                    ),
                    const SizedBox(height: 26),
                    AppSectionHeader(
                      title: 'Popular nearby',
                      actionLabel: 'See all',
                      onAction: () => context.go('/events/all'),
                      fontSize: isDesktop ? 22 : 20,
                    ),
                    const SizedBox(height: 12),
                    if (events.loading && events.items.isEmpty)
                      Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (var i = 0; i < eventColumns; i++)
                            SizedBox(
                              width: eventCardWidth,
                              child: _CardSkeleton(),
                            ),
                        ],
                      )
                    else if (featuredEvents.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'No upcoming events yet. Check back soon.',
                          style: CluvoTheme.body(
                            fontSize: 13,
                            color: CluvoTheme.muted,
                          ),
                        ),
                      )
                    else
                      Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final event in featuredEvents)
                            HomeEventCard(event: event, width: eventCardWidth),
                        ],
                      ),
                    const SizedBox(height: 26),
                    AppSectionHeader(
                      title: 'Find your circle',
                      actionLabel: 'All communities',
                      onAction: () => context.go('/communities'),
                      fontSize: isDesktop ? 22 : 20,
                    ),
                    const SizedBox(height: 12),
                    if (communities.loading && communities.items.isEmpty)
                      SizedBox(
                        width: communityCardWidth,
                        child: _CardSkeleton(height: 112),
                      )
                    else if (circle.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'No communities to show yet.',
                          style: CluvoTheme.body(
                            fontSize: 13,
                            color: CluvoTheme.muted,
                          ),
                        ),
                      )
                    else
                      Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final community in circle)
                            HomeCommunityCard(
                              community: community,
                              width: communityCardWidth,
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationLine extends StatelessWidget {
  const _LocationLine({required this.city, required this.onTap});

  final String city;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: city,
                  style: CluvoTheme.body(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: CluvoTheme.ink,
                    height: 1.3,
                  ),
                ),
                TextSpan(
                  text: ' · Change',
                  style: CluvoTheme.body(
                    fontSize: 13,
                    color: CluvoTheme.muted,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CluvoTheme.white,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                size: 21,
                color: CluvoTheme.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Search events or communities',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CluvoTheme.body(
                    fontSize: 14.5,
                    color: CluvoTheme.muted,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.tune_rounded, size: 20, color: CluvoTheme.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton({this.height = 246});

  final double height;

  @override
  Widget build(BuildContext context) {
    return AppSkeleton(
      height: height,
      radius: CluvoTheme.radiusCard,
      width: double.infinity,
    );
  }
}
