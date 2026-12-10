import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';
import '../models/board_papers_models.dart';
import '../theme/app_theme.dart';
import '../widgets/study_animations.dart';

class BoardPapersScreen extends StatefulWidget {
  final AppSettingsController settings;
  final String? initialSubject;

  const BoardPapersScreen({
    super.key,
    required this.settings,
    this.initialSubject,
  });

  /// Opens the Board PYQ & Sample Paper Vault with a smooth depth-bloom transition.
  static Future<void> open(
    BuildContext context, {
    required AppSettingsController settings,
    String? initialSubject,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 360),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => BoardPapersScreen(
          settings: settings,
          initialSubject: initialSubject,
        ),
        transitionsBuilder: (_, animation, __, child) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutExpo,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  State<BoardPapersScreen> createState() => _BoardPapersScreenState();
}

class _BoardPapersScreenState extends State<BoardPapersScreen> {
  final BoardPapersController _store = BoardPapersController.instance;

  int _tabIndex = 0; // 0 = 10-Yr PYQs, 1 = Sample Papers, 2 = High-Yield Bank
  String _selectedSubject = 'Physics';
  int _marksFilter = 0; // 0 = All, 2 = 1-2M, 3 = 3M, 5 = 4-5M
  final Set<String> _revealedQuestionIds = {};

  @override
  void initState() {
    super.initState();
    _initStore();
  }

  String? _matchBoardSubject(String raw, List<String> available) {
    final String q = raw.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final String s in available) {
      if (s.toLowerCase() == q) return s;
    }
    for (final String s in available) {
      final String sl = s.toLowerCase();
      if (sl.contains(q) || q.contains(sl)) return s;
    }
    final Map<String, List<String>> aliases = {
      'Physics': ['phy', 'mechanics', 'electro'],
      'Chemistry': ['chem', 'organic', 'inorganic'],
      'Mathematics': ['math', 'calculus', 'algebra'],
      'Biology': ['bio', 'botany', 'zoology'],
      'Computer Science': ['comp', 'cs', 'python', 'coding', 'it'],
      'Computer / IT': ['comp', 'cs', 'it'],
      'English': ['eng', 'lit'],
      'Economics': ['eco'],
      'Accountancy': ['acc'],
      'Business Studies': ['bus', 'bst'],
      'Social Science': ['soc', 'hist', 'pol', 'geo', 'sst'],
      'Science': ['sci'],
      'Hindi': ['hin'],
    };
    for (final String s in available) {
      final List<String> keys = aliases[s] ?? const [];
      if (keys.any((k) => q.contains(k))) return s;
    }
    return null;
  }

