import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'pulse_background.dart';
import 'services.dart';
import 'theme.dart';

/// Real app icon from Android, with a coloured letter as fallback.
class AppIcon extends StatelessWidget {
  const AppIcon({
    super.key,
    required this.state,
    required this.pkg,
    required this.label,
    this.size = 40,
  });
  final AppState state;
  final String pkg;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.28);
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: size,
        height: size,
        child: FutureBuilder<Uint8List?>(
          future: pkg == 'call' ? Future.value(null) : state.sys.icon(pkg),
          builder: (context, snap) {
            final bytes = snap.data;
            if (bytes != null) {
              return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
            }
            if (pkg == 'call') {
              return _fallback(CupertinoIcons.phone_fill, AirColors.good);
            }
            final k = knownAppFor(pkg);
            if (k != null) return _fallback(k.icon, k.color);
            return Container(
              color: AirColors.surface2,
              alignment: Alignment.center,
              child: Text(
                label.isEmpty
                    ? '?'
                    : String.fromCharCode(label.runes.first).toUpperCase(),
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: size * 0.42,
                    color: AirColors.accent),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _fallback(IconData icon, Color c) => Container(
        color: c.withValues(alpha: 0.2),
        alignment: Alignment.center,
        child: Icon(icon, size: size * 0.5, color: c),
      );
}

/// Full list of installed apps: switch each on or off and give it its own
/// vibration.
class AppsScreen extends StatefulWidget {
  const AppsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AppsScreen> createState() => _AppsScreenState();
}

class _AppsScreenState extends State<AppsScreen> {
  String query = '';
  bool selectedFirst = false;

  @override
  void initState() {
    super.initState();
    widget.state.loadApps();
  }

  List<InstalledApp> _visible() {
    final s = widget.state;
    var list = s.apps.where((a) {
      if (query.isEmpty) return true;
      return a.label.toLowerCase().contains(query.toLowerCase());
    }).toList();
    if (selectedFirst) {
      final on = list.where((a) => s.rules.isOn(a.package)).toList();
      final off = list.where((a) => !s.rules.isOn(a.package)).toList();
      list = [...on, ...off];
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PulseBackground(
        center: const Alignment(0, -1.0),
        intensity: 0.7,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) {
              final list = _visible();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(CupertinoIcons.back),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const Text('Apps',
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Text(
                      'Turn on the apps that should buzz your Air. Tap an app to give it its own vibration.',
                      style: TextStyle(color: AirColors.textDim, fontSize: 13),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      onChanged: (v) => setState(() => query = v),
                      decoration: InputDecoration(
                        hintText: 'Search apps',
                        prefixIcon: const Icon(CupertinoIcons.search, size: 20),
                        filled: true,
                        fillColor: AirColors.surface.withValues(alpha: 0.9),
                        contentPadding: const EdgeInsets.symmetric(vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                    child: Wrap(
                      children: [
                        TextButton(
                          onPressed: () => s.setManyEnabled(list, true),
                          child: const Text('Select all'),
                        ),
                        TextButton(
                          onPressed: () => s.setManyEnabled(list, false),
                          child: const Text('Deselect all'),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => selectedFirst = !selectedFirst),
                          child: Text(
                              selectedFirst ? 'Alphabetical' : 'Selected first'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: s.appsLoading && s.apps.isEmpty
                        ? const Center(child: CircularProgressIndicator())
                        : s.apps.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(32),
                                  child: Text(
                                    'No apps found. Tap Refresh app list.',
                                    style: TextStyle(color: AirColors.textDim),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 4, 16, 8),
                                itemCount: list.length,
                                itemBuilder: (context, i) =>
                                    _row(context, list[i]),
                              ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: TextButton.icon(
                      onPressed: () => s.loadApps(force: true),
                      icon: const Icon(CupertinoIcons.refresh, size: 16),
                      label: const Text('Refresh app list'),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, InstalledApp a) {
    final s = widget.state;
    final raw = s.rules.rawFor(a.package);
    final on = raw != 0;
    String sub;
    if (!on) {
      sub = 'Off';
    } else if (raw == Rules.useDefault) {
      sub = 'Default · ${pulseLabel(s.rules.defaultPulses)}';
    } else {
      sub = pulseLabel(raw);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AirCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: () => _pickPulses(context, a),
        child: Row(
          children: [
            AppIcon(state: s, pkg: a.package, label: a.label, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 14)),
                  Text(sub,
                      style: TextStyle(
                          fontSize: 12,
                          color: on ? AirColors.accent : AirColors.textDim)),
                ],
              ),
            ),
            Switch(
              value: on,
              onChanged: (v) => s.setAppEnabled(a.package, a.label, v),
            ),
          ],
        ),
      ),
    );
  }

  void _pickPulses(BuildContext context, InstalledApp a) {
    final s = widget.state;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: s,
        builder: (ctx, _) {
          final raw = s.rules.rawFor(a.package);
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppIcon(state: s, pkg: a.package, label: a.label, size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(a.label,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Vibration for this app',
                    style: TextStyle(color: AirColors.textDim, fontSize: 13)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text('Default (${s.rules.defaultPulses})'),
                      selected: raw == Rules.useDefault,
                      onSelected: (_) =>
                          s.setAppPulses(a.package, a.label, Rules.useDefault),
                    ),
                    for (var n = 1; n <= 5; n++)
                      ChoiceChip(
                        label: Text('$n'),
                        selected: raw == n,
                        onSelected: (_) => s.setAppPulses(a.package, a.label, n),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                AirButton(
                  label: 'Test this vibration',
                  icon: CupertinoIcons.waveform,
                  outlined: true,
                  onPressed: () {
                    final n = raw == 0
                        ? s.rules.defaultPulses
                        : (raw == Rules.useDefault ? s.rules.defaultPulses : raw);
                    s.air.buzz(n);
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
