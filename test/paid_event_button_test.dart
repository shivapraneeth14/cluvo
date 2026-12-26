import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/screens/event_detail_screen.dart';
import 'package:mobile/theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  'capacity': 1,
  'booked_count': 0,
  'discussion_enabled': false,
  'discussion_restricted': false,
  'community_id': 'comm-1',
};

/// The community's own rate; null means the platform's usual 6%.
num? _commissionPercent;

/// What `event_fee_rates` answers; null when the lookup finds nothing.
Map<String, num>? _feeRates;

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
  if (path.contains('/rest/v1/events')) {
    return jsonEncode({
      ..._fakeEvent,
      'communities': {
        'name': 'Test Community',
        'commission_percent': _commissionPercent,
      },
    });
  }
  if (path.contains('/rest/v1/rpc/event_fee_rates')) {
    return jsonEncode(_feeRates);
  }
  if (path.contains('/rest/v1/media')) {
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

Future<void> _pumpScreen(WidgetTester tester) async {
  HttpOverrides.global = _FakeHttpOverrides();
  await tester.pumpWidget(
    MaterialApp(
      theme: CluvoTheme.lightTheme,
      // The app's own limit on large text, as in app.dart.
      builder: (context, page) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: CluvoTheme.resolveTextScaler(media.textScaler),
          ),
          child: page!,
        );
      },
      home: const EventDetailScreen(id: 'evt-1'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    // The app's own font: the test font is far wider than any real one.
    final figtree = FontLoader('Figtree');
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      figtree.addFont(rootBundle.load('assets/fonts/Figtree-$weight.ttf'));
    }
    await figtree.load();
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

  testWidgets('paid event shows an enabled "Pay" button', (tester) async {
    _fakeEvent['price'] = 10000;

    await _pumpScreen(tester);

    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Pay ₹106'),
    );
    expect(button, isNotNull);
    expect(button.onPressed, isNotNull);
    expect(find.widgetWithText(ElevatedButton, 'Register & Pay'), findsNothing);
  });

  testWidgets('the amount uses the community\'s own fee rate', (tester) async {
    _fakeEvent['price'] = 49900;
    _commissionPercent = 7.5;
    addTearDown(() => _commissionPercent = null);

    await _pumpScreen(tester);

    expect(find.text('Pay ₹536.43'), findsOneWidget);
    expect(find.text('+ ₹37.43 platform fee'), findsOneWidget);
  });

  testWidgets('the amount includes GST on the fee, as on the website', (
    tester,
  ) async {
    _fakeEvent['price'] = 50000;
    _commissionPercent = 6;
    _feeRates = {'commission_percent': 10, 'gst_percent': 18};
    addTearDown(() {
      _commissionPercent = null;
      _feeRates = null;
    });

    await _pumpScreen(tester);

    // 10% of 500 is 50, and 18% of that is 9.
    expect(find.text('Pay ₹559'), findsOneWidget);
    expect(find.text('+ ₹59 platform fee'), findsOneWidget);
  });

  for (final (width, scale) in [(320.0, 1.0), (320.0, 2.0), (390.0, 1.4)]) {
    testWidgets('the whole amount shows at $width px with text at $scale', (
      tester,
    ) async {
      _fakeEvent['price'] = 1234567;
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      await _pumpScreen(tester);

      // 12345.67 and its 6% fee of 740.74.
      final label = find.text('Pay ₹13086.41');
      final text = tester.renderObject<RenderParagraph>(label);
      expect(text.didExceedMaxLines, isFalse);
      expect(find.text('+ ₹740.74 platform fee'), findsOneWidget);
      final button = tester.getRect(find.byType(ElevatedButton));
      final shown = tester.getRect(label);
      expect(button.contains(shown.topLeft), isTrue);
      expect(button.contains(shown.bottomRight), isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('free event keeps the enabled "Register" button', (tester) async {
    _fakeEvent['price'] = 0;

    await _pumpScreen(tester);

    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Register'),
    );
    expect(button, isNotNull);
    expect(button.onPressed, isNotNull);
  });
}
