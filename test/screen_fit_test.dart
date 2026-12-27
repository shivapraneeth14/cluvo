import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/screens/event_detail_screen.dart';
import 'package:mobile/screens/events_browse_screen.dart';
import 'package:mobile/screens/profile_screen.dart';
import 'package:mobile/screens/login_screen.dart';
import 'package:mobile/screens/splash_screen.dart';
import 'package:mobile/theme.dart';
import 'package:mobile/widgets/ui/app_sheet.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Every pop-up must keep its title and buttons on screen on small phones, in
// landscape, with the keyboard open and with large text.

const _quote = {
  'quote': {
    'original_price': 49900,
    'discount_amount': 0,
    'discounted_price': 49900,
    'platform_fee': 2994,
    'commission_percent': 6,
    'total_payable': 52894,
  },
};

class _MemoryGotrueAsyncStorage implements GotrueAsyncStorage {
  final Map<String, String> _store = {};
  @override
  Future<String?> getItem({required String key}) async => _store[key];
  @override
  Future<void> setItem({required String key, required String value}) async =>
      _store[key] = value;
  @override
  Future<void> removeItem({required String key}) async => _store.remove(key);
}

typedef _Screen = ({String name, Size size, double keyboard, double text});

const _screens = <_Screen>[
  (name: 'small phone', size: Size(320, 568), keyboard: 0, text: 1),
  (name: 'short Android', size: Size(360, 640), keyboard: 0, text: 1),
  (name: 'iPhone SE', size: Size(375, 667), keyboard: 0, text: 1),
  (name: 'tall phone', size: Size(390, 844), keyboard: 0, text: 1),
  (name: 'landscape', size: Size(740, 360), keyboard: 0, text: 1),
  (name: 'keyboard', size: Size(390, 844), keyboard: 336, text: 1),
  (name: 'small keyboard', size: Size(360, 640), keyboard: 280, text: 1),
  (name: 'large text', size: Size(360, 640), keyboard: 0, text: 1.6),
  (name: 'large text small', size: Size(320, 568), keyboard: 0, text: 1.6),
  (name: 'tablet', size: Size(820, 1180), keyboard: 0, text: 1),
];

/// Opens a pop-up the way the app does and returns what it was closed with.
Future<List<Object?>> _open(
  WidgetTester tester,
  _Screen screen,
  Future<Object?> Function(BuildContext context) open,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = screen.size;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
  tester.view.viewInsets = FakeViewPadding(bottom: screen.keyboard);
  tester.platformDispatcher.textScaleFactorTestValue = screen.text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final results = <Object?>[];
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: CluvoTheme.lightTheme,
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => results.add(await open(context)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  // Requests and replies are coded in another isolate, which needs real time.
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'overflow on ${screen.name}');
  return results;
}

/// Holds back the server's answer to a coupon until it completes.
Completer<void>? _couponAnswer;
bool _couponFails = false;

void _expectVisible(WidgetTester tester, Finder finder, _Screen screen) {
  final rect = tester.getRect(finder);
  final bottom = screen.size.height - screen.keyboard;
  expect(rect.top, greaterThanOrEqualTo(0), reason: '$finder above screen');
  expect(rect.bottom, lessThanOrEqualTo(bottom + 0.5), reason: '$finder below');
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(screen.size.width));
}

