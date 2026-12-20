// ============================================================================
// Community media section — the "Photos" tab body of Community Detail.
//
// Renders the real `media` records loaded by the screen (no demo content, no
// hardcoded counts). Provides:
//   • section heading + real record count
//   • All / Photos / Videos filter chips
//   • Grid / List segmented toggle (both change the actual layout)
//   • compact two-column grid and lightweight list rows
//   • optional preview cap + "See all" button that opens the lazy full-screen
//     MediaCollectionScreen
//   • loading-failure fallbacks and empty states
//
// Both photos and videos open the unified, view-only MediaGalleryScreen, which
// swipes through the complete filtered list. No download / save / delete /
// edit / overflow actions.
// ============================================================================

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../theme.dart';
import '../../utils.dart';
import '../ui/see_all_button.dart';
import 'media_gallery_screen.dart';

/// Number of media tiles shown in the Community Detail preview before the
/// "See all" button appears.
const int kMediaPreviewLimit = 6;

enum MediaFilter { all, photos, videos }

enum MediaLayout { grid, list }

bool isVideoMedia(Map<String, dynamic> media) => media['type'] == 'video';

String? mediaThumbnailUrl(Map<String, dynamic> media) {
  final thumb = (media['thumbnail_url'] as String?)?.trim();
  if (thumb != null && thumb.isNotEmpty) return thumb;
  // A video has no poster when the backend stored none — never fall back to
  // the video file itself as an image.
  if (isVideoMedia(media)) return null;
  final url = (media['url'] as String?)?.trim();
  return (url == null || url.isEmpty) ? null : url;
}

String? mediaCaptionOf(Map<String, dynamic> media) {
  final caption = (media['caption'] as String?)?.trim();
  return (caption == null || caption.isEmpty) ? null : caption;
}

List<Map<String, dynamic>> filterMediaBy(
  List<Map<String, dynamic>> media,
  MediaFilter filter,
) {
  switch (filter) {
    case MediaFilter.all:
      return media;
    case MediaFilter.photos:
      return media.where((m) => !isVideoMedia(m)).toList();
    case MediaFilter.videos:
      return media.where(isVideoMedia).toList();
  }
}

String mediaCountLabel(MediaFilter filter, int count) {
  switch (filter) {
    case MediaFilter.all:
      return count == 1 ? '1 item' : '$count items';
    case MediaFilter.photos:
      return count == 1 ? '1 photo' : '$count photos';
    case MediaFilter.videos:
      return count == 1 ? '1 video' : '$count videos';
  }
}

void openMediaItem(
  BuildContext context,
  List<Map<String, dynamic>> items,
  int index,
) {
  if (index < 0 || index >= items.length) return;
  final url = (items[index]['url'] as String?)?.trim();
  if (url == null || url.isEmpty) return;

  // Pushed on the root navigator so the full-screen view covers the app
  // shell — the bottom navigation must never sit on top of media.
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute(
      builder: (_) => MediaGalleryScreen(items: items, initialIndex: index),
    ),
  );
}

class CommunityMediaSection extends StatefulWidget {
  /// The community's real media records, already permission-filtered by RLS.
  final List<Map<String, dynamic>> media;

  /// When set (and [onSeeAll] is provided), only the first [previewLimit]
  /// filtered items are rendered and a "See all" button opens the full list.
  final int? previewLimit;

  /// Opens the dedicated full-screen gallery, carrying the active filter and
  /// layout so the full screen starts in the same state as the preview.
  final void Function(MediaFilter filter, MediaLayout layout)? onSeeAll;

  const CommunityMediaSection({
    super.key,
    required this.media,
    this.previewLimit,
    this.onSeeAll,
  });

  @override
  State<CommunityMediaSection> createState() => _CommunityMediaSectionState();
}

class _CommunityMediaSectionState extends State<CommunityMediaSection> {
  MediaFilter _filter = MediaFilter.all;
  MediaLayout _layout = MediaLayout.grid;

  List<Map<String, dynamic>> get _filtered =>
      filterMediaBy(widget.media, _filter);

  String _seeAllLabel(int total) {
    switch (_filter) {
      case MediaFilter.all:
        return 'See all $total photos & videos';
      case MediaFilter.photos:
        return 'See all $total photos';
      case MediaFilter.videos:
        return 'See all $total videos';
    }
  }

