import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/providers/event_provider.dart';
import 'package:mobile/providers/home_provider.dart';
import 'package:mobile/providers/location_provider.dart';
import 'package:mobile/screens/events_browse_screen.dart';
import 'package:mobile/theme.dart';
import 'package:mobile/widgets/ui/app_chip.dart';

// The open panel must redraw on every choice. There is no backend here: the
// list request fails, and the chosen filters and highlights still have to show.
void main() {
  Future<EventsNotifier> openSheet(
    WidgetTester tester, {
    void Function(EventsNotifier)? before,
    _FakeLocation? location,
  }) async {
    tester.view.physicalSize = const Size(1200, 3600);
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        if (location != null)
          locationControllerProvider.overrideWith(() => location),
        categoryCountsProvider.overrideWith(
          (ref) async => const [CategoryCount('Music', 2), CategoryCount('Food', 1)],
        ),
      ],
    );
    addTearDown(container.dispose);
    before?.call(container.read(eventsProvider.notifier));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: EventFilterSheet())),
      ),
    );
    await tester.pumpAndSettle();
    return container.read(eventsProvider.notifier);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  // Chips in the order Price, Sort by, Date, Category. "All" is used twice.
  Finder chip(String label) => find.widgetWithText(AppChip, label);

  /// Selected means both the flag and the colour actually painted.
  bool lit(WidgetTester tester, Finder finder) {
    final selected = tester.widget<AppChip>(finder).selected;
    final fill = tester
        .widget<Material>(find.descendant(of: finder, matching: find.byType(Material)).first)
        .color;
    expect(fill, selected ? CluvoTheme.ink : CluvoTheme.white);
    return selected;
  }

  void expectLit(WidgetTester tester, Map<Finder, bool> chips) {
    chips.forEach((finder, want) => expect(lit(tester, finder), want, reason: '$finder'));
  }

  testWidgets('each choice is highlighted at once and replaces the last one', (tester) async {
    final filters = await openSheet(tester);
    final allDates = chip('All').first;

    await tap(tester, chip('Free'));
    expect(filters.freeOnly, isTrue);
    expectLit(tester, {chip('Free'): true, chip('Any'): false, chip('Paid'): false});

    await tap(tester, chip('Paid'));
    expect((filters.freeOnly, filters.paidOnly), (false, true));
    expectLit(tester, {chip('Paid'): true, chip('Free'): false});

    await tap(tester, chip('Lowest price'));
    expect(filters.priceSort, 'low');
    expectLit(tester, {chip('Lowest price'): true, chip('Recommended'): false});

    await tap(tester, chip('Today'));
    expect(filters.date, isNotNull);
    expectLit(tester, {chip('Today'): true, chip('Tomorrow'): false, allDates: false});

    await tap(tester, chip('Upcoming'));
    expect((filters.date, filters.dateFrom != null), (null, true));
    expectLit(tester, {chip('Upcoming'): true, chip('Today'): false});

    // Choosing a selected option again keeps it, as before.
    await tap(tester, chip('Upcoming'));
    expectLit(tester, {chip('Upcoming'): true});
  });

  testWidgets('choices are cleared at once', (tester) async {
    final filters = await openSheet(tester);
    final allDates = chip('All').first;
    final allCategories = chip('All').last;

    await tap(tester, chip('Music'));
    expect(filters.category, 'Music');
    expectLit(tester, {chip('Music'): true, allCategories: false});

    await tap(tester, chip('Music'));
    expect(filters.category, isNull);
    expectLit(tester, {chip('Music'): false, allCategories: true});

    await tap(tester, chip('Free'));
    await tap(tester, chip('Any'));
    expectLit(tester, {chip('Any'): true, chip('Free'): false});

    await tap(tester, chip('Soonest'));
    await tap(tester, chip('Recommended'));
    expectLit(tester, {chip('Recommended'): true, chip('Soonest'): false});

    await tap(tester, chip('Tomorrow'));
    await tap(tester, allDates);
    expectLit(tester, {allDates: true, chip('Tomorrow'): false});
  });

  const here = LocationState(
    city: 'Hyderabad',
    status: LocationStatus.ready,
    gpsLat: 17.385,
    gpsLng: 78.4867,
  );

  testWidgets('a distance sort with a known location does not ask again', (tester) async {
    final location = _FakeLocation(here, start: here);
    final filters = await openSheet(tester, location: location);
    await tap(tester, chip('Nearest'));
    expect((filters.distanceSort, location.asked), ('nearToFar', 0));
    expectLit(tester, {chip('Nearest'): true, chip('Recommended'): false});
    await tap(tester, chip('Farthest'));
    expect(filters.distanceSort, 'farToNear');
    expectLit(tester, {chip('Farthest'): true, chip('Nearest'): false});
  });

  testWidgets('a distance sort asks for the location, then applies', (tester) async {
    final location = _FakeLocation(here);
    final filters = await openSheet(tester, location: location);
    await tap(tester, chip('Nearest'));
    expect((filters.distanceSort, location.asked), ('nearToFar', 1));
    expectLit(tester, {chip('Nearest'): true});
  });

  for (final (status, message) in [
    (LocationStatus.denied, "wasn't allowed"),
    (LocationStatus.deniedForever, "phone's Settings"),
    (LocationStatus.serviceDisabled, "Turn on your phone's location"),
    (LocationStatus.detecting, 'Still finding'),
    (LocationStatus.idle, "couldn't find"),
  ]) {
    testWidgets('without a location ($status) nothing is sorted and it says why', (tester) async {
      final location = _FakeLocation(LocationState(status: status));
      final filters = await openSheet(tester, location: location);
      await tap(tester, chip('Lowest price'));
      await tap(tester, chip('Farthest'));
      expect((filters.distanceSort, filters.priceSort), (null, 'low'));
      expectLit(tester, {chip('Farthest'): false, chip('Lowest price'): true});
      expect(find.textContaining(message), findsOneWidget);

      await tap(tester, chip('Free'));
      expect(find.textContaining(message), findsNothing);
    });
  }

  testWidgets('a city picked by hand is kept', (tester) async {
    final location = _FakeLocation(here, start: const LocationState(city: 'Mumbai'));
    await openSheet(tester, location: location);
    await tap(tester, chip('Nearest'));
    expect(location.state.city, 'Mumbai');
    expect(location.state.hasGps, isTrue);
  });

  testWidgets('a late location does not override a newer choice', (tester) async {
    final location = _FakeLocation(here)..wait = Completer<void>();
    final filters = await openSheet(tester, location: location);
    await tap(tester, chip('Nearest'));
    expect(find.text('Finding your location…'), findsOneWidget);
    await tap(tester, chip('Highest price'));
    location.wait!.complete();
    await tester.pumpAndSettle();
    expect((filters.distanceSort, filters.priceSort), (null, 'high'));
    expectLit(tester, {chip('Nearest'): false, chip('Highest price'): true});
  });

  testWidgets('Reset returns every highlight at once', (tester) async {
    // Opened with choices already highlighted, so only Reset's own redraw can
    // take the highlights away.
    final filters = await openSheet(
      tester,
      before: (n) => n.setFilters(
        paidOnly: true,
        priceSort: 'high',
        date: DateTime.now(),
        category: 'Food',
      ),
    );
    expectLit(tester, {
      chip('Paid'): true,
      chip('Highest price'): true,
      chip('Today'): true,
      chip('Food'): true,
    });

    await tap(tester, find.text('Reset'));

    expect(filters.hasFilters, isFalse);
    expectLit(tester, {
      chip('Any'): true,
      chip('Recommended'): true,
      chip('All').first: true,
      chip('All').last: true,
      chip('Paid'): false,
      chip('Highest price'): false,
      chip('Today'): false,
      chip('Food'): false,
    });
  });
}

/// Answers a location request with whatever the test sets.
class _FakeLocation extends LocationController {
  _FakeLocation(this.answer, {this.start = const LocationState()});
  final LocationState answer;
  final LocationState start;
  Completer<void>? wait;
  int asked = 0;

  @override
  LocationState build() => start;

  @override
  Future<void> useMyLocation() async {
    asked++;
    if (wait != null) await wait!.future;
    state = answer;
  }
}
