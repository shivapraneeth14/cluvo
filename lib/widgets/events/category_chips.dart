import 'package:flutter/material.dart';

import '../../providers/home_provider.dart';
import '../../theme.dart';
import '../ui/app_chip.dart';

/// Horizontally scrollable category chips sourced from the server-side
/// `event_category_counts` aggregate. When no real categories exist the widget
/// collapses to nothing so the section can be hidden cleanly.
class EventCategoryChips extends StatelessWidget {
  final List<CategoryCount> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final EdgeInsetsGeometry padding;

  const EventCategoryChips({
    super.key,
    required this.categories,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(
      horizontal: CluvoTheme.screenPadding,
    ),
  });

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: CluvoTheme.scaledMinHeight(context, 34),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: categories.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return AppChip(
              label: 'All',
              selected: selected == null,
              onTap: () => onSelected(null),
            );
          }
          final category = categories[index - 1];
          return AppChip(
            label: category.category,
            count: category.count > 0 ? category.count : null,
            selected: selected == category.category,
            onTap: () => onSelected(
              selected == category.category ? null : category.category,
            ),
          );
        },
      ),
    );
  }
}
