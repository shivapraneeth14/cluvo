import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../providers/notification_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../theme.dart';
import '../../utils.dart';
import '../brand.dart';
import '../communities/community_join_button.dart';
import '../ui/app_chip.dart';
import '../ui/heart_button.dart';
import 'mood_cards.dart';
import '../ui/app_icons.dart';

// ---------------------------------------------------------------------------
// Home (redesign) building blocks.
//
// Task: the "Chigzo" design's Home frame — cream page, ink wordmark, one
// accent colour, flat tinted mood tiles, white photo cards and a white
// community row. These widgets are presentation only; every tap either
// navigates with the same target the old Home used or calls the existing
// wishlist / membership providers.
// ---------------------------------------------------------------------------

/// Wordmark on the left, notification bell and avatar on the right.
class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key, this.showWordmark = true});

  /// On desktop the shell's top bar already carries the wordmark, so Home
  /// renders only the action cluster.
  final bool showWordmark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).valueOrNull;
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;

    return Row(
      children: [
        if (showWordmark) const ChigzoWordmark() else const SizedBox.shrink(),
        const Spacer(),
        _HeaderCircle(
          onTap: () => context.push('/notifications'),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                AppIcons.notifications,
                size: 20,
                color: CluvoTheme.ink,
                semanticLabel: unread > 0
                    ? 'Notifications, $unread unread'
                    : 'Notifications',
              ),
              if (unread > 0)
                Positioned(
                  right: -1,
                  top: -1,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: CluvoTheme.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _HeaderCircle(
          onTap: () => context.go('/profile'),
          background: CluvoTheme.lilac,
          child: _Avatar(profile: profile),
        ),
      ],
    );
  }
}

class _HeaderCircle extends StatelessWidget {
  const _HeaderCircle({
    required this.child,
    required this.onTap,
    this.background = CluvoTheme.white,
  });

  final Widget child;
  final VoidCallback onTap;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(width: 42, height: 42, child: Center(child: child)),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({this.profile});

  final Profile? profile;

  String get _initials {
    final first = profile?.firstName?.trim() ?? '';
    final last = profile?.lastName?.trim() ?? '';
    final letters = [
      if (first.isNotEmpty) first.characters.first,
      if (last.isNotEmpty) last.characters.first,
    ];
    if (letters.isEmpty) {
      final username = profile?.username?.trim() ?? '';
      if (username.isNotEmpty) return username.characters.first.toUpperCase();
      return 'U';
    }
    return letters.join().toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final url = profile?.avatarUrl;
    if (url != null && url.isNotEmpty) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: url,
          width: 42,
          height: 42,
          fit: BoxFit.cover,
          errorWidget: (_, _, _) => _initialsText(),
        ),
      );
    }
    return _initialsText();
  }

  Widget _initialsText() {
    return Text(
      _initials,
      style: CluvoTheme.body(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: CluvoTheme.plum,
        height: 1,
      ),
    );
  }
}

/// Mood tiles — a horizontal scroller on phones, a 4-up grid on desktop.
///
/// A tile borrows the first matching event photo (title / category /
/// description against the mood's match keys) from the events already loaded
/// on Home. When nothing matches or an image is missing it falls back to the
/// flat tinted icon tile.
class HomeMoodGrid extends StatelessWidget {
  const HomeMoodGrid({
    super.key,
    required this.moods,
    required this.columns,
    required this.onTap,
    this.events = const [],
  });

  final List<Mood> moods;

  /// Grid columns from 1024px up. `1` means the phone's horizontal scroller.
  final int columns;
  final ValueChanged<Mood> onTap;

  /// Events already loaded for the Popular nearby section; used only as a
  /// source of mood cover photos (never fetched separately).
  final List<Event> events;

  static const _tints = <Color>[
    CluvoTheme.lilac,
    CluvoTheme.mint,
    CluvoTheme.accentTint,
    CluvoTheme.lilac,
  ];

