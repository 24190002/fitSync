import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'apps_screen.dart';
import 'pulse_background.dart';
import 'services.dart';
import 'splash_screen.dart';
import 'theme.dart';

/// First-run flow: welcome, connect the Air, allow notifications, choose apps,
/// all set (with a test buzz).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.state});
  final AppState state;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  int step = 0;
  static const lastStep = 4;
  bool busy = false;
  String? testMsg;

  late final AnimationController _hero = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..repeat();

  AppState get s => widget.state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    s.refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hero.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    // Coming back from the system settings page.
    if (st == AppLifecycleState.resumed) s.refreshPermissions();
  }

  void _go(int to) {
    setState(() => step = to);
    if (to == 3) s.loadApps();
  }

  Future<void> _run(Future<void> Function() job) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await job();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PulseBackground(
        center: step == 0 ? const Alignment(0, -0.25) : const Alignment(0, -0.8),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) => Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _dots(),
                  const SizedBox(height: 12),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: KeyedSubtree(
                        key: ValueKey(step),
                        child: _page(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dots() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i <= lastStep; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == step ? 22 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: i <= step
                    ? AirColors.accent
                    : AirColors.accent.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      );

  Widget _page() {
    switch (step) {
      case 0:
        return _welcome();
      case 1:
        return _connect();
      case 2:
        return _notifications();
      case 3:
        return _chooseApps();
      default:
        return _done();
    }
  }

  // ----------------------------------------------------------------- pages

  Widget _title(String t, String sub) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t,
              style: const TextStyle(
                  fontSize: 32, fontWeight: FontWeight.w800, height: 1.15)),
          const SizedBox(height: 10),
          Text(sub,
              style: TextStyle(
                  fontSize: 14, height: 1.5, color: AirColors.textDim)),
        ],
      );

  Widget _welcome() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Center(
              child: AnimatedBuilder(
                animation: _hero,
                builder: (context, _) => SizedBox(
                  width: 300,
                  height: 260,
                  child: CustomPaint(
                    painter: AirPainter(_hero.value, AirColors.accent,
                        rippleSpeed: 2.0),
                  ),
                ),
              ),
            ),
          ),
          const Text('Your notifications,\non your wrist.',
              style: TextStyle(
                  fontSize: 34, fontWeight: FontWeight.w800, height: 1.15)),
          const SizedBox(height: 12),
          Text(
            'Air Ring buzzes your Fitbit Air for the apps and calls you choose. Nothing else gets through.',
            style:
                TextStyle(fontSize: 14, height: 1.5, color: AirColors.textDim),
          ),
          const SizedBox(height: 28),
          AirButton(label: 'Get started', onPressed: () => _go(1)),
        ],
      );

  Widget _connect() {
    final airSub = !s.airChecked
        ? 'Not checked yet'
        : s.airPaired
            ? 'Found and paired'
            : 'Not found. Pair it in the Google Health app first.';
    final ready = s.bleGranted && s.airPaired;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        _title('Connect your Air',
            'Air Ring talks to your Fitbit Air over Bluetooth. Pair the band in the Google Health app first.'),
        const SizedBox(height: 28),
        AirCard(
          child: Column(
            children: [
              _checkRow(Icons.bluetooth, 'Bluetooth access',
                  s.bleGranted ? 'Allowed' : 'Needed to reach your Air',
                  s.bleGranted),
              Divider(color: AirColors.surface2, height: 24),
              _checkRow(CupertinoIcons.dot_radiowaves_left_right, 'Fitbit Air',
                  airSub, s.airPaired,
                  warn: s.airChecked && !s.airPaired),
            ],
          ),
        ),
        const Spacer(),
        if (ready)
          AirButton(label: 'Continue', onPressed: () => _go(2))
        else if (!s.bleGranted)
          AirButton(
            label: busy ? 'Working...' : 'Allow Bluetooth',
            onPressed: busy ? null : () => _run(s.requestBluetooth),
          )
        else ...[
          AirButton(
            label: busy ? 'Checking...' : 'Check again',
            onPressed: busy ? null : () => _run(s.checkAir),
          ),
          TextButton(
            onPressed: () => _go(2),
            child: const Text('Continue anyway'),
          ),
        ],
      ],
    );
  }

  Widget _notifications() {
    final allDone = s.notifAccess && s.postGranted && s.phoneGranted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        _title('Allow notifications',
            'Air Ring needs to see which app sent a notification, so it knows when to buzz. Nothing is stored or sent anywhere.'),
        const SizedBox(height: 28),
        AirCard(
          child: Column(
            children: [
              _checkRow(CupertinoIcons.bell_fill, 'Read notifications',
                  s.notifAccess ? 'Allowed' : 'Opens Android settings',
                  s.notifAccess),
              Divider(color: AirColors.surface2, height: 24),
              _checkRow(CupertinoIcons.app_badge, 'Show Air Ring notifications',
                  s.postGranted ? 'Allowed' : 'Lets Air Ring show its status',
                  s.postGranted),
              Divider(color: AirColors.surface2, height: 24),
              _checkRow(CupertinoIcons.phone_fill, 'Phone calls',
                  s.phoneGranted ? 'Allowed' : 'Buzz when a call comes in',
                  s.phoneGranted),
            ],
          ),
        ),
        const Spacer(),
        if (allDone)
          AirButton(label: 'Continue', onPressed: () => _go(3))
        else ...[
          AirButton(
            label: busy ? 'Working...' : 'Allow access',
            onPressed: busy ? null : () => _run(_allowNext),
          ),
          if (s.notifAccess)
            TextButton(
              onPressed: () => _go(3),
              child: const Text('Continue without the rest'),
            ),
        ],
      ],
    );
  }

  /// Ask for the first thing still missing.
  Future<void> _allowNext() async {
    if (!s.notifAccess) {
      await s.requestNotificationAccess();
    } else if (!s.postGranted) {
      await s.requestPostNotifications();
    } else if (!s.phoneGranted) {
      await s.requestPhone();
    }
  }

  Widget _chooseApps() {
    final main = s.apps.isEmpty
        ? knownApps.toList()
        : knownApps.where((a) => s.isInstalled(a.package)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        _title('Choose your apps',
            'Only these may buzz your Air. Give each its own vibration later in Rules.'),
        const SizedBox(height: 20),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              if (s.appsLoading && s.apps.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              for (final a in main)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AirCard(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        AppIcon(
                            state: s, pkg: a.package, label: a.label, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.label,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14)),
                              Text(
                                s.rules.isOn(a.package)
                                    ? (s.rules.rawFor(a.package) ==
                                            Rules.useDefault
                                        ? 'Default · ${pulseLabel(s.rules.defaultPulses)}'
                                        : pulseLabel(s.rules.rawFor(a.package)))
                                    : 'Off',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: s.rules.isOn(a.package)
                                        ? AirColors.accent
                                        : AirColors.textDim),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: s.rules.isOn(a.package),
                          onChanged: (v) =>
                              s.setAppEnabled(a.package, a.label, v),
                        ),
                      ],
                    ),
                  ),
                ),
              TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => AppsScreen(state: s)),
                ),
                icon: const Icon(CupertinoIcons.square_grid_2x2, size: 18),
                label: const Text('Show all apps'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        AirButton(label: 'Continue', onPressed: () => _go(4)),
      ],
    );
  }

  Widget _done() => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 40),
            Center(
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AirColors.accent.withValues(alpha: 0.18),
                  border: Border.all(color: AirColors.accent, width: 2),
                ),
                child: Icon(CupertinoIcons.checkmark_alt,
                    size: 46, color: AirColors.accent),
              ),
            ),
            const SizedBox(height: 28),
            const Center(
              child: Text("You're all set",
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                'Try it first. Your Air should buzz twice.',
                style: TextStyle(color: AirColors.textDim, fontSize: 14),
              ),
            ),
            const SizedBox(height: 24),
            AirButton(
              label: busy ? 'Sending...' : 'Send a test buzz',
              icon: CupertinoIcons.waveform,
              outlined: true,
              onPressed: busy
                  ? null
                  : () => _run(() async {
                        final ok = await s.air.buzz(2);
                        if (mounted) {
                          setState(() => testMsg = ok
                              ? 'Sent. Did you feel it?'
                              : 'Could not reach your Air. Check Bluetooth and pairing.');
                        }
                      }),
            ),
            if (testMsg != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Center(
                  child: Text(testMsg!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AirColors.textDim, fontSize: 13)),
                ),
              ),
            const SizedBox(height: 28),
            Text('Band colour',
                style: TextStyle(color: AirColors.textDim, fontSize: 13)),
            const SizedBox(height: 10),
            BandPicker(state: s),
            const SizedBox(height: 28),
            AirButton(
              label: 'Open Air Ring',
              onPressed: () => s.completeOnboarding(),
            ),
          ],
        ),
      );

  // --------------------------------------------------------------- helpers

  Widget _checkRow(IconData icon, String title, String sub, bool ok,
      {bool warn = false}) {
    final c = ok ? AirColors.good : (warn ? AirColors.warn : AirColors.textDim);
    return Row(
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
              Text(sub, style: TextStyle(fontSize: 12, color: c)),
            ],
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Icon(
            ok
                ? CupertinoIcons.checkmark_circle_fill
                : CupertinoIcons.circle,
            key: ValueKey(ok),
            color: ok ? AirColors.good : AirColors.textDim,
            size: 26,
          ),
        ),
      ],
    );
  }
}

/// Four swatches, one per Fitbit Air band colour. Tints the whole app.
class BandPicker extends StatelessWidget {
  const BandPicker({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final b in BandColor.values)
          GestureDetector(
            onTap: () => state.setBand(b),
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: paletteFor(b).accent,
                    border: Border.all(
                      color: state.band == b ? Colors.white : Colors.transparent,
                      width: 3,
                    ),
                  ),
                  child: state.band == b
                      ? const Icon(CupertinoIcons.checkmark_alt,
                          color: Colors.black)
                      : null,
                ),
                const SizedBox(height: 6),
                Text(paletteFor(b).name,
                    style: TextStyle(
                        fontSize: 11,
                        color: state.band == b
                            ? Colors.white
                            : AirColors.textDim)),
              ],
            ),
          ),
      ],
    );
  }
}
