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
        builder: (_) => CustomizationScreen(settings: widget.settings),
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
                      children: _cachedPages,
                    ),
                  );

                  return Scaffold(
                    extendBody: !useTabletRail,
                    appBar: AppBar(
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
                              borderRadius: BorderRadius.circular(12),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 360),
                                curve: Curves.easeOutCubic,
                                width: 38,
                                height: 38,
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
                                  borderRadius: BorderRadius.circular(12),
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
                                    size: 20,
                                  ),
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
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 240),
                                        layoutBuilder:
                                            (currentChild, previousChildren) {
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
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.3,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 360),
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isLocked
                                            ? AppStatusColors.danger
                                            : activeTabColor,
                                        boxShadow: [
                                          BoxShadow(
                                            color: (isLocked
                                                    ? AppStatusColors.danger
                                                    : activeTabColor)
                                                .withAlpha(150),
                                            blurRadius: 8,
                                            spreadRadius: 1,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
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
                          pillKey: _devBtnKey,
                          tooltip: 'Meet the Developers',
                          icon: Icons.code_rounded,
                          color: AppStatusColors.violet,
                          onPressed: _openDevelopersSpace,
                        ),
                        const SizedBox(width: 6),
                        _appBarActionPill(
                          pillKey: _themeBtnKey,
                          tooltip: 'Theme: ${s.themeModeLabel} (tap to switch)',
                          color: AppStatusColors.warning,
                          onPressed: _handleThemeCycle,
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
                          pillKey: _customBtnKey,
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
    IconData? icon,
    Widget? customIcon,
  }) {
    return Tooltip(
      message: tooltip,
      child: SpringTapScale(
        onTap: onPressed,
        pressedScale: 0.86,
        child: Container(
          key: pillKey,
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
                duration: const Duration(milliseconds: 340),
                curve: Curves.easeOutExpo,
                top: (selectedIndex * _itemHeight) + 5,
                left: 8,
                right: 8,
                height: _itemHeight - 10,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 340),
                  decoration: BoxDecoration(
                    color: activeColor.withAlpha(isDark ? 56 : 30),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: activeColor.withAlpha(isDark ? 115 : 80),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withAlpha(isDark ? 58 : 30),
                        blurRadius: 14,
                        spreadRadius: 0.5,
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 340),
                curve: Curves.easeOutExpo,
                top: (selectedIndex * _itemHeight) + 19,
                left: 0,
                width: 3.5,
                height: 30,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 340),
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(6),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withAlpha(170),
                        blurRadius: 8,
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
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 6),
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
                    duration: const Duration(milliseconds: 340),
                    curve: Curves.easeOutExpo,
                    left: (selectedIndex * itemWidth) + 2,
                    top: 6,
                    bottom: 6,
                    width: itemWidth - 4,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 340),
                      decoration: BoxDecoration(
                        color: activeColor.withAlpha(isDark ? 56 : 30),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: activeColor.withAlpha(isDark ? 110 : 75),
                        ),
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 340),
                    curve: Curves.easeOutExpo,
                    left: (selectedIndex * itemWidth) + (itemWidth * 0.28),
                    top: 0,
                    width: itemWidth * 0.44,
                    height: 3,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 340),
                      decoration: BoxDecoration(
                        color: activeColor,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(6),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: activeColor.withAlpha(170),
                            blurRadius: 8,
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
                              AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 220),
                                style: TextStyle(
                                  fontSize: selected ? 10.5 : 9.8,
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
