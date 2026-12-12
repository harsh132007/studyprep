import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';
import '../models/assessment_models.dart';
import '../models/syllabus_models.dart';
import '../services/focus_guard_service.dart';
import '../theme/app_theme.dart';
import '../widgets/study_animations.dart';
import 'board_papers_screen.dart';
import 'flashcards_screen.dart';

class SyllabusScreen extends StatefulWidget {
  final AppSettingsController settings;
  final SyllabusController syllabus;
  final VoidCallback? onStartStudyMode;
  final void Function(StudyFocusTarget target)? onStartStudyWithTarget;

  const SyllabusScreen({
    super.key,
    required this.settings,
    required this.syllabus,
    this.onStartStudyMode,
    this.onStartStudyWithTarget,
  });

  @override
  State<SyllabusScreen> createState() => _SyllabusScreenState();
}

class _SyllabusScreenState extends State<SyllabusScreen> {
  final CelebrationController _celebration = CelebrationController();

  String? _selectedSubjectId;
  String _searchQuery = '';
  String _activeFilter = 'all';
  String _sortMode = 'default';
  int _workspaceTab = 0; // 0 = Syllabus Tree, 1 = Day-by-Day Roadmap
  final Set<String> _expandedTopicIds = {};
  final Set<String> _collapsedChapterIds = {};

  static const List<String> _aiLevels = [
    'CBSE Class 12 / Boards',
    'ICSE / State Board',
    'JEE / NEET',
    'B.Tech / University',
    'UPSC / Govt Exam',
  ];

  static const List<int> _quickDays = [15, 30, 45, 60, 90, 120, 180];

  static const List<Map<String, String>> _topicFilters = [
    {'id': 'all', 'label': 'All'},
    {'id': 'notStarted', 'label': 'Pending'},
    {'id': 'inProgress', 'label': 'In Progress'},
    {'id': 'completed', 'label': 'Completed'},
    {'id': 'highWeight', 'label': 'High Weight'},
    {'id': 'weak', 'label': 'Weak'},
    {'id': 'needsRevision', 'label': 'Revise'},
    {'id': 'hard', 'label': 'Hard'},
  ];

  @override
  void dispose() {
    _celebration.dispose();
    super.dispose();
  }

  void _launchTopicInStudyMode({
    required SubjectItem subject,
    required ChapterItem chapter,
    required TopicItem topic,
  }) {
    HapticFeedback.selectionClick();
    final target = StudyFocusTarget(
      subject: subject.name,
      chapter: chapter.title,
      topic: topic.title,
      durationMinutes: topic.estimatedMinutes.clamp(1, 240),
      subjectId: subject.id,
      chapterId: chapter.id,
      topicId: topic.id,
    );
    if (widget.onStartStudyWithTarget != null) {
      widget.onStartStudyWithTarget!(target);
    } else if (widget.onStartStudyMode != null) {
      widget.onStartStudyMode!();
    }
  }

