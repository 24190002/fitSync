import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'device_screen.dart';
import 'find_air_screen.dart';
import 'home_screen.dart';
import 'onboarding.dart';
import 'pulse_background.dart';
import 'rules_screen.dart';
import 'services.dart';
import 'splash_screen.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AirRingApp());
}

class AirRingApp extends StatefulWidget {
  const AirRingApp({super.key});

  @override
  State<AirRingApp> createState() => _AirRingAppState();
}

class _AirRingAppState extends State<AirRingApp> {
  final state = AppState();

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
          theme: buildTheme(),
          home: Root(state: state),
        ),
      );
}

/// Splash first, then setup (first run only), then the app.
class Root extends StatefulWidget {
  const Root({super.key, required this.state});
  final AppState state;

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  bool splashDone = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    Widget page;
    if (!splashDone) {
      page = SplashScreen(
        key: const ValueKey('splash'),
        onDone: () => setState(() => splashDone = true),
      );
    } else if (!s.ready) {
      page = Scaffold(
        key: const ValueKey('wait'),
        backgroundColor: AirColors.bg,
        body: const Center(child: CircularProgressIndicator()),
      );
    } else if (!s.onboarded) {
      page = OnboardingScreen(key: const ValueKey('setup'), state: s);
    } else {
      page = Shell(key: const ValueKey('shell'), state: s);
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      child: page,
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.state});
  final AppState state;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    // Pick up permission changes made in Android settings.
    if (st == AppLifecycleState.resumed) widget.state.refreshPermissions();
  }

  void _find() => Navigator.of(context).push(
        MaterialPageRoute<void>(
            builder: (_) => FindAirScreen(state: widget.state)),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final pages = [
      HomeScreen(
        state: s,
        onOpenRules: () => setState(() => tab = 1),
        onFindAir: _find,
      ),
      RulesScreen(state: s),
      DeviceScreen(state: s, onFindAir: _find),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PulseBackground(
        child: SafeArea(child: pages[tab]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(CupertinoIcons.bell),
            selectedIcon: Icon(CupertinoIcons.bell_fill),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(CupertinoIcons.slider_horizontal_3),
            selectedIcon: Icon(CupertinoIcons.slider_horizontal_3),
            label: 'Rules',
          ),
          NavigationDestination(
            icon: Icon(CupertinoIcons.dot_radiowaves_left_right),
            selectedIcon: Icon(CupertinoIcons.dot_radiowaves_left_right),
            label: 'Device',
          ),
        ],
      ),
    );
  }
}
