// ============================================================================
// CommunityPhotoGrid
// A three-column photo/video grid used on Event Detail's "Photos" tab.
// Tapping any tile opens the unified, view-only MediaGalleryScreen (which also
// handles videos), so photos and videos share a single full-screen experience.
//
// Event Detail caps the grid to a compact preview and shows a "See all"
// button that opens the lazy, full-screen MediaCollectionScreen. This grid
// itself never scrolls; the outer event page owns scrolling.
// ============================================================================

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'media/media_gallery_screen.dart';
import 'ui/app_empty_state.dart';
import 'ui/see_all_button.dart';

/// Number of event media tiles shown on Event Detail before the "See all"
/// button appears (3 columns × 2 rows).
const int kEventMediaPreviewLimit = 6;

class CommunityPhotoGrid extends StatelessWidget {
  final List<Map<String, dynamic>> media;

  /// When set (and [onSeeAll] is provided), only the first [previewLimit]
  /// items are rendered and a "See all" button is shown when more exist.
  final int? previewLimit;

  /// Opens the dedicated full-screen gallery with the complete [media] list.
  final VoidCallback? onSeeAll;

  const CommunityPhotoGrid({
    super.key,
    required this.media,
    this.previewLimit,
    this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) {
      return const AppEmptyState(
        icon: Icons.photo_library_outlined,
        iconColor: CluvoTheme.accent,
        title: 'No photos yet',
        body: 'Photos shared with this event or community will appear here.',
      );
    }

    final limit = onSeeAll == null ? null : previewLimit;
    final preview = limit != null && limit > 0 && media.length > limit
        ? media.sublist(0, limit)
        : media;
    final hasMore = preview.length < media.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final tileWidth = (constraints.maxWidth - gap * 2) / 3;
        final cacheWidth = (tileWidth * MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(1, 4096)
            .toInt();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: preview.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: gap,
                crossAxisSpacing: gap,
                childAspectRatio: 1.0,
              ),
              itemBuilder: (context, index) {
                final item = preview[index];
                final url = item['url'] as String?;
                final isVideo = item['type'] == 'video';
                final thumb = isVideo
                    ? (item['thumbnail_url'] as String?)
                    : url;

                return GestureDetector(
                  key: ValueKey('event-media-tile-${item['id']}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _openMedia(context, index),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (thumb != null && thumb.isNotEmpty)
                          CachedNetworkImage(
                            imageUrl: thumb,
                            fit: BoxFit.cover,
                            memCacheWidth: cacheWidth,
                            placeholder: (_, _) => _placeholder(isVideo),
                            errorWidget: (_, _, _) => _placeholder(isVideo),
                          )
                        else
                          _placeholder(isVideo),
                        if (isVideo)
                          Container(
                            color: Colors.black26,
                            child: const Center(
                              child: Icon(
                                Icons.play_circle_fill_rounded,
                                color: Colors.white,
                                size: 34,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            if (hasMore) ...[
              const SizedBox(height: 16),
              SeeAllButton(
                label: 'See all ${media.length} photos & videos',
                onTap: onSeeAll!,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _placeholder(bool isVideo) {
    return Container(
      color: isVideo ? CluvoTheme.ink : CluvoTheme.lilac,
      alignment: Alignment.center,
      child: Icon(
        isVideo ? Icons.play_circle_fill_rounded : Icons.image_outlined,
        color: isVideo ? CluvoTheme.white : CluvoTheme.plum,
        size: 24,
      ),
    );
  }

  void _openMedia(BuildContext context, int index) {
    if (index < 0 || index >= media.length) return;
    final url = (media[index]['url'] as String?)?.trim();
    if (url == null || url.isEmpty) return;

    // Full media list (this event's records only) so the viewer swipes
    // through every item, not just the previewed ones.
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => MediaGalleryScreen(items: media, initialIndex: index),
      ),
    );
  }
}
