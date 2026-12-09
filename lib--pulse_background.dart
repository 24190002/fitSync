import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Tinted background with slow haptic ripples pulsing out of one point.
/// Put it behind a screen; the child is drawn on top.
class PulseBackground extends StatefulWidget {
  const PulseBackground({
    super.key,
    required this.child,
    this.center = const Alignment(0, -0.55),
    this.intensity = 1.0,
  });

  final Widget child;
  final Alignment center;
  final double intensity;

  @override
  State<PulseBackground> createState() => _PulseBackgroundState();
}

class _PulseBackgroundState extends State<PulseBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = AirColors.bg;
    final accent = AirColors.accent;
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: widget.center,
                radius: 1.15,
                colors: [
                  Color.alphaBlend(
                      accent.withValues(alpha: 0.16 * widget.intensity), bg),
                  bg,
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => CustomPaint(
                  painter: _RingsPainter(
                      _c.value, accent, widget.center, widget.intensity),
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.t, this.accent, this.center, this.intensity);
  final double t;
  final Color accent;
  final Alignment center;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final o = Offset(
      (center.x + 1) / 2 * size.width,
      (center.y + 1) / 2 * size.height,
    );
    final maxR = size.longestSide * 0.75;
    for (var k = 0; k < 5; k++) {
      final phase = (t + k / 5) % 1.0;
      final r = 30 + phase * maxR;
      final a = math.pow(1 - phase, 1.6).toDouble() * 0.20 * intensity;
      canvas.drawCircle(
        o,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = accent.withValues(alpha: a),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingsPainter old) =>
      old.t != t || old.accent != accent || old.center != center;
}
