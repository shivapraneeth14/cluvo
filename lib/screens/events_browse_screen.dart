import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../utils/load_error.dart';
import '../widgets/ui/app_empty_state.dart';
import '../theme.dart';
import '../models/models.dart';
import '../providers/event_provider.dart';
import '../providers/home_provider.dart';
import '../providers/location_provider.dart';
import '../providers/paginated_provider.dart';
import '../supabase_client.dart';
import '../services/location_matching.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../widgets/ui/app_sheet.dart';
import '../widgets/events/category_chips.dart';
import '../widgets/events/event_grid_card.dart';
import '../widgets/events/events_skeleton.dart';
import '../widgets/list_page_scaffold.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/app_chip.dart';
import '../widgets/ui/page_header.dart';
import '../widgets/ui/app_icons.dart';
import '../widgets/ui/motion.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

// Maps a concrete date to a quick-segment id, or null when it is neither today
// nor tomorrow (an explicitly picked date).
String? _segmentForDate(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  if (day == today) return 'today';
  if (day == today.add(const Duration(days: 1))) return 'tomorrow';
  return null;
}

/// The full, paginated event catalogue reached from "See all" on the Events
/// page. Filters and pagination are driven by the shared [eventsProvider]; the
/// grid mirrors the two-column layout used on community detail pages.
class EventsBrowseScreen extends ConsumerStatefulWidget {
  const EventsBrowseScreen({super.key, this.embedded = false});

  /// `true` when rendered as the Events tab (no back button / app bar).
  /// `/events/all` passes `false` so the same list keeps its back affordance.
  final bool embedded;

  @override
  ConsumerState<EventsBrowseScreen> createState() => _EventsBrowseScreenState();
}

