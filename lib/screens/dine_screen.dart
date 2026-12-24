import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/ui/app_button.dart';
import '../widgets/ui/app_icons.dart';

/// Dine placeholder (p34). Nothing is bookable yet, so the page explains the
/// upcoming feature and points people back to events.
class DineScreen extends StatelessWidget {
  const DineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final isDesktop = media.width >= 1024;

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                isDesktop ? 28 : 20,
                20,
                32,
              ),
              children: [
                const Align(alignment: Alignment.centerLeft, child: ChigzoWordmark()),
                SizedBox(height: CluvoTheme.gap(context, 28)),
                const _DineIllustration(),
                SizedBox(height: CluvoTheme.gap(context, 28)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: CluvoTheme.accentTint,
                      borderRadius: BorderRadius.circular(
                        CluvoTheme.radiusPill,
                      ),
                    ),
                    child: Text(
                      'Coming soon',
                      style: CluvoTheme.body(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: CluvoTheme.accentDeep,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Good food. Better company.',
                  style: CluvoTheme.heading(
                    context: context,
                    fontSize: isDesktop ? 44 : 32,
                    height: 1.12,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Curated tables, unexpected flavors, and the kind of '
                  'conversations that go on long after dessert. Dine is '
                  'cooking.',
                  style: CluvoTheme.body(
                    fontSize: 16,
                    color: CluvoTheme.muted,
                    height: 1.55,
                  ),
                ),
                SizedBox(height: CluvoTheme.gap(context, 22)),
                Container(
                  padding: CluvoTheme.inset(context, const EdgeInsets.all(14)),
                  decoration: BoxDecoration(
                    color: CluvoTheme.lilac,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          AppIcons.time,
                          size: 16,
                          color: CluvoTheme.plum,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          "Dine isn't open for bookings yet. We'll announce "
                          'on Chigzo when the first tables go live.',
                          style: CluvoTheme.body(
                            fontSize: 14,
                            color: CluvoTheme.ink,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: CluvoTheme.gap(context, 24)),
                AppButton(
                  label: 'Explore events',
                  onPressed: () => context.go('/events'),
                ),
                const SizedBox(height: 12),
                Text(
                  'Dine is not available to book in this version of Chigzo.',
                  textAlign: TextAlign.center,
                  style: CluvoTheme.body(
                    fontSize: 14,
                    color: CluvoTheme.muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tinted lilac panel with a plate and cutlery drawn from simple shapes.
class _DineIllustration extends StatelessWidget {
  const _DineIllustration();

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.18,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CluvoTheme.lilac,
          borderRadius: BorderRadius.circular(24),
        ),
        child: CustomPaint(painter: _PlatePainter()),
      ),
    );
  }
}

class _PlatePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final plate = Colors.white;
    final centre = size.width * 0.34;

    canvas.drawCircle(c, centre, Paint()..color = plate);
    canvas.drawCircle(c, centre * 0.72, Paint()..color = const Color(0xFFF1ECFB));
    canvas.drawCircle(c, centre * 0.32, Paint()..color = const Color(0xFFE4DBF8));

    final plum = Paint()
      ..color = CluvoTheme.plum
      ..strokeWidth = size.width * 0.012
      ..strokeCap = StrokeCap.round;

    // Fork (left): three tines + handle.
    final fx = size.width * 0.13;
    final top = size.height * 0.17;
    final tineBottom = size.height * 0.30;
    for (final dx in [-0.022, 0.0, 0.022]) {
      canvas.drawLine(
        Offset(fx + size.width * dx, top),
        Offset(fx + size.width * dx, tineBottom),
        plum,
      );
    }
    final forkPath = Path()
      ..moveTo(fx - size.width * 0.03, tineBottom)
      ..quadraticBezierTo(
        fx,
        tineBottom + size.height * 0.08,
        fx,
        tineBottom + size.height * 0.09,
      )
      ..lineTo(fx, size.height * 0.81);
    canvas.drawPath(forkPath, plum);

    // Knife (right): blade + handle.
    final kx = size.width * 0.87;
    final blade = Path()
      ..moveTo(kx + size.width * 0.012, size.height * 0.21)
      ..quadraticBezierTo(
        kx - size.width * 0.02,
        size.height * 0.30,
        kx,
        size.height * 0.45,
      )
      ..lineTo(kx, size.height * 0.81);
    canvas.drawPath(blade, plum..strokeWidth = size.width * 0.022);

    // Small olive branch accent, purely decorative.
    final angle = -math.pi / 5;
    canvas.drawCircle(
      Offset(
        c.dx + math.cos(angle) * centre * 0.5,
        c.dy + math.sin(angle) * centre * 0.5,
      ),
      3.5,
      Paint()..color = CluvoTheme.accent,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
