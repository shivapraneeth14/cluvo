import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../providers/wishlist_provider.dart';
import '../../services/location_matching.dart';
import '../../theme.dart';
import '../../utils.dart';
import '../event_status_chip.dart';
import '../ui/heart_button.dart';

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

  @override
  Widget build(BuildContext context) {
    final lifecycle = event.lifecycle();
    final dormant =
        lifecycle == EventLifecycle.closed ||
        lifecycle == EventLifecycle.cancelled;
    final imageUrl = event.imageUrl;
    final venue = event.location?.trim().isNotEmpty == true
        ? event.location!.trim()
        : (showCommunity ? (event.communityName ?? '') : '');

    return Opacity(
      opacity: dormant ? 0.55 : 1.0,
      child: Material(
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
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: imageUrl != null && imageUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: imageUrl,
                                  fit: BoxFit.cover,
                                  placeholder: (_, _) =>
                                      const ColoredBox(color: CluvoTheme.lilac),
                                  errorWidget: (_, _, _) =>
                                      _fallback(event.title),
                                )
                              : _fallback(event.title),
                        ),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: AppHeartButton(
                          type: wishlistEvent,
                          id: event.id,
                          size: 30,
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
                                  Icons.near_me_outlined,
                                  size: 11,
                                  color: CluvoTheme.ink,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  formatDistance(distanceKm!),
                                  style: CluvoTheme.body(
                                    fontSize: 10.5,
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
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: CluvoTheme.accent,
                          letterSpacing: 0.4,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          height: 1.28,
                          color: CluvoTheme.ink,
                        ),
                      ),
                      if (venue.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          venue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CluvoTheme.body(
                            fontSize: 11.5,
                            color: CluvoTheme.muted,
                            height: 1.3,
                          ),
                        ),
                      ],
                      const SizedBox(height: 5),
                      Text(
                        event.price > 0
                            ? 'From ${formatRupees(event.price)}'
                            : 'Free',
                        style: CluvoTheme.body(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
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

  Widget _fallback(String title) {
    return ColoredBox(
      color: CluvoTheme.lilac,
      child: Center(
        child: Text(
          title.isNotEmpty ? title[0].toUpperCase() : 'E',
          style: CluvoTheme.heading(
            fontSize: 28,
            color: CluvoTheme.plum,
          ),
        ),
      ),
    );
  }
}
