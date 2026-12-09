import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'services.dart';
import 'theme.dart';

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final r = state.rules;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 8, 4, 4),
              child: Text('Rules',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                'Choose what buzzes your Air, how it feels, and when it stays quiet.',
                style: TextStyle(color: AirColors.textDim),
              ),
            ),
            _header('WHAT BUZZES'),
            AirCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < knownApps.length; i++) ...[
                    _appRow(context, knownApps[i]),
                    if (i < knownApps.length - 1)
                      const Divider(height: 1, indent: 56, color: AirColors.surface2),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            _header('HOW IT BUZZES'),
            AirCard(
              child: Row(
                children: [
                  const Icon(CupertinoIcons.waveform,
                      color: AirColors.steps, size: 22),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Default vibration',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  _stepper(
                    value: r.defaultPulses,
                    onChanged: (v) {
                      r.defaultPulses = v;
                      state.saveRules();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _header('WHEN IT STAYS QUIET'),
            AirCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(CupertinoIcons.moon_fill,
                          color: AirColors.sleep, size: 22),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text('Quiet hours',
                            style: TextStyle(fontWeight: FontWeight.w600)),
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
                  if (r.quietOn)
                    Row(
                      children: [
                        Expanded(
                          child: _timeButton(context, 'From', r.quietStart,
                              (m) {
                            r.quietStart = m;
                            state.saveRules();
                          }),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _timeButton(context, 'Until', r.quietEnd,
                              (m) {
                            r.quietEnd = m;
                            state.saveRules();
                          }),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () => state.air.buzz(r.defaultPulses),
              icon: const Icon(CupertinoIcons.waveform, size: 18),
              label: const Text('Test vibration'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AirColors.exercise,
                side: const BorderSide(color: AirColors.exercise),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(t,
            style: const TextStyle(
                color: AirColors.textDim,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8)),
      );

  Widget _appRow(BuildContext context, KnownApp app) {
    final pulses = state.rules.appPulses[app.package] ?? 0;
    final on = pulses > 0;
    final c = app.color;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: on ? c.withValues(alpha: 0.18) : AirColors.bg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(app.icon,
                size: 18, color: on ? c : AirColors.textDim),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(app.label,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(on ? '$pulses ${pulses == 1 ? 'pulse' : 'pulses'}' : 'Off',
                    style: TextStyle(
                        color: on ? c : AirColors.textDim, fontSize: 12)),
              ],
            ),
          ),
          if (on)
            _stepper(
              value: pulses,
              plus: c,
              onChanged: (v) {
                state.rules.appPulses[app.package] = v;
                state.saveRules();
              },
            ),
          Switch(
            value: on,
            trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c : AirColors.surface2,
            ),
            onChanged: (v) {
              state.rules.appPulses[app.package] =
                  v ? state.rules.defaultPulses : 0;
              state.saveRules();
            },
          ),
        ],
      ),
    );
  }

  Widget _stepper(
          {required int value,
          required ValueChanged<int> onChanged,
          Color plus = AirColors.steps}) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(CupertinoIcons.minus_circle_fill,
                color: AirColors.textDim),
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
          ),
          Text('$value',
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(CupertinoIcons.plus_circle_fill, color: plus),
            onPressed: value < 5 ? () => onChanged(value + 1) : null,
          ),
        ],
      );

  Widget _timeButton(BuildContext context, String label, int minutes,
      ValueChanged<int> onPicked) {
    final t = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton(
        onPressed: () async {
          final picked =
              await showTimePicker(context: context, initialTime: t);
          if (picked != null) onPicked(picked.hour * 60 + picked.minute);
        },
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: AirColors.surface2),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
        child: Text('$label  ${t.format(context)}'),
      ),
    );
  }
}
