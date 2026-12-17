import 'package:flutter/material.dart';

import '../../theme.dart';
import '../ui/app_chip.dart';

/// Horizontally scrolling category filter chips derived from real category
/// data. Includes an "All" option that clears the filter.
class CommunityCategoryChips extends StatelessWidget {
  final List<String> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final EdgeInsetsGeometry padding;

  const CommunityCategoryChips({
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
            label: category,
            selected: selected == category,
            onTap: () => onSelected(category),
          );
        },
      ),
    );
  }
}
