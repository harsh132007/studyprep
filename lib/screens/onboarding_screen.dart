import 'dart:math';
import 'package:flutter/material.dart';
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
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  late final AnimationController _floatController;

  late final TextEditingController _nameController;
  late final TextEditingController _classController;
  late final TextEditingController _examController;
  late final TextEditingController _ambitionController;
  late final TextEditingController _mottoController;

  int _currentPage = 0;
  int _selectedAvatarIndex = 0;
  DateTime _selectedExamDate = DateTime.now().add(const Duration(days: 45));
  int _dailyTargetMinutes = 240;
  String _selectedStudyStyle = 'Evening Flow';
  int _selectedThemeMode = 0;
  int _selectedAccentIndex = 0;

  static const List<String> _classPresets = [
    'Class 9',
    'Class 10',
    'Class 11',
    'Class 12',
    'Dropper / Aspirant',
    'College / B.Tech',
    'Medical / MBBS',
    'Postgrad / Competitive',
  ];

  static const List<String> _examPresets = [
    'Board Exams',
    'JEE Main / Adv',
    'NEET UG',
    'UPSC CSE',
    'CUET',
    'GATE',
    'Semester Finals',
    'Skill Mastery',
  ];

  static const List<String> _ambitionPresets = [
    'Become a Doctor 🩺',
    'IIT / Top Engineer 💻',
    'IAS / Civil Servant 🏛️',
    'Score 95%+ in Boards 🌟',
    'Research Scientist 🔬',
    'Build My Own Startup 🚀',
  ];

  static const List<({String title, String subtitle, String emoji})>
      _studyStyles = [
    (title: 'Early Bird', subtitle: '5 AM – 10 AM', emoji: '🌅'),
    (title: 'Afternoon Pro', subtitle: '12 PM – 5 PM', emoji: '☀️'),
    (title: 'Evening Flow', subtitle: '5 PM – 9 PM', emoji: '🌆'),
    (title: 'Night Owl', subtitle: '9 PM – 2 AM', emoji: '🌙'),
  ];

  static const List<String> _cuteMottos = [
    'Small steps every day, big dreams on the way ✨',
    'Stay focused, stay kind, make yourself proud 🌸',
    'Plan. Focus. Progress. 🚀',
    'Consistency beats talent every single day 💫',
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
      text: s.tagline.isEmpty ? _cuteMottos.first : s.tagline,
    );

    _selectedAvatarIndex = s.avatarIndex;
    _selectedExamDate = s.examDate;
    _dailyTargetMinutes = s.dailyTargetMinutes;
    _selectedStudyStyle = s.studyStyle;
    _selectedThemeMode = s.themeModeIndex;
    _selectedAccentIndex = s.accentColorIndex;

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _floatController.dispose();
    _nameController.dispose();
    _classController.dispose();
    _examController.dispose();
    _ambitionController.dispose();
    _mottoController.dispose();
    super.dispose();
  }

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

  int _daysUntil(DateTime date) {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime target = DateTime(date.year, date.month, date.day);
    final int diff = target.difference(today).inDays;
    return diff < 0 ? 0 : diff;
  }

  Future<void> _pickExamDate() async {
    final DateTime now = DateTime.now();
    final DateTime initial = _selectedExamDate.isBefore(now)
        ? now.add(const Duration(days: 15))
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tell me your name so I can greet you properly! 🌸'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (_currentPage < 3) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishOnboarding();
    }
  }

  void _goBack() {
    FocusScope.of(context).unfocus();
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _finishOnboarding() async {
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
    final Color primary = kAccentPresets[_selectedAccentIndex].color;
    final StudyBuddyPreset buddy = kStudyBuddies[_selectedAvatarIndex];

    // Cute warm pastel gradient backdrop
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFFFFF5F7), // Soft blush cream
              Color(0xFFF5F0FF), // Cozy lavender mist
              Color(0xFFEEF7FF), // Gentle sky pastel
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            // Cute decorative pastel blobs in background
            Positioned(
              top: -60,
              right: -40,
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFBCFE8).withAlpha(110),
                ),
              ),
            ),
            Positioned(
              bottom: -70,
              left: -50,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFDDD6FE).withAlpha(115),
                ),
              ),
            ),
            Positioned(
              top: 140,
              left: -30,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFEF08A).withAlpha(110),
                ),
              ),
            ),

            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    children: [
                      // Top Bar: Step Dots + Skip Button
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
                        child: Row(
                          children: [
                            if (_currentPage > 0)
                              IconButton(
                                tooltip: 'Back',
                                onPressed: _goBack,
                                icon: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  color: Color(0xFF334155),
                                  size: 19,
                                ),
                              )
                            else
                              const SizedBox(width: 44),
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(4, (i) {
                                  final bool active = i == _currentPage;
                                  final bool done = i < _currentPage;
                                  return AnimatedContainer(
                                    duration: const Duration(milliseconds: 240),
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    height: 8,
                                    width: active ? 28 : 10,
                                    decoration: BoxDecoration(
                                      color: active
                                          ? primary
                                          : (done
                                              ? primary.withAlpha(130)
                                              : const Color(0xFFCBD5E1)),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  );
                                }),
                              ),
                            ),
                            TextButton(
                              onPressed: widget.settings.skipOnboarding,
                              child: const Text(
                                'Skip',
                                style: TextStyle(
                                  color: Color(0xFF64748B),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Main 4-Step Wizard Pages
                      Expanded(
                        child: PageView(
                          controller: _pageController,
                          physics: const NeverScrollableScrollPhysics(),
                          onPageChanged: (idx) {
                            setState(() => _currentPage = idx);
                          },
                          children: [
                            _buildWelcomePage(primary, buddy),
                            _buildStudentIdentityPage(primary),
                            _buildGoalAndAmbitionPage(primary),
                            _buildStudyVibePage(primary),
                          ],
                        ),
                      ),

                      // Bottom Action Bar
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
                        child: SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: primary,
                              foregroundColor: Colors.white,
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            onPressed: _goNext,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  _currentPage == 0
                                      ? "Let's Set Up Your Cozy Space"
                                      : (_currentPage == 3
                                          ? 'Start My Study Journey ✨'
                                          : 'Continue'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  _currentPage == 3
                                      ? Icons.rocket_launch_rounded
                                      : Icons.arrow_forward_rounded,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // PAGE 1: CUTE WARM WELCOME GREETING
  // ==========================================================================

  Widget _buildWelcomePage(Color primary, StudyBuddyPreset buddy) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        children: [
          const SizedBox(height: 12),
          // Floating Cute Study Buddy Emblem
          AnimatedBuilder(
            animation: _floatController,
            builder: (context, child) {
              final double dy = sin(_floatController.value * pi) * -9;
              return Transform.translate(
                offset: Offset(0, dy),
                child: child,
              );
            },
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 152,
                  height: 152,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withAlpha(220),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withAlpha(38),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 124,
                  height: 124,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: buddy.pastelBg,
                    border: Border.all(
                      color: Colors.white,
                      width: 4,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    buddy.emoji,
                    style: const TextStyle(fontSize: 62),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFEF08A),
                      shape: BoxShape.circle,
                    ),
                    child: const Text('✨', style: TextStyle(fontSize: 16)),
                  ),
                ),
                Positioned(
                  bottom: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFBCFE8),
                      shape: BoxShape.circle,
                    ),
                    child: const Text('📚', style: TextStyle(fontSize: 15)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(225),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: primary.withAlpha(55)),
            ),
            child: Text(
              '🌸  Welcome to StudyPrep  🌸',
              style: TextStyle(
                color: primary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Hey there, Future Achiever!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: Color(0xFF1E1B4B),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            "I'm so glad you're here! Let's turn your big dreams into calm, focused daily wins—one chapter at a time.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 26),

          // Cute Feature Highlight Cards
          _cuteCard(
            child: Column(
              children: [
                _welcomePerkRow(
                  emoji: '🗓️',
                  bg: const Color(0xFFE0E7FF),
                  title: 'Smart Syllabus & Planner',
                  desc:
                      'Build your chapters in seconds and auto-plan your days.',
                ),
                const Divider(height: 22, color: Color(0xFFF1F5F9)),
                _welcomePerkRow(
                  emoji: '🛡️',
                  bg: const Color(0xFFDCFCE7),
                  title: 'Distraction-Free Study Shield',
                  desc:
                      'Auto-DND, strict app blocker & cozy offline focus sounds.',
                ),
                const Divider(height: 22, color: Color(0xFFF1F5F9)),
                _welcomePerkRow(
                  emoji: '🎯',
                  bg: const Color(0xFFFEF3C7),
                  title: 'Instant Chapter Tests & 1–10 Ratings',
                  desc:
                      'Test what you just studied and master your weak spots.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _welcomePerkRow({
    required String emoji,
    required Color bg,
    required String title,
    required String desc,
  }) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(emoji, style: const TextStyle(fontSize: 22)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // PAGE 2: NAME, STUDY BUDDY AVATAR & CLASS / GRADE
  // ==========================================================================

  Widget _buildStudentIdentityPage(Color primary) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(
            child: Text(
              'First, tell me about you! ✨',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: Color(0xFF1E1B4B),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Center(
            child: Text(
              'Pick a cute study buddy and let us personalize StudyPrep for you.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
            ),
          ),
          const SizedBox(height: 20),

          _cuteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose Your Study Buddy',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: List.generate(kStudyBuddies.length, (i) {
                    final StudyBuddyPreset b = kStudyBuddies[i];
                    final bool sel = i == _selectedAvatarIndex;
                    return InkWell(
                      onTap: () => setState(() => _selectedAvatarIndex = i),
                      borderRadius: BorderRadius.circular(16),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: sel ? b.pastelBg : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: sel ? b.accent : const Color(0xFFE2E8F0),
                            width: sel ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(b.emoji, style: const TextStyle(fontSize: 20)),
                            const SizedBox(width: 6),
                            Text(
                              b.name,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight:
                                    sel ? FontWeight.w800 : FontWeight.w600,
                                color: sel
                                    ? b.accent
                                    : const Color(0xFF334155),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 20),
                const Text(
                  'What is your name? *',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: _cuteInputDecoration(
                    hint: 'e.g., Harsh, Ananya, Aarav...',
                    icon: Icons.face_retouching_natural_rounded,
                    primary: primary,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Which Class / Course are you in?',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _classPresets.map((cls) {
                    final bool sel =
                        _classController.text.trim().toLowerCase() ==
                            cls.toLowerCase();
                    return ChoiceChip(
                      label: Text(cls),
                      selected: sel,
                      selectedColor: primary.withAlpha(36),
                      labelStyle: TextStyle(
                        color: sel ? primary : const Color(0xFF334155),
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                      ),
                      onSelected: (_) {
                        setState(() => _classController.text = cls);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _classController,
                  textCapitalization: TextCapitalization.words,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w600,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: _cuteInputDecoration(
                    hint: 'Or type your exact class / semester...',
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
  // PAGE 3: GOAL, TARGET EXAM, BIG AMBITION & EXAM DATE
  // ==========================================================================

  Widget _buildGoalAndAmbitionPage(Color primary) {
    final String firstName = _nameController.text.trim().isEmpty
        ? 'Friend'
        : _nameController.text.trim();

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              'What are you aiming for, $firstName? 🎯',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: Color(0xFF1E1B4B),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Center(
            child: Text(
              'Your goal & ambition will keep you inspired every time you open StudyPrep.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
            ),
          ),
          const SizedBox(height: 18),

          _cuteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your Target Exam / Goal',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _examPresets.map((ex) {
                    final bool sel =
                        _examController.text.trim().toLowerCase() ==
                            ex.toLowerCase();
                    return ChoiceChip(
                      label: Text(ex),
                      selected: sel,
                      selectedColor: primary.withAlpha(36),
                      labelStyle: TextStyle(
                        color: sel ? primary : const Color(0xFF334155),
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                      ),
                      onSelected: (_) {
                        setState(() => _examController.text = ex);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _examController,
                  textCapitalization: TextCapitalization.words,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w600,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: _cuteInputDecoration(
                    hint: 'e.g., CBSE Boards, JEE 2027, NEET, UPSC...',
                    icon: Icons.emoji_events_rounded,
                    primary: primary,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Your Big Ambition / Dream 🌟',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _ambitionPresets.map((amb) {
                    final bool sel =
                        _ambitionController.text.trim().toLowerCase() ==
                            amb.toLowerCase();
                    return ChoiceChip(
                      label: Text(amb),
                      selected: sel,
                      selectedColor: const Color(0xFFFCE7F3),
                      labelStyle: TextStyle(
                        color: sel
                            ? const Color(0xFFBE185D)
                            : const Color(0xFF334155),
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                      ),
                      onSelected: (_) {
                        setState(() => _ambitionController.text = amb);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _ambitionController,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w600,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: _cuteInputDecoration(
                    hint: 'e.g., Crack AIIMS, Become an Aerospace Engineer...',
                    icon: Icons.auto_awesome_rounded,
                    primary: primary,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: primary.withAlpha(18),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: primary.withAlpha(60)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.event_rounded, color: primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Target Exam Date',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            Text(
                              '${_formatDate(_selectedExamDate)} • ${_daysUntil(_selectedExamDate)} days left',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.tonal(
                        onPressed: _pickExamDate,
                        child: const Text('Pick Date'),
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
  // PAGE 4: STUDY VIBE, DAILY TARGET, COZY THEME & MOTTO
  // ==========================================================================

  Widget _buildStudyVibePage(Color primary) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(
            child: Text(
              'Customize your study vibe! 🌈',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: Color(0xFF1E1B4B),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Center(
            child: Text(
              'Set your daily pace, peak focus time, and favorite color.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
            ),
          ),
          const SizedBox(height: 18),

          _cuteCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'When do you study best?',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.5,
                  children: _studyStyles.map((st) {
                    final bool sel = _selectedStudyStyle == st.title;
                    return InkWell(
                      onTap: () =>
                          setState(() => _selectedStudyStyle = st.title),
                      borderRadius: BorderRadius.circular(14),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: sel
                              ? primary.withAlpha(24)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: sel ? primary : const Color(0xFFE2E8F0),
                            width: sel ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(st.emoji,
                                style: const TextStyle(fontSize: 20)),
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
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: sel
                                          ? primary
                                          : const Color(0xFF1E293B),
                                    ),
                                  ),
                                  Text(
                                    st.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: Color(0xFF64748B),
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
                    const Expanded(
                      child: Text(
                        'Daily Study Target',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: primary.withAlpha(26),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        _formatHours(_dailyTargetMinutes),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: primary,
                        ),
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _dailyTargetMinutes.toDouble(),
                  min: 60,
                  max: 720,
                  divisions: 22,
                  activeColor: primary,
                  onChanged: (v) =>
                      setState(() => _dailyTargetMinutes = v.round()),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Favorite App Accent Color',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: List.generate(kAccentPresets.length, (i) {
                    final AccentPreset p = kAccentPresets[i];
                    final bool sel = i == _selectedAccentIndex;
                    return InkWell(
                      onTap: () => setState(() => _selectedAccentIndex = i),
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: p.color,
                          shape: BoxShape.circle,
                          border: sel
                              ? Border.all(
                                  color: const Color(0xFF0F172A),
                                  width: 3,
                                )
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
                const Text(
                  'App Theme Mode',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('☀️ Light'),
                      selected: _selectedThemeMode == 0,
                      onSelected: (_) =>
                          setState(() => _selectedThemeMode = 0),
                    ),
                    ChoiceChip(
                      label: const Text('🌙 Dark'),
                      selected: _selectedThemeMode == 1,
                      onSelected: (_) =>
                          setState(() => _selectedThemeMode = 1),
                    ),
                    ChoiceChip(
                      label: const Text('🖤 AMOLED'),
                      selected: _selectedThemeMode == 2,
                      onSelected: (_) =>
                          setState(() => _selectedThemeMode = 2),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Your Personal Motto',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _mottoController,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: _cuteInputDecoration(
                    hint: 'Your daily reminder...',
                    icon: Icons.favorite_rounded,
                    primary: primary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _cuteMottos.map((m) {
                    return ActionChip(
                      label: Text(
                        m,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      onPressed: () =>
                          setState(() => _mottoController.text = m),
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

  Widget _cuteCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(242),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4F46E5).withAlpha(18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }

  InputDecoration _cuteInputDecoration({
    required String hint,
    required IconData icon,
    required Color primary,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
      prefixIcon: Icon(icon, color: primary, size: 20),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: primary, width: 2),
      ),
    );
  }
}
