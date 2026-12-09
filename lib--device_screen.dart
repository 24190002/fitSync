import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'band_art.dart';
import 'onboarding_screen.dart';
import 'services.dart';
import 'theme.dart';

class DeviceScreen extends StatelessWidget {
  const DeviceScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final accent = state.accent;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: [
            const Text('Device', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            AirCard(
              child: Column(
                children: [
                  StepRow(
                    icon: CupertinoIcons.dot_radiowaves_left_right,
                    title: 'Fitbit Air',
                    subtitle: state.airPaired == true
                        ? 'Paired in Google Health'
                        : state.airPaired == false
                            ? 'Not found. Pair it in Google Health.'
                            : 'Not checked yet',
                    done: state.airPaired == true,
                    actionLabel: 'Check',
                    onAction: state.bluetoothOk ? state.checkAir : null,
                  ),
                  const Divider(height: 1, color: AirColors.surface2),
                  StepRow(
                    icon: CupertinoIcons.bluetooth,
                    title: 'Bluetooth access',
                    subtitle: 'Nearby devices permission',
                    done: state.bluetoothOk,
                    actionLabel: 'Allow',
                    onAction: () => state.requestPermission('bluetooth'),
                  ),
                  const Divider(height: 1, color: AirColors.surface2),
                  StepRow(
                    icon: CupertinoIcons.bell_fill,
                    title: 'Notification access',
                    subtitle: 'Needed to read notifications',
                    done: state.notificationAccess,
                    actionLabel: 'Allow',
                    onAction: state.openNotificationAccess,
                  ),
                  const Divider(height: 1, color: AirColors.surface2),
                  StepRow(
                    icon: CupertinoIcons.app_badge_fill,
                    title: 'Show Air Ring status',
                    subtitle: 'The "Air Ring is on" notification',
                    done: state.postNotificationsOk,
                    actionLabel: 'Allow',
                    onAction: () => state.requestPermission('notifications'),
                  ),
                  const Divider(height: 1, color: AirColors.surface2),
                  StepRow(
                    icon: CupertinoIcons.phone_fill,
                    title: 'Phone calls',
                    subtitle: 'Knows a call is ringing, never the number',
                    done: state.phoneOk,
                    actionLabel: 'Allow',
                    onAction: () => state.requestPermission('phone'),
                  ),
                ],
              ),
            ),
            const SectionLabel('Your band'),
            Stack(
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: PulseBackground(color: accent),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: BandPicker(selected: state.band, onChanged: state.setBand),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                'Air Ring reads notifications on this phone only to decide when to buzz. '
                'It never stores their text and has no internet connection.',
                style: TextStyle(color: AirColors.textDim, fontSize: 12, height: 1.45),
              ),
            ),
          ],
        );
      },
    );
  }
}
