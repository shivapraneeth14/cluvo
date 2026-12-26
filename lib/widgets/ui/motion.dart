import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../theme.dart';

/// Every movement in the app: small, short, and only position, size and
/// transparency, so budget phones keep up. "Remove animations" in the phone's
/// settings turns the movement off.
///
/// Payment steps, QR codes and error messages never wait for any of this.
abstract final class Motion {
  static const Duration press = Duration(milliseconds: 120);
  static const Duration colour = Duration(milliseconds: 160);
  static const Duration fade = Duration(milliseconds: 160);
  static const Duration rise = Duration(milliseconds: 240);
  static const Duration riseGap = Duration(milliseconds: 40);
  static const Duration sheetIn = Duration(milliseconds: 240);
  static const Duration sheetOut = Duration(milliseconds: 200);
  static const Duration poster = Duration(milliseconds: 280);
  static const double pressedScale = 0.97;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Opening and closing of sheets and dialogs.
  static AnimationStyle overlay(BuildContext context) => reduced(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: sheetIn,
          reverseDuration: sheetOut,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
}

/// Settles [child] slightly while a finger is on it. It only watches the touch:
/// taps, scrolling and accessibility stay with the child.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  /// The innermost control under the finger claims the touch, so a heart on a
  /// card does not press the card as well.
  static int? _claimed;

  Offset? _start;

  void _release() {
    if (_start != null) setState(() => _start = null);
  }

