// ============================================================================
// CommunityPhotoGrid
// A three-column photo/video grid used on the detail page's "Photos" tab.
// Tapping any tile opens the unified, view-only MediaGalleryScreen (which also
// handles videos), so photos and videos share a single full-screen experience.
// ============================================================================

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'media/media_gallery_screen.dart';
import 'ui/app_empty_state.dart';

class CommunityPhotoGrid extends StatelessWidget {
  final List<Map<String, dynamic>> media;
  const CommunityPhotoGrid({super.key, required this.media});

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

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: media.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.0,
      ),
      itemBuilder: (context, index) {
        final item = media[index];
        final url = item['url'] as String?;
        final isVideo = item['type'] == 'video';
        final thumb = isVideo ? (item['thumbnail_url'] as String?) : url;

        return GestureDetector(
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

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MediaGalleryScreen(items: media, initialIndex: index),
      ),
    );
  }
}
