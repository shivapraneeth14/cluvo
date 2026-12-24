import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/utils/cancellation_terms.dart';
import 'package:mobile/widgets/events/rescheduled_banner.dart';

void main() {
  final start = DateTime.utc(2027, 1, 2, 12, 30);
  final moved = CancellationTerms.parse({
    'rescheduled': true,
    'cancel_until': '2027-01-02T12:30:00+00:00',
    'previous_start': '2026-12-30T12:30:00+00:00',
    'previous_end': '2026-12-30T15:30:00+00:00',
    'start': '2027-01-02T12:30:00+00:00',
    'end': '2027-01-02T15:30:00+00:00',
  })!;

  test('ordinary bookings close 24 hours before, also without an answer', () {
    final edge = start.subtract(const Duration(hours: 24));
    expect(
      cancellationIsClosed(
        null,
        start,
        edge.subtract(const Duration(seconds: 1)),
      ),
      isFalse,
    );
    expect(cancellationIsClosed(null, start, edge), isTrue);
    expect(CancellationTerms.parse(null), isNull);
    expect(CancellationTerms.parse({'rescheduled': true}), isNull);
  });

  test('after a reschedule it stays open until the new start', () {
    expect(
      cancellationIsClosed(
        moved,
        start,
        start.subtract(const Duration(seconds: 1)),
      ),
      isFalse,
    );
    expect(cancellationIsClosed(moved, start, start), isTrue);
  });

  testWidgets('banner shows both schedules and offers the way out', (t) async {
    var asked = 0;
    Widget app(VoidCallback? out) => MaterialApp(
      home: Scaffold(
        body: RescheduledBanner(terms: moved, paid: true, onCantAttend: out),
      ),
    );
    await t.pumpWidget(app(() => asked++));
    expect(find.text('Rescheduled'), findsOneWidget);
    expect(find.textContaining('Before: Wed, 30 Dec 2026'), findsOneWidget);
    expect(find.textContaining('Now: Sat, 2 Jan 2027'), findsOneWidget);
    expect(find.textContaining('platform fee is not refunded'), findsOneWidget);
    await t.tap(find.text("Can't attend"));
    expect(asked, 1);
    // Checked in, or too late: the dates stay, the button goes.
    await t.pumpWidget(app(null));
    expect(find.text('Rescheduled'), findsOneWidget);
    expect(find.text("Can't attend"), findsNothing);
  });
}
