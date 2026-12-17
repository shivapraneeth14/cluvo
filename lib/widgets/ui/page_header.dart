import 'package:flutter/material.dart';

import '../../theme.dart';

/// Shared page header used by every full-screen sub-page.
///
/// Replaces the nine hand-rolled 56 px top bars and the two leftover Material
/// [AppBar]s so back affordance, title style, ellipsis behaviour and large-font
/// growth are identical everywhere.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    this.title,
    this.titleWidget,
    this.onBack,
    this.backIcon = Icons.arrow_back_ios_new_rounded,
    this.trailing,
    this.backgroundColor,
  }) : assert(
         title != null || titleWidget != null,
         'Provide title or titleWidget',
       );

  /// Plain text title (single line, ellipsized).
  final String? title;

  /// Custom title (e.g. the wordmark on error states).
  final Widget? titleWidget;

  /// Back handler. When null the leading slot is left empty.
  final VoidCallback? onBack;

  final IconData backIcon;

  /// Right-hand control. Use [PageHeaderTrailingSpacer] to reserve the same
  /// width as the leading circle so the title stays optically centred.
  final Widget? trailing;

  final Color? backgroundColor;

  /// Matches the leading circle (40) + its left margin (12).
  static const Widget trailingSpacer = SizedBox(width: 52);

  @override
  Widget build(BuildContext context) {
    final height = CluvoTheme.scaledMinHeight(context, CluvoTheme.appBarHeight);
    return Container(
      height: height,
      color: backgroundColor,
      child: Row(
        children: [
          const SizedBox(width: 12),
          if (onBack != null)
            _HeaderCircle(icon: backIcon, onTap: onBack!)
          else
            const SizedBox(width: 40),
          Expanded(
            child: Center(
              child: titleWidget ??
                  Text(
                    title!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: CluvoTheme.body(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: CluvoTheme.ink,
                      height: 1.2,
                    ),
                  ),
            ),
          ),
          if (trailing != null)
            Padding(padding: const EdgeInsets.only(right: 12), child: trailing!)
          else
            trailingSpacer,
        ],
      ),
    );
  }

  /// [AppBar]-compatible wrapper for the legacy error scaffolds.
  static PreferredSizeWidget appBar({
    required BuildContext context,
    String? title,
    Widget? titleWidget,
    VoidCallback? onBack,
    IconData backIcon = Icons.arrow_back_ios_new_rounded,
  }) {
    final height = CluvoTheme.scaledMinHeight(context, CluvoTheme.appBarHeight);
    return PreferredSize(
      preferredSize: Size.fromHeight(height),
      child: Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: SafeArea(
          bottom: false,
          child: PageHeader(
            title: title,
            titleWidget: titleWidget,
            onBack: onBack,
            backIcon: backIcon,
          ),
        ),
      ),
    );
  }
}

class _HeaderCircle extends StatelessWidget {
  const _HeaderCircle({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CluvoTheme.white,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 16, color: CluvoTheme.ink),
        ),
      ),
    );
  }
}
