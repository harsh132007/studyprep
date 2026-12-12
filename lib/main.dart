import 'dart:math';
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
  bool _showDedication = true;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) {
        final AppSettingsController s = widget.settings;
        return MaterialApp(
          title: 'StudyPrep',
          debugShowCheckedModeBanner: false,
          scrollBehavior: const StudyPrepScrollBehavior(),
          theme: AppTheme.build(s),
          home: Stack(
            children: [
              AnimatedSwitcher(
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
              if (!_showSplash && _showDedication)
                _ShivaDedicationOverlay(
                  onDismiss: () {
                    if (mounted) {
                      setState(() => _showDedication = false);
                    }
                  },
                ),
            ],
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

  final GlobalKey _devBtnKey = GlobalKey();
  final GlobalKey _themeBtnKey = GlobalKey();
  final GlobalKey _customBtnKey = GlobalKey();
  final ThemeRippleController _themeRippleController = ThemeRippleController();
  final CelebrationController _logoBurstController = CelebrationController();
  late final List<Widget> _cachedPages;

  @override
  void initState() {
    super.initState();
    _cachedPages = [
      DashboardScreen(
        settings: widget.settings,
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
        settings: widget.settings,
        syllabus: widget.syllabus,
        planner: widget.planner,
        onStartStudyMode: () => _goToTab(3),
        onStartStudyWithTarget: _startStudyWithTarget,
      ),
      SyllabusScreen(
        settings: widget.settings,
        syllabus: widget.syllabus,
        onStartStudyMode: () => _goToTab(3),
        onStartStudyWithTarget: _startStudyWithTarget,
      ),
      StudyModeScreen(
        syllabus: widget.syllabus,
        planner: widget.planner,
      ),
      AnalyticsScreen(
        settings: widget.settings,
        syllabus: widget.syllabus,
        planner: widget.planner,
        onOpenStudyMode: () => _goToTab(3),
        onOpenPlanner: () => _goToTab(1),
        onOpenSyllabus: () => _goToTab(2),
      ),
      DoubtAiScreen(
        settings: widget.settings,
        syllabus: widget.syllabus,
      ),
    ];
  }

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

  @override
  void dispose() {
    _themeRippleController.dispose();
    _logoBurstController.dispose();
    super.dispose();
  }

  Offset? _centerOfKey(GlobalKey key) {
    final RenderBox? box =
        key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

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
      CircularRevealRoute(
        origin: _centerOfKey(_customBtnKey),
        ringColor: widget.settings.accentColor,
        builder: (_) => CustomizationScreen(
          settings: widget.settings,
          syllabus: widget.syllabus,
          planner: widget.planner,
        ),
      ),
    );
  }

  void _openDevelopersSpace() {
    Navigator.of(context).push(
      CircularRevealRoute(
        origin: _centerOfKey(_devBtnKey),
        ringColor: AppStatusColors.violet,
        builder: (_) => DevelopersScreen(settings: widget.settings),
      ),
    );
  }

  void _handleThemeCycle() {
    final int nextMode = (widget.settings.themeModeIndex + 1) % 3;
    final Color rippleColor = nextMode == 0
        ? const Color(0xFFFBBF24)
        : (nextMode == 1 ? const Color(0xFF6366F1) : const Color(0xFF06B6D4));
    _themeRippleController.trigger(
      origin: _centerOfKey(_themeBtnKey),
      color: rippleColor,
    );
    widget.settings.cycleThemeMode();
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
          child: CelebrationOverlay(
            controller: _logoBurstController,
            child: ThemeRippleOverlay(
              controller: _themeRippleController,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final bool useTabletRail = constraints.maxWidth >= 720;
                  final bool isCompactPhone = constraints.maxWidth < 430;

                  final Widget contentStack = AnimatedTabStack(
                    index: _currentIndex,
                    children: _cachedPages,
                  );

                  return TweenAnimationBuilder<Color?>(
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
                    child: Scaffold(
                      backgroundColor: Colors.transparent,
                      extendBody: false,
                      appBar: AppBar(
                        titleSpacing: isCompactPhone ? 12 : 16,
                        bottom: PreferredSize(
                          preferredSize: const Size.fromHeight(2.5),
                          child: AnimatedGradientBar(
                            height: 2.5,
                            colors: [
                              activeTabColor.withAlpha(190),
                              AppStatusColors.pink.withAlpha(145),
                              s.secondaryColor.withAlpha(175),
                              primary.withAlpha(175),
                            ],
                          ),
                        ),
                        title: Row(
                          children: [
                            SpringTapScale(
                              pressedScale: 0.86,
                              onTap: () {
                                _logoBurstController.burst();
                                if (_currentIndex != 0 && !isLocked) {
                                  _goToTab(0);
                                }
                              },
                              child: ShimmerSweep(
                                borderRadius: BorderRadius.circular(11),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 360),
                                  curve: Curves.easeOutCubic,
                                  width: isCompactPhone ? 34 : 38,
                                  height: isCompactPhone ? 34 : 38,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        isLocked
                                            ? AppStatusColors.danger
                                            : primary,
                                        isLocked
                                            ? AppStatusColors.warning
                                            : activeTabColor,
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(11),
                                    boxShadow: [
                                      BoxShadow(
                                        color: (isLocked
                                                ? AppStatusColors.danger
                                                : activeTabColor)
                                            .withAlpha(90),
                                        blurRadius: 12,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 260),
                                    transitionBuilder: (child, anim) =>
                                        ScaleTransition(
                                      scale: anim,
                                      child: FadeTransition(
                                        opacity: anim,
                                        child: child,
                                      ),
                                    ),
                                    child: Icon(
                                      isLocked
                                          ? Icons.lock_rounded
                                          : Icons.auto_stories_rounded,
                                      key: ValueKey<bool>(isLocked),
                                      color: Colors.white,
                                      size: isCompactPhone ? 18 : 20,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: isCompactPhone ? 9 : 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: AnimatedSwitcher(
                                          duration: const Duration(
                                              milliseconds: 240),
                                          layoutBuilder: (currentChild,
                                              previousChildren) {
                                            return Stack(
                                              alignment: Alignment.centerLeft,
                                              children: <Widget>[
                                                ...previousChildren,
                                                if (currentChild != null)
                                                  currentChild,
                                              ],
                                            );
                                          },
                                          child: Text(
                                            isLocked
                                                ? 'StudyPrep • Locked'
                                                : 'StudyPrep',
                                            key: ValueKey<bool>(isLocked),
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize:
                                                  isCompactPhone ? 16.5 : 18,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.3,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      LiveSonarDot(
                                        color: isLocked
                                            ? AppStatusColors.danger
                                            : activeTabColor,
                                        size: 6.5,
                                      ),
                                    ],
                                  ),
                                  Text(
                                    isLocked
                                        ? 'Passcode required to unlock'
                                        : s.tagline,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: isCompactPhone ? 10.5 : 11,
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
                            pillKey: _devBtnKey,
                            tooltip: 'Meet the Developers',
                            icon: Icons.code_rounded,
                            color: AppStatusColors.violet,
                            compact: isCompactPhone,
                            onPressed: _openDevelopersSpace,
                          ),
                          SizedBox(width: isCompactPhone ? 4 : 6),
                          _appBarActionPill(
                            pillKey: _themeBtnKey,
                            tooltip: 'Theme: ${s.themeModeLabel} (tap to switch)',
                            color: AppStatusColors.warning,
                            compact: isCompactPhone,
                            onPressed: _handleThemeCycle,
                            customIcon: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 300),
                              transitionBuilder: (child, anim) {
                                return RotationTransition(
                                  turns: Tween<double>(begin: 0.72, end: 1.0)
                                      .animate(anim),
                                  child:
                                      ScaleTransition(scale: anim, child: child),
                                );
                              },
                              child: Icon(
                                _themeIconForMode(s.themeModeIndex),
                                key: ValueKey<int>(s.themeModeIndex),
                                color: AppStatusColors.warning,
                                size: isCompactPhone ? 17.5 : 19,
                              ),
                            ),
                          ),
                          SizedBox(width: isCompactPhone ? 4 : 6),
                          _appBarActionPill(
                            pillKey: _customBtnKey,
                            tooltip: 'Customization Studio',
                            icon: Icons.tune_rounded,
                            color: primary,
                            compact: isCompactPhone,
                            onPressed: _openCustomizationStudio,
                          ),
                          SizedBox(width: isCompactPhone ? 8 : 12),
                        ],
                      ),
                      body: useTabletRail
                          ? Row(
                              children: [
                                _AnimatedGlassNavRail(
                                  sections: _sections,
                                  selectedIndex: _currentIndex,
                                  isDark: s.isDarkOrAmoled,
                                  isAmoled: isAmoled,
                                  isStudyLocked: isLocked,
                                  palette: palette,
                                  onSelect: _goToTab,
                                ),
                                Expanded(child: contentStack),
                              ],
                            )
                          : contentStack,
                      bottomNavigationBar: useTabletRail
                          ? null
                          : _AnimatedGlassBottomDock(
                              sections: _sections,
                              selectedIndex: _currentIndex,
                              isDark: s.isDarkOrAmoled,
                              isAmoled: isAmoled,
                              isStudyLocked: isLocked,
                              palette: palette,
                              onSelect: _goToTab,
                            ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _appBarActionPill({
    Key? pillKey,
    required String tooltip,
    required Color color,
    required VoidCallback onPressed,
    bool compact = false,
    IconData? icon,
    Widget? customIcon,
  }) {
    final double dim = compact ? 33 : 36;
    return Tooltip(
      message: tooltip,
      child: SpringTapScale(
        onTap: onPressed,
        pressedScale: 0.86,
        child: Container(
          key: pillKey,
          width: dim,
          height: dim,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withAlpha(26),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: color.withAlpha(65)),
          ),
          child: customIcon ?? Icon(icon, color: color, size: compact ? 17.5 : 19),
        ),
      ),
    );
  }
}

/// Sliding Liquid Glass Sidebar Rail for Tablet / Wide Layouts.
class _AnimatedGlassNavRail extends StatelessWidget {
  final List<_NavSection> sections;
  final int selectedIndex;
  final bool isDark;
  final bool isAmoled;
  final bool isStudyLocked;
  final AppPalette palette;
  final ValueChanged<int> onSelect;

  const _AnimatedGlassNavRail({
    required this.sections,
    required this.selectedIndex,
    required this.isDark,
    required this.isAmoled,
    required this.isStudyLocked,
    required this.palette,
    required this.onSelect,
  });

  static const double _itemHeight = 68.0;

  @override
  Widget build(BuildContext context) {
    final Color activeColor = sections[selectedIndex].tint;
    final Color bg = isAmoled
        ? const Color(0xF2080B14)
        : (isDark ? const Color(0xEC101730) : Colors.white.withAlpha(234));

    return Container(
      width: 84,
      decoration: BoxDecoration(
        color: bg,
        border: Border(right: BorderSide(color: palette.border)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: SizedBox(
          height: sections.length * _itemHeight,
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutExpo,
                top: (selectedIndex * _itemHeight) + 5,
                left: 8,
                right: 8,
                height: _itemHeight - 10,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 340),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        activeColor.withAlpha(isDark ? 72 : 42),
                        activeColor.withAlpha(isDark ? 36 : 18),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: activeColor.withAlpha(isDark ? 130 : 90),
                      width: 1.25,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withAlpha(isDark ? 68 : 36),
                        blurRadius: 15,
                        spreadRadius: 0.5,
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutExpo,
                top: (selectedIndex * _itemHeight) + 18,
                left: 0,
                width: 3.8,
                height: 32,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 340),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [activeColor, Colors.white.withAlpha(210), activeColor],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(6),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withAlpha(190),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                ),
              ),
              Column(
                children: List<Widget>.generate(sections.length, (int i) {
                  final _NavSection sec = sections[i];
                  final bool selected = i == selectedIndex;
                  return SizedBox(
                    height: _itemHeight,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => onSelect(i),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                selected
                                    ? BouncyNavIcon(
                                        key: ValueKey<String>('rail_$i'),
                                        icon: sec.selectedIcon,
                                        color: sec.tint,
                                        size: 23,
                                      )
                                    : Icon(
                                        sec.icon,
                                        color: palette.textSecondary,
                                        size: 22,
                                      ),
                                if (i == 3 && isStudyLocked)
                                  Positioned(
                                    right: -4,
                                    top: -2,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AppStatusColors.danger,
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppStatusColors.danger
                                                .withAlpha(175),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 220),
                              style: TextStyle(
                                fontSize: selected ? 11.2 : 10.6,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: selected
                                    ? sec.tint
                                    : palette.textSecondary,
                              ),
                              child: Text(
                                sec.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating Liquid Glass Bottom Dock for Phone / Compact Layouts.
class _AnimatedGlassBottomDock extends StatelessWidget {
  final List<_NavSection> sections;
  final int selectedIndex;
  final bool isDark;
  final bool isAmoled;
  final bool isStudyLocked;
  final AppPalette palette;
  final ValueChanged<int> onSelect;

  const _AnimatedGlassBottomDock({
    required this.sections,
    required this.selectedIndex,
    required this.isDark,
    required this.isAmoled,
    required this.isStudyLocked,
    required this.palette,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final Color activeColor = sections[selectedIndex].tint;
    final Color bg = isAmoled
        ? const Color(0xF5080B14)
        : (isDark ? const Color(0xF2111830) : Colors.white.withAlpha(242));

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Container(
          height: 62,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isDark
                  ? activeColor.withAlpha(65)
                  : palette.border.withAlpha(210),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(isDark ? 110 : 24),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double itemWidth = constraints.maxWidth / sections.length;

              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutExpo,
                    left: (selectedIndex * itemWidth) + 2,
                    top: 6,
                    bottom: 6,
                    width: itemWidth - 4,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 340),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            activeColor.withAlpha(isDark ? 72 : 42),
                            activeColor.withAlpha(isDark ? 34 : 18),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: activeColor.withAlpha(isDark ? 128 : 88),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: activeColor.withAlpha(isDark ? 55 : 28),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutExpo,
                    left: (selectedIndex * itemWidth) + (itemWidth * 0.26),
                    top: 0,
                    width: itemWidth * 0.48,
                    height: 3.4,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 340),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            activeColor,
                            Colors.white.withAlpha(220),
                            activeColor,
                          ],
                        ),
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(6),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: activeColor.withAlpha(195),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: List<Widget>.generate(sections.length, (int i) {
                      final _NavSection sec = sections[i];
                      final bool selected = i == selectedIndex;
                      return Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => onSelect(i),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  selected
                                      ? BouncyNavIcon(
                                          key: ValueKey<String>('dock_$i'),
                                          icon: sec.selectedIcon,
                                          color: sec.tint,
                                          size: 22,
                                        )
                                      : Icon(
                                          sec.icon,
                                          color: palette.textSecondary,
                                          size: 21,
                                        ),
                                  if (i == 3 && isStudyLocked)
                                    Positioned(
                                      right: -4,
                                      top: -2,
                                      child: Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: AppStatusColors.danger,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 220),
                                    style: TextStyle(
                                      fontSize: selected ? 10.2 : 9.6,
                                      fontWeight: selected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: selected
                                          ? sec.tint
                                          : palette.textSecondary,
                                    ),
                                    child: Text(
                                      sec.label,
                                      maxLines: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}


/// Sacred Animated Lord Shiva Dedication Popup shown on app launch.
class _ShivaDedicationOverlay extends StatefulWidget {
  final VoidCallback onDismiss;

  const _ShivaDedicationOverlay({
    required this.onDismiss,
  });

  @override
  State<_ShivaDedicationOverlay> createState() =>
      _ShivaDedicationOverlayState();
}

class _ShivaDedicationOverlayState extends State<_ShivaDedicationOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _entryCtrl;
  late final AnimationController _auraCtrl;
  late final Animation<double> _backdropFade;
  late final Animation<double> _cardScale;
  late final Animation<double> _cardFade;
  bool _closing = false;

  static const Color _gold = Color(0xFFFBBF24);
  static const Color _saffron = Color(0xFFF59E0B);
  static const Color _sacredViolet = Color(0xFF7C3AED);
  static const Color _kailashDeep = Color(0xFF090D24);
  static const Color _kailashMid = Color(0xFF17133B);

  @override
  void initState() {
    super.initState();
    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      reverseDuration: const Duration(milliseconds: 280),
    );
    _auraCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();

    _backdropFade = CurvedAnimation(
      parent: _entryCtrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _cardScale = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(
        parent: _entryCtrl,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _cardFade = CurvedAnimation(
      parent: _entryCtrl,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );

    _entryCtrl.forward();
  }

  Future<void> _handleDismiss() async {
    if (_closing) return;
    _closing = true;
    HapticFeedback.lightImpact();
    await _entryCtrl.reverse();
    if (mounted) {
      widget.onDismiss();
    }
  }

  @override
  void dispose() {
    _entryCtrl.dispose();
    _auraCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
        animation: _entryCtrl,
        builder: (context, child) {
          return Stack(
            children: [
              // Dimmed sacred midnight backdrop
              Positioned.fill(
                child: GestureDetector(
                  onTap: _handleDismiss,
                  child: Container(
                    color: const Color(0xFF040614).withAlpha(
                      (_backdropFade.value * 212).round().clamp(0, 255),
                    ),
                  ),
                ),
              ),
              // Centered animated dedication card
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 28,
                  ),
                  child: Opacity(
                    opacity: _cardFade.value.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: _cardScale.value,
                      child: child,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: NeonCometBorder(
            primaryColor: _gold,
            secondaryColor: _sacredViolet,
            borderRadius: 28,
            strokeWidth: 2.2,
            duration: const Duration(seconds: 5),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_kailashDeep, _kailashMid, Color(0xFF0B182E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: _sacredViolet.withAlpha(95),
                    blurRadius: 34,
                    offset: const Offset(0, 14),
                  ),
                  BoxShadow(
                    color: _gold.withAlpha(46),
                    blurRadius: 26,
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // Animated celestial halo & rising golden motes
                  Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: AnimatedBuilder(
                          animation: _auraCtrl,
                          builder: (context, _) {
                            return CustomPaint(
                              painter: _ShivaAuraPainter(t: _auraCtrl.value),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Top sacred mantra pill
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5.5,
                          ),
                          decoration: BoxDecoration(
                            color: _gold.withAlpha(28),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: _gold.withAlpha(115),
                            ),
                          ),
                          child: const Text(
                            '✦  OM NAMAH SHIVAYA  ✦',
                            style: TextStyle(
                              color: _gold,
                              fontSize: 10.8,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Floating Sacred Om Medallion
                        GentleFloat(
                          distance: 4.5,
                          duration: const Duration(milliseconds: 2800),
                          child: PulseGlowWrapper(
                            glowColor: _gold,
                            borderRadius: BorderRadius.circular(99),
                            child: ShimmerSweep(
                              borderRadius: BorderRadius.circular(99),
                              duration: const Duration(milliseconds: 3400),
                              sheenColor: _gold,
                              child: Container(
                                width: 92,
                                height: 92,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF3B1D7A),
                                      Color(0xFF1E1B4B),
                                      Color(0xFF0F172A),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  border: Border.all(
                                    color: _gold.withAlpha(210),
                                    width: 2.0,
                                  ),
                                ),
                                child: const Text(
                                  'ॐ',
                                  style: TextStyle(
                                    color: _gold,
                                    fontSize: 46,
                                    fontWeight: FontWeight.w700,
                                    height: 1.05,
                                    shadows: [
                                      Shadow(
                                        color: Color(0xBBFBBF24),
                                        blurRadius: 16,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Main Heading
                        const Text(
                          'Dedicated to Lord Shiva',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Dedication Message in English
                        Text(
                          'This app is humbly dedicated to Lord Shiva — the supreme source of wisdom, stillness, and strength. May His grace guide your focus, discipline, and every step of your journey.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withAlpha(224),
                            fontSize: 13.8,
                            height: 1.55,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Signature Line
                        Text(
                          'Har Har Mahadev 🔱',
                          style: TextStyle(
                            color: _gold.withAlpha(240),
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 22),

                        // Glowing CTA Button
                        SpringTapScale(
                          onTap: _handleDismiss,
                          child: ShimmerSweep(
                            borderRadius: BorderRadius.circular(16),
                            duration: const Duration(milliseconds: 3200),
                            child: Container(
                              width: double.infinity,
                              height: 50,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [_saffron, _gold, Color(0xFFFDE68A)],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: _gold.withAlpha(110),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Begin with Blessings',
                                    style: TextStyle(
                                      color: Color(0xFF140F2D),
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    color: Color(0xFF140F2D),
                                    size: 19,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShivaAuraPainter extends CustomPainter {
  final double t;

  const _ShivaAuraPainter({required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final double angle = t * 2 * pi;
    final Offset center = Offset(size.width / 2, 108);

    // Soft divine radial glow behind the Om medallion
    canvas.drawCircle(
      center,
      115,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFBBF24).withAlpha(42),
            const Color(0xFF7C3AED).withAlpha(24),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: 115)),
    );

    // Subtle counter-rotating celestial arcs
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 66),
      angle,
      pi * 0.72,
      false,
      Paint()
        ..color = const Color(0xFFFBBF24).withAlpha(95)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 78),
      -angle * 0.8 + pi,
      pi * 0.55,
      false,
      Paint()
        ..color = const Color(0xFFA78BFA).withAlpha(80)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );

    // Gentle rising golden starlight motes
    final Paint motePaint = Paint();
    for (int i = 0; i < 12; i++) {
      final double sx = ((i * 29 + 11) % 92) / 100.0 + 0.04;
      final double sy = ((i * 47) % 100) / 100.0;
      final double yProg = (sy - t + 1.0) % 1.0;
      final double x = size.width * sx + sin(angle + i * 1.3) * 8.0;
      final double y = size.height * yProg;
      final double fade = sin(yProg * pi).clamp(0.0, 1.0);
      final int alpha = (115 * fade).round().clamp(0, 255);
      if (alpha > 5) {
        motePaint.color =
            (i.isEven ? const Color(0xFFFBBF24) : Colors.white).withAlpha(alpha);
        canvas.drawCircle(Offset(x, y), 1.3 + (i % 3) * 0.55, motePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ShivaAuraPainter old) => old.t != t;
}
