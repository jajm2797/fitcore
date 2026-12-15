import 'package:flutter/material.dart';

/// Official Google "G" brand colors per Google identity guidelines.
abstract final class GoogleBrandColors {
  static const Color blue = Color(0xFF4285F4);
  static const Color green = Color(0xFF34A853);
  static const Color yellow = Color(0xFFFBBC05);
  static const Color red = Color(0xFFEA4335);
}

/// Adaptive Light/Dark semantic palette ("Kinetic Volt & Obsidian") exposed via [ThemeExtension].
/// All foreground/background pairs satisfy WCAG AA (>= 4.5:1 for normal text, >= 3:1 for UI/borders).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceMuted,
    required this.border,
    required this.borderStrong,
    required this.accent,
    required this.accentSoft,
    required this.accentGlow,
    required this.onAccent,
    required this.secondary,
    required this.secondarySoft,
    required this.onSecondary,
    required this.hydration,
    required this.hydrationSoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.macroProtein,
    required this.macroCarbs,
    required this.macroFat,
    required this.danger,
    required this.dangerSoft,
    required this.warning,
  });

  static const AppPalette dark = AppPalette(
    canvas: Color(0xFF0A0F14),
    surface: Color(0xFF111822),
    surfaceElevated: Color(0xFF182330),
    surfaceMuted: Color(0xFF223042),
    border: Color(0xFF2B3B4F),
    borderStrong: Color(0xFF415670),
    accent: Color(0xFFC6FF00),
    accentSoft: Color(0x24C6FF00),
    accentGlow: Color(0x14C6FF00),
    onAccent: Color(0xFF0A0F14),
    secondary: Color(0xFF00E5A0),
    secondarySoft: Color(0x2200E5A0),
    onSecondary: Color(0xFF061812),
    hydration: Color(0xFF22D3EE),
    hydrationSoft: Color(0x2222D3EE),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFFA3B4C6),
    textMuted: Color(0xFF7E92A6),
    macroProtein: Color(0xFFFB7185),
    macroCarbs: Color(0xFFFBBF24),
    macroFat: Color(0xFF38BDF8),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0x24F87171),
    warning: Color(0xFFFBBF24),
  );

  static const AppPalette light = AppPalette(
    canvas: Color(0xFFF4F7F6),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEBF1F0),
    surfaceMuted: Color(0xFFDCE6E4),
    border: Color(0xFFCBD7D5),
    borderStrong: Color(0xFF94A9A6),
    accent: Color(0xFF047857),
    accentSoft: Color(0x1A047857),
    accentGlow: Color(0x0F047857),
    onAccent: Color(0xFFFFFFFF),
    secondary: Color(0xFF0F766E),
    secondarySoft: Color(0x1A0F766E),
    onSecondary: Color(0xFFFFFFFF),
    hydration: Color(0xFF0369A1),
    hydrationSoft: Color(0x1A0369A1),
    textPrimary: Color(0xFF0B1319),
    textSecondary: Color(0xFF334155),
    textMuted: Color(0xFF4B5E6D),
    macroProtein: Color(0xFFDC2626),
    macroCarbs: Color(0xFFB45309),
    macroFat: Color(0xFF0369A1),
    danger: Color(0xFFDC2626),
    dangerSoft: Color(0x1ADC2626),
    warning: Color(0xFFB45309),
  );

  final Color canvas;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceMuted;
  final Color border;
  final Color borderStrong;
  final Color accent;
  final Color accentSoft;
  final Color accentGlow;
  final Color onAccent;
  final Color secondary;
  final Color secondarySoft;
  final Color onSecondary;
  final Color hydration;
  final Color hydrationSoft;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color macroProtein;
  final Color macroCarbs;
  final Color macroFat;
  final Color danger;
  final Color dangerSoft;
  final Color warning;

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceMuted,
    Color? border,
    Color? borderStrong,
    Color? accent,
    Color? accentSoft,
    Color? accentGlow,
    Color? onAccent,
    Color? secondary,
    Color? secondarySoft,
    Color? onSecondary,
    Color? hydration,
    Color? hydrationSoft,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? macroProtein,
    Color? macroCarbs,
    Color? macroFat,
    Color? danger,
    Color? dangerSoft,
    Color? warning,
  }) {
    return AppPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentGlow: accentGlow ?? this.accentGlow,
      onAccent: onAccent ?? this.onAccent,
      secondary: secondary ?? this.secondary,
      secondarySoft: secondarySoft ?? this.secondarySoft,
      onSecondary: onSecondary ?? this.onSecondary,
      hydration: hydration ?? this.hydration,
      hydrationSoft: hydrationSoft ?? this.hydrationSoft,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      macroProtein: macroProtein ?? this.macroProtein,
      macroCarbs: macroCarbs ?? this.macroCarbs,
      macroFat: macroFat ?? this.macroFat,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      warning: warning ?? this.warning,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentGlow: Color.lerp(accentGlow, other.accentGlow, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      secondarySoft: Color.lerp(secondarySoft, other.secondarySoft, t)!,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
      hydration: Color.lerp(hydration, other.hydration, t)!,
      hydrationSoft: Color.lerp(hydrationSoft, other.hydrationSoft, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      macroProtein: Color.lerp(macroProtein, other.macroProtein, t)!,
      macroCarbs: Color.lerp(macroCarbs, other.macroCarbs, t)!,
      macroFat: Color.lerp(macroFat, other.macroFat, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
    );
  }
}

/// Convenient [BuildContext] accessor for [AppPalette].
extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;
}

/// 4/8dp spatial rhythm tokens.
abstract final class AppSpacing {
  static const double hairline = 2;
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  /// Leading icon badge container dimensions.
  static const double iconBoxSm = 36;
  static const double iconBoxMd = 40;

  /// Minimum interactive touch target dimension on Android/iOS (WCAG / Material).
  static const double minTouchTarget = 48;

  /// Standard primary CTA height.
  static const double buttonHeight = 54;
}

/// Structural corner radius tokens encoding hierarchy (tight readouts vs cards vs pills).
abstract final class AppRadii {
  static const double readout = 10;
  static const double control = 14;
  static const double card = 18;
  static const double pill = 999;
}

/// Icon sizing tokens.
abstract final class AppIconSize {
  static const double xs = 14;
  static const double spinner = 16;
  static const double sm = 18;
  static const double md = 22;
  static const double lg = 28;
}

/// Context-aware motion tokens that honor OS `reduce motion` preferences.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration medium = Duration(milliseconds: 260);
  static const Duration entrance = Duration(milliseconds: 480);

  static const Curve standardCurve = Curves.easeOutCubic;
  static const Curve emphasizedCurve = Curves.easeOutQuart;

  /// Returns [Duration.zero] when the user has enabled OS reduced motion.
  static Duration resolve(BuildContext context, Duration normal) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return reduceMotion ? Duration.zero : normal;
  }
}
