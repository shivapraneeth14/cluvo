import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/models/models.dart';
import 'package:mobile/theme.dart';
import 'package:mobile/widgets/events/community_events_screen.dart';
import 'package:mobile/widgets/events/event_grid_card.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Event _event(String id, DateTime start, {double price = 0}) => Event(
  id: id,
  communityId: 'c1',
  title: 'Event $id',
  startDate: start,
  price: price,
  status: 'published',
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 2),
);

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

Widget _app(Widget home) {
  return ProviderScope(
    child: MaterialApp(theme: CluvoTheme.lightTheme, home: home),
  );
}

void main() {
  setUpAll(() async {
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

  group('filterCommunityEvents', () {
    final now = DateTime(2026, 6, 10, 9);
    final today = _event('today', DateTime(2026, 6, 10, 18), price: 0);
    final upcoming = _event('upcoming', DateTime(2026, 6, 20, 18), price: 100);
    final past = _event('past', DateTime(2026, 6, 1, 18), price: 50);
    final events = [today, upcoming, past];

    test('filters by category and keeps everything when null', () {
      expect(filterCommunityEvents(events, now: now).length, 3);
      expect(
        filterCommunityEvents(
          events,
          category: 'today',
          now: now,
        ).map((e) => e.id),
        ['today'],
      );
      expect(
        filterCommunityEvents(
          events,
          category: 'upcoming',
          now: now,
        ).map((e) => e.id),
        ['upcoming'],
      );
      expect(
        filterCommunityEvents(
          events,
          category: 'past',
          now: now,
        ).map((e) => e.id),
        ['past'],
      );
    });

    test('filters free events and an explicitly picked date', () {
      expect(
        filterCommunityEvents(
          events,
          freeOnly: true,
          now: now,
        ).map((e) => e.id),
        ['today'],
      );
      expect(
        filterCommunityEvents(
          events,
          pickedDate: DateTime(2026, 6, 20),
          now: now,
        ).map((e) => e.id),
        ['upcoming'],
      );
    });

    test('sorts by price low to high and high to low', () {
      expect(
        filterCommunityEvents(
          events,
          priceSort: 'low',
          now: now,
        ).map((e) => e.id),
        ['today', 'past', 'upcoming'],
      );
      expect(
        filterCommunityEvents(
          events,
          priceSort: 'high',
          now: now,
        ).map((e) => e.id),
        ['upcoming', 'past', 'today'],
      );
    });

    test('empty messages follow the active filter precedence', () {
      expect(communityEventsEmptyMessage(), 'No events in this community yet.');
      expect(
        communityEventsEmptyMessage(category: 'upcoming'),
        'No upcoming events.',
      );
      expect(
        communityEventsEmptyMessage(freeOnly: true),
        'No free events in this community.',
      );
      expect(
        communityEventsEmptyMessage(
          pickedDate: DateTime(2026, 6, 20),
          freeOnly: true,
          category: 'upcoming',
        ),
        'No events on this date.',
      );
    });
  });

  group('CommunityEventsScreen', () {
    testWidgets('renders a lazy grid starting from the initial filter', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final now = DateTime.now();
      final base = DateTime(now.year, now.month, now.day);
      final events = [
        _event('0', base),
        for (var i = 1; i < 30; i++) _event('$i', base.add(Duration(days: i))),
      ];

      await tester.pumpWidget(
        _app(
          CommunityEventsScreen(
            events: events,
            communityName: 'Sunrise Yoga Collective',
            initialCategory: 'upcoming',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sunrise Yoga Collective'), findsOneWidget);
      // The today event is filtered out by the initial category.
      expect(find.text('Event 0'), findsNothing);
      // Lazy sliver grid only builds the visible cards.
      expect(find.byType(EventGridCard).evaluate().length, lessThan(29));

      await tester.scrollUntilVisible(
        find.text('Event 29'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Event 29'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('filter chips update the visible list', (tester) async {
      final now = DateTime.now();
      final base = DateTime(now.year, now.month, now.day);
      final events = [
        _event('today', base),
        _event('upcoming', base.add(const Duration(days: 2))),
      ];

      await tester.pumpWidget(
        _app(
          CommunityEventsScreen(
            events: events,
            communityName: 'Sunrise Yoga Collective',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.text('Event today'), findsOneWidget);
      expect(find.text('Event upcoming'), findsNothing);

      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('Event upcoming'), findsOneWidget);
    });

    testWidgets('narrow phone width does not overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final now = DateTime.now();
      final base = DateTime(now.year, now.month, now.day);
      final events = [
        for (var i = 0; i < 6; i++)
          _event('$i', base.add(Duration(days: i + 1))),
      ];

      await tester.pumpWidget(
        _app(
          CommunityEventsScreen(
            events: events,
            communityName: 'Sunrise Yoga Collective',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