  static const double _cardWidth = 172;
  static const double _height = 104;

  static String? _imageFor(Mood mood, List<Event> events) {
    final keys = mood.matchKeys.map((k) => k.toLowerCase()).toList();
    for (final event in events) {
      final url = event.imageUrl;
      if (url == null || url.isEmpty) continue;
      final haystack = [
        event.title,
        event.category ?? '',
        event.description ?? '',
      ].join(' ').toLowerCase();
      if (keys.any(haystack.contains)) return url;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) {
      return SizedBox(
        height: CluvoTheme.scaledMinHeight(
          context,
          CluvoTheme.fit(context, 88, _height),
        ),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: moods.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, i) => SizedBox(
            width: CluvoTheme.fit(context, 148, _cardWidth),
            child: _MoodTile(
              mood: moods[i],
              tint: _tints[i % _tints.length],
              imageUrl: _imageFor(moods[i], events),
              onTap: () => onTap(moods[i]),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < moods.length; i++)
              SizedBox(
                width: width,
                child: _MoodTile(
                  mood: moods[i],
                  tint: _tints[i % _tints.length],
                  imageUrl: _imageFor(moods[i], events),
                  onTap: () => onTap(moods[i]),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MoodTile extends StatelessWidget {
  const _MoodTile({
    required this.mood,
    required this.tint,
    required this.imageUrl,
    required this.onTap,
  });

  final Mood mood;
  final Color tint;
  final String? imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final photo = imageUrl;
    return Material(
      color: tint,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: photo != null && photo.isNotEmpty
            ? _photoTile(context, photo)
            : _flatTile(context),
      ),
    );
  }

  Widget _flatTile(BuildContext context) {
    return Container(
      height: CluvoTheme.scaledMinHeight(context, 104),
      padding: CluvoTheme.inset(context, const EdgeInsets.all(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(mood.icon, size: 24, color: CluvoTheme.ink),
          const Spacer(),
          Text(
            mood.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CluvoTheme.heading(fontSize: 16),
          ),
          const SizedBox(height: 2),
          Text(
            mood.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CluvoTheme.body(
              fontSize: 12,
              color: CluvoTheme.muted,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _photoTile(BuildContext context, String url) {
    return SizedBox(
      height: CluvoTheme.scaledMinHeight(context, 104),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            placeholder: (_, _) => ColoredBox(color: tint),
            errorWidget: (_, _, _) => ColoredBox(color: tint),
          ),
          // Scrim keeps the white label readable on any borrowed photo.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x33000000),
                  Color(0x00000000),
                  Color(0x99000000),
                ],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
          Padding(
            padding: CluvoTheme.inset(context, const EdgeInsets.all(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: CluvoTheme.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(mood.icon, size: 16, color: CluvoTheme.ink),
                ),
                const Spacer(),
                Text(
                  mood.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CluvoTheme.heading(
                    fontSize: 16,
                    color: CluvoTheme.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  mood.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CluvoTheme.body(
                    fontSize: 12,
                    color: CluvoTheme.white.withValues(alpha: 0.9),
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Vertical event card used by "Popular nearby".
class HomeEventCard extends StatelessWidget {
  const HomeEventCard({super.key, required this.event, required this.width});

  final Event event;
  final double width;

  @override
  Widget build(BuildContext context) {
    final hasImage = event.imageUrl?.isNotEmpty == true;
    final date = formatEventDateBanner(event.startDate);
    // Explicit image height (same 1.32 ratio as before) so every card in a
    // horizontal strip has an identical image box and total height.
    final imageHeight = (width - 16) / 1.32;
    final rawLocation = event.location?.trim().isNotEmpty == true
        ? event.location!.trim()
        : (event.communityName?.trim() ?? '');
    final location = rawLocation.isNotEmpty ? rawLocation : ' ';

    return SizedBox(
      width: width,
      child: Material(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/events/${event.id}'),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  height: imageHeight,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: hasImage
                              ? CachedNetworkImage(
                                  imageUrl: event.imageUrl!,
                                  fit: BoxFit.cover,
                                  placeholder: (_, _) => const ColoredBox(
                                    color: CluvoTheme.lilac,
                                  ),
                                  errorWidget: (_, _, _) => const ColoredBox(
                                    color: CluvoTheme.lilac,
                                  ),
                                )
                              : const ColoredBox(color: CluvoTheme.lilac),
                        ),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: AppHeartButton(
                          type: wishlistEvent,
                          id: event.id,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        date,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CluvoTheme.accentDeep,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Reserved two lines + location line keep the card's
                      // height identical whether the title is 1 or 2 lines.
                      SizedBox(
                        height: CluvoTheme.lineBoxHeight(
                          context,
                          16,
                          1.28,
                          lines: 2,
                        ),
                        child: Text(
                          event.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CluvoTheme.body(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: CluvoTheme.ink,
                            height: 1.28,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: CluvoTheme.lineBoxHeight(context, 12, 1.3),
                        child: Text(
                          location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CluvoTheme.body(
                            fontSize: 12,
                            color: CluvoTheme.muted,
                            height: 1.3,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        event.price > 0
                            ? formatRupees(event.price)
                            : 'Free',
                        maxLines: 1,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _communityBlurb(Community c) {
  final desc = c.description?.trim() ?? '';
  final fallback = c.city?.trim() ?? '';
  final text = desc.isNotEmpty ? desc : fallback;
  return text.isNotEmpty ? text : ' ';
}

/// White community row used by "Find your circle".
class HomeCommunityCard extends StatelessWidget {
  const HomeCommunityCard({
    super.key,
    required this.community,
    required this.width,
  });

  final Community community;
  final double width;

  @override
  Widget build(BuildContext context) {
    final image = community.communityAvatarUrl?.isNotEmpty == true
        ? community.communityAvatarUrl!
        : (community.bannerUrl ?? '');

    return SizedBox(
      width: width,
      child: Material(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/communities/${community.id}'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(CluvoTheme.radiusMd),
                  child: SizedBox(
                    width: CluvoTheme.fit(context, 64, 84),
                    height: CluvoTheme.fit(context, 64, 84),
                    child: image.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: image,
                            fit: BoxFit.cover,
                            placeholder: (_, _) =>
                                const ColoredBox(color: CluvoTheme.lilac),
                            errorWidget: (_, _, _) =>
                                const ColoredBox(color: CluvoTheme.lilac),
                          )
                        : const ColoredBox(color: CluvoTheme.lilac),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Fixed 32 px title row (heart is 32) so every card's
                      // text column starts from the same baseline.
                      SizedBox(
                        height: 32,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                community.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CluvoTheme.body(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: CluvoTheme.ink,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            AppHeartButton(
                              type: wishlistCommunity,
                              id: community.id,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      // Reserve two lines whether the description is short,
                      // missing or long so card heights stay consistent.
                      SizedBox(
                        height: CluvoTheme.lineBoxHeight(
                          context,
                          12,
                          1.4,
                          lines: 2,
                        ),
                        child: Text(
                          _communityBlurb(community),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CluvoTheme.body(
                            fontSize: 12,
                            color: CluvoTheme.muted,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Same Wrap pattern as CommunityListCard so the tag is
                      // never squeezed to zero width and Join wraps cleanly on
                      // narrow cards / large fonts.
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (community.category?.trim().isNotEmpty == true)
                            AppTag(
                              label: community.category!.trim(),
                              maxWidth: 140,
                            ),
                          Text(
                            '${formatMemberCount(community.memberCount)} members',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CluvoTheme.body(
                              fontSize: 12,
                              color: CluvoTheme.muted,
                              height: 1.3,
                            ),
                          ),
                          CommunityJoinButton(community: community),
                        ],
                      ),
                    ],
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
