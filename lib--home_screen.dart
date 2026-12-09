import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'apps_screen.dart';
import 'services.dart';
import 'theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.state,
    required this.onOpenRules,
    required this.onFindAir,
  });
  final AppState state;
  final VoidCallback onOpenRules;
  final VoidCallback onFindAir;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return RefreshIndicator(
          onRefresh: state.refreshAir,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _header(context),
              const SizedBox(height: 12),
              _relayCard(),
              const SizedBox(height: 12),
              SizedBox(
                height: 158,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _batteryTile()),
                    const SizedBox(width: 12),
                    Expanded(child: _todayTile()),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 132,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _quietTile()),
                    const SizedBox(width: 12),
                    Expanded(child: _findTile()),
                  ],
                ),
              ),
              _latest(),
            ],
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 0, 0),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AirColors.accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(CupertinoIcons.waveform,
                  size: 18, color: AirColors.accent),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('Air Ring',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ),
            IconButton(
              icon: const Icon(CupertinoIcons.info, size: 22),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: AirColors.surface,
                  title: const Text('About Air Ring'),
                  content: const Text(
                    'Buzzes your Fitbit Air for the apps and calls you choose. '
                    'It uses an unofficial Bluetooth interface, so a Fitbit Air firmware update could break it.',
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
      );

  Widget _relayCard() {
    final on = state.relayOn;
    final sub = StringBuffer(
        'For ${state.rules.enabledCount} ${state.rules.enabledCount == 1 ? 'app' : 'apps'}');
    if (state.rules.callsOn) sub.write(' and calls');
    return AirCard(
      color: on ? AirColors.accent.withValues(alpha: 0.16) : null,
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                  color: on ? AirColors.accent : AirColors.textDim, width: 2),
            ),
            child: Icon(CupertinoIcons.dot_radiowaves_left_right,
                color: on ? AirColors.accent : AirColors.textDim),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(on ? 'Notifications on' : 'Notifications off',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 2),
                Text(sub.toString(),
                    style: TextStyle(color: AirColors.textDim, fontSize: 12)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: !state.airChecked
                            ? AirColors.textDim
                            : (state.airPaired
                                ? AirColors.good
                                : AirColors.warn),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      !state.airChecked
                          ? 'Not checked'
                          : (state.airPaired ? 'Connected' : 'Air not found'),
                      style: TextStyle(color: AirColors.textDim, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Switch(value: on, onChanged: state.setRelay),
        ],
      ),
    );
  }

  Widget _batteryTile() {
    final pct = state.batteryPct;
    return AirCard(
      onTap: state.refreshAir,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Air battery',
              style: TextStyle(color: AirColors.textDim, fontSize: 12)),
          const SizedBox(height: 8),
          Text(pct == null ? '--' : '$pct%',
              style:
                  const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct == null ? 0 : pct / 100,
              minHeight: 6,
              backgroundColor: AirColors.surface2,
              color: AirColors.accent,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            pct == null
                ? 'Tap to read'
                : (state.charging == true ? 'Charging' : 'Tap to refresh'),
            style: TextStyle(color: AirColors.textDim, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _todayTile() {
    final hourly = state.hourly;
    var max = 1;
    for (final v in hourly) {
      if (v > max) max = v;
    }
    return AirCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Today',
              style: TextStyle(color: AirColors.textDim, fontSize: 12)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('${state.buzzesToday}',
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(width: 6),
              Text('buzzes',
                  style: TextStyle(color: AirColors.textDim, fontSize: 12)),
            ],
          ),
          const Spacer(),
          SizedBox(
            height: 30,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final v in hourly)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 0.8),
                      child: Container(
                        height: 3 + 27 * (v / max),
                        decoration: BoxDecoration(
                          color: v == 0
                              ? AirColors.surface2
                              : AirColors.accent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quietTile() {
    final r = state.rules;
    return AirCard(
      onTap: onOpenRules,
      color: r.quietOn ? AirColors.accent.withValues(alpha: 0.22) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(CupertinoIcons.moon_fill,
              size: 22,
              color: r.quietOn ? AirColors.accent : AirColors.textDim),
          const SizedBox(height: 14),
          const Text('Quiet hours',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 2),
          Text(
            r.quietOn
                ? 'On · ${fmtMinutes(r.quietStart)} – ${fmtMinutes(r.quietEnd)}'
                : 'Off',
            style: TextStyle(color: AirColors.textDim, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _findTile() => AirCard(
        onTap: onFindAir,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(CupertinoIcons.scope, size: 22, color: AirColors.accent),
            const SizedBox(height: 14),
            const Text('Find my Air',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 2),
            Text('Ring it or follow the signal',
                style: TextStyle(color: AirColors.textDim, fontSize: 11)),
          ],
        ),
      );

  Widget _latest() {
    final items = state.history.take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
          child: Row(
            children: [
              const Expanded(
                child: Text('Latest',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              Text('${state.buzzesToday} buzzed · ${state.quietToday} quiet',
                  style: TextStyle(color: AirColors.textDim, fontSize: 12)),
            ],
          ),
        ),
        if (items.isEmpty)
          AirCard(
            child: Text(
              'Nothing yet. Buzzes and quiet ones will show up here.',
              style: TextStyle(color: AirColors.textDim, fontSize: 13),
            ),
          )
        else
          AirCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  _historyRow(items[i]),
                  if (i < items.length - 1)
                    Divider(height: 1, color: AirColors.surface2),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _historyRow(BuzzEntry e) {
    final status = e.quiet
        ? 'Quiet · ${e.note}'
        : 'Buzzed · ${pulseLabel(e.pulses)}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Opacity(
            opacity: e.quiet ? 0.5 : 1,
            child: AppIcon(state: state, pkg: e.pkg, label: e.app, size: 36),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.app,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14)),
                Text(status,
                    style: TextStyle(color: AirColors.textDim, fontSize: 12)),
              ],
            ),
          ),
          Text(fmtTime(e.at),
              style: TextStyle(color: AirColors.textDim, fontSize: 12)),
        ],
      ),
    );
  }
}
