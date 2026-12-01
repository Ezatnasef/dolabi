import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

abstract final class AppTheme {
  static ThemeData light(String locale) => _build(Brightness.light, locale);
  static ThemeData dark(String locale) => _build(Brightness.dark, locale);

  static ThemeData _build(Brightness brightness, String locale) {
    final isDark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: brightness,
          surface: isDark ? AppColors.darkCard : AppColors.card,
        ).copyWith(
          primary: isDark ? AppColors.darkPrimary : AppColors.primary,
          onPrimary: isDark ? AppColors.darkCanvas : Colors.white,
          secondary: isDark ? AppColors.darkAccent : AppColors.accent,
          primaryContainer: isDark
              ? AppColors.darkLavender
              : AppColors.lavender,
          onPrimaryContainer: isDark ? AppColors.textOnDark : AppColors.ink,
          secondaryContainer: isDark
              ? AppColors.darkSurfaceRaised
              : AppColors.peach,
          onSecondaryContainer: isDark ? AppColors.textOnDark : AppColors.ink,
          surface: isDark ? AppColors.darkCard : AppColors.card,
          onSurface: isDark ? AppColors.textOnDark : AppColors.ink,
          onSurfaceVariant: isDark ? AppColors.darkTextMuted : AppColors.muted,
          surfaceContainerHighest: isDark
              ? AppColors.darkSurfaceRaised
              : AppColors.lavender,
          outline: isDark ? AppColors.darkTextMuted : AppColors.muted,
          surfaceTint: Colors.transparent,
        );
    final font = locale == 'ar' ? GoogleFonts.cairo : GoogleFonts.manrope;
    final text = font(color: isDark ? AppColors.textOnDark : AppColors.ink);
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: isDark ? AppColors.darkCanvas : AppColors.canvas,
      fontFamily: text.fontFamily,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.darkCanvas : AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        color: isDark ? AppColors.darkCard : AppColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.darkInput : AppColors.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          borderSide: BorderSide(
            color: isDark ? AppColors.darkPrimary : AppColors.primary,
            width: 1.5,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + AppSpacing.xs + AppSpacing.xs,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: AppSpacing.navigationBarHeight,
        backgroundColor: isDark ? AppColors.darkCard : AppColors.card,
        indicatorColor: isDark ? AppColors.darkLavender : AppColors.lavender,
        labelTextStyle: WidgetStatePropertyAll(
          text.copyWith(
            fontSize: AppSpacing.navigationLabelFontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(44, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
        ),
      ),
    );
  }
}
