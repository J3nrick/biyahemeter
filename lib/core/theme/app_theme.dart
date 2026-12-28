import 'package:flutter/material.dart';

/// BiyaheMeter design tokens — light & dark.
/// Business logic must never hardcode these; use Theme.of(context).
class AppTheme {
  AppTheme._();

  // ── Brand tokens (legacy aliases kept for existing callers) ──
  static const Color gold = Color(0xFFFFB800);
  static const Color cardBg = Color(0x33FFFFFF);
  static const Color cardBorder = Color(0x22FFFFFF);

  // ── Light palette (restrained: neutrals + one accent + danger) ──
  static const Color lightBackground = Color(0xFFF5F6F8);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightAccent = Color(0xFF1F4B99);
  static const Color lightSuccess = Color(0xFF1F4B99); // aligned with accent
  static const Color lightWarning = Color(0xFF5B6472); // neutral, not amber
  static const Color lightDanger = Color(0xFFB42318);
  static const Color lightOnSurface = Color(0xFF121417);
  static const Color lightOnSurfaceMuted = Color(0xFF636A77); // ≥4.5:1 on bg
  static const Color lightBorder = Color(0xFFE5E7EB);
  // ≥3:1 against surfaces, for checkbox/radio outlines.
  static const Color lightControlBorder = Color(0xFF868FA0);

  // ── Dark palette ──
  static const Color darkBackground = Color(0xFF0E1014);
  static const Color darkCard = Color(0xFF181B22);
  static const Color darkAccent = Color(0xFF7AA2E3);
  static const Color darkSuccess = Color(0xFF7AA2E3); // aligned with accent
  static const Color darkWarning = Color(0xFF9AA3B2); // neutral
  static const Color darkDanger = Color(0xFFE35D5D);
  static const Color darkOnSurface = Color(0xFFF3F4F6);
  static const Color darkOnSurfaceMuted = Color(0xFF9CA3AF);
  static const Color darkBorder = Color(0xFF2A2F3A);
  static const Color darkControlBorder = Color(0xFF6B7385);

  static TextTheme _textTheme(Brightness brightness) {
    final base = brightness == Brightness.dark ? darkOnSurface : lightOnSurface;
    final muted =
        brightness == Brightness.dark ? darkOnSurfaceMuted : lightOnSurfaceMuted;

    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 40,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.2,
        color: base,
        height: 1.05,
      ),
      displayMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        color: base,
        height: 1.1,
      ),
      headlineLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: base,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: base,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: base,
      ),
      titleMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: base,
      ),
      titleSmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: base,
      ),
      bodyLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: base,
        height: 1.45,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: base,
        height: 1.4,
      ),
      bodySmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: muted,
        height: 1.35,
      ),
      labelLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: base,
      ),
      labelMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: muted,
      ),
      labelSmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: muted,
      ),
    );
  }

  /// Orbitron for fare / meter numerals with HIG tabular figures.
  static TextStyle fareStyle({
    required Brightness brightness,
    double fontSize = 40,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
  }) {
    final fallback =
        brightness == Brightness.dark ? darkOnSurface : lightOnSurface;
    return TextStyle(
      fontFamily: 'Orbitron',
      // Orbitron has no ₱; without this the web build downloads a font for it.
      fontFamilyFallback: const ['Inter'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: -0.8,
      height: 1.0,
      color: color ?? fallback,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }


  static Color successOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkSuccess
          : lightSuccess;

  static Color warningOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkWarning
          : lightWarning;

  static Color dangerOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkDanger
          : lightDanger;

  static Color mutedOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkOnSurfaceMuted
          : lightOnSurfaceMuted;

  static Color borderOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkBorder
          : lightBorder;

  /// [base] normally; zero when the OS/browser asks for reduced motion.
  static Duration motion(BuildContext context, Duration base) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : base;

  /// Outline for unselected checkboxes; dividers are too faint for controls.
  static Color controlBorderOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkControlBorder
          : lightControlBorder;

  static List<BoxShadow> softShadow(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
        blurRadius: 16,
        offset: const Offset(0, 6),
      ),
    ];
  }

  static ThemeData get lightTheme {
    final scheme = ColorScheme.light(
      primary: lightAccent,
      onPrimary: Colors.white,
      secondary: lightSuccess,
      onSecondary: Colors.white,
      tertiary: lightWarning,
      error: lightDanger,
      onError: Colors.white,
      surface: lightCard,
      onSurface: lightOnSurface,
      surfaceContainerHighest: const Color(0xFFE8ECF4),
      outline: lightBorder,
      outlineVariant: const Color(0xFFCBD5E1),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: lightBackground,
      cardColor: lightCard,
      dividerColor: lightBorder,
      textTheme: _textTheme(Brightness.light),
      iconTheme: const IconThemeData(color: lightOnSurface, size: 22),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      appBarTheme: AppBarTheme(
        scrolledUnderElevation: 0,
        backgroundColor: lightBackground,
        foregroundColor: lightOnSurface,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
        fontFamily: 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: lightOnSurface,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return lightOnSurfaceMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return lightAccent;
          return lightBorder;
        }),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: lightCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  static ThemeData get darkTheme {
    final scheme = ColorScheme.dark(
      primary: darkAccent,
      onPrimary: darkBackground,
      secondary: darkSuccess,
      onSecondary: darkBackground,
      tertiary: darkWarning,
      error: darkDanger,
      onError: Colors.white,
      surface: darkCard,
      onSurface: darkOnSurface,
      surfaceContainerHighest: const Color(0xFF252A36),
      outline: darkBorder,
      outlineVariant: const Color(0xFF3A4254),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: darkBackground,
      cardColor: darkCard,
      dividerColor: darkBorder,
      textTheme: _textTheme(Brightness.dark),
      iconTheme: const IconThemeData(color: darkOnSurface, size: 22),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      appBarTheme: AppBarTheme(
        scrolledUnderElevation: 0,
        backgroundColor: darkBackground,
        foregroundColor: darkOnSurface,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
        fontFamily: 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: darkOnSurface,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return darkOnSurfaceMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return darkAccent;
          return darkBorder;
        }),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
