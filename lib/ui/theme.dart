import 'package:material_ui/material_ui.dart';

/// Marigold, leaf and kolam red, carried over from the prototype.
abstract final class Palette {
  static const Color marigold = Color(0xFFFFD23F);
  static const Color panel = Color(0xFFFFF8DF);
  static const Color ink = Color(0xFF2B1D00);
  static const Color soft = Color(0xFF6B5310);
  static const Color leaf = Color(0xFF1F6F50);
  static const Color leafDark = Color(0xFF14523A);
  static const Color kolam = Color(0xFFE63946);
  static const Color line = Color(0xFFE9C24A);
  static const Color sky = Color(0xFF8FD3FF);
  static const Color grass = Color(0xFF5FBF6F);
  static const Color rightBg = Color(0xFFD9F5E7);
  static const List<Color> petals = [
    Color(0xFFE63946),
    Color(0xFFFF8FAB),
    Color(0xFFFFB703),
    Color(0xFF8338EC),
    Color(0xFFFB5607),
    Color(0xFF3A86FF),
  ];
}

const String fontLatin = 'Baloo';
const String fontTamil = 'BalooTamil';

/// Noto Color Emoji, cut down to the emoji the app uses, so old phones show
/// them too.
const String fontEmoji = 'KidEmoji';
const List<String> fontFallback = [fontTamil, fontEmoji];

/// Style for big Tamil letters, used on screen and for tracing masks so the
/// child traces exactly what they see.
TextStyle glyphStyle(double size, {Color color = Palette.ink}) => TextStyle(
  fontFamily: fontTamil,
  fontFamilyFallback: const [fontLatin, fontEmoji],
  fontWeight: FontWeight.w800,
  fontSize: size,
  height: 1.2,
  color: color,
);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.leaf,
    primary: Palette.leaf,
    secondary: Palette.kolam,
    surface: Palette.panel,
    onSurface: Palette.ink,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.marigold,
    fontFamily: fontLatin,
    fontFamilyFallback: fontFallback,
    textTheme: const TextTheme(
      headlineLarge: TextStyle(fontWeight: FontWeight.w800, color: Palette.ink),
      headlineMedium: TextStyle(
        fontWeight: FontWeight.w800,
        color: Palette.ink,
      ),
      titleLarge: TextStyle(fontWeight: FontWeight.w800, color: Palette.ink),
      titleMedium: TextStyle(fontWeight: FontWeight.w700, color: Palette.ink),
      bodyLarge: TextStyle(
        fontWeight: FontWeight.w700,
        color: Palette.ink,
        fontSize: 18,
      ),
      bodyMedium: TextStyle(
        fontWeight: FontWeight.w700,
        color: Palette.ink,
        fontSize: 16,
      ),
      bodySmall: TextStyle(
        fontWeight: FontWeight.w700,
        color: Palette.soft,
        fontSize: 14,
      ),
      labelLarge: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.leaf,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: fontLatin,
          fontFamilyFallback: fontFallback,
          fontWeight: FontWeight.w800,
          fontSize: 18,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.ink,
        backgroundColor: Palette.panel,
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        side: const BorderSide(color: Palette.ink, width: 3),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: fontLatin,
          fontFamilyFallback: fontFallback,
          fontWeight: FontWeight.w800,
          fontSize: 18,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : Palette.soft,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Palette.leaf : Palette.panel,
      ),
    ),
  );
}
