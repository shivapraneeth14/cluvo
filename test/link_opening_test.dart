import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app.dart';
import 'package:mobile/main.dart' show navigatorKey;
import 'package:mobile/providers/consent_provider.dart';
import 'package:mobile/providers/pending_route_provider.dart';
import 'package:mobile/screens/community_detail_screen.dart';
import 'package:mobile/screens/consent_gate_screen.dart';
import 'package:mobile/screens/event_detail_screen.dart';
import 'package:mobile/services/deep_link_service.dart';
import 'package:mobile/services/pending_payments.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Answers the Terms check only when the test says so.
class _Consent extends ConsentNotifier {
  @override
  Future<bool> check() async => false;

  void answer(bool upToDate) =>
      state = ConsentState(consented: upToDate, upToDate: upToDate);
}

class _MemoryStorage extends GotrueAsyncStorage {
  final _store = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => _store[key];
  @override
  Future<void> setItem({required String key, required String value}) async =>
      _store[key] = value;
  @override
  Future<void> removeItem({required String key}) async => _store.remove(key);
}

String _jwt() {
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${part({'sub': 'user-1', 'exp': 4070908800})}.c2ln';
}

late _Consent _consent;

Future<void> _pump(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _start(WidgetTester tester, {String? pending}) async {
  _consent = _Consent();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        consentProvider.overrideWith((ref) => _consent),
        pendingRouteProvider.overrideWith((ref) => pending),
      ],
      child: const CluvoApp(),
    ),
  );
  await _pump(tester);
}

final _links = DeepLinkService(navigatorKey: navigatorKey);

Future<void> _tap(WidgetTester tester, String link) async {
  final opened = _links.openRoute(DeepLinkService.routeFor(Uri.parse(link))!);
  await _pump(tester);
  await opened;
  await _pump(tester);
}

String? _shownEvent(WidgetTester tester) => tester
    .widgetList<EventDetailScreen>(find.byType(EventDetailScreen))
    .lastOrNull
    ?.id;

String? _shownCommunity(WidgetTester tester) => tester
    .widgetList<CommunityDetailScreen>(find.byType(CommunityDetailScreen))
    .lastOrNull
    ?.id;

void _linkTest(String name, Future<void> Function(WidgetTester) body) =>
    testWidgets(name, (tester) async {
      final errorWidget = ErrorWidget.builder;
      await body(tester);
      ErrorWidget.builder = errorWidget;
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Supabase.instance.client.realtime.disconnect().timeout(
          const Duration(seconds: 2),
          onTimeout: () {},
        ),
      );
      await tester.pump(const Duration(minutes: 2));
    });

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://fake.supabase.co',
      publishableKey: 'fake-publishable-key',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: _MemoryStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
    await Supabase.instance.client.auth.recoverSession(
      jsonEncode({
        'access_token': _jwt(),
        'refresh_token': 'refresh',
        'token_type': 'bearer',
        'expires_in': 3600,
        'expires_at': 4070908800,
        'user': {
          'id': 'user-1',
          'aud': 'authenticated',
          'created_at': '2026-01-01T00:00:00Z',
          'app_metadata': <String, dynamic>{},
          'user_metadata': <String, dynamic>{},
        },
      }),
    );
  });

  setUp(() {
    PendingPayments.checkoutOpen = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('razorpay_flutter'),
          (_) async => null,
        );
  });

  for (final base in ['https://chigzo.com/', 'chigzo://']) {
    _linkTest('$base link while the app starts opens its page', (tester) async {
      await _start(tester);
      await _tap(tester, '${base}events/e1');
      expect(_shownEvent(tester), isNull);
      _consent.answer(true);
      await _pump(tester);
      expect(_shownEvent(tester), 'e1');
    });
  }

  _linkTest('a community link while the app starts opens it', (tester) async {
    await _start(tester);
    await _tap(tester, 'https://chigzo.com/communities/c1');
    _consent.answer(true);
    await _pump(tester);
    expect(_shownCommunity(tester), 'c1');
  });

  _linkTest('the Terms page comes first, then the link', (tester) async {
    await _start(tester);
    await _tap(tester, 'https://chigzo.com/events/e1');
    _consent.answer(false);
    await _pump(tester);
    expect(find.byType(ConsentGateScreen), findsOneWidget);
    expect(_shownEvent(tester), isNull);
    _consent.answer(true);
    await _pump(tester);
    expect(_shownEvent(tester), 'e1');
  });

  _linkTest('a link wins over an interrupted payment', (tester) async {
    await _start(tester, pending: '/events/paid');
    await _tap(tester, 'https://chigzo.com/events/e1');
    _consent.answer(true);
    await _pump(tester);
    expect(_shownEvent(tester), 'e1');
  });

  _linkTest('another event or community replaces the open one', (tester) async {
    await _start(tester);
    _consent.answer(true);
    await _pump(tester);
    await _tap(tester, 'https://chigzo.com/events/e1');
    final first = tester.state(find.byType(EventDetailScreen));
    await _tap(tester, 'https://chigzo.com/events/e2');
    expect(_shownEvent(tester), 'e2');
    expect(first.mounted, isFalse);

    await _tap(tester, 'https://chigzo.com/communities/c1');
    final community = tester.state(find.byType(CommunityDetailScreen));
    await _tap(tester, 'https://chigzo.com/communities/c2');
    expect(_shownCommunity(tester), 'c2');
    expect(community.mounted, isFalse);
  });

  _linkTest('an open payment is finished before the newest link', (
    tester,
  ) async {
    await _start(tester);
    _consent.answer(true);
    await _pump(tester);
    await _tap(tester, 'https://chigzo.com/events/paying');
    PendingPayments.checkoutOpen = true;
    final older = _links.openRoute('/events/e1');
    final newest = _links.openRoute('/events/e2');
    await _pump(tester);
    expect(_shownEvent(tester), 'paying');
    PendingPayments.checkoutOpen = false;
    await _pump(tester);
    await Future.wait([older, newest]);
    await _pump(tester);
    expect(_shownEvent(tester), 'e2');
  });

  test('Android hands links only to DeepLinkService', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(
      manifest,
      matches(RegExp(r'"flutter_deeplinking_enabled"\s+android:value="false"')),
    );
  });
}
