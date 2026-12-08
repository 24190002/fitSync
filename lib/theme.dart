import 'package:flutter/material.dart';

/// Black + neon ring palette.
class AirColors {
  static const bg = Color(0xFF000000);
  static const surface = Color(0xFF1C1C1E);
  static const surface2 = Color(0xFF2C2C2E);
  static const textDim = Color(0xFF8E8E93);

  static const move = Color(0xFFFF2D55); // red-pink
  static const exercise = Color(0xFFA6FF00); // lime
  static const steps = Color(0xFF00E5FF); // cyan
  static const heart = Color(0xFFFF453A);
  static const sleep = Color(0xFFBF5AF2);
}

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: AirColors.bg,
    colorScheme: base.colorScheme.copyWith(
      primary: AirColors.steps,
      surface: AirColors.surface,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AirColors.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? AirColors.exercise
            : AirColors.surface2,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF0B0B0C),
      indicatorColor: AirColors.surface2,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

/// Rounded dark card used across screens.
class AirCard extends StatelessWidget {
  const AirCard({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding ?? const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AirColors.surface,
          borderRadius: BorderRadius.circular(22),
        ),
        child: child,
      );
}
