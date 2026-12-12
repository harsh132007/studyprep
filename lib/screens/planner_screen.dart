import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  static const List<Color> _weekSpectrum = [
    Color(0xFF6366F1),
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFF97316),
    Color(0xFFEC4899),
    Color(0xFF8B5CF6),
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.planner.todayDate;
    _calendarMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);
  }

  void _selectDate(DateTime date) {
    HapticFeedback.selectionClick();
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

  // ---- UNIFIED GLASS & GRADIENT HELPERS ----

  BoxDecoration _glassCardDecoration({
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
        color: isDark ? accent.withAlpha(86) : accent.withAlpha(60),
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

  Widget _gradientIconBadge(IconData icon, Color start, Color end) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [start, end],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: start.withAlpha(80),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 19),
    );
  }

  /// High-contrast glowing pill (fixes washed-out white-on-lavender ChoiceChip).
  Widget _filterPill({
    required String label,
    required bool selected,
    required Color color,
    required bool isDark,
    IconData? icon,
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
                  : Colors.white.withAlpha(212)),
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
                size: 15,
                color: selected
                    ? Colors.white
                    : (isDark ? Colors.white70 : color),
              ),
              const SizedBox(width: 5),
            ] else if (selected) ...[
              const Icon(Icons.check_rounded, size: 15, color: Colors.white),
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
        final bool isDark = s.isDarkOrAmoled;
        final Color primary = s.accentColor;
        final Color secondary = s.secondaryColor;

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

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [
                      Color.lerp(const Color(0xFF0A0F24), primary, 0.14) ??
                          const Color(0xFF0A0F24),
                      const Color(0xFF080C1D),
                      Color.lerp(const Color(0xFF0A0F24), secondary, 0.12) ??
                          const Color(0xFF0A0F24),
                    ]
                  : [
                      Color.lerp(const Color(0xFFEEF2FF), primary, 0.10) ??
                          const Color(0xFFEEF2FF),
                      const Color(0xFFF9F5FF),
                      Color.lerp(const Color(0xFFECFDF5), secondary, 0.10) ??
                          const Color(0xFFECFDF5),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: LayoutBuilder(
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
                        // 1. VIBRANT AURORA PLANNER HERO BANNER
                        StaggeredEntrance(
                          delayMs: 0,
                          child: _buildHeroFeasibilityBanner(
                            palette: palette,
                            primary: primary,
                            secondary: secondary,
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

                        // 2. FLOATING GLASS SEARCH + CUSTOM VIEW TOGGLE
                        StaggeredEntrance(
                          delayMs: 90,
                          child: _buildToolbarRow(
                            palette: palette,
                            primary: primary,
                            isDark: isDark,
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
                            isDark: isDark,
                            hits: searchHits,
                          ),
                          const SizedBox(height: 16),
                        ],

                        // 3. DATE STRIP OR FULL MONTH CALENDAR
                        if (_showMonthCalendar)
                          _buildMonthCalendarCard(
                            palette: palette,
                            primary: primary,
                            isDark: isDark,
                            pl: pl,
                            examDate: s.examDate,
                          )
                        else
                          _buildDateStrip(
                            palette: palette,
                            primary: primary,
                            isDark: isDark,
                            pl: pl,
                            examDate: s.examDate,
                          ),
                        const SizedBox(height: 16),

                        // 4. MAIN WORKSPACE
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 7,
                                child: _buildDayScheduleCard(
                                  palette: palette,
                                  primary: primary,
                                  isDark: isDark,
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
                                      secondary: secondary,
                                      isDark: isDark,
                                      pl: pl,
                                      dayPlannedMins: dayPlannedMins,
                                      dayCompletedMins: dayCompletedMins,
                                      dayCapacity: dayCapacity,
                                    ),
                                    const SizedBox(height: 16),
                                    _buildWeeklyWorkloadCard(
                                      palette: palette,
                                      primary: primary,
                                      isDark: isDark,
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
                            secondary: secondary,
                            isDark: isDark,
                            pl: pl,
                            dayPlannedMins: dayPlannedMins,
                            dayCompletedMins: dayCompletedMins,
                            dayCapacity: dayCapacity,
                          ),
                          const SizedBox(height: 14),
                          _buildDayScheduleCard(
                            palette: palette,
                            primary: primary,
                            isDark: isDark,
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
                            isDark: isDark,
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
          ),
        );
      },
    );
  }

  // ---- VIBRANT AURORA PLANNER HERO BANNER ----

  Widget _buildHeroFeasibilityBanner({
    required AppPalette palette,
    required Color primary,
    required Color secondary,
    required AppSettingsController s,
    required SyllabusController syl,
    required PlannerController pl,
    required PlanFeasibilityReport report,
    required bool isWide,
  }) {
    final bool hasRoadmap = syl.roadmapByDay.isNotEmpty;
    final Color mid =
        Color.lerp(primary, AppStatusColors.violet, 0.52) ?? primary;
    final Color endCol =
        Color.lerp(AppStatusColors.pink, secondary, 0.48) ?? secondary;

    Widget heroPill(IconData icon, String text, {Color? iconColor}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(36),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white.withAlpha(72)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: iconColor ?? Colors.amberAccent),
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

    final Widget headerCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            heroPill(Icons.speed_rounded, 'Pace: ${report.statusLabel}'),
            heroPill(
              Icons.event_rounded,
              '${s.examName} • ${report.daysUntilExam}d left',
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'Smart Study Planner',
          style: TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '${report.studyDaysAvailable} study days • ${_strategyLabel(pl.rules.strategy)}',
          style: TextStyle(
            fontSize: 12.5,
            color: Colors.white.withAlpha(225),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );

    final Widget actionButtons = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        SpringTapScale(
          child: ElevatedButton.icon(
            onPressed: _handleAutoGenerate,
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
            label: const Text(
              'Auto-Plan',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        if (hasRoadmap)
          SpringTapScale(
            child: OutlinedButton.icon(
              onPressed: _handleSyncRoadmap,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.white.withAlpha(32),
                side: BorderSide(color: Colors.white.withAlpha(155)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.sync_rounded, size: 17),
              label: const Text(
                'Sync Roadmap',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        SpringTapScale(
          child: OutlinedButton.icon(
            onPressed: _showTemplatesSheet,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withAlpha(24),
              side: BorderSide(color: Colors.white.withAlpha(135)),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.layers_rounded, size: 16),
            label: const Text('Templates'),
          ),
        ),
        SpringTapScale(
          child: OutlinedButton.icon(
            onPressed: _showPlanRulesDialog,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withAlpha(24),
              side: BorderSide(color: Colors.white.withAlpha(135)),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.tune_rounded, size: 16),
            label: const Text('Rules'),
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
                color: primary.withAlpha(82),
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
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isWide)
                      Row(
                        children: [
                          Expanded(child: headerCol),
                          const SizedBox(width: 16),
                          actionButtons,
                        ],
                      )
                    else ...[
                      headerCol,
                      const SizedBox(height: 14),
                      actionButtons,
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        heroPill(
                          Icons.menu_book_rounded,
                          'Syllabus Left: ${_formatMinutes(report.remainingSyllabusMinutes)}',
                        ),
                        heroPill(
                          Icons.battery_charging_full_rounded,
                          'Capacity: ${_formatMinutes(report.totalCapacityMinutes)}',
                        ),
                        heroPill(
                          Icons.bolt_rounded,
                          'Pace: ${_formatMinutes(report.requiredMinutesPerStudyDay)}/day',
                        ),
                        heroPill(
                          report.surplusMinutes >= 0
                              ? Icons.trending_up_rounded
                              : Icons.warning_amber_rounded,
                          report.surplusMinutes >= 0
                              ? 'Surplus: +${_formatMinutes(report.surplusMinutes)}'
                              : 'Deficit: ${_formatMinutes(report.surplusMinutes)}',
                          iconColor: report.surplusMinutes >= 0
                              ? Colors.greenAccent
                              : Colors.amberAccent,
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

  Widget _buildToolbarRow({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required PlannerController pl,
    required AppSettingsController s,
    required bool isWide,
  }) {
    final Widget searchField = TextField(
      decoration: InputDecoration(
        hintText: 'Search planned sessions...',
        prefixIcon: Icon(Icons.search_rounded, size: 20, color: primary),
        isDense: true,
        filled: true,
        fillColor: isDark
            ? Colors.white.withAlpha(14)
            : Colors.white.withAlpha(220),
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
        // Custom accent-matched Strip / Month toggle
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withAlpha(14)
                : Colors.white.withAlpha(212),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: primary.withAlpha(55)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _miniSegmentTab(
                label: 'Strip',
                icon: Icons.view_week_rounded,
                selected: !_showMonthCalendar,
                primary: primary,
                isDark: isDark,
                onTap: () => setState(() => _showMonthCalendar = false),
              ),
              const SizedBox(width: 3),
              _miniSegmentTab(
                label: 'Month',
                icon: Icons.calendar_month_rounded,
                selected: _showMonthCalendar,
                primary: primary,
                isDark: isDark,
                onTap: () => setState(() => _showMonthCalendar = true),
              ),
            ],
          ),
        ),
        _filterPill(
          label: 'Today',
          icon: Icons.today_rounded,
          selected: dateToKey(_selectedDate) == pl.todayKey,
          color: primary,
          isDark: isDark,
          onTap: () => _selectDate(pl.todayDate),
        ),
        _filterPill(
          label: 'Exam Day',
          icon: Icons.flag_rounded,
          selected: dateToKey(_selectedDate) == dateToKey(s.examDate),
          color: AppStatusColors.danger,
          isDark: isDark,
          onTap: () => _selectDate(s.examDate),
        ),
      ],
    );

    if (isWide) {
      return Row(
        children: [
          SizedBox(width: 290, child: searchField),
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

  Widget _miniSegmentTab({
    required String label,
    required IconData icon,
    required bool selected,
    required Color primary,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return SpringTapScale(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          gradient: selected
              ? LinearGradient(colors: [primary, AppStatusColors.violet])
              : null,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF475569)),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                color: selected
                    ? Colors.white
                    : (isDark ? Colors.white70 : const Color(0xFF334155)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResultsCard({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required List<PlannedTask> hits,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: _glassCardDecoration(
        palette: palette,
        accent: primary,
        isDark: isDark,
        radius: 18,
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
    required bool isDark,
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
      decoration: _glassCardDecoration(
        palette: palette,
        accent: primary,
        isDark: isDark,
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
              mainAxisSpacing: 5,
              crossAxisSpacing: 5,
              childAspectRatio: 0.84,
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

              return SpringTapScale(
                onTap: () => _selectDate(date),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    gradient: isSelected
                        ? LinearGradient(
                            colors: [primary, AppStatusColors.violet],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : null,
                    color: isSelected
                        ? null
                        : (isExam
                            ? AppStatusColors.danger.withAlpha(32)
                            : (isDark
                                ? Colors.white.withAlpha(10)
                                : Colors.white.withAlpha(190))),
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
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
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
        gradient: LinearGradient(
          colors: [
            AppStatusColors.danger.withAlpha(32),
            AppStatusColors.warning.withAlpha(20),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppStatusColors.danger.withAlpha(110)),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final bool stackBtn = c.maxWidth < 480;
          final Widget btn = SpringTapScale(
            child: FilledButton.icon(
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
          );
          final Widget infoRow = Row(
            children: [
              _gradientIconBadge(
                Icons.warning_amber_rounded,
                AppStatusColors.danger,
                AppStatusColors.warning,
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
                        fontWeight: FontWeight.w800,
                        color: AppStatusColors.danger,
                      ),
                    ),
                    Text(
                      'Redistribute them cleanly into your open upcoming study slots.',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (!stackBtn) ...[
                const SizedBox(width: 10),
                btn,
              ],
            ],
          );
          if (!stackBtn) return infoRow;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              infoRow,
              const SizedBox(height: 10),
              btn,
            ],
          );
        },
      ),
    );
  }

  Widget _buildDateStrip({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required PlannerController pl,
    required DateTime examDate,
  }) {
    final DateTime start = pl.todayDate.subtract(const Duration(days: 1));
    final String selectedKey = dateToKey(_selectedDate);
    final String examKey = dateToKey(examDate);

    return SizedBox(
      height: 92,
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
              duration: const Duration(milliseconds: 200),
              width: 76,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? LinearGradient(
                        colors: [primary, AppStatusColors.violet],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: isSelected
                    ? null
                    : (isExam
                        ? AppStatusColors.danger.withAlpha(28)
                        : (isDark
                            ? const Color(0xCC121A34)
                            : Colors.white.withAlpha(224))),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected
                      ? primary
                      : (isExam
                          ? AppStatusColors.danger
                          : (isToday
                              ? primary.withAlpha(165)
                              : primary.withAlpha(42))),
                  width: (isSelected || isToday || isExam) ? 1.8 : 1.1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: primary.withAlpha(95),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ]
                    : null,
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
                          ? Colors.white.withAlpha(235)
                          : (isExam
                              ? AppStatusColors.danger
                              : (isToday ? primary : palette.textSecondary)),
                    ),
                  ),
                  Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: isSelected ? Colors.white : palette.textPrimary,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.white.withAlpha(36)
                          : (plannedMins > 0
                              ? (overloaded
                                      ? AppStatusColors.danger
                                      : AppStatusColors.success)
                                  .withAlpha(24)
                              : Colors.transparent),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      isRestDay
                          ? 'Rest'
                          : (plannedMins == 0
                              ? 'Open'
                              : _formatMinutes(plannedMins)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.8,
                        fontWeight: FontWeight.w800,
                        color: isSelected
                            ? Colors.white
                            : (overloaded
                                ? AppStatusColors.danger
                                : (plannedMins > 0
                                    ? AppStatusColors.success
                                    : palette.textSecondary)),
                      ),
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
    required Color secondary,
    required bool isDark,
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
      decoration: _glassCardDecoration(
        palette: palette,
        accent: AppStatusColors.success,
        isDark: isDark,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LiquidWaveProgress(
                progress: doneFraction,
                color: AppStatusColors.success,
                size: 66,
                child: AnimatedCounterText(
                  value: (doneFraction * 100).round(),
                  formatter: (v) => '${v.round()}%',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: doneFraction > 0.55
                        ? Colors.white
                        : palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Day Capacity & Progress',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isRest
                          ? 'Configured as a Rest / Buffer Day'
                          : '${_formatMinutes(dayCompletedMins)} done of ${_formatMinutes(dayPlannedMins)} planned',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      overloaded
                          ? 'Over capacity by ${_formatMinutes(dayPlannedMins - dayCapacity)}'
                          : (isRest
                              ? 'Take it easy today'
                              : 'Usable budget: ${_formatMinutes(dayCapacity)}'),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: overloaded
                            ? AppStatusColors.danger
                            : AppStatusColors.success,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: loadFraction),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (_, val, __) => LinearProgressIndicator(
                value: val,
                minHeight: 9,
                backgroundColor: (overloaded ? AppStatusColors.danger : primary)
                    .withAlpha(28),
                valueColor: AlwaysStoppedAnimation<Color>(
                  overloaded ? AppStatusColors.danger : primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SpringTapScale(
                  onTap: () => _showTaskEditorDialog(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [primary, AppStatusColors.violet],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withAlpha(78),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_rounded, color: Colors.white, size: 18),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Add Session',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SpringTapScale(
                  onTap: _handleLightenDay,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppStatusColors.success.withAlpha(26),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppStatusColors.success.withAlpha(90),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.spa_rounded,
                          color: AppStatusColors.success,
                          size: 17,
                        ),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Lighten Day',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppStatusColors.success,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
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
        ],
      ),
    );
  }

  Widget _buildWeeklyWorkloadCard({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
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
      decoration: _glassCardDecoration(
        palette: palette,
        accent: AppStatusColors.violet,
        isDark: isDark,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _gradientIconBadge(
                Icons.bar_chart_rounded,
                AppStatusColors.violet,
                AppStatusColors.pink,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Next 7-Day Workload',
                      style:
                          TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Tap any day bar to jump straight to it',
                      style:
                          TextStyle(fontSize: 11.5, color: palette.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 132,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(days.length, (i) {
                final item = days[i];
                final bool isSel = dateToKey(item.date) == selectedKey;
                final bool overloaded =
                    item.cap > 0 && item.planned > item.cap;
                final Color dayColor = overloaded
                    ? AppStatusColors.danger
                    : _weekSpectrum[i % _weekSpectrum.length];
                final double barH = item.planned == 0
                    ? 10.0
                    : (78.0 * (item.planned / maxMins)).clamp(14.0, 78.0);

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
                            fontSize: 9.8,
                            fontWeight:
                                isSel ? FontWeight.w800 : FontWeight.w600,
                            color: isSel ? dayColor : palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Stack(
                              alignment: Alignment.bottomCenter,
                              children: [
                                Container(
                                  width: isSel ? 24 : 18,
                                  height: 78,
                                  decoration: BoxDecoration(
                                    color:
                                        dayColor.withAlpha(isDark ? 34 : 24),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                ),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 260),
                                  curve: Curves.easeOutCubic,
                                  width: isSel ? 24 : 18,
                                  height: barH,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: item.planned == 0
                                          ? [
                                              dayColor.withAlpha(70),
                                              dayColor.withAlpha(42),
                                            ]
                                          : [
                                              dayColor,
                                              Color.lerp(
                                                    dayColor,
                                                    Colors.white,
                                                    0.28,
                                                  ) ??
                                                  dayColor,
                                            ],
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                    ),
                                    borderRadius: BorderRadius.circular(9),
                                    border: isSel
                                        ? Border.all(
                                            color: dayColor,
                                            width: 1.8,
                                          )
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _weekdayShorts[item.date.weekday - 1],
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                isSel ? FontWeight.w800 : FontWeight.w600,
                            color: isSel ? dayColor : palette.textSecondary,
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
    );
  }

  Widget _buildDayScheduleCard({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required PlannerController pl,
    required SyllabusController syl,
    required List<PlannedTask> allDayTasks,
    required List<PlannedTask> visibleDayTasks,
    required int dayCapacity,
  }) {
    final bool hasRoadmap = syl.roadmapByDay.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _glassCardDecoration(
        palette: palette,
        accent: primary,
        isDark: isDark,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _gradientIconBadge(
                Icons.event_note_rounded,
                primary,
                AppStatusColors.info,
              ),
              const SizedBox(width: 12),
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
              SpringTapScale(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _showTaskEditorDialog(),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Add'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // High-Contrast Glowing Type Filter Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterPill(
                  label: 'All (${allDayTasks.length})',
                  selected: _typeFilter == null,
                  color: primary,
                  isDark: isDark,
                  onTap: () => setState(() => _typeFilter = null),
                ),
                const SizedBox(width: 7),
                ...PlanTaskType.values.map((pt) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: _filterPill(
                      label: _taskTypeLabel(pt),
                      selected: _typeFilter == pt,
                      color: _taskTypeColor(pt, primary),
                      isDark: isDark,
                      onTap: () => setState(() => _typeFilter = pt),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (allDayTasks.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    primary.withAlpha(isDark ? 34 : 20),
                    AppStatusColors.pink.withAlpha(isDark ? 24 : 16),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: primary.withAlpha(65)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [primary, AppStatusColors.pink],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withAlpha(80),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Icon(
                      dayCapacity == 0
                          ? Icons.self_improvement_rounded
                          : Icons.event_available_rounded,
                      size: 28,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    dayCapacity == 0
                        ? 'Rest & Recharge Day'
                        : 'No Sessions Planned Yet',
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    dayCapacity == 0
                        ? 'Scheduled rest days protect memory retention. You can still apply a light revision block anytime.'
                        : 'Sync your Syllabus Roadmap, tap Auto-Plan, apply a 1-Tap Template, or add a custom session!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.8,
                      color: palette.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      if (hasRoadmap)
                        SpringTapScale(
                          child: FilledButton.icon(
                            onPressed: _handleSyncRoadmap,
                            icon: const Icon(Icons.sync_rounded, size: 17),
                            label: const Text('Sync Syllabus Roadmap'),
                          ),
                        ),
                      SpringTapScale(
                        child: FilledButton.tonalIcon(
                          onPressed: _showTemplatesSheet,
                          icon: const Icon(Icons.layers_rounded, size: 17),
                          label: const Text('Apply Template'),
                        ),
                      ),
                      SpringTapScale(
                        child: OutlinedButton.icon(
                          onPressed: () => _showTaskEditorDialog(),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Add Session'),
                        ),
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
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withAlpha(10)
                        : Colors.white.withAlpha(215),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: task.isCompleted
                          ? AppStatusColors.success.withAlpha(110)
                          : task.color.withAlpha(80),
                      width: 1.2,
                    ),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Left Neon Timeline Accent Bar
                        Container(
                          width: 5,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: task.isCompleted
                                  ? const [
                                      AppStatusColors.success,
                                      Color(0xFF06B6D4),
                                    ]
                                  : [task.color, typeColor],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 1,
                                        right: 8,
                                      ),
                                      child: AnimatedCheckBadge(
                                        isChecked: task.isCompleted,
                                        checkedColor: AppStatusColors.success,
                                        uncheckedColor: task.color,
                                        size: 24,
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          pl.toggleTaskCompletion(
                                            task.id,
                                            syllabus: widget.syllabus,
                                          );
                                        },
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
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
                                                label: _taskTypeLabel(
                                                    task.taskType),
                                                color: typeColor,
                                              ),
                                              _PlannerPill(
                                                label: _priorityLabel(
                                                    task.priority),
                                                color: _priorityColor(
                                                    task.priority),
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
                                                  color:
                                                      AppStatusColors.success,
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          AnimatedStrikeText(
                                            text: task.title,
                                            isCompleted: task.isCompleted,
                                            completedColor:
                                                palette.textSecondary,
                                            style: const TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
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
                                          SpringTapScale(
                                            onTap: () =>
                                                _launchTaskInStudyMode(task),
                                            child: Container(
                                              width: 36,
                                              height: 36,
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    task.color,
                                                    typeColor,
                                                  ],
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(11),
                                              ),
                                              child: const Icon(
                                                Icons.play_arrow_rounded,
                                                color: Colors.white,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: 'Session Checklist',
                                              visualDensity:
                                                  VisualDensity.compact,
                                              constraints: const BoxConstraints(
                                                minWidth: 30,
                                                minHeight: 32,
                                              ),
                                              padding: const EdgeInsets.all(2),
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
                                                  _showTaskEditorDialog(
                                                      existing: task);
                                                } else if (choice == 'moveUp') {
                                                  pl.reorderTaskOnDate(
                                                      _selectedDate,
                                                      task.id,
                                                      true);
                                                } else if (choice ==
                                                    'moveDown') {
                                                  pl.reorderTaskOnDate(
                                                      _selectedDate,
                                                      task.id,
                                                      false);
                                                } else if (choice ==
                                                    'nextDay') {
                                                  pl.moveTaskToNextStudyDay(
                                                      task.id);
                                                } else if (choice ==
                                                    'duplicate') {
                                                  pl.duplicateTaskToDate(
                                                    task.id,
                                                    _selectedDate.add(
                                                        const Duration(
                                                            days: 1)),
                                                  );
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    const SnackBar(
                                                      content: Text(
                                                          'Duplicated session to next day!'),
                                                      behavior: SnackBarBehavior
                                                          .floating,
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
                                                  child: Text(
                                                      'Move to Next Study Day'),
                                                ),
                                                PopupMenuItem(
                                                  value: 'duplicate',
                                                  child: Text(
                                                      'Duplicate to Next Day'),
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
                                                        color: AppStatusColors
                                                            .danger),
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
                                      (step) => Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            pl.toggleChecklistItem(
                                              task.id,
                                              step.id,
                                              syllabus: widget.syllabus,
                                            );
                                          },
                                          child: Row(
                                            children: [
                                              AnimatedCheckBadge(
                                                isChecked: step.isDone,
                                                checkedColor:
                                                    AppStatusColors.success,
                                                uncheckedColor: task.color,
                                                size: 20,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: AnimatedStrikeText(
                                                  text: step.title,
                                                  isCompleted: step.isDone,
                                                  completedColor:
                                                      palette.textSecondary,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      onPressed: () =>
                                          _showAddChecklistDialog(task),
                                      icon: const Icon(Icons.add_rounded,
                                          size: 16),
                                      label: const Text('Add Step'),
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