  @override
  Widget build(BuildContext context) {
    final allItems = _filtered;
    final limit = widget.onSeeAll == null ? null : widget.previewLimit;
    final preview = limit != null && allItems.length > limit && limit > 0
        ? allItems.sublist(0, limit)
        : allItems;
    final hasMore = preview.length < allItems.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MediaHeaderRow(
          filter: _filter,
          count: allItems.length,
          layout: _layout,
          onLayoutChanged: (layout) => setState(() => _layout = layout),
        ),
        const SizedBox(height: 14),
        MediaFilterBar(
          selected: _filter,
          onChanged: (filter) => setState(() => _filter = filter),
        ),
        const SizedBox(height: 16),
        if (allItems.isEmpty)
          MediaEmptyState(filter: _filter)
        else if (_layout == MediaLayout.grid)
          _buildGrid(preview, allItems)
        else
          _buildList(preview, allItems),
        if (hasMore && widget.onSeeAll != null) ...[
          const SizedBox(height: 16),
          SeeAllButton(
            label: _seeAllLabel(allItems.length),
            onTap: () => widget.onSeeAll!(_filter, _layout),
          ),
        ],
      ],
    );
  }

  // ── Grid ────────────────────────────────────────────────────────────────

  Widget _buildGrid(
    List<Map<String, dynamic>> preview,
    List<Map<String, dynamic>> allItems,
  ) {
    const gap = 12.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = (constraints.maxWidth - gap) / 2;
        final cacheWidth = (tileWidth * MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(1, 4096)
            .toInt();
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: preview.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
            childAspectRatio: 4 / 3,
          ),
          itemBuilder: (_, i) => MediaTile(
            media: preview[i],
            cacheWidth: cacheWidth,
            // Tapping opens the complete filtered list, not just the preview.
            onTap: () => openMediaItem(context, allItems, i),
          ),
        );
      },
    );
  }

  // ── List ────────────────────────────────────────────────────────────────

  Widget _buildList(
    List<Map<String, dynamic>> preview,
    List<Map<String, dynamic>> allItems,
  ) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: preview.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => MediaListRow(
        media: preview[i],
        onTap: () => openMediaItem(context, allItems, i),
      ),
    );
  }
}

// ============================================================================
// Shared controls (also used by the full-screen MediaCollectionScreen)
// ============================================================================

/// Heading row: section title, real count label and the Grid/List toggle.
class MediaHeaderRow extends StatelessWidget {
  const MediaHeaderRow({
    super.key,
    required this.filter,
    required this.count,
    required this.layout,
    required this.onLayoutChanged,
    this.heading = 'Photos',
  });

  final MediaFilter filter;
  final int count;
  final MediaLayout layout;
  final ValueChanged<MediaLayout> onLayoutChanged;
  final String heading;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          heading,
          style: CluvoTheme.heading(
            context: context,
            fontSize: 20,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            mediaCountLabel(filter, count),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: context.cluvoTextSecondary,
            ),
          ),
        ),
        const Spacer(),
        MediaLayoutToggle(layout: layout, onChanged: onLayoutChanged),
      ],
    );
  }
}

/// All / Photos / Videos filter chips.
class MediaFilterBar extends StatelessWidget {
  const MediaFilterBar({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final MediaFilter selected;
  final ValueChanged<MediaFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _MediaFilterChip(
            label: 'All',
            filter: MediaFilter.all,
            selected: selected == MediaFilter.all,
            onChanged: onChanged,
          ),
          const SizedBox(width: 8),
          _MediaFilterChip(
            label: 'Photos',
            filter: MediaFilter.photos,
            selected: selected == MediaFilter.photos,
            onChanged: onChanged,
          ),
          const SizedBox(width: 8),
          _MediaFilterChip(
            label: 'Videos',
            filter: MediaFilter.videos,
            selected: selected == MediaFilter.videos,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _MediaFilterChip extends StatelessWidget {
  const _MediaFilterChip({
    required this.label,
    required this.filter,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final MediaFilter filter;
  final bool selected;
  final ValueChanged<MediaFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: () => onChanged(filter),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 38,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: selected ? CluvoTheme.primary : context.cluvoLavenderFill,
            borderRadius: BorderRadius.circular(19),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : context.cluvoTextPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Grid/List segmented toggle.
class MediaLayoutToggle extends StatelessWidget {
  const MediaLayoutToggle({
    super.key,
    required this.layout,
    required this.onChanged,
  });

  final MediaLayout layout;
  final ValueChanged<MediaLayout> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: context.cluvoLavenderFill,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _layoutSegment(MediaLayout.grid, Icons.grid_view_rounded, 'Grid'),
          _layoutSegment(MediaLayout.list, Icons.view_list_rounded, 'List'),
        ],
      ),
    );
  }

  Widget _layoutSegment(MediaLayout value, IconData icon, String label) {
    final selected = layout == value;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label view',
      child: GestureDetector(
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          width: 42,
          height: 38,
          decoration: BoxDecoration(
            color: selected ? CluvoTheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(19),
          ),
          child: Icon(
            icon,
            size: 20,
            color: selected ? Colors.white : CluvoTheme.textSecondaryColor,
          ),
        ),
      ),
    );
  }
}

/// Empty state for the selected media filter.
class MediaEmptyState extends StatelessWidget {
  const MediaEmptyState({super.key, required this.filter});

