import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';
import '../providers/consent_provider.dart';
import '../theme.dart';
import '../widgets/brand.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeIn;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeIn = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();
    _checkSession();
  }

  Future<void> _checkSession() async {
    try {
      await Future.delayed(const Duration(milliseconds: 1200));
      if (!mounted) return;
      final session = ref.read(authProvider).session;
      if (session == null) {
        context.go('/login');
        return;
      }

      // Consent is verified in the background. If the answer hasn't arrived
      // yet, stay on the splash screen: navigating now would bounce the user
      // through the consent gate for a moment even when they already accepted.
      // The router refreshes when the check resolves and continues to /home
      // or /consent from here.
      final consent = ref.read(consentProvider);
      if (consent.upToDate == null && consent.error == null) return;

      context.go(consent.upToDate == true ? '/home' : '/consent');
    } catch (_) {
      // Session check or navigation failed — redirect will handle it on next
      // refresh.
      if (mounted) context.go('/login');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isDesktop = size.width >= 1024;
    final contentWidth = isDesktop ? 520.0 : size.width;

    return Scaffold(
      backgroundColor: CluvoTheme.ink,
      body: ClipRect(
        child: FadeTransition(
          opacity: _fadeIn,
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: Column(
                children: [
                  const Spacer(flex: 5),
                  const ChigzoAsterisk(size: 84),
                  const SizedBox(height: 22),
                  const ChigzoWordmark(fontSize: 58, color: CluvoTheme.white),
                  const SizedBox(height: 16),
                  Text(
                    'Find your people.\nFind your plans.',
                    textAlign: TextAlign.center,
                    style: CluvoTheme.body(
                      fontSize: 18,
                      color: CluvoTheme.white.withValues(alpha: 0.76),
                      height: 1.45,
                    ),
                  ),
                  const Spacer(flex: 4),
                  // Landscape phones and large text have no room for the cards.
                  if (size.height >=
                      520 *
                          math.max(
                            1,
                            MediaQuery.textScalerOf(context).scale(1),
                          ))
                    _TiltedPhotoStack(width: contentWidth),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Three rotated cards bleeding off the bottom edge — the design's stand-in
/// for event photography on the splash.
class _TiltedPhotoStack extends StatelessWidget {
  const _TiltedPhotoStack({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final cardWidth = width * 0.40;
    const cardHeight = 220.0;

    return SizedBox(
      width: width,
      height: 218,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            left: width * 0.04,
            bottom: 4,
            child: Transform.rotate(
              angle: -0.16,
              child: _PhotoCard(
                width: cardWidth,
                height: cardHeight,
                colors: const [Color(0xFF4A2C82), Color(0xFF14121A)],
                icon: Icons.directions_run_rounded,
              ),
            ),
          ),
          Positioned(
            right: width * 0.04,
            bottom: 0,
            child: Transform.rotate(
              angle: 0.16,
              child: _PhotoCard(
                width: cardWidth,
                height: cardHeight,
                colors: const [Color(0xFF1E8A5A), Color(0xFF14121A)],
                icon: Icons.mic_external_on_rounded,
              ),
            ),
          ),
          Positioned(
            bottom: 26,
            child: _PhotoCard(
              width: cardWidth * 0.92,
              height: cardHeight,
              colors: const [CluvoTheme.accent, Color(0xFF7A2D12)],
              icon: Icons.celebration_rounded,
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({
    required this.width,
    required this.height,
    required this.colors,
    required this.icon,
  });

  final double width;
  final double height;
  final List<Color> colors;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        border: Border.all(color: CluvoTheme.white.withValues(alpha: 0.08)),
      ),
      child: Center(
        child: Icon(
          icon,
          size: 44,
          color: CluvoTheme.white.withValues(alpha: 0.16),
        ),
      ),
    );
  }
}
