// ============================================================================
// Community events — shared filtering helpers + full-screen list.
//
// Community Detail renders a compact preview (first [kEventsPreviewLimit]
// events matching the active filters) and opens this lazy, full-screen
// SliverGrid from its "See all N events" button. Both places use the exact
// same filter/sort helpers and filter controls so they always agree.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../theme.dart';
import '../ui/page_header.dart';
import 'event_grid_card.dart';
import '../ui/app_icons.dart';
import '../ui/motion.dart';

/// Number of event cards shown in the Community Detail preview before the
/// "See all" button appears.
const int kEventsPreviewLimit = 4;

String _eventCategory(Event event, DateTime today) {
  final startDay = DateTime(
    event.startDate.year,
    event.startDate.month,
    event.startDate.day,
  );
  if (startDay.isBefore(today)) return 'past';
  if (startDay.isAtSameMomentAs(today)) return 'today';
  return 'upcoming';
}

/// Applies the community detail filters/sorts in one place so the preview and
/// full-screen list render identical results for the same filter state.
List<Event> filterCommunityEvents(
  List<Event> events, {
  String? category,
  bool freeOnly = false,
  String? priceSort,
  DateTime? pickedDate,
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  final today = DateTime(reference.year, reference.month, reference.day);
  var filtered = category == null
      ? List<Event>.of(events)
      : events.where((e) => _eventCategory(e, today) == category).toList();

  if (freeOnly) {
    filtered = filtered.where((e) => e.price == 0).toList();
  }

  if (pickedDate != null) {
    final pickDay = DateTime(pickedDate.year, pickedDate.month, pickedDate.day);
    filtered = filtered.where((e) {
      final day = DateTime(
        e.startDate.year,
        e.startDate.month,
        e.startDate.day,
      );
      return day.isAtSameMomentAs(pickDay);
    }).toList();
  }

  if (priceSort != null) {
    final ascending = priceSort == 'low';
    filtered.sort(
      (a, b) =>
          ascending ? a.price.compareTo(b.price) : b.price.compareTo(a.price),
    );
  }

  return filtered;
}

String communityEventsEmptyMessage({
  String? category,
  bool freeOnly = false,
  DateTime? pickedDate,
}) {
  if (pickedDate != null) return 'No events on this date.';
  if (freeOnly) return 'No free events in this community.';
  if (category != null) return 'No $category events.';
  return 'No events in this community yet.';
}

bool communityEventFiltersActive({
  bool freeOnly = false,
  String? priceSort,
  DateTime? pickedDate,
}) => freeOnly || priceSort != null || pickedDate != null;

/// Shared date picker matching the community event filter range.
Future<DateTime?> pickCommunityEventDate(
  BuildContext context,
  DateTime? current,
) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: current ?? now,
    firstDate: now.subtract(const Duration(days: 365)),
    lastDate: now.add(const Duration(days: 365)),
  );
}

/// Shared overflow filter menu (price, free, date). [onSelected] receives one
/// of: `all`, `free`, `high`, `low`, `date`.
Future<void> showCommunityEventFilterMenu({
  required BuildContext context,
  required GlobalKey anchorKey,
  bool freeOnly = false,
  String? priceSort,
  DateTime? pickedDate,
  required ValueChanged<String> onSelected,
}) async {
  final box = anchorKey.currentContext?.findRenderObject() as RenderBox?;
  if (box == null) return;
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
  final position = RelativeRect.fromRect(
    Rect.fromPoints(
      box.localToGlobal(Offset.zero, ancestor: overlay),
      box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
    ),
    Offset.zero & overlay.size,
  );

  final active = communityEventFiltersActive(
    freeOnly: freeOnly,
    priceSort: priceSort,
    pickedDate: pickedDate,
  );
  final dateLabel = pickedDate != null
      ? 'Date: ${pickedDate.day}/${pickedDate.month} ✓'
      : null;

  final result = await showMenu<String>(
    context: context,
    position: position,
    elevation: 8,
    color: context.cluvoSurface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    items: [
      PopupMenuItem<String>(
        value: 'all',
        child: _filterMenuItem('All', 'all', !active),
      ),
      PopupMenuItem<String>(
        value: 'free',
        child: _filterMenuItem('Free', 'free', freeOnly),
      ),
      PopupMenuItem<String>(
        value: 'high',
        child: _filterMenuItem(
          'Price: High to Low',
          'high',
          priceSort == 'high',
        ),
      ),
      PopupMenuItem<String>(
        value: 'low',
        child: _filterMenuItem('Price: Low to High', 'low', priceSort == 'low'),
      ),
      PopupMenuItem<String>(
        value: 'date',
        child: _filterMenuItem(
          dateLabel ?? 'Pick Date',
          'date',
          pickedDate != null,
        ),
      ),
    ],
  );
  if (result == null || !context.mounted) return;
  onSelected(result);
}

Widget _filterMenuItem(String label, String option, bool selected) {
  return Row(
    children: [
      Icon(
        selected
            ? AppIcons.check
            : option == 'date'
            ? AppIcons.events
            : option == 'free'
            ? AppIcons.free
            : option == 'all'
            ? AppIcons.filters
            : AppIcons.rupee,
        size: 16,
        color: selected ? CluvoTheme.primary : CluvoTheme.textSecondaryColor,
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: CluvoTheme.textPrimaryColor,
          ),
        ),
      ),
    ],
  );
}

