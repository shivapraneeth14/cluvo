// ============================================================================
// Full-screen, lazily built media gallery shared by Community Detail and
// Event Detail ("See all" on their Photos tabs).
//
// Reuses the preview's shared controls and tiles, keeps the same All / Photos
// / Videos filter and Grid / List toggle, and renders through lazy slivers
// (SliverGrid / SliverList) instead of a shrink-wrapped grid, so only visible
// tiles are built no matter how many photos and videos there are.
//
// Tapping a tile still opens the unified, view-only MediaGalleryScreen with
// the complete filtered list. No write actions live here.
// ============================================================================

import 'package:flutter/material.dart';

import '../../theme.dart';
import '../ui/page_header.dart';
import 'community_media_section.dart';
import '../ui/app_icons.dart';

class MediaCollectionScreen extends StatefulWidget {
  const MediaCollectionScreen({
    super.key,
    required this.media,
    this.title = '',
    this.heading = 'Photos',
    this.initialFilter = MediaFilter.all,
    this.initialLayout = MediaLayout.grid,
    this.gridCrossAxisCount = 2,
    this.gridChildAspectRatio = 4 / 3,
  });

  /// Complete media list for one owner (already filtered by the caller so it
  /// contains only this community's or this event's records).
  final List<Map<String, dynamic>> media;

  /// Page header title (community or event name). Falls back to
  /// "Photos & videos" when empty.
  final String title;

  /// Heading shown next to the real count and layout toggle.
  final String heading;

  /// Carried over from the detail preview so the screen opens in the same
  /// filter / layout the user was just looking at.
  final MediaFilter initialFilter;
  final MediaLayout initialLayout;

  /// Grid shape. Community Detail uses 2 columns at 4:3; Event Detail keeps
  /// its 3-column square preview grid.
  final int gridCrossAxisCount;
  final double gridChildAspectRatio;

  @override
  State<MediaCollectionScreen> createState() => _MediaCollectionScreenState();
}

class _MediaCollectionScreenState extends State<MediaCollectionScreen> {
  late MediaFilter _filter = widget.initialFilter;
  late MediaLayout _layout = widget.initialLayout;

  @override
  Widget build(BuildContext context) {
    final items = filterMediaBy(widget.media, _filter);
    final title = widget.title.trim();
    final columns = widget.gridCrossAxisCount < 1
        ? 1
        : widget.gridCrossAxisCount;
    const gap = 12.0;

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PageHeader(
              title: title.isNotEmpty ? title : 'Photos & videos',
              onBack: () => Navigator.of(context).maybePop(),
              backIcon: AppIcons.back,
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final contentWidth = constraints.maxWidth > 40
                      ? constraints.maxWidth - 40
                      : 0.0;
                  final tileWidth =
                      (contentWidth - gap * (columns - 1)) / columns;
                  final cacheWidth =
                      (tileWidth * MediaQuery.devicePixelRatioOf(context))
                          .round()
                          .clamp(1, 4096)
                          .toInt();
                  return CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MediaHeaderRow(
                                filter: _filter,
                                count: items.length,
                                layout: _layout,
                                heading: widget.heading,
                                onLayoutChanged: (layout) =>
                                    setState(() => _layout = layout),
                              ),
                              const SizedBox(height: 14),
                              MediaFilterBar(
                                selected: _filter,
                                onChanged: (filter) =>
                                    setState(() => _filter = filter),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (items.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: MediaEmptyState(filter: _filter),
                          ),
                        )
                      else if (_layout == MediaLayout.grid)
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                          sliver: SliverGrid.builder(
                            itemCount: items.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: gap,
                                  crossAxisSpacing: gap,
                                  childAspectRatio: widget.gridChildAspectRatio,
                                ),
                            itemBuilder: (_, i) => MediaTile(
                              media: items[i],
                              cacheWidth: cacheWidth,
                              onTap: () => openMediaItem(context, items, i),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                          sliver: SliverList.separated(
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, i) => MediaListRow(
                              media: items[i],
                              onTap: () => openMediaItem(context, items, i),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
