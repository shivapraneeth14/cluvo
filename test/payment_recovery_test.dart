import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/screens/event_detail_screen.dart';
import 'package:mobile/services/pending_payments.dart';
import 'package:mobile/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _event = {
  'id': 'evt-1',
  'title': 'Test Event',
  'description': 'A test event.',
  'price': 10000,
  'status': 'published',
  'location': 'Bangalore',
  'start_date': '2099-01-01T10:00:00.000Z',
  'end_date': '2099-01-01T12:00:00.000Z',
  'capacity': 10,
  'booked_count': 0,
  'discussion_enabled': false,
  'discussion_restricted': false,
  'community_id': 'comm-1',
  'communities': {'name': 'Test Community', 'commission_percent': null},
};

Map<String, dynamic>? _booking;
Map<String, dynamic> _payment = {};

/// What verify-payment answers, one after the other; the last one repeats.
List<Map<String, dynamic>> _answers = [];
int _asked = 0;

class _FakeHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeHttpClient();
}

class _FakeHttpClient implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeHttpRequest(url);

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeHttpRequest(url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpRequest implements HttpClientRequest {
  _FakeHttpRequest(this.url);

  final Uri url;

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  Future<HttpClientResponse> close() async {
    final body = _bodyFor(url);
    return _FakeHttpResponse(utf8.encode(body));
  }

  @override
  Future addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

String _bodyFor(Uri url) {
  final path = url.path;
  if (path.contains('/functions/v1/verify-payment')) {
    _asked++;
    return jsonEncode(_answers.length > 1 ? _answers.removeAt(0) : _answers[0]);
  }
  if (path.contains('/rest/v1/registrations')) return jsonEncode(_booking);
  if (path.contains('/rest/v1/payments')) return jsonEncode([_payment]);
  if (path.contains('/rest/v1/events')) return jsonEncode(_event);
  if (path.contains('/rest/v1/rpc/has_event_permission')) return 'false';
  if (path.contains('/rest/v1/rpc/')) return 'null';
  return '[]';
}

class _FakeHttpResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpResponse(this._body);

  final List<int> _body;

  @override
  int get statusCode => 200;

  @override
  String get reasonPhrase => 'OK';

  @override
  int get contentLength => _body.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  HttpHeaders get headers => _FakeHttpHeaders();

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  bool get persistentConnection => false;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_body]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  String? value(String name) => null;

  @override
  void forEach(void Function(String name, List<String> values) action) =>
      action('content-type', ['application/json']);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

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

String _jwt() {
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${part({'sub': 'user-1', 'exp': 4070908800})}.c2ln';
}

Future<void> _open(WidgetTester tester, {String? note = 'user-1'}) async {
  SharedPreferences.setMockInitialValues({});
  if (note != null) await PendingPayments.save('evt-1', note);
  PendingPayments.simulateRestart();
  _asked = 0;
  HttpOverrides.global = _FakeHttpOverrides();
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        theme: CluvoTheme.lightTheme,
        routerConfig: GoRouter(
          initialLocation: '/events/evt-1',
          routes: [
            GoRoute(
              path: '/events/:id',
              builder: (_, state) =>
                  EventDetailScreen(id: state.pathParameters['id']!),
            ),
            GoRoute(
              path: '/ticket/:id',
              builder: (_, state) =>
                  Text('TICKET ${state.pathParameters['id']}'),
            ),
          ],
        ),
      ),
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The server client works in an isolate, so real time must pass as well.
Future<void> _wait(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds * 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<List<String>> _notes() => PendingPayments.interrupted('user-1');

/// Closes the page and its live updates, which would retry for ever here.
void _screenTest(String name, Future<void> Function(WidgetTester) body) =>
    testWidgets(name, (tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox());
      await Supabase.instance.client.realtime.disconnect();
      await tester.pump(const Duration(seconds: 10));
    });

void main() {
  setUpAll(() async {
    HttpOverrides.global = _FakeHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://fake.supabase.co',
      publishableKey: 'fake-publishable-key',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: _MemoryGotrueAsyncStorage(),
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('razorpay_flutter'),
          (_) async => null,
        );
    _booking = {'id': 'reg-1', 'status': 'pending'};
    _payment = {'status': 'pending'};
    _answers = [
      {'state': 'awaiting'},
    ];
  });

  group('the note', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      PendingPayments.simulateRestart();
    });

    test('is used only after a restart, by the same user', () async {
      await PendingPayments.save('a', 'user-1');
      expect(await PendingPayments.interrupted('user-1'), isEmpty);
      PendingPayments.simulateRestart();
      expect(await PendingPayments.interrupted('user-1'), ['a']);
      expect(await PendingPayments.interrupted('user-2'), isEmpty);
      expect(await PendingPayments.interrupted(null), isEmpty);
    });

    test('is kept per event, newest first, until it is cleared', () async {
      await PendingPayments.save('a', 'user-1');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await PendingPayments.save('b', 'user-1');
      PendingPayments.simulateRestart();
      expect(await PendingPayments.interrupted('user-1'), ['b', 'a']);
      await PendingPayments.clear('b');
      expect(await PendingPayments.interrupted('user-1'), ['a']);
    });

    test('ends after 24 hours, and damaged notes are ignored', () async {
      final old = DateTime.now().subtract(const Duration(hours: 25));
      SharedPreferences.setMockInitialValues({
        'pending_payments': jsonEncode({
          'old': {'user': 'user-1', 'at': old.millisecondsSinceEpoch},
          'bad': 'x',
        }),
      });
      expect(await PendingPayments.interrupted('user-1'), isEmpty);
      SharedPreferences.setMockInitialValues({'pending_payments': 'not json'});
      expect(await PendingPayments.interrupted('user-1'), isEmpty);
      await PendingPayments.save('a', 'user-1');
      PendingPayments.simulateRestart();
      expect(await PendingPayments.interrupted('user-1'), ['a']);
    });
  });

  _screenTest('already booked: opens the ticket', (tester) async {
    _booking = {'id': 'reg-1', 'status': 'confirmed'};
    await _open(tester);
    await _wait(tester, 6);
    expect(find.text('TICKET reg-1'), findsOneWidget);
    expect(await _notes(), isEmpty);
  });

  _screenTest('paid a little later: checks, then opens the ticket', (
    tester,
  ) async {
    _answers = [
      {'state': 'awaiting'},
      {'state': 'provider_error'},
      {'state': 'confirmed'},
    ];
    await _open(tester);
    expect(find.text('Checking your payment'), findsOneWidget);
    expect(find.textContaining('Book · ₹'), findsNothing);
    await _wait(tester, 6);
    expect(find.text('TICKET reg-1'), findsOneWidget);
    expect(await _notes(), isEmpty);
  });

  for (final word in ['paid_needs_repair', 'needs_repair']) {
    _screenTest('$word: payment received, no Pay button', (tester) async {
      _answers = [
        {'state': word},
      ];
      await _open(tester);
      await _wait(tester, 2);
      expect(find.text('Payment received'), findsOneWidget);
      expect(find.byType(ElevatedButton), findsNothing);
      expect(await _notes(), ['evt-1']);
    });
  }

  _screenTest('no answer: keeps checking and asks again next time', (
    tester,
  ) async {
    _answers = [
      {'state': 'provider_error'},
    ];
    await _open(tester);
    await _wait(tester, 22);
    expect(_asked, 10);
    expect(find.text('Checking your payment'), findsOneWidget);
    expect(find.text('Payment failed. Try again.'), findsNothing);
    expect(await _notes(), ['evt-1']);
  });

  _screenTest('nobody paid, seat still held: continue payment', (tester) async {
    _answers = [
      {
        'state': 'awaiting',
        'can_continue': true,
        'expires_at': DateTime.now()
            .add(const Duration(minutes: 8))
            .toUtc()
            .toIso8601String(),
      },
    ];
    await _open(tester);
    await _wait(tester, 7);
    expect(_asked, 3);
    expect(
      find.text('Payment not completed. You can continue it here.'),
      findsOneWidget,
    );
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Continue payment'),
    );
    expect(button.onPressed, isNotNull);
  });

  _screenTest('nobody paid, seat released: can pay again', (tester) async {
    _answers = [
      {'state': 'none', 'rebookable': true},
    ];
    _payment = {'status': 'failed', 'failure_reason': 'checkout_expired'};
    await _open(tester);
    _booking = {'id': 'reg-1', 'status': 'cancelled'};
    await _wait(tester, 3);
    expect(find.widgetWithText(ElevatedButton, 'Book · ₹100'), findsOneWidget);
    expect(await _notes(), isEmpty);
  });

  _screenTest('paid too late: shows the refund', (tester) async {
    _answers = [
      {'state': 'refunded', 'rebookable': false},
    ];
    _payment = {'status': 'refunded', 'refund_status': 'pending'};
    await _open(tester);
    _booking = {'id': 'reg-1', 'status': 'cancelled'};
    await _wait(tester, 3);
    expect(find.text('Refund in progress'), findsOneWidget);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(await _notes(), isEmpty);
  });

  _screenTest('no note, or another user\'s note: nothing changes', (
    tester,
  ) async {
    _booking = {'id': 'reg-1', 'status': 'confirmed'};
    for (final note in [null, 'user-2']) {
      await _open(tester, note: note);
      await _wait(tester, 1);
      expect(find.textContaining('TICKET'), findsNothing);
      expect(find.byType(EventDetailScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
