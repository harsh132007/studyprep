import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';

class OnboardingScreen extends StatefulWidget {
  final AppSettingsController settings;

  const OnboardingScreen({
    super.key,
    required this.settings,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  late final AnimationController _ambientController;
  late final AnimationController _orbController;
  late final AnimationController _shakeController;
  late final AnimationController _launchController;

  late final TextEditingController _nameController;
  late final TextEditingController _classController;
  late final TextEditingController _examController;
  late final TextEditingController _ambitionController;
  late final TextEditingController _mottoController;

  int _currentPage = 0;
  double _pageOffset = 0.0;
  int _selectedAvatarIndex = 0;
  DateTime _selectedExamDate = DateTime.now().add(const Duration(days: 60));
  int _dailyTargetMinutes = 240;
  String _selectedStudyStyle = 'Evening Flow';
  int _selectedThemeMode = 1; // Defaults to rich Cosmic Dark for flagship wow-factor
  int _selectedAccentIndex = 0;

  bool _isLaunching = false;
  int _launchStage = 0;
  bool _nameError = false;

  static const List<String> _classPresets = [
    'Class 9',
    'Class 10',
    'Class 11',
    'Class 12',
    'Dropper / Aspirant',
    'College / B.Tech',
    'Medical / MBBS',
    'Competitive / Govt',
  ];

  static const List<({String label, IconData icon})> _examPresets = [
    (label: 'Board Exams', icon: Icons.school_rounded),
    (label: 'JEE Main / Adv', icon: Icons.bolt_rounded),
    (label: 'NEET UG', icon: Icons.biotech_rounded),
    (label: 'CUET UG', icon: Icons.menu_book_rounded),
    (label: 'UPSC CSE', icon: Icons.account_balance_rounded),
    (label: 'SSC / Banking', icon: Icons.workspace_premium_rounded),
    (label: 'GATE', icon: Icons.computer_rounded),
    (label: 'Semester Finals', icon: Icons.auto_stories_rounded),
  ];

  static const List<String> _ambitionPresets = [
    'Score 95%+ in Boards',
    'Crack IIT / Top NIT',
    'Become a Doctor (AIIMS)',
    'IAS / Civil Servant',
    'Top Rank in Competitive Exam',
    'Build My Own Startup',
  ];

  static const List<({String title, String subtitle, IconData icon, Color tint})>
      _studyStyles = [
    (
      title: 'Early Bird',
      subtitle: '5 AM – 10 AM',
      icon: Icons.wb_twilight_rounded,
      tint: Color(0xFFF59E0B),
    ),
    (
      title: 'Afternoon Pro',
      subtitle: '12 PM – 5 PM',
      icon: Icons.wb_sunny_rounded,
      tint: Color(0xFF0EA5E9),
    ),
    (
      title: 'Evening Flow',
      subtitle: '5 PM – 9 PM',
      icon: Icons.nights_stay_outlined,
      tint: Color(0xFF8B5CF6),
    ),
    (
      title: 'Night Owl',
      subtitle: '9 PM – 2 AM',
      icon: Icons.dark_mode_rounded,
      tint: Color(0xFFEC4899),
    ),
  ];

  static const List<String> _mottos = [
    'Small wins every day, big rank on exam day.',
    'Deep focus beats long distracted hours.',
    'Plan. Focus. Progress.',
    'Discipline today, freedom tomorrow.',
  ];

  @override
  void initState() {
    super.initState();
    final AppSettingsController s = widget.settings;
    _nameController = TextEditingController(
      text: s.studentName == 'Student' ? '' : s.studentName,
    );
    _classController = TextEditingController(text: s.studentClass);
    _examController = TextEditingController(
      text: s.examName == 'Final Examination' ? '' : s.examName,
    );
    _ambitionController = TextEditingController(text: s.studentAmbition);
    _mottoController = TextEditingController(
      text: s.tagline.isEmpty ? _mottos.first : s.tagline,
    );

    _selectedAvatarIndex = s.avatarIndex.clamp(0, kStudyBuddies.length - 1);
    _selectedExamDate = s.examDate;
    _dailyTargetMinutes = s.dailyTargetMinutes.clamp(60, 720);
    _selectedStudyStyle = s.studyStyle;
    _selectedThemeMode = s.themeModeIndex.clamp(0, 2);
    _selectedAccentIndex = s.accentColorIndex.clamp(0, kAccentPresets.length - 1);

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();

    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );

    _launchController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    _pageController.addListener(() {
      if (_pageController.hasClients && _pageController.page != null) {
        setState(() => _pageOffset = _pageController.page!);
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _ambientController.dispose();
    _orbController.dispose();
    _shakeController.dispose();
    _launchController.dispose();
    _nameController.dispose();
    _classController.dispose();
    _examController.dispose();
    _ambitionController.dispose();
    _mottoController.dispose();
    super.dispose();
  }

  // ---- Dynamic Palette for Live Theme Preview ----

  bool get _isDark => _selectedThemeMode != 0;
  bool get _isAmoled => _selectedThemeMode == 2;

  Color get _primary => kAccentPresets[_selectedAccentIndex].color;
  Color get _secondary => kAccentPresets[_selectedAccentIndex].secondary;

  Color get _bgBase => _isAmoled
      ? const Color(0xFF000000)
      : (_isDark ? const Color(0xFF090E22) : const Color(0xFFF4F1FF));

  Color get _cardSurface => _isAmoled
      ? const Color(0xE80D111E)
      : (_isDark ? const Color(0xDE141D3B) : const Color(0xEBFFFFFF));

  Color get _cardSurfaceAlt => _isAmoled
      ? const Color(0xFF151C2F)
      : (_isDark ? const Color(0xFF1B264C) : const Color(0xFFF6F4FF));

  Color get _borderColor => _isAmoled
      ? const Color(0xFF24304C)
      : (_isDark ? const Color(0xFF2B3A6A) : const Color(0xFFDCD6FA));

  Color get _textPrimary =>
      _isDark ? const Color(0xFFF8FAFC) : const Color(0xFF13112B);

  Color get _textSecondary =>
      _isDark ? const Color(0xFFA5B4FC) : const Color(0xFF5B5F82);

  String _formatDate(DateTime date) {
    const List<String> months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatHours(int mins) {
    final int h = mins ~/ 60;
    final int m = mins % 60;
    if (m == 0) return '${h}h / day';
    return '${h}h ${m}m / day';
  }

  String _paceTierLabel(int mins) {
    if (mins <= 150) return 'Steady Starter';
    if (mins <= 270) return 'Focused Achiever';
    if (mins <= 420) return 'Top Ranker Mode';
    return 'Ultra Beast Mode';
  }

  int _daysUntil(DateTime date) {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime target = DateTime(date.year, date.month, date.day);
    final int diff = target.difference(today).inDays;
    return diff < 0 ? 0 : diff;
  }

  Future<void> _pickExamDate() async {
    HapticFeedback.selectionClick();
    final DateTime now = DateTime.now();
    final DateTime initial = _selectedExamDate.isBefore(now)
        ? now.add(const Duration(days: 30))
        : _selectedExamDate;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) {
      setState(() => _selectedExamDate = picked);
    }
  }

  void _goNext() {
    FocusScope.of(context).unfocus();
    if (_currentPage == 1 && _nameController.text.trim().isEmpty) {
      HapticFeedback.heavyImpact();
      setState(() => _nameError = true);
      _shakeController.forward(from: 0.0);
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter your name so StudyPrep can personalize your space!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    HapticFeedback.selectionClick();
    if (_currentPage < 3) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutExpo,
      );
    } else {
      _runCinematicLaunch();
    }
  }

  void _goBack() {
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _runCinematicLaunch() async {
    if (_isLaunching) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _isLaunching = true;
      _launchStage = 1;
    });
    _launchController.forward(from: 0.0);

    await Future<void>.delayed(const Duration(milliseconds: 580));
    if (!mounted) return;
    HapticFeedback.selectionClick();
    setState(() => _launchStage = 2);

    await Future<void>.delayed(const Duration(milliseconds: 580));
    if (!mounted) return;
    HapticFeedback.selectionClick();
    setState(() => _launchStage = 3);

    await Future<void>.delayed(const Duration(milliseconds: 580));
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() => _launchStage = 4);

    await Future<void>.delayed(const Duration(milliseconds: 460));
    if (!mounted) return;

    await widget.settings.completeOnboarding(
      name: _nameController.text,
      classLevel: _classController.text,
      targetExam: _examController.text,
      ambition: _ambitionController.text,
      targetExamDate: _selectedExamDate,
      dailyMins: _dailyTargetMinutes,
      preferredStudyStyle: _selectedStudyStyle,
      buddyIndex: _selectedAvatarIndex,
      personalTagline: _mottoController.text,
      themeIndex: _selectedThemeMode,
      accentIdx: _selectedAccentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final StudyBuddyPreset buddy = kStudyBuddies[_selectedAvatarIndex];
    final Color primary = _primary;
    final Color secondary = _secondary;

    return Scaffold(
      backgroundColor: _bgBase,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        color: _bgBase,
        child: Stack(
          children: [
            // Living Aurora Mesh + Floating Starfield Backdrop
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _ambientController,
                    builder: (context, _) {
                      return CustomPaint(
                        painter: _OnboardingAuroraPainter(
                          t: _ambientController.value,
                          pageProgress: _pageOffset / 3.0,
                          primary: primary,
                          secondary: secondary,
                          isDark: _isDark,
                          isAmoled: _isAmoled,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

            // Main Interactive 4-Step Wizard
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    children: [
                      _buildTopProgressHeader(primary),
                      Expanded(
                        child: PageView.builder(
                          controller: _pageController,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: 4,
                          onPageChanged: (idx) {
                            setState(() => _currentPage = idx);
                          },
                          itemBuilder: (context, index) {
                            final double delta = (_pageOffset - index).clamp(-1.0, 1.0);
                            final double scale = (1.0 - (delta.abs() * 0.06)).clamp(0.92, 1.0);
                            final double opacity = (1.0 - (delta.abs() * 0.55)).clamp(0.25, 1.0);

                            Widget page;
                            switch (index) {
                              case 0:
                                page = _buildWelcomePage(primary, secondary, buddy);
                                break;
                              case 1:
                                page = _buildStudentIdentityPage(primary, secondary, buddy);
                                break;
                              case 2:
                                page = _buildGoalAndAmbitionPage(primary, secondary);
                                break;
                              default:
                                page = _buildStudyVibePage(primary, secondary);
                                break;
                            }

                            return Opacity(
                              opacity: opacity,
                              child: Transform.scale(
                                scale: scale,
                                child: page,
                              ),
                            );
                          },
                        ),
                      ),
                      _buildBottomCtaBar(primary, secondary),
                    ],
                  ),
                ),
              ),
            ),

            // Cinematic "Personalizing Your Space" Overlay
            if (_isLaunching)
              Positioned.fill(
                child: _buildCinematicLaunchOverlay(primary, secondary, buddy),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // TOP HEADER WITH FLUID PROGRESS BAR & STEP BADGE
  // ==========================================================================

  Widget _buildTopProgressHeader(Color primary) {
    final double targetProgress = (_currentPage + 1) / 4.0;
    const List<String> stepNames = [
      'Welcome',
      'Identity',
      'Exam Goal',
      'Focus Vibe',
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Column(
        children: [
          Row(
            children: [
              AnimatedOpacity(
                opacity: _currentPage > 0 ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 220),
                child: IgnorePointer(
                  ignoring: _currentPage == 0,
                  child: _SpringButton(
                    onTap: _goBack,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: _cardSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: _textPrimary,
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'STEP ${_currentPage + 1} OF 4',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                            color: primary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '• ${stepNames[_currentPage]}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        height: 6,
                        width: double.infinity,
                        color: _borderColor.withAlpha(140),
                        alignment: Alignment.centerLeft,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: targetProgress),
                          duration: const Duration(milliseconds: 420),
                          curve: Curves.easeOutExpo,
                          builder: (context, val, _) {
                            return FractionallySizedBox(
                              widthFactor: val.clamp(0.05, 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [primary, _secondary],
                                  ),
                                  borderRadius: BorderRadius.circular(99),
                                  boxShadow: [
                                    BoxShadow(
                                      color: primary.withAlpha(140),
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              TextButton(
                onPressed: widget.settings.skipOnboarding,
                style: TextButton.styleFrom(
                  foregroundColor: _textSecondary,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text(
                  'Skip',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // BOTTOM GLOWING CTA BAR
  // ==========================================================================

  Widget _buildBottomCtaBar(Color primary, Color secondary) {
    final String label = _currentPage == 0
        ? 'Begin Personalization'
        : (_currentPage == 3 ? 'Launch My Focus Space' : 'Continue');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: _SpringButton(
        onTap: _goNext,
        pressedScale: 0.96,
        child: Container(
          width: double.infinity,
          height: 56,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primary, Color.lerp(primary, secondary, 0.55) ?? secondary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: primary.withAlpha(_isDark ? 120 : 88),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              child: Row(
                key: ValueKey<int>(_currentPage),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Icon(
                    _currentPage == 3
                        ? Icons.rocket_launch_rounded
                        : Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // PAGE 1: FLAGSHIP REACTIVE ORB WELCOME
  // ==========================================================================

  Widget _buildWelcomePage(
    Color primary,
    Color secondary,
    StudyBuddyPreset buddy,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
      child: Column(
        children: [
          const SizedBox(height: 6),
          // Reactive Breathing Focus Orb with Dual Counter-Rotating Rings
          _StaggerReveal(
            delayMs: 60,
            child: SizedBox(
              width: 190,
              height: 190,
              child: AnimatedBuilder(
                animation: _orbController,
                builder: (context, child) {
                  final double t = _orbController.value;
                  final double dy = sin(t * 2 * pi) * -6.0;
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(190, 190),
                        painter: _ReactiveFocusOrbPainter(
                          t: t,
                          primary: primary,
                          secondary: secondary,
                          isDark: _isDark,
                        ),
                      ),
                      Transform.translate(
                        offset: Offset(0, dy),
                        child: child,
                      ),
                    ],
                  );
                },
                child: Container(
                  width: 98,
                  height: 98,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        primary.withAlpha(235),
                        secondary.withAlpha(235),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(
                      color: Colors.white.withAlpha(200),
                      width: 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withAlpha(115),
                        blurRadius: 24,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    buddy.emoji,
                    style: const TextStyle(fontSize: 48),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _StaggerReveal(
            delayMs: 140,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: primary.withAlpha(_isDark ? 45 : 24),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: primary.withAlpha(90)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome_rounded, color: primary, size: 15),
                  const SizedBox(width: 6),
                  Text(
                    'STUDYPREP • DEEP FOCUS ENGINE',
                    style: TextStyle(
                      color: primary,
                      fontSize: 11.2,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          _StaggerReveal(
            delayMs: 210,
            child: Text(
              'Reclaim Your Focus.\nMaster Every Exam.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                height: 1.15,
                fontWeight: FontWeight.w900,
                color: _textPrimary,
                letterSpacing: -0.6,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _StaggerReveal(
            delayMs: 280,
            child: Text(
              'Built for serious students who want distraction-free focus, structured board & competitive roadmaps, and real progress.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.48,
                color: _textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 22),

          // 3 Staggered Frosted-Glass Flagship Feature Cards
          _StaggerReveal(
            delayMs: 340,
            child: _featureShowcaseCard(
              icon: Icons.shield_rounded,
              color: const Color(0xFF10B981),
              title: 'Focus Guard & App Blocker',
              subtitle:
                  'Auto-DND, passcode focus lock & ambient study sessions so distractions never break your flow.',
            ),
          ),
          const SizedBox(height: 10),
          _StaggerReveal(
            delayMs: 420,
            child: _featureShowcaseCard(
              icon: Icons.route_rounded,
              color: primary,
              title: 'Board & Competitive Roadmaps',
              subtitle:
                  'CBSE, ICSE, State Boards, JEE, NEET, UPSC & more — auto-split into daily study targets.',
            ),
          ),
          const SizedBox(height: 10),
          _StaggerReveal(
            delayMs: 500,
            child: _featureShowcaseCard(
              icon: Icons.insights_rounded,
              color: const Color(0xFFF97316),
              title: 'Post-Study Tests & 1–10 Analytics',
              subtitle:
                  'Verify retention right after studying, track streaks & pinpoint weak chapters automatically.',
            ),
          ),
        ],
      ),
    );
  }

  Widget _featureShowcaseCard({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withAlpha(_isDark ? 45 : 26),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withAlpha(90)),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.2,
                    height: 1.35,
                    color: _textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // PAGE 2: LIVE HOLOGRAPHIC STUDENT ID + IDENTITY & BUDDY
  // ==========================================================================

  Widget _buildStudentIdentityPage(
    Color primary,
    Color secondary,
    StudyBuddyPreset buddy,
  ) {
    final String liveName = _nameController.text.trim().isEmpty
        ? 'Future Topper'
        : _nameController.text.trim();
    final String liveClass = _classController.text.trim().isEmpty
        ? 'Select Class / Course'
        : _classController.text.trim();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              'Create Your Scholar Profile',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: _textPrimary,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              'Watch your live Focus Pass update as you personalize it.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: _textSecondary),
            ),
          ),
          const SizedBox(height: 16),

          // Live Holographic Focus Pass Card
          _StaggerReveal(
            delayMs: 50,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    primary.withAlpha(_isDark ? 210 : 230),
                    secondary.withAlpha(_isDark ? 195 : 215),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: primary.withAlpha(85),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(42),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withAlpha(140),
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      transitionBuilder: (child, anim) =>
                          ScaleTransition(scale: anim, child: child),
                      child: Text(
                        buddy.emoji,
                        key: ValueKey<int>(_selectedAvatarIndex),
                        style: const TextStyle(fontSize: 30),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'STUDYPREP SCHOLAR PASS',
                          style: TextStyle(
                            color: Colors.white.withAlpha(195),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          liveName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$liveClass • ${buddy.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withAlpha(225),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.verified_rounded,
                    color: Colors.white.withAlpha(230),
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          _glassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'What should we call you? *',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedBuilder(
                  animation: _shakeController,
                  builder: (context, child) {
                    final double dx =
                        sin(_shakeController.value * pi * 6) * 8.0;
                    return Transform.translate(
                      offset: Offset(dx, 0),
                      child: child,
                    );
                  },
                  child: TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    style: TextStyle(
                      color: _textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    onChanged: (_) {
                      setState(() {
                        if (_nameError) _nameError = false;
                      });
                    },
                    decoration: _inputDecoration(
                      hint: 'e.g., Harsh, Ananya, Aarav...',
                      icon: Icons.face_retouching_natural_rounded,
                      primary: _nameError ? const Color(0xFFF43F5E) : primary,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Choose Your Study Companion',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(kStudyBuddies.length, (i) {
                    final StudyBuddyPreset b = kStudyBuddies[i];
                    final bool sel = i == _selectedAvatarIndex;
                    return _SpringButton(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedAvatarIndex = i);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: sel
                              ? b.accent.withAlpha(_isDark ? 55 : 28)
                              : _cardSurfaceAlt,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: sel ? b.accent : _borderColor,
                            width: sel ? 1.8 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(b.emoji, style: const TextStyle(fontSize: 18)),
                            const SizedBox(width: 6),
                            Text(
                              b.name,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight:
                                    sel ? FontWeight.w800 : FontWeight.w600,
                                color: sel ? b.accent : _textPrimary,
                              ),
                            ),
                            if (sel) ...[
                              const SizedBox(width: 5),
                              Icon(
                                Icons.check_circle_rounded,
                                size: 14,
                                color: b.accent,
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 18),
                Text(
                  'Your Class / Academic Level',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: _classPresets.map((cls) {
                    final bool sel =
                        _classController.text.trim().toLowerCase() ==
                            cls.toLowerCase();
                    return _selectPill(
                      label: cls,
                      selected: sel,
                      color: primary,
                      onTap: () => setState(() => _classController.text = cls),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _classController,
                  textCapitalization: TextCapitalization.words,
                  style: TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: _inputDecoration(
                    hint: 'Or type custom class / degree...',
                    icon: Icons.school_rounded,
                    primary: primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // PAGE 3: EXAM TARGET, AMBITION & LIVE COUNTDOWN
  // ==========================================================================

  Widget _buildGoalAndAmbitionPage(Color primary, Color secondary) {
    final String firstName = _nameController.text.trim().isEmpty
        ? 'Scholar'
        : _nameController.text.trim().split(' ').first;
    final int daysLeft = _daysUntil(_selectedExamDate);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              'Set Your Mission, $firstName',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: _textPrimary,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              'Your exam countdown & dream goal stay front-and-center to fuel focus.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: _textSecondary),
            ),
          ),
          const SizedBox(height: 16),

          _glassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Target Exam / Goal',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _examPresets.map((ex) {
                    final bool sel =
                        _examController.text.trim().toLowerCase() ==
                            ex.label.toLowerCase();
                    return _selectPill(
                      label: ex.label,
                      icon: ex.icon,
                      selected: sel,
                      color: primary,
                      onTap: () =>
                          setState(() => _examController.text = ex.label),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _examController,
                  textCapitalization: TextCapitalization.words,
                  style: TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: _inputDecoration(
                    hint: 'e.g., CBSE Class 12 Boards, JEE 2027, NEET...',
                    icon: Icons.emoji_events_rounded,
                    primary: primary,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Your Big Ambition',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: _ambitionPresets.map((amb) {
                    final bool sel =
                        _ambitionController.text.trim().toLowerCase() ==
                            amb.toLowerCase();
                    return _selectPill(
                      label: amb,
                      selected: sel,
                      color: const Color(0xFFEC4899),
                      onTap: () =>
                          setState(() => _ambitionController.text = amb),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _ambitionController,
                  textCapitalization: TextCapitalization.sentences,
                  style: TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: _inputDecoration(
                    hint: 'Write the dream you are working hard for...',
                    icon: Icons.auto_awesome_rounded,
                    primary: primary,
                  ),
                ),
                const SizedBox(height: 18),

                // Live Exam Countdown Banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        primary.withAlpha(_isDark ? 50 : 24),
                        secondary.withAlpha(_isDark ? 36 : 18),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: primary.withAlpha(95)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: primary.withAlpha(_isDark ? 65 : 32),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              Icons.calendar_month_rounded,
                              color: primary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Target Exam Date',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: _textSecondary,
                                  ),
                                ),
                                Row(
                                  children: [
                                    Text(
                                      _formatDate(_selectedExamDate),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: _textPrimary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    TweenAnimationBuilder<double>(
                                      tween: Tween<double>(
                                        end: daysLeft.toDouble(),
                                      ),
                                      duration:
                                          const Duration(milliseconds: 420),
                                      curve: Curves.easeOutCubic,
                                      builder: (context, val, _) {
                                        return Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: primary,
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                          child: Text(
                                            '${val.round()}d left',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          FilledButton.tonal(
                            onPressed: _pickExamDate,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            child: const Text('Pick'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: const [30, 60, 90, 120, 180].map((d) {
                          return InkWell(
                            borderRadius: BorderRadius.circular(99),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _selectedExamDate =
                                    DateTime.now().add(Duration(days: d));
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _cardSurface,
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Text(
                                '+${d}d',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // PAGE 4: FOCUS RHYTHM, DAILY TARGET & LIVE AESTHETIC STUDIO
  // ==========================================================================

  Widget _buildStudyVibePage(Color primary, Color secondary) {
    final String tier = _paceTierLabel(_dailyTargetMinutes);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              'Design Your Focus Vibe',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: _textPrimary,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              'Tap any theme or accent color to preview it live right now.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: _textSecondary),
            ),
          ),
          const SizedBox(height: 16),

          _glassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Peak Focus Rhythm',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.35,
                  children: _studyStyles.map((st) {
                    final bool sel = _selectedStudyStyle == st.title;
                    return _SpringButton(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedStudyStyle = st.title);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: sel
                              ? st.tint.withAlpha(_isDark ? 55 : 26)
                              : _cardSurfaceAlt,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: sel ? st.tint : _borderColor,
                            width: sel ? 1.8 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: st.tint.withAlpha(_isDark ? 65 : 30),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(st.icon, color: st.tint, size: 18),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    st.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.2,
                                      fontWeight: FontWeight.w800,
                                      color: sel ? st.tint : _textPrimary,
                                    ),
                                  ),
                                  Text(
                                    st.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: _textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daily Focus Goal',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: _textPrimary,
                            ),
                          ),
                          Text(
                            tier,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: primary.withAlpha(_isDark ? 55 : 26),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: primary.withAlpha(110)),
                      ),
                      child: Text(
                        _formatHours(_dailyTargetMinutes),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: primary,
                        ),
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _dailyTargetMinutes.toDouble().clamp(60.0, 720.0),
                  min: 60,
                  max: 720,
                  divisions: 22,
                  activeColor: primary,
                  onChanged: (v) =>
                      setState(() => _dailyTargetMinutes = v.round()),
                ),
                const SizedBox(height: 12),
                Text(
                  'Live Theme Preview',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _themeModeTile(
                        label: 'Light',
                        icon: Icons.wb_sunny_rounded,
                        index: 0,
                        primary: primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _themeModeTile(
                        label: 'Cosmic Dark',
                        icon: Icons.dark_mode_rounded,
                        index: 1,
                        primary: primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _themeModeTile(
                        label: 'AMOLED',
                        icon: Icons.contrast_rounded,
                        index: 2,
                        primary: primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Accent Signature Color',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: List.generate(kAccentPresets.length, (i) {
                    final AccentPreset p = kAccentPresets[i];
                    final bool sel = i == _selectedAccentIndex;
                    return _SpringButton(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedAccentIndex = i);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: p.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: sel
                                ? Colors.white
                                : Colors.white.withAlpha(45),
                            width: sel ? 3 : 1,
                          ),
                          boxShadow: sel
                              ? [
                                  BoxShadow(
                                    color: p.color.withAlpha(155),
                                    blurRadius: 14,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                        child: sel
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 18,
                              )
                            : null,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 16),
                Text(
                  'Personal Focus Motto',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _mottoController,
                  style: TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: _inputDecoration(
                    hint: 'Your daily focus reminder...',
                    icon: Icons.favorite_rounded,
                    primary: primary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _mottos.map((m) {
                    return _selectPill(
                      label: m,
                      selected: _mottoController.text.trim() == m,
                      color: primary,
                      onTap: () => setState(() => _mottoController.text = m),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _themeModeTile({
    required String label,
    required IconData icon,
    required int index,
    required Color primary,
  }) {
    final bool sel = _selectedThemeMode == index;
    return _SpringButton(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedThemeMode = index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: sel ? primary.withAlpha(_isDark ? 55 : 28) : _cardSurfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: sel ? primary : _borderColor,
            width: sel ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 19, color: sel ? primary : _textSecondary),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                color: sel ? primary : _textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // CINEMATIC "BUILDING YOUR FOCUS SPACE" LAUNCH OVERLAY
  // ==========================================================================

  Widget _buildCinematicLaunchOverlay(
    Color primary,
    Color secondary,
    StudyBuddyPreset buddy,
  ) {
    final String name = _nameController.text.trim().isEmpty
        ? 'Scholar'
        : _nameController.text.trim().split(' ').first;
    final String exam = _examController.text.trim().isEmpty
        ? 'Your Target Exam'
        : _examController.text.trim();
    final int daysLeft = _daysUntil(_selectedExamDate);

    final List<String> steps = [
      'Calibrating Focus Guard & Smart Reminders',
      'Locking in $exam ($daysLeft days countdown)',
      'Styling your dashboard with ${buddy.name}',
      'Welcome to your Focus Space, $name!',
    ];

    return Container(
      color: _bgBase.withAlpha(245),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 150,
                  height: 150,
                  child: AnimatedBuilder(
                    animation: _orbController,
                    builder: (context, child) {
                      return CustomPaint(
                        painter: _ReactiveFocusOrbPainter(
                          t: _orbController.value,
                          primary: primary,
                          secondary: secondary,
                          isDark: _isDark,
                        ),
                        child: Center(child: child),
                      );
                    },
                    child: Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [primary, secondary],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: primary.withAlpha(140),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        buddy.emoji,
                        style: const TextStyle(fontSize: 40),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'Crafting Your Focus Space',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _cardSurface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    children: List.generate(steps.length, (i) {
                      final bool done = _launchStage > i;
                      final bool current = _launchStage == i + 1;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 280),
                          opacity: done ? 1.0 : 0.35,
                          child: Row(
                            children: [
                              AnimatedScale(
                                scale: done ? 1.0 : 0.75,
                                duration: const Duration(milliseconds: 260),
                                curve: Curves.easeOutBack,
                                child: Icon(
                                  done
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  color: done
                                      ? const Color(0xFF10B981)
                                      : _textSecondary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  steps[i],
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: current
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: _textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // SHARED REUSABLE UI HELPERS
  // ==========================================================================

  Widget _glassCard({required Widget child}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(_isDark ? 65 : 14),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _selectPill({
    required String label,
    IconData? icon,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return _SpringButton(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? color.withAlpha(_isDark ? 55 : 26) : _cardSurfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : _borderColor,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: selected ? color : _textSecondary),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? color : _textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    required Color primary,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: _textSecondary.withAlpha(165), fontSize: 13.5),
      prefixIcon: Icon(icon, color: primary, size: 20),
      filled: true,
      fillColor: _cardSurfaceAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: _borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: _borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: primary, width: 2),
      ),
    );
  }
}

// =============================================================================
// SELF-CONTAINED FLAGSHIP ONBOARDING ANIMATIONS & PAINTERS
// =============================================================================

class _SpringButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  const _SpringButton({
    required this.child,
    this.onTap,
    this.pressedScale = 0.94,
  });

  @override
  State<_SpringButton> createState() => _SpringButtonState();
}

class _SpringButtonState extends State<_SpringButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

class _StaggerReveal extends StatefulWidget {
  final Widget child;
  final int delayMs;

  const _StaggerReveal({
    required this.child,
    this.delayMs = 0,
  });

  @override
  State<_StaggerReveal> createState() => _StaggerRevealState();
}

class _StaggerRevealState extends State<_StaggerReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _curve;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _curve = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutExpo);
    if (widget.delayMs <= 0) {
      _ctrl.forward();
    } else {
      Future<void>.delayed(Duration(milliseconds: widget.delayMs), () {
        if (!_disposed && mounted) {
          _ctrl.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) {
        final double v = _curve.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 20.0 * (1.0 - v)),
            child: Transform.scale(
              scale: 0.96 + (0.04 * v),
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _OnboardingAuroraPainter extends CustomPainter {
  final double t;
  final double pageProgress;
  final Color primary;
  final Color secondary;
  final bool isDark;
  final bool isAmoled;

  const _OnboardingAuroraPainter({
    required this.t,
    required this.pageProgress,
    required this.primary,
    required this.secondary,
    required this.isDark,
    required this.isAmoled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double angle = t * 2 * pi;
    final double baseDim = max(size.width, size.height);
    const Color rosePop = Color(0xFFEC4899);

    final int aPrimary = isAmoled ? 48 : (isDark ? 78 : 54);
    final int aSecondary = isAmoled ? 38 : (isDark ? 64 : 48);
    final int aRose = isAmoled ? 30 : (isDark ? 52 : 44);

    void drawOrb(Offset center, double radius, Color color, int alpha) {
      final Paint paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withAlpha(alpha),
            color.withAlpha((alpha * 0.35).round()),
            color.withAlpha(0),
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    drawOrb(
      Offset(
        size.width * (0.18 + 0.14 * pageProgress + 0.06 * sin(angle)),
        size.height * (0.14 + 0.05 * cos(angle)),
      ),
      baseDim * 0.45,
      primary,
      aPrimary,
    );

    drawOrb(
      Offset(
        size.width * (0.86 - 0.14 * pageProgress + 0.05 * cos(angle * 0.8)),
        size.height * (0.28 + 0.07 * sin(angle)),
      ),
      baseDim * 0.38,
      rosePop,
      aRose,
    );

    drawOrb(
      Offset(
        size.width * (0.72 + 0.08 * sin(angle * 0.7 + 1.0)),
        size.height * (0.86 + 0.05 * cos(angle)),
      ),
      baseDim * 0.44,
      secondary,
      aSecondary,
    );

    // Soft floating starlight motes
    for (int i = 0; i < 14; i++) {
      final double sx = ((i * 41) % 100) / 100.0;
      final double sy = ((i * 59) % 100) / 100.0;
      final double yProg = (sy - t + 1.0) % 1.0;
      final double x = size.width * sx + sin(angle + i) * 12.0;
      final double y = size.height * yProg;
      final double fade = sin(yProg * pi).clamp(0.0, 1.0);
      final Color c = i.isEven
          ? (isDark ? Colors.white : primary)
          : (i % 3 == 0 ? secondary : rosePop);
      final int alpha = ((isDark ? 92 : 62) * fade).round();
      if (alpha > 4) {
        canvas.drawCircle(
          Offset(x, y),
          1.5 + (i % 3) * 0.65,
          Paint()..color = c.withAlpha(alpha),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _OnboardingAuroraPainter old) =>
      old.t != t ||
      old.pageProgress != pageProgress ||
      old.primary != primary ||
      old.secondary != secondary ||
      old.isDark != isDark ||
      old.isAmoled != isAmoled;
}

class _ReactiveFocusOrbPainter extends CustomPainter {
  final double t;
  final Color primary;
  final Color secondary;
  final bool isDark;

  const _ReactiveFocusOrbPainter({
    required this.t,
    required this.primary,
    required this.secondary,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double r = size.width / 2 - 14;
    final double angle = t * 2 * pi;
    final double pulse = (sin(angle) + 1) / 2;

    // Breathing halo
    final double haloR = r + 6 + (pulse * 10);
    canvas.drawCircle(
      center,
      haloR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            primary.withAlpha(isDark ? 72 : 45),
            secondary.withAlpha(isDark ? 35 : 20),
            primary.withAlpha(0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: haloR)),
    );

    // Outer orbital track
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = primary.withAlpha(isDark ? 55 : 42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Sweeping luminous arc 1
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r),
      angle,
      pi * 0.72,
      false,
      Paint()
        ..shader = SweepGradient(
          startAngle: angle,
          endAngle: angle + pi * 0.72,
          colors: [
            primary.withAlpha(0),
            primary.withAlpha(210),
            Colors.white.withAlpha(235),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round,
    );

    // Counter-rotating inner ring
    final double innerR = r - 14;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: innerR),
      -angle * 1.4,
      pi * 0.55,
      false,
      Paint()
        ..color = secondary.withAlpha(180)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    // Orbiting spark dot
    final double sparkAngle = angle + pi * 0.72;
    final Offset spark = Offset(
      center.dx + cos(sparkAngle) * r,
      center.dy + sin(sparkAngle) * r,
    );
    canvas.drawCircle(spark, 6.0, Paint()..color = primary.withAlpha(115));
    canvas.drawCircle(spark, 2.8, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _ReactiveFocusOrbPainter old) =>
      old.t != t ||
      old.primary != primary ||
      old.secondary != secondary ||
      old.isDark != isDark;
}
