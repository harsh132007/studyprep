import 'package:flutter/material.dart';

void main() {
  runApp(const StudyPrepApp());
}

// ============================================================================
// SECTION 1: STUDYPREP COLOR PALETTE & THEME (LIGHT + DARK MODE)
// ============================================================================

class AppColors {
  static const Color primary = Color(0xFF4F46E5); // Focused Indigo
  static const Color secondary = Color(0xFF0D9488); // Progress Teal
  static const Color accentAmber = Color(0xFFF59E0B); // Streaks & Highlights
  static const Color error = Color(0xFFEF4444); // Overdue / Alerts

  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF64748B);

  static const Color darkBackground = Color(0xFF0B1120);
  static const Color darkSurface = Color(0xFF162032);
  static const Color darkBorder = Color(0xFF243247);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.lightBackground,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        secondary: AppColors.secondary,
        surface: AppColors.lightSurface,
        error: AppColors.error,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppColors.lightTextPrimary,
        onError: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightSurface,
        foregroundColor: AppColors.lightTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.lightSurface,
        indicatorColor: AppColors.primary.withAlpha(32),
        elevation: 2,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.8),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.lightBorder,
        thickness: 1,
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primary,
        secondary: AppColors.secondary,
        surface: AppColors.darkSurface,
        error: AppColors.error,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppColors.darkTextPrimary,
        onError: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkSurface,
        foregroundColor: AppColors.darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.darkSurface,
        indicatorColor: AppColors.primary.withAlpha(64),
        elevation: 2,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.8),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.darkBorder,
        thickness: 1,
      ),
    );
  }
}

// ============================================================================
// SECTION 2: ROOT APP & RESPONSIVE 5-TAB NAVIGATION SHELL
// ============================================================================

class StudyPrepApp extends StatefulWidget {
  const StudyPrepApp({super.key});

  @override
  State<StudyPrepApp> createState() => _StudyPrepAppState();
}

class _StudyPrepAppState extends State<StudyPrepApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StudyPrep',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,
      home: MainNavigationShell(
        isDarkMode: _themeMode == ThemeMode.dark,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}

class _NavSection {
  final String label;
  final String title;
  final String description;
  final IconData icon;
  final IconData selectedIcon;
  final Color accentColor;

  const _NavSection({
    required this.label,
    required this.title,
    required this.description,
    required this.icon,
    required this.selectedIcon,
    required this.accentColor,
  });
}

class MainNavigationShell extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  const MainNavigationShell({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;

  static const List<_NavSection> _sections = [
    _NavSection(
      label: 'Home',
      title: 'Dashboard',
      description:
          'Your daily study schedule, targets, syllabus progress, streak, and quick jump into Study Mode will live here.',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      accentColor: AppColors.primary,
    ),
    _NavSection(
      label: 'Planner',
      title: 'Smart Study Planner',
      description:
          'Set exam dates, daily study hours, auto-distributed schedules, revision days, and smart rescheduling.',
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month_rounded,
      accentColor: AppColors.secondary,
    ),
    _NavSection(
      label: 'Syllabus',
      title: 'Syllabus Manager',
      description:
          'Organize subjects, chapters, topics, and subtopics with real-time completion percentages.',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
      accentColor: AppColors.primary,
    ),
    _NavSection(
      label: 'Study',
      title: 'Study Mode',
      description:
          'Distraction-free Pomodoro and custom focus timers with break intervals, notes, and session logging.',
      icon: Icons.timer_outlined,
      selectedIcon: Icons.timer_rounded,
      accentColor: AppColors.accentAmber,
    ),
    _NavSection(
      label: 'Analytics',
      title: 'Profile & Analytics',
      description:
          'Track study streaks, subject-wise hours, revision alerts, insights, and account sync settings.',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart_rounded,
      accentColor: AppColors.secondary,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color borderColor =
        isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final Color surfaceColor =
        isDark ? AppColors.darkSurface : AppColors.lightSurface;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool useTabletRail = constraints.maxWidth >= 720;

        final List<Widget> pages = _sections
            .map(
              (section) => _SectionPreviewCard(
                section: section,
                onSwitchToStudyMode: () {
                  setState(() {
                    _currentIndex = 3;
                  });
                },
              ),
            )
            .toList();

        return Scaffold(
          appBar: AppBar(
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, color: borderColor),
            ),
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.auto_stories_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'StudyPrep',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      'Plan. Focus. Progress.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: widget.isDarkMode
                    ? 'Switch to Light Mode'
                    : 'Switch to Dark Mode',
                onPressed: widget.onToggleTheme,
                icon: Icon(
                  widget.isDarkMode
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: useTabletRail
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _currentIndex,
                      onDestinationSelected: (index) {
                        setState(() {
                          _currentIndex = index;
                        });
                      },
                      backgroundColor: surfaceColor,
                      indicatorColor:
                          AppColors.primary.withAlpha(isDark ? 64 : 32),
                      labelType: NavigationRailLabelType.all,
                      destinations: _sections
                          .map(
                            (section) => NavigationRailDestination(
                              icon: Icon(section.icon),
                              selectedIcon: Icon(
                                section.selectedIcon,
                                color: AppColors.primary,
                              ),
                              label: Text(section.label),
                            ),
                          )
                          .toList(),
                    ),
                    VerticalDivider(width: 1, color: borderColor),
                    Expanded(
                      child: IndexedStack(
                        index: _currentIndex,
                        children: pages,
                      ),
                    ),
                  ],
                )
              : IndexedStack(
                  index: _currentIndex,
                  children: pages,
                ),
          bottomNavigationBar: useTabletRail
              ? null
              : NavigationBar(
                  selectedIndex: _currentIndex,
                  onDestinationSelected: (index) {
                    setState(() {
                      _currentIndex = index;
                    });
                  },
                  destinations: _sections
                      .map(
                        (section) => NavigationDestination(
                          icon: Icon(section.icon),
                          selectedIcon: Icon(
                            section.selectedIcon,
                            color: AppColors.primary,
                          ),
                          label: section.label,
                        ),
                      )
                      .toList(),
                ),
        );
      },
    );
  }
}

class _SectionPreviewCard extends StatelessWidget {
  final _NavSection section;
  final VoidCallback onSwitchToStudyMode;

  const _SectionPreviewCard({
    required this.section,
    required this.onSwitchToStudyMode,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color surfaceColor =
        isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final Color borderColor =
        isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final Color secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: section.accentColor.withAlpha(28),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(
                    section.selectedIcon,
                    size: 34,
                    color: section.accentColor,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  section.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  section.description,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: secondaryTextColor,
                  ),
                ),
                if (section.label == 'Home') ...[
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: onSwitchToStudyMode,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Quick Jump to Study Mode'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
