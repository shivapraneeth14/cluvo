import 'package:flutter/material.dart';

import '../theme.dart';
import 'ui/motion.dart';

/// "Not now" and "Continue to payment" at the foot of checkout.
///
/// The label only ever breaks before the amount. When the words themselves do
/// not fit beside "Not now" (large text on a small phone), the buttons stack
/// and the pay button takes the full width.
class CheckoutActions extends StatelessWidget {
  const CheckoutActions({
    super.key,
    required this.amount,
    required this.onLater,
    required this.onContinue,
  });

  final String amount;
  final VoidCallback onLater;
  final VoidCallback? onContinue;

  static const _words = 'Continue to payment';
  static const _later = 'Not now';
  static const _gap = 10.0;
  static const _payPadding = 14.0;
  static const _laterPadding = 18.0;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, box) => _layout(context, box.maxWidth));

  Widget _layout(BuildContext context, double available) {
    final style = (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
        .copyWith(fontWeight: FontWeight.w600);
    double width(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final result = painter.width + 1;
      painter.dispose();
      return result;
    }

    final whole = '$_words · $amount';
    final beside =
        available - width(_later) - _laterPadding * 2 - _gap - _payPadding * 2;
    final stacked = width(_words) > beside;
    final room = stacked ? available - _payPadding * 2 : beside;
    final label = width(whole) <= room ? whole : '$_words\n$amount';
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
    );

    final pay = FilledButton(
      onPressed: onContinue,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(
          horizontal: _payPadding,
          vertical: 8,
        ),
        textStyle: style,
        backgroundColor: CluvoTheme.ink,
        foregroundColor: CluvoTheme.white,
        disabledBackgroundColor: CluvoTheme.disabledFill,
        disabledForegroundColor: CluvoTheme.muted,
        elevation: 0,
        shape: shape,
      ),
      child: Text(label, semanticsLabel: whole, textAlign: TextAlign.center),
    );
    final later = OutlinedButton(
      onPressed: onLater,
      style: OutlinedButton.styleFrom(
        minimumSize: Size(0, stacked ? 48 : 52),
        padding: const EdgeInsets.symmetric(horizontal: _laterPadding),
        textStyle: style,
        foregroundColor: CluvoTheme.ink,
        side: const BorderSide(color: CluvoTheme.line),
        shape: shape,
      ),
      child: const Text(_later),
    );

    final payPress = PressScale(enabled: onContinue != null, child: pay);
    final laterPress = PressScale(child: later);
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [payPress, const SizedBox(height: 8), laterPress],
      );
    }
    return Row(
      children: [
        laterPress,
        const SizedBox(width: _gap),
        Expanded(child: payPress),
      ],
    );
  }
}
