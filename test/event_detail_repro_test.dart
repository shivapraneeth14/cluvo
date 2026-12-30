import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/screens/event_detail_screen.dart';
import 'package:mobile/theme.dart';
import 'package:mobile/widgets/event_discussion.dart';
import 'package:mobile/widgets/media/media_collection_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

List<Map<String, dynamic>> _fakeMedia = [];
List<Map<String, dynamic>> _fakeMessages = [];

Map<String, dynamic> _fakeEvent = {
  'id': 'evt-1',
  'title': 'Test Event',
  'description': 'A test event.',
  'price': 10000,
  'status': 'published',
  'image_url': null,
  'location': 'Bangalore',
  'start_date': '2099-01-01T10:00:00.000Z',
  'end_date': '2099-01-01T12:00:00.000Z',
  'capacity': 10,
  'booked_count': 0,
  'discussion_enabled': true,
  'discussion_restricted': false,
  'community_id': 'comm-1',
};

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
    return _FakeHttpResponse(utf8.encode(_bodyFor(url)));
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
  if (path.contains('realtime')) return '{}';
  if (path.contains('/rest/v1/events')) {
    return jsonEncode({
      ..._fakeEvent,
      'communities': {'name': 'Test Community'},
    });
  }
  if (path.contains('/rest/v1/media')) {
    return jsonEncode(_fakeMedia);
  }
  if (path.contains('/rest/v1/event_messages')) {
    return jsonEncode(_fakeMessages);
  }
  if (path.contains('/rest/v1/community_members')) {
    return '{"community_id":"comm-1","role":"MEMBER"}';
  }
  if (path.contains('/rest/v1/rpc/get_my_discussion_status')) {
    return '{"can_post":true,"ban":null}';
  }
  if (path.contains('/rest/v1/rpc/has_event_permission')) {
    return 'false';
  }
  if (path.contains('/rest/v1/registrations') ||
      path.contains('/rest/v1/profiles')) {
    return 'null';
  }
  if (path.contains('/rest/v1/user_blocks')) {
    return '[]';
  }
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

void main() {
  setUp(() {
    _fakeMedia = [];
    _fakeMessages = [];
  });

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

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('event detail renders in $mode', (tester) async {
      final errors = <FlutterErrorDetails>[];
      final oldOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (!details.toString().contains('No HTTP') &&
            !details.toString().contains('ClientException')) {
          errors.add(details);
        }
      };
      await tester.pumpWidget(
        MaterialApp(
          theme: CluvoTheme.lightTheme,
          darkTheme: CluvoTheme.darkTheme,
          themeMode: mode,
          home: EventDetailScreen(id: 'evt-1'),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = oldOnError;
      expect(
        tester.widgetList(find.byType(ErrorWidget)),
        isEmpty,
        reason: 'no ErrorWidget in $mode',
      );
      expect(errors, isEmpty, reason: 'no FlutterError in $mode');
      expect(
        find.text('Test Event'),
        findsOneWidget,
        reason: 'title rendered in $mode',
      );
      expect(
        find.text('Book · ₹100'),
        findsOneWidget,
        reason: 'action button rendered in $mode',
      );
    });
  }

  testWidgets('seats left are shown only while the event is on offer', (
    tester,
  ) async {
    final original = Map<String, dynamic>.of(_fakeEvent);
    addTearDown(() => _fakeEvent = original);
    for (final (change, shown) in [
      (<String, dynamic>{}, true),
      ({'status': 'cancelled'}, false),
      (
        {
          'start_date': '2020-01-01T10:00:00.000Z',
          'end_date': '2020-01-01T12:00:00.000Z',
        },
        false,
      ),
    ]) {
      _fakeEvent = {...original, ...change};
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: CluvoTheme.lightTheme,
          home: EventDetailScreen(id: 'evt-1'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('10 of 10 tickets left', skipOffstage: false),
        shown ? findsOneWidget : findsNothing,
        reason: '$change',
      );
    }
  });

  testWidgets(
    'Photos tab previews 6 event media and See all opens lazy screen',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      _fakeMedia = [
        for (var i = 0; i < 8; i++)
          {
            'id': 'em$i',
            'mediable_type': 'event',
            'mediable_id': 'evt-1',
            'url': i == 1 ? 'https://cdn.example.com/clip.mp4' : '',
            'thumbnail_url': null,
            'type': i == 1 ? 'video' : 'image',
            'sort_order': i,
            'caption': null,
            'created_at': '2026-01-05T10:00:00Z',
          },
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: CluvoTheme.lightTheme,
          home: const EventDetailScreen(id: 'evt-1'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      await tester.ensureVisible(find.text('Photos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Photos'));
      await tester.pump();
      await tester.ensureVisible(find.text('See all 8 photos & videos'));
      await tester.pumpAndSettle();

      for (var i = 0; i < 6; i++) {
        expect(find.byKey(ValueKey('event-media-tile-em$i')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('event-media-tile-em6')), findsNothing);
      expect(find.byKey(const ValueKey('event-media-tile-em7')), findsNothing);

      await tester.tap(find.text('See all 8 photos & videos'));
      await tester.pumpAndSettle();

      expect(find.byType(MediaCollectionScreen), findsOneWidget);
      final gallery = tester.widget<MediaCollectionScreen>(
        find.byType(MediaCollectionScreen),
      );
      expect(gallery.media.length, 8);
      expect(gallery.title, 'Test Event');
      expect(gallery.gridCrossAxisCount, 3);
      expect(gallery.gridChildAspectRatio, 1.0);
      expect(find.text('8 items'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'EventDiscussion keeps long and many messages in its own scroll',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final longMessage = List.filled(
        40,
        'Long message words keep wrapping inside the chat bubble.',
      ).join(' ');
      _fakeMessages = [
        for (var i = 0; i < 25; i++)
          {
            'id': 'msg$i',
            'event_id': 'evt-1',
            'user_id': 'u2',
            'content': 'Message $i',
            'created_at': '2026-01-05T10:${i.toString().padLeft(2, '0')}:00Z',
            'updated_at': '2026-01-05T10:${i.toString().padLeft(2, '0')}:00Z',
            'profiles': {
              'first_name': 'Asha',
              'last_name': 'Rao',
              'avatar_url': null,
            },
          },
        {
          'id': 'long',
          'event_id': 'evt-1',
          'user_id': 'u1',
          'content': longMessage,
          'created_at': '2026-01-05T11:00:00Z',
          'updated_at': '2026-01-05T11:00:00Z',
          'profiles': {
            'first_name': 'Asha',
            'last_name': 'Rao',
            'avatar_url': null,
          },
        },
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: CluvoTheme.lightTheme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 390,
                height: 360,
                child: EventDiscussion(
                  eventId: 'evt-1',
                  communityId: 'comm-1',
                  discussionEnabled: true,
                  discussionRestricted: false,
                  currentUserId: 'u1',
                  isAdmin: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(tester.takeException(), isNull);
      expect(find.byType(ListView), findsOneWidget);
      expect(find.text(longMessage), findsOneWidget);
      expect(
        tester.getSize(find.text(longMessage)).height,
        greaterThan(360),
        reason: 'the long message wraps instead of being clipped',
      );
      final scrollable = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scrollable.position.maxScrollExtent, greaterThan(0));

      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.enterText(find.byType(TextField), 'A reply');
      expect(find.text('A reply'), findsOneWidget);
    },
  );
}
