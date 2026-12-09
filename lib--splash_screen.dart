import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Black splash with the Fitbit Air band picture, haptic ripples pulsing
/// out from behind it in the chosen band colour, then the app name.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _span(double t, double a, double b) =>
      Curves.easeOut.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AirColors.bg,
      body: Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final appear = _span(t, 0.0, 0.25);
            final label = _span(t, 0.3, 0.55);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Opacity(
                  opacity: appear,
                  child: Transform.scale(
                    scale: 0.9 + 0.1 * appear,
                    child: SizedBox(
                      width: 340,
                      height: 340,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(
                            size: const Size(340, 340),
                            painter: _AirPainter(t, AirColors.accent),
                          ),
                          Image.asset(
                            'assets/bands/splash_band.png',
                            width: 190,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const SizedBox(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Opacity(
                  opacity: label,
                  child: Column(
                    children: [
                      const Text(
                        'Fitbit Air',
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'AIR RING',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 3,
                          color: AirColors.accent.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Haptic ripples and a soft glow pulsing out from behind the band.
class _AirPainter extends CustomPainter {
  _AirPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);

    for (var k = 0; k < 4; k++) {
      final phase = ((t * 2.4) + k / 4) % 1.0;
      final r = 70 + phase * 100;
      final a = (1 - phase) * 0.5;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = color.withValues(alpha: a),
      );
    }

    final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 6);
    canvas.drawCircle(
      c,
      130,
      Paint()
        ..shader = RadialGradient(colors: [
          color.withValues(alpha: 0.22 + 0.14 * pulse),
          Colors.transparent,
        ]).createShader(Rect.fromCircle(center: c, radius: 130)),
    );
  }

  @override
  bool shouldRepaint(covariant _AirPainter old) => old.t != t || old.color != color;
}
