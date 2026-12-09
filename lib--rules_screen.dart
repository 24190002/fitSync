import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'services.dart';
import 'theme.dart';

String formatMinutes(int m) {
  final h = (m ~/ 60) % 24;
  final min = m % 60;
  final suffix = h >= 12 ? 'PM' : 'AM';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${min.toString().padLeft(2, '0')} $suffix';
}

/// One app: coloured tile, name, pattern, pulse stepper and switch.
class AppRow extends StatelessWidget {
  const AppRow({
    super.key,
    required this.pkg,
    required this.label,
    required this.pulses,
    required this.onChanged,
    required this.defaultPulses,
    this.showStepper = true,
  });

  final String pkg;
  final String label;
  final int pulses;
  final int defaultPulses;
  final bool showStepper;
  final void Function(int pulses) onChanged;

  @override
  Widget build(BuildContext context) {
    final c = colorFor(pkg);
    final on = pulses > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: on ? c.withValues(alpha: 0.2) : AirColors.bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(iconFor(pkg), size: 20, color: on ? c : AirColors.textDim),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(on ? patternName(pulses) : 'Off',
                    style: TextStyle(color: on ? c : AirColors.textDim, fontSize: 12)),
              ],
            ),
          ),
          if (on && showStepper) ...[
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: pulses > 1 ? () => onChanged(pulses - 1) : null,
              icon: const Icon(CupertinoIcons.minus_circle_fill, color: AirColors.textDim),
            ),
            Text('$pulses', style: const TextStyle(fontWeight: FontWeight.w700)),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: pulses < 5 ? () => onChanged(pulses + 1) : null,
              icon: Icon(CupertinoIcons.plus_circle_fill, color: c),
            ),
          ],
          Switch(
            value: on,
            trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c : AirColors.surface2,
            ),
            onChanged: (v) => onChanged(v ? defaultPulses : 0),
          ),
        ],
      ),
    );
  }
}

/// Every installed app, for "Show all apps".
class AllAppsList extends StatelessWidget {
  const AllAppsList({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final known = knownApps.map((a) => a.package).toSet();
    final others = state.installed.where((a) => !known.contains(a.package)).toList();
    if (others.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('No other apps found.', style: TextStyle(color: AirColors.textDim)),
      );
    }
    return Column(
      children: [
        for (final a in others)
          AppRow(
            pkg: a.package,
            label: a.label,
            pulses: state.rules.appPulses[a.package] ?? 0,
            defaultPulses: state.rules.defaultPulses,
            showStepper: false,
            onChanged: (n) => state.setApp(a.package, a.label, n),
          ),
      ],
    );
  }
}

class RulesScreen extends StatefulWidget {
  const RulesScreen({super.key, required this.state});
  final AppState state;

  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  bool showAll = false;
  String? testMessage;
  bool testing = false;

  AppState get state => widget.state;

  Future<void> _pickTime(bool start) async {
    final current = start ? state.rules.quietStart : state.rules.quietEnd;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    final m = picked.hour * 60 + picked.minute;
    if (start) {
      state.rules.quietStart = m;
    } else {
      state.rules.quietEnd = m;
    }
    state.saveRules();
  }

