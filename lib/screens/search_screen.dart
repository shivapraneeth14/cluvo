import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../utils/load_error.dart';
import '../models/models.dart';
import '../providers/community_provider.dart';
import '../providers/home_provider.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../utils.dart';
import '../utils/category_icons.dart';
import '../widgets/search/search_bar_pill.dart';
import '../widgets/search/search_segmented_tabs.dart';
import '../widgets/ui/app_chip.dart';
import '../widgets/ui/app_empty_state.dart';
import '../widgets/ui/app_skeleton.dart';
import '../widgets/ui/app_icons.dart';
import '../widgets/ui/motion.dart';

final searchQueryProvider = StateProvider<String>((ref) => '');

final searchEventsProvider = FutureProvider.autoDispose<List<Event>>((
  ref,
) async {
  final q = sanitizeSearchQuery(ref.watch(searchQueryProvider));
  if (q.isEmpty) return [];
  final pattern = '%$q%';
  final now = DateTime.now().toUtc().toIso8601String();
  final res = await supabase
      .from('events')
      .select('*, communities!inner(name)')
      .isFilter('deleted_at', null)
      .eq('communities.is_hidden', false)
      .eq('status', 'published')
      // Ended events must not use up the results.
      .or('start_date.gte.$now,end_date.gte.$now')
      .or(
        'title.ilike.$pattern,'
        'description.ilike.$pattern,'
        'location.ilike.$pattern,'
        'category.ilike.$pattern',
      )
      .order('start_date', ascending: true)
      .limit(30);
  return (res as List)
      .cast<Map<String, dynamic>>()
      .map((e) => Event.fromMap(e))
      .toList();
});

class SearchScreen extends ConsumerStatefulWidget {
  final String? initialQuery;

