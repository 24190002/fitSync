import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'rings.dart';
import 'services.dart';
import 'theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final s = state.summary;
        return RefreshIndicator(
          onRefresh: state.refreshHealth,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 8, 4, 12),
                child: Text('Today',
                    style:
                        TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
              ),
              if (!state.healthReady) _connectCard(),
              AirCard(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Center(
                      child: ActivityRings(
                        rings: [
                          RingSpec(AirColors.move,
                              s.activeKcal / Goals.moveKcal),
                          RingSpec(AirColors.exercise,
                              s.exerciseMin / Goals.exerciseMin),
                          RingSpec(
                              AirColors.steps, s.steps / Goals.steps),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _stat('Move', AirColors.move,
                              '${s.activeKcal.round()}', '/${Goals.moveKcal.round()} KCAL'),
                          _stat('Exercise', AirColors.exercise,
                              '${s.exerciseMin}', '/${Goals.exerciseMin.round()} MIN'),
                          _stat('Steps', AirColors.steps, '${s.steps}',
                              '/${Goals.steps.round()}'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _tile(
                      icon: CupertinoIcons.heart_fill,
                      color: AirColors.heart,
                      label: 'Heart rate',
                      value: s.heartRate?.toString() ?? '--',
                      unit: 'BPM',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _tile(
                      icon: CupertinoIcons.moon_fill,
                      color: AirColors.sleep,
                      label: 'Sleep',
                      value: s.sleepMin == 0
                          ? '--'
                          : '${s.sleepMin ~/ 60}h ${s.sleepMin % 60}m',
                      unit: '',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _relayCard(),
              if (state.healthError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(state.healthError!,
                      style: const TextStyle(
                          color: AirColors.textDim, fontSize: 12)),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _connectCard() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AirCard(
          child: Row(
            children: [
              const Icon(CupertinoIcons.heart_circle_fill,
                  color: AirColors.heart, size: 32),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Allow Health Connect to fill your rings.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              FilledButton(
                onPressed: state.connectHealth,
                style: FilledButton.styleFrom(
                    backgroundColor: AirColors.steps,
                    foregroundColor: Colors.black),
                child: const Text('Connect'),
              ),
            ],
          ),
        ),
      );

  Widget _stat(String label, Color c, String value, String goal) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value,
                    style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: c)),
                const SizedBox(width: 4),
                Text(goal,
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: c)),
              ],
            ),
          ],
        ),
      );

  Widget _tile({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    required String unit,
  }) =>
      AirCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ]),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value,
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.w700)),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(unit,
                      style: const TextStyle(
                          color: AirColors.textDim,
                          fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ],
        ),
      );

  Widget _relayCard() {
    final enabled = knownApps
        .where((a) => (state.rules.appPulses[a.package] ?? 0) > 0)
        .toList();
    return AirCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(CupertinoIcons.bell_fill,
                    color: AirColors.exercise, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(state.relayOn ? 'Relay on' : 'Relay off',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 16)),
                      Text(
                          '${state.rules.enabledCount} apps · ${state.buzzesToday} buzzes today',
                          style: const TextStyle(
                              color: AirColors.textDim, fontSize: 12)),
                    ],
                  ),
                ),
                Switch(value: state.relayOn, onChanged: state.setRelay),
              ],
            ),
            if (enabled.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in enabled)
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: a.color.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(a.icon, size: 16, color: a.color),
                    ),
                ],
              ),
            ],
            if (state.recent.isNotEmpty) const SizedBox(height: 12),
            for (final r in state.recent.take(4))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration:
                          BoxDecoration(color: r.color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                            text: r.app,
                            style: TextStyle(
                                color: r.color, fontWeight: FontWeight.w700),
                          ),
                          if (r.title.isNotEmpty) TextSpan(text: ' · ${r.title}'),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Text(
                      '${r.at.hour.toString().padLeft(2, '0')}:${r.at.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(
                          color: AirColors.textDim, fontSize: 12),
                    ),
                  ],
                ),
              ),
          ],
        ),
    );
  }
}
