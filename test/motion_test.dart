import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/widgets/ui/app_sheet.dart';
import 'package:mobile/widgets/ui/app_skeleton.dart';
import 'package:mobile/widgets/ui/motion.dart';

Widget _app(Widget child, {bool reduced = false}) => MaterialApp(
  builder: (context, page) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
    child: page!,
  ),
  home: Scaffold(body: Center(child: child)),
);

double _scale(WidgetTester tester, Key key) => tester
    .widget<AnimatedScale>(
      find
          .descendant(of: find.byKey(key), matching: find.byType(AnimatedScale))
          .first,
    )
    .scale;

void main() {
  const outer = Key('outer');
  const inner = Key('inner');

  group('PressScale', () {
    testWidgets('settles under the finger and still passes the tap on', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          PressScale(
            key: outer,
            child: InkWell(
              onTap: () => taps++,
              child: const SizedBox(width: 100, height: 60),
            ),
          ),
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(outer)),
      );
      await tester.pump();
      expect(_scale(tester, outer), Motion.pressedScale);
      await finger.up();
      await tester.pumpAndSettle();
      expect(_scale(tester, outer), 1);
      expect(taps, 1);
    });

    testWidgets('only the innermost control settles', (tester) async {
      await tester.pumpWidget(
        _app(
          const PressScale(
            key: outer,
            child: ColoredBox(
              color: Colors.white,
              child: PressScale(
                key: inner,
                child: ColoredBox(
                  color: Colors.red,
                  child: SizedBox(width: 60, height: 60),
                ),
              ),
            ),
          ),
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(inner)),
      );
      await tester.pump();
      expect(_scale(tester, inner), Motion.pressedScale);
      expect(_scale(tester, outer), 1);
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('lets go when the finger scrolls, and stays still when '
        'movement is off', (tester) async {
      const box = ColoredBox(
        color: Colors.white,
        child: SizedBox(width: 100, height: 60),
      );
      await tester.pumpWidget(_app(const PressScale(key: outer, child: box)));
      var finger = await tester.startGesture(
        tester.getCenter(find.byKey(outer)),
      );
      await finger.moveBy(const Offset(0, 20));
      await tester.pump();
      expect(_scale(tester, outer), 1);
      await finger.up();

      await tester.pumpWidget(
        _app(const PressScale(key: outer, child: box), reduced: true),
      );
      finger = await tester.startGesture(tester.getCenter(find.byKey(outer)));
      await tester.pump();
      expect(_scale(tester, outer), 1);
      await finger.up();
    });
  });

  testWidgets('the first four cards rise once; later ones are simply there', (
    tester,
  ) async {
    Widget list(int from) => _app(
      RiseGroup(
        child: Column(
          children: [
            for (var i = 0; i < 6; i++)
              RiseIn(key: ValueKey(from + i), index: i, child: Text('$i')),
          ],
        ),
      ),
    );
    Finder moving() => find.descendant(
      of: find.byType(RiseGroup),
      matching: find.byType(FadeTransition),
    );
    await tester.pumpWidget(list(0));
    expect(moving(), findsNWidgets(4));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.binding.hasScheduledFrame, isFalse);

    // New cards after a filter do not replay it.
    await tester.pumpWidget(list(100));
    expect(moving(), findsNothing);
  });

  testWidgets('content is visible at once when movement is off', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const FadeIn(child: Text('Loaded')), reduced: true),
    );
    final fade = tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.text('Loaded'),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, 1);
  });

  testWidgets('placeholders stand still when movement is off', (tester) async {
    await tester.pumpWidget(_app(const AppSkeleton(width: 80), reduced: true));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  for (final reduced in [false, true]) {
    testWidgets('sheets open ${reduced ? 'at once' : 'in 240 ms'}', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppSheet<void>(
                context: context,
                builder: (_) =>
                    const SizedBox(height: 200, child: Text('Sheet')),
              ),
              child: const Text('Open'),
            ),
          ),
          reduced: reduced,
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(reduced ? Duration.zero : Motion.sheetIn);
      expect(tester.getTopLeft(find.text('Sheet')).dy, 400);
    });
  }

  testWidgets('the tapped poster flies to its event, even when the event is '
      'on the page twice', (tester) async {
    addTearDown(PosterFlight.clear);
    late BuildContext page;
    Widget card(Key key) => PosterCard(
      eventId: '1',
      imageUrl: 'https://example.test/p.jpg',
      onTap: () => Navigator.of(page).push(
        MaterialPageRoute<void>(
          builder: (_) => Hero(
            tag: PosterFlight.tag('1'),
            child: const SizedBox(height: 300, width: 300),
          ),
        ),
      ),
      builder: (onTap, poster) => GestureDetector(
        key: key,
        onTap: onTap,
        child: poster(
          const ColoredBox(
            color: Colors.red,
            child: SizedBox(width: 60, height: 60),
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) {
            page = context;
            return Column(children: [card(outer), card(inner)]);
          },
        ),
      ),
    );
    await tester.tap(find.byKey(inner));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(PosterFlight.imageFor('1'), 'https://example.test/p.jpg');
    expect(PosterFlight.imageFor('2'), isNull);
  });
}
