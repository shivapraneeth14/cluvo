import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/models/models.dart';
import 'package:mobile/providers/notification_provider.dart';
import 'package:mobile/screens/notifications_screen.dart';
import 'package:mobile/theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ---------------------------------------------------------------------------
// Offline plumbing: the notifications screen calls Supabase on tap and
// refresh, so the test uses a fake HTTP client returning `[]`.
// ---------------------------------------------------------------------------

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
  Future<HttpClientResponse> close() async =>
      _FakeHttpResponse(utf8.encode('[]'));
  @override
  Future addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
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
  void forEach(void Function(String name, List<String> values) action) {}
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

AppNotification _notification({
  required String id,
  required String title,
  required bool read,
  Map<String, dynamic>? payload,
}) {
  return AppNotification(
    id: id,
    userId: 'u1',
    type: 'new_event',
    title: title,
    body: 'Body for $title',
    payload: payload,
    read: read,
    createdAt: DateTime(2026, 12, 1, 10),
  );
}

Future<void> _pump(WidgetTester tester, List<AppNotification> items) async {
  tester.view.physicalSize = const Size(411, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/notifications',
    routes: [
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/events/:id',
        builder: (context, state) =>
            const Scaffold(body: Text('EVENT DETAIL ROUTE')),
      ),
      GoRoute(
        path: '/payments/:id',
        builder: (context, state) =>
            const Scaffold(body: Text('PAYMENT DETAIL ROUTE')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        notificationsProvider.overrideWith((ref) async => items),
        unreadCountProvider.overrideWith(
          (ref) async => items.where((n) => !n.read).length,
        ),
      ],
      child: MaterialApp.router(
        theme: CluvoTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    HttpOverrides.global = _FakeHttpOverrides();
    await Supabase.initialize(
      url: 'https://fake.supabase.co',
      publishableKey: 'fake-publishable-key',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: _MemoryGotrueAsyncStorage(),
        detectSessionInUri: false,
      ),
    );
  });

  testWidgets('tapping a notification does not navigate anywhere', (
    tester,
  ) async {
    await _pump(tester, [
      _notification(
        id: 'n1',
        title: 'Event reminder',
        read: false,
        payload: {'event_id': 'e1'},
      ),
      _notification(
        id: 'n2',
        title: 'Payment update',
        read: false,
        payload: {'payment_id': 'p1'},
      ),
    ]);

    await tester.tap(find.text('Event reminder'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('EVENT DETAIL ROUTE'), findsNothing);

    await tester.tap(find.text('Payment update'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.text('PAYMENT DETAIL ROUTE'), findsNothing);
  });

  testWidgets('swiping switches between All and Unread', (tester) async {
    await _pump(tester, [
      _notification(id: 'n1', title: 'Event reminder', read: false),
      _notification(id: 'n2', title: 'Payment update', read: true),
    ]);

    // All tab: both cards.
    expect(find.text('Event reminder'), findsOneWidget);
    expect(find.text('Payment update'), findsOneWidget);

    // Swipe left -> Unread tab: only the unread card.
    await tester.drag(find.byType(TabBarView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Event reminder'), findsOneWidget);
    expect(find.text('Payment update'), findsNothing);

    // Swipe right -> back to All: both cards again.
    await tester.drag(find.byType(TabBarView), const Offset(320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Event reminder'), findsOneWidget);
    expect(find.text('Payment update'), findsOneWidget);
  });

  testWidgets('tapping Unread with nothing unread shows the caught-up state', (
    tester,
  ) async {
    await _pump(tester, [
      _notification(id: 'n1', title: 'Event reminder', read: true),
    ]);

    await tester.tap(find.text('Unread'));
    await tester.pumpAndSettle();
    expect(find.text('Event reminder'), findsNothing);
    expect(find.textContaining('caught up'), findsOneWidget);
  });
}
