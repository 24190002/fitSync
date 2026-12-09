import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Dark splash with a drawn Fitbit Air (screenless pod on a soft band),
/// haptic ripples pulsing out of it, then the app name.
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
                      width: 300,
                      height: 260,
                      child: CustomPaint(painter: AirPainter(t, AirColors.accent)),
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

class AirPainter extends CustomPainter {
  AirPainter(this.t, this.accent, {this.rippleSpeed = 2.4});
  final double t;
  final Color accent;
  final double rippleSpeed;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);

    // Haptic ripples behind the band.
    for (var k = 0; k < 3; k++) {
      final phase = ((t * rippleSpeed) + k / 3) % 1.0;
      final r = 46 + phase * 100;
      final a = (1 - phase) * 0.45;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = accent.withValues(alpha: a),
      );
    }

    // Soft glow under the pod.
    final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 6);
    canvas.drawCircle(
      c,
      70,
      Paint()
        ..shader = RadialGradient(colors: [
          accent.withValues(alpha: 0.18 + 0.12 * pulse),
          Colors.transparent,
        ]).createShader(Rect.fromCircle(center: c, radius: 70)),
    );

    // Band.
    final bandRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: 250, height: 44),
      const Radius.circular(22),
    );
    canvas.drawRRect(
      bandRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3A3A3D), Color(0xFF1B1B1D)],
        ).createShader(bandRect.outerRect),
    );

    // Pod.
    final podRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: 92, height: 60),
      const Radius.circular(22),
    );
    canvas.drawRRect(
      podRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF58585C), Color(0xFF232325)],
        ).createShader(podRect.outerRect),
    );
    canvas.drawRRect(
      podRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.12),
    );

    // Status light.
    final led = 0.35 + 0.65 * pulse;
    canvas.drawCircle(
      c,
      9,
      Paint()
        ..color = accent.withValues(alpha: 0.5 * led)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawCircle(
      c,
      3.5,
      Paint()..color = accent.withValues(alpha: led),
    );
  }

  @override
  bool shouldRepaint(covariant AirPainter old) =>
      old.t != t || old.accent != accent;
}