class _EventsBrowseScreenState extends ConsumerState<EventsBrowseScreen> {
  final _scrollController = ScrollController();
  Timer? _realtimeDebounce;
  RealtimeChannel? _eventsChannel;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _eventsChannel?.unsubscribe();
    _scrollController.dispose();
    _realtimeDebounce?.cancel();
    super.dispose();
  }

  void _subscribeRealtime() {
    _eventsChannel = supabase
        .channel('events-browse-list')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'events',
          callback: (_) {
            _realtimeDebounce?.cancel();
            _realtimeDebounce = Timer(const Duration(seconds: 2), () {
              if (mounted) ref.read(eventsProvider.notifier).refresh();
            });
          },
        )
        .subscribe();
  }

  void _onScroll() {
    if (_scrollController.position.pixels <
        _scrollController.position.maxScrollExtent - 200) {
      return;
    }
    ref.read(eventsProvider.notifier).fetchNextPage();
  }

  // Number of active filters that are NOT visible as a chip (price, sort and an
  // explicit date) — shown as a badge on the Filters button.
  int _advancedCount(EventsNotifier n) {
    var count = 0;
    if (n.freeOnly || n.paidOnly) count++;
    if (n.priceSort != null || n.distanceSort != null) count++;
    if (n.date != null || n.dateFrom != null) count++;
    return count;
  }

  void _selectCategory(String? category) {
    final n = ref.read(eventsProvider.notifier);
    n.setFilters(
      freeOnly: n.freeOnly,
      paidOnly: n.paidOnly,
      priceSort: n.priceSort,
      date: n.date,
      dateFrom: n.dateFrom,
      category: category,
    );
  }

  Future<void> _openFiltersSheet() async {
    await showAppSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (_) => const EventFilterSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(eventsProvider);
    final isDesktop = MediaQuery.sizeOf(context).width >= 1024;

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (!widget.embedded) _buildTopBar(context),
            _buildHeading(isDesktop),
            _buildSearchRow(),
            SizedBox(height: CluvoTheme.gap(context, 14)),
            _buildCategoryChips(),
            if (state.items.isNotEmpty) _buildCountLine(state),
            Expanded(
              child: state.loading && state.items.isEmpty
                  ? _buildSkeleton()
                  : state.error != null && state.items.isEmpty
                  ? _buildError(state.error!)
                  : _buildContent(state, isDesktop),
            ),
          ],
        ),
      ),
    );
  }

  // ── Chrome ────────────────────────────────────────────────────────────

  Widget _buildTopBar(BuildContext context) {
    return PageHeader(
      title: 'Events',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/events');
        }
      },
    );
  }

  Widget _buildHeading(bool isDesktop) {
    return Padding(
      padding: CluvoTheme.inset(
        context,
        const EdgeInsets.fromLTRB(20, 12, 20, 0),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Events',
          style: CluvoTheme.heading(
            context: context,
            fontSize: isDesktop ? 44 : 32,
            height: 1.1,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchRow() {
    return Padding(
      padding: CluvoTheme.inset(
        context,
        const EdgeInsets.fromLTRB(20, 14, 20, 0),
      ),
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: CluvoTheme.white,
              borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push('/search'),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      const Icon(
                        AppIcons.search,
                        size: 20,
                        color: CluvoTheme.muted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Search events',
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
            ),
          ),
          const SizedBox(width: 10),
          _FilterButton(
            count: _advancedCount(ref.read(eventsProvider.notifier)),
            onTap: _openFiltersSheet,
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChips() {
    final categoriesAsync = ref.watch(categoryCountsProvider);
    return categoriesAsync.when(
      data: (categories) => EventCategoryChips(
        categories: categories,
        selected: ref.watch(eventsProvider.notifier).category,
        onSelected: _selectCategory,
        padding: const EdgeInsets.symmetric(horizontal: 20),
      ),
      loading: () => SizedBox(
        height: CluvoTheme.scaledMinHeight(context, 34),
        child: const CategoryChipsSkeleton(),
      ),
      error: (_, _) => const SizedBox.shrink(),
    );
  }

  Widget _buildCountLine(PaginatedList<Event> state) {
    final count = state.items.length;
    final suffix = state.hasMore ? '+' : '';
    return Padding(
      padding: CluvoTheme.inset(
        context,
        const EdgeInsets.fromLTRB(20, 12, 20, 4),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          '$count$suffix ${count == 1 && suffix.isEmpty ? 'event' : 'events'} found',
          style: CluvoTheme.body(
            fontSize: 12,
            color: CluvoTheme.muted,
            height: 1.3,
          ),
        ),
      ),
    );
  }

  Widget _buildContent(PaginatedList<Event> state, bool isDesktop) {
    final locState = ref.watch(locationControllerProvider);
    final notifier = ref.read(eventsProvider.notifier);
    final distanceActive = notifier.distanceSort != null;
    // Under a distance sort the provider order is authoritative; otherwise
    // float city-matching events first (city is prioritisation-only).
    final items = distanceActive
        ? state.items
        : partitionLocalFirst(
            state.items,
            (e) => isEventLocal(e, locState.city),
          );

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: notifier.refresh,
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (items.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: AppIcons.eventBusy,
                      message: _emptyMessage(),
                    ),
                  )
                else
                  SliverPadding(
                    padding: CluvoTheme.inset(
                      context,
                      const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    ),
                    sliver: SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final columns = CluvoTheme.gridColumns(
                          constraints.crossAxisExtent,
                        );
                        const crossGap = 14.0;
                        final cellWidth =
                            (constraints.crossAxisExtent -
                                crossGap * (columns - 1)) /
                            columns;
                        return SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                mainAxisSpacing: 16,
                                crossAxisSpacing: crossGap,
                                // Grows with text scale so the card's text
                                // block never overflows the cell.
                                mainAxisExtent: EventGridCard.gridExtent(
                                  context,
                                  cellWidth,
                                ),
                              ),
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final event = items[index];
                            return RiseIn(
                              index: index,
                              child: EventGridCard(
                                event: event,
                                showCommunity: true,
                                // Distance is shown only while a distance sort is
                                // active, so the badge never appears for other
                                // filters or on other screens.
                                distanceKm: distanceActive
                                    ? eventDistanceKm(
                                        event,
                                        locState.gpsLat,
                                        locState.gpsLng,
                                      )
                                    : null,
                                onTap: () =>
                                    context.push('/events/${event.id}'),
                              ),
                            );
                          }, childCount: items.length),
                        );
                      },
                    ),
                  ),
                if (state.hasMore)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _emptyMessage() {
    final n = ref.read(eventsProvider.notifier);
    final d = n.date;
    if (d != null) {
      final segment = _segmentForDate(d);
      if (segment == 'today') return 'No events today.';
      if (segment == 'tomorrow') return 'No events tomorrow.';
      return 'No events on this date.';
    }
    if (n.freeOnly) return 'No free events.';
    if (n.paidOnly) return 'No paid events.';
    if (n.category != null) return 'No ${n.category} events.';
    return 'No events to show.';
  }

  Widget _buildError(String errorMsg) {
    return Center(
      child: SingleChildScrollView(
        child: AppEmptyState(
          icon: AppIcons.offline,
          title: 'Could not load events',
          body: loadErrorText(errorMsg),
          actionLabel: 'Retry',
          onAction: () => ref.read(eventsProvider.notifier).refresh(),
        ),
      ),
    );
  }

  Widget _buildSkeleton() {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: const [
        SizedBox(height: 8),
        CategoryChipsSkeleton(),
        SizedBox(height: 6),
        EventGridSkeleton(count: 6),
      ],
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CluvoTheme.white,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(AppIcons.filters, size: 20, color: CluvoTheme.ink),
              if (count > 0)
                Positioned(
                  right: 10,
                  top: 10,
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
      ),
    );
  }
}

