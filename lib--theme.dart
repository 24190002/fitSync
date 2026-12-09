import 'package:flutter/material.dart';

/// The four official Fitbit Air band colours. The whole app is tinted from
/// whichever one is selected.
enum BandColor { obsidian, fog, lavender, berry }

class AirPalette {
  const AirPalette({
    required this.name,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.accent,
  });
  final String name;
  final Color bg;
  final Color surface;
  final Color surface2;
  final Color accent;
}

const _palettes = <BandColor, AirPalette>{
  BandColor.obsidian: AirPalette(
    name: 'Obsidian',
    bg: Color(0xFF0A0B0D),
    surface: Color(0xFF16181B),
    surface2: Color(0xFF25282C),
    accent: Color(0xFF3DD6F5),
  ),
  BandColor.fog: AirPalette(
    name: 'Fog',
    bg: Color(0xFF0D1217),
    surface: Color(0xFF171E26),
    surface2: Color(0xFF232C36),
    accent: Color(0xFFBFD0E4),
  ),
  BandColor.lavender: AirPalette(
    name: 'Lavender',
    bg: Color(0xFF110D1A),
    surface: Color(0xFF1B1626),
    surface2: Color(0xFF2A2237),
    accent: Color(0xFFB9A0FF),
  ),
  BandColor.berry: AirPalette(
    name: 'Berry',
    bg: Color(0xFF1A0C11),
    surface: Color(0xFF251319),
    surface2: Color(0xFF35202A),
    accent: Color(0xFFFF7A8C),
  ),
};

AirPalette paletteFor(BandColor b) => _palettes[b]!;

/// Holds the palette currently in use. Changed only by AppState.
class AirTheme {
  static BandColor band = BandColor.obsidian;
  static AirPalette get pal => _palettes[band]!;
}

class AirColors {
  static Color get bg => AirTheme.pal.bg;
  static Color get surface => AirTheme.pal.surface;
  static Color get surface2 => AirTheme.pal.surface2;
  static Color get accent => AirTheme.pal.accent;

  /// Text colour that reads on top of the accent colour.
  static Color get onAccent => Colors.black;

  static const textDim = Color(0xFF9B9BA6);
  static const good = Color(0xFF34D399);
  static const warn = Color(0xFFFFB74D);
}

const kFont = 'Sora';

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: kFont,
  );
  final c = AirColors.accent;
  return base.copyWith(
    scaffoldBackgroundColor: AirColors.bg,
    colorScheme: ColorScheme.dark(
      primary: c,
      onPrimary: AirColors.onAccent,
      secondary: c,
      surface: AirColors.surface,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: kFont,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c : AirColors.surface2,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AirColors.bg.withValues(alpha: 0.9),
      indicatorColor: c.withValues(alpha: 0.22),
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(
            fontFamily: kFont, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AirColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
  );
}

/// Rounded translucent card used across screens.
class AirCard extends StatelessWidget {
  const AirCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    return Material(
      color: color ?? AirColors.surface.withValues(alpha: 0.88),
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: padding ?? const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Small grey caps label above a group of settings.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            color: AirColors.accent,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      );
}

/// Primary pill button used everywhere.
class AirButton extends StatelessWidget {
  const AirButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.outlined = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 10)],
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      ],
    );
    if (outlined) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AirColors.accent,
          side: BorderSide(color: AirColors.accent.withValues(alpha: 0.6)),
          minimumSize: const Size.fromHeight(54),
          shape: shape,
        ),
        child: child,
      );
    }
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AirColors.accent,
        foregroundColor: AirColors.onAccent,
        disabledBackgroundColor: AirColors.surface2,
        minimumSize: const Size.fromHeight(54),
        shape: shape,
      ),
      child: child,
    );
  }
}

String pulseLabel(int n) {
  switch (n) {
    case 1:
      return 'One pulse';
    case 2:
      return 'Two pulses';
    case 3:
      return 'Three pulses';
    case 4:
      return 'Four pulses';
    case 5:
      return 'Five pulses';
    default:
      return '$n pulses';
  }
}

/// 22 * 60 + 30 -> "10:30 PM".
String fmtMinutes(int m) {
  final h24 = (m ~/ 60) % 24;
  final min = m % 60;
  final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
  final ap = h24 < 12 ? 'AM' : 'PM';
  return '$h12:${min.toString().padLeft(2, '0')} $ap';
}

String fmtTime(DateTime t) => fmtMinutes(t.hour * 60 + t.minute);