  Future<void> _initStore() async {
    await _store.ensureLoaded();
    if (!mounted) return;
    final List<String> subs =
        BoardPaperCatalog.subjectsForClass(_store.selectedClass);
    final String? requested = widget.initialSubject != null
        ? _matchBoardSubject(widget.initialSubject!, subs)
        : null;
    if (requested != null) {
      setState(() => _selectedSubject = requested);
    } else if (!subs.contains(_selectedSubject) && subs.isNotEmpty) {
      setState(() => _selectedSubject = subs.first);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _copyOfficialPortal(String board, {String? customUrl}) {
    final BoardOfficialPortal portal = BoardPaperCatalog.portalForBoard(board);
    final String urlToCopy =
        (customUrl != null && customUrl.trim().isNotEmpty)
            ? customUrl.trim()
            : portal.url;
    Clipboard.setData(ClipboardData(text: urlToCopy));
    HapticFeedback.selectionClick();
    _toast('Copied official link ($urlToCopy) — paste in Chrome to download PDF!');
  }

  Future<void> _showBoardAndClassSelector() async {
    String tempBoard = _store.selectedBoard;
    String tempClass = _store.selectedClass;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.school_rounded),
              SizedBox(width: 8),
              Expanded(child: Text('Select Board & Class')),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Education Board',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: BoardPaperCatalog.boards.map((b) {
                      return ChoiceChip(
                        label: Text(b),
                        selected: tempBoard == b,
                        onSelected: (_) => setDialogState(() => tempBoard = b),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Board Class',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: BoardPaperCatalog.boardClasses.map((c) {
                      return ChoiceChip(
                        label: Text(c),
                        selected: tempClass == c,
                        onSelected: (_) => setDialogState(() => tempClass = c),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                _store.setBoardAndClass(
                  board: tempBoard,
                  studentClass: tempClass,
                );
                final List<String> subs =
                    BoardPaperCatalog.subjectsForClass(tempClass);
                setState(() {
                  if (!subs.contains(_selectedSubject) && subs.isNotEmpty) {
                    _selectedSubject = subs.first;
                  }
                });
                Navigator.pop(ctx);
              },
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showLogScoreDialog(
    BoardPaperEntry paper, {
    int? prefilledMinutes,
  }) async {
    final TextEditingController marksCtrl = TextEditingController(
      text: paper.marksObtained?.toString() ?? '',
    );
    final TextEditingController minsCtrl = TextEditingController(
      text: (prefilledMinutes ??
              (paper.timeTakenMinutes > 0
                  ? paper.timeTakenMinutes
                  : paper.durationMinutes))
          .toString(),
    );
    final TextEditingController notesCtrl =
        TextEditingController(text: paper.weakChaptersNote);
    final TextEditingController pdfCtrl =
        TextEditingController(text: paper.customPdfUrl);

    int silly = paper.sillyMistakes;
    int conceptual = paper.conceptualGaps;
    PaperStatus status = paper.status == PaperStatus.notAttempted
        ? PaperStatus.solved
        : paper.status;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.assignment_turned_in_rounded),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Log Paper Result',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 450,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    paper.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: PaperStatus.values.map((st) {
                      final String lbl = switch (st) {
                        PaperStatus.notAttempted => 'Not Solved',
                        PaperStatus.inProgress => 'In Progress',
                        PaperStatus.solved => 'Solved',
                      };
                      return ChoiceChip(
                        label: Text(lbl),
                        selected: status == st,
                        onSelected: (_) => setDialogState(() => status = st),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: marksCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Marks (out of ${paper.maxMarks})',
                            hintText: 'e.g., ${(paper.maxMarks * 0.85).round()}',
                            prefixIcon: const Icon(Icons.grade_rounded),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: minsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Time Taken (min)',
                            hintText: '180',
                            prefixIcon: Icon(Icons.timer_outlined),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Silly / Calculation Mistakes',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: silly > 0
                            ? () => setDialogState(() => silly--)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      Text(
                        '$silly',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      IconButton(
                        onPressed: () => setDialogState(() => silly++),
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Conceptual Gaps Found',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: conceptual > 0
                            ? () => setDialogState(() => conceptual--)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      Text(
                        '$conceptual',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      IconButton(
                        onPressed: () => setDialogState(() => conceptual++),
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Weak Chapters / Paper Analysis Note',
                      hintText: 'e.g., Lost 4 marks in Wave Optics numericals...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: pdfCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Saved PDF / Drive Link (Optional)',
                      hintText: 'Paste your Drive or official PDF URL...',
                      prefixIcon: Icon(Icons.link_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                final int? parsedMarks = int.tryParse(marksCtrl.text.trim());
                final int? clampedMarks = parsedMarks?.clamp(0, paper.maxMarks);
                final int parsedMins =
                    (int.tryParse(minsCtrl.text.trim()) ?? paper.durationMinutes)
                        .clamp(1, 300);

                _store.savePaperAttempt(
                  paper: paper,
                  status: status,
                  marksObtained: clampedMarks,
                  timeTakenMinutes: parsedMins,
                  sillyMistakes: silly,
                  conceptualGaps: conceptual,
                  weakChaptersNote: notesCtrl.text,
                  customPdfUrl: pdfCtrl.text,
                );
                Navigator.pop(ctx);
                _toast('Saved attempt for "${paper.title}"!');
              },
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text('Save Result'),
            ),
          ],
        ),
      ),
    );

    marksCtrl.dispose();
    minsCtrl.dispose();
    notesCtrl.dispose();
    pdfCtrl.dispose();
  }

  Future<void> _showAddCustomPaperDialog() async {
    final BoardPaperBlueprint bp = BoardPaperCatalog.blueprintFor(
      board: _store.selectedBoard,
      studentClass: _store.selectedClass,
      subject: _selectedSubject,
    );
    final TextEditingController titleCtrl = TextEditingController();
    final TextEditingController marksCtrl =
        TextEditingController(text: bp.maxMarks.toString());
    final TextEditingController minsCtrl =
        TextEditingController(text: bp.durationMinutes.toString());
    final TextEditingController linkCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Pre-Board / Mock Paper'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Paper Title *',
                    hintText: 'e.g., School Pre-Board 1 ($_selectedSubject)',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: marksCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Max Marks',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: minsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Duration (min)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: linkCtrl,
                  decoration: const InputDecoration(
                    labelText: 'PDF / Drive Link (Optional)',
                    prefixIcon: Icon(Icons.link_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty) return;
              _store.addCustomPaper(
                board: _store.selectedBoard,
                studentClass: _store.selectedClass,
                subject: _selectedSubject,
                title: titleCtrl.text,
                maxMarks: int.tryParse(marksCtrl.text.trim()) ?? bp.maxMarks,
                durationMinutes:
                    int.tryParse(minsCtrl.text.trim()) ?? bp.durationMinutes,
                customPdfUrl: linkCtrl.text,
              );
              Navigator.pop(ctx);
              _toast('Added "${titleCtrl.text.trim()}" to Sample Papers!');
            },
            child: const Text('Add Paper'),
          ),
        ],
      ),
    );

    titleCtrl.dispose();
    marksCtrl.dispose();
    minsCtrl.dispose();
    linkCtrl.dispose();
  }

  Future<void> _launchExamSimulator(BoardPaperEntry paper) async {
    final BoardPaperBlueprint bp = BoardPaperCatalog.blueprintFor(
      board: paper.board,
      studentClass: paper.studentClass,
      subject: paper.subject,
    );

    final int? elapsedMinutes = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        builder: (_) => _BoardExamSimulatorPage(
          settings: widget.settings,
          paper: paper,
          blueprint: bp,
          accentColor: BoardPaperCatalog.colorForSubject(paper.subject),
        ),
      ),
    );

    if (elapsedMinutes != null && mounted) {
      await _showLogScoreDialog(paper, prefilledMinutes: elapsedMinutes);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.settings, _store]),
      builder: (context, _) {
        final AppSettingsController s = widget.settings;
        final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
        final bool isDark = s.isDarkOrAmoled;
        final bool isAmoled = s.themeModeIndex == 2;
        final Color primary = s.accentColor;
        final Color secondary = s.secondaryColor;

        final List<String> subjects =
            BoardPaperCatalog.subjectsForClass(_store.selectedClass);
        if (!subjects.contains(_selectedSubject) && subjects.isNotEmpty) {
          _selectedSubject = subjects.first;
        }

        final Color subColor =
            BoardPaperCatalog.colorForSubject(_selectedSubject);
        final BoardPaperBlueprint blueprint = BoardPaperCatalog.blueprintFor(
          board: _store.selectedBoard,
          studentClass: _store.selectedClass,
          subject: _selectedSubject,
        );
        final BoardOfficialPortal portal =
            BoardPaperCatalog.portalForBoard(_store.selectedBoard);

        final List<BoardPaperEntry> pyqList = _store.pyqsFor(
          board: _store.selectedBoard,
          studentClass: _store.selectedClass,
          subject: _selectedSubject,
        );
        final List<BoardPaperEntry> sqpList = _store.samplePapersFor(
          board: _store.selectedBoard,
          studentClass: _store.selectedClass,
          subject: _selectedSubject,
        );
        final List<HighYieldBoardQuestion> hyQuestions =
            BoardPaperCatalog.highYieldQuestionsFor(
          studentClass: _store.selectedClass,
          subject: _selectedSubject,
        ).where((q) {
          if (_marksFilter == 0) return true;
          if (_marksFilter == 2) return q.marks <= 2;
          if (_marksFilter == 3) return q.marks == 3;
          return q.marks >= 4;
        }).toList();

        final int subjectTotalPapers = pyqList.length + sqpList.length;
        final int subjectSolved = [...pyqList, ...sqpList]
            .where((p) => p.status == PaperStatus.solved)
            .length;
        final double subjectRatio = subjectTotalPapers == 0
            ? 0.0
            : (subjectSolved / subjectTotalPapers).clamp(0.0, 1.0);

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primary, AppStatusColors.warning],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.history_edu_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Board PYQ & Sample Vault',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(2.5),
              child: AnimatedGradientBar(
                height: 2.5,
                colors: [
                  primary.withAlpha(200),
                  AppStatusColors.warning.withAlpha(175),
                  secondary.withAlpha(185),
                ],
              ),
            ),
            actions: [
              TextButton.icon(
                onPressed: _showBoardAndClassSelector,
                icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                label: Text(
                  '${_store.selectedBoard.split(' ').first} • ${_store.selectedClass.replaceAll('Class ', 'Cl ')}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: AmbientAuraBackdrop(
            primary: subColor,
            secondary: secondary,
            isDark: isDark,
            isAmoled: isAmoled,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final bool isWide = constraints.maxWidth >= 820;
                final double pad = isWide ? 24 : 15;

                return SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: pad, vertical: 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. AURORA HERO BANNER
                          StaggeredEntrance(
                            delayMs: 0,
                            child: _buildVaultHero(
                              primary: primary,
                              subColor: subColor,
                              secondary: secondary,
                              portal: portal,
                              subjectSolved: subjectSolved,
                              subjectTotal: subjectTotalPapers,
                              subjectRatio: subjectRatio,
                              isWide: isWide,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 2. SUBJECT SELECTOR PILL BAR
                          StaggeredEntrance(
                            delayMs: 50,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: subjects.map((sub) {
                                  final bool sel = sub == _selectedSubject;
                                  final Color c =
                                      BoardPaperCatalog.colorForSubject(sub);
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: SpringTapScale(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _selectedSubject = sub);
                                      },
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: sel
                                              ? LinearGradient(
                                                  colors: [
                                                    c,
                                                    Color.lerp(
                                                          c,
                                                          AppStatusColors
                                                              .violet,
                                                          0.45,
                                                        ) ??
                                                        c,
                                                  ],
                                                )
                                              : null,
                                          color: sel
                                              ? null
                                              : (isDark
                                                  ? Colors.white.withAlpha(14)
                                                  : Colors.white
                                                      .withAlpha(220)),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: sel ? c : c.withAlpha(65),
                                            width: sel ? 1.6 : 1,
                                          ),
                                          boxShadow: sel
                                              ? [
                                                  BoxShadow(
                                                    color: c.withAlpha(85),
                                                    blurRadius: 12,
                                                    offset: const Offset(0, 4),
                                                  ),
                                                ]
                                              : null,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              BoardPaperCatalog.iconForSubject(
                                                  sub),
                                              size: 16,
                                              color: sel ? Colors.white : c,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              sub,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: sel
                                                    ? FontWeight.w800
                                                    : FontWeight.w700,
                                                color: sel
                                                    ? Colors.white
                                                    : (isDark
                                                        ? Colors.white70
                                                        : const Color(
                                                            0xFF1E293B)),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // 3. THREE-SECTION WORKSPACE SWITCHER
                          StaggeredEntrance(
                            delayMs: 90,
                            child: _buildSectionSwitcher(
                              palette: palette,
                              accent: subColor,
                              isDark: isDark,
                              pyqCount: pyqList.length,
                              sqpCount: sqpList.length,
                              hyCount: hyQuestions.length,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 4. TAB CONTENT
                          if (_tabIndex == 0) ...[
                            _buildOfficialPortalCard(
                              palette: palette,
                              accent: subColor,
                              isDark: isDark,
                              portal: portal,
                            ),
                            const SizedBox(height: 14),
                            _buildPapersGrid(
                              papers: pyqList,
                              palette: palette,
                              accent: subColor,
                              isDark: isDark,
                              isWide: isWide,
                            ),
                          ] else if (_tabIndex == 1) ...[
                            _buildBlueprintCard(
                              palette: palette,
                              accent: subColor,
                              isDark: isDark,
                              blueprint: blueprint,
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Official-Pattern Sample Papers (${sqpList.length})',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                SpringTapScale(
                                  child: FilledButton.tonalIcon(
                                    onPressed: _showAddCustomPaperDialog,
                                    icon:
                                        const Icon(Icons.add_rounded, size: 18),
                                    label: const Text('Add Pre-Board'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildPapersGrid(
                              papers: sqpList,
                              palette: palette,
                              accent: subColor,
                              isDark: isDark,
                              isWide: isWide,
                            ),
                          ] else ...[
                            _buildHighYieldBankSection(
                              palette: palette,
                              accent: subColor,
                              isDark: isDark,
                              questions: hyQuestions,
                            ),
                          ],
                          const SizedBox(height: 28),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildVaultHero({
    required Color primary,
    required Color subColor,
    required Color secondary,
    required BoardOfficialPortal portal,
    required int subjectSolved,
    required int subjectTotal,
    required double subjectRatio,
    required bool isWide,
  }) {
    final Color mid =
        Color.lerp(subColor, AppStatusColors.violet, 0.5) ?? subColor;
    final Color endCol =
        Color.lerp(AppStatusColors.pink, secondary, 0.45) ?? secondary;
    final int avgPct = _store.overallAveragePercentage.round();

    Widget badge(IconData icon, String text) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(38),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white.withAlpha(75)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: Colors.amberAccent),
            const SizedBox(width: 5),
            Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    final Widget orb = LiquidWaveProgress(
      progress: subjectRatio,
      color: Colors.white,
      size: 92,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedCounterText(
            value: subjectSolved,
            formatter: (v) => '${v.round()}/$subjectTotal',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: subjectRatio > 0.55 ? subColor : Colors.white,
            ),
          ),
          Text(
            'Solved',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: subjectRatio > 0.55
                  ? subColor
                  : Colors.white.withAlpha(225),
            ),
          ),
        ],
      ),
    );

    final Widget info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            badge(Icons.school_rounded,
                '${_store.selectedBoard} • ${_store.selectedClass}'),
            badge(Icons.history_rounded, '10-Yr Archive (2016–2025)'),
            if (_store.totalSolvedPapersCount > 0)
              badge(Icons.trending_up_rounded, 'Avg Score: $avgPct%'),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '$_selectedSubject — PYQs & Sample Papers',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Solve past 10 years & latest pattern papers on copy-pen using the built-in 3-Hour Exam Simulator, track marks, and audit mistakes.',
          style: TextStyle(
            color: Colors.white.withAlpha(232),
            fontSize: 12.8,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SpringTapScale(
              child: ElevatedButton.icon(
                onPressed: _showBoardAndClassSelector,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: subColor,
                  elevation: 4,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.tune_rounded, size: 17),
                label: const Text(
                  'Change Board / Class',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            SpringTapScale(
              child: OutlinedButton.icon(
                onPressed: () => _copyOfficialPortal(_store.selectedBoard),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withAlpha(28),
                  side: BorderSide(color: Colors.white.withAlpha(155)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text(
                  'Copy Official PDF Portal',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ],
    );

    return NeonCometBorder(
      primaryColor: Colors.white.withAlpha(215),
      secondaryColor: Colors.amberAccent,
      borderRadius: 26,
      strokeWidth: 2.2,
      child: ShimmerSweep(
        borderRadius: BorderRadius.circular(26),
        duration: const Duration(milliseconds: 4500),
        child: Container(
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [subColor, mid, endCol],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: subColor.withAlpha(88),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                top: -45,
                right: -30,
                child: Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withAlpha(24),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: isWide
                    ? Row(
                        children: [
                          Expanded(child: info),
                          const SizedBox(width: 22),
                          GentleFloat(distance: 4.0, child: orb),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              GentleFloat(distance: 3.5, child: orb),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    badge(
                                      Icons.school_rounded,
                                      '${_store.selectedBoard} • ${_store.selectedClass}',
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _selectedSubject,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 21,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      'Past 10 Years + Sample Sets',
                                      style: TextStyle(
                                        color: Colors.white.withAlpha(220),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ElevatedButton.icon(
                                onPressed: _showBoardAndClassSelector,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: subColor,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                                icon: const Icon(Icons.tune_rounded, size: 16),
                                label: const Text(
                                  'Board / Class',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _copyOfficialPortal(_store.selectedBoard),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor: Colors.white.withAlpha(26),
                                  side: BorderSide(
                                      color: Colors.white.withAlpha(140)),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                                icon: const Icon(Icons.copy_rounded, size: 15),
                                label: const Text('Official PDFs'),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionSwitcher({
    required AppPalette palette,
    required Color accent,
    required bool isDark,
    required int pyqCount,
    required int sqpCount,
    required int hyCount,
  }) {
    Widget tab(int idx, String label, IconData icon) {
      final bool sel = _tabIndex == idx;
      return Expanded(
        child: SpringTapScale(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _tabIndex = idx);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(
              gradient: sel
                  ? LinearGradient(
                      colors: [
                        accent,
                        Color.lerp(accent, AppStatusColors.violet, 0.45) ??
                            accent,
                      ],
                    )
                  : null,
              borderRadius: BorderRadius.circular(12),
              boxShadow: sel
                  ? [
                      BoxShadow(
                        color: accent.withAlpha(80),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: sel
                      ? Colors.white
                      : (isDark ? Colors.white70 : const Color(0xFF475569)),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: sel ? FontWeight.w800 : FontWeight.w700,
                      color: sel
                          ? Colors.white
                          : (isDark
                              ? Colors.white70
                              : const Color(0xFF334155)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color:
            isDark ? Colors.white.withAlpha(14) : Colors.white.withAlpha(220),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withAlpha(60)),
      ),
      child: Row(
        children: [
          tab(0, '10-Yr PYQs ($pyqCount)', Icons.history_rounded),
          const SizedBox(width: 4),
          tab(1, 'Sample ($sqpCount)', Icons.description_rounded),
          const SizedBox(width: 4),
          tab(2, 'Key PYQs ($hyCount)', Icons.auto_awesome_rounded),
        ],
      ),
    );
  }

  Widget _buildOfficialPortalCard({
    required AppPalette palette,
    required Color accent,
    required bool isDark,
    required BoardOfficialPortal portal,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [accent.withAlpha(38), const Color(0xD9121A34)]
              : [Colors.white.withAlpha(240), accent.withAlpha(22)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withAlpha(72)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [accent, AppStatusColors.info]),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.public_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  portal.portalLabel,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  portal.tip,
                  style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SpringTapScale(
            child: FilledButton.tonalIcon(
              onPressed: () => _copyOfficialPortal(_store.selectedBoard),
              icon: const Icon(Icons.copy_rounded, size: 15),
              label: const Text('Copy URL'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPapersGrid({
    required List<BoardPaperEntry> papers,
    required AppPalette palette,
    required Color accent,
    required bool isDark,
    required bool isWide,
  }) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isWide ? 2 : 1,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 204,
      ),
      itemCount: papers.length,
      itemBuilder: (context, idx) {
        final BoardPaperEntry paper = papers[idx];
        return _buildPaperCard(
          paper: paper,
          palette: palette,
          accent: accent,
          isDark: isDark,
        );
      },
    );
  }

  Widget _buildPaperCard({
    required BoardPaperEntry paper,
    required AppPalette palette,
    required Color accent,
    required bool isDark,
  }) {
    final bool solved = paper.status == PaperStatus.solved;
    final bool inProg = paper.status == PaperStatus.inProgress;
    final Color statusColor = solved
        ? AppStatusColors.success
        : (inProg ? AppStatusColors.warning : accent);
    final double? pct = paper.percentage;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [statusColor.withAlpha(36), const Color(0xD9121A34)]
              : [Colors.white.withAlpha(244), statusColor.withAlpha(18)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: solved
              ? AppStatusColors.success.withAlpha(110)
              : accent.withAlpha(65),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: statusColor.withAlpha(isDark ? 26 : 18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      statusColor,
                      Color.lerp(statusColor, AppStatusColors.violet, 0.4) ??
                          statusColor,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  paper.category == PaperCategory.pyq
                      ? '${paper.year}'
                      : (paper.isCustom ? 'MOCK' : 'SQP'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      paper.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      paper.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: paper.isBookmarked ? 'Unbookmark' : 'Bookmark Paper',
                onPressed: () => _store.togglePaperBookmark(paper),
                icon: Icon(
                  paper.isBookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: paper.isBookmarked
                      ? AppStatusColors.warning
                      : palette.textSecondary,
                  size: 20,
                ),
              ),
              if (paper.isCustom)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Delete Paper',
                  onPressed: () => _store.deleteCustomPaper(paper.id),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppStatusColors.danger,
                    size: 19,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _miniTag('${paper.maxMarks} Marks', accent),
              _miniTag('${paper.durationMinutes ~/ 60}h Paper',
                  AppStatusColors.info),
              if (solved && paper.marksObtained != null)
                _miniTag(
                  'Score: ${paper.marksObtained}/${paper.maxMarks} (${pct?.round() ?? 0}%)',
                  AppStatusColors.success,
                )
              else
                _miniTag(
                  solved
                      ? 'Solved'
                      : (inProg ? 'In Progress' : 'Not Solved'),
                  statusColor,
                ),
              if (paper.sillyMistakes > 0 || paper.conceptualGaps > 0)
                _miniTag(
                  '${paper.sillyMistakes} silly • ${paper.conceptualGaps} gaps',
                  AppStatusColors.warning,
                ),
            ],
          ),
          if (paper.weakChaptersNote.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Note: ${paper.weakChaptersNote}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
          ],
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: SpringTapScale(
                  onTap: () => _launchExamSimulator(paper),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accent,
                          Color.lerp(accent, AppStatusColors.violet, 0.45) ??
                              accent,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.timer_rounded,
                            color: Colors.white, size: 16),
                        SizedBox(width: 5),
                        Text(
                          '3h Exam Mode',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SpringTapScale(
                onTap: () => _showLogScoreDialog(paper),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 9,
                    horizontal: 12,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(26),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor.withAlpha(80)),
                  ),
                  child: Text(
                    solved ? 'Edit Score' : 'Log Score',
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                visualDensity: VisualDensity.compact,
                tooltip: paper.customPdfUrl.isNotEmpty
                    ? 'Copy Saved PDF Link'
                    : 'Copy Official Board Portal URL',
                onPressed: () => _copyOfficialPortal(
                  paper.board,
                  customUrl: paper.customPdfUrl,
                ),
                icon: Icon(
                  paper.customPdfUrl.isNotEmpty
                      ? Icons.link_rounded
                      : Icons.download_rounded,
                  size: 17,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBlueprintCard({
    required AppPalette palette,
    required Color accent,
    required bool isDark,
    required BoardPaperBlueprint blueprint,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [accent.withAlpha(36), const Color(0xD9121A34)]
              : [Colors.white.withAlpha(242), accent.withAlpha(20)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withAlpha(70)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.architecture_rounded, color: accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${_store.selectedBoard} $_selectedSubject Official Pattern (${blueprint.maxMarks}M • 3h + ${blueprint.readingMinutes}m Read)',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...blueprint.sections.map((sec) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 74,
                    child: Text(
                      sec.sectionName,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: accent,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${sec.questionType} (${sec.questionCount} × ${sec.marksEach}M)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${sec.totalMarks}M • ~${sec.suggestedMinutes}m',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildHighYieldBankSection({
    required AppPalette palette,
    required Color accent,
    required bool isDark,
    required List<HighYieldBoardQuestion> questions,
  }) {
    Widget chip(int val, String label) {
      final bool sel = _marksFilter == val;
      return SpringTapScale(
        onTap: () => setState(() => _marksFilter = val),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            gradient: sel
                ? LinearGradient(colors: [accent, AppStatusColors.violet])
                : null,
            color: sel
                ? null
                : (isDark
                    ? Colors.white.withAlpha(14)
                    : Colors.white.withAlpha(220)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? accent : accent.withAlpha(55)),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: sel ? FontWeight.w800 : FontWeight.w700,
              color: sel
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF1E293B)),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            chip(0, 'All Marks'),
            chip(2, '1–2 Marks'),
            chip(3, '3 Marks'),
            chip(5, '4–5 Marks Long'),
          ],
        ),
        const SizedBox(height: 14),
        ...questions.map((q) {
          final bool revealed = _revealedQuestionIds.contains(q.id);
          final bool practiced = _store.isQuestionPracticed(q.id);

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: practiced
                    ? AppStatusColors.success.withAlpha(110)
                    : accent.withAlpha(65),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _miniTag('${q.marks} Marks', accent),
                    const SizedBox(width: 6),
                    _miniTag(q.frequencyTag, AppStatusColors.warning),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        q.chapter,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip:
                          practiced ? 'Practiced' : 'Mark Practiced on Copy',
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        _store.toggleQuestionPracticed(q.id);
                      },
                      icon: Icon(
                        practiced
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: practiced
                            ? AppStatusColors.success
                            : palette.textSecondary,
                        size: 22,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  q.question,
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.42,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                if (revealed) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppStatusColors.success.withAlpha(22),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppStatusColors.success.withAlpha(80),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Official Marking-Scheme Key Points',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: AppStatusColors.success,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          q.markingSchemePoints,
                          style: const TextStyle(
                            fontSize: 12.8,
                            height: 1.45,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _revealedQuestionIds.remove(q.id)),
                    icon: const Icon(Icons.visibility_off_rounded, size: 16),
                    label: const Text('Hide Marking Scheme'),
                  ),
                ] else
                  SpringTapScale(
                    child: FilledButton.tonalIcon(
                      onPressed: () =>
                          setState(() => _revealedQuestionIds.add(q.id)),
                      icon: const Icon(Icons.visibility_rounded, size: 17),
                      label: const Text('Reveal Marking Scheme Key Points'),
                    ),
                  ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _miniTag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withAlpha(55)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.8,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

// =============================================================================
// REAL 3-HOUR BOARD EXAM HALL SIMULATOR (COPY-PEN MODE!)
// =============================================================================

class _BoardExamSimulatorPage extends StatefulWidget {
  final AppSettingsController settings;
  final BoardPaperEntry paper;
  final BoardPaperBlueprint blueprint;
  final Color accentColor;

  const _BoardExamSimulatorPage({
    required this.settings,
    required this.paper,
    required this.blueprint,
    required this.accentColor,
  });

  @override
  State<_BoardExamSimulatorPage> createState() =>
      _BoardExamSimulatorPageState();
}

class _BoardExamSimulatorPageState extends State<_BoardExamSimulatorPage> {
  Timer? _timer;
  bool _isReadingPhase = true;
  bool _isPaused = false;
  late int _remainingSeconds;
  int _writingElapsedSeconds = 0;
  final Set<int> _completedSectionIndices = {};

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.blueprint.readingMinutes * 60;
    _startClock();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startClock() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _isPaused) return;
      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
          if (!_isReadingPhase) {
            _writingElapsedSeconds++;
            if (_remainingSeconds == 15 * 60) {
              HapticFeedback.heavyImpact();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    '⏰ Final 15 Minutes Left! Start revising & checking skipped parts.',
                  ),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
        } else {
          if (_isReadingPhase) {
            _beginWritingPhase();
          } else {
            _timer?.cancel();
            HapticFeedback.heavyImpact();
            _finishPaper();
          }
        }
      });
    });
  }

  void _beginWritingPhase() {
    HapticFeedback.mediumImpact();
    setState(() {
      _isReadingPhase = false;
      _remainingSeconds = widget.paper.durationMinutes * 60;
    });
  }

  void _finishPaper() {
    _timer?.cancel();
    final int mins = max(1, (_writingElapsedSeconds / 60).ceil());
    Navigator.of(context).pop(mins);
  }

  String _formatClock(int totalSec) {
    final int safe = max(0, totalSec);
    final int h = safe ~/ 3600;
    final int m = (safe % 3600) ~/ 60;
    final int s = safe % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final AppSettingsController s = widget.settings;
    final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
    final bool isDark = s.isDarkOrAmoled;
    final bool isAmoled = s.themeModeIndex == 2;
    final Color activeColor =
        _isReadingPhase ? AppStatusColors.warning : widget.accentColor;

    final int totalSec = _isReadingPhase
        ? max(1, widget.blueprint.readingMinutes * 60)
        : max(1, widget.paper.durationMinutes * 60);
    final double progress =
        (1.0 - (_remainingSeconds / totalSec)).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.paper.title,
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
        ),
        actions: [
          TextButton(
            onPressed: _finishPaper,
            child: const Text(
              'Finish & Log',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: AmbientAuraBackdrop(
        primary: activeColor,
        secondary: s.secondaryColor,
        isDark: isDark,
        isAmoled: isAmoled,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: activeColor.withAlpha(28),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: activeColor.withAlpha(90)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _isReadingPhase
                              ? Icons.menu_book_rounded
                              : Icons.edit_note_rounded,
                          color: activeColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _isReadingPhase
                                ? 'Phase 1: 15-Min Question Paper Reading Time — Plan your section order!'
                                : 'Phase 2: Official Writing Time (${widget.paper.maxMarks} Marks) — Solve on copy-pen!',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (_isReadingPhase)
                          FilledButton.tonal(
                            onPressed: _beginWritingPhase,
                            child: const Text('Start Writing'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  BreathingFocusRing(
                    progress: progress,
                    color: activeColor,
                    size: 274,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _isReadingPhase ? 'READING TIME' : 'EXAM HALL TIMER',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w800,
                            color: activeColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _formatClock(_remainingSeconds),
                          style: const TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.w900,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isPaused ? 'PAUSED' : 'Stay in exam conditions',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _isPaused
                                ? AppStatusColors.warning
                                : palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SpringTapScale(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              setState(() => _isPaused = !_isPaused),
                          icon: Icon(
                            _isPaused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                          ),
                          label: Text(_isPaused ? 'Resume' : 'Pause'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SpringTapScale(
                        child: FilledButton.icon(
                          onPressed: _finishPaper,
                          icon: const Icon(Icons.assignment_turned_in_rounded,
                              size: 18),
                          label: const Text('Submit & Log Marks'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Section-by-Section Pacing Checklist
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Live Section Pacing Checklist',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tick each section as you complete it on your answer sheet.',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...List.generate(widget.blueprint.sections.length, (i) {
                          final PaperSectionSpec sec =
                              widget.blueprint.sections[i];
                          final bool done =
                              _completedSectionIndices.contains(i);
                          return CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            value: done,
                            onChanged: (v) {
                              HapticFeedback.selectionClick();
                              setState(() {
                                if (v == true) {
                                  _completedSectionIndices.add(i);
                                } else {
                                  _completedSectionIndices.remove(i);
                                }
                              });
                            },
                            title: Text(
                              '${sec.sectionName}: ${sec.questionType}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                decoration:
                                    done ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            subtitle: Text(
                              '${sec.questionCount} Qs × ${sec.marksEach}M = ${sec.totalMarks} Marks • Target ~${sec.suggestedMinutes} min',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          );
                        }),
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