/// Bottom-sheet panel holding the long-tail filters: price, sort and an exact
/// date. Reads and writes [eventsProvider] directly, so it stays in sync with
/// the quick chips above the grid.
@visibleForTesting
class EventFilterSheet extends ConsumerStatefulWidget {
  const EventFilterSheet({super.key});

  @override
  ConsumerState<EventFilterSheet> createState() => _EventFilterSheetState();
}

class _EventFilterSheetState extends ConsumerState<EventFilterSheet> {
  /// Why a distance sort could not be applied, or that location is being found.
  String? _locationNote;

  /// Counts choices, so a location that arrives late never overrides a newer one.
  int _choice = 0;

  void _newChoice() {
    _choice++;
    if (_locationNote != null) setState(() => _locationNote = null);
  }

  /// Applies a distance sort only once there is a location to measure from,
  /// asking for it if need be. A city picked by hand stays as it was.
  Future<void> _sortByDistance(String direction) async {
    _newChoice();
    final choice = _choice;
    if (!ref.read(locationControllerProvider).hasGps) {
      setState(() => _locationNote = 'Finding your location…');
      final location = ref.read(locationControllerProvider.notifier);
      final city = ref.read(locationControllerProvider).city;
      await location.useMyLocation();
      if (!mounted) return;
      if (city != null && ref.read(locationControllerProvider).city != city) {
        location.select(city);
      }
      if (choice != _choice) return;
      final found = ref.read(locationControllerProvider);
      if (!found.hasGps) {
        setState(() => _locationNote = _noLocationMessage(found.status));
        return;
      }
    }
    _apply(ref, distanceSort: direction, clearPriceSort: true);
  }

  String _noLocationMessage(LocationStatus status) => switch (status) {
    LocationStatus.denied =>
      "Location wasn't allowed, so events can't be sorted by distance.",
    LocationStatus.deniedForever =>
      "To sort by distance, allow location for chigzo in your phone's Settings.",
    LocationStatus.serviceDisabled =>
      "Turn on your phone's location to sort by distance.",
    LocationStatus.detecting =>
      'Still finding your location. Try again in a moment.',
    _ => "We couldn't find your location. Please try again.",
  };

