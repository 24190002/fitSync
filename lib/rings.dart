import 'dart:math' as math;
import 'package:flutter/material.dart';

class RingSpec {
  const RingSpec(this.color, this.progress);
  final Color color;

  /// 0.0 - 1.0+ (values above 1 wrap around as a second lap, capped at 2).
  final double progress;
}

/// Three (or more) concentric rings, outermost first.
class ActivityRings extends StatelessWidget {
  const ActivityRings({
    super.key,
    required this.rings,
    this.size = 220,
    this.stroke = 26,
    this.gap = 5,
  });

  final List<RingSpec> rings;
  final double size;
  final double stroke;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingsPainter(rings, t, stroke, gap),
        ),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.rings, this.t, this.stroke, this.gap);
  final List<RingSpec> rings;
  final double t;
  final double stroke;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    for (var i = 0; i < rings.length; i++) {
      final radius = size.width / 2 - stroke / 2 - i * (stroke + gap);
      if (radius <= 0) break;
      final rect = Rect.fromCircle(center: center, radius: radius);
      final color = rings[i].color;

      final track = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color.withValues(alpha: 0.2);
      canvas.drawCircle(center, radius, track);

      final p = (rings[i].progress * t).clamp(0.0, 2.0);
      if (p <= 0) continue;

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color;

      const start = -math.pi / 2;
      final sweep = 2 * math.pi * math.min(p, 1.0);
      if (p < 0.999) {
        canvas.drawArc(rect, start, sweep, false, paint);
      } else {
        // Full ring: draw a full circle so the round cap doesn't leave a notch.
        canvas.drawCircle(center, radius, paint);
      }

      if (p > 1.0) {
        // Second lap: darker tail with a soft shadow under the leading cap.
        final extra = 2 * math.pi * (p - 1.0);
        final end = start + extra;
        final shadow = Paint()
          ..color = Colors.black.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
        canvas.drawCircle(
          center + Offset(math.cos(end), math.sin(end)) * radius,
          stroke / 2,
          shadow,
        );
        canvas.drawArc(rect, start, extra, false, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RingsPainter old) =>
      old.t != t || old.rings != rings;
}
