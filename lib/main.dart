import 'package:flutter/material.dart';
import 'models/app_settings.dart';
import 'models/syllabus_models.dart';
import 'models/planner_models.dart';
import 'services/doubt_ai_service.dart';
import 'services/focus_guard_service.dart';
import 'theme/app_theme.dart';
import 'widgets/study_animations.dart';
import 'screens/onboarding_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/customization_screen.dart';
import 'screens/developers_screen.dart';
import 'screens/doubt_ai_screen.dart';
import 'screens/syllabus_screen.dart';
import 'screens/planner_screen.dart';
import 'screens/study_mode_screen.dart';
import 'screens/analytics_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppSettingsController settings = AppSettingsController();
  final SyllabusController syllabus = SyllabusController();
  final PlannerController planner = PlannerController();

  await Future.wait([
    settings.load(),
    syllabus.load(),
    FocusSessionController.instance.ensureLoaded(),
    DoubtChatController.instance.ensureLoaded(),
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

class StudyPrepApp extends StatefulWidget {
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
  State<StudyPrepApp> createState() => _StudyPrepAppState();
}

class _StudyPrepAppState extends State<StudyPrepApp> {
  bool _showSplash = true;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) {
        final AppSettingsController s = widget.settings;
        return MaterialApp(
          title: 'StudyPrep',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(s),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _showSplash
                ? StudySplashIntro(
                    key: const ValueKey('splash_intro'),
                    primaryColor: s.accentColor,
                    secondaryColor: s.secondaryColor,
                    tagline: s.tagline,
                    onFinished: () {
                      if (mounted) {
                        setState(() => _showSplash = false);
                      }
                    },
                  )
                : (s.hasCompletedOnboarding
                    ? MainNavigationShell(
                        key: const ValueKey('main_shell'),
                        settings: s,
                        syllabus: widget.syllabus,
                        planner: widget.planner,
                      )
                    : OnboardingScreen(
                        key: const ValueKey('onboarding'),
                        settings: s,
                      )),
          ),
        );
      },
    );
  }
}

class _NavSection {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const _NavSection({
    required this.label,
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
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _NavSection(
      label: 'Planner',
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month_rounded,
    ),
    _NavSection(
      label: 'Syllabus',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
    ),
    _NavSection(
      label: 'Study',
      icon: Icons.timer_outlined,
      selectedIcon: Icons.timer_rounded,
    ),
    _NavSection(
      label: 'Stats',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart_rounded,
    ),
    _NavSection(
      label: 'Doubt AI',
      icon: Icons.auto_awesome_outlined,
      selectedIcon: Icons.auto_awesome_rounded,
    ),
  ];

  void _goToTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  void _startStudyWithTarget(StudyFocusTarget target) {
    FocusSessionController.instance.setPendingTarget(target);
    _goToTab(3);
  }

  void _openCustomizationStudio() {
    Navigator.of(context).push(
      SmoothPageRoute(
        builder: (_) => CustomizationScreen(settings: widget.settings),
      ),
    );
  }

  void _openDevelopersSpace() {
    Navigator.of(context).push(
      SmoothPageRoute(
        builder: (_) => DevelopersScreen(settings: widget.settings),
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
        onStartStudyWithTarget: _startStudyWithTarget,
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
        onStartStudyWithTarget: _startStudyWithTarget,
      ),
      SyllabusScreen(
        settings: s,
        syllabus: widget.syllabus,
        onStartStudyMode: () => _goToTab(3),
        onStartStudyWithTarget: _startStudyWithTarget,
      ),
      StudyModeScreen(
        syllabus: widget.syllabus,
        planner: widget.planner,
      ),
      AnalyticsScreen(
        settings: s,
        syllabus: widget.syllabus,
        planner: widget.planner,
        onOpenStudyMode: () => _goToTab(3),
        onOpenPlanner: () => _goToTab(1),
        onOpenSyllabus: () => _goToTab(2),
      ),
      DoubtAiScreen(
        settings: s,
        syllabus: widget.syllabus,
      ),
    ];

    return ListenableBuilder(
      listenable: FocusSessionController.instance,
      builder: (context, _) {
        final bool isLocked = FocusSessionController.instance.isStudyLocked;

        return PopScope(
          canPop: !isLocked,
          onPopInvokedWithResult: (bool didPop, Object? _) {
            if (!didPop && isLocked) {
              ScaffoldMessenger.of(context).clearSnackBars();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    '🔒 Study Mode is passcode-locked! Enter your passcode in the Study tab to unlock.',
                  ),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              if (_currentIndex != 3) {
                _goToTab(3);
              }
            }
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool useTabletRail = constraints.maxWidth >= 720;

              final Widget contentStack = AmbientAuraBackdrop(
                primary: primary,
                secondary: s.secondaryColor,
                isDark: s.isDarkOrAmoled,
                child: AnimatedTabStack(
                  index: _currentIndex,
                  children: pages,
                ),
              );

              return Scaffold(
                appBar: AppBar(
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(1),
                    child: Divider(height: 1, color: palette.border),
                  ),
                  title: Row(
                    children: [
                      ShimmerSweep(
                        borderRadius: BorderRadius.circular(10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            child: Icon(
                              isLocked
                                  ? Icons.lock_rounded
                                  : Icons.auto_stories_rounded,
                              key: ValueKey<bool>(isLocked),
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isLocked ? 'StudyPrep • Locked' : 'StudyPrep',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                            Text(
                              isLocked
                                  ? 'Passcode required to unlock or minimize'
                                  : s.tagline,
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
                      tooltip: 'Meet the Developers',
                      onPressed: _openDevelopersSpace,
                      icon: const Icon(Icons.code_rounded),
                    ),
                    IconButton(
                      tooltip: 'Theme: ${s.themeModeLabel} (tap to switch)',
                      onPressed: s.cycleThemeMode,
                      icon: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        transitionBuilder: (child, anim) {
                          return RotationTransition(
                            turns: Tween<double>(begin: 0.72, end: 1.0)
                                .animate(anim),
                            child: ScaleTransition(scale: anim, child: child),
                          );
                        },
                        child: Icon(
                          _themeIconForMode(s.themeModeIndex),
                          key: ValueKey<int>(s.themeModeIndex),
                        ),
                      ),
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
                          Expanded(child: contentStack),
                        ],
                      )
                    : contentStack,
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
          ),
        );
      },
    );
  }
}