/// All / Today / Upcoming chips for community events.
class CommunityEventFilterChips extends StatelessWidget {
  const CommunityEventFilterChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      scrollDirection: Axis.horizontal,
      children: [
        _chip(context, 'All', null),
        const SizedBox(width: 8),
        _chip(context, 'Today', 'today'),
        const SizedBox(width: 8),
        _chip(context, 'Upcoming', 'upcoming'),
      ],
    );
  }

  Widget _chip(BuildContext context, String label, String? category) {
    final isSelected = selected == category;
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: () => onChanged(isSelected ? null : category),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? CluvoTheme.primary : context.cluvoChipFill,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : context.cluvoTextPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Overflow menu button for price / free / date event filters.
class CommunityEventFilterButton extends StatelessWidget {
  const CommunityEventFilterButton({
    super.key,
    required this.anchorKey,
    required this.active,
    required this.onTap,
  });

  final GlobalKey anchorKey;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: anchorKey,
      child: IconButton(
        onPressed: onTap,
        icon: const Icon(AppIcons.filters),
        style: IconButton.styleFrom(
          backgroundColor: active
              ? CluvoTheme.primary.withValues(alpha: 0.12)
              : context.cluvoChipFill,
          foregroundColor: active
              ? CluvoTheme.primary
              : context.cluvoTextSecondary,
        ),
      ),
    );
  }
}

/// Full-screen, lazily built list of a community's events, reached from the
/// Events tab's "See all N events" button on Community Detail.
class CommunityEventsScreen extends StatefulWidget {
  const CommunityEventsScreen({
    super.key,
    required this.events,
    this.communityName = '',
    this.initialCategory,
    this.initialFreeOnly = false,
    this.initialPriceSort,
    this.initialPickedDate,
  });

  final List<Event> events;
  final String communityName;

  /// Carried over from the detail preview so the screen opens with the same
  /// filters the user was just looking at.
  final String? initialCategory;
  final bool initialFreeOnly;
  final String? initialPriceSort;
  final DateTime? initialPickedDate;

  @override
  State<CommunityEventsScreen> createState() => _CommunityEventsScreenState();
}

class _CommunityEventsScreenState extends State<CommunityEventsScreen> {
  final _filterKey = GlobalKey();
  late String? _eventFilter = widget.initialCategory;
  late bool _freeOnly = widget.initialFreeOnly;
  late String? _priceSort = widget.initialPriceSort;
  late DateTime? _pickedDate = widget.initialPickedDate;

  Future<void> _pickEventDate() async {
    final picked = await pickCommunityEventDate(context, _pickedDate);
    if (picked != null && mounted) {
      setState(() => _pickedDate = picked);
    }
  }

  void _applyFilterOption(String option) {
    switch (option) {
      case 'all':
        setState(() {
          _freeOnly = false;
          _priceSort = null;
          _pickedDate = null;
        });
        break;
      case 'free':
        setState(() => _freeOnly = !_freeOnly);
        break;
      case 'high':
        setState(() => _priceSort = _priceSort == 'high' ? null : 'high');
        break;
      case 'low':
        setState(() => _priceSort = _priceSort == 'low' ? null : 'low');
        break;
      case 'date':
        _pickEventDate();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = filterCommunityEvents(
      widget.events,
      category: _eventFilter,
      freeOnly: _freeOnly,
      priceSort: _priceSort,
      pickedDate: _pickedDate,
    );
    final name = widget.communityName.trim();

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PageHeader(
              title: name.isNotEmpty ? name : 'Events',
              onBack: () => Navigator.of(context).maybePop(),
              backIcon: AppIcons.back,
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const crossGap = 14.0;
                  final contentWidth = constraints.maxWidth > 40
                      ? constraints.maxWidth - 40
                      : 0.0;
                  final columns = CluvoTheme.gridColumns(contentWidth);
                  final cellWidth = columns <= 0
                      ? 0.0
                      : (contentWidth - crossGap * (columns - 1)) / columns;
                  final extent = EventGridCard.gridExtent(context, cellWidth);

                  return CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        sliver: SliverToBoxAdapter(
                          child: Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 36,
                                  child: CommunityEventFilterChips(
                                    selected: _eventFilter,
                                    onChanged: (value) =>
                                        setState(() => _eventFilter = value),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              CommunityEventFilterButton(
                                anchorKey: _filterKey,
                                active: communityEventFiltersActive(
                                  freeOnly: _freeOnly,
                                  priceSort: _priceSort,
                                  pickedDate: _pickedDate,
                                ),
                                onTap: () => showCommunityEventFilterMenu(
                                  context: context,
                                  anchorKey: _filterKey,
                                  freeOnly: _freeOnly,
                                  priceSort: _priceSort,
                                  pickedDate: _pickedDate,
                                  onSelected: _applyFilterOption,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (filtered.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 40,
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    AppIcons.eventBusy,
                                    size: 32,
                                    color: context.cluvoTextSecondary,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    communityEventsEmptyMessage(
                                      category: _eventFilter,
                                      freeOnly: _freeOnly,
                                      pickedDate: _pickedDate,
                                    ),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: context.cluvoTextSecondary,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                          sliver: SliverGrid.builder(
                            itemCount: filtered.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: 16,
                                  crossAxisSpacing: crossGap,
                                  mainAxisExtent: extent,
                                ),
                            itemBuilder: (_, i) => RiseIn(
                              index: i,
                              child: EventGridCard(
                                event: filtered[i],
                                onTap: () =>
                                    context.push('/events/${filtered[i].id}'),
                              ),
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
