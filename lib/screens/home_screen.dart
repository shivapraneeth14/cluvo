import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../utils/load_error.dart';
import '../widgets/ui/app_empty_state.dart';
import '../providers/community_provider.dart';
import '../providers/event_provider.dart';
import '../providers/home_provider.dart';
import '../providers/location_provider.dart';
import '../theme.dart';
import '../widgets/home/home_discovery.dart';
import '../widgets/ui/app_card.dart';
import '../widgets/ui/app_skeleton.dart';
import '../widgets/ui/app_icons.dart';
import '../widgets/ui/motion.dart';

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

  /// Sideways-scrolling strip used by "Popular nearby" and "Find your circle".
  Widget _horizontalStrip({
    required double gap,
    required List<Widget> children,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      // IntrinsicHeight + stretch makes every card in the strip the same
      // height (the tallest card), even when one has a 1-line title or no
      // description and another has a wrapped one.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              children[i],
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final isDesktop = media.width >= _desktopBreakpoint;
    // Tablets / landscape phones (600–1023 dp) get a centered column instead
    // of full-bleed stretched carousels; desktop keeps its wider layout.
    final isTablet = !isDesktop && media.width >= CluvoTheme.tabletBreakpoint;
    final maxContentWidth = isDesktop
        ? _maxContentWidth
        : (isTablet ? 900.0 : double.infinity);

    final pagePadding = isDesktop
        ? 32.0
        : (isTablet ? 24.0 : CluvoTheme.screenPadding);
    final contentWidth = math.min(media.width, maxContentWidth);
    final innerWidth = contentWidth - pagePadding * 2;

    const gap = 12.0;
    // Horizontal carousels: cards are narrower than the viewport so the next
    // card peeks in and hints that the strip scrolls sideways.
    final eventCardWidth = math
        .min(innerWidth * 0.72, CluvoTheme.fit(context, 176, 240))
        .clamp(168.0, 240.0);
    final communityCardWidth = math
        .min(innerWidth * 0.88, 340.0)
        .clamp(220.0, 340.0);

    final events = ref.watch(eventsProvider);
    final communities = ref.watch(communitiesProvider);
    final moods = ref.watch(moodCardsProvider);
    final locState = ref.watch(locationControllerProvider);

    final locationLabel =
        (locState.status == LocationStatus.detecting && !locState.hasCity)
        ? 'Locating…'
        : (locState.city ?? 'Near you');

    // The first page already holds 20 items; show up to 10 in each strip and
    // let "See all" / "All communities" cover the rest.
    final featuredEvents = events.items.take(10).toList();
    final circle = communities.items.take(10).toList();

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
                constraints: BoxConstraints(maxWidth: maxContentWidth),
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
                        context: context,
                        fontSize: isDesktop ? 56 : 36,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _LocationLine(city: locationLabel, onTap: _openLocation),
                    SizedBox(height: CluvoTheme.gap(context, 16)),
                    _SearchPill(onTap: () => _openSearch()),
                    SizedBox(height: CluvoTheme.gap(context, 24)),
                    AppSectionHeader(
                      title: 'Discover by mood',
                      actionLabel: 'See all',
                      onAction: () => context.go('/events'),
                      fontSize: isDesktop ? 22 : 20,
                    ),
                    const SizedBox(height: 12),
                    HomeMoodGrid(
                      moods: moods,
                      columns: isDesktop ? 5 : 1,
                      onTap: (mood) => _openSearch(mood.query),
                    ),
                    SizedBox(height: CluvoTheme.gap(context, 26)),
                    AppSectionHeader(
                      title: 'Popular nearby',
                      actionLabel: 'See all',
                      onAction: () => context.go('/events/all'),
                      fontSize: isDesktop ? 22 : 20,
                    ),
                    const SizedBox(height: 12),
                    if (events.loading && events.items.isEmpty)
                      _horizontalStrip(
                        gap: gap,
                        children: [
                          for (var i = 0; i < 3; i++)
                            SizedBox(
                              width: eventCardWidth,
                              child: _CardSkeleton(
                                height: CluvoTheme.fit(context, 240, 272),
                              ),
                            ),
                        ],
                      )
                    else if (events.error != null && featuredEvents.isEmpty)
                      AppEmptyState(
                        icon: AppIcons.offline,
                        title: 'Could not load events',
                        body: loadErrorText(events.error!),
                        actionLabel: 'Retry',
                        onAction: () =>
                            ref.read(eventsProvider.notifier).refresh(),
                      )
                    else if (featuredEvents.isEmpty)
                      Padding(
                        padding: CluvoTheme.inset(
                          context,
                          const EdgeInsets.symmetric(vertical: 24),
                        ),
                        child: Text(
                          'No upcoming events yet. Check back soon.',
                          style: CluvoTheme.body(
                            fontSize: 14,
                            color: CluvoTheme.muted,
                          ),
                        ),
                      )
                    else
                      _horizontalStrip(
                        gap: gap,
                        children: [
                          for (final (i, event) in featuredEvents.indexed)
                            RiseIn(
                              index: i,
                              child: HomeEventCard(
                                event: event,
                                width: eventCardWidth,
                              ),
                            ),
                        ],
                      ),
                    SizedBox(height: CluvoTheme.gap(context, 26)),
                    AppSectionHeader(
                      title: 'Find your circle',
                      actionLabel: 'All communities',
                      onAction: () => context.go('/communities'),
                      fontSize: isDesktop ? 22 : 20,
                    ),
                    const SizedBox(height: 12),
                    if (communities.loading && communities.items.isEmpty)
                      _horizontalStrip(
                        gap: gap,
                        children: [
                          SizedBox(
                            width: communityCardWidth,
                            child: const _CardSkeleton(height: 128),
                          ),
                        ],
                      )
                    else if (communities.error != null && circle.isEmpty)
                      AppEmptyState(
                        icon: AppIcons.offline,
                        title: 'Could not load communities',
                        body: loadErrorText(communities.error!),
                        actionLabel: 'Retry',
                        onAction: () =>
                            ref.read(communitiesProvider.notifier).refresh(),
                      )
                    else if (circle.isEmpty)
                      Padding(
                        padding: CluvoTheme.inset(
                          context,
                          const EdgeInsets.symmetric(vertical: 24),
                        ),
                        child: Text(
                          'No communities to show yet.',
                          style: CluvoTheme.body(
                            fontSize: 14,
                            color: CluvoTheme.muted,
                          ),
                        ),
                      )
                    else
                      _horizontalStrip(
                        gap: gap,
                        children: [
                          for (final community in circle)
                            FadeIn(
                              child: HomeCommunityCard(
                                community: community,
                                width: communityCardWidth,
                              ),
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
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: city,
                  style: CluvoTheme.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: CluvoTheme.ink,
                    height: 1.3,
                  ),
                ),
                TextSpan(
                  text: ' · Change',
                  style: CluvoTheme.body(
                    fontSize: 14,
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
          height: CluvoTheme.control(context),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              const Icon(AppIcons.search, size: 20, color: CluvoTheme.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Search events or communities',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CluvoTheme.body(
                    fontSize: 16,
                    color: CluvoTheme.muted,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(AppIcons.filters, size: 20, color: CluvoTheme.ink),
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