  void _apply(
    WidgetRef ref, {
    bool? freeOnly,
    bool? paidOnly,
    String? priceSort,
    String? distanceSort,
    bool clearPriceSort = false,
    bool clearDistanceSort = false,
    DateTime? date,
    DateTime? dateFrom,
    bool clearDate = false,
  }) {
    _newChoice();
    final n = ref.read(eventsProvider.notifier);
    n.setFilters(
      freeOnly: freeOnly ?? n.freeOnly,
      paidOnly: paidOnly ?? n.paidOnly,
      priceSort: priceSort,
      distanceSort: distanceSort,
      clearPriceSort: clearPriceSort,
      clearDistanceSort: clearDistanceSort,
      date: date,
      dateFrom: dateFrom,
      clearDate: clearDate,
      clearDateFrom: clearDate,
      category: n.category,
    );
  }

  Future<void> _pickDate(BuildContext context, WidgetRef ref) async {
    final n = ref.read(eventsProvider.notifier);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: n.date ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) {
      _apply(ref, date: picked);
    }
  }

  void _setCategory(WidgetRef ref, String? category) {
    _newChoice();
    final n = ref.read(eventsProvider.notifier);
    n.setFilters(
      freeOnly: n.freeOnly,
      paidOnly: n.paidOnly,
      priceSort: n.priceSort,
      date: n.date,
      dateFrom: n.dateFrom,
      category: category,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Subscribe so the sheet reflects filter changes as they happen: every
    // change publishes a new list state, while the filter values themselves are
    // read from the notifier below.
    ref.watch(eventsProvider);
    final categories =
        ref.watch(categoryCountsProvider).valueOrNull ?? const [];
    final n = ref.read(eventsProvider.notifier);

    final priceValue = n.freeOnly
        ? 'free'
        : n.paidOnly
        ? 'paid'
        : 'any';
    String sortValue;
    if (n.distanceSort == 'nearToFar') {
      sortValue = 'nearToFar';
    } else if (n.distanceSort == 'farToNear') {
      sortValue = 'farToNear';
    } else if (n.priceSort == 'low') {
      sortValue = 'low';
    } else if (n.priceSort == 'high') {
      sortValue = 'high';
    } else if (n.priceSort == 'soonest') {
      sortValue = 'soonest';
    } else {
      sortValue = 'none';
    }
    final explicitDate = (n.date != null && _segmentForDate(n.date!) == null)
        ? n.date
        : null;
    final d = n.date;
    String dateChoice;
    if (n.dateFrom != null) {
      dateChoice = 'upcoming';
    } else if (d == null) {
      dateChoice = 'all';
    } else {
      final seg = _segmentForDate(d);
      if (seg == 'today') {
        dateChoice = 'today';
      } else if (seg == 'tomorrow') {
        dateChoice = 'tomorrow';
      } else {
        dateChoice = 'custom';
      }
    }

    return AppSheet(
      header: Row(
        children: [
          _SheetCloseButton(onTap: () => Navigator.of(context).pop()),
          const SizedBox(width: 10),
          Text(
            'Filters',
            style: CluvoTheme.heading(context: context, fontSize: 20),
          ),
          const Spacer(),
          TextButton(
            onPressed: () {
              _newChoice();
              n.clearFilters();
            },
            style: TextButton.styleFrom(
              foregroundColor: CluvoTheme.accentDeep,
              textStyle: const TextStyle(
                fontFamily: CluvoTheme.bodyFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Reset'),
          ),
        ],
      ),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel(context, 'Price'),
          _chipRow([
            _sheetChip(
              'Any',
              priceValue == 'any',
              () => _apply(ref, freeOnly: false, paidOnly: false),
            ),
            _sheetChip(
              'Free',
              priceValue == 'free',
              () => _apply(ref, freeOnly: true, paidOnly: false),
            ),
            _sheetChip(
              'Paid',
              priceValue == 'paid',
              () => _apply(ref, freeOnly: false, paidOnly: true),
            ),
          ]),
          SizedBox(height: CluvoTheme.gap(context, 16)),
          _sectionLabel(context, 'Sort by'),
          _chipRow([
            _sheetChip(
              'Recommended',
              sortValue == 'none',
              () => _apply(ref, clearPriceSort: true, clearDistanceSort: true),
            ),
            _sheetChip(
              'Soonest',
              sortValue == 'soonest',
              () => _apply(ref, priceSort: 'soonest', clearDistanceSort: true),
            ),
            _sheetChip(
              'Lowest price',
              sortValue == 'low',
              () => _apply(ref, priceSort: 'low', clearDistanceSort: true),
            ),
            _sheetChip(
              'Highest price',
              sortValue == 'high',
              () => _apply(ref, priceSort: 'high', clearDistanceSort: true),
            ),
            _sheetChip(
              'Nearest',
              sortValue == 'nearToFar',
              () => _sortByDistance('nearToFar'),
            ),
            _sheetChip(
              'Farthest',
              sortValue == 'farToNear',
              () => _sortByDistance('farToNear'),
            ),
          ]),
          if (_locationNote != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _locationNote!,
                  style: CluvoTheme.body(
                    fontSize: 12,
                    color: CluvoTheme.muted,
                    height: 1.3,
                  ),
                ),
              ),
            ),
          SizedBox(height: CluvoTheme.gap(context, 16)),
          _sectionLabel(context, 'Date'),
          _chipRow([
            _sheetChip(
              'All',
              dateChoice == 'all',
              () => _apply(ref, clearDate: true),
            ),
            _sheetChip('Today', dateChoice == 'today', () {
              final now = DateTime.now();
              _apply(ref, date: now);
            }),
            _sheetChip('Tomorrow', dateChoice == 'tomorrow', () {
              final now = DateTime.now().add(const Duration(days: 1));
              _apply(ref, date: now);
            }),
            _sheetChip('Upcoming', dateChoice == 'upcoming', () {
              final tomorrow = DateTime.now().add(const Duration(days: 1));
              _apply(ref, dateFrom: tomorrow);
            }),
            AppChip(
              label: explicitDate != null
                  ? _formatShortDate(explicitDate)
                  : 'Pick date',
              icon: AppIcons.events,
              selected: explicitDate != null,
              onTap: () => _pickDate(context, ref),
            ),
            if (explicitDate != null)
              _sheetChip(
                'Clear date',
                false,
                () => _apply(ref, clearDate: true),
              ),
          ]),
          SizedBox(height: CluvoTheme.gap(context, 16)),
          _sectionLabel(context, 'Category'),
          _chipRow([
            _sheetChip(
              'All',
              n.category == null,
              () => _setCategory(ref, null),
            ),
            for (final category in categories)
              _sheetChip(
                category.category,
                n.category == category.category,
                () => _setCategory(
                  ref,
                  n.category == category.category ? null : category.category,
                ),
              ),
          ]),
        ],
      ),
      footer: AppButton(
        label: 'Show events',
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }

  Widget _chipRow(List<Widget> chips) {
    // Wraps, so every choice is visible without a hidden sideways scroll.
    // Each chip keeps its own width instead of filling the line.
    return Wrap(
      spacing: 8,
      runSpacing: 10,
      children: [for (final chip in chips) IntrinsicWidth(child: chip)],
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: CluvoTheme.body(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: CluvoTheme.muted,
          height: 1.3,
        ),
      ),
    );
  }

  Widget _sheetChip(String label, bool selected, VoidCallback onTap) {
    return AppChip(label: label, selected: selected, onTap: onTap);
  }

  String _formatShortDate(DateTime d) {
    return '${d.day} ${_months[d.month - 1]} ${d.year}';
  }
}

/// Circular close control shown at the top of the filter sheet.
class _SheetCloseButton extends StatelessWidget {
  const _SheetCloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Close filters',
      child: Tooltip(
        message: 'Close filters',
        child: Material(
          color: CluvoTheme.paper,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: const SizedBox(
              width: 36,
              height: 36,
              child: Icon(AppIcons.close, size: 18, color: CluvoTheme.ink),
            ),
          ),
        ),
      ),
    );
  }
}
