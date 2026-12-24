import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// The opening animation, "The gathering": one dot becomes six people, who meet
/// as the Chigzo asterisk, which lands as the dot in the name. The dot then
/// opens onto the first page.
///
/// It starts from the same still dot as the Android and iPhone launch screens,
/// so the hand-over is not visible. Everything is drawn from elapsed time, so a
/// slow phone skips frames instead of running long.
abstract final class SplashTiming {
  /// The name is complete.
  static const ready = Duration(milliseconds: 900);

  /// The dot opens onto the page.
  static const reveal = Duration(milliseconds: 320);

  /// Reduced motion: a still name, then this short fade.
  static const fade = Duration(milliseconds: 200);

  static Duration? _start;

  /// Time since the first splash frame, shared by every splash widget so the
  /// start-up screen and the app draw the same moment. Call during a frame.
  static Duration elapsed() {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    if (_start == null || now < _start!) _start = now;
    return now - _start!;
  }

  @visibleForTesting
  static void reset() => _start = null;
}

/// Shown while the app sets up its connection, before there is a router.
class StartupSplash extends StatelessWidget {
  const StartupSplash({super.key});

  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.ltr,
    child: SplashCanvas(),
  );
}

/// The splash on its own: the animation, then the name with six small lights
/// circling the dot for as long as the app is still loading.
class SplashCanvas extends StatefulWidget {
  const SplashCanvas({super.key});

  @override
  State<SplashCanvas> createState() => _SplashCanvasState();
}

class _SplashCanvasState extends State<SplashCanvas>
    with SingleTickerProviderStateMixin {
  final _moment = ValueNotifier(const _Moment(Duration.zero, 0));
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (_) => _moment.value = _Moment(SplashTiming.elapsed(), 0),
    )..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _moment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SplashPicture(moment: _moment);
}

/// Keeps the splash over [child] until the app has moved to its first page,
/// then opens the dot onto it. Where the app goes is not decided here.
class LaunchSplash extends StatefulWidget {
  const LaunchSplash({
    super.key,
    required this.arrived,
    required this.child,
    this.onFinished,
  });

  /// Whether the app has left its loading route.
  final bool Function() arrived;

  /// Called once, when the page is fully visible.
  final VoidCallback? onFinished;
  final Widget child;

  @override
  State<LaunchSplash> createState() => _LaunchSplashState();
}

class _LaunchSplashState extends State<LaunchSplash>
    with SingleTickerProviderStateMixin {
  final _moment = ValueNotifier(const _Moment(Duration.zero, 0));
  late final Ticker _ticker;
  Duration? _revealFrom;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  void _tick(Duration _) {
    final now = SplashTiming.elapsed();
    final still = MediaQuery.disableAnimationsOf(context);
    if (_revealFrom == null &&
        widget.arrived() &&
        (still || now >= SplashTiming.ready)) {
      // Taps belong to the page from here on.
      setState(() => _revealFrom = now);
    }
    var open = 0.0;
    if (_revealFrom case final from?) {
      final length = still ? SplashTiming.fade : SplashTiming.reveal;
      open = (now - from).inMicroseconds / length.inMicroseconds;
      if (open >= 1) {
        _ticker.stop();
        setState(() => _done = true);
        widget.onFinished?.call();
        return;
      }
    }
    _moment.value = _Moment(now, open);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _moment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final covering = _revealFrom == null;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Same place in the tree throughout, so the page keeps its state.
        ExcludeSemantics(excluding: !_done && covering, child: widget.child),
        if (!_done)
          IgnorePointer(
            ignoring: !covering,
            child: _SplashPicture(moment: _moment, covering: covering),
          ),
      ],
    );
  }
}

class _SplashPicture extends StatelessWidget {
  const _SplashPicture({required this.moment, this.covering = true});

  final ValueNotifier<_Moment> moment;

  /// While opening, the page underneath sets the status bar and is read out.
  final bool covering;

