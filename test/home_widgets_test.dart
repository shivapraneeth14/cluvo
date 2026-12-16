import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/theme.dart';
import 'package:mobile/widgets/home/home_discovery.dart';
import 'package:mobile/widgets/home/mood_cards.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: CluvoTheme.lightTheme,
  home: Scaffold(body: child),
);

void main() {
  test('kMoods exposes the five mood queries', () {
    expect(kMoods, hasLength(5));
    expect(kMoods.map((m) => m.query), contains('music'));
  });

  testWidgets('HomeMoodGrid scrolls horizontally and reports the mood query', (
    tester,
  ) async {
    String? tapped;
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 390,
          child: HomeMoodGrid(
            moods: kMoods,
            columns: 1,
            onTap: (mood) => tapped = mood.query,
          ),
        ),
      ),
    );

    expect(find.text('Chill evenings'), findsOneWidget);
    expect(find.byType(ListView), findsOneWidget);
    await tester.tap(find.text('Chill evenings'));
    expect(tapped, 'music');
  });
}
