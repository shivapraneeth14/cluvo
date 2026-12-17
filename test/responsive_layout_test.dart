import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/models/models.dart';
import 'package:mobile/providers/community_provider.dart';
import 'package:mobile/providers/profile_provider.dart';
import 'package:mobile/screens/main_shell.dart';
import 'package:mobile/theme.dart';
import 'package:mobile/widgets/communities/community_join_button.dart';
import 'package:mobile/widgets/communities/community_list_card.dart';
import 'package:mobile/widgets/events/event_grid_card.dart';
import 'package:mobile/widgets/home/home_discovery.dart';
import 'package:mobile/widgets/ui/app_card.dart';
import 'package:mobile/widgets/ui/app_chip.dart';
import 'package:mobile/widgets/ui/app_row.dart';
import 'package:mobile/widgets/ui/page_header.dart';
import 'package:mobile/widgets/ui/status_pill.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ---------------------------------------------------------------------------
// Offline plumbing: the cards read membership/wishlist/auth state, so the test
// installs empty local storage and a fake HTTP client returning `[]`.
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

final _now = DateTime(2026, 12, 1);
final _later = DateTime(2026, 12, 20, 19, 30);

Community _community({
  String name = 'Sunrise Photography Collective and Weekend Darkroom Club',
  String? description =
      'Weekend photo walks, darkroom nights and long conversations about '
      'light, gear and the streets we shoot.',
  String? category = 'Photography and Film',
  int memberCount = 1284,
}) {
  return Community(
    id: 'c1',
    name: name,
    description: description,
    category: category,
    memberCount: memberCount,
    ownerId: 'o1',
    createdAt: _now,
    updatedAt: _now,
  );
}

Event _event({
  String title =
      'Golden hour walk through the old city with a very long title',
  String? location = 'Cubbon Park, Bengaluru — meeting near the west gate',
  String? communityName = 'Sunrise Photography Collective',
}) {
  return Event(
    id: 'e1',
    title: title,
    description: 'A photo walk.',
    category: 'Photography and Film',
    location: location,
    startDate: _later,
    price: 49900,
    communityId: 'c1',
    communityName: communityName,
    createdAt: _now,
    updatedAt: _now,
    status: 'published',
  );
}

Widget _host(Widget child, {double textScale = 1.0}) {
  return ProviderScope(
    overrides: [
      myMembershipsProvider.overrideWith((ref) async => <JoinedCommunity>[]),
    ],
    child: MaterialApp(
      theme: CluvoTheme.lightTheme,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(411, 900),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          backgroundColor: CluvoTheme.paper,
          body: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    ),
  );
}

