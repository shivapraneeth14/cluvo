import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../utils/load_error.dart';
import '../models/models.dart';
import '../providers/wishlist_provider.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/communities/community_list_card.dart';
import '../widgets/ui/app_empty_state.dart';
import '../widgets/ui/app_skeleton.dart';
import '../widgets/ui/heart_button.dart';
import '../widgets/ui/app_icons.dart';
import '../widgets/ui/motion.dart';

class WishlistScreen extends ConsumerStatefulWidget {
  const WishlistScreen({super.key});

  @override
  ConsumerState<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends ConsumerState<WishlistScreen> {
  String _tab = wishlistEvent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!ref.read(wishlistProvider).loaded) {
        ref.read(wishlistProvider.notifier).load();
      }
    });
  }

  Future<void> _refresh() async {
    final notifier = ref.read(wishlistProvider.notifier);
    if (notifier.isLoaded) {
      await notifier.load();
    }
    ref.invalidate(wishlistEventsProvider);
    ref.invalidate(wishlistCommunitiesProvider);
    await ref.read(
      _tab == wishlistEvent
          ? wishlistEventsProvider.future
          : wishlistCommunitiesProvider.future,
    );
  }

  @override
  Widget build(BuildContext context) {
    final wishlist = ref.watch(wishlistProvider);
    final events = ref.watch(wishlistEventsProvider).valueOrNull ?? const [];
    final communities =
        ref.watch(wishlistCommunitiesProvider).valueOrNull ?? const [];
    final total = wishlist.loaded
        ? (events.length + communities.length)
        : (wishlist.savedEvents.length + wishlist.savedCommunities.length);
    final eventCount = wishlist.loaded
        ? events.length
        : wishlist.savedEvents.length;
    final communityCount = wishlist.loaded
        ? communities.length
        : wishlist.savedCommunities.length;

    final summary = wishlist.error != null
        ? ''
        : total == 0
        ? '0 saved'
        : '$total saved · $eventCount ${eventCount == 1 ? 'event' : 'events'} · '
              '$communityCount '
              '${communityCount == 1 ? 'community' : 'communities'}';

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 12, 20, 0)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Material(
                            color: CluvoTheme.white,
                            shape: const CircleBorder(),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                if (context.canPop()) {
                                  context.pop();
                                } else {
                                  context.go('/profile');
                                }
                              },
                              child: const SizedBox(
                                width: 40,
                                height: 40,
                                child: Icon(
                                  AppIcons.back,
                                  size: 16,
                                  color: CluvoTheme.ink,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Wishlist',
                            style: CluvoTheme.heading(
                              context: context,
                              fontSize: MediaQuery.sizeOf(context).width >= 1024
                                  ? 44
                                  : 32,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        summary,
                        style: CluvoTheme.body(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: CluvoTheme.muted,
                          height: 1.35,
                        ),
                      ),
                      SizedBox(height: CluvoTheme.gap(context, 16)),
                      wishlist.error != null
                          ? _segmented(null, null)
                          : _segmented(eventCount, communityCount),
                    ],
                  ),
                ),
                SizedBox(height: CluvoTheme.gap(context, 14)),
                Expanded(
                  child: RefreshIndicator(
                    color: CluvoTheme.accent,
                    onRefresh: _refresh,
                    child: !wishlist.loaded
                        ? const _WishlistSkeleton()
                        : wishlist.error != null
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              AppEmptyState(
                                icon: AppIcons.offline,
                                title: 'Could not load your wishlist',
                                body: loadErrorText(wishlist.error!),
                                actionLabel: 'Retry',
                                onAction: _refresh,
                              ),
                            ],
                          )
                        : (_tab == wishlistEvent
                              ? _buildEvents()
                              : _buildCommunities()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _segmented(int? eventCount, int? communityCount) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: CluvoTheme.milkyFill,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
      ),
      // Explicit inner height so the active white pill fills the segment.
      child: SizedBox(
        height: CluvoTheme.scaledMinHeight(context, 40),
        child: Row(
          children: [
            _segment(
              eventCount == null ? 'Events' : 'Events · $eventCount',
              wishlistEvent,
            ),
            _segment(
              communityCount == null
                  ? 'Communities'
                  : 'Communities · $communityCount',
              wishlistCommunity,
            ),
          ],
        ),
      ),
    );
  }

  Widget _segment(String label, String tab) {
    final selected = _tab == tab;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _tab = tab),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? CluvoTheme.white : Colors.transparent,
            borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CluvoTheme.body(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? CluvoTheme.ink : CluvoTheme.muted,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEvents() {
    final events = ref.watch(wishlistEventsProvider);
    return events.when(
      loading: () => const _WishlistSkeleton(),
      error: (e, _) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          AppEmptyState(
            icon: AppIcons.offline,
            title: 'Could not load saved events',
            body: loadErrorText(e),
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(wishlistEventsProvider),
          ),
        ],
      ),
      data: (items) {
        if (items.isEmpty) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 0, 20, 24)),
            children: [
              const SizedBox(height: 12),
              AppEmptyState(
                icon: AppIcons.save,
                iconColor: CluvoTheme.accent,
                title: 'No saved events',
                body: 'Tap the heart on any event to save it here for later.',
                actionLabel: 'Browse events',
                onAction: () => context.go('/events'),
              ),
            ],
          );
        }
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 0, 20, 24)),
          children: [
            for (final (i, e) in items.indexed)
              RiseIn(index: i, child: _WishEventCard(event: e)),
            const SizedBox(height: 6),
            Center(
              child: Text(
                'Tap the heart to remove an event from your wishlist.',
                textAlign: TextAlign.center,
                style: CluvoTheme.body(
                  fontSize: 14,
                  color: CluvoTheme.muted,
                  height: 1.4,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCommunities() {
    final communities = ref.watch(wishlistCommunitiesProvider);
    return communities.when(
      loading: () => const _WishlistSkeleton(),
      error: (e, _) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          AppEmptyState(
            icon: AppIcons.offline,
            title: 'Could not load saved communities',
            body: loadErrorText(e),
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(wishlistCommunitiesProvider),
          ),
        ],
      ),
      data: (items) {
        if (items.isEmpty) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 0, 20, 24)),
            children: [
              const SizedBox(height: 12),
              AppEmptyState(
                icon: AppIcons.people,
                iconColor: CluvoTheme.accent,
                title: 'No saved communities',
                body:
                    'Tap the heart on any community to keep it here for later.',
                actionLabel: 'Browse communities',
                onAction: () => context.go('/communities'),
              ),
            ],
          );
        }
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 0, 20, 24)),
          children: [
            for (final (i, c) in items.indexed) ...[
              RiseIn(index: i, child: CommunityListCard(community: c)),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 4),
            Center(
              child: Text(
                'Tap the heart to remove a community from your wishlist.',
                textAlign: TextAlign.center,
                style: CluvoTheme.body(
                  fontSize: 14,
                  color: CluvoTheme.muted,
                  height: 1.4,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Saved-event row from p41: photo, accent date line, title, venue, price and
/// the filled heart that removes it.
class _WishEventCard extends StatelessWidget {
  const _WishEventCard({required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    final venue = event.location?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PosterCard(
        eventId: event.id,
        imageUrl: event.imageUrl,
        onTap: () => context.push('/events/${event.id}'),
        builder: (onTap, poster) => PressScale(child: Material(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                poster(ClipRRect(
                  borderRadius: BorderRadius.circular(CluvoTheme.radiusMd),
                  child: SizedBox(
                    width: CluvoTheme.fit(context, 72, 84),
                    height: CluvoTheme.fit(context, 72, 84),
                    child: event.imageUrl != null && event.imageUrl!.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: event.imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, _) =>
                                const ColoredBox(color: CluvoTheme.lilac),
                            errorWidget: (_, _, _) => _fallback(context, event.title),
                          )
                        : _fallback(context, event.title),
                  ),
                )),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatEventDateBanner(event.startDate),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CluvoTheme.accentDeep,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: CluvoTheme.ink,
                          height: 1.3,
                        ),
                      ),
                      if (venue.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          venue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CluvoTheme.body(
                            fontSize: 12,
                            color: CluvoTheme.muted,
                            height: 1.3,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        event.price > 0
                            ? formatRupees(event.price)
                            : 'Free',
                        style: CluvoTheme.body(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: CluvoTheme.ink,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 44),
                  child: AppHeartButton(
                    type: wishlistEvent,
                    id: event.id,
                    size: 32,
                    background: CluvoTheme.paper,
                  ),
                ),
              ],
            ),
          ),
        ),
      ))),
    );
  }

  Widget _fallback(BuildContext context, String title) {
    return ColoredBox(
      color: CluvoTheme.lilac,
      child: Center(
        child: Text(
          title.isNotEmpty ? title[0].toUpperCase() : 'E',
          style: CluvoTheme.heading(
            context: context,
            fontSize: 24,
            color: CluvoTheme.plum,
          ),
        ),
      ),
    );
  }
}

class _WishlistSkeleton extends StatelessWidget {
  const _WishlistSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 4, 20, 24)),
      children: [
        for (var i = 0; i < 4; i++) ...[
          const AppSkeleton(
            height: 104,
            radius: CluvoTheme.radiusCard,
            width: double.infinity,
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
