import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:biyahe_meter/core/theme/stock.dart';

/// Look of the app: a printed form (plain page, ruled lines, one ink) that
/// carries coloured tickets. See [Stock] and [Print] for the tickets.
///
/// Square-cut on purpose: paper has corners. Only controls are eased by
/// [corner] so they still read as something to press.
abstract final class AppTheme {
  static const corner = 5.0;

  static const _pageLight = Color(0xFFFFFFFF);
  static const _pageDark = Color(0xFF0A2822);
  static const _inkDark = Color(0xFFE4EFE8);

  static const _mutedLight = Color(0xFF4A6A62);
  static const _mutedDark = Color(0xFF9DBBB0);

  static const _ruleLight = Color(0xFFC9D6D0);
  static const _ruleDark = Color(0xFF2A5147);

  /// Rubber-stamp red: stop, and things you can't undo. Nothing else.
  static const stamp = Color(0xFFC2331D);
  static const _stampOnDark = Color(0xFFFF9480);

  static bool isDark(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark;

  static Color inkOf(BuildContext c) => Theme.of(c).colorScheme.onSurface;
  static Color mutedOf(BuildContext c) => isDark(c) ? _mutedDark : _mutedLight;
  static Color ruleOf(BuildContext c) => isDark(c) ? _ruleDark : _ruleLight;
  static Color dangerOf(BuildContext c) => isDark(c) ? _stampOnDark : stamp;

  /// [d], or nothing at all when the phone asks for less motion.
  static Duration motion(BuildContext c, Duration d) =>
      MediaQuery.disableAnimationsOf(c) ? Duration.zero : d;

  /// Stencil lettering, as on the sides of jeepneys and in the app's logo.
  /// For amounts and ride names; too heavy for sentences.
  static TextStyle stencil(double size, {Color? color}) => TextStyle(
    fontFamily: 'Saira Stencil One',
    fontSize: size,
    height: 1,
    // Centres the capitals in their line, in painters as well as widgets.
    leadingDistribution: TextLeadingDistribution.even,
    color: color,
  );

  static const tabular = [FontFeature.tabularFigures()];

  static final ThemeData lightTheme = _build(
    Brightness.light,
    page: _pageLight,
    ink: Print.bottle,
    muted: _mutedLight,
    rule: _ruleLight,
    danger: stamp,
    accent: Print.bottle,
    onAccent: Colors.white,
  );

  static final ThemeData darkTheme = _build(
    Brightness.dark,
    page: _pageDark,
    ink: _inkDark,
    muted: _mutedDark,
    rule: _ruleDark,
    danger: _stampOnDark,
    accent: Stock.yellow.color,
    onAccent: Print.bottle,
  );

  static ThemeData _build(
    Brightness brightness, {
    required Color page,
    required Color ink,
    required Color muted,
    required Color rule,
    required Color danger,
    required Color accent,
    required Color onAccent,
  }) {
    TextStyle t(double size, FontWeight w, double height, [Color? c]) =>
        TextStyle(fontSize: size, fontWeight: w, height: height, color: c ?? ink);

    final text = TextTheme(
      headlineMedium: t(28, FontWeight.w700, 1.15),
      titleLarge: t(21, FontWeight.w700, 1.2),
      titleMedium: t(17, FontWeight.w600, 1.3),
      titleSmall: t(15, FontWeight.w600, 1.3),
      bodyLarge: t(17, FontWeight.w400, 1.45),
      bodyMedium: t(15, FontWeight.w400, 1.45),
      bodySmall: t(14, FontWeight.w400, 1.4, muted),
      labelLarge: t(17, FontWeight.w600, 1.2),
      labelMedium: t(14, FontWeight.w500, 1.2),
      labelSmall: t(13, FontWeight.w500, 1.2, muted),
    );

    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      error: danger,
      onError: page,
      surface: page,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: muted,
      outlineVariant: rule,
      surfaceTint: Colors.transparent,
      surfaceContainerHighest: Color.lerp(page, ink, 0.08),
    );

    const square = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(corner)),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: page,
      canvasColor: page,
      fontFamily: 'Saira',
      textTheme: text,
      splashFactory: NoSplash.splashFactory,
      highlightColor: ink.withValues(alpha: 0.07),
      hoverColor: ink.withValues(alpha: 0.04),
      focusColor: ink.withValues(alpha: 0.10),
      dividerTheme: DividerThemeData(color: rule, thickness: 1, space: 1),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: page,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontFamily: 'Saira'),
        shape: Border(bottom: BorderSide(color: rule)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: page,
        elevation: 0,
        shape: const RoundedRectangleBorder(),
        modalBarrierColor: Colors.black.withValues(alpha: 0.45),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: page,
        elevation: 0,
        shape: square,
        titleTextStyle: text.titleLarge?.copyWith(fontFamily: 'Saira'),
        contentTextStyle: text.bodyMedium?.copyWith(fontFamily: 'Saira'),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle: text.titleSmall?.copyWith(
          fontFamily: 'Saira',
          color: page,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: square,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size(44, 44),
          textStyle: text.titleSmall?.copyWith(fontFamily: 'Saira'),
          shape: square,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: ink,
        selectionColor: ink.withValues(alpha: 0.2),
        selectionHandleColor: ink,
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: ink,
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 3,
        activeTrackColor: ink,
        inactiveTrackColor: rule,
        thumbColor: ink,
        overlayColor: ink.withValues(alpha: 0.12),
      ),
      visualDensity: VisualDensity.standard,
    );
  }
}
