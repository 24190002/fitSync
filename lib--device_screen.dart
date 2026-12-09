import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'onboarding.dart';
import 'services.dart';
import 'theme.dart';

class DeviceScreen extends StatelessWidget {
  const DeviceScreen({
    super.key,
    required this.state,
    required this.onFindAir,
  });
  final AppState state;
  final VoidCallback onFindAir;

  @override
  Widget build(BuildContext context) {
    final s = state;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 12),
            child: Text('Device',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
          ),
          AirCard(
            child: Column(
              children: [
                _row(
                  CupertinoIcons.dot_radiowaves_left_right,
                  'Fitbit Air',
                  !s.airChecked
                      ? 'Not checked yet'
                      : s.airPaired
                          ? 'Paired in Google Health'
                          : 'Not found. Pair it in Google Health first.',
                  trailing: IconButton(
                    icon: Icon(CupertinoIcons.refresh,
                        color: AirColors.textDim),
                    onPressed: s.refreshAir,
                  ),
                ),
                Divider(color: AirColors.surface2),
                _row(
                  CupertinoIcons.battery_75_percent,
                  'Battery',
                  s.batteryPct == null
                      ? 'Tap refresh to read'
                      : '${s.batteryPct}%${s.charging == true ? ' · charging' : ''}',
                ),
              ],
            ),
          ),
          const SectionLabel('Permissions'),
          AirCard(
            child: Column(
              children: [
                _perm(Icons.bluetooth, 'Bluetooth',
                    s.bleGranted, 'Needed to reach your Air', s.requestBluetooth),
                Divider(color: AirColors.surface2),
                _perm(CupertinoIcons.bell_fill, 'Read notifications',
                    s.notifAccess, 'Needed to see which app sent one',
                    s.requestNotificationAccess),
                Divider(color: AirColors.surface2),
                _perm(CupertinoIcons.app_badge, 'Show notifications',
                    s.postGranted, 'Lets Air Ring show its status',
                    s.requestPostNotifications),
                Divider(color: AirColors.surface2),
                _perm(CupertinoIcons.phone_fill, 'Phone calls', s.phoneGranted,
                    'Needed to buzz for calls', s.requestPhone),
              ],
            ),
          ),
          const SectionLabel('Band colour'),
          AirCard(child: BandPicker(state: s)),
          const SizedBox(height: 12),
          AirCard(
            onTap: onFindAir,
            child: Row(
              children: [
                Icon(CupertinoIcons.scope, color: AirColors.accent),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text('Find my Air',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ),
                const Icon(CupertinoIcons.chevron_right,
                    size: 16, color: AirColors.textDim),
              ],
            ),
          ),
          const SectionLabel('Keep it running'),
          AirCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'On Samsung phones, set Air Ring to Unrestricted battery use so Android does not stop it in the background. Open the app settings, then Battery.',
                  style: TextStyle(color: AirColors.textDim, fontSize: 13),
                ),
                const SizedBox(height: 12),
                AirButton(
                  label: 'Open app settings',
                  icon: CupertinoIcons.settings,
                  outlined: true,
                  onPressed: openAppSettings,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Haptics use an unofficial Bluetooth interface, so a Fitbit Air firmware update could break them.',
            style: TextStyle(color: AirColors.textDim, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _perm(IconData icon, String title, bool ok, String sub,
          Future<void> Function() onAllow) =>
      _row(
        icon,
        title,
        ok ? 'Allowed' : sub,
        trailing: ok
            ? const Icon(CupertinoIcons.checkmark_circle_fill,
                color: AirColors.good)
            : TextButton(onPressed: onAllow, child: const Text('Allow')),
      );

  Widget _row(IconData icon, String title, String sub, {Widget? trailing}) =>
      Row(
        children: [
          Icon(icon, color: AirColors.accent, size: 22),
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
                    style: const TextStyle(
                        color: AirColors.textDim, fontSize: 12)),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      );
}
