import 'dart:async';

import 'package:fitbit_air/fitbit_air.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'rules_screen.dart';
import 'services.dart';
import 'theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});
  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? relayMessage;
  StreamSubscription<AirFinderReading>? _finder;
  double? signal;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    if (state.batteryPercent == null && state.bluetoothOk) {
      state.readBattery();
    }
  }

  @override
  void dispose() {
    _finder?.cancel();
    super.dispose();
  }

  Future<void> _toggleRelay(bool on) async {
    final err = await state.setRelay(on);
    if (!mounted) return;
    setState(() => relayMessage = err);
  }

  void _startFinder() {
    if (_finder != null || !state.bluetoothOk) return;
    _finder = FitbitAir.watchProximity().listen(
      (r) {
        if (mounted) setState(() => signal = r.strength);
      },
      onError: (Object _) {
        if (mounted) setState(() => signal = null);
      },
    );
  }

  void _stopFinder() {
    _finder?.cancel();
    _finder = null;
    if (mounted) setState(() => signal = null);
  }

  String _time(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final accent = state.accent;
        final r = state.rules;
        final enabled = <String>[
          for (final e in r.appPulses.entries)
            if (e.value > 0) e.key,
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: [
            const Text('Home', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),

            // ---- notifications on / off
            AirCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(CupertinoIcons.bell_fill, color: accent),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Notifications on your wrist',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                            Text(
                              state.relayOn
                                  ? 'On · ${enabled.length} apps'
                                  : 'Off',
                              style: TextStyle(
                                  color: state.relayOn ? accent : AirColors.textDim,
                                  fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      Switch(value: state.relayOn, onChanged: _toggleRelay),
                    ],
                  ),
                  if (enabled.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final p in enabled)
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: colorFor(p).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(iconFor(p), size: 17, color: colorFor(p)),
                          ),
                      ],
                    ),
                  ],
                  if (relayMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(relayMessage!,
                          style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 12)),
                    ),
                ],
              ),
            ),

            // ---- Air battery
            const SectionLabel('Your Air'),
            AirCard(
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(CupertinoIcons.battery_full, color: accent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.batteryPercent == null
                              ? (state.batteryBusy ? 'Reading…' : 'Battery')
                              : '${state.batteryPercent}%${state.onCharger == true ? ' · charging' : ''}',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          state.batteryError ?? 'Fitbit Air',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: state.batteryError != null
                                  ? const Color(0xFFFF6B6B)
                                  : AirColors.textDim,
                              fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: state.batteryBusy ? null : state.readBattery,
                    icon: Icon(CupertinoIcons.refresh, color: accent),
                  ),
                ],
              ),
            ),

            // ---- today's buzzes
            const SectionLabel("Today's buzzes"),
            AirCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('${state.buzzesToday}',
                          style: TextStyle(
                              fontSize: 40, fontWeight: FontWeight.w700, color: accent, height: 1)),
                      const SizedBox(width: 8),
                      const Padding(
                        padding: EdgeInsets.only(bottom: 4),
                        child: Text('sent to your Air',
                            style: TextStyle(color: AirColors.textDim, fontSize: 13)),
                      ),
                    ],
                  ),
                  if (state.recent.isNotEmpty) const SizedBox(height: 14),
                  for (final b in state.recent.take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                                color: colorFor(b.pkg), shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              b.app,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: colorFor(b.pkg),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13),
                            ),
                          ),
                          if (!b.ok)
                            const Padding(
                              padding: EdgeInsets.only(right: 8),
                              child: Text('not confirmed',
                                  style: TextStyle(color: AirColors.textDim, fontSize: 11)),
                            ),
                          Text(_time(b.at),
                              style: const TextStyle(color: AirColors.textDim, fontSize: 12)),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            // ---- quiet hours
            const SectionLabel('Quiet hours'),
            AirCard(
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(CupertinoIcons.moon_fill, color: accent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.quietOn ? 'On' : 'Off',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        Text(
                          r.quietOn
                              ? '${formatMinutes(r.quietStart)} – ${formatMinutes(r.quietEnd)}'
                              : 'Buzz at any hour',
                          style: const TextStyle(color: AirColors.textDim, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: r.quietOn,
                    onChanged: (v) {
                      r.quietOn = v;
                      state.saveRules();
                    },
                  ),
                ],
              ),
            ),

            // ---- find my Air
            const SectionLabel('Find my Air'),
            AirCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Strong vibrations for about 30 seconds. The Air has no speaker, so listen near hard surfaces.',
                    style: TextStyle(color: AirColors.textDim, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: state.ringing ? AirColors.surface2 : accent,
                        foregroundColor: state.ringing ? AirColors.text : Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () {
                        if (state.ringing) {
                          state.findRing(false);
                          _stopFinder();
                        } else {
                          _startFinder();
                          state.findRing(true).then((_) => _stopFinder());
                        }
                      },
                      icon: Icon(state.ringing
                          ? CupertinoIcons.stop_fill
                          : CupertinoIcons.dot_radiowaves_right),
                      label: Text(state.ringing ? 'Stop' : 'Ring my Air',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  if (state.ringing || signal != null) ...[
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: signal ?? 0,
                        minHeight: 8,
                        backgroundColor: AirColors.surface2,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      signal == null ? 'Searching…' : 'Signal: stronger bar means closer',
                      style: const TextStyle(color: AirColors.textDim, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
