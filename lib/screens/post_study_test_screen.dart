import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/assessment_models.dart';
import '../theme/app_theme.dart';
import '../widgets/study_animations.dart';

Color _withOpacityCompat(Color c, double opacity) {
  return c.withAlpha((opacity.clamp(0.0, 1.0) * 255).round());
}

bool _isAmoledContext(BuildContext context) {
  final ThemeData t = Theme.of(context);
  return t.brightness == Brightness.dark &&
      t.scaffoldBackgroundColor == Colors.black;
}

BoxDecoration _flagshipGlassDecoration(
  BuildContext context, {
  required Color accent,
  double radius = 22,
}) {
  final bool isDark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    gradient: LinearGradient(
      colors: isDark
          ? [
              accent.withAlpha(34),
              const Color(0xDB121A34),
            ]
          : [
              Colors.white.withAlpha(236),
              accent.withAlpha(18),
            ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: isDark ? accent.withAlpha(88) : accent.withAlpha(60),
      width: 1.2,
    ),
    boxShadow: [
      BoxShadow(
        color: accent.withAlpha(isDark ? 30 : 22),
        blurRadius: 20,
        offset: const Offset(0, 8),
      ),
    ],
  );
}

Widget _flagshipGradientBadge(
  IconData icon,
  Color start,
  Color end, {
  double size = 38,
}) {
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [start, end],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(size * 0.31),
      boxShadow: [
        BoxShadow(
          color: start.withAlpha(82),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Icon(icon, color: Colors.white, size: size * 0.52),
  );
}

Widget _flagshipGlowPill({
  required BuildContext context,
  required String label,
  required bool selected,
  required Color color,
  IconData? icon,
  required VoidCallback onTap,
}) {
  final bool isDark = Theme.of(context).brightness == Brightness.dark;
  final Color gradEnd =
      Color.lerp(color, AppStatusColors.violet, 0.45) ?? color;
  return SpringTapScale(
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        gradient: selected
            ? LinearGradient(
                colors: [color, gradEnd],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: selected
            ? null
            : (isDark
                ? Colors.white.withAlpha(14)
                : Colors.white.withAlpha(218)),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: selected
              ? color
              : (isDark
                  ? Colors.white.withAlpha(32)
                  : color.withAlpha(55)),
          width: selected ? 1.5 : 1.0,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: color.withAlpha(isDark ? 92 : 68),
                  blurRadius: 11,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 14.5,
              color: selected
                  ? Colors.white
                  : (isDark ? Colors.white70 : color),
            ),
            const SizedBox(width: 5),
          ] else if (selected) ...[
            const Icon(Icons.check_rounded, size: 14, color: Colors.white),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
              color: selected
                  ? Colors.white
                  : (isDark
                      ? const Color(0xFFE2E8F0)
                      : const Color(0xFF1E293B)),
            ),
          ),
        ],
      ),
    ),
  );
}

PreferredSizeWidget _flagshipAppBarBottom(Color primary, Color secondary) {
  return PreferredSize(
    preferredSize: const Size.fromHeight(2.5),
    child: AnimatedGradientBar(
      height: 2.5,
      colors: [
        primary.withAlpha(200),
        AppStatusColors.pink.withAlpha(165),
        secondary.withAlpha(185),
      ],
    ),
  );
}

enum _AssessmentStage { setup, generating, testing, report }

class PostStudyTestScreen extends StatefulWidget {
  final int studiedMinutes;
  final String initialSubject;
  final String initialTopic;
  final bool triggeredFromStudyEnd;
  final List<QuizQuestion>? customQuestions;
  final String? customQuizTitle;
  final bool isMistakeDrill;

  const PostStudyTestScreen({
    super.key,
    this.studiedMinutes = 25,
    this.initialSubject = '',
    this.initialTopic = '',
    this.triggeredFromStudyEnd = true,
    this.customQuestions,
    this.customQuizTitle,
    this.isMistakeDrill = false,
  });

  static Future<AssessmentReport?> launch(
    BuildContext context, {
    int studiedMinutes = 25,
    String initialSubject = '',
    String initialTopic = '',
    bool triggeredFromStudyEnd = true,
  }) {
    return Navigator.of(context).push<AssessmentReport>(
      PageRouteBuilder<AssessmentReport>(
        transitionDuration: const Duration(milliseconds: 340),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, __, ___) => PostStudyTestScreen(
          studiedMinutes: studiedMinutes,
          initialSubject: initialSubject,
          initialTopic: initialTopic,
          triggeredFromStudyEnd: triggeredFromStudyEnd,
        ),
        transitionsBuilder: (_, animation, __, child) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutExpo,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  static Future<void> openHistory(BuildContext context) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 340),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, __, ___) => const AssessmentHistoryScreen(),
        transitionsBuilder: (_, animation, __, child) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutExpo,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  static Future<void> openMistakeNotebook(BuildContext context) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 340),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, __, ___) => const MistakeNotebookScreen(),
        transitionsBuilder: (_, animation, __, child) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutExpo,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  static Future<AssessmentReport?> launchMistakeDrill(
    BuildContext context, {
    String? subjectFilter,
  }) async {
    final store = AssessmentStore.instance;
    await store.ensureLoaded();
    final rng = Random();
    List<MistakeItem> pool = store.activeMistakes;
    if (subjectFilter != null &&
        subjectFilter.isNotEmpty &&
        subjectFilter != 'All') {
      pool = pool
          .where((m) =>
              m.subject.trim().toLowerCase() ==
              subjectFilter.trim().toLowerCase())
          .toList();
    }
    if (pool.isEmpty || !context.mounted) return null;

    final shuffledPool = List<MistakeItem>.from(pool)..shuffle(rng);
    final selected = shuffledPool.take(15).toList();
    final questions = selected.map((m) => m.question.shuffled(rng)).toList();

    return Navigator.of(context).push<AssessmentReport>(
      MaterialPageRoute(
        builder: (_) => PostStudyTestScreen(
          studiedMinutes: 15,
          initialSubject: (subjectFilter == null || subjectFilter == 'All')
              ? 'Mistake Notebook'
              : subjectFilter,
          initialTopic: 'Past Mistakes Drill (${questions.length} Qs)',
          triggeredFromStudyEnd: false,
          customQuestions: questions,
          customQuizTitle: 'Mistake Drill',
          isMistakeDrill: true,
        ),
      ),
    );
  }

  @override
  State<PostStudyTestScreen> createState() => _PostStudyTestScreenState();
}

class _PostStudyTestScreenState extends State<PostStudyTestScreen> {
  final AssessmentStore _store = AssessmentStore.instance;
  final CelebrationController _celebration = CelebrationController();

  late final TextEditingController _subjectController;
  late final TextEditingController _chapterController;
  late final TextEditingController _subtopicsController;
  late final TextEditingController _notesController;

