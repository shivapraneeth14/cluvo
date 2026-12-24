import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../utils/load_error.dart';
import '../models/models.dart';
import '../providers/community_provider.dart';
import '../providers/location_provider.dart';
import '../providers/paginated_provider.dart';
import '../theme.dart';
import '../widgets/communities/community_category_chips.dart';
import '../widgets/communities/community_list_card.dart';
import '../widgets/ui/app_card.dart';
import '../widgets/ui/app_empty_state.dart';
import '../widgets/ui/app_skeleton.dart';
import '../widgets/ui/app_icons.dart';
import '../widgets/ui/motion.dart';

class CommunitiesScreen extends ConsumerStatefulWidget {
  const CommunitiesScreen({super.key});

  @override
  ConsumerState<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends ConsumerState<CommunitiesScreen> {
  static const double _desktopBreakpoint = 1024;
  static const double _maxContentWidth = 1200;

  String? _selectedCategory;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 240) {
      ref.read(communitiesProvider.notifier).fetchNextPage();
    }
  }

  void _selectCategory(String? category) {
    if (_selectedCategory == category) return;
    setState(() => _selectedCategory = category);
    ref.read(communitiesProvider.notifier).setCategory(category);
  }

  Future<void> _refresh() async {
    ref.invalidate(categoriesProvider);
    ref.invalidate(locationOptionsProvider);
    ref.invalidate(myMembershipsProvider);
    await ref.read(communitiesProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final isDesktop = media.width >= _desktopBreakpoint;
    final contentWidth = math.min(media.width, _maxContentWidth) - 40;
    // Phones: 1 column; tablets / landscape (>= 600): 2; wide (>= 900): 3.
    final columns = media.width >= CluvoTheme.wideBreakpoint
        ? 3
        : (media.width >= CluvoTheme.tabletBreakpoint ? 2 : 1);
    final cardWidth = (contentWidth - 12 * (columns - 1)) / columns;

    final state = ref.watch(communitiesProvider);
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: CluvoTheme.accent,
          onRefresh: _refresh,
          child: ListView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              20,
              isDesktop ? 24 : 12,
              20,
              40,
            ),
            children: [
              Text(
                'Communities',
                style: CluvoTheme.heading(
                  context: context,
                  fontSize: isDesktop ? 44 : 32,
                  height: 1.1,
                ),
              ),
              SizedBox(height: CluvoTheme.gap(context, 14)),
              const _SearchPill(),
              SizedBox(height: CluvoTheme.gap(context, 24)),
              AppSectionHeader(
                title: 'Find your circle',
                fontSize: isDesktop ? 28 : 24,
              ),
              if (categories.isNotEmpty) ...[
                const SizedBox(height: 12),
                CommunityCategoryChips(
                  categories: categories,
                  selected: _selectedCategory,
                  onSelected: _selectCategory,
                  padding: EdgeInsets.zero,
                ),
              ],
              SizedBox(height: CluvoTheme.gap(context, 14)),
              ..._content(state, cardWidth, isDesktop),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(
    PaginatedList<Community> state,
    double cardWidth,
    bool isDesktop,
  ) {
    if (state.loading && state.items.isEmpty) {
      return [
        for (var i = 0; i < 3; i++) ...[
          const AppSkeleton(
            height: 124,
            radius: CluvoTheme.radiusCard,
            width: double.infinity,
          ),
          const SizedBox(height: 10),
        ],
      ];
    }

    if (state.error != null && state.items.isEmpty) {
      return [
        AppEmptyState(
          icon: AppIcons.offline,
          title: 'Could not load communities',
          body: loadErrorText(state.error!),
          actionLabel: 'Retry',
          onAction: () => ref.read(communitiesProvider.notifier).refresh(),
        ),
      ];
    }

    if (state.items.isEmpty) {
      return [
        AppEmptyState(
          icon: AppIcons.people,
          title: _selectedCategory == null
              ? 'No communities yet'
              : 'No $_selectedCategory communities yet',
          body: 'New circles are added all the time. Check back soon.',
        ),
      ];
    }

    return [
      Wrap(
        spacing: 12,
        runSpacing: 10,
        children: [
          for (final (i, community) in state.items.indexed)
            SizedBox(
              width: cardWidth,
              child: RiseIn(index: i, child: CommunityListCard(community: community)),
            ),
        ],
      ),
      if (state.loadingMore)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
    ];
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CluvoTheme.white,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/search'),
        child: Container(
          height: CluvoTheme.control(context),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              const Icon(
                AppIcons.search,
                size: 20,
                color: CluvoTheme.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Search by community, city or interest',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CluvoTheme.body(
                    fontSize: 14,
                    color: CluvoTheme.muted,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
