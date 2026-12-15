import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_tokens.dart';

/// Builds FitCore's Material 3 light/dark themes and typography hierarchy.
abstract final class AppTheme {
  /// High-contrast dark theme tailored for FitCore metabolic telemetry.
  static ThemeData dark() => _buildTheme(
        brightness: Brightness.dark,
        palette: AppPalette.dark,
      );

  /// High-contrast light theme tailored for daylight readability.
  static ThemeData light() => _buildTheme(
        brightness: Brightness.light,
        palette: AppPalette.light,
      );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required AppPalette palette,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = isDark
        ? ColorScheme.dark(
            brightness: Brightness.dark,
            primary: palette.accent,
            onPrimary: palette.onAccent,
            secondary: palette.secondary,
            onSecondary: palette.onSecondary,
            surface: palette.surface,
            onSurface: palette.textPrimary,
            surfaceContainerHighest: palette.surfaceElevated,
            onSurfaceVariant: palette.textSecondary,
            outline: palette.border,
            outlineVariant: palette.surfaceMuted,
            error: palette.danger,
            onError: palette.canvas,
          )
        : ColorScheme.light(
            brightness: Brightness.light,
            primary: palette.accent,
            onPrimary: palette.onAccent,
            secondary: palette.secondary,
            onSecondary: palette.onSecondary,
            surface: palette.surface,
            onSurface: palette.textPrimary,
            surfaceContainerHighest: palette.surfaceElevated,
            onSurfaceVariant: palette.textSecondary,
            outline: palette.border,
            outlineVariant: palette.surfaceMuted,
            error: palette.danger,
            onError: palette.onAccent,
          );

    final baseBody = GoogleFonts.barlowTextTheme(
      isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
    );
    final displayFont = GoogleFonts.barlowCondensed;

    final textTheme = baseBody.copyWith(
      displayLarge: displayFont(
        fontSize: 52,
        height: 1.04,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        color: palette.textPrimary,
      ),
      displayMedium: displayFont(
        fontSize: 40,
        height: 1.08,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: palette.textPrimary,
      ),
      displaySmall: displayFont(
        fontSize: 32,
        height: 1.12,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: palette.textPrimary,
      ),
      headlineMedium: displayFont(
        fontSize: 26,
        height: 1.18,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      titleLarge: GoogleFonts.barlow(
        fontSize: 20,
        height: 1.28,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      titleMedium: GoogleFonts.barlow(
        fontSize: 16,
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      bodyLarge: GoogleFonts.barlow(
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w400,
        color: palette.textPrimary,
      ),
      bodyMedium: GoogleFonts.barlow(
        fontSize: 14,
        height: 1.48,
        fontWeight: FontWeight.w400,
        color: palette.textSecondary,
      ),
      labelLarge: GoogleFonts.barlow(
        fontSize: 15,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: palette.textPrimary,
      ),
      labelMedium: GoogleFonts.barlow(
        fontSize: 13,
        height: 1.3,
        fontWeight: FontWeight.w500,
        color: palette.textSecondary,
      ),
    );

    final overlayStyle = isDark
        ? SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: palette.canvas,
            systemNavigationBarIconBrightness: Brightness.light,
          )
        : SystemUiOverlayStyle.dark.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: palette.canvas,
            systemNavigationBarIconBrightness: Brightness.dark,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.canvas,
      textTheme: textTheme,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.canvas,
        foregroundColor: palette.textPrimary,
        systemOverlayStyle: overlayStyle,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: palette.border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        labelStyle: textTheme.bodyMedium,
        hintStyle: textTheme.bodyMedium?.copyWith(color: palette.textMuted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: palette.accent, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: palette.danger),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: palette.onAccent,
          disabledBackgroundColor: palette.surfaceMuted,
          disabledForegroundColor: palette.textMuted,
          minimumSize: const Size(double.infinity, AppSpacing.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textPrimary,
          minimumSize:
              const Size(AppSpacing.minTouchTarget, AppSpacing.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          side: BorderSide(color: palette.borderStrong),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.accent,
        inactiveTrackColor: palette.surfaceMuted,
        thumbColor: palette.textPrimary,
        overlayColor: palette.accentSoft,
        trackHeight: 6,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.surfaceElevated,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: palette.textPrimary,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          side: BorderSide(color: palette.border),
        ),
      ),
    );
  }

  /// Tabular numeric style ensuring live BMI/BMR/TDEE digits never shift layout width.
  static TextStyle tabularFigures(TextStyle? base) {
    return (base ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}