  _AssessmentStage _stage = _AssessmentStage.setup;

  int _questionCount = 12;
  String _difficultyMode = 'Adaptive';
  String _examLevel = 'High School / Boards';

  static const List<String> _subjectPresets = [
    'Physics',
    'Chemistry',
    'Mathematics',
    'Biology',
    'Computer Science',
    'History & Polity',
    'Economics',
    'English',
  ];

  static const List<String> _examLevels = [
    'High School / Boards',
    'JEE / NEET',
    'University / B.Tech',
    'UPSC / Competitive',
  ];

  static const List<String> _difficultyModes = [
    'Adaptive',
    'Conceptual',
    'Exam-Level',
    'Numerical / Applied',
  ];

  List<QuizQuestion> _questions = [];
  bool _usedAiEngine = false;
  String _engineLabel = '';
  String? _engineNotice;
  int _currentIndex = 0;
  final Map<int, int> _selectedAnswers = {};
  final Set<int> _markedForReview = {};
  final Map<int, int> _secondsPerQuestion = {};
  Timer? _questionTimer;

  AssessmentReport? _report;
  bool _showWrongOnly = true;

  @override
  void initState() {
    super.initState();
    _subjectController = TextEditingController(text: widget.initialSubject);
    _chapterController = TextEditingController(text: widget.initialTopic);
    _subtopicsController = TextEditingController();
    _notesController = TextEditingController();
    _store.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });

    if (widget.customQuestions != null && widget.customQuestions!.isNotEmpty) {
      _questions = List<QuizQuestion>.from(widget.customQuestions!);
      _usedAiEngine = false;
      _engineLabel = widget.customQuizTitle ?? 'Mistake Drill';
      _engineNotice =
          'Mistake Drill: Answer each past mistake correctly twice to mark it Mastered!';
      _stage = _AssessmentStage.testing;
      _startQuestionTimer();
    }
  }

  @override
  void dispose() {
    _questionTimer?.cancel();
    _celebration.dispose();
    _subjectController.dispose();
    _chapterController.dispose();
    _subtopicsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _startQuestionTimer() {
    _questionTimer?.cancel();
    _questionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _stage != _AssessmentStage.testing) return;
      setState(() {
        _secondsPerQuestion[_currentIndex] =
            (_secondsPerQuestion[_currentIndex] ?? 0) + 1;
      });
    });
  }

  Future<void> _generateAndStartTest() async {
    final String chapter = _chapterController.text.trim();
    if (chapter.isEmpty) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter the chapter or topic you studied first!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    final String subject = _subjectController.text.trim().isEmpty
        ? 'General Studies'
        : _subjectController.text.trim();

    setState(() {
      _stage = _AssessmentStage.generating;
      _engineNotice = null;
    });

    await _store.ensureLoaded();
    final GeneratedQuizResult result = await QuizGeneratorService.generateQuiz(
      subject: subject,
      chapter: chapter,
      subtopicsInput: _subtopicsController.text.trim(),
      studyNotesInput: _notesController.text.trim(),
      examLevel: _examLevel,
      questionCount: _questionCount,
      difficultyMode: _difficultyMode,
      apiKey: _store.geminiApiKey,
    );

    if (!mounted) return;

    setState(() {
      _questions = result.questions;
      _usedAiEngine = result.usedAiEngine;
      _engineLabel = result.engineLabel;
      _engineNotice = result.noticeMessage;
      _currentIndex = 0;
      _selectedAnswers.clear();
      _markedForReview.clear();
      _secondsPerQuestion.clear();
      _stage = _AssessmentStage.testing;
    });
    _startQuestionTimer();
  }

  Future<void> _confirmAndSubmitTest() async {
    final int unanswered = _questions.length - _selectedAnswers.length;
    if (unanswered > 0) {
      final bool? proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Submit Test?'),
          content: Text(
            'You still have $unanswered unanswered question(s). Unanswered questions are marked as skipped and lower your 1–10 rating. Submit anyway?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep Answering'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Submit Now'),
            ),
          ],
        ),
      );
      if (proceed != true) return;
    }

    _questionTimer?.cancel();
    HapticFeedback.mediumImpact();

    final List<QuestionAttempt> attempts = [];
    for (int i = 0; i < _questions.length; i++) {
      attempts.add(
        QuestionAttempt(
          question: _questions[i],
          selectedIndex: _selectedAnswers[i],
          timeSpentSeconds: _secondsPerQuestion[i] ?? 0,
        ),
      );
    }

    final AssessmentReport report = AssessmentAnalyzer.evaluate(
      subject: _subjectController.text.trim().isEmpty
          ? 'General Studies'
          : _subjectController.text.trim(),
      chapter: _chapterController.text.trim(),
      subtopicsInput: _subtopicsController.text.trim(),
      studiedMinutes: widget.studiedMinutes,
      usedAiEngine: _usedAiEngine,
      attempts: attempts,
    );

    await _store.saveReport(report);
    if (widget.isMistakeDrill) {
      await _store.recordMistakeDrillResults(attempts);
    }

    if (!mounted) return;
    setState(() {
      _report = report;
      _showWrongOnly = (report.wrongCount + report.skippedCount) > 0;
      _stage = _AssessmentStage.report;
    });

    if (report.ratingOutOf10 >= 6.5) {
      Future<void>.delayed(const Duration(milliseconds: 220), () {
        if (mounted) _celebration.burst();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme cs = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final bool isAmoled = _isAmoledContext(context);

    return CelebrationOverlay(
      controller: _celebration,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              _flagshipGradientBadge(
                _stage == _AssessmentStage.report
                    ? Icons.workspace_premium_rounded
                    : Icons.quiz_rounded,
                cs.primary,
                AppStatusColors.pink,
                size: 34,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _appBarTitle(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          bottom: _flagshipAppBarBottom(cs.primary, cs.secondary),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(_report),
          ),
          actions: [
            if (_stage == _AssessmentStage.setup)
              IconButton(
                tooltip: 'Mistake Notebook',
                icon: const Icon(Icons.bookmark_remove_outlined),
                onPressed: () =>
                    PostStudyTestScreen.openMistakeNotebook(context),
              ),
            if (_stage == _AssessmentStage.setup)
              IconButton(
                tooltip: 'Past Test Ratings',
                icon: const Icon(Icons.history_rounded),
                onPressed: () => PostStudyTestScreen.openHistory(context),
              ),
          ],
        ),
        body: AmbientAuraBackdrop(
          primary: cs.primary,
          secondary: cs.secondary,
          isDark: isDark,
          isAmoled: isAmoled,
          child: SafeArea(
            child: switch (_stage) {
              _AssessmentStage.setup => _buildSetupStage(theme, cs),
              _AssessmentStage.generating => _buildGeneratingStage(theme, cs),
              _AssessmentStage.testing => _buildTestingStage(theme, cs),
              _AssessmentStage.report => _buildReportStage(theme, cs),
            },
          ),
        ),
      ),
    );
  }

  String _appBarTitle() {
    switch (_stage) {
      case _AssessmentStage.setup:
        return 'Post-Study Check-In';
      case _AssessmentStage.generating:
        return 'Generating Topic Test';
      case _AssessmentStage.testing:
        return '${widget.customQuizTitle ?? 'Topic Test'} (${_currentIndex + 1}/${_questions.length})';
      case _AssessmentStage.report:
        return 'Performance Analysis';
    }
  }

  // ==========================================================================
  // STAGE 1: FLAGSHIP GLASS SETUP STUDIO
  // ==========================================================================

  Widget _buildSetupStage(ThemeData theme, ColorScheme cs) {
    final bool isDark = theme.brightness == Brightness.dark;
    final Color primary = cs.primary;
    final Color secondary = cs.secondary;
    final Color mid =
        Color.lerp(primary, AppStatusColors.violet, 0.52) ?? primary;
    final Color endCol =
        Color.lerp(AppStatusColors.pink, secondary, 0.45) ?? secondary;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            // 1. Vibrant Aurora Hero Banner
            StaggeredEntrance(
              delayMs: 0,
              child: NeonCometBorder(
                primaryColor: Colors.white.withAlpha(215),
                secondaryColor: Colors.amberAccent,
                borderRadius: 24,
                strokeWidth: 2.2,
                child: ShimmerSweep(
                  borderRadius: BorderRadius.circular(24),
                  duration: const Duration(milliseconds: 4400),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [primary, mid, endCol],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withAlpha(85),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        GentleFloat(
                          distance: 4.0,
                          child: Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(42),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withAlpha(110),
                              ),
                            ),
                            child: const Icon(
                              Icons.verified_rounded,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.triggeredFromStudyEnd
                                    ? 'Study Session Complete!'
                                    : 'Chapter Mastery Test',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.triggeredFromStudyEnd
                                    ? 'Auto-DND & App Blocker are now OFF. Take a quick 10–15 Q chapter check to get your 1–10 rating & weak areas.'
                                    : 'Enter any chapter or topic to generate a targeted 10–15 Q test, 1–10 rating, and actionable weak-area plan.',
                                style: TextStyle(
                                  color: Colors.white.withAlpha(232),
                                  fontSize: 12.8,
                                  height: 1.38,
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
            const SizedBox(height: 14),

            // 2. Zero-API-Key Live Engine Status Card
            StaggeredEntrance(
              delayMs: 60,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: _flagshipGlassDecoration(
                  context,
                  accent: AppStatusColors.success,
                  radius: 18,
                ),
                child: Row(
                  children: [
                    _flagshipGradientBadge(
                      Icons.wifi_rounded,
                      AppStatusColors.success,
                      AppStatusColors.info,
                      size: 36,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Instant Cloud & Internet Quiz Engine Ready',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Zero setup & no API key needed — type any chapter and StudyPrep builds fresh exam-style questions automatically.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 3. Main Configuration Frosted-Glass Panel
            StaggeredEntrance(
              delayMs: 110,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: _flagshipGlassDecoration(
                  context,
                  accent: primary,
                  radius: 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _flagshipGradientBadge(
                          Icons.menu_book_rounded,
                          primary,
                          AppStatusColors.violet,
                          size: 36,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            '1. What chapter or topic did you study?',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _subjectPresets.map((subj) {
                        final bool selected =
                            _subjectController.text.trim().toLowerCase() ==
                                subj.toLowerCase();
                        return _flagshipGlowPill(
                          context: context,
                          label: subj,
                          selected: selected,
                          color: primary,
                          onTap: () =>
                              setState(() => _subjectController.text = subj),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _subjectController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Subject',
                        hintText:
                            'e.g., Physics, Organic Chemistry, Data Structures',
                        prefixIcon:
                            Icon(Icons.menu_book_rounded, color: primary),
                        filled: true,
                        fillColor: isDark
                            ? Colors.white.withAlpha(10)
                            : Colors.white.withAlpha(210),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _chapterController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: 'Exact Chapter / Topic Studied *',
                        hintText:
                            'e.g., Electrostatics, Photosynthesis, French Revolution',
                        prefixIcon: Icon(Icons.topic_rounded, color: primary),
                        filled: true,
                        fillColor: isDark
                            ? Colors.white.withAlpha(10)
                            : Colors.white.withAlpha(210),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _subtopicsController,
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: 'Specific Subtopics Covered (Optional)',
                        hintText:
                            'Comma separated: e.g., Gauss Law, Electric Flux, Dipole Torque',
                        prefixIcon:
                            Icon(Icons.list_alt_rounded, color: primary),
                        filled: true,
                        fillColor: isDark
                            ? Colors.white.withAlpha(10)
                            : Colors.white.withAlpha(210),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _notesController,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: 'Paste Your Own Notes (Optional)',
                        hintText:
                            'Optional: Paste key bullets from your chapter so StudyPrep tests your exact notes too.',
                        prefixIcon: Icon(Icons.notes_rounded, color: primary),
                        filled: true,
                        fillColor: isDark
                            ? Colors.white.withAlpha(10)
                            : Colors.white.withAlpha(210),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const Divider(height: 28),
                    const Text(
                      '2. Exam / Class Level',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _examLevels.map((lvl) {
                        return _flagshipGlowPill(
                          context: context,
                          label: lvl,
                          selected: _examLevel == lvl,
                          color: AppStatusColors.info,
                          onTap: () => setState(() => _examLevel = lvl),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '3. Test Length',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [primary, AppStatusColors.violet],
                            ),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '$_questionCount Questions',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _questionCount.toDouble(),
                      min: 10,
                      max: 15,
                      divisions: 5,
                      label: '$_questionCount Questions',
                      onChanged: (v) =>
                          setState(() => _questionCount = v.round()),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '4. Difficulty Style',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _difficultyModes.map((mode) {
                        return _flagshipGlowPill(
                          context: context,
                          label: mode,
                          selected: _difficultyMode == mode,
                          color: AppStatusColors.pink,
                          onTap: () => setState(() => _difficultyMode = mode),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // 4. Breathing Glowing Launch CTA
            StaggeredEntrance(
              delayMs: 170,
              child: PulseGlowWrapper(
                glowColor: primary,
                borderRadius: BorderRadius.circular(20),
                child: SpringTapScale(
                  onTap: _generateAndStartTest,
                  child: ShimmerSweep(
                    borderRadius: BorderRadius.circular(20),
                    duration: const Duration(milliseconds: 3600),
                    child: Container(
                      height: 58,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [primary, AppStatusColors.violet, endCol],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.quiz_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Generate $_questionCount-Question Chapter Test',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 5. Mistake Notebook & Past Ratings Shortcuts
            if (_store.allMistakes.isNotEmpty || _store.reports.isNotEmpty)
              StaggeredEntrance(
                delayMs: 220,
                child: Row(
                  children: [
                    if (_store.allMistakes.isNotEmpty)
                      Expanded(
                        child: SpringTapScale(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await PostStudyTestScreen.openMistakeNotebook(
                                  context);
                              if (mounted) setState(() {});
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(
                              Icons.bookmark_remove_rounded,
                              size: 18,
                            ),
                            label: Text(
                              'Mistakes (${_store.activeMistakeCount})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    if (_store.allMistakes.isNotEmpty &&
                        _store.reports.isNotEmpty)
                      const SizedBox(width: 10),
                    if (_store.reports.isNotEmpty)
                      Expanded(
                        child: SpringTapScale(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                PostStudyTestScreen.openHistory(context),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(
                              Icons.analytics_outlined,
                              size: 18,
                            ),
                            label: Text(
                              'Ratings (Avg ${_store.averageRating})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // STAGE 2: CINEMATIC GENERATING STAGE
  // ==========================================================================

  Widget _buildGeneratingStage(ThemeData theme, ColorScheme cs) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 440),
          padding: const EdgeInsets.all(28),
          decoration: _flagshipGlassDecoration(
            context,
            accent: cs.primary,
            radius: 26,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GentleFloat(
                distance: 5.5,
                child: PulseGlowWrapper(
                  glowColor: cs.primary,
                  borderRadius: BorderRadius.circular(24),
                  child: NeonCometBorder(
                    primaryColor: cs.primary,
                    secondaryColor: AppStatusColors.pink,
                    borderRadius: 24,
                    strokeWidth: 2.2,
                    child: Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [cs.primary, AppStatusColors.pink],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 38,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Crafting $_questionCount Questions on "${_chapterController.text.trim()}"',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'Building chapter-exact conceptual, application & recall questions — zero API key required.',
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              TypingDotsWave(color: cs.primary, dotSize: 9.0),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // STAGE 3: PRO INTERACTIVE QUIZ ARENA
  // ==========================================================================

  Widget _buildTestingStage(ThemeData theme, ColorScheme cs) {
    if (_questions.isEmpty) {
      return const Center(child: Text('No questions generated.'));
    }
    final QuizQuestion q = _questions[_currentIndex];
    final int? selectedOption = _selectedAnswers[_currentIndex];
    final int qSec = _secondsPerQuestion[_currentIndex] ?? 0;
    final bool isMarked = _markedForReview.contains(_currentIndex);
    final double progress = (_currentIndex + 1) / _questions.length;
    final bool isDark = theme.brightness == Brightness.dark;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 840),
        child: Column(
          children: [
            // Smooth Animated Progress Strip
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: progress),
                  duration: const Duration(milliseconds: 340),
                  curve: Curves.easeOutCubic,
                  builder: (_, val, __) => LinearProgressIndicator(
                    value: val,
                    minHeight: 7,
                    backgroundColor: cs.primary.withAlpha(32),
                    valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                  ),
                ),
              ),
            ),

            if (_engineNotice != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _withOpacityCompat(
                      _usedAiEngine
                          ? AppStatusColors.success
                          : AppStatusColors.warning,
                      0.14,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _withOpacityCompat(
                        _usedAiEngine
                            ? AppStatusColors.success
                            : AppStatusColors.warning,
                        0.4,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _usedAiEngine
                            ? Icons.wifi_rounded
                            : Icons.info_outline_rounded,
                        size: 16,
                        color: _usedAiEngine
                            ? AppStatusColors.success
                            : AppStatusColors.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _engineNotice!,
                          style: const TextStyle(
                            fontSize: 11.8,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Glowing Numbered Question Strip
            SizedBox(
              height: 56,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                itemCount: _questions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final bool isCurrent = idx == _currentIndex;
                  final bool answered = _selectedAnswers.containsKey(idx);
                  final bool flagged = _markedForReview.contains(idx);

                  Color bg;
                  Color fg;
                  if (isCurrent) {
                    bg = cs.primary;
                    fg = Colors.white;
                  } else if (flagged) {
                    bg = AppStatusColors.warning.withAlpha(38);
                    fg = AppStatusColors.warning;
                  } else if (answered) {
                    bg = AppStatusColors.success.withAlpha(36);
                    fg = AppStatusColors.success;
                  } else {
                    bg = isDark
                        ? Colors.white.withAlpha(14)
                        : Colors.white.withAlpha(205);
                    fg = theme.textTheme.bodyMedium?.color ?? Colors.grey;
                  }

                  return SpringTapScale(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _currentIndex = idx);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: isCurrent
                            ? LinearGradient(
                                colors: [cs.primary, AppStatusColors.violet],
                              )
                            : null,
                        color: isCurrent ? null : bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isCurrent
                              ? cs.primary
                              : (flagged
                                  ? AppStatusColors.warning
                                  : (answered
                                      ? AppStatusColors.success.withAlpha(120)
                                      : cs.primary.withAlpha(45))),
                          width: isCurrent ? 1.8 : 1,
                        ),
                        boxShadow: isCurrent
                            ? [
                                BoxShadow(
                                  color: cs.primary.withAlpha(90),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        '${idx + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: fg,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Animated Frosted-Glass Question Card
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.03, 0),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: Container(
                      key: ValueKey<int>(_currentIndex),
                      padding: const EdgeInsets.all(20),
                      decoration: _flagshipGlassDecoration(
                        context,
                        accent: cs.primary,
                        radius: 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 7,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _pill(q.subtopic, cs.primary),
                              _pill(q.skillType, AppStatusColors.info),
                              _pill(
                                q.difficulty == 3
                                    ? 'Hard'
                                    : (q.difficulty == 2 ? 'Medium' : 'Easy'),
                                q.difficulty == 3
                                    ? AppStatusColors.danger
                                    : (q.difficulty == 2
                                        ? AppStatusColors.warning
                                        : AppStatusColors.success),
                              ),
                              _pill('${qSec}s', AppStatusColors.violet),
                              if (_engineLabel.isNotEmpty)
                                _pill(_engineLabel, AppStatusColors.pink),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Q${_currentIndex + 1}. ${q.question}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontSize: 17.2,
                              fontWeight: FontWeight.w800,
                              height: 1.44,
                            ),
                          ),
                          const SizedBox(height: 18),
                          ...List.generate(q.options.length, (optIdx) {
                            final bool isPicked = selectedOption == optIdx;
                            final String letter =
                                String.fromCharCode(65 + optIdx);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: SpringTapScale(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    _selectedAnswers[_currentIndex] = optIdx;
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    gradient: isPicked
                                        ? LinearGradient(
                                            colors: [
                                              cs.primary.withAlpha(
                                                  isDark ? 72 : 34),
                                              AppStatusColors.violet.withAlpha(
                                                  isDark ? 48 : 22),
                                            ],
                                          )
                                        : null,
                                    color: isPicked
                                        ? null
                                        : (isDark
                                            ? Colors.white.withAlpha(10)
                                            : Colors.white.withAlpha(205)),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isPicked
                                          ? cs.primary
                                          : (isDark
                                              ? Colors.white.withAlpha(28)
                                              : cs.primary.withAlpha(42)),
                                      width: isPicked ? 2 : 1,
                                    ),
                                    boxShadow: isPicked
                                        ? [
                                            BoxShadow(
                                              color: cs.primary.withAlpha(48),
                                              blurRadius: 12,
                                              offset: const Offset(0, 4),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 32,
                                        height: 32,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          gradient: isPicked
                                              ? LinearGradient(
                                                  colors: [
                                                    cs.primary,
                                                    AppStatusColors.violet,
                                                  ],
                                                )
                                              : null,
                                          color: isPicked
                                              ? null
                                              : cs.primary.withAlpha(24),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          letter,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: isPicked
                                                ? Colors.white
                                                : cs.primary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          q.options[optIdx],
                                          style: TextStyle(
                                            fontSize: 14.8,
                                            height: 1.35,
                                            fontWeight: isPicked
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      if (isPicked)
                                        Icon(
                                          Icons.check_circle_rounded,
                                          color: cs.primary,
                                          size: 20,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton.icon(
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    if (isMarked) {
                                      _markedForReview.remove(_currentIndex);
                                    } else {
                                      _markedForReview.add(_currentIndex);
                                    }
                                  });
                                },
                                icon: Icon(
                                  isMarked
                                      ? Icons.flag_rounded
                                      : Icons.outlined_flag_rounded,
                                  color: isMarked
                                      ? AppStatusColors.warning
                                      : null,
                                ),
                                label: Text(
                                  isMarked
                                      ? 'Marked for Review'
                                      : 'Mark Review',
                                ),
                              ),
                              if (selectedOption != null)
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _selectedAnswers.remove(_currentIndex);
                                    });
                                  },
                                  child: const Text('Clear Choice'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Floating Frosted-Glass Bottom Control Dock
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: _flagshipGlassDecoration(
                  context,
                  accent: cs.primary,
                  radius: 20,
                ),
                child: Row(
                  children: [
                    SpringTapScale(
                      child: OutlinedButton.icon(
                        onPressed: _currentIndex > 0
                            ? () => setState(() => _currentIndex--)
                            : null,
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('Prev'),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primary.withAlpha(24),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${_selectedAnswers.length}/${_questions.length} done',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: cs.primary,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (_currentIndex < _questions.length - 1)
                      SpringTapScale(
                        child: FilledButton.icon(
                          onPressed: () => setState(() => _currentIndex++),
                          icon:
                              const Icon(Icons.arrow_forward_rounded, size: 18),
                          label: const Text('Next'),
                        ),
                      )
                    else
                      SpringTapScale(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppStatusColors.success,
                          ),
                          onPressed: _confirmAndSubmitTest,
                          icon: const Icon(Icons.check_circle_rounded, size: 18),
                          label: const Text('Submit'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportStage(ThemeData theme, ColorScheme cs) {
    final AssessmentReport? rep = _report;
    if (rep == null) return const SizedBox.shrink();

    return AssessmentReportView(
      report: rep,
      showWrongOnly: _showWrongOnly,
      onToggleWrongOnly: (v) => setState(() => _showWrongOnly = v),
      onRetake: widget.isMistakeDrill
          ? null
          : () {
              setState(() {
                _stage = _AssessmentStage.setup;
              });
            },
      onDone: () => Navigator.of(context).pop(rep),
    );
  }

  Widget _pill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _withOpacityCompat(color, 0.16),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: _withOpacityCompat(color, 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

// =============================================================================
// FLAGSHIP 1–10 REPORT VIEW (LIQUID WAVE ORB + NEON COMET HERO + GLASS REVIEW)
// =============================================================================

class AssessmentReportView extends StatelessWidget {
  final AssessmentReport report;
  final bool showWrongOnly;
  final ValueChanged<bool> onToggleWrongOnly;
  final VoidCallback? onRetake;
  final VoidCallback? onDone;

  const AssessmentReportView({
    super.key,
    required this.report,
    required this.showWrongOnly,
    required this.onToggleWrongOnly,
    this.onRetake,
    this.onDone,
  });

  Color _ratingColor(double rating) {
    if (rating >= 8.0) return AppStatusColors.success;
    if (rating >= 6.5) return const Color(0xFF4F46E5);
    if (rating >= 4.5) return AppStatusColors.warning;
    return AppStatusColors.danger;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme cs = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final Color scoreColor = _ratingColor(report.ratingOutOf10);
    final double scoreProgress = (report.ratingOutOf10 / 10.0).clamp(0.0, 1.0);

    final List<QuestionAttempt> visibleAttempts = showWrongOnly
        ? report.attempts.where((a) => !a.isCorrect).toList()
        : report.attempts;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            // 1. Flagship Score Hero Card with LiquidWaveProgress + NeonCometBorder
            StaggeredEntrance(
              delayMs: 0,
              child: NeonCometBorder(
                primaryColor: scoreColor,
                secondaryColor: AppStatusColors.pink,
                borderRadius: 26,
                strokeWidth: 2.2,
                child: ShimmerSweep(
                  borderRadius: BorderRadius.circular(26),
                  duration: const Duration(milliseconds: 4500),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: _flagshipGlassDecoration(
                      context,
                      accent: scoreColor,
                      radius: 26,
                    ),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            LiquidWaveProgress(
                              progress: scoreProgress,
                              color: scoreColor,
                              size: 118,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedCounterText(
                                    value: report.ratingOutOf10,
                                    formatter: (v) => v.toStringAsFixed(1),
                                    style: TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                      color: scoreProgress > 0.55
                                          ? Colors.white
                                          : scoreColor,
                                    ),
                                  ),
                                  Text(
                                    'out of 10',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: scoreProgress > 0.55
                                          ? Colors.white.withAlpha(225)
                                          : theme.hintColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 4.5,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          scoreColor,
                                          Color.lerp(
                                                scoreColor,
                                                AppStatusColors.violet,
                                                0.4,
                                              ) ??
                                              scoreColor,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      report.masteryLabel,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    report.chapter,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${report.subject} • ${report.usedAiEngine ? 'Live Internet Test' : 'Offline Diagnostic'}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            _miniStat(
                              'Score',
                              '${report.correctCount}/${report.totalQuestions}',
                              AppStatusColors.success,
                            ),
                            const SizedBox(width: 8),
                            _miniStat(
                              'Accuracy',
                              '${report.accuracyPercent.round()}%',
                              cs.primary,
                            ),
                            const SizedBox(width: 8),
                            _miniStat(
                              'Wrong/Skip',
                              '${report.wrongCount + report.skippedCount}',
                              AppStatusColors.danger,
                            ),
                            const SizedBox(width: 8),
                            _miniStat(
                              'Avg Pace',
                              '${report.avgSecondsPerQuestion.round()}s/Q',
                              AppStatusColors.info,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 2. Weak Areas Identified
            StaggeredEntrance(
              delayMs: 80,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: _flagshipGlassDecoration(
                  context,
                  accent: report.weakAreas.isEmpty
                      ? AppStatusColors.success
                      : AppStatusColors.danger,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _flagshipGradientBadge(
                          report.weakAreas.isEmpty
                              ? Icons.emoji_events_rounded
                              : Icons.warning_amber_rounded,
                          report.weakAreas.isEmpty
                              ? AppStatusColors.success
                              : AppStatusColors.danger,
                          AppStatusColors.warning,
                          size: 36,
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'Weak Areas Identified',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (report.weakAreas.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppStatusColors.success.withAlpha(24),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppStatusColors.success.withAlpha(80),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              color: AppStatusColors.success,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'No major weak areas detected! Try Exam-Level mode next to push your ceiling higher.',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ...report.weakAreas.map((w) {
                        final Color sevColor = w.severity == 'Critical'
                            ? AppStatusColors.danger
                            : (w.severity == 'Moderate'
                                ? Colors.deepOrange
                                : AppStatusColors.warning);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: sevColor.withAlpha(isDark ? 32 : 18),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: sevColor.withAlpha(85),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${w.areaName} (${w.category})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: sevColor.withAlpha(34),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        '${w.severity} • ${w.accuracyPercent.round()}%',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: sevColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween<double>(
                                      begin: 0,
                                      end: (w.accuracyPercent / 100.0)
                                          .clamp(0.05, 1.0),
                                    ),
                                    duration: const Duration(milliseconds: 480),
                                    curve: Curves.easeOutCubic,
                                    builder: (_, val, __) =>
                                        LinearProgressIndicator(
                                      value: val,
                                      minHeight: 6.5,
                                      color: sevColor,
                                      backgroundColor: sevColor.withAlpha(36),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  w.advice,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    if (report.strongAreas.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      const Text(
                        'Strong Areas',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: report.strongAreas
                            .map(
                              (s) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppStatusColors.success.withAlpha(24),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color:
                                        AppStatusColors.success.withAlpha(75),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      size: 14,
                                      color: AppStatusColors.success,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      s,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 3. Action Plan Card
            StaggeredEntrance(
              delayMs: 140,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: _flagshipGlassDecoration(
                  context,
                  accent: cs.primary,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _flagshipGradientBadge(
                          Icons.trending_up_rounded,
                          cs.primary,
                          AppStatusColors.violet,
                          size: 36,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Improvement Action Plan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ...List.generate(report.improvementSteps.length, (i) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [cs.primary, AppStatusColors.violet],
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                report.improvementSteps[i],
                                style: const TextStyle(
                                  height: 1.42,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // 4. Question Review Header + Custom Accent Toggle
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Question Review',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _flagshipGlowPill(
                  context: context,
                  label: 'Wrong (${report.wrongCount + report.skippedCount})',
                  selected: showWrongOnly,
                  color: AppStatusColors.danger,
                  onTap: () => onToggleWrongOnly(true),
                ),
                const SizedBox(width: 6),
                _flagshipGlowPill(
                  context: context,
                  label: 'All (${report.totalQuestions})',
                  selected: !showWrongOnly,
                  color: cs.primary,
                  onTap: () => onToggleWrongOnly(false),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (visibleAttempts.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: _flagshipGlassDecoration(
                  context,
                  accent: AppStatusColors.success,
                  radius: 18,
                ),
                child: const Text(
                  'You answered every single question correctly! Tap "All" to review explanations.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              )
            else
              ...visibleAttempts.asMap().entries.map((entry) {
                final QuestionAttempt a = entry.value;
                final bool ok = a.isCorrect;
                final Color badgeColor = ok
                    ? AppStatusColors.success
                    : (a.isSkipped
                        ? AppStatusColors.warning
                        : AppStatusColors.danger);
                final String userAnsText = a.selectedIndex == null
                    ? 'Skipped (No answer)'
                    : a.question.options[a.selectedIndex!];
                final String correctAnsText =
                    a.question.options[a.question.correctIndex];

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: _flagshipGlassDecoration(
                      context,
                      accent: badgeColor,
                      radius: 18,
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            width: 4.5,
                            color: badgeColor,
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(15),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        ok
                                            ? Icons.check_circle_rounded
                                            : (a.isSkipped
                                                ? Icons.help_outline_rounded
                                                : Icons.cancel_rounded),
                                        color: badgeColor,
                                        size: 19,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${a.question.subtopic} • ${a.question.skillType}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: badgeColor,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${a.timeSpentSeconds}s',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    a.question.question,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.8,
                                      height: 1.38,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  if (!ok) ...[
                                    Text(
                                      'Your Answer: $userAnsText',
                                      style: const TextStyle(
                                        color: AppStatusColors.danger,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                  ],
                                  Text(
                                    'Correct Answer: $correctAnsText',
                                    style: const TextStyle(
                                      color: AppStatusColors.success,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(11),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? Colors.white.withAlpha(10)
                                          : badgeColor.withAlpha(14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'Why: ${a.question.explanation}',
                                      style: const TextStyle(
                                        fontSize: 12.8,
                                        height: 1.38,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 14),
            if (onRetake != null || onDone != null)
              Row(
                children: [
                  if (onRetake != null)
                    Expanded(
                      child: SpringTapScale(
                        child: OutlinedButton.icon(
                          onPressed: onRetake,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          icon: const Icon(Icons.replay_rounded),
                          label: const Text(
                            'New Test',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  if (onRetake != null && onDone != null)
                    const SizedBox(width: 12),
                  if (onDone != null)
                    Expanded(
                      child: SpringTapScale(
                        child: FilledButton.icon(
                          onPressed: onDone,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          icon: const Icon(Icons.done_all_rounded),
                          label: const Text(
                            'Save & Finish',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: _withOpacityCompat(color, 0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _withOpacityCompat(color, 0.34)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// FLAGSHIP MISTAKE NOTEBOOK SCREEN
// =============================================================================

class MistakeNotebookScreen extends StatefulWidget {
  const MistakeNotebookScreen({super.key});

  @override
  State<MistakeNotebookScreen> createState() => _MistakeNotebookScreenState();
}

class _MistakeNotebookScreenState extends State<MistakeNotebookScreen> {
  final AssessmentStore _store = AssessmentStore.instance;
  String _selectedSubject = 'All';
  bool _activeOnly = true;

  @override
  void initState() {
    super.initState();
    _store.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme cs = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final bool isAmoled = _isAmoledContext(context);

    final List<MistakeItem> all = _store.allMistakes;
    final Set<String> subjectSet = {'All'};
    for (final MistakeItem m in all) {
      if (m.subject.trim().isNotEmpty) subjectSet.add(m.subject.trim());
    }
    final List<String> subjects = subjectSet.toList();
    if (!subjects.contains(_selectedSubject)) {
      _selectedSubject = 'All';
    }

    final List<MistakeItem> filtered = all.where((m) {
      if (_activeOnly && m.isMastered) return false;
      if (_selectedSubject != 'All' &&
          m.subject.trim().toLowerCase() !=
              _selectedSubject.trim().toLowerCase()) {
        return false;
      }
      return true;
    }).toList();

    final int activeInFilter = filtered.where((m) => !m.isMastered).length;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            _flagshipGradientBadge(
              Icons.bookmark_remove_rounded,
              AppStatusColors.warning,
              AppStatusColors.danger,
              size: 34,
            ),
            const SizedBox(width: 10),
            const Text(
              'Mistake Notebook',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        bottom: _flagshipAppBarBottom(AppStatusColors.warning, cs.primary),
        actions: [
          TextButton.icon(
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => _activeOnly = !_activeOnly);
            },
            icon: Icon(
              _activeOnly ? Icons.filter_alt_rounded : Icons.all_inclusive_rounded,
              size: 17,
            ),
            label: Text(
              _activeOnly ? 'Active Only' : 'Show All',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: AmbientAuraBackdrop(
        primary: AppStatusColors.warning,
        secondary: cs.primary,
        isDark: isDark,
        isAmoled: isAmoled,
        child: all.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 440),
                    padding: const EdgeInsets.all(26),
                    decoration: _flagshipGlassDecoration(
                      context,
                      accent: AppStatusColors.success,
                      radius: 26,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _flagshipGradientBadge(
                          Icons.bookmark_added_rounded,
                          AppStatusColors.success,
                          AppStatusColors.info,
                          size: 62,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No Missed Questions Recorded Yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Whenever you miss or skip a question in any Post-Study Test, it is automatically saved here so you can drill & master it later.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Column(
                    children: [
                      // Vibrant Aurora Mistake Drill Hero
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                        child: StaggeredEntrance(
                          delayMs: 0,
                          child: NeonCometBorder(
                            primaryColor: Colors.white.withAlpha(210),
                            secondaryColor: Colors.amberAccent,
                            borderRadius: 22,
                            strokeWidth: 2.0,
                            child: ShimmerSweep(
                              borderRadius: BorderRadius.circular(22),
                              duration: const Duration(milliseconds: 4400),
                              child: Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      AppStatusColors.danger,
                                      AppStatusColors.warning,
                                      cs.primary,
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${_store.activeMistakeCount} Active Mistake(s) to Master',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 17.5,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            'Answer each missed question correctly twice in Mistake Drill to graduate it.',
                                            style: TextStyle(
                                              color:
                                                  Colors.white.withAlpha(232),
                                              fontSize: 12.2,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    SpringTapScale(
                                      child: ElevatedButton.icon(
                                        onPressed: activeInFilter == 0
                                            ? null
                                            : () async {
                                                await PostStudyTestScreen
                                                    .launchMistakeDrill(
                                                  context,
                                                  subjectFilter:
                                                      _selectedSubject,
                                                );
                                                if (mounted) setState(() {});
                                              },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.white,
                                          foregroundColor:
                                              AppStatusColors.danger,
                                          elevation: 4,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.quiz_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          'Quiz (${activeInFilter.clamp(0, 15)})',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // High-Contrast Subject Filter Pills
                      SizedBox(
                        height: 46,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: subjects.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final String subj = subjects[i];
                            return Center(
                              child: _flagshipGlowPill(
                                context: context,
                                label: subj,
                                selected: _selectedSubject == subj,
                                color: cs.primary,
                                onTap: () =>
                                    setState(() => _selectedSubject = subj),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Mistake Cards List
                      Expanded(
                        child: filtered.isEmpty
                            ? const Center(
                                child: Text(
                                  'No mistakes in this filter! Switch to "Show All" to review mastered ones.',
                                ),
                              )
                            : ListView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 6, 16, 28),
                                itemCount: filtered.length,
                                itemBuilder: (_, idx) {
                                  final MistakeItem m = filtered[idx];
                                  final String wrongAns =
                                      m.lastWrongOptionIndex == null
                                          ? 'Skipped'
                                          : m.question
                                              .options[m.lastWrongOptionIndex!];
                                  final String rightAns = m.question
                                      .options[m.question.correctIndex];
                                  final Color statusCol = m.isMastered
                                      ? AppStatusColors.success
                                      : AppStatusColors.warning;

                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Container(
                                      clipBehavior: Clip.antiAlias,
                                      decoration: _flagshipGlassDecoration(
                                        context,
                                        accent: statusCol,
                                        radius: 20,
                                      ),
                                      child: IntrinsicHeight(
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Container(
                                              width: 4.5,
                                              color: statusCol,
                                            ),
                                            Expanded(
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(15),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Wrap(
                                                      spacing: 8,
                                                      runSpacing: 6,
                                                      children: [
                                                        _chipBadge(
                                                          '${m.subject} • ${m.chapter}',
                                                          cs.primary,
                                                        ),
                                                        _chipBadge(
                                                          m.isMastered
                                                              ? 'Mastered (2/2)'
                                                              : 'Missed ${m.missCount}x • Streak ${m.streakCorrect}/2',
                                                          statusCol,
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 10),
                                                    Text(
                                                      m.question.question,
                                                      style: const TextStyle(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        height: 1.38,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Text(
                                                      'Your Last Pick: $wrongAns',
                                                      style: const TextStyle(
                                                        color: AppStatusColors
                                                            .danger,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      'Correct Answer: $rightAns',
                                                      style: const TextStyle(
                                                        color: AppStatusColors
                                                            .success,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Container(
                                                      width: double.infinity,
                                                      padding:
                                                          const EdgeInsets.all(
                                                              10),
                                                      decoration: BoxDecoration(
                                                        color: isDark
                                                            ? Colors.white
                                                                .withAlpha(10)
                                                            : statusCol
                                                                .withAlpha(14),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(12),
                                                      ),
                                                      child: Text(
                                                        'Why: ${m.question.explanation}',
                                                        style: const TextStyle(
                                                          fontSize: 12.8,
                                                          height: 1.38,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment.end,
                                                      children: [
                                                        TextButton.icon(
                                                          onPressed: () async {
                                                            await _store
                                                                .toggleMistakeMastered(
                                                                    m.id);
                                                            if (mounted) {
                                                              setState(() {});
                                                            }
                                                          },
                                                          icon: Icon(
                                                            m.isMastered
                                                                ? Icons
                                                                    .replay_rounded
                                                                : Icons
                                                                    .check_circle_outline,
                                                            size: 18,
                                                          ),
                                                          label: Text(
                                                            m.isMastered
                                                                ? 'Re-open'
                                                                : 'Mark Mastered',
                                                          ),
                                                        ),
                                                        IconButton(
                                                          tooltip: 'Delete',
                                                          onPressed: () async {
                                                            await _store
                                                                .deleteMistake(
                                                                    m.id);
                                                            if (mounted) {
                                                              setState(() {});
                                                            }
                                                          },
                                                          icon: const Icon(
                                                            Icons
                                                                .delete_outline_rounded,
                                                            color:
                                                                AppStatusColors
                                                                    .danger,
                                                            size: 19,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _chipBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _withOpacityCompat(color, 0.16),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: _withOpacityCompat(color, 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.2,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

// =============================================================================
// FLAGSHIP ASSESSMENT HISTORY SCREEN
// =============================================================================

class AssessmentHistoryScreen extends StatefulWidget {
  const AssessmentHistoryScreen({super.key});

  @override
  State<AssessmentHistoryScreen> createState() =>
      _AssessmentHistoryScreenState();
}

class _AssessmentHistoryScreenState extends State<AssessmentHistoryScreen> {
  final AssessmentStore _store = AssessmentStore.instance;
  bool _sortWeakestFirst = true;

  @override
  void initState() {
    super.initState();
    _store.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme cs = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final bool isAmoled = _isAmoledContext(context);
    final List<AssessmentReport> list = _sortWeakestFirst
        ? _store.priorityWeakReports
        : _store.reports;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            _flagshipGradientBadge(
              Icons.workspace_premium_rounded,
              cs.primary,
              AppStatusColors.violet,
              size: 34,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                '1–10 Topic Ratings',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        bottom: _flagshipAppBarBottom(cs.primary, cs.secondary),
        actions: [
          TextButton.icon(
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => _sortWeakestFirst = !_sortWeakestFirst);
            },
            icon: const Icon(Icons.sort_rounded, size: 18),
            label: Text(
              _sortWeakestFirst ? 'Weakest' : 'Latest',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: SpringTapScale(
        child: FloatingActionButton.extended(
          onPressed: () async {
            await PostStudyTestScreen.launch(
              context,
              triggeredFromStudyEnd: false,
            );
            if (mounted) setState(() {});
          },
          icon: const Icon(Icons.quiz_rounded),
          label: const Text(
            'New Topic Test',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ),
      body: AmbientAuraBackdrop(
        primary: cs.primary,
        secondary: cs.secondary,
        isDark: isDark,
        isAmoled: isAmoled,
        child: list.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 440),
                    padding: const EdgeInsets.all(26),
                    decoration: _flagshipGlassDecoration(
                      context,
                      accent: cs.primary,
                      radius: 26,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _flagshipGradientBadge(
                          Icons.assessment_rounded,
                          cs.primary,
                          AppStatusColors.pink,
                          size: 62,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No Topic Tests Taken Yet',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Finish a Study Mode session or tap "New Topic Test" to get your first 1–10 chapter rating and weakness breakdown.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 840),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
                    children: [
                      // Summary Aurora Banner
                      StaggeredEntrance(
                        delayMs: 0,
                        child: NeonCometBorder(
                          primaryColor: Colors.white.withAlpha(210),
                          secondaryColor: Colors.amberAccent,
                          borderRadius: 22,
                          strokeWidth: 2.0,
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  cs.primary,
                                  Color.lerp(
                                        cs.primary,
                                        AppStatusColors.violet,
                                        0.5,
                                      ) ??
                                      cs.primary,
                                  AppStatusColors.pink,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(
                              children: [
                                LiquidWaveProgress(
                                  progress:
                                      (_store.averageRating / 10.0).clamp(0, 1),
                                  color: Colors.white,
                                  size: 76,
                                  child: Text(
                                    '${_store.averageRating}',
                                    style: TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w900,
                                      color: _store.averageRating > 5.5
                                          ? cs.primary
                                          : Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Overall Chapter Mastery',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${list.length} test(s) completed • Avg ${_store.averageRating}/10 • Tap any card for full breakdown',
                                        style: TextStyle(
                                          color: Colors.white.withAlpha(228),
                                          fontSize: 12.2,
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
                      const SizedBox(height: 16),

                      // Report Cards
                      ...List.generate(list.length, (i) {
                        final AssessmentReport r = list[i];
                        final Color badgeColor = r.ratingOutOf10 >= 8.0
                            ? AppStatusColors.success
                            : (r.ratingOutOf10 >= 6.0
                                ? cs.primary
                                : (r.ratingOutOf10 >= 4.5
                                    ? AppStatusColors.warning
                                    : AppStatusColors.danger));

                        return StaggeredEntrance(
                          delayMs: 50 + (i * 40).clamp(0, 220),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: TiltPressCard(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        _SavedReportDetailPage(report: r),
                                  ),
                                );
                              },
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: _flagshipGlassDecoration(
                                  context,
                                  accent: badgeColor,
                                  radius: 20,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 56,
                                      height: 56,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            badgeColor,
                                            Color.lerp(
                                                  badgeColor,
                                                  AppStatusColors.violet,
                                                  0.38,
                                                ) ??
                                                badgeColor,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(15),
                                        boxShadow: [
                                          BoxShadow(
                                            color: badgeColor.withAlpha(78),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Text(
                                        r.ratingOutOf10.toStringAsFixed(1),
                                        style: const TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            r.chapter,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${r.subject} • ${r.correctCount}/${r.totalQuestions} (${r.accuracyPercent.round()}%) • ${r.weakAreas.length} weak area(s)',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: AppStatusColors.danger,
                                      ),
                                      onPressed: () async {
                                        await _store.deleteReport(r.id);
                                        if (mounted) setState(() {});
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _SavedReportDetailPage extends StatefulWidget {
  final AssessmentReport report;
  const _SavedReportDetailPage({required this.report});

  @override
  State<_SavedReportDetailPage> createState() => _SavedReportDetailPageState();
}

class _SavedReportDetailPageState extends State<_SavedReportDetailPage> {
  bool _showWrongOnly = true;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme cs = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final bool isAmoled = _isAmoledContext(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.report.chapter,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        bottom: _flagshipAppBarBottom(cs.primary, cs.secondary),
      ),
      body: AmbientAuraBackdrop(
        primary: cs.primary,
        secondary: cs.secondary,
        isDark: isDark,
        isAmoled: isAmoled,
        child: AssessmentReportView(
          report: widget.report,
          showWrongOnly: _showWrongOnly,
          onToggleWrongOnly: (v) => setState(() => _showWrongOnly = v),
        ),
      ),
    );
  }
}