  Future<void> _test() async {
    setState(() {
      testing = true;
      testMessage = null;
    });
    final err = await state.testBuzz();
    if (!mounted) return;
    setState(() {
      testing = false;
      testMessage = err ?? 'Sent. You should feel it on your wrist.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final r = state.rules;
        final accent = state.accent;
        final installedPkgs = state.installed.map((a) => a.package).toSet();
        final main = state.installed.isEmpty
            ? knownApps
            : knownApps.where((a) => installedPkgs.contains(a.package)).toList();
        final extras = r.appPulses.entries
            .where((e) => e.value > 0 && knownFor(e.key) == null)
            .toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: [
            const Text('Rules', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
            const SectionLabel('What buzzes'),
            AirCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (final a in main)
                    AppRow(
                      pkg: a.package,
                      label: a.label,
                      pulses: r.appPulses[a.package] ?? 0,
                      defaultPulses: r.defaultPulses,
                      onChanged: (n) => state.setApp(a.package, a.label, n),
                    ),
                  for (final e in extras)
                    AppRow(
                      pkg: e.key,
                      label: r.appLabels[e.key] ?? e.key,
                      pulses: e.value,
                      defaultPulses: r.defaultPulses,
                      onChanged: (n) => state.setApp(e.key, r.appLabels[e.key] ?? e.key, n),
                    ),
                  TextButton(
                    onPressed: () => setState(() => showAll = !showAll),
                    child: Text(showAll ? 'Hide other apps' : 'Show all apps',
                        style: TextStyle(color: accent, fontWeight: FontWeight.w600)),
                  ),
                  if (showAll) AllAppsList(state: state),
                ],
              ),
            ),
            const SectionLabel('Phone calls'),
            AirCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: phoneColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(CupertinoIcons.phone_fill, size: 20, color: phoneColor),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Ring on incoming calls',
                                style: TextStyle(fontWeight: FontWeight.w600)),
                            Text('Phone and WhatsApp calls. Keeps buzzing until you answer',
                                style: TextStyle(color: AirColors.textDim, fontSize: 12)),
                          ],
                        ),
                      ),
                      Switch(
                        value: r.callsOn,
                        trackColor: WidgetStateProperty.resolveWith(
                          (s) => s.contains(WidgetState.selected) ? phoneColor : AirColors.surface2,
                        ),
                        onChanged: (v) {
                          r.callsOn = v;
                          state.saveRules();
                          if (v && !state.phoneOk) state.requestPermission('phone');
                        },
                      ),
                    ],
                  ),
                  if (r.callsOn) ...[
                    const SizedBox(height: 14),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'heartbeat', label: Text('Heartbeat')),
                        ButtonSegment(value: 'steady', label: Text('Steady')),
                      ],
                      selected: {r.callStyle},
                      onSelectionChanged: (s) {
                        r.callStyle = s.first;
                        state.saveRules();
                      },
                    ),
                    if (!state.phoneOk)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: GestureDetector(
                          onTap: () => state.requestPermission('phone'),
                          child: Text(
                            'Allow phone access so Air Ring knows a call is ringing.',
                            style: TextStyle(color: accent, fontSize: 12),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SectionLabel('Air alerts'),
            AirCard(
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Battery and connection',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        Text('Phone alert when the Air is low (20%, 10%) or out of reach',
                            style: TextStyle(color: AirColors.textDim, fontSize: 12)),
                      ],
                    ),
                  ),
                  Switch(
                    value: r.alertsOn,
                    onChanged: (v) {
                      r.alertsOn = v;
                      state.saveRules();
                    },
                  ),
                ],
              ),
            ),
            const SectionLabel('New apps start with'),
            AirCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(patternName(r.defaultPulses),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  IconButton(
                    onPressed: r.defaultPulses > 1
                        ? () {
                            r.defaultPulses--;
                            state.saveRules();
                          }
                        : null,
                    icon: const Icon(CupertinoIcons.minus_circle_fill, color: AirColors.textDim),
                  ),
                  Text('${r.defaultPulses}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  IconButton(
                    onPressed: r.defaultPulses < 5
                        ? () {
                            r.defaultPulses++;
                            state.saveRules();
                          }
                        : null,
                    icon: Icon(CupertinoIcons.plus_circle_fill, color: accent),
                  ),
                ],
              ),
            ),
            const SectionLabel('Quiet hours'),
            AirCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Stay quiet at night',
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
                  if (r.quietOn) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _pickTime(true),
                            child: Text('From ${formatMinutes(r.quietStart)}'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _pickTime(false),
                            child: Text('To ${formatMinutes(r.quietEnd)}'),
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text('Phone calls still ring during quiet hours.',
                          style: TextStyle(color: AirColors.textDim, fontSize: 12)),
                    ),
                  ],
                ],
              ),
            ),
            const SectionLabel('Test'),
            AirCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: testing ? null : _test,
                      child: Text(testing ? 'Sending…' : 'Send a test buzz',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  if (testMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(testMessage!,
                          style: const TextStyle(color: AirColors.textDim, fontSize: 12)),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
