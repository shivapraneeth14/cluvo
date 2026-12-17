import 'package:flutter/material.dart';

import '../../theme.dart';

/// White surface with the design's 18px radius and 16px padding.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radius,
    this.color,
    this.border,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double? radius;
  final Color? color;
  final BorderSide? border;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius ?? CluvoTheme.radiusCard);
    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? CluvoTheme.white,
        borderRadius: r,
        border: border == null ? null : Border.fromBorderSide(border!),
      ),
      child: child,
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      borderRadius: r,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: r,
        hoverColor: Colors.black.withValues(alpha: 0.03),
        child: content,
      ),
    );
  }
}

/// Section heading with an optional trailing action ("See all", "Change").
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.padding = EdgeInsets.zero,
    this.fontSize = 17,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // The action may use up to 40% of the row (ellipsized past that),
          // so it can never steal the title's whole line and overflow the
          // right edge at large font scales.
          final actionMax = constraints.maxWidth * 0.4;
          return Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CluvoTheme.heading(
                    context: context,
                    fontSize: fontSize,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (actionLabel != null) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: actionMax),
                  child: GestureDetector(
                    onTap: onAction,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 4,
                      ),
                      child: Text(
                        actionLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CluvoTheme.accent,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
