import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme.dart';
import 'motion.dart';

/// Opens a bottom sheet that stays inside the part of the screen the customer
/// can see: below the status bar and above the keyboard.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  bool useRootNavigator = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: Motion.overlay(context),
    backgroundColor: backgroundColor ?? CluvoTheme.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: builder,
  );
}

/// Layout shared by the app's sheets. [header] and [footer] never leave the
/// screen; everything in [body] scrolls between them.
///
/// [confirm] is the tick box that unlocks the footer button. It sits above the
/// button, and joins the scrolling part when the screen is very short, such as
/// in landscape or with the keyboard open.
class AppSheet extends StatelessWidget {
  const AppSheet({
    super.key,
    required this.body,
    this.header,
    this.confirm,
    this.footer,
  });

  final Widget? header;
  final Widget body;
  final Widget? confirm;
  final Widget? footer;

  /// Visible height below which the sheet uses almost the whole screen.
  static const double shortHeight = 460;

  /// Larger text needs the extra room as much as a small screen does.
  static bool isShort(BuildContext context, double visibleHeight) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return visibleHeight < shortHeight * math.max(1, textScale);
  }

  static const double _side = 20;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // Under an open keyboard the home indicator is covered, so it needs no gap.
    final homeIndicator = keyboard > 0
        ? 0.0
        : MediaQuery.paddingOf(context).bottom;

    return LayoutBuilder(
      builder: (context, constraints) {
        final screen = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height;
        final visible = math.max(0.0, screen - keyboard);
        final short = isShort(context, visible);
        final maxHeight = short ? math.max(0.0, visible - 12) : visible * 0.88;

        return Padding(
          padding: EdgeInsets.only(bottom: keyboard),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: short ? 8 : 12),
                  child: const Center(child: _Handle()),
                ),
                if (header != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      _side,
                      short ? 8 : 16,
                      _side,
                      short ? 8 : 12,
                    ),
                    child: header,
                  ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      _side,
                      header == null ? 16 : 0,
                      _side,
                      footer == null ? 16 + homeIndicator : 12,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        body,
                        if (short && confirm != null) ...[
                          const SizedBox(height: 8),
                          confirm!,
                        ],
                      ],
                    ),
                  ),
                ),
                if (footer != null) ...[
                  const Divider(height: 1, color: CluvoTheme.line),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      _side,
                      8,
                      _side,
                      (short ? 8 : 12) + homeIndicator,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!short && confirm != null) ...[
                          confirm!,
                          const SizedBox(height: 8),
                        ],
                        footer!,
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: CluvoTheme.line,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}
