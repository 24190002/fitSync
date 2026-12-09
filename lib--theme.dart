import 'package:flutter/material.dart';

/// The Fitbit Air band colours. The whole app takes its accent from the chosen one.
enum BandColor {
  mint('Mint', Color(0xFF9ADBD2), Color(0xFF7FE0CF), 'assets/bands/mint.png'),
  charcoal('Charcoal', Color(0xFF3A3F47), Color(0xFFD6DAE1), 'assets/bands/charcoal.png'),
  blue('Blue', Color(0xFF6F9BE0), Color(0xFF7FB0FF), 'assets/bands/blue.png'),
  coral('Coral', Color(0xFFFF5A5F), Color(0xFFFF7A70), 'assets/bands/coral.png'),
  amber('Amber', Color(0xFFB09878), Color(0xFFFF8A3D), 'assets/bands/amber.png');

  const BandColor(this.label, this.band, this.accent, this.image);

  /// Photo of this band, shown in the colour picker.
  final String image;

  /// The fabric colour, used when drawing the band.
  final Color band;

  /// The brighter colour used for highlights on a black screen.
  final Color accent;
  final String label;
}

class AirColors {
  static const bg = Color(0xFF000000);
  static const surface = Color(0xFF1C1C1E);
  static const surface2 = Color(0xFF2C2C2E);
  static const text = Color(0xFFF2F2F7);
  static const textDim = Color(0xFF8E8E93);
  static const steps = Color(0xFF64E3FF);

  /// Follows the band the person chose.
  static Color accent = BandColor.mint.accent;
}

const fontFamily = 'Poppins';

ThemeData buildTheme(Color accent) {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: fontFamily,
    scaffoldBackgroundColor: AirColors.bg,
    colorScheme: ColorScheme.dark(
      primary: accent,
      secondary: accent,
      surface: AirColors.surface,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AirColors.text,
      displayColor: AirColors.text,
      fontFamily: fontFamily,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF0B0B0C),
      indicatorColor: accent.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? accent : AirColors.surface2,
      ),
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}

/// A rounded dark card.
class AirCard extends StatelessWidget {
  const AirCard({super.key, required this.child, this.padding = const EdgeInsets.all(18)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: AirColors.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: child,
      );
}

/// Small grey section label.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
        child: Text(
          text.toUpperCase(),
          style: const TextStyle(
            color: AirColors.textDim,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.4,
          ),
        ),
      );
}
