import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/assessment_models.dart';

Color _withOpacityCompat(Color c, double opacity) {
  return c.withAlpha((opacity.clamp(0.0, 1.0) * 255).round());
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
      MaterialPageRoute(
        builder: (_) => PostStudyTestScreen(
          studiedMinutes: studiedMinutes,
          initialSubject: initialSubject,
          initialTopic: initialTopic,
          triggeredFromStudyEnd: triggeredFromStudyEnd,
        ),
      ),
    );
  }

  static Future<void> openHistory(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const AssessmentHistoryScreen(),
      ),
    );
  }

  static Future<void> openMistakeNotebook(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const MistakeNotebookScreen(),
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
          initialSubject:
              (subjectFilter == null || subjectFilter == 'All')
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter the chapter or topic you studied first!'),
        ),
      );
      return;
    }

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
  }

  Future<void> _openAiKeyDialog() async {
    final TextEditingController keyCtrl =
        TextEditingController(text: _store.geminiApiKey);
    bool testing = false;
    ApiKeyTestResult? testResult;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.auto_awesome_rounded),
                SizedBox(width: 8),
                Expanded(child: Text('100% Exact Chapter AI Engine')),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'To generate 10–15 exact questions for ANY chapter or topic in ANY subject, add a free Gemini API key (takes 30 seconds):',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _withOpacityCompat(
                        Theme.of(ctx).colorScheme.primary,
                        0.08,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '1. Open Chrome → aistudio.google.com/apikey',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        SizedBox(height: 4),
                        Text(
                          '2. Tap "Create API Key" and copy the key (starts with AIza...)',
                          style: TextStyle(fontSize: 12),
                        ),
                        SizedBox(height: 4),
                        Text(
                          '3. Paste below → tap "Test Key" → tap "Save Key".',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: keyCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Gemini API Key',
                      hintText: 'AIzaSy...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: testing
                            ? null
                            : () async {
                                setDialogState(() {
                                  testing = true;
                                  testResult = null;
                                });
                                final ApiKeyTestResult res =
                                    await QuizGeneratorService.testGeminiKey(
                                  keyCtrl.text,
                                );
                                if (ctx.mounted) {
                                  setDialogState(() {
                                    testing = false;
                                    testResult = res;
                                  });
                                }
                              },
                        icon: testing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.wifi_tethering_rounded, size: 18),
                        label: Text(testing ? 'Testing...' : 'Test Key'),
                      ),
                    ],
                  ),
                  if (testResult != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _withOpacityCompat(
                          testResult!.ok ? Colors.green : Colors.red,
                          0.12,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        testResult!.message,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: testResult!.ok
                              ? Colors.green.shade700
                              : Colors.red.shade700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  await _store.saveApiKey('');
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) setState(() {});
                },
                child: const Text('Clear'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  await _store.saveApiKey(keyCtrl.text);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) setState(() {});
                },
                child: const Text('Save Key'),
              ),
            ],
          );
        },
      ),
    );
    keyCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_appBarTitle()),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(_report),
        ),
        actions: [
          if (_stage == _AssessmentStage.setup)
            IconButton(
              tooltip: 'Mistake Notebook',
              icon: const Icon(Icons.bookmark_remove_outlined),
              onPressed: () => PostStudyTestScreen.openMistakeNotebook(context),
            ),
          if (_stage == _AssessmentStage.setup)
            IconButton(
              tooltip: 'Past Test Ratings',
              icon: const Icon(Icons.history_rounded),
              onPressed: () => PostStudyTestScreen.openHistory(context),
            ),
          if (_stage == _AssessmentStage.setup)
            IconButton(
              tooltip: 'AI Quiz Settings',
              icon: Icon(
                _store.hasApiKey
                    ? Icons.auto_awesome_rounded
                    : Icons.auto_awesome_outlined,
                color: _store.hasApiKey ? Colors.green : cs.primary,
              ),
              onPressed: _openAiKeyDialog,
            ),
        ],
      ),
      body: SafeArea(
        child: switch (_stage) {
          _AssessmentStage.setup => _buildSetupStage(theme, cs),
          _AssessmentStage.generating => _buildGeneratingStage(theme, cs),
          _AssessmentStage.testing => _buildTestingStage(theme, cs),
          _AssessmentStage.report => _buildReportStage(theme, cs),
        },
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

  Widget _buildSetupStage(ThemeData theme, ColorScheme cs) {
    final bool isDark = theme.brightness == Brightness.dark;
    final Color cardBg = isDark ? cs.surfaceContainerHigh : cs.surface;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    cs.primary,
                    _withOpacityCompat(cs.primary, 0.78),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _withOpacityCompat(Colors.white, 0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.verified_rounded,
                      color: Colors.white,
                      size: 30,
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
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.triggeredFromStudyEnd
                              ? 'Auto-DND & App Blocker are now OFF. Tell us the exact chapter you studied to get a 10–15 question test & 1–10 rating.'
                              : 'Enter your chapter or topic to generate a targeted 10–15 question test, 1–10 rating, and weak-area plan.',
                          style: TextStyle(
                            color: _withOpacityCompat(Colors.white, 0.92),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _withOpacityCompat(
                  _store.hasApiKey ? Colors.green : Colors.amber.shade700,
                  0.11,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _withOpacityCompat(
                    _store.hasApiKey ? Colors.green : Colors.amber.shade700,
                    0.4,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _store.hasApiKey
                        ? Icons.auto_awesome_rounded
                        : Icons.tips_and_updates_rounded,
                    color: _store.hasApiKey
                        ? Colors.green
                        : Colors.amber.shade800,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _store.hasApiKey
                              ? 'AI Custom Chapter Engine Active (Gemini)'
                              : 'Offline Mode Active — Add Free AI Key for ANY Chapter!',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _store.hasApiKey
                              ? 'Every question will be generated strictly from your exact chapter, subtopics, and exam level.'
                              : 'Without a free Gemini key, offline tests can only pull from limited built-in questions (or your pasted notes below).',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _openAiKeyDialog,
                    child: Text(_store.hasApiKey ? 'AI Key' : 'Set Free Key'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _withOpacityCompat(cs.outline, 0.22),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '1. What chapter or topic did you study?',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _subjectPresets.map((subj) {
                      final bool selected = _subjectController.text
                              .trim()
                              .toLowerCase() ==
                          subj.toLowerCase();
                      return ChoiceChip(
                        label: Text(subj),
                        selected: selected,
                        onSelected: (_) {
                          setState(() {
                            _subjectController.text = subj;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _subjectController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Subject',
                      hintText: 'e.g., Physics, Organic Chemistry, Data Structures',
                      prefixIcon: Icon(Icons.menu_book_rounded),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _chapterController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Exact Chapter / Topic Studied *',
                      hintText:
                          'e.g., Electrostatics, Rotational Motion, French Revolution',
                      prefixIcon: Icon(Icons.topic_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _subtopicsController,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Specific Subtopics Covered (Optional)',
                      hintText:
                          'Comma separated: e.g., Gauss Law, Electric Flux, Dipole Torque',
                      prefixIcon: Icon(Icons.list_alt_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _notesController,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText:
                          'Paste Chapter Notes / Key Points (Optional — Works Offline too!)',
                      hintText:
                          'Tip: Write 4+ bullet points like "Gauss Law: Flux = Q/e0" to generate exact offline questions even without an API key.',
                      prefixIcon: Icon(Icons.notes_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '2. Exam / Class Level',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _examLevels.map((lvl) {
                      return ChoiceChip(
                        label: Text(lvl),
                        selected: _examLevel == lvl,
                        onSelected: (_) => setState(() => _examLevel = lvl),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '3. Test Length',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _withOpacityCompat(cs.primary, 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$_questionCount Questions',
                          style: TextStyle(
                            color: cs.primary,
                            fontWeight: FontWeight.w700,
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
                  const SizedBox(height: 12),
                  Text(
                    '4. Difficulty Style',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _difficultyModes.map((mode) {
                      return ChoiceChip(
                        label: Text(mode),
                        selected: _difficultyMode == mode,
                        onSelected: (_) =>
                            setState(() => _difficultyMode = mode),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 54,
              child: FilledButton.icon(
                onPressed: _generateAndStartTest,
                icon: const Icon(Icons.quiz_rounded),
                label: Text(
                  'Generate $_questionCount-Question Chapter Test',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_store.allMistakes.isNotEmpty) ...[
              OutlinedButton.icon(
                onPressed: () async {
                  await PostStudyTestScreen.openMistakeNotebook(context);
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.bookmark_remove_rounded),
                label: Text(
                  'Mistake Notebook (${_store.activeMistakeCount} to master)',
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (_store.reports.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => PostStudyTestScreen.openHistory(context),
                icon: const Icon(Icons.analytics_outlined),
                label: Text(
                  'View Past Test Ratings (${_store.reports.length}) • Avg ${_store.averageRating}/10',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGeneratingStage(ThemeData theme, ColorScheme cs) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: CircularProgressIndicator(
                strokeWidth: 4,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Creating $_questionCount Questions on "${_chapterController.text.trim()}"...',
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _store.hasApiKey
                  ? 'Gemini AI is writing $_examLevel questions strictly focused on your chapter.'
                  : 'Building questions from your pasted notes and chapter bank.',
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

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
    final Color cardBg = isDark ? cs.surfaceContainerHigh : cs.surface;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Column(
          children: [
            LinearProgressIndicator(value: progress, minHeight: 5),
            if (_engineNotice != null)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: _withOpacityCompat(
                  _usedAiEngine ? Colors.green : Colors.amber.shade700,
                  0.12,
                ),
                child: Row(
                  children: [
                    Icon(
                      _usedAiEngine
                          ? Icons.auto_awesome_rounded
                          : Icons.info_outline_rounded,
                      size: 16,
                      color: _usedAiEngine
                          ? Colors.green
                          : Colors.amber.shade800,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _engineNotice!,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            SizedBox(
              height: 54,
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
                    bg = _withOpacityCompat(Colors.amber, 0.25);
                    fg = Colors.amber.shade800;
                  } else if (answered) {
                    bg = _withOpacityCompat(Colors.green, 0.2);
                    fg = Colors.green.shade700;
                  } else {
                    bg = _withOpacityCompat(cs.outline, 0.14);
                    fg = theme.textTheme.bodyMedium?.color ?? Colors.grey;
                  }

                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _currentIndex = idx),
                    child: Container(
                      width: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(10),
                        border: isCurrent
                            ? Border.all(color: cs.primary, width: 2)
                            : null,
                      ),
                      child: Text(
                        '${idx + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _withOpacityCompat(cs.outline, 0.22),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _pill(q.subtopic, cs.primary),
                            _pill(q.skillType, Colors.teal),
                            _pill(
                              q.difficulty == 3
                                  ? 'Hard'
                                  : (q.difficulty == 2 ? 'Medium' : 'Easy'),
                              q.difficulty == 3
                                  ? Colors.deepOrange
                                  : (q.difficulty == 2
                                      ? Colors.amber.shade700
                                      : Colors.green),
                            ),
                            _pill('${qSec}s', Colors.blueGrey),
                            if (_engineLabel.isNotEmpty)
                              _pill(_engineLabel, Colors.indigo),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Q${_currentIndex + 1}. ${q.question}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 18),
                        ...List.generate(q.options.length, (optIdx) {
                          final bool isPicked = selectedOption == optIdx;
                          final String letter =
                              String.fromCharCode(65 + optIdx);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                setState(() {
                                  _selectedAnswers[_currentIndex] = optIdx;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isPicked
                                      ? _withOpacityCompat(cs.primary, 0.14)
                                      : _withOpacityCompat(cs.outline, 0.06),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isPicked
                                        ? cs.primary
                                        : _withOpacityCompat(cs.outline, 0.25),
                                    width: isPicked ? 2 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 30,
                                      height: 30,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: isPicked
                                            ? cs.primary
                                            : _withOpacityCompat(
                                                cs.outline, 0.16),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        letter,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: isPicked
                                              ? Colors.white
                                              : theme.textTheme.bodyLarge
                                                  ?.color,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        q.options[optIdx],
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: isPicked
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton.icon(
                              onPressed: () {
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
                                color: isMarked ? Colors.amber.shade700 : null,
                              ),
                              label: Text(
                                isMarked ? 'Marked for Review' : 'Mark Review',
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
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: BoxDecoration(
                color: cardBg,
                border: Border(
                  top: BorderSide(
                    color: _withOpacityCompat(cs.outline, 0.2),
                  ),
                ),
              ),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _currentIndex > 0
                        ? () => setState(() => _currentIndex--)
                        : null,
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: const Text('Previous'),
                  ),
                  const Spacer(),
                  Text(
                    '${_selectedAnswers.length}/${_questions.length} answered',
                    style: theme.textTheme.bodySmall,
                  ),
                  const Spacer(),
                  if (_currentIndex < _questions.length - 1)
                    FilledButton.icon(
                      onPressed: () => setState(() => _currentIndex++),
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Next'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _confirmAndSubmitTest,
                      icon: const Icon(Icons.check_circle_rounded),
                      label: const Text('Submit Test'),
                    ),
                ],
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
        color: _withOpacityCompat(color, 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// Reusable 1–10 Rating, Weak-Areas & Improvement Report View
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
    if (rating >= 8.0) return Colors.green.shade600;
    if (rating >= 6.5) return Colors.indigo;
    if (rating >= 4.5) return Colors.amber.shade700;
    return Colors.red.shade600;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme cs = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final Color cardBg = isDark ? cs.surfaceContainerHigh : cs.surface;
    final Color scoreColor = _ratingColor(report.ratingOutOf10);

    final List<QuestionAttempt> visibleAttempts = showWrongOnly
        ? report.attempts.where((a) => !a.isCorrect).toList()
        : report.attempts;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: _withOpacityCompat(scoreColor, 0.4),
                  width: 1.5,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 112,
                        height: 112,
                        child: CustomPaint(
                          painter: _RatingGaugePainter(
                            progress: (report.ratingOutOf10 / 10.0)
                                .clamp(0.0, 1.0),
                            color: scoreColor,
                            trackColor: _withOpacityCompat(cs.outline, 0.2),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  report.ratingOutOf10.toStringAsFixed(1),
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    color: scoreColor,
                                  ),
                                ),
                                Text(
                                  'out of 10',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _withOpacityCompat(scoreColor, 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                report.masteryLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: scoreColor,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              report.chapter,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${report.subject} • ${report.usedAiEngine ? 'AI Custom Test' : 'Diagnostic Test'}',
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
                        Colors.green.shade600,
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
                        Colors.red.shade600,
                      ),
                      const SizedBox(width: 8),
                      _miniStat(
                        'Avg Pace',
                        '${report.avgSecondsPerQuestion.round()}s/Q',
                        Colors.teal,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _withOpacityCompat(cs.outline, 0.22),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.warning_amber_rounded,
                          color: Colors.red.shade600),
                      const SizedBox(width: 8),
                      Text(
                        'Weak Areas Identified',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (report.weakAreas.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _withOpacityCompat(Colors.green, 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.emoji_events_rounded, color: Colors.green),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'No major weak areas detected in this test! Try Exam-Level mode next to push your ceiling higher.',
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...report.weakAreas.map((w) {
                      final Color sevColor = w.severity == 'Critical'
                          ? Colors.red.shade600
                          : (w.severity == 'Moderate'
                              ? Colors.deepOrange
                              : Colors.amber.shade700);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _withOpacityCompat(sevColor, 0.08),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _withOpacityCompat(sevColor, 0.3),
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
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _withOpacityCompat(sevColor, 0.16),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '${w.severity} • ${w.accuracyPercent.round()}%',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: sevColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: (w.accuracyPercent / 100.0)
                                      .clamp(0.05, 1.0),
                                  minHeight: 6,
                                  color: sevColor,
                                  backgroundColor:
                                      _withOpacityCompat(sevColor, 0.16),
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
                    Text(
                      'Strong Areas',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: report.strongAreas
                          .map(
                            (s) => Chip(
                              avatar: const Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: Colors.green,
                              ),
                              label: Text(s),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _withOpacityCompat(cs.primary, 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.trending_up_rounded, color: cs.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Areas Needing Improvement & Action Plan',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
                              color: _withOpacityCompat(cs.primary, 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: cs.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              report.improvementSteps[i],
                              style: const TextStyle(height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Question Review',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment<bool>(
                      value: true,
                      label: Text(
                        'Wrong (${report.wrongCount + report.skippedCount})',
                      ),
                    ),
                    ButtonSegment<bool>(
                      value: false,
                      label: Text('All (${report.totalQuestions})'),
                    ),
                  ],
                  selected: {showWrongOnly},
                  onSelectionChanged: (set) => onToggleWrongOnly(set.first),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (visibleAttempts.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _withOpacityCompat(Colors.green, 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'You answered every single question correctly! Switch to "All" to review explanations.',
                ),
              )
            else
              ...visibleAttempts.asMap().entries.map((entry) {
                final QuestionAttempt a = entry.value;
                final bool ok = a.isCorrect;
                final Color badgeColor = ok
                    ? Colors.green.shade600
                    : (a.isSkipped
                        ? Colors.amber.shade700
                        : Colors.red.shade600);
                final String userAnsText = a.selectedIndex == null
                    ? 'Skipped (No answer)'
                    : a.question.options[a.selectedIndex!];
                final String correctAnsText =
                    a.question.options[a.question.correctIndex];

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _withOpacityCompat(badgeColor, 0.35),
                      ),
                    ),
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
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${a.question.subtopic} • ${a.question.skillType}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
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
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (!ok) ...[
                          Text(
                            'Your Answer: $userAnsText',
                            style: TextStyle(
                              color: Colors.red.shade600,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        Text(
                          'Correct Answer: $correctAnsText',
                          style: TextStyle(
                            color: Colors.green.shade700,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _withOpacityCompat(cs.outline, 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Why: ${a.question.explanation}',
                            style: const TextStyle(fontSize: 13, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 16),
            if (onRetake != null || onDone != null)
              Row(
                children: [
                  if (onRetake != null)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onRetake,
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text('New Test'),
                      ),
                    ),
                  if (onRetake != null && onDone != null)
                    const SizedBox(width: 12),
                  if (onDone != null)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onDone,
                        icon: const Icon(Icons.done_all_rounded),
                        label: const Text('Save & Finish'),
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
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: _withOpacityCompat(color, 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 11),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _RatingGaugePainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;

  const _RatingGaugePainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (min(size.width, size.height) / 2) - 8;

    final Paint trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    final Paint progressPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RatingGaugePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

/// Dedicated Mistake Notebook with "Quiz My Past Mistakes" Drill Mode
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
    final Color cardBg = isDark ? cs.surfaceContainerHigh : cs.surface;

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
        title: const Text('Mistake Notebook'),
        actions: [
          TextButton(
            onPressed: () => setState(() => _activeOnly = !_activeOnly),
            child: Text(_activeOnly ? 'Active Only' : 'Show All'),
          ),
        ],
      ),
      body: all.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.bookmark_added_outlined,
                      size: 64,
                      color: _withOpacityCompat(cs.primary, 0.5),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'No Missed Questions Recorded Yet',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Whenever you miss or skip a question in any Post-Study Test, it is automatically saved here so you can drill it later.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  children: [
                    // Hero Drill Banner
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _withOpacityCompat(cs.primary, 0.11),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _withOpacityCompat(cs.primary, 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${_store.activeMistakeCount} Active Mistake(s) to Master',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Answer a missed question correctly twice in Mistake Drill to graduate it.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilledButton.icon(
                              onPressed: activeInFilter == 0
                                  ? null
                                  : () async {
                                      await PostStudyTestScreen.launchMistakeDrill(
                                        context,
                                        subjectFilter: _selectedSubject,
                                      );
                                      if (mounted) setState(() {});
                                    },
                              icon: const Icon(Icons.quiz_rounded, size: 18),
                              label: Text(
                                'Quiz Mistakes (${activeInFilter.clamp(0, 15)})',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Subject Filter Chips
                    SizedBox(
                      height: 46,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: subjects.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final String subj = subjects[i];
                          return ChoiceChip(
                            label: Text(subj),
                            selected: _selectedSubject == subj,
                            onSelected: (_) =>
                                setState(() => _selectedSubject = subj),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Mistake List
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Text(
                                'No mistakes in this filter! Switch to "Show All" to review mastered ones.',
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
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
                                    ? Colors.green.shade600
                                    : Colors.deepOrange;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: _withOpacityCompat(statusCol, 0.35),
                                    ),
                                  ),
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
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Your Last Pick: $wrongAns',
                                        style: TextStyle(
                                          color: Colors.red.shade600,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Correct Answer: $rightAns',
                                        style: TextStyle(
                                          color: Colors.green.shade700,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: _withOpacityCompat(
                                              cs.outline, 0.08),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          'Why: ${m.question.explanation}',
                                          style: const TextStyle(fontSize: 13),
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
                                                  .toggleMistakeMastered(m.id);
                                              if (mounted) setState(() {});
                                            },
                                            icon: Icon(
                                              m.isMastered
                                                  ? Icons.replay_rounded
                                                  : Icons.check_circle_outline,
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
                                              await _store.deleteMistake(m.id);
                                              if (mounted) setState(() {});
                                            },
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              size: 19,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _chipBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _withOpacityCompat(color, 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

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
    final List<AssessmentReport> list = _sortWeakestFirst
        ? _store.priorityWeakReports
        : _store.reports;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Topic Ratings & Weak Chapters'),
        actions: [
          TextButton.icon(
            onPressed: () =>
                setState(() => _sortWeakestFirst = !_sortWeakestFirst),
            icon: const Icon(Icons.sort_rounded),
            label: Text(_sortWeakestFirst ? 'Weakest First' : 'Latest First'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await PostStudyTestScreen.launch(
            context,
            triggeredFromStudyEnd: false,
          );
          if (mounted) setState(() {});
        },
        icon: const Icon(Icons.quiz_rounded),
        label: const Text('New Topic Test'),
      ),
      body: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.assessment_outlined,
                      size: 64,
                      color: _withOpacityCompat(cs.primary, 0.5),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'No Topic Tests Taken Yet',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Finish a Study Mode session or tap "New Topic Test" to get your first 1–10 chapter rating and weakness breakdown.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  itemCount: list.length,
                  itemBuilder: (ctx, i) {
                    final AssessmentReport r = list[i];
                    final Color badgeColor = r.ratingOutOf10 >= 8.0
                        ? Colors.green.shade600
                        : (r.ratingOutOf10 >= 6.0
                            ? Colors.indigo
                            : (r.ratingOutOf10 >= 4.5
                                ? Colors.amber.shade700
                                : Colors.red.shade600));

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        leading: Container(
                          width: 54,
                          height: 54,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _withOpacityCompat(badgeColor, 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            r.ratingOutOf10.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: badgeColor,
                            ),
                          ),
                        ),
                        title: Text(
                          r.chapter,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${r.subject} • ${r.correctCount}/${r.totalQuestions} (${r.accuracyPercent.round()}%) • ${r.weakAreas.length} weak area(s)',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            await _store.deleteReport(r.id);
                            if (mounted) setState(() {});
                          },
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => _SavedReportDetailPage(report: r),
                            ),
                          );
                        },
                      ),
                    );
                  },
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
    return Scaffold(
      appBar: AppBar(title: Text(widget.report.chapter)),
      body: AssessmentReportView(
        report: widget.report,
        showWrongOnly: _showWrongOnly,
        onToggleWrongOnly: (v) => setState(() => _showWrongOnly = v),
      ),
    );
  }
}
