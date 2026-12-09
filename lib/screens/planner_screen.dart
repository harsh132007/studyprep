import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/planner_models.dart';
import '../models/syllabus_models.dart';
import '../services/focus_guard_service.dart';
import '../theme/app_theme.dart';
import '../widgets/study_animations.dart';

class PlannerScreen extends StatefulWidget {
  final AppSettingsController settings;
  final SyllabusController syllabus;
  final PlannerController planner;
  final VoidCallback onStartStudyMode;
  final void Function(StudyFocusTarget target)? onStartStudyWithTarget;

  const PlannerScreen({
    super.key,
    required this.settings,
    required this.syllabus,
    required this.planner,
    required this.onStartStudyMode,
    this.onStartStudyWithTarget,
  });

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  late DateTime _selectedDate;
  late DateTime _calendarMonth;

  bool _showMonthCalendar = false;
  PlanTaskType? _typeFilter;
  String _searchQuery = '';
  final Set<String> _expandedChecklistTaskIds = {};

  static const List<String> _weekdayShorts = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];

  static const List<String> _monthShorts = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const List<String> _monthFull = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.planner.todayDate;
    _calendarMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);
  }

  void _selectDate(DateTime date) {
    setState(() {
      _selectedDate = DateTime(date.year, date.month, date.day);
      _calendarMonth = DateTime(date.year, date.month, 1);
    });
  }

  void _launchTaskInStudyMode(PlannedTask task) {
    final target = StudyFocusTarget(
      subject: task.subjectName,
      chapter: task.chapterTitle,
      topic: task.title,
      durationMinutes: task.durationMinutes,
      plannerTaskId: task.id,
      subjectId: task.subjectId,
      chapterId: task.chapterId,
      topicId: task.topicId,
    );
    if (widget.onStartStudyWithTarget != null) {
      widget.onStartStudyWithTarget!(target);
    } else {
      widget.onStartStudyMode();
    }
  }

  String _formatMinutes(int mins) {
    final int absMins = mins.abs();
    final int h = absMins ~/ 60;
    final int m = absMins % 60;
    final String sign = mins < 0 ? '-' : '';
    if (h == 0) return '$sign${m}m';
    if (m == 0) return '$sign${h}h';
    return '$sign${h}h ${m}m';
  }

  String _formatNiceDate(DateTime date) {
    final DateTime today = widget.planner.todayDate;
    final int diff = date.difference(today).inDays;
    final String base =
        '${_weekdayShorts[date.weekday - 1]}, ${date.day} ${_monthShorts[date.month - 1]}';
    if (diff == 0) return 'Today • $base';
    if (diff == 1) return 'Tomorrow • $base';
    if (diff == -1) return 'Yesterday • $base';
    return base;
  }

  String _strategyLabel(PlanStrategy strategy) {
    switch (strategy) {
      case PlanStrategy.priorityFirst:
        return 'Priority & Weak First';
      case PlanStrategy.balancedMix:
        return 'Balanced Subject Mix';
      case PlanStrategy.hardestFirst:
        return 'Hardest First';
      case PlanStrategy.quickWins:
        return 'Quick Wins First';
    }
  }

  String _taskTypeLabel(PlanTaskType type) {
    switch (type) {
      case PlanTaskType.study:
        return 'Study';
      case PlanTaskType.revision:
        return 'Revision';
      case PlanTaskType.practice:
        return 'Practice';
      case PlanTaskType.mockTest:
        return 'Mock Test';
    }
  }

  Color _taskTypeColor(PlanTaskType type, Color fallback) {
    switch (type) {
      case PlanTaskType.study:
        return fallback;
      case PlanTaskType.revision:
        return AppStatusColors.warning;
      case PlanTaskType.practice:
        return AppStatusColors.info;
      case PlanTaskType.mockTest:
        return AppStatusColors.danger;
    }
  }

  String _priorityLabel(TaskPriority p) {
    switch (p) {
      case TaskPriority.high:
        return 'High';
      case TaskPriority.medium:
        return 'Med';
      case TaskPriority.low:
        return 'Low';
    }
  }

  Color _priorityColor(TaskPriority p) {
    switch (p) {
      case TaskPriority.high:
        return AppStatusColors.danger;
      case TaskPriority.medium:
        return AppStatusColors.warning;
      case TaskPriority.low:
        return AppStatusColors.info;
    }
  }

  Color _feasibilityColor(String status) {
    switch (status) {
      case 'Ahead':
        return AppStatusColors.success;
      case 'On Track':
        return AppStatusColors.info;
      case 'Tight':
        return AppStatusColors.warning;
      default:
        return AppStatusColors.danger;
    }
  }

  // ==========================================================================
  // DIALOGS: SYNC ROADMAP, AUTO-PLAN, PLAN RULES, TEMPLATES, TASK EDITOR
  // ==========================================================================

  Future<void> _handleSyncRoadmap() async {
    if (widget.syllabus.roadmapByDay.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No Day-by-Day Roadmap found yet. Open Syllabus → Pro Maker to build one first!',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final SyllabusPlanMeta meta = widget.syllabus.planMeta;
    final bool? keepManual = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.sync_rounded, color: AppStatusColors.violet),
            SizedBox(width: 8),
            Expanded(child: Text('Sync Syllabus Roadmap?')),
          ],
        ),
        content: Text(
          'Import your ${meta.targetDays}-day ${meta.boardOrExam.isNotEmpty ? meta.boardOrExam : 'Syllabus'} Roadmap (Phase 1 Coverage + Phase 2 Revision + Phase 3 Mocks) directly into your Planner calendar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Replace Future'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keep Manual Tasks'),
          ),
        ],
      ),
    );

    if (keepManual == null) return;

    final int synced = widget.planner.syncFromSyllabusRoadmap(
      syllabus: widget.syllabus,
      keepManualTasks: keepManual,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Synced $synced sessions from your ${meta.targetDays}-Day Roadmap!',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleAutoGenerate() async {
    final bool? keepManual = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Generate Smart Study Plan?'),
        content: Text(
          'StudyPrep will distribute all unfinished topics from your Syllabus using your "${_strategyLabel(widget.planner.rules.strategy)}" strategy up to ${widget.settings.examName}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Replace All Future'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keep My Manual Tasks'),
          ),
        ],
      ),
    );

    if (keepManual == null) return;

    final int created = widget.planner.generateSmartPlan(
      syllabus: widget.syllabus,
      examDate: widget.settings.examDate,
      keepManualTasks: keepManual,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          created == 0
              ? 'No unfinished syllabus topics found! Add subjects in Syllabus or apply a Study Template.'
              : 'Smart Plan ready! Scheduled $created focused study blocks.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleLightenDay() async {
    final int pending = widget.planner
        .tasksForDate(_selectedDate)
        .where((t) => !t.isCompleted)
        .length;
    if (pending <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This day is already light (1 or fewer pending sessions).'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.spa_rounded, color: AppStatusColors.success),
            SizedBox(width: 8),
            Expanded(child: Text('Lighten This Day?')),
          ],
        ),
        content: const Text(
          'Feeling tired or overloaded? StudyPrep will keep your highest-priority sessions for this day and automatically move extra pending sessions to lighter upcoming days.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.spa_rounded, size: 18),
            label: const Text('Lighten Day'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    final int moved = widget.planner.lightenDay(_selectedDate);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Lightened day! Moved $moved lower-priority session(s) to upcoming days.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showTemplatesSheet() async {
    String customName = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final List<DayPlanTemplate> templates = widget.planner.allTemplates;
          final int currentDayCount =
              widget.planner.tasksForDate(_selectedDate).length;

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withAlpha(110),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '1-Tap Study Day Templates',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Apply a battle-tested routine directly to ${_formatNiceDate(_selectedDate)}.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Theme.of(ctx).hintColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...templates.map((tpl) {
                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: Theme.of(ctx).dividerColor.withAlpha(120),
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        title: Text(
                          tpl.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${tpl.slots.length} blocks • ${_formatMinutes(tpl.totalMinutes)}\n${tpl.description}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        isThreeLine: true,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!tpl.isBuiltIn)
                              IconButton(
                                tooltip: 'Delete Template',
                                onPressed: () {
                                  widget.planner.deleteCustomTemplate(tpl.id);
                                  setSheetState(() {});
                                },
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppStatusColors.danger,
                                  size: 20,
                                ),
                              ),
                            FilledButton.tonal(
                              onPressed: () {
                                final int added =
                                    widget.planner.applyTemplateToDate(
                                  tpl,
                                  _selectedDate,
                                  syllabus: widget.syllabus,
                                );
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Applied "${tpl.name}" ($added sessions added)!',
                                    ),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                              child: const Text('Apply'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  if (currentDayCount > 0) ...[
                    const Divider(height: 24),
                    const Text(
                      'Save Current Day as Your Own Template',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            decoration: const InputDecoration(
                              hintText: 'e.g., My Weekday Routine',
                              isDense: true,
                            ),
                            onChanged: (v) => customName = v,
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          onPressed: () {
                            if (customName.trim().isEmpty) return;
                            final bool ok = widget.planner.saveDateAsTemplate(
                              _selectedDate,
                              customName,
                            );
                            if (ok) {
                              setSheetState(() {});
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Saved "$customName" to your Templates!',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.bookmark_add_rounded, size: 18),
                          label: const Text('Save'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showPlanRulesDialog() async {
    final PlannerRules initial = widget.planner.rules;
    int weekdayMins = initial.weekdayMinutes;
    int weekendMins = initial.weekendMinutes;
    int bufferPct = initial.bufferPercent;
    int startHour = initial.startHour;
    PlanStrategy strategy = initial.strategy;
    final List<int> restDays = List<int>.from(initial.restWeekdays);
    bool autoRevisions = initial.autoInsertRevisions;
    int revEvery = initial.revisionEveryNTasks;
    bool syncSyllabus = initial.syncCompletionToSyllabus;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Customize Smart Planner Rules'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Weekday Capacity (Mon–Fri)',
                            style: TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          _formatMinutes(weekdayMins),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    Slider(
                      value: weekdayMins.toDouble(),
                      min: 60,
                      max: 720,
                      divisions: 22,
                      onChanged: (v) =>
                          setDialogState(() => weekdayMins = v.round()),
                    ),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Weekend Capacity (Sat–Sun)',
                            style: TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          _formatMinutes(weekendMins),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    Slider(
                      value: weekendMins.toDouble(),
                      min: 60,
                      max: 720,
                      divisions: 22,
                      onChanged: (v) =>
                          setDialogState(() => weekendMins = v.round()),
                    ),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Daily Safety Buffer',
                            style: TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '$bufferPct%',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    Slider(
                      value: bufferPct.toDouble(),
                      min: 0,
                      max: 35,
                      divisions: 7,
                      onChanged: (v) =>
                          setDialogState(() => bufferPct = v.round()),
                    ),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Day Start Time',
                            style: TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          formatClockFromMinutes(startHour * 60),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    Slider(
                      value: startHour.toDouble(),
                      min: 5,
                      max: 14,
                      divisions: 9,
                      onChanged: (v) =>
                          setDialogState(() => startHour = v.round()),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Scheduling Strategy',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: PlanStrategy.values.map((st) {
                        return ChoiceChip(
                          label: Text(_strategyLabel(st)),
                          selected: strategy == st,
                          onSelected: (_) =>
                              setDialogState(() => strategy = st),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Rest / Off Days (No Auto-Scheduling)',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: List.generate(7, (idx) {
                        final int weekdayNum = idx + 1;
                        final bool isRest = restDays.contains(weekdayNum);
                        return FilterChip(
                          label: Text(_weekdayShorts[idx]),
                          selected: isRest,
                          onSelected: (sel) {
                            setDialogState(() {
                              if (sel) {
                                if (restDays.length < 6) {
                                  restDays.add(weekdayNum);
                                }
                              } else {
                                restDays.remove(weekdayNum);
                              }
                            });
                          },
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Auto-Insert Revision Blocks',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Adds a 30m recall session every $revEvery study blocks',
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: autoRevisions,
                      onChanged: (v) =>
                          setDialogState(() => autoRevisions = v),
                    ),
                    if (autoRevisions)
                      Slider(
                        value: revEvery.toDouble(),
                        min: 2,
                        max: 6,
                        divisions: 4,
                        label: 'Every $revEvery blocks',
                        onChanged: (v) =>
                            setDialogState(() => revEvery = v.round()),
                      ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Sync Task Completion to Syllabus',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Checking off a planned topic updates your Syllabus progress',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: syncSyllabus,
                      onChanged: (v) =>
                          setDialogState(() => syncSyllabus = v),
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
                  widget.planner.updateRules(
                    PlannerRules(
                      weekdayMinutes: weekdayMins,
                      weekendMinutes: weekendMins,
                      bufferPercent: bufferPct,
                      startHour: startHour,
                      strategy: strategy,
                      restWeekdays: restDays,
                      autoInsertRevisions: autoRevisions,
                      revisionEveryNTasks: revEvery,
                      syncCompletionToSyllabus: syncSyllabus,
                    ),
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('Save Rules'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showTaskEditorDialog({PlannedTask? existing}) async {
    final DateTime? jumpedDate = await showDialog<DateTime>(
      context: context,
      builder: (_) => _PlannerTaskEditorDialog(
        planner: widget.planner,
        syllabus: widget.syllabus,
        initialDate:
            existing != null ? keyToDate(existing.dateKey) : _selectedDate,
        existing: existing,
      ),
    );
    if (jumpedDate != null && mounted) {
      _selectDate(jumpedDate);
    }
  }

  Future<void> _showAddChecklistDialog(PlannedTask task) async {
    String itemText = '';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Session Step'),
        content: TextFormField(
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Checklist Step',
            hintText: 'e.g., Solve 15 NCERT back exercises',
          ),
          onChanged: (v) => itemText = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (itemText.trim().isEmpty) return;
              widget.planner.addChecklistItem(task.id, itemText);
              setState(() => _expandedChecklistTaskIds.add(task.id));
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // MAIN BUILD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.settings,
        widget.syllabus,
        widget.planner,
      ]),
      builder: (context, _) {
        final AppSettingsController s = widget.settings;
        final SyllabusController syl = widget.syllabus;
        final PlannerController pl = widget.planner;
        final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
        final Color primary = s.accentColor;

        final PlanFeasibilityReport report = pl.computeFeasibility(
          examDate: s.examDate,
          syllabus: syl,
        );
        final List<PlannedTask> overdue = pl.overdueTasks;
        final List<PlannedTask> allDayTasks = pl.tasksForDate(_selectedDate);
        final List<PlannedTask> visibleDayTasks = allDayTasks.where((t) {
          if (_typeFilter != null && t.taskType != _typeFilter) return false;
          return true;
        }).toList();

        final int dayPlannedMins = pl.plannedMinutesForDate(_selectedDate);
        final int dayCompletedMins = pl.completedMinutesForDate(_selectedDate);
        final int dayCapacity = pl.rules.usableMinutesForDate(_selectedDate);

        final List<PlannedTask> searchHits = _searchQuery.trim().isNotEmpty
            ? pl.searchTasks(_searchQuery)
            : [];

        return LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth >= 860;
            final double pad = isWide ? 24 : 14;

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: pad, vertical: 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StaggeredEntrance(
                        delayMs: 0,
                        child: _buildFeasibilityCard(
                          palette: palette,
                          primary: primary,
                          s: s,
                          syl: syl,
                          pl: pl,
                          report: report,
                          isWide: isWide,
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (overdue.isNotEmpty) ...[
                        StaggeredEntrance(
                          delayMs: 60,
                          child: _buildOverdueBanner(
                            palette: palette,
                            overdueCount: overdue.length,
                            pl: pl,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      StaggeredEntrance(
                        delayMs: 100,
                        child: _buildToolbarRow(
                          palette: palette,
                          primary: primary,
                          pl: pl,
                          s: s,
                          isWide: isWide,
                        ),
                      ),
                      const SizedBox(height: 12),

                      if (_searchQuery.trim().isNotEmpty) ...[
                        _buildSearchResultsCard(
                          palette: palette,
                          primary: primary,
                          hits: searchHits,
                        ),
                        const SizedBox(height: 16),
                      ],

                      if (_showMonthCalendar)
                        _buildMonthCalendarCard(
                          palette: palette,
                          primary: primary,
                          pl: pl,
                          examDate: s.examDate,
                        )
                      else
                        _buildDateStrip(
                          palette: palette,
                          primary: primary,
                          pl: pl,
                          examDate: s.examDate,
                        ),
                      const SizedBox(height: 16),

                      if (isWide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 7,
                              child: _buildDayScheduleCard(
                                palette: palette,
                                primary: primary,
                                pl: pl,
                                syl: syl,
                                allDayTasks: allDayTasks,
                                visibleDayTasks: visibleDayTasks,
                                dayCapacity: dayCapacity,
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              flex: 3,
                              child: Column(
                                children: [
                                  _buildDayAnalyticsSideCard(
                                    palette: palette,
                                    primary: primary,
                                    pl: pl,
                                    dayPlannedMins: dayPlannedMins,
                                    dayCompletedMins: dayCompletedMins,
                                    dayCapacity: dayCapacity,
                                  ),
                                  const SizedBox(height: 16),
                                  _buildWeeklyWorkloadCard(
                                    palette: palette,
                                    primary: primary,
                                    pl: pl,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        _buildDayAnalyticsSideCard(
                          palette: palette,
                          primary: primary,
                          pl: pl,
                          dayPlannedMins: dayPlannedMins,
                          dayCompletedMins: dayCompletedMins,
                          dayCapacity: dayCapacity,
                        ),
                        const SizedBox(height: 14),
                        _buildDayScheduleCard(
                          palette: palette,
                          primary: primary,
                          pl: pl,
                          syl: syl,
                          allDayTasks: allDayTasks,
                          visibleDayTasks: visibleDayTasks,
                          dayCapacity: dayCapacity,
                        ),
                        const SizedBox(height: 14),
                        _buildWeeklyWorkloadCard(
                          palette: palette,
                          primary: primary,
                          pl: pl,
                        ),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFeasibilityCard({
    required AppPalette palette,
    required Color primary,
    required AppSettingsController s,
    required SyllabusController syl,
    required PlannerController pl,
    required PlanFeasibilityReport report,
    required bool isWide,
  }) {
    final Color statusColor = _feasibilityColor(report.statusLabel);
    final bool hasRoadmap = syl.roadmapByDay.isNotEmpty;

    final Widget titleCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Smart Study Planner',
              style: TextStyle(fontSize: 18.5, fontWeight: FontWeight.w800),
            ),
            _PlannerPill(
              label: 'Pace: ${report.statusLabel}',
              color: statusColor,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${s.examName} • ${report.daysUntilExam} days left (${report.studyDaysAvailable} study days) • ${_strategyLabel(pl.rules.strategy)}',
          style: TextStyle(fontSize: 12, color: palette.textSecondary),
        ),
      ],
    );

    final Widget actionButtons = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (hasRoadmap)
          FilledButton.tonalIcon(
            onPressed: _handleSyncRoadmap,
            icon: const Icon(Icons.sync_rounded, size: 17),
            label: const Text('Sync Roadmap'),
          ),
        OutlinedButton.icon(
          onPressed: _showTemplatesSheet,
          icon: const Icon(Icons.layers_rounded, size: 17),
          label: const Text('Templates'),
        ),
        OutlinedButton.icon(
          onPressed: _showPlanRulesDialog,
          icon: const Icon(Icons.tune_rounded, size: 17),
          label: const Text('Rules'),
        ),
        FilledButton.icon(
          onPressed: _handleAutoGenerate,
          icon: const Icon(Icons.auto_awesome_rounded, size: 17),
          label: const Text('Auto-Plan'),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isWide)
            Row(
              children: [
                Expanded(child: titleCol),
                const SizedBox(width: 12),
                actionButtons,
              ],
            )
          else ...[
            titleCol,
            const SizedBox(height: 12),
            actionButtons,
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _PlannerPill(
                label:
                    'Syllabus Left: ${_formatMinutes(report.remainingSyllabusMinutes)}',
                color: primary,
              ),
              _PlannerPill(
                label:
                    'Capacity: ${_formatMinutes(report.totalCapacityMinutes)}',
                color: AppStatusColors.info,
              ),
              _PlannerPill(
                label:
                    'Required Pace: ${_formatMinutes(report.requiredMinutesPerStudyDay)}/day',
                color: statusColor,
              ),
              _PlannerPill(
                label: report.surplusMinutes >= 0
                    ? 'Surplus: +${_formatMinutes(report.surplusMinutes)}'
                    : 'Deficit: ${_formatMinutes(report.surplusMinutes)}',
                color: report.surplusMinutes >= 0
                    ? AppStatusColors.success
                    : AppStatusColors.danger,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarRow({
    required AppPalette palette,
    required Color primary,
    required PlannerController pl,
    required AppSettingsController s,
    required bool isWide,
  }) {
    final Widget searchField = TextField(
      decoration: InputDecoration(
        hintText: 'Search planned sessions...',
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        isDense: true,
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => setState(() => _searchQuery = ''),
              )
            : null,
      ),
      onChanged: (v) => setState(() => _searchQuery = v),
    );

    final Widget controls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              icon: Icon(Icons.view_week_rounded, size: 16),
              label: Text('Strip'),
            ),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.calendar_month_rounded, size: 16),
              label: Text('Month'),
            ),
          ],
          selected: {_showMonthCalendar},
          onSelectionChanged: (sel) =>
              setState(() => _showMonthCalendar = sel.first),
        ),
        ActionChip(
          avatar: const Icon(Icons.today_rounded, size: 16),
          label: const Text('Today'),
          onPressed: () => _selectDate(pl.todayDate),
        ),
        ActionChip(
          avatar: const Icon(Icons.flag_rounded, size: 16),
          label: const Text('Exam Day'),
          onPressed: () => _selectDate(s.examDate),
        ),
      ],
    );

    if (isWide) {
      return Row(
        children: [
          SizedBox(width: 280, child: searchField),
          const SizedBox(width: 14),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: controls,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        searchField,
        const SizedBox(height: 10),
        controls,
      ],
    );
  }

  Widget _buildSearchResultsCard({
    required AppPalette palette,
    required Color primary,
    required List<PlannedTask> hits,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: primary.withAlpha(90)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Search Results (${hits.length})',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: primary,
            ),
          ),
          const SizedBox(height: 8),
          if (hits.isEmpty)
            Text(
              'No planned sessions match "$_searchQuery".',
              style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
            )
          else
            ...hits.take(6).map((t) {
              final DateTime d = keyToDate(t.dateKey);
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: t.color.withAlpha(32),
                  child: Icon(
                    t.isCompleted
                        ? Icons.check_rounded
                        : Icons.event_note_rounded,
                    size: 15,
                    color: t.color,
                  ),
                ),
                title: Text(
                  t.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${_formatNiceDate(d)} • ${t.subjectName} • ${_formatMinutes(t.durationMinutes)}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  _selectDate(d);
                  setState(() => _searchQuery = '');
                },
              );
            }),
        ],
      ),
    );
  }

  Widget _buildMonthCalendarCard({
    required AppPalette palette,
    required Color primary,
    required PlannerController pl,
    required DateTime examDate,
  }) {
    final DateTime firstOfMonth =
        DateTime(_calendarMonth.year, _calendarMonth.month, 1);
    final int daysInMonth =
        DateTime(_calendarMonth.year, _calendarMonth.month + 1, 0).day;
    final int leadingBlanks = firstOfMonth.weekday - 1;
    final String selectedKey = dateToKey(_selectedDate);
    final String examKey = dateToKey(examDate);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _calendarMonth = DateTime(
                      _calendarMonth.year,
                      _calendarMonth.month - 1,
                      1,
                    );
                  });
                },
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  '${_monthFull[_calendarMonth.month - 1]} ${_calendarMonth.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _calendarMonth = DateTime(
                      _calendarMonth.year,
                      _calendarMonth.month + 1,
                      1,
                    );
                  });
                },
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: _weekdayShorts
                .map(
                  (w) => Expanded(
                    child: Center(
                      child: Text(
                        w,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.08,
            ),
            itemCount: leadingBlanks + daysInMonth,
            itemBuilder: (context, index) {
              if (index < leadingBlanks) return const SizedBox.shrink();
              final int dayNum = index - leadingBlanks + 1;
              final DateTime date =
                  DateTime(_calendarMonth.year, _calendarMonth.month, dayNum);
              final String key = dateToKey(date);
              final bool isSelected = key == selectedKey;
              final bool isToday = key == pl.todayKey;
              final bool isExam = key == examKey;
              final List<PlannedTask> dayList = pl.tasksForDate(date);
              final int cap = pl.rules.usableMinutesForDate(date);
              final int planned = pl.plannedMinutesForDate(date);
              final bool overloaded = cap > 0 && planned > cap;

              return InkWell(
                onTap: () => _selectDate(date),
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? primary
                        : (isExam
                            ? AppStatusColors.danger.withAlpha(32)
                            : palette.surfaceAlt),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? primary
                          : (isExam
                              ? AppStatusColors.danger
                              : (isToday ? primary : palette.border)),
                      width: (isSelected || isToday || isExam) ? 1.8 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNum',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: isSelected
                              ? Colors.white
                              : (isExam
                                  ? AppStatusColors.danger
                                  : palette.textPrimary),
                        ),
                      ),
                      const SizedBox(height: 3),
                      if (isExam)
                        Text(
                          'EXAM',
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            color: isSelected
                                ? Colors.amberAccent
                                : AppStatusColors.danger,
                          ),
                        )
                      else if (dayList.isNotEmpty)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: dayList.take(3).map((t) {
                            return Container(
                              width: 5,
                              height: 5,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 1.2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? Colors.white
                                    : (overloaded
                                        ? AppStatusColors.danger
                                        : (t.isCompleted
                                            ? AppStatusColors.success
                                            : t.color)),
                              ),
                            );
                          }).toList(),
                        )
                      else if (cap == 0)
                        Text(
                          'Rest',
                          style: TextStyle(
                            fontSize: 8.5,
                            color: isSelected
                                ? Colors.white70
                                : palette.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOverdueBanner({
    required AppPalette palette,
    required int overdueCount,
    required PlannerController pl,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppStatusColors.danger.withAlpha(20),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppStatusColors.danger.withAlpha(90)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppStatusColors.danger,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$overdueCount Unfinished Past Session${overdueCount == 1 ? '' : 's'}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppStatusColors.danger,
                  ),
                ),
                Text(
                  'Redistribute them cleanly into your open upcoming study slots without overloading today.',
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppStatusColors.danger,
            ),
            onPressed: () {
              final int moved = pl.rescheduleOverdueTasks();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Rescheduled $moved overdue task(s) cleanly!'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.update_rounded, size: 18),
            label: const Text('Smart Reschedule'),
          ),
        ],
      ),
    );
  }

  Widget _buildDateStrip({
    required AppPalette palette,
    required Color primary,
    required PlannerController pl,
    required DateTime examDate,
  }) {
    final DateTime start = pl.todayDate.subtract(const Duration(days: 1));
    final String selectedKey = dateToKey(_selectedDate);
    final String examKey = dateToKey(examDate);

    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: 15,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final DateTime date = start.add(Duration(days: index));
          final String key = dateToKey(date);
          final bool isSelected = key == selectedKey;
          final bool isToday = key == pl.todayKey;
          final bool isExam = key == examKey;
          final int plannedMins = pl.plannedMinutesForDate(date);
          final int cap = pl.rules.usableMinutesForDate(date);
          final bool isRestDay = cap == 0;
          final bool overloaded = cap > 0 && plannedMins > cap;

          return SpringTapScale(
            onTap: () => _selectDate(date),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 74,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? primary
                    : (isExam
                        ? AppStatusColors.danger.withAlpha(24)
                        : palette.surface),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? primary
                      : (isExam
                          ? AppStatusColors.danger
                          : (isToday ? primary.withAlpha(150) : palette.border)),
                  width: (isSelected || isToday || isExam) ? 1.8 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isExam
                        ? 'EXAM'
                        : (isToday
                            ? 'TODAY'
                            : _weekdayShorts[date.weekday - 1]),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: isSelected
                          ? Colors.white.withAlpha(230)
                          : (isExam
                              ? AppStatusColors.danger
                              : (isToday ? primary : palette.textSecondary)),
                    ),
                  ),
                  Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? Colors.white : palette.textPrimary,
                    ),
                  ),
                  Text(
                    isRestDay
                        ? 'Rest'
                        : (plannedMins == 0
                            ? 'Open'
                            : _formatMinutes(plannedMins)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? Colors.white.withAlpha(235)
                          : (overloaded
                              ? AppStatusColors.danger
                              : (plannedMins > 0
                                  ? AppStatusColors.success
                                  : palette.textSecondary)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDayAnalyticsSideCard({
    required AppPalette palette,
    required Color primary,
    required PlannerController pl,
    required int dayPlannedMins,
    required int dayCompletedMins,
    required int dayCapacity,
  }) {
    final bool isRest = dayCapacity == 0;
    final bool overloaded = !isRest && dayPlannedMins > dayCapacity;
    final double loadFraction = isRest
        ? (dayPlannedMins > 0 ? 1.0 : 0.0)
        : (dayPlannedMins / dayCapacity).clamp(0.0, 1.0);
    final double doneFraction = dayPlannedMins == 0
        ? 0.0
        : (dayCompletedMins / dayPlannedMins).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LiquidWaveProgress(
                progress: doneFraction,
                color: AppStatusColors.success,
                size: 62,
                child: Text(
                  '${(doneFraction * 100).round()}%',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: doneFraction > 0.55
                        ? Colors.white
                        : palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Day Capacity & Progress',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isRest
                          ? 'Configured as a Rest / Buffer Day'
                          : '${_formatMinutes(dayCompletedMins)} done of ${_formatMinutes(dayPlannedMins)} planned',
                      style: TextStyle(fontSize: 12, color: palette.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: loadFraction,
            minHeight: 8,
            borderRadius: BorderRadius.circular(99),
            backgroundColor: (overloaded ? AppStatusColors.danger : primary)
                .withAlpha(28),
            valueColor: AlwaysStoppedAnimation<Color>(
              overloaded ? AppStatusColors.danger : primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            overloaded
                ? 'Over capacity by ${_formatMinutes(dayPlannedMins - dayCapacity)} — tap Lighten Day!'
                : (isRest
                    ? 'Take it easy today or do light revision.'
                    : 'Usable capacity: ${_formatMinutes(dayCapacity)}'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: overloaded ? FontWeight.w700 : FontWeight.w500,
              color: overloaded ? AppStatusColors.danger : palette.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () => _showTaskEditorDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Session / Pick Syllabus'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _handleLightenDay,
              icon: const Icon(Icons.spa_rounded, size: 17),
              label: const Text('Lighten Day (Low Energy)'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyWorkloadCard({
    required AppPalette palette,
    required Color primary,
    required PlannerController pl,
  }) {
    final DateTime start = pl.todayDate;
    final List<({DateTime date, int planned, int cap})> days = [];
    int maxMins = 120;
    for (int i = 0; i < 7; i++) {
      final DateTime d = start.add(Duration(days: i));
      final int planned = pl.plannedMinutesForDate(d);
      final int cap = pl.rules.usableMinutesForDate(d);
      if (planned > maxMins) maxMins = planned;
      if (cap > maxMins) maxMins = cap;
      days.add((date: d, planned: planned, cap: cap));
    }

    final String selectedKey = dateToKey(_selectedDate);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Next 7-Day Workload',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            'Tap any day bar to jump straight to it',
            style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: days.map((item) {
                final bool isSel = dateToKey(item.date) == selectedKey;
                final bool overloaded =
                    item.cap > 0 && item.planned > item.cap;
                final double barH = item.planned == 0
                    ? 6.0
                    : (74.0 * (item.planned / maxMins)).clamp(10.0, 74.0);
                final Color barCol = item.planned == 0
                    ? palette.border
                    : (overloaded
                        ? AppStatusColors.danger
                        : (isSel ? primary : primary.withAlpha(145)));

                return Expanded(
                  child: GestureDetector(
                    onTap: () => _selectDate(item.date),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          item.planned == 0
                              ? '0'
                              : '${(item.planned / 60).toStringAsFixed(1)}h',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight:
                                isSel ? FontWeight.w800 : FontWeight.w500,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: isSel ? 22 : 16,
                              height: barH,
                              decoration: BoxDecoration(
                                color: barCol,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _weekdayShorts[item.date.weekday - 1],
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                isSel ? FontWeight.w800 : FontWeight.w500,
                            color: isSel ? primary : palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayScheduleCard({
    required AppPalette palette,
    required Color primary,
    required PlannerController pl,
    required SyllabusController syl,
    required List<PlannedTask> allDayTasks,
    required List<PlannedTask> visibleDayTasks,
    required int dayCapacity,
  }) {
    final bool hasRoadmap = syl.roadmapByDay.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatNiceDate(_selectedDate),
                      style: const TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${allDayTasks.length} scheduled session${allDayTasks.length == 1 ? '' : 's'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (allDayTasks.isNotEmpty)
                PopupMenuButton<String>(
                  tooltip: 'Day Actions',
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (choice) {
                    if (choice == 'reflow') {
                      pl.reflowTimeSlotsForDate(_selectedDate);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Time slots neatly auto-reflowed!'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    } else if (choice == 'copyTomorrow') {
                      final DateTime tomorrow =
                          _selectedDate.add(const Duration(days: 1));
                      final int n =
                          pl.copyDayTasksToDate(_selectedDate, tomorrow);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Copied $n session(s) to next day!'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    } else if (choice == 'lighten') {
                      _handleLightenDay();
                    } else if (choice == 'clearPending') {
                      pl.clearPendingTasksForDate(_selectedDate);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'reflow',
                      child: Text('Auto-Reflow Time Slots'),
                    ),
                    PopupMenuItem(
                      value: 'copyTomorrow',
                      child: Text('Copy Full Day to Next Day'),
                    ),
                    PopupMenuItem(
                      value: 'lighten',
                      child: Text('Lighten Day (Move Extra Tasks)'),
                    ),
                    PopupMenuItem(
                      value: 'clearPending',
                      child: Text(
                        'Clear Pending Tasks',
                        style: TextStyle(color: AppStatusColors.danger),
                      ),
                    ),
                  ],
                ),
              FilledButton.tonalIcon(
                onPressed: () => _showTaskEditorDialog(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('All (${allDayTasks.length})'),
                  selected: _typeFilter == null,
                  onSelected: (_) => setState(() => _typeFilter = null),
                ),
                const SizedBox(width: 6),
                ...PlanTaskType.values.map((pt) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(_taskTypeLabel(pt)),
                      selected: _typeFilter == pt,
                      onSelected: (_) => setState(() => _typeFilter = pt),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (allDayTasks.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 18),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                children: [
                  Icon(
                    dayCapacity == 0
                        ? Icons.self_improvement_rounded
                        : Icons.event_available_rounded,
                    size: 40,
                    color: primary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    dayCapacity == 0
                        ? 'Rest & Recharge Day'
                        : 'No Sessions Planned Yet',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    dayCapacity == 0
                        ? 'Scheduled rest days protect memory retention. You can still apply a light revision block anytime.'
                        : 'Sync your Syllabus Roadmap, tap Auto-Plan, apply a 1-Tap Template, or add a custom session!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      if (hasRoadmap)
                        FilledButton.icon(
                          onPressed: _handleSyncRoadmap,
                          icon: const Icon(Icons.sync_rounded, size: 17),
                          label: const Text('Sync Syllabus Roadmap'),
                        ),
                      FilledButton.tonalIcon(
                        onPressed: _showTemplatesSheet,
                        icon: const Icon(Icons.layers_rounded, size: 17),
                        label: const Text('Apply Template'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _showTaskEditorDialog(),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Add Session'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else if (visibleDayTasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  'No ${_taskTypeLabel(_typeFilter!)} sessions on this day.',
                  style: TextStyle(color: palette.textSecondary),
                ),
              ),
            )
          else
            ...List.generate(visibleDayTasks.length, (index) {
              final PlannedTask task = visibleDayTasks[index];
              final Color typeColor = _taskTypeColor(task.taskType, task.color);
              final bool isChecklistOpen =
                  _expandedChecklistTaskIds.contains(task.id);

              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == visibleDayTasks.length - 1 ? 0 : 12,
                ),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.surfaceAlt,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: task.isCompleted
                          ? AppStatusColors.success.withAlpha(90)
                          : (task.priority == TaskPriority.high
                              ? AppStatusColors.danger.withAlpha(80)
                              : palette.border),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () => pl.toggleTaskCompletion(
                              task.id,
                              syllabus: widget.syllabus,
                            ),
                            borderRadius: BorderRadius.circular(99),
                            child: Padding(
                              padding: const EdgeInsets.only(top: 2, right: 10),
                              child: Icon(
                                task.isCompleted
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: task.isCompleted
                                    ? AppStatusColors.success
                                    : palette.textSecondary,
                                size: 24,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _PlannerPill(
                                      label: task.subjectName,
                                      color: task.color,
                                    ),
                                    _PlannerPill(
                                      label: _taskTypeLabel(task.taskType),
                                      color: typeColor,
                                    ),
                                    _PlannerPill(
                                      label: _priorityLabel(task.priority),
                                      color: _priorityColor(task.priority),
                                    ),
                                    _PlannerPill(
                                      label:
                                          '${task.timeSlot} • ${_formatMinutes(task.durationMinutes)}',
                                      color: palette.textSecondary,
                                    ),
                                    if (task.checklist.isNotEmpty)
                                      _PlannerPill(
                                        label:
                                            '${task.completedChecklistCount}/${task.checklist.length} steps',
                                        color: AppStatusColors.success,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  task.title,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    decoration: task.isCompleted
                                        ? TextDecoration.lineThrough
                                        : TextDecoration.none,
                                    color: task.isCompleted
                                        ? palette.textSecondary
                                        : null,
                                  ),
                                ),
                                if (task.chapterTitle.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    task.chapterTitle,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ],
                                if (task.notes.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    task.notes,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Column(
                            children: [
                              if (!task.isCompleted)
                                IconButton.filledTonal(
                                  tooltip: 'Focus in Study Mode',
                                  onPressed: () => _launchTaskInStudyMode(task),
                                  icon: const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 19,
                                  ),
                                ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Session Checklist',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      setState(() {
                                        if (isChecklistOpen) {
                                          _expandedChecklistTaskIds
                                              .remove(task.id);
                                        } else {
                                          _expandedChecklistTaskIds
                                              .add(task.id);
                                        }
                                      });
                                    },
                                    icon: Icon(
                                      isChecklistOpen
                                          ? Icons.expand_less_rounded
                                          : Icons.checklist_rounded,
                                      size: 19,
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    onSelected: (choice) {
                                      if (choice == 'edit') {
                                        _showTaskEditorDialog(existing: task);
                                      } else if (choice == 'moveUp') {
                                        pl.reorderTaskOnDate(
                                            _selectedDate, task.id, true);
                                      } else if (choice == 'moveDown') {
                                        pl.reorderTaskOnDate(
                                            _selectedDate, task.id, false);
                                      } else if (choice == 'nextDay') {
                                        pl.moveTaskToNextStudyDay(task.id);
                                      } else if (choice == 'duplicate') {
                                        pl.duplicateTaskToDate(
                                          task.id,
                                          _selectedDate
                                              .add(const Duration(days: 1)),
                                        );
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                                'Duplicated session to next day!'),
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      } else if (choice == 'delete') {
                                        pl.deleteTask(task.id);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'moveUp',
                                        child: Text('Move Earlier'),
                                      ),
                                      PopupMenuItem(
                                        value: 'moveDown',
                                        child: Text('Move Later'),
                                      ),
                                      PopupMenuItem(
                                        value: 'nextDay',
                                        child: Text('Move to Next Study Day'),
                                      ),
                                      PopupMenuItem(
                                        value: 'duplicate',
                                        child: Text('Duplicate to Next Day'),
                                      ),
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Edit Session'),
                                      ),
                                      PopupMenuItem(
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

                      if (isChecklistOpen) ...[
                        const Divider(height: 18),
                        if (task.checklist.isEmpty)
                          Text(
                            'Break this session into concrete steps (e.g., Read theory, Solve 15 PYQs).',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textSecondary,
                            ),
                          )
                        else
                          ...task.checklist.map(
                            (step) => Row(
                              children: [
                                Checkbox(
                                  visualDensity: VisualDensity.compact,
                                  value: step.isDone,
                                  onChanged: (_) => pl.toggleChecklistItem(
                                    task.id,
                                    step.id,
                                    syllabus: widget.syllabus,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    step.title,
                                    style: TextStyle(
                                      fontSize: 13,
                                      decoration: step.isDone
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: step.isDone
                                          ? palette.textSecondary
                                          : null,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => _showAddChecklistDialog(task),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text('Add Step'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _PlannerTaskEditorDialog extends StatefulWidget {
  final PlannerController planner;
  final SyllabusController syllabus;
  final DateTime initialDate;
  final PlannedTask? existing;

  const _PlannerTaskEditorDialog({
    required this.planner,
    required this.syllabus,
    required this.initialDate,
    this.existing,
  });

  @override
  State<_PlannerTaskEditorDialog> createState() =>
      _PlannerTaskEditorDialogState();
}

class _PlannerTaskEditorDialogState extends State<_PlannerTaskEditorDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _chapterCtrl;
  late final TextEditingController _timeSlotCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _stepsCtrl;

  late DateTime _chosenDate;
  late String _subjectName;
  late int _durationMins;
  late int _colorIndex;
  late PlanTaskType _taskType;
  late TaskPriority _priority;

  String? _linkedSubjectId;
  String? _linkedChapterId;
  String? _linkedTopicId;

  static const List<String> _monthShorts = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  void initState() {
    super.initState();
    final PlannedTask? ex = widget.existing;
    final List<SubjectItem> subs = widget.syllabus.subjects;

    _chosenDate = widget.initialDate;
    _subjectName =
        ex?.subjectName ?? (subs.isNotEmpty ? subs.first.name : 'General');
    _durationMins = ex?.durationMinutes ?? 60;
    _colorIndex =
        ex?.colorIndex ?? (subs.isNotEmpty ? subs.first.colorIndex : 0);
    _taskType = ex?.taskType ?? PlanTaskType.study;
    _priority = ex?.priority ?? TaskPriority.medium;
    _linkedSubjectId = ex?.subjectId;
    _linkedChapterId = ex?.chapterId;
    _linkedTopicId = ex?.topicId;

    final String defaultSlot = formatClockFromMinutes(
      widget.planner.rules.startHour * 60 +
          widget.planner.plannedMinutesForDate(_chosenDate),
    );

    _titleCtrl = TextEditingController(text: ex?.title ?? '');
    _chapterCtrl = TextEditingController(text: ex?.chapterTitle ?? '');
    _timeSlotCtrl = TextEditingController(text: ex?.timeSlot ?? defaultSlot);
    _notesCtrl = TextEditingController(text: ex?.notes ?? '');
    _stepsCtrl = TextEditingController(
      text: ex != null ? ex.checklist.map((c) => c.title).join(', ') : '',
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _chapterCtrl.dispose();
    _timeSlotCtrl.dispose();
    _notesCtrl.dispose();
    _stepsCtrl.dispose();
    super.dispose();
  }

  String _formatMins(int mins) {
    final int h = mins ~/ 60;
    final int m = mins % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  Future<void> _pickFromSyllabus() async {
    final List<({SubjectItem sub, ChapterItem ch, TopicItem top})> allTopics =
        [];
    for (final SubjectItem s in widget.syllabus.subjects) {
      for (final ChapterItem c in s.chapters) {
        for (final TopicItem t in c.topics) {
          allTopics.add((sub: s, ch: c, top: t));
        }
      }
    }

    if (allTopics.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add subjects & topics in the Syllabus tab first!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final selected =
        await showDialog<({SubjectItem sub, ChapterItem ch, TopicItem top})>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pick Topic From Syllabus'),
        content: SizedBox(
          width: 440,
          height: 380,
          child: ListView.separated(
            itemCount: allTopics.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final item = allTopics[i];
              return ListTile(
                dense: true,
                leading: Icon(item.sub.icon, color: item.sub.color, size: 20),
                title: Text(
                  item.top.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${item.sub.name} • ${item.ch.title} • ${_formatMins(item.top.estimatedMinutes)}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: item.top.status == TopicStatus.completed
                    ? const Icon(Icons.check_circle,
                        color: AppStatusColors.success, size: 18)
                    : null,
                onTap: () => Navigator.pop(ctx, item),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );

    if (selected != null && mounted) {
      setState(() {
        _subjectName = selected.sub.name;
        _colorIndex = selected.sub.colorIndex;
        _titleCtrl.text = selected.top.title;
        _chapterCtrl.text = selected.ch.title;
        _durationMins = selected.top.estimatedMinutes.clamp(15, 240);
        _priority = (selected.top.isWeak ||
                selected.top.difficulty == DifficultyLevel.hard)
            ? TaskPriority.high
            : TaskPriority.medium;
        _linkedSubjectId = selected.sub.id;
        _linkedChapterId = selected.ch.id;
        _linkedTopicId = selected.top.id;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<SubjectItem> subjects = widget.syllabus.subjects;

    return AlertDialog(
      title: Text(
        widget.existing == null ? 'Add Planned Session' : 'Edit Session',
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (subjects.isNotEmpty) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: _pickFromSyllabus,
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: const Text('Pick Exact Topic From Syllabus'),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _titleCtrl,
                autofocus: widget.existing == null,
                decoration: const InputDecoration(
                  labelText: 'Session / Topic Title *',
                  hintText: 'e.g., Electrostatics Numericals, Mock Test 1',
                ),
              ),
              const SizedBox(height: 12),
              if (subjects.isNotEmpty) ...[
                const Text(
                  'Quick Pick Subject',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: subjects.map((sub) {
                    final bool sel = _subjectName == sub.name;
                    return ChoiceChip(
                      label: Text(sub.name),
                      selected: sel,
                      onSelected: (_) {
                        setState(() {
                          _subjectName = sub.name;
                          _colorIndex = sub.colorIndex;
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _chapterCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Chapter / Subtitle',
                        hintText: 'Optional',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 125,
                    child: TextField(
                      controller: _timeSlotCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Time Slot',
                        hintText: '09:00 AM',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_rounded),
                title: const Text(
                  'Scheduled Date',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${_chosenDate.day} ${_monthShorts[_chosenDate.month - 1]} ${_chosenDate.year}',
                ),
                trailing: OutlinedButton(
                  onPressed: () async {
                    final DateTime? picked = await showDatePicker(
                      context: context,
                      initialDate: _chosenDate,
                      firstDate: widget.planner.todayDate
                          .subtract(const Duration(days: 30)),
                      lastDate: widget.planner.todayDate
                          .add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setState(() => _chosenDate = picked);
                    }
                  },
                  child: const Text('Pick'),
                ),
              ),
              const Text(
                'Session Type',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: PlanTaskType.values.map((pt) {
                  final String label = switch (pt) {
                    PlanTaskType.study => 'Study',
                    PlanTaskType.revision => 'Revision',
                    PlanTaskType.practice => 'Practice',
                    PlanTaskType.mockTest => 'Mock Test',
                  };
                  return ChoiceChip(
                    label: Text(label),
                    selected: _taskType == pt,
                    onSelected: (_) => setState(() => _taskType = pt),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              const Text(
                'Priority',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: TaskPriority.values.map((p) {
                  final String label = switch (p) {
                    TaskPriority.high => 'High',
                    TaskPriority.medium => 'Medium',
                    TaskPriority.low => 'Low',
                  };
                  return ChoiceChip(
                    label: Text(label),
                    selected: _priority == p,
                    onSelected: (_) => setState(() => _priority = p),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Duration',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    _formatMins(_durationMins),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              Slider(
                value: _durationMins.toDouble().clamp(15.0, 240.0),
                min: 15,
                max: 240,
                divisions: 15,
                onChanged: (v) => setState(() => _durationMins = v.round()),
              ),
              TextField(
                controller: _stepsCtrl,
                decoration: const InputDecoration(
                  labelText: 'Mini Checklist Steps (Optional, comma-separated)',
                  hintText: 'e.g., Read theory, Solve 10 PYQs, Revise formulas',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Session Goal / Notes (Optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final String cleanTitle = _titleCtrl.text.trim();
            if (cleanTitle.isEmpty) return;

            final List<String> parsedSteps = _stepsCtrl.text
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList();

            final String slot = _timeSlotCtrl.text.trim().isEmpty
                ? '09:00 AM'
                : _timeSlotCtrl.text.trim();

            if (widget.existing == null) {
              widget.planner.addTask(
                date: _chosenDate,
                timeSlot: slot,
                subjectName: _subjectName,
                chapterTitle: _chapterCtrl.text,
                title: cleanTitle,
                durationMinutes: _durationMins,
                colorIndex: _colorIndex,
                taskType: _taskType,
                priority: _priority,
                checklistItems: parsedSteps,
                notes: _notesCtrl.text,
                subjectId: _linkedSubjectId,
                chapterId: _linkedChapterId,
                topicId: _linkedTopicId,
              );
            } else {
              final List<TaskSubItem> existingChecks =
                  widget.existing!.checklist;
              final List<TaskSubItem> updatedChecks = [];
              for (int i = 0; i < parsedSteps.length; i++) {
                final String stepTitle = parsedSteps[i];
                final bool prevDone = i < existingChecks.length &&
                    existingChecks[i].title == stepTitle &&
                    existingChecks[i].isDone;
                updatedChecks.add(
                  TaskSubItem(
                    id: 'sub_${DateTime.now().microsecondsSinceEpoch}_$i',
                    title: stepTitle,
                    isDone: prevDone,
                  ),
                );
              }

              widget.planner.updateTask(
                taskId: widget.existing!.id,
                date: _chosenDate,
                timeSlot: slot,
                subjectName: _subjectName,
                chapterTitle: _chapterCtrl.text,
                title: cleanTitle,
                durationMinutes: _durationMins,
                colorIndex: _colorIndex,
                taskType: _taskType,
                priority: _priority,
                checklist: updatedChecks,
                notes: _notesCtrl.text,
                subjectId: _linkedSubjectId,
                chapterId: _linkedChapterId,
                topicId: _linkedTopicId,
              );
            }
            Navigator.pop(context, _chosenDate);
          },
          child: Text(widget.existing == null ? 'Add Session' : 'Save'),
        ),
      ],
    );
  }
}

class _PlannerPill extends StatelessWidget {
  final String label;
  final Color color;

  const _PlannerPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(99),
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
