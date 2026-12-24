import 'package:flutter/material.dart';

import '../../theme.dart';
import 'motion.dart';

/// Button variants defined by the design's "Components" page.
enum AppButtonVariant {
  /// Ink fill, white label — the primary action on every screen.
  primary,

  /// White fill, ink label — secondary actions ("Back to event", "Keep booking").
  secondary,

  /// Danger fill — "Cancel booking".
  destructive,

  /// Accent-tinted fill — low-emphasis destructive / confirmations.
  tinted,

  /// Text-only accent link.
  ghost,
}

/// The single button used across the redesigned app.
///
/// Sized to the design: 52 high, fully rounded, 14 SemiBold label.
/// On web it gets hover + focus states for free from the Material buttons.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.expand = true,
    this.loading = false,
    this.height,
    this.fontSize,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;

  /// Full width by default — the design's primary CTAs always stretch.
  final bool expand;

  final bool loading;
  final double? height;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final h = height ?? CluvoTheme.buttonHeight;
    final textStyle = TextStyle(
      fontFamily: CluvoTheme.bodyFamily,
      fontSize: fontSize ?? 16,
      fontWeight: FontWeight.w600,
    );

    final (bg, fg, border) = switch (variant) {
      AppButtonVariant.primary => (CluvoTheme.ink, CluvoTheme.white, null),
      AppButtonVariant.secondary => (
        CluvoTheme.white,
        CluvoTheme.ink,
        CluvoTheme.line,
      ),
      AppButtonVariant.destructive => (
        CluvoTheme.error,
        CluvoTheme.white,
        null,
      ),
      AppButtonVariant.tinted => (
        CluvoTheme.accentTint,
        CluvoTheme.accentDeep,
        null,
      ),
      AppButtonVariant.ghost => (
        Colors.transparent,
        CluvoTheme.accentDeep,
        null,
      ),
    };

    final radius = BorderRadius.circular(CluvoTheme.radiusPill);
    final disabled = onPressed == null || loading;

    final child = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation(fg),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: variant == AppButtonVariant.ghost
                    ? CluvoTheme.accentDeep
                    : fg),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textStyle.copyWith(
                    color: disabled ? CluvoTheme.muted : fg,
                  ),
                ),
              ),
            ],
          );

    Widget button = SizedBox(
      height: h,
      child: PressScale(enabled: !disabled, child: Material(
        color: disabled ? CluvoTheme.disabledFill : bg,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: disabled ? null : onPressed,
          borderRadius: radius,
          hoverColor: variant == AppButtonVariant.ghost
              ? CluvoTheme.ink.withValues(alpha: 0.04)
              : Colors.black.withValues(alpha: 0.06),
          splashColor: Colors.black.withValues(alpha: 0.04),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: border == null ? null : Border.all(color: border),
            ),
            child: child,
          ),
        ),
      )),
    );

    if (expand) {
      button = SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}

/// Small pill button used in dense rows (e.g. "View ticket", "Join").
class AppMiniButton extends StatelessWidget {
  const AppMiniButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (variant) {
      AppButtonVariant.primary => (CluvoTheme.ink, CluvoTheme.white),
      AppButtonVariant.secondary => (CluvoTheme.white, CluvoTheme.ink),
      AppButtonVariant.destructive => (CluvoTheme.error, CluvoTheme.white),
      AppButtonVariant.tinted => (CluvoTheme.accentTint, CluvoTheme.accentDeep),
      AppButtonVariant.ghost => (Colors.transparent, CluvoTheme.accentDeep),
    };
    final radius = BorderRadius.circular(CluvoTheme.radiusPill);
    return PressScale(enabled: onPressed != null, child: Material(
      color: bg,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        borderRadius: radius,
        child: Container(
          height: CluvoTheme.scaledMinHeight(context, 34),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: variant == AppButtonVariant.secondary
                ? Border.all(color: CluvoTheme.line)
                : null,
          ),
          child: Text(
            label,
            style: CluvoTheme.body(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    ));
  }
}
