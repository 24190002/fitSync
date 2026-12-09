import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'device_screen.dart';
import 'home_screen.dart';
import 'rules_screen.dart';
import 'services.dart';
import 'splash_screen.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AirRingApp());
}

class AirRingApp extends StatelessWidget {
  const AirRingApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Air Ring',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const Root(),
      );
}

/// Shows the Fitbit Air splash once, then the app.
class Root extends StatefulWidget {
  const Root({super.key});

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  bool splashDone = false;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        child: splashDone
            ? const Shell(key: ValueKey('shell'))
            : SplashScreen(
                key: const ValueKey('splash'),
                onDone: () => setState(() => splashDone = true),
              ),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final state = AppState();
  int tab = 0;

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
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(state: state),
      RulesScreen(state: state),
      DeviceScreen(state: state),
    ];
    return Scaffold(
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(CupertinoIcons.chart_pie_fill),
            selectedIcon:
                Icon(CupertinoIcons.chart_pie_fill, color: AirColors.move),
            label: 'Rings',
          ),
          NavigationDestination(
            icon: Icon(CupertinoIcons.slider_horizontal_3),
            selectedIcon: Icon(CupertinoIcons.slider_horizontal_3,
                color: AirColors.exercise),
            label: 'Rules',
          ),
          NavigationDestination(
            icon: Icon(CupertinoIcons.dot_radiowaves_left_right),
            selectedIcon: Icon(CupertinoIcons.dot_radiowaves_left_right,
                color: AirColors.steps),
            label: 'Device',
          ),
        ],
      ),
    );
  }
}
