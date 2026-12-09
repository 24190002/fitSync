import 'dart:async';

import 'package:fitbit_air/fitbit_air.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'device_screen.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';
import 'rules_screen.dart';
import 'services.dart';
import 'splash_screen.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AirRingApp());
}

// ======================================================================
// Background worker. The relay service starts this in its own engine (no
// screen) and it is the only place that talks to the Air while the relay runs.
// ======================================================================

class _Serial {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() job) {
    final done = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        done.complete(await job());
      } catch (e, s) {
        done.completeError(e, s);
      }
    });
    return done.future;
  }
}

@pragma('vm:entry-point')
Future<void> airRingRelay() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('air_ring/worker');
  final queue = _Serial();
  var stopped = false;

  channel.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'close':
        stopped = true;
        unawaited(FitbitAir.stopRing().catchError((Object _) {}));
        unawaited(FitbitAir.keepLinkWarm(false).catchError((Object _) {}));
        return null;

      case 'stopRing':
        // Not queued: it has to reach a ring that is running right now.
        stopped = true;
        await FitbitAir.stopRing().catchError((Object _) {});
        return null;

      case 'buzz':
        final buzzArgs = Map<String, Object?>.from(call.arguments as Map);
        final buzzPulses = (buzzArgs['pulses'] as num?)?.toInt() ?? 1;
        final expiresAt = (buzzArgs['expiresAt'] as num?)?.toInt() ?? 0;
        return queue.run(() async {
          if (expiresAt > 0 && DateTime.now().millisecondsSinceEpoch > expiresAt) {
            return <String, Object?>{'status': 'expired'};
          }
          try {
            await performBuzz(buzzPulses);
            return <String, Object?>{'status': 'completed'};
          } on FitbitAirException catch (e) {
            return <String, Object?>{'status': 'failed', 'errorCode': e.code};
          }
        });

      case 'callRing':
        final callArgs = Map<String, Object?>.from(call.arguments as Map);
        final style = (callArgs['style'] as String?) ?? 'heartbeat';
        stopped = false;
        return queue.run(() async {
          // The call may already be over by the time this starts.
          if (stopped) return <String, Object?>{'status': 'expired'};
          var pulses = 0;
          try {
            if (style == 'steady') {
              final r = await FitbitAir.ring(
                gap: const Duration(milliseconds: 700),
                maximum: const Duration(seconds: 60),
              );
              pulses = r.pulses;
            } else {
              final end = DateTime.now().add(const Duration(seconds: 60));
              while (!stopped && DateTime.now().isBefore(end)) {
                final r = await FitbitAir.ring(
                  pulses: 2,
                  gap: const Duration(milliseconds: 300),
                );
                pulses += r.pulses;
                if (stopped) break;
                await Future<void>.delayed(const Duration(milliseconds: 700));
              }
            }
            return <String, Object?>{'status': 'completed', 'pulses': pulses};
          } on FitbitAirException catch (e) {
            return <String, Object?>{'status': 'failed', 'errorCode': e.code};
          }
        });

      case 'ring':
        final ringArgs = Map<String, Object?>.from(call.arguments as Map);
        stopped = false;
        return queue.run(() async {
          if (stopped) return <String, Object?>{'status': 'expired'};
          try {
            final r = await FitbitAir.ring(
              gap: Duration(milliseconds: (ringArgs['gapMillis'] as num?)?.toInt() ?? 800),
              maximum: Duration(milliseconds: (ringArgs['maxMillis'] as num?)?.toInt() ?? 30000),
            );
            return <String, Object?>{'status': 'completed', 'pulses': r.pulses};
          } on FitbitAirException catch (e) {
            return <String, Object?>{'status': 'failed', 'errorCode': e.code};
          }
        });

      case 'readBattery':
        return queue.run(() async {
          try {
            final b = await FitbitAir.readBattery();
            return <String, Object?>{'percent': b.percent, 'onCharger': b.onCharger};
          } on FitbitAirException catch (e) {
            throw PlatformException(code: e.code, message: e.message);
          }
        });
    }
    throw MissingPluginException();
  });

  // Commands then reuse an open link and start sooner.
  try {
    await FitbitAir.keepLinkWarm(true);
  } on FitbitAirException {
    // Commands still work with a fresh connection each time.
  }
  await channel.invokeMethod<void>('ready');
}

// ======================================================================
// The app
// ======================================================================

class AirRingApp extends StatefulWidget {
  const AirRingApp({super.key});

  @override
  State<AirRingApp> createState() => _AirRingAppState();
}

class _AirRingAppState extends State<AirRingApp> {
  final state = AppState();
  bool splashDone = false;

  @override
  void initState() {
    super.initState();
    state.init();
  }

  @override
  void dispose() {
    state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'Air Ring',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(state.accent),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            child: !splashDone || !state.loaded
                ? SplashScreen(
                    key: const ValueKey('splash'),
                    onDone: () => setState(() => splashDone = true),
                  )
                : state.onboarded
                    ? Shell(key: const ValueKey('shell'), state: state)
                    : OnboardingScreen(key: const ValueKey('onboarding'), state: state),
          ),
        ),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.state});
  final AppState state;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final pages = [
      HomeScreen(state: state),
      RulesScreen(state: state),
      DeviceScreen(state: state),
    ];
    final accent = state.accent;
    return Scaffold(
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(CupertinoIcons.house),
            selectedIcon: Icon(CupertinoIcons.house_fill, color: accent),
            label: 'Home',
          ),
          NavigationDestination(
            icon: const Icon(CupertinoIcons.slider_horizontal_3),
            selectedIcon: Icon(CupertinoIcons.slider_horizontal_3, color: accent),
            label: 'Rules',
          ),
          NavigationDestination(
            icon: const Icon(CupertinoIcons.dot_radiowaves_left_right),
            selectedIcon: Icon(CupertinoIcons.dot_radiowaves_left_right, color: accent),
            label: 'Device',
          ),
        ],
      ),
    );
  }
}
