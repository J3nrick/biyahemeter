import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Look of the app: the logo's navy, white and blue. Quiet, light screens
/// with one deep navy panel that carries the fare; cyan only for the road.
abstract final class AppTheme {
  /// Same navy as the launch screen, the splash and the app icon.
  static const navy = Color(0xFF060D20);

  /// The road in the logo, and METER above it. Only for the road itself (on
  /// the map, in the fare panel) and what is live.
  static const road = Color(0xFF2FB6F8);
  static const cyan = Color(0xFF41D1FF);

  /// Corners: panels and groups, then the things inside them.
  static const panel = 24.0, group = 20.0, control = 16.0;

  static const _pageLight = Color(0xFFF5F6F8);
  static const _pageDark = Color(0xFF0E1014);
  static const _cardLight = Color(0xFFFFFFFF);
  static const _cardDark = Color(0xFF181B22);
  static const _inkLight = Color(0xFF121417);
  static const _inkDark = Color(0xFFF3F4F6);
  static const _mutedLight = Color(0xFF5E6572);
  static const _mutedDark = Color(0xFF9CA3AF);
  static const _ruleLight = Color(0xFFE5E7EB);
  static const _ruleDark = Color(0xFF2A2F3A);
  static const _fillLight = Color(0xFFF1F3F7);
  static const _fillDark = Color(0xFF252A36);
  static const _accentLight = Color(0xFF1F4B99);
  static const _accentDark = Color(0xFF7AA2E3);
  static const _dangerLight = Color(0xFFB42318);
  static const _dangerDark = Color(0xFFFF8A84);

  /// The main button: the brand blue, a step brighter at night.
  static const _actionDark = Color(0xFF2E63BE);

  static bool isDark(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark;

  static T _by<T>(BuildContext c, T light, T dark) => isDark(c) ? dark : light;

  static Color inkOf(BuildContext c) => _by(c, _inkLight, _inkDark);
  static Color mutedOf(BuildContext c) => _by(c, _mutedLight, _mutedDark);
  static Color ruleOf(BuildContext c) => _by(c, _ruleLight, _ruleDark);
  static Color cardOf(BuildContext c) => _by(c, _cardLight, _cardDark);

  /// Quiet fill for things to press or type in, on a white (or dark) card.
  static Color fillOf(BuildContext c) => _by(c, _fillLight, _fillDark);
  static Color accentOf(BuildContext c) => _by(c, _accentLight, _accentDark);
  static Color actionOf(BuildContext c) => _by(c, _accentLight, _actionDark);
  static Color dangerOf(BuildContext c) => _by(c, _dangerLight, _dangerDark);
  static Color dangerFillOf(BuildContext c) =>
      _by(c, const Color(0xFFFCECEA), const Color(0xFF3A2024));

  /// Soft lift for the few things that float over the map.
  static List<BoxShadow> liftOf(BuildContext c) => [
    BoxShadow(
      color: navy.withValues(alpha: _by(c, 0.06, 0.30)),
      blurRadius: 2,
      offset: const Offset(0, 1),
    ),
    BoxShadow(
      color: navy.withValues(alpha: _by(c, 0.14, 0.45)),
      blurRadius: 22,
      offset: const Offset(0, 8),
    ),
  ];

  /// [d], or nothing at all when the phone asks for less motion.
  static Duration motion(BuildContext c, Duration d) =>
      MediaQuery.disableAnimationsOf(c) ? Duration.zero : d;

  /// Amounts: Inter's display cut, set tight, every digit equally wide.
  static TextStyle figure(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w600,
  }) => TextStyle(
    fontFamily: 'Inter Display',
    fontSize: size,
    height: 1,
    fontWeight: weight,
    letterSpacing: size * -0.035,
    leadingDistribution: TextLeadingDistribution.even,
    fontFeatures: tabular,
    color: color,
  );

  static const tabular = [FontFeature.tabularFigures()];

  static final ThemeData lightTheme = _build(
    Brightness.light,
    page: _pageLight,
    card: _cardLight,
    ink: _inkLight,
    muted: _mutedLight,
    rule: _ruleLight,
    fill: _fillLight,
    danger: _dangerLight,
    accent: _accentLight,
  );

  static final ThemeData darkTheme = _build(
    Brightness.dark,
    page: _pageDark,
    card: _cardDark,
    ink: _inkDark,
    muted: _mutedDark,
    rule: _ruleDark,
    fill: _fillDark,
    danger: _dangerDark,
    accent: _accentDark,
  );

  static ThemeData _build(
    Brightness brightness, {
    required Color page,
    required Color card,
    required Color ink,
    required Color muted,
    required Color rule,
    required Color fill,
    required Color danger,
    required Color accent,
  }) {
    // Inter gets loose as it grows, so bigger sizes are drawn in closer.
    TextStyle t(
      double size,
      FontWeight w,
      double height, {
      Color? c,
      double tight = 0,
      String family = 'Inter',
    }) => TextStyle(
      fontFamily: family,
      fontSize: size,
      fontWeight: w,
      height: height,
      letterSpacing: size * -tight,
      color: c ?? ink,
    );

    const w4 = FontWeight.w400, w5 = FontWeight.w500, w6 = FontWeight.w600;
    final text = TextTheme(
      headlineMedium: t(30, w6, 1.15, tight: .028, family: 'Inter Display'),
      titleLarge: t(20, w6, 1.25, tight: .018, family: 'Inter Display'),
      titleMedium: t(16, w5, 1.3, tight: .010),
      titleSmall: t(15, w6, 1.3, tight: .008),
      bodyLarge: t(16, w4, 1.5, tight: .010),
      bodyMedium: t(15, w4, 1.45, tight: .006),
      bodySmall: t(13.5, w4, 1.4, c: muted),
      labelLarge: t(17, w6, 1.2, tight: .012),
      labelMedium: t(14, w5, 1.2, tight: .004),
      labelSmall: t(13, w5, 1.2, c: muted),
    );

    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: brightness == Brightness.light ? Colors.white : navy,
      secondary: accent,
      onSecondary: brightness == Brightness.light ? Colors.white : navy,
      error: danger,
      onError: card,
      surface: card,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: muted,
      outlineVariant: rule,
      surfaceTint: Colors.transparent,
      surfaceContainerHighest: fill,
    );

    const round = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(control)),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: page,
      canvasColor: page,
      fontFamily: 'Inter',
      textTheme: text,
      splashFactory: NoSplash.splashFactory,
      highlightColor: ink.withValues(alpha: 0.05),
      hoverColor: ink.withValues(alpha: 0.03),
      focusColor: ink.withValues(alpha: 0.08),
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
        centerTitle: true,
        titleTextStyle: t(17, w6, 1.2, tight: .012),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: brightness == Brightness.light ? page : card,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        modalBarrierColor: navy.withValues(alpha: 0.5),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(group)),
        ),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium?.copyWith(color: muted),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: navy,
        contentTextStyle: text.titleSmall?.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: round,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          minimumSize: const Size(44, 44),
          textStyle: text.titleSmall,
          shape: round,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: 0.22),
        selectionHandleColor: accent,
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: accent,
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: accent,
        inactiveTrackColor: rule,
        thumbColor: accent,
        overlayColor: accent.withValues(alpha: 0.12),
      ),
      visualDensity: VisualDensity.standard,
    );
  }
}
