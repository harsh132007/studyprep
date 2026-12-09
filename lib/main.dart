import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
            duration: const Duration(milliseconds: 520),
            switchInCurve: Curves.easeOutExpo,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (Widget child, Animation<double> animation) {
              final Animation<double> scale = Tween<double>(
                begin: 0.96,
                end: 1.0,
              ).animate(animation);
              return FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: scale,
                  child: child,
                ),
              );
            },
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
  final Color tint;

  const _NavSection({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.tint,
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
      tint: Color(0xFF4F46E5), // Indigo
    ),
    _NavSection(
      label: 'Planner',
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month_rounded,
      tint: Color(0xFF0EA5E9), // Vibrant Sky Blue
    ),
    _NavSection(
      label: 'Syllabus',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
      tint: Color(0xFF10B981), // Emerald
    ),
    _NavSection(
      label: 'Study',
      icon: Icons.timer_outlined,
      selectedIcon: Icons.timer_rounded,
      tint: Color(0xFFF97316), // Sunset Orange
    ),
    _NavSection(
      label: 'Stats',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart_rounded,
      tint: Color(0xFF8B5CF6), // Electric Violet
    ),
    _NavSection(
      label: 'Doubt AI',
      icon: Icons.auto_awesome_outlined,
      selectedIcon: Icons.auto_awesome_rounded,
      tint: Color(0xFFEC4899), // Vivid Pink
    ),
  ];

  void _goToTab(int index) {
    if (index == _currentIndex) return;
    HapticFeedback.selectionClick();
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
        style: SmoothRouteStyle.bloom,
        builder: (_) => CustomizationScreen(settings: widget.settings),
      ),
    );
  }

  void _openDevelopersSpace() {
    Navigator.of(context).push(
      SmoothPageRoute(
        style: SmoothRouteStyle.depth,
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
    final Color activeTabColor = _sections[_currentIndex].tint;
    final Color moodPrimary =
        Color.lerp(primary, activeTabColor, 0.45) ?? primary;
    final bool isAmoled = s.themeModeIndex == 2;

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

              final Widget contentStack = TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: moodPrimary),
                duration: const Duration(milliseconds: 520),
                curve: Curves.easeOutCubic,
                builder: (context, animatedPrimary, child) {
                  return AmbientAuraBackdrop(
                    primary: animatedPrimary ?? moodPrimary,
                    secondary: s.secondaryColor,
                    isDark: s.isDarkOrAmoled,
                    isAmoled: isAmoled,
                    child: child!,
                  );
                },
                child: AnimatedTabStack(
                  index: _currentIndex,
                  children: pages,
                ),
              );

              return Scaffold(
                appBar: AppBar(
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(2.5),
                    child: AnimatedGradientBar(
                      height: 2.5,
                      colors: [
                        activeTabColor.withAlpha(185),
                        AppStatusColors.pink.withAlpha(140),
                        s.secondaryColor.withAlpha(175),
                        primary.withAlpha(175),
                      ],
                    ),
                  ),
                  title: Row(
                    children: [
                      ShimmerSweep(
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 360),
                          curve: Curves.easeOutCubic,
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                isLocked ? AppStatusColors.danger : primary,
                                isLocked
                                    ? AppStatusColors.warning
                                    : activeTabColor,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: (isLocked
                                        ? AppStatusColors.danger
                                        : activeTabColor)
                                    .withAlpha(88),
                                blurRadius: 12,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 260),
                            transitionBuilder: (child, anim) => ScaleTransition(
                              scale: anim,
                              child: FadeTransition(opacity: anim, child: child),
                            ),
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
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 240),
                              layoutBuilder: (currentChild, previousChildren) {
                                return Stack(
                                  alignment: Alignment.centerLeft,
                                  children: <Widget>[
                                    ...previousChildren,
                                    if (currentChild != null) currentChild,
                                  ],
                                );
                              },
                              child: Text(
                                isLocked ? 'StudyPrep • Locked' : 'StudyPrep',
                                key: ValueKey<bool>(isLocked),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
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
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    _appBarActionPill(
                      tooltip: 'Meet the Developers',
                      icon: Icons.code_rounded,
                      color: AppStatusColors.violet,
                      onPressed: _openDevelopersSpace,
                    ),
                    const SizedBox(width: 6),
                    _appBarActionPill(
                      tooltip: 'Theme: ${s.themeModeLabel} (tap to switch)',
                      color: AppStatusColors.warning,
                      onPressed: s.cycleThemeMode,
                      customIcon: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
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
                          color: AppStatusColors.warning,
                          size: 19,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _appBarActionPill(
                      tooltip: 'Customization Studio',
                      icon: Icons.tune_rounded,
                      color: primary,
                      onPressed: _openCustomizationStudio,
                    ),
                    const SizedBox(width: 12),
                  ],
                ),
                body: useTabletRail
                    ? Row(
                        children: [
                          NavigationRail(
                            selectedIndex: _currentIndex,
                            onDestinationSelected: _goToTab,
                            backgroundColor: s.isDarkOrAmoled
                                ? const Color(0xEC101730)
                                : Colors.white.withAlpha(232),
                            indicatorColor: activeTabColor
                                .withAlpha(s.isDarkOrAmoled ? 78 : 38),
                            labelType: NavigationRailLabelType.all,
                            selectedLabelTextStyle: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: activeTabColor,
                            ),
                            unselectedLabelTextStyle: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: palette.textSecondary,
                            ),
                            destinations: _sections
                                .map(
                                  (section) => NavigationRailDestination(
                                    icon: Icon(
                                      section.icon,
                                      color: palette.textSecondary,
                                    ),
                                    selectedIcon: BouncyNavIcon(
                                      icon: section.selectedIcon,
                                      color: section.tint,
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
                        indicatorColor: activeTabColor
                            .withAlpha(s.isDarkOrAmoled ? 78 : 38),
                        destinations: _sections
                            .map(
                              (section) => NavigationDestination(
                                icon: Icon(
                                  section.icon,
                                  color: palette.textSecondary,
                                ),
                                selectedIcon: BouncyNavIcon(
                                  icon: section.selectedIcon,
                                  color: section.tint,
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

  Widget _appBarActionPill({
    required String tooltip,
    required Color color,
    required VoidCallback onPressed,
    IconData? icon,
    Widget? customIcon,
  }) {
    return Tooltip(
      message: tooltip,
      child: SpringTapScale(
        onTap: onPressed,
        pressedScale: 0.88,
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withAlpha(26),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withAlpha(65)),
          ),
          child: customIcon ?? Icon(icon, color: color, size: 19),
        ),
      ),
    );
  }
}
