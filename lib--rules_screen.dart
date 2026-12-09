import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'apps_screen.dart';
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
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
              child: Text(
                'Choose what buzzes your Air, how it feels, and when it stays quiet.',
                style: TextStyle(color: AirColors.textDim, fontSize: 13),
              ),
            ),
            const SectionLabel('What buzzes'),
            AirCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _row(
                    icon: CupertinoIcons.square_grid_2x2,
                    title: 'Apps',
                    sub: state.enabledSummary(),
                    trailing: const Icon(CupertinoIcons.chevron_right,
                        size: 16, color: AirColors.textDim),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => AppsScreen(state: state)),
                    ),
                  ),
                  Divider(height: 1, color: AirColors.surface2),
                  _row(
                    icon: CupertinoIcons.phone_fill,
                    title: 'Incoming calls',
                    sub: state.phoneGranted || !r.callsOn
                        ? 'Rings until you answer'
                        : 'Allow phone access in the Device tab',
                    trailing: Switch(
                      value: r.callsOn,
                      onChanged: state.setCallsOn,
                    ),
                  ),
                ],
              ),
            ),
            const SectionLabel('How it buzzes'),
            AirCard(
              padding: EdgeInsets.zero,
              child: _row(
                icon: CupertinoIcons.waveform,
                title: 'Default vibration',
                sub: pulseLabel(r.defaultPulses),
                trailing: _stepper(
                  value: r.defaultPulses,
                  onChanged: (v) {
                    r.defaultPulses = v;
                    state.saveRules();
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                'The default is used unless an app sets its own in Apps.',
                style: TextStyle(color: AirColors.textDim, fontSize: 11),
              ),
            ),
            const SectionLabel('When it stays quiet'),
            AirCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _row(
                    icon: CupertinoIcons.moon_fill,
                    title: 'Quiet hours',
                    sub: r.quietOn
                        ? '${fmtMinutes(r.quietStart)} to ${fmtMinutes(r.quietEnd)} · Every day'
                        : 'Off',
                    trailing: Switch(
                      value: r.quietOn,
                      onChanged: (v) {
                        r.quietOn = v;
                        state.saveRules();
                      },
                    ),
                  ),
                  if (r.quietOn)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Row(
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
                    ),
                  Divider(height: 1, color: AirColors.surface2),
                  _row(
                    icon: CupertinoIcons.device_phone_portrait,
                    title: 'Only when the screen is off',
                    sub:
                        'Stay quiet for notifications while you are using the phone. Calls still buzz.',
                    trailing: Switch(
                      value: r.screenOffOnly,
                      onChanged: (v) {
                        r.screenOffOnly = v;
                        state.saveRules();
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            AirButton(
              label: 'Test vibration',
              icon: CupertinoIcons.waveform,
              outlined: true,
              onPressed: () => state.air.buzz(r.defaultPulses),
            ),
          ],
        );
      },
    );
  }

  Widget _row({
    required IconData icon,
    required String title,
    required String sub,
    Widget? trailing,
    VoidCallback? onTap,
  }) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 22, color: AirColors.accent),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(sub,
                        style: TextStyle(
                            color: AirColors.textDim, fontSize: 12)),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing],
            ],
          ),
        ),
      );

  Widget _stepper(
          {required int value, required ValueChanged<int> onChanged}) =>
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
            icon: Icon(CupertinoIcons.plus_circle_fill,
                color: AirColors.accent),
            onPressed: value < 5 ? () => onChanged(value + 1) : null,
          ),
        ],
      );

  Widget _timeButton(BuildContext context, String label, int minutes,
      ValueChanged<int> onPicked) {
    final t = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    return OutlinedButton(
      onPressed: () async {
        final picked = await showTimePicker(context: context, initialTime: t);
        if (picked != null) onPicked(picked.hour * 60 + picked.minute);
      },
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: BorderSide(color: AirColors.surface2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text('$label  ${t.format(context)}'),
    );
  }
}