  @override
  Widget build(BuildContext context) {
    final picture = RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: SplashPainter._(
          moment,
          still: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
        ),
      ),
    );
    if (!covering) return picture;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Semantics(
        label: 'chigzo, loading',
        child: AbsorbPointer(child: picture),
      ),
    );
  }
}

/// [time] since the splash began; [open] runs 0 to 1 as it gives way.
@immutable
class _Moment {
  const _Moment(this.time, this.open);
  final Duration time;
  final double open;
}

class SplashPainter extends CustomPainter {
  SplashPainter._(this._moment, {required this.still})
    : super(repaint: _moment);

  /// One fixed moment, for tests and previews.
  @visibleForTesting
  SplashPainter.at(Duration time, {double open = 0, this.still = false})
    : _moment = ValueNotifier(_Moment(time, open));

  final ValueNotifier<_Moment> _moment;
  final bool still;

  static const _people = [
    CluvoTheme.accent,
    CluvoTheme.lilac,
    Color(0xFFFFD9A0),
    Color(0xFFBFE6D2),
    Color(0xFFFF9D7F),
    Color(0xFFB9A5EC),
  ];

  static double _part(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);
  static double _out(double x) => 1 - math.pow(1 - x, 3).toDouble();
  static double _inOut(double x) =>
      x < .5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3).toDouble() / 2;
  static double _mix(double a, double b, double x) => a + (b - a) * x;

  static void _dot(Canvas canvas, Offset at, double radius, Color color) =>
      canvas.drawCircle(at, math.max(0, radius), Paint()..color = color);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final now = _moment.value;
    final t = now.time.inMicroseconds / 1000;
    final ink = Paint()..color = CluvoTheme.ink;
    final name = _Name(size);

    if (still) {
      final alpha = 1 - now.open;
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0)),
      );
      canvas.drawRect(Offset.zero & size, ink);
      name.paint(canvas, 10000);
      _dot(canvas, name.dot, name.dotRadius, CluvoTheme.accent);
      canvas.restore();
      return;
    }

    canvas.save();
    var hole = 0.0;
    if (now.open > 0) {
      // Everything but a growing circle at the dot, where the page shows.
      final far = Offset(
        math.max(name.dot.dx, size.width - name.dot.dx),
        math.max(name.dot.dy, size.height - name.dot.dy),
      ).distance;
      hole = far * _inOut(now.open) * 1.04;
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addOval(Rect.fromCircle(center: name.dot, radius: hole)),
      );
    }
    canvas.drawRect(Offset.zero & size, ink);
    _gather(canvas, size, name, t);
    name.paint(canvas, t);
    if (now.open == 0) {
      _lights(canvas, name, t);
    } else {
      final edge = size.shortestSide * .09 * (1 - now.open) + 4;
      _dot(canvas, name.dot, hole + edge, CluvoTheme.accent);
    }
    canvas.restore();
  }

  void _gather(Canvas canvas, Size size, _Name name, double t) {
    final centre = size.center(Offset.zero);
    if (t <= 60) {
      // Matches the still launch screens exactly.
      _dot(canvas, centre, 11, CluvoTheme.accent);
      return;
    }
    final land = _inOut(_part(t, 600, 820));
    if (land >= 1) {
      final bounce = 1 + .35 * math.sin(_part(t, 820, 900) * math.pi);
      _dot(canvas, name.dot, name.dotRadius * bounce, CluvoTheme.accent);
      return;
    }
    final go = _out(_part(t, 60, 400));
    final meet = _inOut(_part(t, 360, 620));
    final ring = size.shortestSide * .31;
    final arm = size.shortestSide * .115;
    final at = Offset(
      _mix(centre.dx, name.dot.dx, land),
      _mix(centre.dy, name.dot.dy, land) -
          math.sin(land * math.pi) * size.height * .05,
    );
    final scale = _mix(1, name.dotRadius / arm * .62, land);
    final radius = (_mix(0, ring, go) * (1 - meet) + arm * meet) * scale;
    final person = _mix(arm * .2, arm * .28, meet) * _mix(1, scale * 1.6, land);
    for (var i = 0; i < 6; i++) {
      final angle =
          i * math.pi / 3 -
          1.9 * (1 - meet) +
          go * 1.9 -
          1.9 +
          land * math.pi / 3;
      final spot = at + Offset.fromDirection(angle, radius);
      final color = _people[i];
      if (meet < 1) {
        for (var k = 7; k > 0; k--) {
          final back = k / 7 * (1 - meet) * .55;
          _dot(
            canvas,
            at + Offset.fromDirection(angle - back, radius * (1 - back * .18)),
            person * .8 * (1 - k / 10),
            color.withValues(alpha: (1 - k / 8) * .4 * (1 - meet)),
          );
        }
      }
      if (meet > 0) {
        canvas.drawLine(
          at,
          spot,
          Paint()
            ..color = CluvoTheme.accent.withValues(alpha: meet)
            ..strokeWidth = person * 1.55
            ..strokeCap = StrokeCap.round,
        );
      }
      if (meet < 1) {
        _dot(canvas, spot, person, color.withValues(alpha: 1 - meet * .9));
      }
    }
    if (land > .7) {
      _dot(canvas, at, name.dotRadius * _part(land, .7, 1), CluvoTheme.accent);
    }
  }

  /// Still loading: the six people circle the dot.
  void _lights(Canvas canvas, _Name name, double t) {
    final k = (t - SplashTiming.ready.inMilliseconds) / 1000;
    if (k <= 0) return;
    final fadeIn = math.min(1.0, k * 4);
    for (var i = 0; i < 6; i++) {
      final glow = .35 + .65 * ((math.sin(k * 4 - i) + 1) / 2);
      _dot(
        canvas,
        name.dot +
            Offset.fromDirection(
              i * math.pi / 3 + k * 2.1,
              name.dotRadius * 2.7,
            ),
        name.dotRadius * .32,
        _people[i].withValues(alpha: fadeIn * glow),
      );
    }
  }

  @override
  bool shouldRepaint(SplashPainter old) =>
      old._moment != _moment || old.still != still;
}

