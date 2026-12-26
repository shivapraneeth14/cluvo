import 'package:flutter/material.dart';

import '../../theme.dart';
import 'motion.dart';

/// Pill chip used for categories, filters and recent searches.
///
/// Design: 34 high, fully rounded. Selected = ink fill / white label,
/// unselected = white fill / ink label.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CluvoTheme.radiusPill);
    final fg = selected ? CluvoTheme.white : CluvoTheme.ink;

    return PressScale(enabled: onTap != null, child: Material(
      color: selected ? CluvoTheme.ink : CluvoTheme.white,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        hoverColor: selected
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.04),
        child: Container(
          // Fixed scaled height: an alignment-only Container under a bounded
          // parent would otherwise stretch to fill it.
          height: CluvoTheme.scaledMinHeight(context, 34),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: selected ? null : Border.all(color: CluvoTheme.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: CluvoTheme.body(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: fg,
                  height: 1.2,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: CluvoTheme.body(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: selected ? CluvoTheme.white : CluvoTheme.muted,
                    height: 1.2,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ));
  }
}

/// Segmented control (Upcoming / Past / Cancelled, Photos / Videos …).
class AppSegmented extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.counts,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  /// Optional per-segment counts rendered as "Label · 48".
  final List<int>? counts;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CluvoTheme.radiusPill);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: CluvoTheme.milkyFill,
        borderRadius: radius,
      ),
      // Inner height must be explicit: the active pill uses alignment to fill
      // its segment, which only works when the Row hands it a bounded height.
      child: SizedBox(
        height: CluvoTheme.scaledMinHeight(context, 32),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: Motion.colour,
                  curve: Curves.easeOut,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selectedIndex
                        ? CluvoTheme.white
                        : Colors.transparent,
                    borderRadius: radius,
                  ),
                  child: Text(
                    counts == null || counts![i] == 0
                        ? labels[i]
                        : '${labels[i]} · ${counts![i]}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CluvoTheme.body(
                      fontSize: 14,
                      fontWeight: i == selectedIndex
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: i == selectedIndex
                          ? CluvoTheme.ink
                          : CluvoTheme.muted,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Read-only label pill ("Running", "Music").
///
/// Always a single ellipsized line: inside a tight row the tag must shrink to
/// "Photogra…" rather than wrap one character per line (which collapsed it to
/// zero width and clipped it out of community cards).
class AppTag extends StatelessWidget {
  const AppTag({super.key, required this.label, this.maxWidth = 160});

  final String label;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: CluvoTheme.milkyFill,
          borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          softWrap: false,
          style: CluvoTheme.body(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: CluvoTheme.ink,
            height: 1.3,
          ),
        ),
      ),
    );
  }
}
