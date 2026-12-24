import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../providers/wishlist_provider.dart';
import '../../services/location_matching.dart';
import '../../theme.dart';
import '../../utils.dart';
import '../event_status_chip.dart';
import '../ui/heart_button.dart';
import '../ui/app_icons.dart';
import '../ui/motion.dart';

/// White photo card used by every event grid (Events, community detail,
/// search). Inset image, accent date line, title, venue and price — matching
/// the redesigned discovery cards on Home.
class EventGridCard extends StatelessWidget {
  final Event event;
  final VoidCallback onTap;
  final bool showCommunity;

  /// Straight-line distance from the user. Rendered as a small pill when
  /// non-null; callers only supply it while a distance sort is active.
  final double? distanceKm;

  const EventGridCard({
    super.key,
    required this.event,
    required this.onTap,
    this.showCommunity = false,
    this.distanceKm,
  });

  /// Height for one grid cell of [cellWidth].
  ///
  /// Grids use this as `mainAxisExtent` instead of a fixed `childAspectRatio`:
  /// the image takes the remaining space, while the text block below keeps a
  /// guaranteed height that scales with the user's font size. A ratio made the
  /// cell height depend on width only, so the card overflowed at large fonts
  /// on narrow screens (e.g. 320 dp @ 1.6×).
  static double gridExtent(BuildContext context, double cellWidth) {
    // Use the real effective scale (can be < 1.0 on narrow screens at normal
    // OS font size) so cells shrink along with the smaller text.
    final s = CluvoTheme.effectiveTextScale(context);
    // Outer padding 16 + text block padding 16 + gaps 13 + two-line title,
    // date, venue and price lines (88 * scale) + 2 safety.
    return cellWidth * 0.72 + 47.0 + 88.0 * s;
  }

  @override
  Widget build(BuildContext context) {
    final lifecycle = event.lifecycle();
    final dormant =
        lifecycle == EventLifecycle.closed ||
        lifecycle == EventLifecycle.cancelled;
    final imageUrl = event.imageUrl;
    final rawVenue = event.location?.trim().isNotEmpty == true
        ? event.location!.trim()
        : (showCommunity ? (event.communityName ?? '') : '');
    // Always reserve the venue line so a card without a venue keeps the same
    // text-block height (and therefore the same image height) as its
    // neighbours in the same row.
    final venue = rawVenue.isNotEmpty ? rawVenue : ' ';

    return Opacity(
      opacity: dormant ? 0.55 : 1.0,
      child: PosterCard(
        eventId: event.id,
        imageUrl: imageUrl,
        onTap: onTap,
        builder: (onTap, poster) => PressScale(child: Material(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: poster(ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: imageUrl != null && imageUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: imageUrl,
                                  fit: BoxFit.cover,
                                  placeholder: (_, _) =>
                                      const ColoredBox(color: CluvoTheme.lilac),
                                  errorWidget: (_, _, _) =>
                                      _fallback(context, event.title),
                                )
                              : _fallback(context, event.title),
                        )),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: AppHeartButton(
                          type: wishlistEvent,
                          id: event.id,
                          size: 32,
                        ),
                      ),
                      if (lifecycle != EventLifecycle.active)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: EventStatusChip(lifecycle: lifecycle),
                        ),
                      if (distanceKm != null)
                        Positioned(
                          left: 8,
                          bottom: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: CluvoTheme.white,
                              borderRadius: BorderRadius.circular(
                                CluvoTheme.radiusPill,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  AppIcons.directions,
                                  size: 12,
                                  color: CluvoTheme.ink,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  formatDistance(distanceKm!),
                                  style: CluvoTheme.body(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: CluvoTheme.ink,
                                    height: 1.2,
                                  ),
                                ),
                              ],
                            ),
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
                      const SizedBox(height: 4),
                      // Reserve both lines even for a short title, and always
                      // reserve the venue line, so the image above keeps the
                      // same height on every card in the row.
                      SizedBox(
                        height:
                            CluvoTheme.lineBoxHeight(
                              context,
                              16,
                              1.28,
                              lines: 2,
                            ) +
                            4 +
                            CluvoTheme.lineBoxHeight(context, 12, 1.3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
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
                        ),
                      ),
                      const SizedBox(height: 5),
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
            fontSize: 28,
            color: CluvoTheme.plum,
          ),
        ),
      ),
    );
  }
}