  @override
  Widget build(BuildContext context) {
    final pressed =
        _start != null && widget.enabled && !Motion.reduced(context);
    return Listener(
      onPointerDown: (event) {
        if (!widget.enabled || _claimed == event.pointer) return;
        _claimed = event.pointer;
        setState(() => _start = event.position);
      },
      onPointerMove: (event) {
        final start = _start;
        // The finger is scrolling, not pressing.
        if (start != null && (event.position - start).distance > 10) {
          _release();
        }
      },
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: AnimatedScale(
        scale: pressed ? Motion.pressedScale : 1,
        duration: Motion.press,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Fades loaded content in where its placeholder was.
class FadeIn extends StatelessWidget {
  const FadeIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      _Entrance(duration: Motion.fade, child: child);
}

/// Lets the first cards on a page rise into place once. Cards that appear
/// later, by scrolling or filtering, are simply there.
class RiseGroup extends StatefulWidget {
  const RiseGroup({super.key, required this.child});

  final Widget child;

  @override
  State<RiseGroup> createState() => _RiseGroupState();
}

class _RiseGroupState extends State<RiseGroup> {
  final Set<int> _played = {};

  /// True the first time each of the first four positions is shown.
  bool _claim(int index) => index < 4 && _played.add(index);

  @override
  Widget build(BuildContext context) =>
      _RiseScope(state: this, child: widget.child);
}

class _RiseScope extends InheritedWidget {
  const _RiseScope({required this.state, required super.child});

  final _RiseGroupState state;

  @override
  bool updateShouldNotify(_RiseScope old) => false;
}

/// The card at [index] of a [RiseGroup].
class RiseIn extends StatefulWidget {
  const RiseIn({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<RiseIn> {
  late final bool _rises =
      context.getInheritedWidgetOfExactType<_RiseScope>()?.state._claim(
        widget.index,
      ) ??
      false;

  @override
  Widget build(BuildContext context) => _rises
      ? _Entrance(
          duration: Motion.rise,
          delay: Motion.riseGap * widget.index,
          rise: 8,
          child: widget.child,
        )
      : widget.child;
}

class _Entrance extends StatefulWidget {
  const _Entrance({
    required this.duration,
    required this.child,
    this.delay = Duration.zero,
    this.rise = 0,
  });

  final Duration duration;
  final Duration delay;
  final double rise;
  final Widget child;

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.delay + widget.duration,
  );
  late final CurvedAnimation _shown = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      widget.delay.inMilliseconds / _controller.duration!.inMilliseconds,
      1,
      curve: Curves.easeOut,
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _controller.value = 1;
    } else if (_controller.isDismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _shown.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final faded = FadeTransition(opacity: _shown, child: widget.child);
    if (widget.rise == 0) return faded;
    return AnimatedBuilder(
      animation: _shown,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, widget.rise * (1 - _shown.value)),
        child: child,
      ),
      child: faded,
    );
  }
}

/// The poster a customer just tapped, so the event page can grow it into place.
///
/// Only the tapped card takes part: the same event may be on screen twice.
abstract final class PosterFlight {
  static final ValueNotifier<Object?> _card = ValueNotifier(null);
  static String? _eventId;
  static String? _imageUrl;

  /// The tapped image for [eventId], if the customer came from its card.
  static String? imageFor(String eventId) =>
      _eventId == eventId ? _imageUrl : null;

  static Object tag(String eventId) => 'event-poster-$eventId';

  static void clear() {
    _card.value = null;
    _eventId = null;
    _imageUrl = null;
  }
}

/// Wraps the picture on an event card. [builder] receives the card's tap
/// handler, which opens the event as before and marks this picture.
class PosterCard extends StatefulWidget {
  const PosterCard({
    super.key,
    required this.eventId,
    required this.imageUrl,
    required this.onTap,
    required this.builder,
  });

  final String eventId;
  final String? imageUrl;
  final VoidCallback onTap;
  final Widget Function(
    VoidCallback onTap,
    Widget Function(Widget picture) poster,
  )
  builder;

  @override
  State<PosterCard> createState() => _PosterCardState();
}

class _PosterCardState extends State<PosterCard> {
  final Object _token = Object();

  void _open() {
    final url = widget.imageUrl;
    if (url == null || url.isEmpty || Motion.reduced(context)) {
      PosterFlight.clear();
    } else {
      PosterFlight._eventId = widget.eventId;
      PosterFlight._imageUrl = url;
      PosterFlight._card.value = _token;
    }
    widget.onTap();
  }

  Widget _poster(Widget picture) => ValueListenableBuilder<Object?>(
    valueListenable: PosterFlight._card,
    builder: (_, active, child) =>
        HeroMode(enabled: identical(active, _token), child: child!),
    child: Hero(tag: PosterFlight.tag(widget.eventId), child: picture),
  );

  @override
  Widget build(BuildContext context) => widget.builder(_open, _poster);
}

/// The event page: the platform's own page change and back gesture, with the
/// poster's timing when the customer came from a card.
class PosterPage<T> extends Page<T> {
  const PosterPage({
    required this.eventId,
    required this.child,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
  });

  final String eventId;
  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) => _PosterRoute<T>(this);
}

class _PosterRoute<T> extends PageRoute<T>
    with MaterialRouteTransitionMixin<T> {
  _PosterRoute(PosterPage<T> page)
    : _fromCard = PosterFlight.imageFor(page.eventId) != null,
      super(settings: page);

  final bool _fromCard;

  PosterPage<T> get _page => settings as PosterPage<T>;

  @override
  Widget buildContent(BuildContext context) => _page.child;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration =>
      _fromCard ? Motion.poster : super.transitionDuration;

  @override
  Duration get reverseTransitionDuration =>
      _fromCard ? Motion.poster : super.reverseTransitionDuration;

  @override
  String get debugLabel => '${super.debugLabel}(${_page.name})';
}

/// The poster on its way: one picture that goes from filling the card to
/// showing whole on the event page, drawn once per frame.
class PosterShuttle extends StatefulWidget {
  const PosterShuttle({
    super.key,
    required this.url,
    required this.animation,
    required this.bottom,
  });

  final String url;

  /// 0 on the card, 1 on the event page.
  final Animation<double> animation;

  /// Height the event page covers with its rounded edge.
  final double bottom;

  @override
  State<PosterShuttle> createState() => _PosterShuttleState();
}

class _PosterShuttleState extends State<PosterShuttle> {
  ImageStream? _stream;
  ImageInfo? _image;
  late final ImageStreamListener _listener = ImageStreamListener(
    (image, _) => setState(() {
      _image?.dispose();
      _image = image;
    }),
    onError: (_, _) {},
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The card has this picture in memory, so it is there for the first frame.
    _stream ??= CachedNetworkImageProvider(
      widget.url,
    ).resolve(createLocalImageConfiguration(context))..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PosterPainter(_image?.image, widget.animation, widget.bottom),
  );
}

class _PosterPainter extends CustomPainter {
  _PosterPainter(this.image, this.animation, this.bottom)
    : super(repaint: animation);

  final ui.Image? image;
  final Animation<double> animation;
  final double bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final t = animation.value.clamp(0.0, 1.0);
    canvas.clipRRect(
      RRect.fromRectAndRadius(box, Radius.circular(12 * (1 - t))),
    );
    final image = this.image;
    if (image == null) {
      canvas.drawRect(box, Paint()..color = CluvoTheme.lilac);
      return;
    }
    final source = Size(image.width.toDouble(), image.height.toDouble());
    Rect fitted(double scale, Rect area) =>
        Alignment.center.inscribe(source * scale, area);
    final shown = Rect.fromLTRB(0, 0, size.width, size.height - bottom);
    final cover = fitted(
      math.max(box.width / source.width, box.height / source.height),
      box,
    );
    final whole = fitted(
      math.min(shown.width / source.width, shown.height / source.height),
      shown,
    );
    void draw(Rect target, Paint paint) =>
        canvas.drawImageRect(image, Offset.zero & source, target, paint);
    if (t > 0) {
      draw(
        cover,
        Paint()
          ..colorFilter = const ColorFilter.mode(
            Colors.black38,
            BlendMode.darken,
          ),
      );
    }
    draw(
      Rect.lerp(cover, whole, t)!,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_PosterPainter old) => old.image != image;
}
