import 'package:flutter/material.dart';

import '../../theme.dart';

/// Soft pulsing placeholder used while data loads.
///
/// Replaces the ad-hoc grey boxes that used `Colors.black12` before the
/// redesign. Single implementation so every skeleton matches.
class AppSkeleton extends StatefulWidget {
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
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) {
      return _box(0.7);
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) =>
          _box(0.45 + (_controller.value * 0.35)),
    );
  }

  Widget _box(double opacity) {
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0xFFE3DDD4).withValues(alpha: opacity),
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    );
  }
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
