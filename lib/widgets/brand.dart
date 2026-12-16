import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// The `chigzo.` wordmark — Montserrat ExtraBold with the accent full stop.
class ChigzoWordmark extends StatelessWidget {
  const ChigzoWordmark({
    super.key,
    this.fontSize = 26,
    this.color = CluvoTheme.ink,
    this.dotColor = CluvoTheme.accent,
  });

  final double fontSize;
  final Color color;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'chigzo',
            style: TextStyle(
              fontFamily: CluvoTheme.headingFamily,
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -fontSize * 0.035,
              height: 1,
            ),
          ),
          TextSpan(
            text: '.',
            style: TextStyle(
              fontFamily: CluvoTheme.headingFamily,
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: dotColor,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Six-armed asterisk from the brand's splash and sign-in screens.
class ChigzoAsterisk extends StatelessWidget {
  const ChigzoAsterisk({
    super.key,
    this.size = 72,
    this.color = CluvoTheme.accent,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _AsteriskPainter(color: color)),
    );
  }
}

class _AsteriskPainter extends CustomPainter {
  const _AsteriskPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.46;
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.shortestSide * 0.13
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < 3; i++) {
      final angle = (math.pi / 3) * i;
      final dx = math.cos(angle) * radius;
      final dy = math.sin(angle) * radius;
      canvas.drawLine(
        center - Offset(dx, dy),
        center + Offset(dx, dy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_AsteriskPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Inline help text under a form ("By continuing you agree …").
class BrandLegalLine extends StatelessWidget {
  const BrandLegalLine({
    super.key,
    required this.onTerms,
    required this.onPrivacy,
    this.centered = true,
  });

  final VoidCallback onTerms;
  final VoidCallback onPrivacy;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final link = CluvoTheme.body(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      color: CluvoTheme.accent,
      height: 1.5,
    );
    return Column(
      crossAxisAlignment:
          centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          'By continuing you agree to our',
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: CluvoTheme.body(
            fontSize: 12.5,
            color: CluvoTheme.muted,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 2),
        Wrap(
          alignment: centered ? WrapAlignment.center : WrapAlignment.start,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            GestureDetector(
              onTap: onTerms,
              child: Text('Terms & Conditions', style: link),
            ),
            Text(
              '  ·  ',
              style: CluvoTheme.body(
                fontSize: 12.5,
                color: CluvoTheme.muted,
                height: 1.5,
              ),
            ),
            GestureDetector(
              onTap: onPrivacy,
              child: Text('Privacy Policy', style: link),
            ),
          ],
        ),
      ],
    );
  }
}
