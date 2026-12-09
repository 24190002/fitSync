import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Pulse rings that keep radiating from the middle of the screen.
class PulseBackground extends StatefulWidget {
  const PulseBackground({super.key, required this.color, this.child});
  final Color color;
  final Widget? child;

  @override
  State<PulseBackground> createState() => _PulseBackgroundState();
}

class _PulseBackgroundState extends State<PulseBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) => CustomPaint(
          painter: _PulsePainter(_c.value, widget.color),
          child: child,
        ),
        child: widget.child,
      );
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.42);
    final maxR = size.longestSide * 0.7;
    for (var k = 0; k < 4; k++) {
      final phase = (t + k / 4) % 1.0;
      final r = 40 + phase * maxR;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: (1 - phase) * 0.35),
      );
    }
    canvas.drawCircle(
      c,
      maxR * 0.5,
      Paint()
        ..shader = RadialGradient(colors: [
          color.withValues(alpha: 0.12),
          Colors.transparent,
        ]).createShader(Rect.fromCircle(center: c, radius: maxR * 0.5)),
    );
  }

  @override
  bool shouldRepaint(covariant _PulsePainter old) => old.t != t || old.color != color;
}

/// A drawn Fitbit Air: a pod on a soft fabric band, in the given colour.
class BandArt extends StatelessWidget {
  const BandArt({super.key, required this.color, this.width = 150, this.glow = false});
  final Color color;
  final double width;
  final bool glow;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: width * 0.62,
        child: CustomPaint(painter: _BandPainter(color, glow)),
      );
}

class _BandPainter extends CustomPainter {
  _BandPainter(this.color, this.glow);
  final Color color;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = Offset(w / 2, h / 2);

    // Band seen as a ring: outer and inner ellipses.
    final outer = Rect.fromCenter(center: c, width: w * 0.96, height: h * 0.96);
    final inner = Rect.fromCenter(center: c, width: w * 0.62, height: h * 0.52);
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(outer)
      ..addOval(inner);
    if (glow) {
      canvas.drawPath(
        ring,
        Paint()
          ..color = color.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
    }
    canvas.drawPath(
      ring,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(color, Colors.white, 0.18)!,
            Color.lerp(color, Colors.black, 0.25)!,
          ],
        ).createShader(outer),
    );
    // Woven texture.
    final line = Paint()
      ..color = Colors.black.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    canvas.save();
    canvas.clipPath(ring);
    for (var x = -h; x < w + h; x += 6) {
      canvas.drawLine(Offset(x, 0), Offset(x + h, h), line);
    }
    canvas.restore();

    // Pod on the front of the band.
    final pod = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w / 2, h * 0.86), width: w * 0.3, height: h * 0.2),
      Radius.circular(h * 0.09),
    );
    canvas.drawRRect(
      pod,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF55555A), Color(0xFF1E1E20)],
        ).createShader(pod.outerRect),
    );
  }

  @override
  bool shouldRepaint(covariant _BandPainter old) => old.color != color || old.glow != glow;
}

/// The band colours side by side; tap one to choose it.
class BandPicker extends StatelessWidget {
  const BandPicker({super.key, required this.selected, required this.onChanged});
  final BandColor selected;
  final ValueChanged<BandColor> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        spacing: 14,
        runSpacing: 14,
        children: [
          for (final b in BandColor.values)
            GestureDetector(
              onTap: () => onChanged(b),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 150,
                padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
                decoration: BoxDecoration(
                  color: AirColors.surface.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: b == selected ? b.accent : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Column(
                  children: [
                    SizedBox(
                      height: 150,
                      child: Image.asset(
                        b.image,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                            BandArt(color: b.band, width: 120, glow: b == selected),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      b.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: b == selected ? b.accent : AirColors.textDim,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
}

double wave(double t) => 0.5 + 0.5 * math.sin(t * math.pi * 2);
