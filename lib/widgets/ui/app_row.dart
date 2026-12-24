import 'package:flutter/material.dart';

import '../../theme.dart';
import 'app_icons.dart';

/// Standard list row from the design's "Cards and rows" page.
///
/// 16 padding, 14 radius, optional leading visual, title / subtitle stack and
/// a trailing slot (chevron, status pill, amount …).
class AppRow extends StatelessWidget {
  const AppRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.showChevron = false,
    this.titleColor,
    this.trailingGap = 12,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final bool showChevron;
  final Color? titleColor;
  final double trailingGap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CluvoTheme.radiusCard);
    return Material(
      color: CluvoTheme.white,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        hoverColor: Colors.black.withValues(alpha: 0.03),
        child: Padding(
          padding: padding,
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CluvoTheme.body(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: titleColor ?? CluvoTheme.ink,
                        height: 1.3,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CluvoTheme.body(
                          fontSize: 12,
                          color: CluvoTheme.muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                SizedBox(width: trailingGap),
                trailing!,
              ],
              if (showChevron) ...[
                const SizedBox(width: 8),
                const Icon(
                  AppIcons.chevronRight,
                  size: 20,
                  color: CluvoTheme.muted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded square icon tile used as a row leading visual.
class AppIconTile extends StatelessWidget {
  const AppIconTile({
    super.key,
    required this.icon,
    this.size = 36,
    this.background,
    this.color,
  });

  final IconData icon;
  final double size;
  final Color? background;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? CluvoTheme.lilac,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: size * 0.5, color: color ?? CluvoTheme.ink),
    );
  }
}
