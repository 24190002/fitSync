import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'band_art.dart';
import 'rules_screen.dart';
import 'services.dart';
import 'theme.dart';

/// One line of a setup step: icon, text and either a tick or an action.
class StepRow extends StatelessWidget {
  const StepRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.done,
    required this.actionLabel,
    required this.onAction,
    this.busy = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool done;
  final bool busy;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final accent = AirColors.accent;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(color: AirColors.textDim, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (busy)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          else if (done)
            Icon(CupertinoIcons.checkmark_circle_fill, color: accent, size: 26)
          else
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel,
                  style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.state});
  final AppState state;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with WidgetsBindingObserver {
  final _pages = PageController();
  int page = 0;
  bool checkingAir = false;
  bool showAll = false;
  bool testing = false;
  bool finishing = false;
  String? testMessage;

  static const _last = 5;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pages.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // Back from the system notification-access screen.
    if (s == AppLifecycleState.resumed) state.refreshNative();
  }

  void _go(int to) {
    setState(() => page = to);
    _pages.animateToPage(to,
        duration: const Duration(milliseconds: 320), curve: Curves.easeOut);
    if (to == 1 && state.bluetoothOk && state.airPaired == null) _checkAir();
    if (to == 4) _seedApps();
  }

  Future<void> _allowBluetooth() async {
    final ok = await state.requestPermission('bluetooth');
    if (ok) await _checkAir();
  }

  Future<void> _checkAir() async {
    if (!mounted) return;
    setState(() => checkingAir = true);
    await state.checkAir();
    if (mounted) setState(() => checkingAir = false);
  }

  /// First visit to the app list: switch on a few common apps that are installed.
  void _seedApps() {
    if (state.rules.appPulses.values.any((v) => v > 0)) return;
    final have = state.installed.map((a) => a.package).toSet();
    const starter = {
      'com.google.android.calendar': 2,
      'com.google.android.apps.messaging': 1,
      'com.whatsapp': 1,
    };
    for (final e in starter.entries) {
      if (have.isEmpty || have.contains(e.key)) {
        state.setApp(e.key, knownFor(e.key)!.label, e.value);
      }
    }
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
      testMessage = err ?? 'Sent. Did you feel it?';
    });
  }

  Future<void> _finish() async {
    setState(() => finishing = true);
    await state.setRelay(true);
    await state.finishOnboarding();
  }

  bool get _canContinue {
    switch (page) {
      case 1:
        return state.bluetoothOk && state.airPaired == true;
      case 3:
        return state.notificationAccess;
      default:
        return true;
    }
  }

  String get _buttonLabel => switch (page) {
        0 => 'Get started',
        5 => finishing ? 'Starting…' : 'Finish',
        _ => 'Continue',
      };

  Widget _title(String title, String subtitle) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.15)),
          const SizedBox(height: 10),
          Text(subtitle, style: const TextStyle(color: AirColors.textDim, fontSize: 14, height: 1.4)),
          const SizedBox(height: 22),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final accent = state.accent;
        return Scaffold(
          body: PulseBackground(
            color: accent,
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                    child: Row(
                      children: [
                        for (var i = 0; i <= _last; i++)
                          Expanded(
                            child: Container(
                              height: 4,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: i <= page ? accent : AirColors.surface2,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView(
                      controller: _pages,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _welcome(accent),
                        _connect(accent),
                        _band(),
                        _notifications(),
                        _apps(accent),
                        _allSet(accent),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                    child: Row(
                      children: [
                        if (page > 0 && !finishing)
                          TextButton(
                            onPressed: () => _go(page - 1),
                            child: const Text('Back', style: TextStyle(color: AirColors.textDim)),
                          ),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: Colors.black,
                              disabledBackgroundColor: AirColors.surface2,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            ),
                            onPressed: (!_canContinue || finishing)
                                ? null
                                : () => page == _last ? _finish() : _go(page + 1),
                            child: Text(_buttonLabel,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------------ pages

  Widget _welcome(Color accent) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            BandArt(color: state.band.band, width: 210, glow: true),
            const SizedBox(height: 40),
            const Text(
              'Your notifications,\non your wrist',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.2),
            ),
            const SizedBox(height: 14),
            const Text(
              'Air Ring makes your Fitbit Air buzz for the calls and apps that matter, with a pattern for each.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AirColors.textDim, fontSize: 14, height: 1.45),
            ),
          ],
        ),
      );

  Widget _connect(Color accent) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
        children: [
          _title('Connect your Air',
              'Air Ring talks to your Fitbit Air over Bluetooth. Your Air must already be paired in the Google Health app.'),
          AirCard(
            child: Column(
              children: [
                StepRow(
                  icon: CupertinoIcons.bluetooth,
                  title: 'Bluetooth access',
                  subtitle: 'Nearby devices permission',
                  done: state.bluetoothOk,
                  actionLabel: 'Allow',
                  onAction: _allowBluetooth,
                ),
                const Divider(height: 1, color: AirColors.surface2),
                StepRow(
                  icon: CupertinoIcons.dot_radiowaves_left_right,
                  title: 'Fitbit Air',
                  subtitle: state.airPaired == true
                      ? 'Found'
                      : state.airPaired == false
                          ? 'Not found. Pair it in Google Health first.'
                          : 'Not checked yet',
                  done: state.airPaired == true,
                  busy: checkingAir,
                  actionLabel: state.airPaired == false ? 'Retry' : 'Check',
                  onAction: state.bluetoothOk ? _checkAir : null,
                ),
              ],
            ),
          ),
        ],
      );

  Widget _band() => ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
        children: [
          _title('Which band do you have?',
              'Air Ring takes its colour from your band. You can change it later in Device.'),
          BandPicker(selected: state.band, onChanged: state.setBand),
        ],
      );

  Widget _notifications() => ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
        children: [
          _title('Allow notifications',
              'Air Ring reads notifications on this phone to know when to buzz. Nothing is stored or sent anywhere.'),
          AirCard(
            child: Column(
              children: [
                StepRow(
                  icon: CupertinoIcons.bell_fill,
                  title: 'Notification access',
                  subtitle: 'Needed to read your notifications',
                  done: state.notificationAccess,
                  actionLabel: 'Allow',
                  onAction: state.openNotificationAccess,
                ),
                const Divider(height: 1, color: AirColors.surface2),
                StepRow(
                  icon: CupertinoIcons.app_badge_fill,
                  title: 'Show Air Ring status',
                  subtitle: 'The small "Air Ring is on" notification',
                  done: state.postNotificationsOk,
                  actionLabel: 'Allow',
                  onAction: () => state.requestPermission('notifications'),
                ),
                const Divider(height: 1, color: AirColors.surface2),
                StepRow(
                  icon: CupertinoIcons.phone_fill,
                  title: 'Phone calls',
                  subtitle: 'Only to know a call is ringing. Never the number.',
                  done: state.phoneOk,
                  actionLabel: 'Allow',
                  onAction: () => state.requestPermission('phone'),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'On the notification access screen, switch on Air Ring, then come back here.',
              style: TextStyle(color: AirColors.textDim, fontSize: 12),
            ),
          ),
        ],
      );

  Widget _apps(Color accent) {
    final have = state.installed.map((a) => a.package).toSet();
    final main = have.isEmpty ? knownApps : knownApps.where((a) => have.contains(a.package)).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
      children: [
        _title('Choose your apps', 'Pick the apps that should buzz your Air. You can fine tune each one later.'),
        AirCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              for (final a in main)
                AppRow(
                  pkg: a.package,
                  label: a.label,
                  pulses: state.rules.appPulses[a.package] ?? 0,
                  defaultPulses: state.rules.defaultPulses,
                  showStepper: false,
                  onChanged: (n) => state.setApp(a.package, a.label, n),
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
      ],
    );
  }

  Widget _allSet(Color accent) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(CupertinoIcons.checkmark_circle_fill, color: accent, size: 64),
            const SizedBox(height: 22),
            const Text("You're all set",
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            const Text(
              'Try it first. Send a test buzz and feel it on your wrist.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AirColors.textDim, fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 26),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: accent,
                side: BorderSide(color: accent),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: testing ? null : _test,
              icon: const Icon(CupertinoIcons.dot_radiowaves_right),
              label: Text(testing ? 'Sending…' : 'Send a test buzz'),
            ),
            if (testMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(testMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AirColors.textDim, fontSize: 13)),
              ),
          ],
        ),
      );
}
