import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../widgets/study_animations.dart';

/// Vibrant semantic status colors used consistently across all themes.
class AppStatusColors {
  static const Color success = Color(0xFF10B981); // Emerald Mint
  static const Color warning = Color(0xFFF97316); // Vibrant Sunset Orange
  static const Color danger = Color(0xFFF43F5E); // Vivid Coral Rose
  static const Color info = Color(0xFF0EA5E9); // Bright Sky Blue
  static const Color violet = Color(0xFF8B5CF6); // Electric Orchid
  static const Color pink = Color(0xFFEC4899); // Neon Berry Pink
}

/// Surface, border & text palette for the active theme mode (Light, Dark, or AMOLED).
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
      case 1: // Cosmic Dark (rich midnight indigo instead of flat grey)
        return const AppPalette(
          background: Color(0xFF0A0F24),
          surface: Color(0xDF141C38), // Frosted translucent indigo glass
          surfaceAlt: Color(0xFF1C274B),
          border: Color(0xFF2D3B68),
          textPrimary: Color(0xFFF8FAFC),
          textSecondary: Color(0xFFA5B4FC),
        );
      case 2: // Neon AMOLED Black
        return const AppPalette(
          background: Color(0xFF000000),
          surface: Color(0xE80D111D),
          surfaceAlt: Color(0xFF161D2F),
          border: Color(0xFF28324D),
          textPrimary: Color(0xFFFFFFFF),
          textSecondary: Color(0xFF9CA3AF),
        );
      default: // Vibrant Pastel Light (frosted glass over colourful aurora mesh)
        return const AppPalette(
          background: Color(0xFFF3F0FF),
          surface: Color(0xEAFFFFFF), // Frosted translucent white glass
          surfaceAlt: Color(0xFFF4F1FF),
          border: Color(0xFFDCD6FA),
          textPrimary: Color(0xFF13112B),
          textSecondary: Color(0xFF5B5F82),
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
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: StudyPrepPageTransitionsBuilder(),
          TargetPlatform.iOS: StudyPrepPageTransitionsBuilder(),
          TargetPlatform.linux: StudyPrepPageTransitionsBuilder(),
          TargetPlatform.macOS: StudyPrepPageTransitionsBuilder(),
          TargetPlatform.windows: StudyPrepPageTransitionsBuilder(),
        },
      ),
      visualDensity: settings.isCompactDensity
          ? VisualDensity.compact
          : VisualDensity.standard,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: primary,
        onPrimary: Colors.white,
        secondary: secondary,
        onSecondary: Colors.white,
        tertiary: AppStatusColors.pink,
        onTertiary: Colors.white,
        error: AppStatusColors.danger,
        onError: Colors.white,
        surface: palette.surface,
        onSurface: palette.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: isDark
            ? palette.background.withAlpha(220)
            : Colors.white.withAlpha(224),
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark
            ? const Color(0xF0111830)
            : Colors.white.withAlpha(238),
        indicatorColor: primary.withAlpha(isDark ? 72 : 38),
        elevation: 4,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final bool selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? primary : palette.textSecondary,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        side: BorderSide(color: palette.border),
        selectedColor: primary.withAlpha(isDark ? 75 : 36),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: BorderSide(color: primary.withAlpha(110)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: palette.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? palette.surfaceAlt : Colors.white.withAlpha(235),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: primary, width: 1.9),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
      ),
    );
  }
}