/// The logo lettering, sized from the shorter side so it fits any screen.
class _Name {
  _Name(this.size) {
    font = [size.width * .17, size.height * .15, 84.0].reduce(math.min);
    final whole = _text(_word, 1);
    width = whole.width;
    dotRadius = font * .095;
    final gap = font * .05;
    left = (size.width - width - gap - 2 * dotRadius) / 2;
    baseline = size.height * .5 + font * .2;
    dot = Offset(left + width + gap + dotRadius, baseline - dotRadius);
    starts = [
      for (var i = 0; i < _word.length; i++)
        whole.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dx,
    ];
    whole.dispose();
  }

  static const _word = 'chigzo';

  final Size size;
  late final double font, width, dotRadius, left, baseline;
  late final Offset dot;
  late final List<double> starts;

  TextPainter _text(String text, double alpha) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: CluvoTheme.logoFamily,
        fontWeight: FontWeight.w800,
        fontSize: font,
        letterSpacing: -font * .035,
        color: CluvoTheme.paper.withValues(alpha: alpha),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  /// Letters rise one after another from 610 ms.
  void paint(Canvas canvas, double t) {
    if (t <= 610) return;
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(left - 4, baseline - font, width + 8, font * 1.35),
    );
    for (var i = 0; i < _word.length; i++) {
      final from = 610.0 + i * 22;
      final shown = SplashPainter._out(
        SplashPainter._part(t, from, from + 190),
      );
      if (shown <= 0) continue;
      final letter = _text(_word[i], shown);
      final rise =
          baseline -
          letter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      letter.paint(
        canvas,
        Offset(left + starts[i], rise + (1 - shown) * font * .7),
      );
      letter.dispose();
    }
    canvas.restore();
  }
}
