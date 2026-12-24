import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/screens/consent_gate_screen.dart';
import 'package:mobile/screens/login_screen.dart';
import 'package:mobile/theme.dart';
import 'package:mobile/widgets/brand.dart';
import 'package:mobile/widgets/ui/app_button.dart';

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(super.ref) : super() {
    state = const AuthState();
  }
}

Widget _app() {
  return ProviderScope(
    overrides: [authProvider.overrideWith((ref) => _FakeAuthNotifier(ref))],
    child: MaterialApp(theme: CluvoTheme.lightTheme, home: const LoginScreen()),
  );
}

Widget _consentApp() {
  return ProviderScope(
    child: MaterialApp(
      theme: CluvoTheme.lightTheme,
      home: const ConsentGateScreen(),
    ),
  );
}

AppButton _continueButton(WidgetTester tester) {
  return tester.widget<AppButton>(find.widgetWithText(AppButton, 'Continue'));
}

Future<void> _toggleCard(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
}

/// Taps the exact glyph area of a link inside the login legal line.
Future<void> _tapLinkSpan(WidgetTester tester, String linkText) async {
  final finder = find.byWidgetPredicate(
    (w) => w is RichText && w.text.toPlainText().contains(linkText),
  );
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  final full = paragraph.text.toPlainText();
  final start = full.indexOf(linkText);
  expect(
    start,
    greaterThanOrEqualTo(0),
    reason: '$linkText not in the legal line',
  );
  final selection = TextSelection(
    baseOffset: start,
    extentOffset: start + linkText.length,
  );
  final box = paragraph.getBoxesForSelection(selection).first;
  final center = Offset((box.left + box.right) / 2, (box.top + box.bottom) / 2);
  await tester.tapAt(paragraph.localToGlobal(center));
}

void main() {
  testWidgets('Continue stays disabled until both boxes are ticked', (
    tester,
  ) async {
    await tester.pumpWidget(_consentApp());

    expect(_continueButton(tester).onPressed, isNull);

    await _toggleCard(tester, 'I accept the Terms and Privacy Policy');
    expect(_continueButton(tester).onPressed, isNull);

    await _toggleCard(
      tester,
      'I confirm I meet the minimum age for events I book',
    );
    expect(_continueButton(tester).onPressed, isNotNull);
  });

  testWidgets('unticking a box re-disables Continue', (tester) async {
    await tester.pumpWidget(_consentApp());

    await _toggleCard(tester, 'I accept the Terms and Privacy Policy');
    await _toggleCard(
      tester,
      'I confirm I meet the minimum age for events I book',
    );
    expect(_continueButton(tester).onPressed, isNotNull);

    await _toggleCard(tester, 'I accept the Terms and Privacy Policy');
    expect(_continueButton(tester).onPressed, isNull);
  });

  testWidgets('Continue with Google sits near the bottom with breathing room', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app());
    await tester.pump();

    final buttonRect = tester.getRect(find.text('Continue with Google'));
    final legalRect = tester.getRect(find.byType(BrandLegalLine));
    final bottomGap = 844 - legalRect.bottom;

    expect(buttonRect.bottom, lessThan(legalRect.top));
    expect(buttonRect.center.dy, greaterThan(844 * 0.6));
    expect(bottomGap, inInclusiveRange(30, 45));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Privacy Policy link opens the policy dialog', (tester) async {
    await tester.pumpWidget(_app());
    await tester.ensureVisible(find.byType(BrandLegalLine));
    await tester.pump();

    await _tapLinkSpan(tester, 'Privacy Policy');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Privacy Policy'), findsWidgets);
    expect(find.text('Close'), findsOneWidget);
  });

  testWidgets('Terms link opens the policy dialog', (tester) async {
    await tester.pumpWidget(_app());
    await tester.ensureVisible(find.byType(BrandLegalLine));
    await tester.pump();

    await _tapLinkSpan(tester, 'Terms & Conditions');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Terms & Conditions'), findsWidgets);
    expect(find.text('Close'), findsOneWidget);
  });
}