void main() {
  setUpAll(() async {
    // Real letters: the default test font is far wider than the app's.
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final family in manifest.cast<Map<String, dynamic>>()) {
      final loader = FontLoader(family['family'] as String);
      for (final font in (family['fonts'] as List).cast<Map>()) {
        loader.addFont(rootBundle.load(font['asset'] as String));
      }
      await loader.load();
    }
    await Supabase.initialize(
      url: 'https://fake.supabase.co',
      publishableKey: 'fake-publishable-key',
      httpClient: MockClient((request) async {
        final quote = request.url.path.contains('quote-payment');
        final coupon = quote && request.body.contains('coupon_code');
        if (coupon) await _couponAnswer?.future;
        final fails = coupon && _couponFails;
        return http.Response(
          fails
              ? jsonEncode({'error': 'Coupon not found.'})
              : quote
              ? jsonEncode(_quote)
              : '[]',
          fails ? 400 : 200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: _MemoryGotrueAsyncStorage(),
        detectSessionInUri: false,
      ),
    );
  });

  for (final screen in _screens) {
    testWidgets('checkout fits: ${screen.name}', (tester) async {
      final results = await _open(
        tester,
        screen,
        (context) => showAppSheet<Object?>(
          context: context,
          builder: (_) => const CheckoutSheet(
            ticketPaise: 49900,
            platformFeePaise: 2994,
            event: {'id': 'e1', 'title': 'Monsoon Acoustic Sessions'},
          ),
        ),
      );
      // Large text puts the amount on its own line or stacks the buttons.
      final pay = find.ancestor(
        of: find.textContaining(
          RegExp(r'^Continue to payment( · |\n)₹528\.94$'),
        ),
        matching: find.byType(FilledButton),
      );
      _expectVisible(tester, find.text('Book your ticket'), screen);
      _expectVisible(tester, find.text('Not now'), screen);
      _expectVisible(tester, pay, screen);
      expect(tester.widget<FilledButton>(pay).onPressed, isNull);

      // The tick can be reached, unlocks the button, and nothing moves away.
      final tick = find.text('I understand the cancellation policy');
      await tester.ensureVisible(tick);
      await tester.pumpAndSettle();
      _expectVisible(tester, tick, screen);
      await tester.tap(tick);
      await tester.pumpAndSettle();
      _expectVisible(tester, pay, screen);
      await tester.tap(pay);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final result = results.single! as Map<String, dynamic>;
      expect(result['acknowledged'], isTrue);
      expect(result['total'], 52894);
    });

    testWidgets('coupon shows Checking: ${screen.name}', (tester) async {
      await _open(
        tester,
        screen,
        (context) => showAppSheet<Object?>(
          context: context,
          builder: (_) => const CheckoutSheet(
            ticketPaise: 49900,
            platformFeePaise: 2994,
            event: {'id': 'e1', 'title': 'Monsoon Acoustic Sessions'},
          ),
        ),
      );
      final field = find.byType(TextField);
      await tester.ensureVisible(field);
      await tester.enterText(field, 'save10');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Apply'));
      await tester.pumpAndSettle();

      for (final fails in [true, false]) {
        final answer = Completer<void>();
        _couponAnswer = answer;
        _couponFails = fails;
        await tester.tap(find.text('Apply'));
        await tester.pump();
        expect(find.text('Checking…'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Apply'), findsNothing);
        expect(tester.takeException(), isNull);
        answer.complete();
        // The reply needs real time; settling would run into the app's timeout.
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(find.text('Checking…'), findsNothing);
        if (fails) {
          expect(find.text('Coupon not found.'), findsOneWidget);
        } else {
          expect(find.text('Remove'), findsOneWidget);
        }
      }
      _couponAnswer = null;
    });

    testWidgets('cancel dialog fits: ${screen.name}', (tester) async {
      final results = await _open(
        tester,
        screen,
        (context) => showDialog<Object?>(
          context: context,
          builder: (_) => const CancelRegistrationDialog(
            rescheduled: false,
            paid: 52894,
            feeKept: 2994,
            expectedRefund: 49900,
          ),
        ),
      );
      final cancel = find.text('Cancel & refund');
      _expectVisible(tester, find.text('Keep registration'), screen);
      _expectVisible(tester, cancel, screen);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(results, isEmpty, reason: 'must stay locked until ticked');
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(results.single, isTrue);
    });

    testWidgets('free booking cancels without a refund: ${screen.name}', (
      tester,
    ) async {
      await _open(
        tester,
        screen,
        (context) => showDialog<Object?>(
          context: context,
          builder: (_) => const CancelRegistrationDialog(
            rescheduled: false,
            paid: 0,
            feeKept: 0,
            expectedRefund: 0,
          ),
        ),
      );
      _expectVisible(tester, find.text('Cancel booking'), screen);
      expect(find.text('Cancel & refund'), findsNothing);
    });

    testWidgets('delete account fits: ${screen.name}', (tester) async {
      final results = await _open(
        tester,
        screen,
        (context) => showAppSheet<Object?>(
          context: context,
          builder: (_) => const DeleteAccountSheet(),
        ),
      );
      _expectVisible(tester, find.text('Delete account'), screen);
      _expectVisible(tester, find.byType(FilledButton), screen);
      _expectVisible(tester, find.text('Keep account'), screen);
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      _expectVisible(tester, find.byType(CheckboxListTile), screen);
      await tester.tap(find.text('Keep account'));
      await tester.pumpAndSettle();
      expect(results.single, isFalse);
    });

    testWidgets('filters fit: ${screen.name}', (tester) async {
      await _open(
        tester,
        screen,
        (context) => showAppSheet<Object?>(
          context: context,
          builder: (_) => const EventFilterSheet(),
        ),
      );
      _expectVisible(tester, find.text('Filters'), screen);
      _expectVisible(tester, find.text('Reset'), screen);
      _expectVisible(tester, find.textContaining('Show '), screen);
      // Choices sit side by side.
      expect(
        tester.getCenter(find.text('Any').first).dy,
        tester.getCenter(find.text('Free')).dy,
      );
      // No choice hides behind a sideways scroll.
      for (final choice in ['Lowest price', 'Highest price', 'Nearest']) {
        await tester.ensureVisible(find.text(choice));
        await tester.pumpAndSettle();
        _expectVisible(tester, find.text(choice), screen);
      }
    });

    testWidgets('splash and sign-in fit: ${screen.name}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = screen.size;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
      tester.platformDispatcher.textScaleFactorTestValue = screen.text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final router = GoRouter(
        initialLocation: '/splash',
        routes: [
          GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
          GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: CluvoTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeException(), isNull, reason: 'splash');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'sign-in');

      final button = find.ancestor(
        of: find.text('Continue with Google'),
        matching: find.byType(InkWell),
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      _expectVisible(tester, button, (
        name: screen.name,
        size: screen.size,
        keyboard: 0,
        text: screen.text,
      ));
      expect(tester.getSize(button).width, lessThanOrEqualTo(420));
    });
  }
}
