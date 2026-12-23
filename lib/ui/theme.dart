import 'package:material_ui/material_ui.dart';

/// Marigold, leaf and kolam red, carried over from the prototype.
abstract final class Palette {
  static const Color marigold = Color(0xFFFFD23F);
  static const Color panel = Color(0xFFFFFCF4);
  static const Color ink = Color(0xFF2B1D00);
  static const Color soft = Color(0xFF6B5310);
  static const Color leaf = Color(0xFF1F6F50);
  static const Color leafDark = Color(0xFF14523A);
  static const Color kolam = Color(0xFFE63946);
  static const Color line = Color(0xFFF1DDA0);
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

/// The backdrop's colours. Two moods are drawn while the new look is
/// chosen; the one that is picked stays.
class Skin {
  const Skin({
    required this.top,
    required this.middle,
    required this.bottom,
    required this.hillBack,
    required this.hillFront,
    required this.dots,
  });

  final Color top;
  final Color middle;
  final Color bottom;
  final Color hillBack;
  final Color hillFront;

  /// Kolam dots scattered over the sky.
  final Color dots;

  static const Skin sky = Skin(
    top: Color(0xFF8ED8FF),
    middle: Color(0xFFCFF0FF),
    bottom: Color(0xFFFFF6DC),
    hillBack: Color(0xFFB8E7B0),
    hillFront: Color(0xFF8FD694),
    dots: Color(0x66FFFFFF),
  );

  static const Skin sunset = Skin(
    top: Color(0xFFFFC94D),
    middle: Color(0xFFFFE29A),
    bottom: Color(0xFFFFF3E0),
    hillBack: Color(0xFFFFCBA4),
    hillFront: Color(0xFFFFB085),
    dots: Color(0x80FFFFFF),
  );
}

/// The mood the app is drawn in.
Skin skin = Skin.sky;

/// A soft drop shadow tinted by [color], for cards that float.
List<BoxShadow> softShadow([Color color = const Color(0xFF6B5310)]) => [
  BoxShadow(
    color: color.withValues(alpha: 0.18),
    blurRadius: 18,
    offset: const Offset(0, 8),
  ),
  BoxShadow(
    color: color.withValues(alpha: 0.10),
    blurRadius: 3,
    offset: const Offset(0, 2),
  ),
];

/// Makes [c] lighter (positive [amount]) or darker (negative).
Color shade(Color c, double amount) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0)).toColor();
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
    scaffoldBackgroundColor: skin.bottom,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PopPageTransitions(),
        TargetPlatform.iOS: PopPageTransitions(),
        TargetPlatform.linux: PopPageTransitions(),
        TargetPlatform.macOS: PopPageTransitions(),
        TargetPlatform.windows: PopPageTransitions(),
      },
    ),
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
        side: BorderSide(color: Palette.ink.withValues(alpha: 0.12), width: 2),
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

/// New screens grow up from the middle with a little bounce and fade in,
/// like a bubble popping open.
class PopPageTransitions extends PageTransitionsBuilder {
  const PopPageTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final grow = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.6, curve: Curves.easeOut),
    );
    final behind = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
    );
    return ScaleTransition(
      scale: Tween(begin: 1.0, end: 0.94).animate(behind),
      child: FadeTransition(
        opacity: fade,
        child: ScaleTransition(
          scale: Tween(begin: 0.9, end: 1.0).animate(grow),
          child: child,
        ),
      ),
    );
  }
}