  final MediaFilter filter;

  @override
  Widget build(BuildContext context) {
    final (icon, title, subtitle) = switch (filter) {
      MediaFilter.photos => (
        Icons.photo_library_outlined,
        'No photos yet.',
        'Photos shared with this community will appear here.',
      ),
      MediaFilter.videos => (
        Icons.video_library_outlined,
        'No videos yet.',
        'Videos shared with this community will appear here.',
      ),
      MediaFilter.all => (
        Icons.photo_library_outlined,
        'No media yet.',
        'Photos and videos shared with this community will appear here.',
      ),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: context.cluvoLavenderFill,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 28, color: CluvoTheme.primary),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: context.cluvoTextPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: context.cluvoTextSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// Tiles (shared by preview and full-screen gallery)
// ============================================================================

/// Neutral, dimension-preserving placeholder for loading / failures.
class MediaPlaceholder extends StatelessWidget {
  final bool isVideo;
  final bool failed;
  const MediaPlaceholder({
    super.key,
    required this.isVideo,
    this.failed = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: isVideo ? CluvoTheme.viewerBackground : context.cluvoLavenderFill,
      child: Center(
        child: Icon(
          failed
              ? Icons.broken_image_outlined
              : (isVideo ? Icons.videocam_outlined : Icons.image_outlined),
          size: 22,
          color: isVideo ? Colors.white30 : CluvoTheme.textSecondaryColor,
        ),
      ),
    );
  }
}

class _PlayBadge extends StatelessWidget {
  const _PlayBadge();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.play_arrow_rounded,
          color: Colors.white,
          size: 26,
        ),
      ),
    );
  }
}

class MediaTile extends StatelessWidget {
  final Map<String, dynamic> media;
  final int cacheWidth;
  final VoidCallback onTap;

  const MediaTile({
    super.key,
    required this.media,
    required this.cacheWidth,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final video = isVideoMedia(media);
    final thumb = mediaThumbnailUrl(media);

    return GestureDetector(
      key: ValueKey('media-tile-${media['id']}'),
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (thumb != null)
              CachedNetworkImage(
                imageUrl: thumb,
                fit: BoxFit.cover,
                memCacheWidth: cacheWidth,
                placeholder: (_, _) => MediaPlaceholder(isVideo: video),
                errorWidget: (_, _, _) =>
                    MediaPlaceholder(isVideo: video, failed: true),
              )
            else
              MediaPlaceholder(isVideo: video),
            if (video) const _PlayBadge(),
          ],
        ),
      ),
    );
  }
}

class MediaListRow extends StatelessWidget {
  final Map<String, dynamic> media;
  final VoidCallback onTap;

  const MediaListRow({super.key, required this.media, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final video = isVideoMedia(media);
    final thumb = mediaThumbnailUrl(media);
    final caption = mediaCaptionOf(media);
    final title = caption ?? (video ? 'Video' : 'Photo');
    final date = formatDate(media['created_at'] as String?);

    return GestureDetector(
      key: ValueKey('media-row-${media['id']}'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: context.cluvoSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.cluvoBorder),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 76,
              height: 76,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (thumb != null)
                      CachedNetworkImage(
                        imageUrl: thumb,
                        fit: BoxFit.cover,
                        memCacheWidth: 228,
                        placeholder: (_, _) => MediaPlaceholder(isVideo: video),
                        errorWidget: (_, _, _) =>
                            MediaPlaceholder(isVideo: video, failed: true),
                      )
                    else
                      MediaPlaceholder(isVideo: video),
                    if (video)
                      const Center(
                        child: Icon(
                          Icons.play_circle_fill,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: context.cluvoTextPrimary,
                    ),
                  ),
                  if (date.isNotEmpty || video) ...[
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (video) 'Video' else 'Photo',
                        if (date.isNotEmpty) date,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.cluvoTextSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              video ? Icons.play_arrow_rounded : Icons.chevron_right_rounded,
              size: 22,
              color: context.cluvoTextSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
