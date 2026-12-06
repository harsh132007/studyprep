import 'package:flutter/material.dart';
import '../models/app_settings.dart';

/// Semantic status colors used consistently across all themes.
class AppStatusColors {
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);
  static const Color info = Color(0xFF0EA5E9);
}

/// Surface & text palette for the active theme mode (Light, Dark, or AMOLED).
class AppPalette {
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;

  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
  });

  static AppPalette forMode(int themeModeIndex) {
    switch (themeModeIndex) {
      case 1: // Dark
        return const AppPalette(
          background: Color(0xFF0B1120),
          surface: Color(0xFF162032),
          surfaceAlt: Color(0xFF1E293B),
          border: Color(0xFF243247),
          textPrimary: Color(0xFFF8FAFC),
          textSecondary: Color(0xFF94A3B8),
        );
      case 2: // AMOLED Pure Black
        return const AppPalette(
          background: Color(0xFF000000),
          surface: Color(0xFF0C1017),
          surfaceAlt: Color(0xFF151B26),
          border: Color(0xFF1F2937),
          textPrimary: Color(0xFFFFFFFF),
          textSecondary: Color(0xFF9CA3AF),
        );
      default: // Light
        return const AppPalette(
          background: Color(0xFFF8FAFC),
          surface: Color(0xFFFFFFFF),
          surfaceAlt: Color(0xFFF1F5F9),
          border: Color(0xFFE2E8F0),
          textPrimary: Color(0xFF0F172A),
          textSecondary: Color(0xFF64748B),
        );
    }
  }
}

/// Builds the full Material 3 ThemeData dynamically from user preferences.
class AppTheme {
  static ThemeData build(AppSettingsController settings) {
    final bool isDark = settings.isDarkOrAmoled;
    final AppPalette palette = AppPalette.forMode(settings.themeModeIndex);
    final Color primary = settings.accentColor;
    final Color secondary = settings.secondaryColor;

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: palette.background,
      visualDensity: settings.isCompactDensity
          ? VisualDensity.compact
          : VisualDensity.standard,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: primary,
        onPrimary: Colors.white,
        secondary: secondary,
        onSecondary: Colors.white,
        error: AppStatusColors.danger,
        onError: Colors.white,
        surface: palette.surface,
        onSurface: palette.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surface,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: primary.withAlpha(isDark ? 64 : 32),
        elevation: 2,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceAlt,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primary, width: 1.8),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
      ),
    );
  }
}
