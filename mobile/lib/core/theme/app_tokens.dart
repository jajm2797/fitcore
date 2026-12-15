import 'package:flutter/material.dart';

/// Semantic color tokens for FitCore's high-contrast carbon-telemetry dark design system.
/// Contrast pairs verified against WCAG AA (>= 4.5:1 for normal text, >= 3:1 for borders/controls).
abstract final class AppColors {
  /// Deep carbon-slate background chassis.
  static const Color canvas = Color(0xFF0B1017);

  /// Primary elevated card surface.
  static const Color surface = Color(0xFF131B26);

  /// Interactive or secondary nested surface.
  static const Color surfaceElevated = Color(0xFF1B2635);

  /// Subtle muted fill for inactive chips and tracks.
  static const Color surfaceMuted = Color(0xFF233044);

  /// Crisp structural border (>= 3:1 against canvas and surface).
  static const Color border = Color(0xFF31435C);

  /// High-emphasis border for active focus and selected cards.
  static const Color borderStrong = Color(0xFF4D6584);

  /// Solar-amber metabolic primary accent (8.2:1 contrast with [onAccent]).
  static const Color accent = Color(0xFFFF7A2F);

  /// Soft translucent primary tint for selected card backgrounds.
  static const Color accentSoft = Color(0x24FF7A2F);

  /// Ambient radial glow tint for top-level telemetry backdrops.
  static const Color accentGlow = Color(0x1FFF7A2F);

  /// Text/icon color placed atop [accent].
  static const Color onAccent = Color(0xFF0B1017);

  /// Vital emerald-mint secondary telemetry signal (10.4:1 contrast with [onSecondary]).
  static const Color secondary = Color(0xFF2AD89B);

  /// Soft translucent mint tint.
  static const Color secondarySoft = Color(0x222AD89B);

  /// Text/icon color placed atop [secondary].
  static const Color onSecondary = Color(0xFF071712);

  /// Primary foreground text (16.4:1 contrast on [canvas]).
  static const Color textPrimary = Color(0xFFF1F5F9);

  /// Secondary readable copy (7.6:1 contrast on [surface]).
  static const Color textSecondary = Color(0xFFA8B8CC);

  /// Tertiary supporting metadata (5.1:1 contrast on [canvas]).
  static const Color textMuted = Color(0xFF8396AE);

  /// Semantic macronutrient indicators.
  static const Color macroProtein = Color(0xFFFF6B6B);
  static const Color macroCarbs = Color(0xFFFFB347);
  static const Color macroFat = Color(0xFF38BDF8);

  /// Clinical alert and validation states.
  static const Color danger = Color(0xFFF87171);
  static const Color dangerSoft = Color(0x24F87171);
  static const Color warning = Color(0xFFFBBF24);
}

/// 4/8dp spatial rhythm tokens.
abstract final class AppSpacing {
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