  const SearchScreen({super.key, this.initialQuery});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _controller;
  late final TabController _tabController;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery ?? '');
    _tabController = TabController(length: 2, vsync: this);
    if ((widget.initialQuery ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(searchQueryProvider.notifier).state = widget.initialQuery!;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _tabController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    setState(() {});
    _debounce = Timer(const Duration(milliseconds: 300), () {
      ref.read(searchQueryProvider.notifier).state = value.trim();
    });
  }

  void _clear() {
    _controller.clear();
    ref.read(searchQueryProvider.notifier).state = '';
    setState(() {});
  }

  void _applySuggestion(String value) {
    _debounce?.cancel();
    _controller.text = value;
    _controller.selection = TextSelection.collapsed(offset: value.length);
    ref.read(searchQueryProvider.notifier).state = value;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    final media = MediaQuery.sizeOf(context);
    final maxWidth = media.width >= 1024 ? 900.0 : media.width;

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: SizedBox(
            width: maxWidth,
            child: Column(
              children: [
                _header(),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SearchSegmentedTabs(
                    controller: _tabController,
                    segments: const [
                      SearchSegment(
                        label: 'Events',
                        icon: AppIcons.events,
                      ),
                      SearchSegment(
                        label: 'Communities',
                        icon: AppIcons.people,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: query.isEmpty
                      ? _emptyState(context)
                      : TabBarView(
                          controller: _tabController,
                          children: [
                            _EventsResults(query: query),
                            _CommunitiesResults(query: query),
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

  Widget _header() {
    return Padding(
      padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(12, 8, 20, 4)),
      child: Row(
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
                  context.go('/home');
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
          const SizedBox(width: 10),
          Expanded(
            child: Hero(
              tag: kSearchHeroTag,
              flightShuttleBuilder: searchPillShuttle,
              child: Material(
                type: MaterialType.transparency,
                child: SearchBarPill(
                  height: 48,
                  trailing: _controller.text.isEmpty
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: IconButton(
                            onPressed: _clear,
                            icon: const Icon(AppIcons.close, size: 18),
                            color: CluvoTheme.muted,
                            splashRadius: 20,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                          ),
                        ),
                  child: TextField(
                    controller: _controller,
                    autofocus: widget.initialQuery == null,
                    textInputAction: TextInputAction.search,
                    onChanged: _onChanged,
                    style: CluvoTheme.body(
                      fontSize: 14,
                      color: CluvoTheme.ink,
                    ),
                    decoration: InputDecoration(
                      hintText: kSearchHint,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      hintStyle: CluvoTheme.body(
                        color: CluvoTheme.muted,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    final trending = ref.watch(trendingProvider).valueOrNull ?? const [];
    return ListView(
      padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 12, 20, 24)),
      children: [
        const AppEmptyState(
          icon: AppIcons.explore,
          title: 'Search the city',
          body: 'Find events, communities and the people who run them.',
        ),
        if (trending.isNotEmpty) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              'Popular right now',
              style: CluvoTheme.heading(context: context, fontSize: 18),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in trending)
                AppChip(
                  label: item,
                  onTap: () => _applySuggestion(item),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _EventsResults extends ConsumerWidget {
  final String query;

  const _EventsResults({required this.query});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(searchEventsProvider);
    return async.when(
      loading: () => const _ResultsSkeleton(),
      error: (e, _) => _ResultsError(
        message: loadErrorText(e),
        onRetry: () => ref.invalidate(searchEventsProvider),
      ),
      data: (events) {
        if (events.isEmpty) return const _NoResults();
        return ListView.separated(
          padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 8, 20, 24)),
          itemCount: events.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => _EventRow(event: events[i]),
        );
      },
    );
  }
}

class _CommunitiesResults extends ConsumerWidget {
  final String query;

  const _CommunitiesResults({required this.query});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(searchCommunitiesProvider(query));
    return async.when(
      loading: () => const _ResultsSkeleton(),
      error: (e, _) => _ResultsError(
        message: loadErrorText(e),
        onRetry: () => ref.invalidate(searchCommunitiesProvider(query)),
      ),
      data: (communities) {
        if (communities.isEmpty) return const _NoResults();
        return ListView.separated(
          padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 8, 20, 24)),
          itemCount: communities.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => _CommunityRow(community: communities[i]),
        );
      },
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PressScale(child: Material(
      color: CluvoTheme.white,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(10), child: child),
      ),
    ));
  }
}

class _EventRow extends StatelessWidget {
  final Event event;

  const _EventRow({required this.event});

  @override
  Widget build(BuildContext context) {
    return _ResultCard(
      onTap: () => context.push('/events/${event.id}'),
      child: Row(
        children: [
          _Thumb(url: event.imageUrl, label: event.title),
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
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (event.category != null &&
                        event.category!.isNotEmpty) ...[
                      Icon(
                        categoryIcon(event.category!),
                        size: 12,
                        color: CluvoTheme.muted,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        [
                          if (event.category != null &&
                              event.category!.isNotEmpty)
                            event.category!,
                          if (event.communityName != null)
                            event.communityName!,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 12,
                          color: CluvoTheme.muted,
                          height: 1.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      event.price > 0 ? formatRupees(event.price) : 'Free',
                      style: CluvoTheme.body(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: CluvoTheme.ink,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CommunityRow extends StatelessWidget {
  final Community community;

  const _CommunityRow({required this.community});

  @override
  Widget build(BuildContext context) {
    return _ResultCard(
      onTap: () => context.push('/communities/${community.id}'),
      child: Row(
        children: [
          _Thumb(url: community.bannerUrl, label: community.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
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
                const SizedBox(height: 3),
                Text(
                  [
                    if (community.category != null &&
                        community.category!.isNotEmpty)
                      community.category!,
                    if (community.city != null && community.city!.isNotEmpty)
                      community.city!,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CluvoTheme.body(
                    fontSize: 12,
                    color: CluvoTheme.muted,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      AppIcons.people,
                      size: 14,
                      color: CluvoTheme.muted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${formatMemberCount(community.memberCount)} members',
                      style: CluvoTheme.body(
                        fontSize: 12,
                        color: CluvoTheme.muted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final String? url;
  final String label;

  const _Thumb({required this.url, required this.label});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(CluvoTheme.radiusMd),
      child: SizedBox(
        width: 76,
        height: 76,
        child: url != null && url!.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                placeholder: (_, _) => const ColoredBox(color: CluvoTheme.lilac),
                errorWidget: (_, _, _) => _fallback(context),
              )
            : _fallback(context),
      ),
    );
  }

  Widget _fallback(BuildContext context) {
    return ColoredBox(
      color: CluvoTheme.lilac,
      child: Center(
        child: Text(
          label.isNotEmpty ? label[0].toUpperCase() : '?',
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

class _NoResults extends StatelessWidget {
  const _NoResults();

  @override
  Widget build(BuildContext context) {
    return const SingleChildScrollView(
      child: AppEmptyState(
        icon: AppIcons.searchNone,
        title: 'No matches yet',
        body: 'Try a different word, or browse by mood on Home.',
      ),
    );
  }
}

class _ResultsError extends StatelessWidget {
  final VoidCallback onRetry;
  final String? message;

  const _ResultsError({required this.onRetry, this.message});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: AppEmptyState(
        icon: AppIcons.offline,
        title: 'Could not load results',
        body: message?.isNotEmpty == true ? message : 'Check your connection.',
        actionLabel: 'Retry',
        onAction: onRetry,
      ),
    );
  }
}

class _ResultsSkeleton extends StatelessWidget {
  const _ResultsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 8, 20, 24)),
      itemCount: 6,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => const AppSkeleton(
        height: 96,
        radius: CluvoTheme.radiusCard,
        width: double.infinity,
      ),
    );
  }
}
