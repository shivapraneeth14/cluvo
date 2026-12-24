import 'package:flutter/material.dart';

import '../../theme.dart';
import 'motion.dart';

/// Soft pulsing placeholder used while data loads.
///
/// Replaces the ad-hoc grey boxes that used `Colors.black12` before the
/// redesign. Single implementation so every skeleton matches.
class AppSkeleton extends StatelessWidget {
  const AppSkeleton({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => SkeletonPulse(
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: CluvoTheme.line,
        borderRadius: BorderRadius.circular(radius),
      ),
    ),
  );
}

/// The slow pulse behind every placeholder. Only the transparency changes, so
/// nothing is laid out or rebuilt while a page loads.
class SkeletonPulse extends StatefulWidget {
  const SkeletonPulse({super.key, required this.child});

  final Widget child;

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final Animation<double> _opacity = _controller.drive(
    Tween(begin: 0.45, end: 0.8),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Motion.reduced(context)
      ? Opacity(opacity: 0.7, child: widget.child)
      : FadeTransition(opacity: _opacity, child: widget.child);
}

/// Rounded image placeholder used by card skeletons.
class AppSkeletonBox extends StatelessWidget {
  const AppSkeletonBox({
    super.key,
    this.height = 120,
    this.radius = CluvoTheme.radiusMd,
  });

  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return AppSkeleton(
      height: height,
      radius: radius,
      width: double.infinity,
    );
  }
}