Future<void> _pumpAt(
  WidgetTester tester,
  Widget child, {
  required double width,
  required double textScale,
  Size viewport = const Size(430, 900),
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_host(child, textScale: textScale));
  await tester.pump();
  expect(
    tester.takeException(),
    isNull,
    reason: 'overflow at width=$width scale=$textScale',
  );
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

  group('CommunityListCard', () {
    for (final width in <double>[280, 320, 350, 390]) {
      for (final scale in <double>[1.0, 1.15, 1.4, 1.6]) {
        testWidgets('w=$width scale=$scale keeps the category tag visible', (
          tester,
        ) async {
          await _pumpAt(
            tester,
            SizedBox(
              width: width,
              child: CommunityListCard(community: _community()),
            ),
            width: width,
            textScale: scale,
          );

          // Regression: the tag used to be 0 px wide because it was the flex
          // child with no maxLines while members/Join were inflexible.
          final tag = find.text('Photography and Film');
          expect(tag, findsOneWidget);
          final tagSize = tester.getSize(tag);
          expect(tagSize.width, greaterThan(40));
          expect(tagSize.height, lessThan(40));
        });
      }
    }
  });

  group('HomeCommunityCard', () {
    for (final width in <double>[280, 320, 390]) {
      for (final scale in <double>[1.0, 1.4, 1.6]) {
        testWidgets('w=$width scale=$scale fits without overflow', (
          tester,
        ) async {
          await _pumpAt(
            tester,
            SizedBox(
              width: width,
              child: SingleChildScrollView(
                child: HomeCommunityCard(
                  community: _community(),
                  width: width,
                ),
              ),
            ),
            width: width,
            textScale: scale,
          );
          final tag = find.text('Photography and Film');
          expect(tag, findsOneWidget);
          expect(tester.getSize(tag).width, greaterThan(40));
        });
      }
    }
  });

  group('EventGridCard', () {
    for (final width in <double>[320, 411, 800]) {
      for (final scale in <double>[1.0, 1.4, 1.6]) {
        testWidgets('grid cell w=$width scale=$scale fits its extent', (
          tester,
        ) async {
          final columns = width >= 800 ? 3 : 2;
          const crossGap = 14.0;
          final cellWidth = (width - 40 - crossGap * (columns - 1)) / columns;
          await _pumpAt(
            tester,
            Builder(
              builder: (context) => SizedBox(
                width: cellWidth,
                height: EventGridCard.gridExtent(context, cellWidth),
                child: EventGridCard(event: _event(), onTap: () {}),
              ),
            ),
            width: width,
            textScale: scale,
          );
        });
      }
    }
  });

  group('shared widgets survive large text', () {
    const widths = <double>[280, 320, 390];
    const scales = <double>[1.0, 1.4, 1.6, 2.0];

    for (final scale in scales) {
      for (final width in widths) {
        testWidgets('AppSectionHeader w=$width scale=$scale', (tester) async {
          await _pumpAt(
            tester,
            SizedBox(
              width: width,
              child: const AppSectionHeader(
                title: 'Popular nearby this weekend',
                actionLabel: 'All communities',
              ),
            ),
            width: width,
            textScale: scale,
          );
        });

        testWidgets('AppSegmented w=$width scale=$scale', (tester) async {
          await _pumpAt(
            tester,
            SizedBox(
              width: width,
              child: AppSegmented(
                labels: const ['Upcoming', 'Past', 'Cancelled'],
                selectedIndex: 0,
                onChanged: (_) {},
                counts: const [12, 4, 2],
              ),
            ),
            width: width,
            textScale: scale,
          );
        });

        testWidgets('AppChip in a scaled track w=$width scale=$scale', (
          tester,
        ) async {
          await _pumpAt(
            tester,
            SizedBox(
              width: width,
              child: Builder(
                builder: (context) => SizedBox(
                  height: CluvoTheme.scaledMinHeight(context, 34),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: const [
                      AppChip(label: 'All', selected: true),
                      SizedBox(width: 8),
                      AppChip(label: 'Photography', count: 12),
                    ],
                  ),
                ),
              ),
            ),
            width: width,
            textScale: scale,
          );
        });

        testWidgets('AppRow w=$width scale=$scale', (tester) async {
          await _pumpAt(
            tester,
            SizedBox(
              width: width,
              child: const AppRow(
                title: 'Payment history and receipts for every booking',
                subtitle: 'Tap to open the full list of payments you have made',
                trailing: Text('12 new'),
                showChevron: true,
              ),
            ),
            width: width,
            textScale: scale,
          );
        });

        testWidgets('PageHeader w=$width scale=$scale', (tester) async {
          await _pumpAt(
            tester,
            SizedBox(
              width: width,
              child: PageHeader(
                title: 'A very long page title that needs to ellipsize',
                onBack: () {},
              ),
            ),
            width: width,
            textScale: scale,
          );
        });
      }
    }

    testWidgets('AppSegmented active pill fills the track height', (
      tester,
    ) async {
      await _pumpAt(
        tester,
        ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppSegmented(
              labels: const ['Terms & Conditions', 'Privacy Policy'],
              selectedIndex: 0,
              onChanged: (_) {},
            ),
          ],
        ),
        width: 390,
        textScale: 1.0,
      );
      final track = tester.getSize(find.byType(AppSegmented));
      final pill = tester.getSize(find.byType(AnimatedContainer).first);
      // 40 track - 8 padding = 32 inner height; 15 was the collapsed bug.
      expect(track.height, 40);
      expect(pill.height, 32);
    });

    testWidgets('CommunityJoinButton keeps its height inside a tall parent', (
      tester,
    ) async {
      // Regression: a min-height-only button with an aligned child stretched
      // to fill a bounded parent (the giant "Join community" pill on the
      // community detail bottom bar).
      await _pumpAt(
        tester,
        SizedBox(
          height: 600,
          child: Align(
            alignment: Alignment.topLeft,
            child: CommunityJoinButton(community: _community()),
          ),
        ),
        width: 320,
        textScale: 1.0,
      );
      final button = find
          .ancestor(
            of: find.text('Join'),
            matching: find.byType(InkWell),
          )
          .first;
      final size = tester.getSize(button);
      expect(size.height, 34);
      expect(size.width, lessThan(160));
    });

    testWidgets('single-line tags and status pills never wrap', (
      tester,
    ) async {
      await _pumpAt(
        tester,
        const Wrap(
          spacing: 8,
          children: [
            AppTag(label: 'Photography and Film', maxWidth: 140),
            AppStatusPill(kind: AppStatusKind.refundInitiated),
          ],
        ),
        width: 320,
        textScale: 1.4,
      );
      for (final label in ['Photography and Film', 'Refund initiated']) {
        final finder = find.text(label);
        if (finder.evaluate().isNotEmpty) {
          expect(tester.getSize(finder).height, lessThan(30));
        }
      }
    });
  });

  group('responsive typography', () {
    test('width factor applies only at normal OS font scale', () {
      expect(CluvoTheme.widthTextFactor(320), 0.94);
      expect(CluvoTheme.widthTextFactor(350), 0.97);
      expect(CluvoTheme.widthTextFactor(411), 1.0);
      expect(CluvoTheme.widthTextFactor(800), 1.0);

      const normal = TextScaler.linear(1.0);
      // Normal OS size: narrow widths shrink everything.
      expect(
        CluvoTheme.resolveTextScaler(normal, 320).scale(1),
        closeTo(0.94, 0.0001),
      );
      expect(
        CluvoTheme.resolveTextScaler(normal, 350).scale(1),
        closeTo(0.97, 0.0001),
      );
      expect(CluvoTheme.resolveTextScaler(normal, 411).scale(1), 1.0);

      // User picked Large text: respected on narrow screens, never shrunk.
      expect(
        CluvoTheme.resolveTextScaler(const TextScaler.linear(1.2), 320).scale(1),
        closeTo(1.2, 0.0001),
      );
      // Largest setting still capped at maxTextScale.
      expect(
        CluvoTheme.resolveTextScaler(const TextScaler.linear(1.6), 320).scale(1),
        closeTo(CluvoTheme.maxTextScale, 0.0001),
      );
      // User picked smaller text: respected as-is, not combined with width.
      expect(
        CluvoTheme.resolveTextScaler(
          const TextScaler.linear(0.85),
          320,
        ).scale(1),
        closeTo(0.85, 0.0001),
      );
    });

    testWidgets('global scaler shrinks text at normal OS size only', (
      tester,
    ) async {
      Future<Size> renderedSize(TextScaler os, double width) async {
        final resolved = CluvoTheme.resolveTextScaler(os, width);
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 900),
                textScaler: resolved,
              ),
              child: Center(
                child: Text(
                  'Sample body copy',
                  style: CluvoTheme.body(fontSize: 14),
                ),
              ),
            ),
          ),
        );
        return tester.getSize(find.text('Sample body copy'));
      }

      const normal = TextScaler.linear(1.0);
      final normal320 = await renderedSize(normal, 320);
      final normal411 = await renderedSize(normal, 411);
      expect(normal320.height, lessThan(normal411.height));

      const large = TextScaler.linear(1.2);
      final large320 = await renderedSize(large, 320);
      final large411 = await renderedSize(large, 411);
      expect(large320.height, large411.height);
    });

    testWidgets('AppSectionHeader keeps base size; global scaler shrinks it', (
      tester,
    ) async {
      Future<double> titleSizeAt(double width) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: CluvoTheme.lightTheme,
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(size: Size(width, 900)),
                child: const AppSectionHeader(title: 'Popular nearby'),
              ),
            ),
          ),
        );
        final text = tester.widget<Text>(find.text('Popular nearby'));
        return text.style!.fontSize!;
      }

      expect(await titleSizeAt(320), 17);
      expect(await titleSizeAt(411), 17);
    });
  });

  group('home horizontal strips', () {
    for (final scale in <double>[1.0, 1.4]) {
      testWidgets('event cards scroll sideways at w=320 scale=$scale', (
        tester,
      ) async {
        await _pumpAt(
          tester,
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HomeEventCard(event: _event(), width: 200),
                const SizedBox(width: 12),
                HomeEventCard(event: _event(), width: 200),
              ],
            ),
          ),
          width: 320,
          textScale: scale,
          viewport: const Size(320, 900),
        );
      });

      testWidgets('community cards scroll sideways at w=320 scale=$scale', (
        tester,
      ) async {
        await _pumpAt(
          tester,
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HomeCommunityCard(community: _community(), width: 246),
                  const SizedBox(width: 12),
                  HomeCommunityCard(
                    community: _community(
                      name: 'Art',
                      description: '',
                      category: null,
                    ),
                    width: 246,
                  ),
                ],
              ),
            ),
          ),
          width: 320,
          textScale: scale,
          viewport: const Size(320, 900),
        );
        final cards = find.byType(HomeCommunityCard);
        expect(tester.getSize(cards.at(0)).height,
            tester.getSize(cards.at(1)).height);
      });
    }

    testWidgets(
      'home strips equalise card heights for short and long content',
      (tester) async {
        await _pumpAt(
          tester,
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HomeEventCard(event: _event(), width: 200),
                  const SizedBox(width: 12),
                  HomeEventCard(
                    event: _event(
                      title: 'Short',
                      location: null,
                      communityName: null,
                    ),
                    width: 200,
                  ),
                ],
              ),
            ),
          ),
          width: 320,
          textScale: 1.0,
          viewport: const Size(320, 900),
        );
        final cards = find.byType(HomeEventCard);
        expect(
          tester.getSize(cards.at(0)).height,
          tester.getSize(cards.at(1)).height,
        );
        final shortTitle = find.text('Short');
        final longTitle = find.textContaining('Golden hour walk');
        expect(
          tester.getSize(shortTitle).height,
          closeTo(tester.getSize(longTitle).height, 0.01),
        );
      },
    );
  });

  group('card size consistency', () {
    testWidgets('EventGridCard reserves title/venue lines so rows align', (
      tester,
    ) async {
      final cellWidth = 140.0;
      await _pumpAt(
        tester,
        Builder(
          builder: (context) {
            final h = EventGridCard.gridExtent(context, cellWidth);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: cellWidth,
                  height: h,
                  child: EventGridCard(event: _event(), onTap: () {}),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: cellWidth,
                  height: h,
                  child: EventGridCard(
                    event: _event(
                      title: 'Short',
                      location: null,
                      communityName: null,
                    ),
                    onTap: () {},
                  ),
                ),
              ],
            );
          },
        ),
        width: 320,
        textScale: 1.0,
      );
      final shortTitle = find.text('Short');
      final longTitle = find.textContaining('Golden hour walk');
      expect(
        tester.getSize(shortTitle).height,
        closeTo(tester.getSize(longTitle).height, 0.01),
      );
    });

    testWidgets('CommunityListCard height ignores description length', (
      tester,
    ) async {
      await _pumpAt(
        tester,
        SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CommunityListCard(community: _community()),
              const SizedBox(height: 10),
              CommunityListCard(
                community: _community(
                  name: 'Art',
                  description: '',
                  category: null,
                ),
              ),
            ],
          ),
        ),
        width: 320,
        textScale: 1.0,
      );
      final cards = find.byType(CommunityListCard);
      expect(
        tester.getSize(cards.at(0)).height,
        tester.getSize(cards.at(1)).height,
      );
    });

    testWidgets('long community names use two lines but keep card heights', (
      tester,
    ) async {
      await _pumpAt(
        tester,
        SizedBox(
          width: 280,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CommunityListCard(
                community: _community(memberCount: 1),
              ),
              const SizedBox(height: 10),
              CommunityListCard(
                community: _community(
                  name: 'Art',
                  description: '',
                  category: null,
                ),
              ),
            ],
          ),
        ),
        width: 280,
        textScale: 1.0,
      );
      final cards = find.byType(CommunityListCard);
      expect(
        tester.getSize(cards.at(0)).height,
        tester.getSize(cards.at(1)).height,
      );
      // Singular member count avoids the truncation "1 mem...".
      expect(find.text('1 member'), findsOneWidget);
      // Long names wrap to two lines instead of clipping after "TE SOJ...".
      final longTitle = find.textContaining('Sunrise Photography');
      final shortTitle = find.text('Art');
      expect(
        tester.getSize(longTitle).height,
        greaterThan(tester.getSize(shortTitle).height * 1.5),
      );
    });
  });

  group('price on event cards', () {
    testWidgets('shows just the price, without a "From" prefix', (
      tester,
    ) async {
      await _pumpAt(
        tester,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 180,
              height: 300,
              child: EventGridCard(event: _event(), onTap: () {}),
            ),
            const SizedBox(width: 12),
            HomeEventCard(event: _event(), width: 180),
          ],
        ),
        width: 390,
        textScale: 1.0,
      );
      // _event() price is 49900 paise -> ₹499.
      expect(find.text('₹499'), findsNWidgets(2));
      expect(find.textContaining('From'), findsNothing);
    });
  });

  group('screen-size tiers', () {
    test('gridColumns picks 2 / 3 / 4 columns by usable width', () {
      expect(CluvoTheme.gridColumns(240), 2); // 280 dp phone
      expect(CluvoTheme.gridColumns(371), 2); // 411 dp phone
      expect(CluvoTheme.gridColumns(560), 3); // 600 dp tablet / landscape
      expect(CluvoTheme.gridColumns(760), 3); // 800 dp tablet
      expect(CluvoTheme.gridColumns(860), 4); // 900 dp wide
      expect(CluvoTheme.gridColumns(1160), 4); // 1200 dp desktop
    });

    testWidgets('bottom nav labels shrink-to-fit instead of truncating', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(280, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final osScale in [1.0, 1.4]) {
        final router = GoRouter(
          initialLocation: '/home',
          routes: [
            StatefulShellRoute.indexedStack(
              builder: (context, state, navigationShell) =>
                  MainShell(navigationShell: navigationShell),
              branches: [
                for (final name in const [
                  'home',
                  'events',
                  'communities',
                  'dine',
                  'profile',
                ])
                  StatefulShellBranch(
                    routes: [
                      GoRoute(
                        path: '/$name',
                        builder: (context, state) => const SizedBox.shrink(),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [profileProvider.overrideWith((ref) async => null)],
            child: MaterialApp.router(
              theme: CluvoTheme.lightTheme,
              routerConfig: router,
              builder: (context, child) {
                final media = MediaQuery.of(context);
                final resolved = CluvoTheme.resolveTextScaler(
                  TextScaler.linear(osScale),
                  media.size.width,
                );
                return MediaQuery(
                  data: media.copyWith(textScaler: resolved),
                  child: child ?? const SizedBox.shrink(),
                );
              },
            ),
          ),
        );
        await tester.pump();

        final label = find.text('Communities');
        expect(label, findsOneWidget);
        // Five equal tabs across 280 dp -> 56 dp each; the painted label
        // (after FittedBox scaling) stays inside its tab.
        final rect = tester.getRect(label);
        expect(rect.width, lessThanOrEqualTo(56.01));
        expect(tester.takeException(), isNull);
      }
    });
  });
}
