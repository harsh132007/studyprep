import 'package:flutter/material.dart';
import 'models/app_settings.dart';
import 'models/syllabus_models.dart';
import 'models/planner_models.dart';
import 'theme/app_theme.dart';
import 'screens/dashboard_screen.dart';
import 'screens/customization_screen.dart';
import 'screens/syllabus_screen.dart';
import 'screens/planner_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppSettingsController settings = AppSettingsController();
  final SyllabusController syllabus = SyllabusController();
  final PlannerController planner = PlannerController();

  await Future.wait([
    settings.load(),
    syllabus.load(),
  ]);
  await planner.load(
    syllabus: syllabus,
    examDate: settings.examDate,
  );

  runApp(
    StudyPrepApp(
      settings: settings,
      syllabus: syllabus,
      planner: planner,
    ),
  );
}

class StudyPrepApp extends StatelessWidget {
  final AppSettingsController settings;
  final SyllabusController syllabus;
  final PlannerController planner;

  const StudyPrepApp({
    super.key,
    required this.settings,
    required this.syllabus,
    required this.planner,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        return MaterialApp(
          title: 'StudyPrep',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(settings),
          home: MainNavigationShell(
            settings: settings,
            syllabus: syllabus,
            planner: planner,
          ),
        );
      },
    );
  }
}

class _NavSection {
  final String label;
  final String title;
  final String description;
  final IconData icon;
  final IconData selectedIcon;

  const _NavSection({
    required this.label,
    required this.title,
    required this.description,
    required this.icon,
    required this.selectedIcon,
  });
}

class MainNavigationShell extends StatefulWidget {
  final AppSettingsController settings;
  final SyllabusController syllabus;
  final PlannerController planner;

  const MainNavigationShell({
    super.key,
    required this.settings,
    required this.syllabus,
    required this.planner,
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
      description: 'Your personalized study overview.',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _NavSection(
      label: 'Planner',
      title: 'Smart Study Planner',
      description: 'Auto-distributed schedules, revision blocks, and rescheduling.',
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month_rounded,
    ),
    _NavSection(
      label: 'Syllabus',
      title: 'Syllabus Manager',
      description: 'Organize subjects, chapters, topics, and subtopics.',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
    ),
    _NavSection(
      label: 'Study',
      title: 'Study Mode',
      description:
          'Distraction-free Pomodoro and customizable focus timers with break intervals, difficulty ratings, and notes.',
      icon: Icons.timer_outlined,
      selectedIcon: Icons.timer_rounded,
    ),
    _NavSection(
      label: 'Analytics',
      title: 'Pro Analytics & Revisions',
      description:
          'Deep charts, 365-day consistency heatmap, exam readiness forecast, weak-topic radar, and revision tracker.',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart_rounded,
    ),
  ];

  void _goToTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  void _openCustomizationStudio() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CustomizationScreen(settings: widget.settings),
      ),
    );
  }

  IconData _themeIconForMode(int modeIndex) {
    switch (modeIndex) {
      case 1:
        return Icons.dark_mode_rounded;
      case 2:
        return Icons.contrast_rounded;
      default:
        return Icons.light_mode_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppSettingsController s = widget.settings;
    final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
    final Color primary = s.accentColor;

    final List<Widget> pages = [
      DashboardScreen(
        settings: s,
        syllabus: widget.syllabus,
        planner: widget.planner,
        onStartStudyMode: () => _goToTab(3),
        onOpenPlanner: () => _goToTab(1),
        onOpenSyllabus: () => _goToTab(2),
        onOpenAnalytics: () => _goToTab(4),
        onOpenCustomize: _openCustomizationStudio,
      ),
      PlannerScreen(
        settings: s,
        syllabus: widget.syllabus,
        planner: widget.planner,
        onStartStudyMode: () => _goToTab(3),
      ),
      SyllabusScreen(
        settings: s,
        syllabus: widget.syllabus,
      ),
      _SectionPreviewCard(
        section: _sections[3],
        accentColor: primary,
        palette: palette,
      ),
      _SectionPreviewCard(
        section: _sections[4],
        accentColor: primary,
        palette: palette,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool useTabletRail = constraints.maxWidth >= 720;

        return Scaffold(
          appBar: AppBar(
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, color: palette.border),
            ),
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.auto_stories_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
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
                        s.tagline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Theme: ${s.themeModeLabel} (tap to switch)',
                onPressed: s.cycleThemeMode,
                icon: Icon(_themeIconForMode(s.themeModeIndex)),
              ),
              IconButton(
                tooltip: 'Customization Studio',
                onPressed: _openCustomizationStudio,
                icon: const Icon(Icons.tune_rounded),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: useTabletRail
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _currentIndex,
                      onDestinationSelected: _goToTab,
                      backgroundColor: palette.surface,
                      indicatorColor:
                          primary.withAlpha(s.isDarkOrAmoled ? 64 : 32),
                      labelType: NavigationRailLabelType.all,
                      destinations: _sections
                          .map(
                            (section) => NavigationRailDestination(
                              icon: Icon(section.icon),
                              selectedIcon: Icon(
                                section.selectedIcon,
                                color: primary,
                              ),
                              label: Text(section.label),
                            ),
                          )
                          .toList(),
                    ),
                    VerticalDivider(width: 1, color: palette.border),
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
                  onDestinationSelected: _goToTab,
                  destinations: _sections
                      .map(
                        (section) => NavigationDestination(
                          icon: Icon(section.icon),
                          selectedIcon: Icon(
                            section.selectedIcon,
                            color: primary,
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
  final Color accentColor;
  final AppPalette palette;

  const _SectionPreviewCard({
    required this.section,
    required this.accentColor,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: accentColor.withAlpha(28),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(
                    section.selectedIcon,
                    size: 34,
                    color: accentColor,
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
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
