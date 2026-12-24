import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/theme.dart';
import 'package:mobile/widgets/launch_splash.dart';

void main() {
  setUp(SplashTiming.reset);

  Finder splash() => find.bySemanticsLabel('chigzo, loading');

  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Widget app({
    required bool Function() arrived,
    VoidCallback? onTap,
    bool still = false,
    VoidCallback? onFinished,
  }) => MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: LaunchSplash(
        arrived: arrived,
        onFinished: onFinished,
        child: child!,
      ),
    ),
    home: Center(
      child: TextButton(onPressed: onTap ?? () {}, child: const Text('page')),
    ),
  );

  testWidgets('plays in full, then opens onto the page', (tester) async {
    var taps = 0;
    await tester.pumpWidget(app(arrived: () => true, onTap: () => taps++));
    await run(tester, 860);
    expect(splash(), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.text('page')));
    expect(taps, 0, reason: 'covered pages take no taps');

    await run(tester, 80);
    await tester.tapAt(tester.getCenter(find.text('page')));
    expect(taps, 1, reason: 'taps work as soon as the page opens');

    await run(tester, 340);
    expect(splash(), findsNothing);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('says once when it is over, and not before', (tester) async {
    for (final still in [false, true]) {
      SplashTiming.reset();
      var finished = 0;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        app(arrived: () => true, still: still, onFinished: () => finished++),
      );
      await run(tester, 100);
      expect(finished, 0);
      await run(tester, 1500);
      expect(splash(), findsNothing);
      expect(finished, 1);
    }
  });

  testWidgets('waits for the app however long loading takes', (tester) async {
    var arrived = false;
    await tester.pumpWidget(app(arrived: () => arrived));
    await run(tester, 4000);
    expect(splash(), findsOneWidget);
    arrived = true;
    await run(tester, 400);
    expect(splash(), findsNothing);
  });

  testWidgets('continues from the start-up screen without restarting', (
    tester,
  ) async {
    await tester.pumpWidget(const StartupSplash());
    await run(tester, 880);
    await tester.pumpWidget(app(arrived: () => true));
    await run(tester, 400);
    expect(splash(), findsNothing);
  });

  testWidgets('reduced motion skips the animation', (tester) async {
    await tester.pumpWidget(app(arrived: () => true, still: true));
    await run(tester, 280);
    expect(splash(), findsNothing);
  });

  testWidgets('the page underneath keeps its state', (tester) async {
    final key = GlobalKey();
    var arrived = false;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LaunchSplash(
          arrived: () => arrived,
          child: StatefulBuilder(key: key, builder: (_, _) => const SizedBox()),
        ),
      ),
    );
    final before = key.currentState;
    await run(tester, 1000);
    arrived = true;
    await run(tester, 400);
    expect(key.currentState, same(before));
  });

  testWidgets('draws every moment on every shape', (tester) async {
    for (final size in const [
      Size(320, 568),
      Size(390, 844),
      Size(740, 360),
      Size(820, 1180),
      Size(1440, 900),
    ]) {
      await tester.binding.setSurfaceSize(size);
      for (var ms = 0; ms <= 1400; ms += 50) {
        await tester.pumpWidget(
          CustomPaint(
            size: Size.infinite,
            painter: SplashPainter.at(
              Duration(milliseconds: ms),
              open: ms > 1000 ? (ms - 1000) / 400 : 0,
            ),
          ),
        );
      }
      expect(tester.takeException(), isNull, reason: '$size');
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('phone sizing eases in below 480 and never above', (
    tester,
  ) async {
    Future<List<double>> at(double width) async {
      late List<double> sizes;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: Size(width, 800)),
          child: Builder(
            builder: (context) {
              sizes = [
                CluvoTheme.heading(context: context, fontSize: 36).fontSize!,
                CluvoTheme.heading(context: context, fontSize: 16).fontSize!,
                CluvoTheme.control(context),
                CluvoTheme.gap(context, 20),
              ];
              return const SizedBox();
            },
          ),
        ),
      );
      return sizes;
    }

    for (final width in [480.0, 820.0, 1440.0]) {
      expect(await at(width), [36, 16, CluvoTheme.buttonHeight, 20]);
    }
    final small = await at(320);
    expect(small[0], closeTo(27, .01));
    expect(small[1], 16, reason: 'reading text keeps its size');
    expect(small[2], CluvoTheme.minTouchTarget);
    expect(small[3], closeTo(14, .01));
    expect((await at(390))[0], inExclusiveRange(27, 36));
  });
}
