import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'pulse_background.dart';
import 'services.dart';
import 'theme.dart';

/// Live signal gauge plus a strong "ring" for finding a misplaced Air.
/// Signal strength is a rough hint, not a distance.
class FindAirScreen extends StatefulWidget {
  const FindAirScreen({super.key, required this.state});
  final AppState state;

  @override
  State<FindAirScreen> createState() => _FindAirScreenState();
}

class _FindAirScreenState extends State<FindAirScreen> {
  bool _alive = true;
  bool ringing = false;
  int? rssi;
  int misses = 0;
  final List<int> hist = [];

  @override
  void initState() {
    super.initState();
    _poll();
  }

  @override
  void dispose() {
    _alive = false;
    ringing = false;
    super.dispose();
  }

  Future<void> _poll() async {
    while (_alive) {
      if (!ringing) {
        final r = await widget.state.air.readRssi();
        if (!mounted) return;
        setState(() {
          if (r == null) {
            misses++;
            if (misses >= 3) {
              rssi = null;
              hist.clear();
            }
          } else {
            misses = 0;
            rssi = r;
            hist.add(r);
            if (hist.length > 6) hist.removeAt(0);
          }
        });
      }
      await Future<void>.delayed(const Duration(milliseconds: 1200));
    }
  }

  Future<void> _ring() async {
    setState(() => ringing = true);
    // Strong repeated taps so you can hear it against a hard surface.
    for (var i = 0; i < 12 && ringing && mounted; i++) {
      await widget.state.air.buzz(2);
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
    if (mounted) setState(() => ringing = false);
  }

  /// -100 dBm (far) .. -40 dBm (very close) mapped to 0..1.
  double get _level =>
      rssi == null ? 0.0 : ((rssi! + 100) / 60.0).clamp(0.0, 1.0).toDouble();

  String get _word {
    if (rssi == null) return '--';
    final v = _level;
    if (v >= 0.75) return 'Hot';
    if (v >= 0.5) return 'Warm';
    if (v >= 0.25) return 'Cool';
    return 'Cold';
  }

  (String, IconData) get _trend {
    if (hist.length < 4) {
      return ('Reading the signal', CupertinoIcons.dot_radiowaves_right);
    }
    final n = hist.length;
    final recent = (hist[n - 1] + hist[n - 2]) / 2;
    final before = (hist[n - 3] + hist[n - 4]) / 2;
    final d = recent - before;
    if (d > 2) return ('Getting closer', CupertinoIcons.arrow_up_right);
    if (d < -2) return ('Moving away', CupertinoIcons.arrow_down_right);
    return ('Holding steady', CupertinoIcons.arrow_right);
  }

  @override
  Widget build(BuildContext context) {
    final trend = _trend;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PulseBackground(
        center: const Alignment(0, -0.2),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(CupertinoIcons.back),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const Expanded(
                      child: Text('Find my Air',
                          style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w700)),
                    ),
                    IconButton(
                      icon: const Icon(CupertinoIcons.question_circle),
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: AirColors.surface,
                          title: const Text('How this works'),
                          content: const Text(
                            'The gauge shows how strong the Bluetooth signal from your Air is. '
                            'It is a rough hint, not a distance, and walls and your body change it. '
                            'Walk a few steps, pause, and follow the stronger signal. '
                            'Ring my Air makes it vibrate hard for up to 30 seconds. It has no speaker, so listen near hard surfaces.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('OK'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: SizedBox(
                    width: 300,
                    height: 300,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: _level),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOut,
                          builder: (context, v, _) => CustomPaint(
                            size: const Size(300, 300),
                            painter: _GaugePainter(v, AirColors.accent),
                          ),
                        ),
                        Positioned(
                          bottom: 38,
                          child: Column(
                            children: [
                              Text(_word,
                                  style: const TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800)),
                              Text(rssi == null ? 'no signal' : '$rssi dBm',
                                  style: TextStyle(
                                      color: AirColors.textDim, fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(trend.$2, size: 16, color: AirColors.accent),
                  const SizedBox(width: 6),
                  Text(trend.$1,
                      style: TextStyle(color: AirColors.accent, fontSize: 13)),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 12, 32, 16),
                child: Text(
                  rssi == null && misses >= 3
                      ? 'No signal yet. Keep the Air close, make sure it is paired, and Bluetooth is on.'
                      : 'Move a few steps, then pause. Follow the stronger signal.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(color: AirColors.textDim, fontSize: 13, height: 1.4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: AirButton(
                  label: ringing ? 'Ringing...' : 'Ring my Air',
                  icon: CupertinoIcons.waveform,
                  onPressed: ringing ? null : _ring,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  'Strong vibrations for up to 30 seconds. The Air has no speaker: listen near hard surfaces.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AirColors.textDim, fontSize: 11),
                ),
              ),
              SizedBox(
                height: 44,
                child: ringing
                    ? TextButton.icon(
                        onPressed: () => setState(() => ringing = false),
                        icon: const Icon(CupertinoIcons.checkmark_alt, size: 18),
                        label: const Text('I found it'),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.v, this.accent);
  final double v; // 0..1
  final Color accent;

  static const _start = math.pi * 0.75;
  static const _sweep = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final radius = size.width / 2 - 24;
    final rect = Rect.fromCircle(center: c, radius: radius);

    // Ticks.
    for (var i = 0; i <= 30; i++) {
      final a = _start + _sweep * i / 30;
      final major = i % 5 == 0;
      final r1 = radius + 12;
      final r2 = radius + (major ? 22 : 17);
      canvas.drawLine(
        c + Offset(math.cos(a), math.sin(a)) * r1,
        c + Offset(math.cos(a), math.sin(a)) * r2,
        Paint()
          ..color = Colors.white.withValues(alpha: major ? 0.35 : 0.18)
          ..strokeWidth = major ? 2 : 1.2,
      );
    }

    // Track.
    canvas.drawArc(
      rect,
      _start,
      _sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.08),
    );

    // Cold to hot gradient.
    canvas.drawArc(
      rect,
      _start,
      _sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: _sweep,
          colors: const [
            Color(0xFF4D9DE0),
            Color(0xFF5ED4C0),
            Color(0xFFFFC857),
            Color(0xFFFF8A3D),
          ],
          transform: const GradientRotation(_start),
        ).createShader(rect),
    );

    // Needle.
    final a = _start + _sweep * v;
    final tip = c + Offset(math.cos(a), math.sin(a)) * (radius - 22);
    canvas.drawLine(
      c,
      tip,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c, 8, Paint()..color = accent);
    canvas.drawCircle(c, 3, Paint()..color = Colors.black);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.v != v || old.accent != accent;
}