  String _formatMinutes(int totalMinutes) {
    if (totalMinutes <= 0) return '0m';
    final int h = totalMinutes ~/ 60;
    final int m = totalMinutes % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  String _formatShortDate(DateTime d) {
    const List<String> months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${d.day} ${months[d.month - 1]}';
  }

  String _statusLabel(TopicStatus status) {
    switch (status) {
      case TopicStatus.notStarted:
        return 'Not Started';
      case TopicStatus.inProgress:
        return 'In Progress';
      case TopicStatus.completed:
        return 'Completed';
    }
  }

  Color _statusColor(TopicStatus status) {
    switch (status) {
      case TopicStatus.notStarted:
        return const Color(0xFF64748B);
      case TopicStatus.inProgress:
        return AppStatusColors.warning;
      case TopicStatus.completed:
        return AppStatusColors.success;
    }
  }

  String _difficultyLabel(DifficultyLevel diff) {
    switch (diff) {
      case DifficultyLevel.easy:
        return 'Easy';
      case DifficultyLevel.medium:
        return 'Medium';
      case DifficultyLevel.hard:
        return 'Hard';
    }
  }

  Color _difficultyColor(DifficultyLevel diff) {
    switch (diff) {
      case DifficultyLevel.easy:
        return AppStatusColors.success;
      case DifficultyLevel.medium:
        return AppStatusColors.info;
      case DifficultyLevel.hard:
        return AppStatusColors.danger;
    }
  }

  String _priorityLabel(PriorityLevel p) {
    switch (p) {
      case PriorityLevel.low:
        return 'Low';
      case PriorityLevel.medium:
        return 'Med';
      case PriorityLevel.high:
        return 'High';
    }
  }

  Color _priorityColor(PriorityLevel p) {
    switch (p) {
      case PriorityLevel.low:
        return const Color(0xFF64748B);
      case PriorityLevel.medium:
        return AppStatusColors.info;
      case PriorityLevel.high:
        return AppStatusColors.danger;
    }
  }

  bool _matchesTopicFilter(TopicItem topic) {
    if (_searchQuery.trim().isNotEmpty) {
      final String q = _searchQuery.trim().toLowerCase();
      final bool titleMatch = topic.title.toLowerCase().contains(q);
      final bool noteMatch = topic.notes.toLowerCase().contains(q);
      final bool subMatch = topic.subtopics
          .any((sub) => sub.title.toLowerCase().contains(q));
      if (!titleMatch && !noteMatch && !subMatch) return false;
    }

    switch (_activeFilter) {
      case 'notStarted':
        return topic.status == TopicStatus.notStarted;
      case 'inProgress':
        return topic.status == TopicStatus.inProgress;
      case 'completed':
        return topic.status == TopicStatus.completed;
      case 'weak':
        return topic.isWeak;
      case 'hard':
        return topic.difficulty == DifficultyLevel.hard;
      case 'highWeight':
        return topic.weightage == PriorityLevel.high;
      case 'needsRevision':
        return topic.needsRevision;
      default:
        return true;
    }
  }

  List<ChapterItem> _sortedChapters(List<ChapterItem> raw) {
    final List<ChapterItem> copy = List<ChapterItem>.from(raw);
    switch (_sortMode) {
      case 'weightage':
        copy.sort((a, b) => b.weightage.index.compareTo(a.weightage.index));
        break;
      case 'shortest':
        copy.sort((a, b) => a.remainingMinutes.compareTo(b.remainingMinutes));
        break;
      case 'weakFirst':
        copy.sort((a, b) => b.weakTopicsCount.compareTo(a.weakTopicsCount));
        break;
      case 'pendingFirst':
        copy.sort((a, b) => a.progress.compareTo(b.progress));
        break;
    }
    return copy;
  }

  // ---- UNIFIED FLAGSHIP GLASS & PILL HELPERS ----

  BoxDecoration _glassPanel({
    required AppPalette palette,
    required Color accent,
    required bool isDark,
    double radius = 22,
  }) {
    return BoxDecoration(
      gradient: LinearGradient(
        colors: isDark
            ? [
                accent.withAlpha(32),
                const Color(0xD9121A34),
              ]
            : [
                Colors.white.withAlpha(232),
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

  Widget _gradientIconBadge(IconData icon, Color start, Color end,
      {double size = 40}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [start, end],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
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

  Widget _filterPill({
    required String label,
    required bool selected,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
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
                  : Colors.white.withAlpha(216)),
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
            if (selected) ...[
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

  // ==========================================================================
  // MARKET-READY 4-IN-1 SYLLABUS MAKER WIZARD (BOARD / COMPETITIVE / PASTE / AI)
  // ==========================================================================

  Future<void> _showProSyllabusWizard({int initialMode = 0}) async {
    final AssessmentStore store = AssessmentStore.instance;
    await store.ensureLoaded();
    if (!mounted) return;

    int mode = initialMode;

    String selectedBoard = SyllabusCurriculumBank.schoolBoards.first;
    String selectedClass = 'Class 12';
    final Set<String> selectedBoardSubjects = {
      'Physics',
      'Chemistry',
      'Mathematics',
    };

    String selectedExam = SyllabusCurriculumBank.competitiveExams.first;
    final Set<String> selectedCompSubjects = {
      'Physics',
      'Chemistry',
      'Mathematics',
    };

    int targetDays = 60;
    double dailyHours = 3.5;
    bool replaceExisting = widget.syllabus.subjects.isEmpty;

    final TextEditingController customSubCtrl = TextEditingController();
    final TextEditingController bulkTextCtrl = TextEditingController();
    final TextEditingController aiSubCtrl = TextEditingController();
    final TextEditingController aiOutlineCtrl = TextEditingController();
    String aiLevel = _aiLevels.first;
    bool building = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      barrierDismissible: !building,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final AppPalette palette =
              AppPalette.forMode(widget.settings.themeModeIndex);
          final Color primary = widget.settings.accentColor;

          final List<String> boardSubOptions =
              SyllabusCurriculumBank.subjectsForSchoolClass(selectedClass);
          final List<String> compSubOptions =
              SyllabusCurriculumBank.subjectsForCompetitiveExam(selectedExam);

          final int covDays = targetDays <= 6
              ? targetDays
              : (targetDays < 14
                  ? max(1, (targetDays * 0.8).round())
                  : (targetDays * 0.78)
                      .round()
                      .clamp(1, max(1, targetDays - 3)));
          final int revDays = targetDays <= 6
              ? 0
              : (targetDays < 14
                  ? max(0, targetDays - covDays)
                  : (targetDays * 0.14)
                      .round()
                      .clamp(1, max(1, targetDays - covDays - 1)));
          final int mockDays = max(0, targetDays - covDays - revDays);

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 18,
            ),
            titlePadding: const EdgeInsets.fromLTRB(20, 18, 16, 8),
            contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primary, AppStatusColors.pink],
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pro Syllabus & Plan Maker',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Boards • Competitive • Bulk Paste • AI Builder',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 560,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _wizardModePill(
                            label: 'School Board',
                            icon: Icons.school_rounded,
                            selected: mode == 0,
                            color: primary,
                            onTap: building
                                ? null
                                : () => setDialogState(() {
                                      mode = 0;
                                      errorMsg = null;
                                    }),
                          ),
                          const SizedBox(width: 8),
                          _wizardModePill(
                            label: 'Competitive Exam',
                            icon: Icons.emoji_events_rounded,
                            selected: mode == 1,
                            color: AppStatusColors.warning,
                            onTap: building
                                ? null
                                : () => setDialogState(() {
                                      mode = 1;
                                      errorMsg = null;
                                    }),
                          ),
                          const SizedBox(width: 8),
                          _wizardModePill(
                            label: 'Bulk Paste',
                            icon: Icons.content_paste_rounded,
                            selected: mode == 2,
                            color: AppStatusColors.success,
                            onTap: building
                                ? null
                                : () => setDialogState(() {
                                      mode = 2;
                                      errorMsg = null;
                                    }),
                          ),
                          const SizedBox(width: 8),
                          _wizardModePill(
                            label: 'Live AI / Web',
                            icon: Icons.public_rounded,
                            selected: mode == 3,
                            color: AppStatusColors.violet,
                            onTap: building
                                ? null
                                : () => setDialogState(() {
                                      mode = 3;
                                      errorMsg = null;
                                    }),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (mode == 0) ...[
                      const Text(
                        '1. Select Education Board',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: SyllabusCurriculumBank.schoolBoards.map((b) {
                          return ChoiceChip(
                            label: Text(b),
                            selected: selectedBoard == b,
                            onSelected: building
                                ? null
                                : (_) =>
                                    setDialogState(() => selectedBoard = b),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        '2. Select Class',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: SyllabusCurriculumBank.schoolClasses.map((c) {
                          return ChoiceChip(
                            label: Text(c),
                            selected: selectedClass == c,
                            onSelected: building
                                ? null
                                : (_) {
                                    setDialogState(() {
                                      selectedClass = c;
                                      final List<String> avail =
                                          SyllabusCurriculumBank
                                              .subjectsForSchoolClass(c);
                                      selectedBoardSubjects
                                        ..clear()
                                        ..addAll(avail.take(3));
                                    });
                                  },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        '3. Select Subjects (Multi-select)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: boardSubOptions.map((sub) {
                          final bool sel = selectedBoardSubjects.contains(sub);
                          return FilterChip(
                            label: Text(sub),
                            selected: sel,
                            onSelected: building
                                ? null
                                : (val) {
                                    setDialogState(() {
                                      if (val) {
                                        selectedBoardSubjects.add(sub);
                                      } else {
                                        selectedBoardSubjects.remove(sub);
                                      }
                                    });
                                  },
                          );
                        }).toList(),
                      ),
                    ],

                    if (mode == 1) ...[
                      const Text(
                        '1. Select Competitive Exam',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children:
                            SyllabusCurriculumBank.competitiveExams.map((ex) {
                          return ChoiceChip(
                            label: Text(ex),
                            selected: selectedExam == ex,
                            onSelected: building
                                ? null
                                : (_) {
                                    setDialogState(() {
                                      selectedExam = ex;
                                      final List<String> avail =
                                          SyllabusCurriculumBank
                                              .subjectsForCompetitiveExam(ex);
                                      selectedCompSubjects
                                        ..clear()
                                        ..addAll(avail);
                                    });
                                  },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        '2. Select Subjects / Papers to Include',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: compSubOptions.map((sub) {
                          final bool sel = selectedCompSubjects.contains(sub);
                          return FilterChip(
                            label: Text(sub),
                            selected: sel,
                            onSelected: building
                                ? null
                                : (val) {
                                    setDialogState(() {
                                      if (val) {
                                        selectedCompSubjects.add(sub);
                                      } else {
                                        selectedCompSubjects.remove(sub);
                                      }
                                    });
                                  },
                          );
                        }).toList(),
                      ),
                    ],

                    if (mode == 2) ...[
                      TextField(
                        controller: customSubCtrl,
                        enabled: !building,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Subject Name *',
                          hintText: 'e.g., Organic Chemistry, Physics',
                          prefixIcon: Icon(Icons.menu_book_rounded),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: bulkTextCtrl,
                        enabled: !building,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'Paste Syllabus / Chapters *',
                          hintText:
                              'Format 1:\nElectrostatics: Coulomb Law, Gauss Law, Dipoles\nCurrent Electricity: Ohm Law, Kirchhoff\n\nFormat 2 (1 chapter per line):\n1. Solutions\n2. Electrochemistry',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],

                    if (mode == 3) ...[
                      TextField(
                        controller: aiSubCtrl,
                        enabled: !building,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Any Subject / University Course *',
                          hintText: 'e.g., Thermodynamics, Python, Anatomy',
                          prefixIcon: Icon(Icons.public_rounded),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _aiLevels.map((lvl) {
                          return ChoiceChip(
                            label: Text(lvl),
                            selected: aiLevel == lvl,
                            onSelected: building
                                ? null
                                : (_) => setDialogState(() => aiLevel = lvl),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: aiOutlineCtrl,
                        enabled: !building,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Optional Chapter Hints / Custom Focus',
                          hintText: 'Leave blank to auto-fetch over internet',
                        ),
                      ),
                    ],

                    const Divider(height: 24),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Target Duration (Kitne din me cover karna hai?)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: primary.withAlpha(28),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '$targetDays Days',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _quickDays.map((d) {
                        return ChoiceChip(
                          label: Text('${d}d'),
                          selected: targetDays == d,
                          onSelected: building
                              ? null
                              : (_) => setDialogState(() => targetDays = d),
                        );
                      }).toList(),
                    ),
                    Slider(
                      value: targetDays.toDouble().clamp(7.0, 365.0),
                      min: 7,
                      max: 365,
                      divisions: 358,
                      label: '$targetDays days',
                      onChanged: building
                          ? null
                          : (v) => setDialogState(() => targetDays = v.round()),
                    ),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Daily Study Budget',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${dailyHours.toStringAsFixed(1)} hrs / day',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: primary,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: dailyHours.clamp(1.0, 12.0),
                      min: 1.0,
                      max: 12.0,
                      divisions: 22,
                      onChanged: building
                          ? null
                          : (v) => setDialogState(() => dailyHours = v),
                    ),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: palette.surfaceAlt,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: palette.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.route_rounded,
                                  size: 16, color: primary),
                              const SizedBox(width: 6),
                              const Text(
                                'Auto 3-Phase Study Blueprint',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _MiniStatPill(
                                label: 'Phase 1: Syllabus ($covDays d)',
                                color: primary,
                              ),
                              if (revDays > 0)
                                _MiniStatPill(
                                  label: 'Phase 2: Revision ($revDays d)',
                                  color: AppStatusColors.warning,
                                ),
                              if (mockDays > 0)
                                _MiniStatPill(
                                  label: 'Phase 3: PYQ & Mocks ($mockDays d)',
                                  color: AppStatusColors.success,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    if (widget.syllabus.subjects.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          'Replace existing syllabus with this new plan',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          'Turn OFF to add alongside your current subjects',
                          style: TextStyle(fontSize: 11),
                        ),
                        value: replaceExisting,
                        onChanged: building
                            ? null
                            : (v) => setDialogState(() => replaceExisting = v),
                      ),
                    ],

                    if (errorMsg != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppStatusColors.danger.withAlpha(28),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          errorMsg!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppStatusColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: building ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: building
                    ? null
                    : () async {
                        final int dailyMins = (dailyHours * 60).round();
                        try {
                          if (mode == 0) {
                            if (selectedBoardSubjects.isEmpty) {
                              setDialogState(() {
                                errorMsg = 'Select at least 1 subject.';
                              });
                              return;
                            }
                            final List<SubjectItem> built = [];
                            int idx = replaceExisting
                                ? 0
                                : widget.syllabus.subjects.length;
                            final int perWeight =
                                (100 / selectedBoardSubjects.length)
                                    .round()
                                    .clamp(10, 100);
                            for (final String subName in selectedBoardSubjects) {
                              built.add(
                                SyllabusCurriculumBank.buildBoardSubject(
                                  syllabus: widget.syllabus,
                                  board: selectedBoard,
                                  studentClass: selectedClass,
                                  subjectName: subName,
                                  colorIndex: idx++,
                                  examWeightPercent: perWeight,
                                ),
                              );
                            }
                            widget.syllabus.importBlueprintAndBuildPlan(
                              newSubjects: built,
                              replaceExisting: replaceExisting,
                              meta: SyllabusPlanMeta(
                                trackType: 'Board',
                                boardOrExam: selectedBoard,
                                studentClass: selectedClass,
                                targetDays: targetDays,
                                dailyMinutesBudget: dailyMins,
                                startDateMillis:
                                    DateTime.now().millisecondsSinceEpoch,
                              ),
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              setState(() {
                                _selectedSubjectId = built.first.id;
                                _workspaceTab = 1;
                              });
                              _celebration.burst();
                              _showPlanToast(
                                '$selectedBoard $selectedClass syllabus + $targetDays-day roadmap ready!',
                              );
                            }
                          } else if (mode == 1) {
                            if (selectedCompSubjects.isEmpty) {
                              setDialogState(() {
                                errorMsg = 'Select at least 1 subject/paper.';
                              });
                              return;
                            }
                            final List<SubjectItem> built = [];
                            int idx = replaceExisting
                                ? 0
                                : widget.syllabus.subjects.length;
                            final int perWeight =
                                (100 / selectedCompSubjects.length)
                                    .round()
                                    .clamp(10, 100);
                            for (final String subName in selectedCompSubjects) {
                              built.add(
                                SyllabusCurriculumBank.buildCompetitiveSubject(
                                  syllabus: widget.syllabus,
                                  exam: selectedExam,
                                  subjectName: subName,
                                  colorIndex: idx++,
                                  examWeightPercent: perWeight,
                                ),
                              );
                            }
                            widget.syllabus.importBlueprintAndBuildPlan(
                              newSubjects: built,
                              replaceExisting: replaceExisting,
                              meta: SyllabusPlanMeta(
                                trackType: 'Competitive',
                                boardOrExam: selectedExam,
                                studentClass: 'Target Aspirant',
                                targetDays: targetDays,
                                dailyMinutesBudget: dailyMins,
                                startDateMillis:
                                    DateTime.now().millisecondsSinceEpoch,
                              ),
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              setState(() {
                                _selectedSubjectId = built.first.id;
                                _workspaceTab = 1;
                              });
                              _celebration.burst();
                              _showPlanToast(
                                '$selectedExam full syllabus + $targetDays-day roadmap ready!',
                              );
                            }
                          } else if (mode == 2) {
                            final String subName = customSubCtrl.text.trim();
                            final String raw = bulkTextCtrl.text.trim();
                            if (subName.isEmpty || raw.isEmpty) {
                              setDialogState(() {
                                errorMsg =
                                    'Enter a subject name and paste at least 1 chapter line.';
                              });
                              return;
                            }
                            final SubjectItem built =
                                SyllabusCurriculumBank.buildFromBulkText(
                              syllabus: widget.syllabus,
                              subjectName: subName,
                              rawText: raw,
                              boardOrExam: widget.syllabus.planMeta.boardOrExam
                                      .isNotEmpty
                                  ? widget.syllabus.planMeta.boardOrExam
                                  : 'Custom Syllabus',
                              studentClass:
                                  widget.syllabus.planMeta.studentClass,
                              colorIndex: widget.syllabus.subjects.length,
                            );
                            widget.syllabus.importBlueprintAndBuildPlan(
                              newSubjects: [built],
                              replaceExisting: replaceExisting,
                              meta: widget.syllabus.planMeta.copyWith(
                                trackType: 'Custom',
                                boardOrExam: widget
                                        .syllabus.planMeta.boardOrExam.isNotEmpty
                                    ? widget.syllabus.planMeta.boardOrExam
                                    : 'Custom Plan',
                                targetDays: targetDays,
                                dailyMinutesBudget: dailyMins,
                                startDateMillis:
                                    DateTime.now().millisecondsSinceEpoch,
                              ),
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              setState(() {
                                _selectedSubjectId = built.id;
                              });
                              _celebration.burst();
                              _showPlanToast(
                                'Parsed "${built.name}" (${built.chapters.length} chapters) & scheduled for $targetDays days!',
                              );
                            }
                          } else {
                            final String subName = aiSubCtrl.text.trim();
                            if (subName.isEmpty) {
                              setDialogState(() {
                                errorMsg = 'Please enter a subject name.';
                              });
                              return;
                            }
                            setDialogState(() {
                              building = true;
                              errorMsg = null;
                            });
                            final SubjectItem generated =
                                await SyllabusAiBuilderService.generateSubject(
                              apiKey: store.geminiApiKey,
                              syllabus: widget.syllabus,
                              courseOrSubjectName: subName,
                              examLevel: aiLevel,
                              rawSyllabusOutline: aiOutlineCtrl.text,
                              colorIndex: widget.syllabus.subjects.length %
                                  kSubjectColors.length,
                              iconIndex: widget.syllabus.subjects.length %
                                  kSubjectIcons.length,
                              priority: PriorityLevel.high,
                              examWeightPercent: 25,
                            );
                            widget.syllabus.importBlueprintAndBuildPlan(
                              newSubjects: [generated],
                              replaceExisting: replaceExisting,
                              meta: widget.syllabus.planMeta.copyWith(
                                boardOrExam: aiLevel,
                                targetDays: targetDays,
                                dailyMinutesBudget: dailyMins,
                                startDateMillis:
                                    DateTime.now().millisecondsSinceEpoch,
                              ),
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              setState(() {
                                _selectedSubjectId = generated.id;
                              });
                              _celebration.burst();
                              _showPlanToast(
                                'Built "${generated.name}" (${generated.chapters.length} chapters) & added to your $targetDays-day plan!',
                              );
                            }
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            setDialogState(() {
                              building = false;
                              errorMsg =
                                  e.toString().replaceAll('Exception: ', '');
                            });
                          }
                        }
                      },
                icon: building
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.bolt_rounded, size: 18),
                label: Text(
                  building ? 'Building...' : 'Build Syllabus & Plan',
                ),
              ),
            ],
          );
        },
      ),
    );

    customSubCtrl.dispose();
    bulkTextCtrl.dispose();
    aiSubCtrl.dispose();
    aiOutlineCtrl.dispose();
  }

  Future<void> _showRecalculateDurationDialog() async {
    int days = widget.syllabus.planMeta.targetDays.clamp(7, 365);
    double dailyHrs =
        (widget.syllabus.planMeta.dailyMinutesBudget / 60.0).clamp(1.0, 12.0);
    bool onlyPending = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final Color primary = widget.settings.accentColor;
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.route_rounded),
                SizedBox(width: 8),
                Expanded(child: Text('Adjust Target Duration')),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Complete remaining syllabus in:',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        '$days Days',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: primary,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: days.toDouble().clamp(7.0, 365.0),
                    min: 7,
                    max: 365,
                    divisions: 358,
                    onChanged: (v) => setDialogState(() => days = v.round()),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _quickDays.map((d) {
                      return ChoiceChip(
                        label: Text('${d}d'),
                        selected: days == d,
                        onSelected: (_) => setDialogState(() => days = d),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Daily Study Budget:',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        '${dailyHrs.toStringAsFixed(1)} hrs/day',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: primary,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: dailyHrs.clamp(1.0, 12.0),
                    min: 1.0,
                    max: 12.0,
                    divisions: 22,
                    onChanged: (v) => setDialogState(() => dailyHrs = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text(
                      'Schedule only incomplete topics',
                      style: TextStyle(fontSize: 13),
                    ),
                    value: onlyPending,
                    onChanged: (v) => setDialogState(() => onlyPending = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: () {
                  widget.syllabus.recalculateDurationPlan(
                    targetDays: days,
                    dailyMinutesBudget: (dailyHrs * 60).round(),
                    onlyPending: onlyPending,
                  );
                  Navigator.pop(ctx);
                  _showPlanToast('Roadmap updated for $days days!');
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Update Plan'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showPlanToast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _wizardModePill({
    required String label,
    required IconData icon,
    required bool selected,
    required Color color,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color.withAlpha(36) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : Colors.grey.withAlpha(80),
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: selected ? color : null),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.2,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? color : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // STANDARD CRUD DIALOGS
  // ==========================================================================

  Future<void> _showSubjectDialog({SubjectItem? existing}) async {
    final SyllabusLabels labels = widget.syllabus.labels;
    String name = existing?.name ?? '';
    int colorIndex = existing?.colorIndex ??
        (widget.syllabus.subjects.length % kSubjectColors.length);
    int iconIndex = existing?.iconIndex ?? 0;
    PriorityLevel priority = existing?.priority ?? PriorityLevel.medium;
    int examWeight = existing?.examWeightPercent ?? 25;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(
              existing == null
                  ? 'Add ${labels.subjectLabel}'
                  : 'Edit ${labels.subjectLabel}',
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      initialValue: name,
                      autofocus: existing == null,
                      decoration: InputDecoration(
                        labelText: '${labels.subjectLabel} Name',
                        hintText: 'e.g., Physics, Economics, Anatomy',
                      ),
                      onChanged: (v) => name = v,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Color Theme',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: List.generate(kSubjectColors.length, (i) {
                        final bool selected = i == colorIndex;
                        return InkWell(
                          onTap: () => setDialogState(() => colorIndex = i),
                          borderRadius: BorderRadius.circular(99),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: kSubjectColors[i],
                              shape: BoxShape.circle,
                              border: selected
                                  ? Border.all(
                                      color:
                                          Theme.of(ctx).colorScheme.onSurface,
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                            child: selected
                                ? const Icon(Icons.check_rounded,
                                    color: Colors.white, size: 18)
                                : null,
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Icon',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(kSubjectIcons.length, (i) {
                        final bool selected = i == iconIndex;
                        final Color activeColor = kSubjectColors[colorIndex];
                        return InkWell(
                          onTap: () => setDialogState(() => iconIndex = i),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: selected
                                  ? activeColor.withAlpha(36)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? activeColor
                                    : Theme.of(ctx).dividerColor,
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: Icon(
                              kSubjectIcons[i],
                              size: 20,
                              color: selected ? activeColor : null,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Priority Weight',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: PriorityLevel.values.map((p) {
                        return ChoiceChip(
                          label: Text(_priorityLabel(p)),
                          selected: priority == p,
                          onSelected: (_) =>
                              setDialogState(() => priority = p),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Exam Weightage',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '$examWeight%',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: kSubjectColors[colorIndex],
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: examWeight.toDouble().clamp(5.0, 100.0),
                      min: 5,
                      max: 100,
                      divisions: 19,
                      onChanged: (v) =>
                          setDialogState(() => examWeight = v.round()),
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
                  if (name.trim().isEmpty) return;
                  if (existing == null) {
                    final SubjectItem created = widget.syllabus.addSubject(
                      name: name,
                      colorIndex: colorIndex,
                      iconIndex: iconIndex,
                      priority: priority,
                      examWeightPercent: examWeight,
                    );
                    setState(() {
                      _selectedSubjectId = created.id;
                    });
                  } else {
                    widget.syllabus.updateSubject(
                      subjectId: existing.id,
                      name: name,
                      colorIndex: colorIndex,
                      iconIndex: iconIndex,
                      priority: priority,
                      examWeightPercent: examWeight,
                    );
                  }
                  Navigator.pop(ctx);
                },
                child: Text(existing == null ? 'Create' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showChapterDialog({
    required String subjectId,
    ChapterItem? existing,
  }) async {
    final SyllabusLabels labels = widget.syllabus.labels;
    String title = existing?.title ?? '';
    PriorityLevel weightage = existing?.weightage ?? PriorityLevel.medium;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null
                ? 'Add ${labels.chapterLabel}'
                : 'Edit ${labels.chapterLabel}',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                initialValue: title,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: '${labels.chapterLabel} Title',
                  hintText: 'e.g., Electrostatics, Thermodynamics',
                ),
                onChanged: (v) => title = v,
              ),
              const SizedBox(height: 14),
              const Text(
                'Exam Weightage',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: PriorityLevel.values.map((p) {
                  return ChoiceChip(
                    label: Text('${_priorityLabel(p)} Weight'),
                    selected: weightage == p,
                    onSelected: (_) => setDialogState(() => weightage = p),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (title.trim().isEmpty) return;
                if (existing == null) {
                  widget.syllabus.addChapter(
                    subjectId: subjectId,
                    title: title,
                    weightage: weightage,
                  );
                } else {
                  widget.syllabus.updateChapter(
                    subjectId: subjectId,
                    chapterId: existing.id,
                    title: title,
                    weightage: weightage,
                  );
                }
                Navigator.pop(ctx);
              },
              child: Text(existing == null ? 'Add' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showTopicDialog({
    required String subjectId,
    required String chapterId,
    TopicItem? existing,
  }) async {
    final SyllabusLabels labels = widget.syllabus.labels;
    String title = existing?.title ?? '';
    TopicStatus status = existing?.status ?? TopicStatus.notStarted;
    DifficultyLevel difficulty = existing?.difficulty ?? DifficultyLevel.medium;
    PriorityLevel weightage = existing?.weightage ?? PriorityLevel.medium;
    int estimatedMinutes = (existing?.estimatedMinutes ?? 45).clamp(15, 240);
    int confidence = existing?.confidenceRating ?? 0;
    bool isWeak = existing?.isWeak ?? false;
    String notes = existing?.notes ?? '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(
              existing == null
                  ? 'Add ${labels.topicLabel}'
                  : 'Edit ${labels.topicLabel}',
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      initialValue: title,
                      autofocus: existing == null,
                      decoration: InputDecoration(
                        labelText: '${labels.topicLabel} Title',
                        hintText: 'e.g., Gauss\'s Law Applications',
                      ),
                      onChanged: (v) => title = v,
                    ),
                    const SizedBox(height: 14),
                    if (existing != null) ...[
                      const Text(
                        'Status',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: TopicStatus.values.map((st) {
                          return ChoiceChip(
                            label: Text(_statusLabel(st)),
                            selected: status == st,
                            onSelected: (_) =>
                                setDialogState(() => status = st),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                    ],
                    const Text(
                      'Difficulty & Weightage',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: DifficultyLevel.values.map((d) {
                        return ChoiceChip(
                          label: Text(_difficultyLabel(d)),
                          selected: difficulty == d,
                          onSelected: (_) =>
                              setDialogState(() => difficulty = d),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: PriorityLevel.values.map((w) {
                        return ChoiceChip(
                          label: Text('${_priorityLabel(w)} Weight'),
                          selected: weightage == w,
                          onSelected: (_) =>
                              setDialogState(() => weightage = w),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Estimated Study Time',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          _formatMinutes(estimatedMinutes),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    Slider(
                      value: estimatedMinutes.toDouble().clamp(15.0, 240.0),
                      min: 15,
                      max: 240,
                      divisions: 15,
                      onChanged: (v) =>
                          setDialogState(() => estimatedMinutes = v.round()),
                    ),
                    const Text(
                      'Confidence Level',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    Row(
                      children: List.generate(5, (i) {
                        final int star = i + 1;
                        return IconButton(
                          onPressed: () => setDialogState(
                            () => confidence = confidence == star ? 0 : star,
                          ),
                          icon: Icon(
                            star <= confidence
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: star <= confidence
                                ? AppStatusColors.warning
                                : null,
                          ),
                        );
                      }),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Mark as Weak / High-Revision Priority',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      value: isWeak,
                      onChanged: (v) => setDialogState(() => isWeak = v),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      initialValue: notes,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Quick Study Notes / Exam Tips (Optional)',
                        hintText: 'Key formulas, NCERT page numbers, traps...',
                      ),
                      onChanged: (v) => notes = v,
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
                  if (title.trim().isEmpty) return;
                  if (existing == null) {
                    widget.syllabus.addTopic(
                      subjectId: subjectId,
                      chapterId: chapterId,
                      title: title,
                      difficulty: difficulty,
                      weightage: weightage,
                      estimatedMinutes: estimatedMinutes,
                      isWeak: isWeak,
                      notes: notes,
                    );
                  } else {
                    widget.syllabus.updateTopic(
                      subjectId: subjectId,
                      chapterId: chapterId,
                      topicId: existing.id,
                      title: title,
                      status: status,
                      difficulty: difficulty,
                      weightage: weightage,
                      confidenceRating: confidence,
                      estimatedMinutes: estimatedMinutes,
                      isWeak: isWeak,
                      notes: notes,
                    );
                  }
                  Navigator.pop(ctx);
                },
                child: Text(existing == null ? 'Add' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddSubtopicDialog({
    required String subjectId,
    required String chapterId,
    required String topicId,
  }) async {
    final SyllabusLabels labels = widget.syllabus.labels;
    String title = '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add ${labels.subtopicLabel}'),
        content: TextFormField(
          autofocus: true,
          decoration: InputDecoration(
            labelText: '${labels.subtopicLabel} Title',
            hintText: 'e.g., Formula derivations, Practice 10 MCQs',
          ),
          onChanged: (v) => title = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (title.trim().isEmpty) return;
              widget.syllabus.addSubtopic(
                subjectId: subjectId,
                chapterId: chapterId,
                topicId: topicId,
                title: title,
              );
              setState(() {
                _expandedTopicIds.add(topicId);
              });
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCustomizeSyllabusDialog() async {
    String subjectLabel = widget.syllabus.labels.subjectLabel;
    String chapterLabel = widget.syllabus.labels.chapterLabel;
    String topicLabel = widget.syllabus.labels.topicLabel;
    String subtopicLabel = widget.syllabus.labels.subtopicLabel;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Customize Syllabus Structure'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Quick Presets',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('School / Competitive'),
                          onPressed: () {
                            widget.syllabus.updateLabels(const SyllabusLabels(
                              subjectLabel: 'Subject',
                              chapterLabel: 'Chapter',
                              topicLabel: 'Topic',
                              subtopicLabel: 'Subtopic',
                            ));
                            Navigator.pop(ctx);
                          },
                        ),
                        ActionChip(
                          label: const Text('University / Courses'),
                          onPressed: () {
                            widget.syllabus.updateLabels(const SyllabusLabels(
                              subjectLabel: 'Course',
                              chapterLabel: 'Module',
                              topicLabel: 'Lesson',
                              subtopicLabel: 'Concept',
                            ));
                            Navigator.pop(ctx);
                          },
                        ),
                        ActionChip(
                          label: const Text('UPSC / Papers'),
                          onPressed: () {
                            widget.syllabus.updateLabels(const SyllabusLabels(
                              subjectLabel: 'Paper',
                              chapterLabel: 'Unit',
                              topicLabel: 'Section',
                              subtopicLabel: 'Point',
                            ));
                            Navigator.pop(ctx);
                          },
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    const Text(
                      'Custom Level Names',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: subjectLabel,
                      decoration: const InputDecoration(labelText: 'Level 1'),
                      onChanged: (v) => subjectLabel = v,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: chapterLabel,
                      decoration: const InputDecoration(labelText: 'Level 2'),
                      onChanged: (v) => chapterLabel = v,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: topicLabel,
                      decoration: const InputDecoration(labelText: 'Level 3'),
                      onChanged: (v) => topicLabel = v,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: subtopicLabel,
                      decoration: const InputDecoration(labelText: 'Level 4'),
                      onChanged: (v) => subtopicLabel = v,
                    ),
                    const Divider(height: 28),
                    const Text(
                      'Data Management',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            widget.syllabus.resetToSampleSyllabus();
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.restore_rounded, size: 18),
                          label: const Text('Load Sample Data'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppStatusColors.danger,
                          ),
                          onPressed: () {
                            widget.syllabus.clearAllSubjects();
                            setState(() {
                              _selectedSubjectId = null;
                            });
                            Navigator.pop(ctx);
                          },
                          icon:
                              const Icon(Icons.delete_sweep_rounded, size: 18),
                          label: const Text('Start Blank'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
              FilledButton(
                onPressed: () {
                  widget.syllabus.updateLabels(
                    SyllabusLabels(
                      subjectLabel: subjectLabel.trim().isEmpty
                          ? 'Subject'
                          : subjectLabel.trim(),
                      chapterLabel: chapterLabel.trim().isEmpty
                          ? 'Chapter'
                          : chapterLabel.trim(),
                      topicLabel: topicLabel.trim().isEmpty
                          ? 'Topic'
                          : topicLabel.trim(),
                      subtopicLabel: subtopicLabel.trim().isEmpty
                          ? 'Subtopic'
                          : subtopicLabel.trim(),
                    ),
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('Save Labels'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete({
    required String title,
    required String message,
    required VoidCallback onConfirm,
  }) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppStatusColors.danger,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      onConfirm();
    }
  }

  // ==========================================================================
  // MAIN BUILD WITH LIVING AURORA BACKDROP & CELEBRATION OVERLAY
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    return CelebrationOverlay(
      controller: _celebration,
      child: ListenableBuilder(
        listenable: Listenable.merge([widget.settings, widget.syllabus]),
        builder: (context, _) {
          final AppSettingsController s = widget.settings;
          final SyllabusController syl = widget.syllabus;
          final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
          final bool isDark = s.isDarkOrAmoled;
          final bool isAmoled = s.themeModeIndex == 2;
          final Color primary = s.accentColor;
          final Color secondary = s.secondaryColor;

          SubjectItem? resolvedSubject;
          if (syl.subjects.isNotEmpty) {
            SubjectItem matched = syl.subjects.first;
            if (_selectedSubjectId != null) {
              for (final SubjectItem item in syl.subjects) {
                if (item.id == _selectedSubjectId) {
                  matched = item;
                  break;
                }
              }
            }
            resolvedSubject = matched;
            _selectedSubjectId = matched.id;
          } else {
            _selectedSubjectId = null;
          }
          final SubjectItem? activeSubject = resolvedSubject;

          return LayoutBuilder(
              builder: (context, constraints) {
                final bool isWide = constraints.maxWidth >= 860;
                final double pad = isWide ? 24 : 14;

                if (!isWide) {
                  // On phones, scroll the entire syllabus page smoothly so stacked
                  // headers never crush or cut off the chapters/roadmap list.
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(pad, 12, pad, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StaggeredEntrance(
                          delayMs: 0,
                          child: _buildAuroraHeroHeader(
                            palette: palette,
                            primary: primary,
                            secondary: secondary,
                            syl: syl,
                            isWide: false,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (activeSubject != null) ...[
                          StaggeredEntrance(
                            delayMs: 60,
                            child: _buildWorkspaceSwitcher(
                              palette: palette,
                              primary: primary,
                              isDark: isDark,
                              syl: syl,
                              isWide: false,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (activeSubject == null)
                          _buildFlagshipEmptyState(
                            palette: palette,
                            primary: primary,
                            secondary: secondary,
                            isDark: isDark,
                            isWide: false,
                            scrollable: false,
                          )
                        else if (_workspaceTab == 1)
                          _buildDayByDayRoadmapPane(
                            palette: palette,
                            primary: primary,
                            isDark: isDark,
                            syl: syl,
                            scrollableInner: false,
                          )
                        else ...[
                          _buildSearchAndFilters(
                            palette: palette,
                            primary: primary,
                            isDark: isDark,
                            syl: syl,
                            isWide: false,
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 92,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: syl.subjects.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final SubjectItem sub = syl.subjects[index];
                                final bool isSel = sub.id == activeSubject.id;
                                return _buildCompactSubjectChip(
                                  subject: sub,
                                  isSelected: isSel,
                                  palette: palette,
                                  isDark: isDark,
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildSubjectDetailPane(
                            palette: palette,
                            primary: primary,
                            isDark: isDark,
                            syl: syl,
                            subject: activeSubject,
                            scrollableInner: false,
                          ),
                        ],
                      ],
                    ),
                  );
                }

                return Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(pad, 14, pad, 10),
                      child: StaggeredEntrance(
                        delayMs: 0,
                        child: _buildAuroraHeroHeader(
                          palette: palette,
                          primary: primary,
                          secondary: secondary,
                          syl: syl,
                          isWide: true,
                        ),
                      ),
                    ),
                    if (activeSubject != null) ...[
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: pad),
                        child: StaggeredEntrance(
                          delayMs: 60,
                          child: _buildWorkspaceSwitcher(
                            palette: palette,
                            primary: primary,
                            isDark: isDark,
                            syl: syl,
                            isWide: true,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Expanded(
                      child: activeSubject == null
                          ? _buildFlagshipEmptyState(
                              palette: palette,
                              primary: primary,
                              secondary: secondary,
                              isDark: isDark,
                              isWide: true,
                              scrollable: true,
                            )
                          : (_workspaceTab == 1
                              ? Padding(
                                  padding: EdgeInsets.fromLTRB(pad, 0, pad, 14),
                                  child: _buildDayByDayRoadmapPane(
                                    palette: palette,
                                    primary: primary,
                                    isDark: isDark,
                                    syl: syl,
                                    scrollableInner: true,
                                  ),
                                )
                              : Column(
                                  children: [
                                    Padding(
                                      padding:
                                          EdgeInsets.symmetric(horizontal: pad),
                                      child: _buildSearchAndFilters(
                                        palette: palette,
                                        primary: primary,
                                        isDark: isDark,
                                        syl: syl,
                                        isWide: true,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Expanded(
                                      child: _buildSyllabusWorkspace(
                                        isWide: true,
                                        pad: pad,
                                        palette: palette,
                                        primary: primary,
                                        isDark: isDark,
                                        syl: syl,
                                        selectedSubject: activeSubject,
                                      ),
                                    ),
                                  ],
                                )),
                    ),
                  ],
                );
              },
          );
        },
      ),
    );
  }

  // ==========================================================================
  // VIBRANT 3-STOP AURORA HERO HEADER (MATCHES DASHBOARD, PLANNER & STUDY)
  // ==========================================================================

  Widget _buildAuroraHeroHeader({
    required AppPalette palette,
    required Color primary,
    required Color secondary,
    required SyllabusController syl,
    required bool isWide,
  }) {
    final SyllabusPlanMeta meta = syl.planMeta;
    final int reqDaily = syl.requiredDailyMinutes;
    final bool paceOk = reqDaily <= meta.dailyMinutesBudget;
    final int overallPct = (syl.overallProgress * 100).round();

    final Color mid =
        Color.lerp(primary, AppStatusColors.violet, 0.52) ?? primary;
    final Color endCol =
        Color.lerp(AppStatusColors.pink, secondary, 0.46) ?? secondary;

    Widget heroTag(IconData icon, String text, {Color? iconColor}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(36),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white.withAlpha(72)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: iconColor ?? Colors.amberAccent),
            const SizedBox(width: 5),
            Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    final Widget orb = GentleFloat(
      distance: 3.5,
      child: LiquidWaveProgress(
        progress: syl.overallProgress,
        color: Colors.white,
        size: 74,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedCounterText(
              value: overallPct,
              formatter: (v) => '${v.round()}%',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w900,
                color: syl.overallProgress > 0.55 ? primary : Colors.white,
              ),
            ),
            Text(
              'Done',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: syl.overallProgress > 0.55
                    ? primary
                    : Colors.white.withAlpha(220),
              ),
            ),
          ],
        ),
      ),
    );

    final Widget actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SpringTapScale(
          child: ElevatedButton.icon(
            onPressed: () => _showProSyllabusWizard(initialMode: 0),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: primary,
              elevation: 4,
              shadowColor: Colors.black.withAlpha(65),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.auto_awesome_rounded, size: 17),
            label: Text(
              isWide ? 'Pro Maker' : 'Pro Syllabus Maker',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        SpringTapScale(
          child: OutlinedButton.icon(
            onPressed: () => _showSubjectDialog(),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withAlpha(28),
              side: BorderSide(color: Colors.white.withAlpha(150)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.add_rounded, size: 17),
            label: Text(
              'Add ${syl.labels.subjectLabel}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        SpringTapScale(
          onTap: _showCustomizeSyllabusDialog,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(30),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withAlpha(110)),
            ),
            child: const Icon(
              Icons.settings_suggest_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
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
        duration: const Duration(milliseconds: 4600),
        child: Container(
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primary, mid, endCol],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: primary.withAlpha(86),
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
              Positioned(
                bottom: -55,
                left: -25,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.amberAccent.withAlpha(30),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        orb,
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                meta.hasActivePlan &&
                                        meta.boardOrExam.isNotEmpty
                                    ? '${meta.boardOrExam}${meta.studentClass.isNotEmpty ? ' • ${meta.studentClass}' : ''}'
                                    : 'Syllabus & Study Blueprint',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${syl.subjects.length} ${syl.labels.subjectLabel}s • ${syl.totalChapters} ${syl.labels.chapterLabel}s • ${syl.completedTopics}/${syl.totalTopics} done',
                                style: TextStyle(
                                  fontSize: 12.2,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withAlpha(226),
                                ),
                              ),
                              if (syl.subjects.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 5,
                                  children: [
                                    heroTag(
                                      Icons.route_rounded,
                                      '${meta.targetDays}-Day Plan',
                                    ),
                                    heroTag(
                                      Icons.bolt_rounded,
                                      'Pace: ${_formatMinutes(reqDaily)}/day',
                                      iconColor: paceOk
                                          ? Colors.greenAccent
                                          : Colors.amberAccent,
                                    ),
                                    heroTag(
                                      Icons.schedule_rounded,
                                      '${_formatMinutes(syl.remainingMinutes)} left',
                                    ),
                                    if (syl.weakTopicsCount > 0)
                                      heroTag(
                                        Icons.flag_rounded,
                                        '${syl.weakTopicsCount} Weak',
                                        iconColor: const Color(0xFFFFB4B4),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (isWide) ...[
                          const SizedBox(width: 14),
                          actions,
                        ],
                      ],
                    ),
                    if (!isWide) ...[
                      const SizedBox(height: 14),
                      actions,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // FLAGSHIP BENTO EMPTY STATE (INTERACTIVE 3D LAUNCHER CARDS)
  // ==========================================================================

  Widget _buildFlagshipEmptyState({
    required AppPalette palette,
    required Color primary,
    required Color secondary,
    required bool isDark,
    required bool isWide,
    bool scrollable = true,
  }) {
    final List<
        ({
          String title,
          String badge,
          String desc,
          IconData icon,
          Color c1,
          Color c2,
          VoidCallback onTap,
        })> launchCards = [
      (
        title: 'School Board Blueprint',
        badge: 'CBSE • ICSE • STATE',
        desc:
            'Class 9–12 authentic chapters + auto 3-Phase Day-by-Day Roadmap.',
        icon: Icons.school_rounded,
        c1: primary,
        c2: AppStatusColors.violet,
        onTap: () => _showProSyllabusWizard(initialMode: 0),
      ),
      (
        title: 'Competitive Exam Pack',
        badge: 'JEE • NEET • CUET • UPSC',
        desc:
            'High-weightage exam syllabus with daily balanced targets & mocks.',
        icon: Icons.emoji_events_rounded,
        c1: AppStatusColors.warning,
        c2: AppStatusColors.danger,
        onTap: () => _showProSyllabusWizard(initialMode: 1),
      ),
      (
        title: 'Bulk Paste Importer',
        badge: 'NCERT / COACHING LIST',
        desc:
            'Paste any chapter list and auto-split into trackable units & days.',
        icon: Icons.content_paste_rounded,
        c1: AppStatusColors.success,
        c2: AppStatusColors.info,
        onTap: () => _showProSyllabusWizard(initialMode: 2),
      ),
      (
        title: 'Live AI / Web Builder',
        badge: 'ZERO API KEY',
        desc:
            'Type any college course or custom subject to auto-build chapters.',
        icon: Icons.public_rounded,
        c1: AppStatusColors.pink,
        c2: AppStatusColors.violet,
        onTap: () => _showProSyllabusWizard(initialMode: 3),
      ),
    ];

    return SingleChildScrollView(
      physics: scrollable
          ? null
          : const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(isWide ? 24 : 0, 6, isWide ? 24 : 0, 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            children: [
              // Animated Floating Crest + Title
              StaggeredEntrance(
                delayMs: 60,
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    GentleFloat(
                      distance: 6.0,
                      child: PulseGlowWrapper(
                        glowColor: primary,
                        borderRadius: BorderRadius.circular(24),
                        child: NeonCometBorder(
                          primaryColor: primary,
                          secondaryColor: AppStatusColors.pink,
                          borderRadius: 24,
                          strokeWidth: 2.0,
                          child: Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [primary, AppStatusColors.pink, secondary],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: const Icon(
                              Icons.auto_stories_rounded,
                              size: 36,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Choose How to Build Your Syllabus',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pick a mode below to generate your full Chapter Tree, Mastery Tracker & Day-by-Day Roadmap in seconds.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.2,
                        color: palette.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 2x2 Flagship Bento Launcher Grid
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: isWide ? 2 : 1,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: isWide ? 144 : 132,
                ),
                itemCount: launchCards.length,
                itemBuilder: (context, idx) {
                  final card = launchCards[idx];
                  return StaggeredEntrance(
                    delayMs: 110 + (idx * 65),
                    child: TiltPressCard(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        card.onTap();
                      },
                      borderRadius: BorderRadius.circular(22),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: _glassPanel(
                          palette: palette,
                          accent: card.c1,
                          isDark: isDark,
                        ),
                        child: Row(
                          children: [
                            _gradientIconBadge(
                              card.icon,
                              card.c1,
                              card.c2,
                              size: 48,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: card.c1.withAlpha(28),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      card.badge,
                                      style: TextStyle(
                                        fontSize: 9.8,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                        color: card.c1,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    card.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    card.desc,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.textSecondary,
                                      height: 1.32,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 15,
                              color: card.c1,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),

              StaggeredEntrance(
                delayMs: 360,
                child: SpringTapScale(
                  child: OutlinedButton.icon(
                    onPressed: () => _showSubjectDialog(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text(
                      'Or Create a Blank Subject Manually',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // WORKSPACE SWITCHER (SYLLABUS TREE VS DAY-BY-DAY ROADMAP)
  // ==========================================================================

  Widget _buildWorkspaceSwitcher({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required SyllabusController syl,
    required bool isWide,
  }) {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withAlpha(14)
                  : Colors.white.withAlpha(216),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: primary.withAlpha(60)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _segmentTabButton(
                    label: 'Syllabus Tree',
                    icon: Icons.menu_book_rounded,
                    selected: _workspaceTab == 0,
                    color: primary,
                    isDark: isDark,
                    onTap: () => setState(() => _workspaceTab = 0),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _segmentTabButton(
                    label: '${syl.planMeta.targetDays}-Day Roadmap',
                    icon: Icons.route_rounded,
                    selected: _workspaceTab == 1,
                    color: AppStatusColors.violet,
                    isDark: isDark,
                    onTap: () => setState(() => _workspaceTab = 1),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        SpringTapScale(
          onTap: _showRecalculateDurationDialog,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withAlpha(14)
                  : Colors.white.withAlpha(220),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: primary.withAlpha(65)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.schedule_rounded, size: 17, color: primary),
                const SizedBox(width: 6),
                Text(
                  isWide
                      ? 'Change Days (${syl.planMeta.targetDays}d)'
                      : '${syl.planMeta.targetDays}d',
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _segmentTabButton({
    required String label,
    required IconData icon,
    required bool selected,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return SpringTapScale(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(
          gradient: selected
              ? LinearGradient(
                  colors: [
                    color,
                    Color.lerp(color, AppStatusColors.pink, 0.35) ?? color,
                  ],
                )
              : null,
          borderRadius: BorderRadius.circular(11),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: color.withAlpha(82),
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
              size: 16,
              color: selected
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF475569)),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : (isDark ? Colors.white70 : const Color(0xFF334155)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // DAY-BY-DAY DURATION ROADMAP VIEW
  // ==========================================================================

  Widget _buildDayByDayRoadmapPane({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required SyllabusController syl,
    bool scrollableInner = true,
  }) {
    final SyllabusPlanMeta meta = syl.planMeta;
    final Map<int, List<RoadmapTopicSlot>> map = syl.roadmapByDay;
    final int totalDays = max(1, meta.targetDays);
    final int covDays = meta.coverageDays;
    final int revDays = meta.revisionDays;
    final int mockDays = meta.mockDays;
    final DateTime start = meta.startDate;

    if (map.isEmpty) {
      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.all(24),
          decoration: _glassPanel(
            palette: palette,
            accent: primary,
            isDark: isDark,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _gradientIconBadge(
                Icons.route_rounded,
                primary,
                AppStatusColors.violet,
                size: 56,
              ),
              const SizedBox(height: 14),
              const Text(
                'Generate Your Day-by-Day Roadmap',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Tell StudyPrep how many days you have—it will automatically divide all ${syl.totalTopics} topics into daily balanced targets + Revision + Mock Test phases.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 16),
              SpringTapScale(
                child: FilledButton.icon(
                  onPressed: _showRecalculateDurationDialog,
                  icon: const Icon(Icons.bolt_rounded),
                  label: const Text('Build Duration Plan Now'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: _glassPanel(
        palette: palette,
        accent: AppStatusColors.violet,
        isDark: isDark,
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _gradientIconBadge(
                      Icons.calendar_today_rounded,
                      primary,
                      AppStatusColors.violet,
                      size: 34,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${_formatShortDate(start)} → ${_formatShortDate(meta.targetEndDate)} ($totalDays Days)',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _showRecalculateDurationDialog,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Re-plan'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _MiniStatPill(
                      label: 'Day 1–$covDays: Core Syllabus',
                      color: primary,
                    ),
                    if (revDays > 0)
                      _MiniStatPill(
                        label:
                            'Day ${covDays + 1}–${covDays + revDays}: Weak & Revision',
                        color: AppStatusColors.warning,
                      ),
                    if (mockDays > 0)
                      _MiniStatPill(
                        label:
                            'Day ${covDays + revDays + 1}–$totalDays: PYQs & Mocks',
                        color: AppStatusColors.success,
                      ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: palette.border),
          if (scrollableInner)
            Expanded(
              child: _buildRoadmapListView(
                totalDays: totalDays,
                covDays: covDays,
                revDays: revDays,
                start: start,
                meta: meta,
                map: map,
                palette: palette,
                primary: primary,
                isDark: isDark,
                syl: syl,
                scrollableInner: true,
              ),
            )
          else
            _buildRoadmapListView(
              totalDays: totalDays,
              covDays: covDays,
              revDays: revDays,
              start: start,
              meta: meta,
              map: map,
              palette: palette,
              primary: primary,
              isDark: isDark,
              syl: syl,
              scrollableInner: false,
            ),
        ],
      ),
    );
  }

  Widget _buildRoadmapListView({
    required int totalDays,
    required int covDays,
    required int revDays,
    required DateTime start,
    required SyllabusPlanMeta meta,
    required Map<int, List<RoadmapTopicSlot>> map,
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required SyllabusController syl,
    required bool scrollableInner,
  }) {
    return ListView.separated(
      shrinkWrap: !scrollableInner,
      physics: scrollableInner ? null : const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(14),
      itemCount: totalDays,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
                final int dayNum = idx + 1;
                final DateTime dayDate = start.add(Duration(days: idx));
                final bool isCoverage = dayNum <= covDays;
                final bool isRevision =
                    dayNum > covDays && dayNum <= covDays + revDays;

                if (!isCoverage) {
                  final Color phaseColor = isRevision
                      ? AppStatusColors.warning
                      : AppStatusColors.success;
                  final String phaseTitle = isRevision
                      ? 'Smart Revision & Weak Topics Polish'
                      : '${meta.boardOrExam.isNotEmpty ? meta.boardOrExam : 'Exam'} Full PYQ & Mock Test Sprint';
                  final String phaseSub = isRevision
                      ? 'Revise flagged weak chapters, formulas, NCERT highlights & complete unchecked PYQ/Revised stages.'
                      : 'Solve 1 full timed paper in exam conditions, analyze every mistake & polish weak areas.';

                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          phaseColor.withAlpha(isDark ? 42 : 24),
                          phaseColor.withAlpha(isDark ? 18 : 10),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: phaseColor.withAlpha(105)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 50,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                phaseColor,
                                Color.lerp(phaseColor, Colors.black, 0.14) ??
                                    phaseColor,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'D$dayNum',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                _formatShortDate(dayDate),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: Colors.white.withAlpha(220),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                phaseTitle,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                phaseSub,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final List<RoadmapTopicSlot> slots = map[dayNum] ?? [];
                final int dayMins = slots.fold(
                  0,
                  (sum, sl) => sum + sl.topic.estimatedMinutes,
                );
                final int doneCount = slots
                    .where((sl) => sl.topic.status == TopicStatus.completed)
                    .length;
                final bool allDone =
                    slots.isNotEmpty && doneCount == slots.length;

                return Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withAlpha(10)
                        : Colors.white.withAlpha(205),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: allDone
                          ? AppStatusColors.success.withAlpha(125)
                          : primary.withAlpha(55),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: allDone
                                    ? const [
                                        AppStatusColors.success,
                                        Color(0xFF06B6D4),
                                      ]
                                    : [primary, AppStatusColors.violet],
                              ),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              'Day $dayNum • ${_formatShortDate(dayDate)}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            slots.isEmpty
                                ? 'Buffer / Catch-up Day'
                                : '$doneCount/${slots.length} done • ${_formatMinutes(dayMins)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      if (slots.isEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Light revision & backlog buffer day—revise previous topics or solve extra PYQs.',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 8),
                        ...slots.map((sl) {
                          final bool done =
                              sl.topic.status == TopicStatus.completed;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surface,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: done
                                      ? AppStatusColors.success.withAlpha(90)
                                      : sl.subject.color.withAlpha(65),
                                ),
                              ),
                              child: Row(
                                children: [
                                  AnimatedCheckBadge(
                                    isChecked: done,
                                    isInProgress: sl.topic.status ==
                                        TopicStatus.inProgress,
                                    checkedColor: AppStatusColors.success,
                                    uncheckedColor: sl.subject.color,
                                    inProgressColor: AppStatusColors.warning,
                                    size: 22,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      final bool completingNow =
                                          sl.topic.status ==
                                              TopicStatus.inProgress;
                                      syl.cycleTopicStatus(
                                        subjectId: sl.subject.id,
                                        chapterId: sl.chapter.id,
                                        topicId: sl.topic.id,
                                      );
                                      if (completingNow) _celebration.burst();
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        AnimatedStrikeText(
                                          text: sl.topic.title,
                                          isCompleted: done,
                                          completedColor: palette.textSecondary,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          '${sl.subject.name} • ${sl.chapter.title} • ${_formatMinutes(sl.topic.estimatedMinutes)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: palette.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SpringTapScale(
                                    onTap: () => _launchTopicInStudyMode(
                                      subject: sl.subject,
                                      chapter: sl.chapter,
                                      topic: sl.topic,
                                    ),
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            sl.subject.color,
                                            Color.lerp(
                                                  sl.subject.color,
                                                  AppStatusColors.violet,
                                                  0.45,
                                                ) ??
                                                sl.subject.color,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 18,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                );
      },
    );
  }

  // ==========================================================================
  // SEARCH, HIGH-CONTRAST FILTERS & SORT
  // ==========================================================================

  Widget _buildSearchAndFilters({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required SyllabusController syl,
    required bool isWide,
  }) {
    final Widget searchBox = TextField(
      decoration: InputDecoration(
        hintText: 'Search ${syl.labels.topicLabel.toLowerCase()}s or notes...',
        prefixIcon: Icon(Icons.search_rounded, size: 20, color: primary),
        isDense: true,
        filled: true,
        fillColor:
            isDark ? Colors.white.withAlpha(14) : Colors.white.withAlpha(220),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: primary.withAlpha(55)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: primary.withAlpha(55)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: primary, width: 1.6),
        ),
      ),
      onChanged: (val) => setState(() => _searchQuery = val),
    );

    final Widget sortMenu = PopupMenuButton<String>(
      tooltip: 'Sort chapters',
      initialValue: _sortMode,
      onSelected: (v) => setState(() => _sortMode = v),
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'default', child: Text('Order: Default')),
        PopupMenuItem(value: 'weightage', child: Text('Sort: High Weightage')),
        PopupMenuItem(
            value: 'pendingFirst', child: Text('Sort: Lowest Progress')),
        PopupMenuItem(
            value: 'weakFirst', child: Text('Sort: Weak Topics First')),
        PopupMenuItem(value: 'shortest', child: Text('Sort: Shortest First')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color:
              isDark ? Colors.white.withAlpha(14) : Colors.white.withAlpha(220),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: primary.withAlpha(60)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sort_rounded, size: 17, color: primary),
            const SizedBox(width: 4),
            Text(
              'Sort',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: primary,
              ),
            ),
          ],
        ),
      ),
    );

    final Widget chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ..._topicFilters.map((f) {
            final bool sel = _activeFilter == f['id'];
            return Padding(
              padding: const EdgeInsets.only(right: 7),
              child: _filterPill(
                label: f['label']!,
                selected: sel,
                color: primary,
                isDark: isDark,
                onTap: () => setState(() => _activeFilter = f['id']!),
              ),
            );
          }),
          const SizedBox(width: 4),
          sortMenu,
        ],
      ),
    );

    if (isWide) {
      return Row(
        children: [
          SizedBox(width: 310, child: searchBox),
          const SizedBox(width: 16),
          Expanded(child: chips),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        searchBox,
        const SizedBox(height: 8),
        chips,
      ],
    );
  }

  // ==========================================================================
  // SYLLABUS TREE WORKSPACE
  // ==========================================================================

  Widget _buildSyllabusWorkspace({
    required bool isWide,
    required double pad,
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required SyllabusController syl,
    required SubjectItem selectedSubject,
  }) {
    if (isWide) {
      return Padding(
        padding: EdgeInsets.fromLTRB(pad, 0, pad, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 310,
              child: _buildSubjectsList(
                palette: palette,
                isDark: isDark,
                syl: syl,
                selectedSubjectId: selectedSubject.id,
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: _buildSubjectDetailPane(
                palette: palette,
                primary: primary,
                isDark: isDark,
                syl: syl,
                subject: selectedSubject,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 94,
          child: ListView.separated(
            padding: EdgeInsets.symmetric(horizontal: pad),
            scrollDirection: Axis.horizontal,
            itemCount: syl.subjects.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final SubjectItem sub = syl.subjects[index];
              final bool isSel = sub.id == selectedSubject.id;
              return _buildCompactSubjectChip(
                subject: sub,
                isSelected: isSel,
                palette: palette,
                isDark: isDark,
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(pad, 0, pad, 14),
            child: _buildSubjectDetailPane(
              palette: palette,
              primary: primary,
              isDark: isDark,
              syl: syl,
              subject: selectedSubject,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubjectsList({
    required AppPalette palette,
    required bool isDark,
    required SyllabusController syl,
    required String selectedSubjectId,
  }) {
    return ListView.separated(
      itemCount: syl.subjects.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final SubjectItem sub = syl.subjects[index];
        final bool isSel = sub.id == selectedSubjectId;
        final int pct = (sub.progress * 100).round();

        return TiltPressCard(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _selectedSubjectId = sub.id);
          },
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isSel
                    ? [
                        sub.color.withAlpha(isDark ? 68 : 38),
                        isDark
                            ? const Color(0xD9121A34)
                            : Colors.white.withAlpha(240),
                      ]
                    : [
                        isDark
                            ? const Color(0xCC121A34)
                            : Colors.white.withAlpha(224),
                        sub.color.withAlpha(isDark ? 16 : 10),
                      ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isSel ? sub.color : sub.color.withAlpha(55),
                width: isSel ? 2 : 1.1,
              ),
              boxShadow: isSel
                  ? [
                      BoxShadow(
                        color: sub.color.withAlpha(65),
                        blurRadius: 16,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _gradientIconBadge(
                      sub.icon,
                      sub.color,
                      Color.lerp(sub.color, AppStatusColors.violet, 0.45) ??
                          sub.color,
                      size: 38,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sub.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            sub.boardOrExam.isNotEmpty
                                ? '${sub.boardOrExam} • ${sub.examWeightPercent}% wt'
                                : '${_priorityLabel(sub.priority)} Priority • ${sub.examWeightPercent}% wt',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: sub.color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: sub.progress,
                    minHeight: 6,
                    backgroundColor: sub.color.withAlpha(32),
                    valueColor: AlwaysStoppedAnimation<Color>(sub.color),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${sub.completedTopics}/${sub.totalTopics} done • ${_formatMinutes(sub.remainingMinutes)} left',
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    if (sub.weakTopicsCount > 0)
                      const Icon(
                        Icons.flag_rounded,
                        size: 14,
                        color: AppStatusColors.danger,
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompactSubjectChip({
    required SubjectItem subject,
    required bool isSelected,
    required AppPalette palette,
    required bool isDark,
  }) {
    final int pct = (subject.progress * 100).round();
    return SpringTapScale(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedSubjectId = subject.id);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 178,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isSelected
                ? [
                    subject.color,
                    Color.lerp(subject.color, AppStatusColors.violet, 0.45) ??
                        subject.color,
                  ]
                : [
                    isDark
                        ? const Color(0xCC121A34)
                        : Colors.white.withAlpha(225),
                    subject.color.withAlpha(isDark ? 20 : 12),
                  ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? subject.color : subject.color.withAlpha(65),
            width: isSelected ? 1.8 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: subject.color.withAlpha(80),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  subject.icon,
                  color: isSelected ? Colors.white : subject.color,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    subject.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? Colors.white : null,
                    ),
                  ),
                ),
                Text(
                  '$pct%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: isSelected ? Colors.amberAccent : subject.color,
                  ),
                ),
              ],
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: subject.progress,
                minHeight: 5,
                backgroundColor: isSelected
                    ? Colors.white.withAlpha(60)
                    : subject.color.withAlpha(30),
                valueColor: AlwaysStoppedAnimation<Color>(
                  isSelected ? Colors.white : subject.color,
                ),
              ),
            ),
            Text(
              '${subject.completedTopics}/${subject.totalTopics} done • ${_formatMinutes(subject.remainingMinutes)} left',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.8,
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? Colors.white.withAlpha(225)
                    : palette.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubjectDetailPane({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required SyllabusController syl,
    required SubjectItem subject,
    bool scrollableInner = true,
  }) {
    final int pct = (subject.progress * 100).round();
    final List<ChapterItem> orderedChapters = _sortedChapters(subject.chapters);

    return Container(
      decoration: _glassPanel(
        palette: palette,
        accent: subject.color,
        isDark: isDark,
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _gradientIconBadge(
                      subject.icon,
                      subject.color,
                      Color.lerp(subject.color, AppStatusColors.violet, 0.45) ??
                          subject.color,
                      size: 44,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  subject.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 18.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              if (subject.boardOrExam.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                _MiniStatPill(
                                  label: subject.boardOrExam,
                                  color: subject.color,
                                ),
                              ],
                            ],
                          ),
                          Text(
                            '$pct% complete • ${subject.chapters.length} ${syl.labels.chapterLabel}s • ${_formatMinutes(subject.remainingMinutes)} remaining',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit ${syl.labels.subjectLabel}',
                      onPressed: () => _showSubjectDialog(existing: subject),
                      icon: const Icon(Icons.edit_outlined, size: 20),
                    ),
                    IconButton(
                      tooltip: 'Delete ${syl.labels.subjectLabel}',
                      onPressed: () => _confirmDelete(
                        title: 'Delete ${subject.name}?',
                        message:
                            'All ${syl.labels.chapterLabel.toLowerCase()}s and ${syl.labels.topicLabel.toLowerCase()}s inside ${subject.name} will be removed.',
                        onConfirm: () => syl.deleteSubject(subject.id),
                      ),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: AppStatusColors.danger,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: subject.progress),
                          duration: const Duration(milliseconds: 480),
                          curve: Curves.easeOutCubic,
                          builder: (_, val, __) => LinearProgressIndicator(
                            value: val,
                            minHeight: 8.5,
                            backgroundColor: subject.color.withAlpha(32),
                            valueColor:
                                AlwaysStoppedAnimation<Color>(subject.color),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    SpringTapScale(
                      child: FilledButton.tonalIcon(
                        onPressed: () =>
                            _showChapterDialog(subjectId: subject.id),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text('Add ${syl.labels.chapterLabel}'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SpringTapScale(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        FlashcardsScreen.open(
                          context,
                          settings: widget.settings,
                          syllabus: widget.syllabus,
                          initialSubject: subject.name,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6.5,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppStatusColors.violet.withAlpha(isDark ? 65 : 32),
                              AppStatusColors.pink.withAlpha(isDark ? 48 : 22),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: AppStatusColors.violet.withAlpha(95),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.threed_rotation_rounded,
                              size: 15,
                              color: AppStatusColors.violet,
                            ),
                            SizedBox(width: 6),
                            Text(
                              '3D Flashcards',
                              style: TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w800,
                                color: AppStatusColors.violet,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SpringTapScale(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        BoardPapersScreen.open(
                          context,
                          settings: widget.settings,
                          initialSubject: subject.name,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6.5,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppStatusColors.warning.withAlpha(isDark ? 60 : 30),
                              AppStatusColors.danger.withAlpha(isDark ? 42 : 20),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: AppStatusColors.warning.withAlpha(105),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.history_edu_rounded,
                              size: 15,
                              color: AppStatusColors.warning,
                            ),
                            SizedBox(width: 6),
                            Text(
                              '10-Yr Board PYQs',
                              style: TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w800,
                                color: AppStatusColors.warning,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: palette.border),
          if (scrollableInner)
            Expanded(
              child: _buildChaptersListBody(
                orderedChapters: orderedChapters,
                palette: palette,
                isDark: isDark,
                syl: syl,
                subject: subject,
                scrollableInner: true,
              ),
            )
          else
            _buildChaptersListBody(
              orderedChapters: orderedChapters,
              palette: palette,
              isDark: isDark,
              syl: syl,
              subject: subject,
              scrollableInner: false,
            ),
        ],
      ),
    );
  }

  Widget _buildChaptersListBody({
    required List<ChapterItem> orderedChapters,
    required AppPalette palette,
    required bool isDark,
    required SyllabusController syl,
    required SubjectItem subject,
    required bool scrollableInner,
  }) {
    if (orderedChapters.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'No ${syl.labels.chapterLabel}s in ${subject.name} yet.',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              SpringTapScale(
                child: FilledButton.icon(
                  onPressed: () => _showChapterDialog(subjectId: subject.id),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text('Add First ${syl.labels.chapterLabel}'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: !scrollableInner,
      physics: scrollableInner ? null : const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(14),
      itemCount: orderedChapters.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final ChapterItem chapter = orderedChapters[index];
        return _buildChapterCard(
          palette: palette,
          isDark: isDark,
          syl: syl,
          subject: subject,
          chapter: chapter,
        );
      },
    );
  }

  Widget _buildChapterCard({
    required AppPalette palette,
    required bool isDark,
    required SyllabusController syl,
    required SubjectItem subject,
    required ChapterItem chapter,
  }) {
    final int chPct = (chapter.progress * 100).round();
    final List<TopicItem> visibleTopics =
        chapter.topics.where(_matchesTopicFilter).toList();
    final bool isCollapsed = _collapsedChapterIds.contains(chapter.id);
    final int? dStart = chapter.plannedStartDay;
    final int? dEnd = chapter.plannedEndDay;
    final String dayRange = dStart == null
        ? ''
        : (dStart == dEnd ? 'Day $dStart' : 'Day $dStart–$dEnd');

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withAlpha(10)
            : Colors.white.withAlpha(206),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: subject.color.withAlpha(55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          if (isCollapsed) {
                            _collapsedChapterIds.remove(chapter.id);
                          } else {
                            _collapsedChapterIds.add(chapter.id);
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(
                          isCollapsed
                              ? Icons.expand_more_rounded
                              : Icons.expand_less_rounded,
                          size: 22,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  chapter.title,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: () => syl.cycleChapterWeightage(
                                  subjectId: subject.id,
                                  chapterId: chapter.id,
                                ),
                                borderRadius: BorderRadius.circular(99),
                                child: _MiniStatPill(
                                  label:
                                      '${_priorityLabel(chapter.weightage)} Wt',
                                  color: _priorityColor(chapter.weightage),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${chapter.completedTopics}/${chapter.totalTopics} ${syl.labels.topicLabel.toLowerCase()}s • $chPct% • ${_formatMinutes(chapter.remainingMinutes)} left${dayRange.isNotEmpty ? ' • $dayRange' : ''}',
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
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      padding: const EdgeInsets.all(4),
                      tooltip: 'Add ${syl.labels.topicLabel}',
                      onPressed: () => _showTopicDialog(
                        subjectId: subject.id,
                        chapterId: chapter.id,
                      ),
                      icon: Icon(
                        Icons.add_circle_outline_rounded,
                        color: subject.color,
                        size: 21,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 30, minHeight: 32),
                      padding: const EdgeInsets.all(4),
                      tooltip: 'Edit ${syl.labels.chapterLabel}',
                      onPressed: () => _showChapterDialog(
                        subjectId: subject.id,
                        existing: chapter,
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 17.5),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 30, minHeight: 32),
                      padding: const EdgeInsets.all(4),
                      tooltip: 'Delete ${syl.labels.chapterLabel}',
                      onPressed: () => _confirmDelete(
                        title: 'Delete ${chapter.title}?',
                        message:
                            'All ${syl.labels.topicLabel.toLowerCase()}s in this ${syl.labels.chapterLabel.toLowerCase()} will be deleted.',
                        onConfirm: () => syl.deleteChapter(
                          subjectId: subject.id,
                          chapterId: chapter.id,
                        ),
                      ),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 17.5,
                        color: AppStatusColors.danger,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: chapter.progress,
                    minHeight: 5.5,
                    backgroundColor: subject.color.withAlpha(30),
                    valueColor: AlwaysStoppedAnimation<Color>(subject.color),
                  ),
                ),
                if (!isCollapsed) ...[
                  const SizedBox(height: 12),
                  if (chapter.topics.isEmpty)
                    TextButton.icon(
                      onPressed: () => _showTopicDialog(
                        subjectId: subject.id,
                        chapterId: chapter.id,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(
                          'Add first ${syl.labels.topicLabel.toLowerCase()}'),
                    )
                  else if (visibleTopics.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        'No ${syl.labels.topicLabel.toLowerCase()}s match your current filter.',
                        style: TextStyle(
                            fontSize: 12, color: palette.textSecondary),
                      ),
                    )
                  else
                    ...visibleTopics.map(
                      (topic) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildTopicTile(
                          palette: palette,
                          syl: syl,
                          subject: subject,
                          chapter: chapter,
                          topic: topic,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopicTile({
    required AppPalette palette,
    required SyllabusController syl,
    required SubjectItem subject,
    required ChapterItem chapter,
    required TopicItem topic,
  }) {
    final bool isExpanded = _expandedTopicIds.contains(topic.id);
    final Color stColor = _statusColor(topic.status);
    final Color diffColor = _difficultyColor(topic.difficulty);
    final bool isDone = topic.status == TopicStatus.completed;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDone
              ? AppStatusColors.success.withAlpha(110)
              : subject.color.withAlpha(65),
          width: 1.15,
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left neon status accent bar
            Container(
              width: 4.5,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDone
                      ? const [AppStatusColors.success, Color(0xFF06B6D4)]
                      : [subject.color, diffColor],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1, right: 6),
                          child: AnimatedCheckBadge(
                            isChecked: isDone,
                            isInProgress:
                                topic.status == TopicStatus.inProgress,
                            checkedColor: AppStatusColors.success,
                            uncheckedColor: stColor,
                            inProgressColor: AppStatusColors.warning,
                            size: 24,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              final bool completingNow =
                                  topic.status == TopicStatus.inProgress;
                              syl.cycleTopicStatus(
                                subjectId: subject.id,
                                chapterId: chapter.id,
                                topicId: topic.id,
                              );
                              if (completingNow) _celebration.burst();
                            },
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AnimatedStrikeText(
                                text: topic.title,
                                isCompleted: isDone,
                                completedColor: palette.textSecondary,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  if (topic.plannedDay != null)
                                    _MiniStatPill(
                                      label: 'Day ${topic.plannedDay}',
                                      color: AppStatusColors.violet,
                                    ),
                                  _MiniStatPill(
                                    label: _difficultyLabel(topic.difficulty),
                                    color: diffColor,
                                  ),
                                  _MiniStatPill(
                                    label:
                                        _formatMinutes(topic.estimatedMinutes),
                                    color: subject.color,
                                  ),
                                  if (topic.confidenceRating > 0)
                                    _MiniStatPill(
                                      label: '★ ${topic.confidenceRating}/5',
                                      color: AppStatusColors.warning,
                                    ),
                                  if (topic.subtopics.isNotEmpty)
                                    _MiniStatPill(
                                      label:
                                          '${topic.completedSubtopicsCount}/${topic.subtopics.length} ${syl.labels.subtopicLabel}s',
                                      color: AppStatusColors.info,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _masteryStageChip(
                                    label: 'Theory',
                                    icon: Icons.menu_book_rounded,
                                    done: topic.theoryDone,
                                    color: AppStatusColors.info,
                                    onTap: () => syl.toggleTopicMasteryStage(
                                      subjectId: subject.id,
                                      chapterId: chapter.id,
                                      topicId: topic.id,
                                      stage: 'theory',
                                    ),
                                  ),
                                  _masteryStageChip(
                                    label: 'Notes',
                                    icon: Icons.edit_note_rounded,
                                    done: topic.notesDone,
                                    color: AppStatusColors.violet,
                                    onTap: () => syl.toggleTopicMasteryStage(
                                      subjectId: subject.id,
                                      chapterId: chapter.id,
                                      topicId: topic.id,
                                      stage: 'notes',
                                    ),
                                  ),
                                  _masteryStageChip(
                                    label: 'PYQs',
                                    icon: Icons.quiz_rounded,
                                    done: topic.pyqDone,
                                    color: AppStatusColors.warning,
                                    onTap: () => syl.toggleTopicMasteryStage(
                                      subjectId: subject.id,
                                      chapterId: chapter.id,
                                      topicId: topic.id,
                                      stage: 'pyq',
                                    ),
                                  ),
                                  _masteryStageChip(
                                    label: topic.revisionCount > 0
                                        ? 'Revised (${topic.revisionCount}x)'
                                        : 'Revised',
                                    icon: Icons.replay_rounded,
                                    done: topic.revisedDone,
                                    color: AppStatusColors.success,
                                    onTap: () => syl.toggleTopicMasteryStage(
                                      subjectId: subject.id,
                                      chapterId: chapter.id,
                                      topicId: topic.id,
                                      stage: 'revised',
                                    ),
                                  ),
                                ],
                              ),
                              if (topic.notes.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  topic.notes,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SpringTapScale(
                              onTap: () => _launchTopicInStudyMode(
                                subject: subject,
                                chapter: chapter,
                                topic: topic,
                              ),
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      subject.color,
                                      Color.lerp(
                                            subject.color,
                                            AppStatusColors.violet,
                                            0.45,
                                          ) ??
                                          subject.color,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  size: 20,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: topic.isWeak
                                      ? 'Remove Weak Flag'
                                      : 'Mark as Weak Topic',
                                  onPressed: () => syl.toggleTopicWeak(
                                    subjectId: subject.id,
                                    chapterId: chapter.id,
                                    topicId: topic.id,
                                  ),
                                  icon: Icon(
                                    topic.isWeak
                                        ? Icons.flag_rounded
                                        : Icons.outlined_flag_rounded,
                                    size: 18,
                                    color: topic.isWeak
                                        ? AppStatusColors.danger
                                        : palette.textSecondary,
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  padding: EdgeInsets.zero,
                                  onSelected: (choice) {
                                    if (choice == 'edit') {
                                      _showTopicDialog(
                                        subjectId: subject.id,
                                        chapterId: chapter.id,
                                        existing: topic,
                                      );
                                    } else if (choice == 'subtopic') {
                                      _showAddSubtopicDialog(
                                        subjectId: subject.id,
                                        chapterId: chapter.id,
                                        topicId: topic.id,
                                      );
                                    } else if (choice == 'expand') {
                                      setState(() {
                                        if (isExpanded) {
                                          _expandedTopicIds.remove(topic.id);
                                        } else {
                                          _expandedTopicIds.add(topic.id);
                                        }
                                      });
                                    } else if (choice == 'delete') {
                                      _confirmDelete(
                                        title: 'Delete ${topic.title}?',
                                        message:
                                            'This ${syl.labels.topicLabel.toLowerCase()} and its ${syl.labels.subtopicLabel.toLowerCase()}s will be removed.',
                                        onConfirm: () => syl.deleteTopic(
                                          subjectId: subject.id,
                                          chapterId: chapter.id,
                                          topicId: topic.id,
                                        ),
                                      );
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'expand',
                                      child: Text(isExpanded
                                          ? 'Hide Checklist'
                                          : 'Show Subtopic Checklist'),
                                    ),
                                    PopupMenuItem(
                                      value: 'subtopic',
                                      child: Text(
                                          'Add ${syl.labels.subtopicLabel}'),
                                    ),
                                    PopupMenuItem(
                                      value: 'edit',
                                      child:
                                          Text('Edit ${syl.labels.topicLabel}'),
                                    ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text(
                                        'Delete',
                                        style: TextStyle(
                                            color: AppStatusColors.danger),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (isExpanded) ...[
                      const Divider(height: 18),
                      ...topic.subtopics.map(
                        (sub) => Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              child: AnimatedCheckBadge(
                                isChecked: sub.isCompleted,
                                checkedColor: AppStatusColors.success,
                                uncheckedColor: subject.color,
                                size: 20,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  syl.toggleSubtopic(
                                    subjectId: subject.id,
                                    chapterId: chapter.id,
                                    topicId: topic.id,
                                    subtopicId: sub.id,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: AnimatedStrikeText(
                                text: sub.title,
                                isCompleted: sub.isCompleted,
                                completedColor: palette.textSecondary,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove',
                              onPressed: () => syl.deleteSubtopic(
                                subjectId: subject.id,
                                chapterId: chapter.id,
                                topicId: topic.id,
                                subtopicId: sub.id,
                              ),
                              icon: const Icon(Icons.close_rounded, size: 16),
                            ),
                          ],
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => _showAddSubtopicDialog(
                            subjectId: subject.id,
                            chapterId: chapter.id,
                            topicId: topic.id,
                          ),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: Text('Add ${syl.labels.subtopicLabel}'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _masteryStageChip({
    required String label,
    required IconData icon,
    required bool done,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SpringTapScale(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
        decoration: BoxDecoration(
          gradient: done
              ? LinearGradient(
                  colors: [
                    color,
                    Color.lerp(color, Colors.black, 0.14) ?? color,
                  ],
                )
              : null,
          color: done ? null : color.withAlpha(18),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: done ? color : color.withAlpha(65),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              done ? Icons.check_rounded : icon,
              size: 13,
              color: done ? Colors.white : color,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.8,
                fontWeight: done ? FontWeight.w800 : FontWeight.w700,
                color: done ? Colors.white : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStatPill extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniStatPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withAlpha(55)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
