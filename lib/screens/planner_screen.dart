import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/planner_models.dart';
import '../models/syllabus_models.dart';
import '../services/focus_guard_service.dart';
import '../theme/app_theme.dart';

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

  static const List<String> _weekdayShorts = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];

  static const List<String> _monthShorts = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.planner.todayDate;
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
              ? 'All syllabus topics are already completed! Add more topics or create custom tasks.'
              : 'Smart Plan ready! Scheduled $created focused study blocks.',
        ),
        behavior: SnackBarBehavior.floating,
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

  Future<void> _showTaskDialog({PlannedTask? existing}) async {
    final List<SubjectItem> subjects = widget.syllabus.subjects;
    DateTime chosenDate =
        existing != null ? keyToDate(existing.dateKey) : _selectedDate;
    String timeSlot = existing?.timeSlot ??
        formatClockFromMinutes(
          widget.planner.rules.startHour * 60 +
              widget.planner.plannedMinutesForDate(chosenDate),
        );
    String subjectName = existing?.subjectName ??
        (subjects.isNotEmpty ? subjects.first.name : 'General');
    String chapterTitle = existing?.chapterTitle ?? '';
    String title = existing?.title ?? '';
    int durationMins = existing?.durationMinutes ?? 60;
    int colorIndex = existing?.colorIndex ??
        (subjects.isNotEmpty ? subjects.first.colorIndex : 0);
    PlanTaskType taskType = existing?.taskType ?? PlanTaskType.study;
    String notes = existing?.notes ?? '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(existing == null ? 'Add Planned Session' : 'Edit Session'),
            content: SizedBox(
              width: 450,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      initialValue: title,
                      autofocus: existing == null,
                      decoration: const InputDecoration(
                        labelText: 'Session / Topic Title',
                        hintText: 'e.g., Electrostatics Numericals, Full Mock Test 1',
                      ),
                      onChanged: (v) => title = v,
                    ),
                    const SizedBox(height: 12),
                    if (subjects.isNotEmpty) ...[
                      const Text(
                        'Quick Pick Subject',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: subjects.map((sub) {
                          final bool sel = subjectName == sub.name;
                          return ChoiceChip(
                            label: Text(sub.name),
                            selected: sel,
                            onSelected: (_) {
                              setDialogState(() {
                                subjectName = sub.name;
                                colorIndex = sub.colorIndex;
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
                          child: TextFormField(
                            initialValue: chapterTitle,
                            decoration: const InputDecoration(
                              labelText: 'Chapter / Subtitle',
                              hintText: 'Optional',
                            ),
                            onChanged: (v) => chapterTitle = v,
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 130,
                          child: TextFormField(
                            initialValue: timeSlot,
                            decoration: const InputDecoration(
                              labelText: 'Time Slot',
                              hintText: '09:00 AM',
                            ),
                            onChanged: (v) => timeSlot = v,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.event_rounded),
                      title: const Text(
                        'Scheduled Date',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(_formatNiceDate(chosenDate)),
                      trailing: OutlinedButton(
                        onPressed: () async {
                          final DateTime? picked = await showDatePicker(
                            context: ctx,
                            initialDate: chosenDate,
                            firstDate: widget.planner.todayDate
                                .subtract(const Duration(days: 30)),
                            lastDate: widget.planner.todayDate
                                .add(const Duration(days: 365)),
                          );
                          if (picked != null) {
                            setDialogState(() => chosenDate = picked);
                          }
                        },
                        child: const Text('Pick'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Session Type',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: PlanTaskType.values.map((pt) {
                        return ChoiceChip(
                          label: Text(_taskTypeLabel(pt)),
                          selected: taskType == pt,
                          onSelected: (_) =>
                              setDialogState(() => taskType = pt),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Duration',
                            style: TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          _formatMinutes(durationMins),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    Slider(
                      value: durationMins.toDouble(),
                      min: 15,
                      max: 240,
                      divisions: 15,
                      onChanged: (v) =>
                          setDialogState(() => durationMins = v.round()),
                    ),
                    TextFormField(
                      initialValue: notes,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Session Goal / Notes (Optional)',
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
                    widget.planner.addTask(
                      date: chosenDate,
                      timeSlot:
                          timeSlot.trim().isEmpty ? '09:00 AM' : timeSlot.trim(),
                      subjectName: subjectName,
                      chapterTitle: chapterTitle,
                      title: title,
                      durationMinutes: durationMins,
                      colorIndex: colorIndex,
                      taskType: taskType,
                      notes: notes,
                    );
                    setState(() {
                      _selectedDate = chosenDate;
                    });
                  } else {
                    widget.planner.updateTask(
                      taskId: existing.id,
                      date: chosenDate,
                      timeSlot:
                          timeSlot.trim().isEmpty ? '09:00 AM' : timeSlot.trim(),
                      subjectName: subjectName,
                      chapterTitle: chapterTitle,
                      title: title,
                      durationMinutes: durationMins,
                      colorIndex: colorIndex,
                      taskType: taskType,
                      notes: notes,
                    );
                  }
                  Navigator.pop(ctx);
                },
                child: Text(existing == null ? 'Add Session' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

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
        final List<PlannedTask> dayTasks = pl.tasksForDate(_selectedDate);
        final int dayPlannedMins = pl.plannedMinutesForDate(_selectedDate);
        final int dayCompletedMins = pl.completedMinutesForDate(_selectedDate);
        final int dayCapacity = pl.rules.usableMinutesForDate(_selectedDate);

        return LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth >= 860;
            final double pad = isWide ? 24 : 14;

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: pad, vertical: 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1160),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFeasibilityCard(
                        palette: palette,
                        primary: primary,
                        s: s,
                        pl: pl,
                        report: report,
                        isWide: isWide,
                      ),
                      const SizedBox(height: 16),
                      if (overdue.isNotEmpty) ...[
                        _buildOverdueBanner(
                          palette: palette,
                          overdueCount: overdue.length,
                          pl: pl,
                        ),
                        const SizedBox(height: 16),
                      ],
                      _buildDateStrip(
                        palette: palette,
                        primary: primary,
                        pl: pl,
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
                                dayTasks: dayTasks,
                                dayCapacity: dayCapacity,
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              flex: 3,
                              child: _buildDayAnalyticsSideCard(
                                palette: palette,
                                primary: primary,
                                pl: pl,
                                dayPlannedMins: dayPlannedMins,
                                dayCompletedMins: dayCompletedMins,
                                dayCapacity: dayCapacity,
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
                          dayTasks: dayTasks,
                          dayCapacity: dayCapacity,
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
    required PlannerController pl,
    required PlanFeasibilityReport report,
    required bool isWide,
  }) {
    final Color statusColor = _feasibilityColor(report.statusLabel);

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
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Smart Study Planner',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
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
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _showPlanRulesDialog,
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: const Text('Plan Rules'),
                  ),
                  FilledButton.icon(
                    onPressed: _handleAutoGenerate,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('Auto-Plan'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _PlannerPill(
                label:
                    'Syllabus Left: ${_formatMinutes(report.remainingSyllabusMinutes)}',
                color: primary,
              ),
              _PlannerPill(
                label:
                    'Available Capacity: ${_formatMinutes(report.totalCapacityMinutes)}',
                color: AppStatusColors.info,
              ),
              _PlannerPill(
                label:
                    'Required Pace: ${_formatMinutes(report.requiredMinutesPerStudyDay)}/day',
                color: statusColor,
              ),
              _PlannerPill(
                label: report.surplusMinutes >= 0
                    ? 'Buffer Surplus: +${_formatMinutes(report.surplusMinutes)}'
                    : 'Time Deficit: ${_formatMinutes(report.surplusMinutes)}',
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
  }) {
    final DateTime start = pl.todayDate.subtract(const Duration(days: 1));
    final String selectedKey = dateToKey(_selectedDate);

    return SizedBox(
      height: 86,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: 15,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final DateTime date = start.add(Duration(days: index));
          final String key = dateToKey(date);
          final bool isSelected = key == selectedKey;
          final bool isToday = key == pl.todayKey;
          final int plannedMins = pl.plannedMinutesForDate(date);
          final int cap = pl.rules.usableMinutesForDate(date);
          final bool isRestDay = cap == 0;
          final bool overloaded = cap > 0 && plannedMins > cap;

          return InkWell(
            onTap: () => setState(() => _selectedDate = date),
            borderRadius: BorderRadius.circular(16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 72,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: BoxDecoration(
                color: isSelected ? primary : palette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? primary
                      : (isToday ? primary.withAlpha(150) : palette.border),
                  width: isSelected || isToday ? 1.8 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isToday ? 'TODAY' : _weekdayShorts[date.weekday - 1],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? Colors.white.withAlpha(220)
                          : (isToday ? primary : palette.textSecondary),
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
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Day Capacity Load',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            isRest
                ? 'Configured as a Rest / Buffer Day'
                : '${_formatMinutes(dayPlannedMins)} planned of ${_formatMinutes(dayCapacity)} usable capacity',
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 10),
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
          if (overloaded) ...[
            const SizedBox(height: 8),
            Text(
              'Over capacity by ${_formatMinutes(dayPlannedMins - dayCapacity)}. Move a session to tomorrow!',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppStatusColors.danger,
              ),
            ),
          ],
          const Divider(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Day Completion',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${(doneFraction * 100).round()}%',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppStatusColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: doneFraction,
            minHeight: 7,
            borderRadius: BorderRadius.circular(99),
            backgroundColor: AppStatusColors.success.withAlpha(28),
            valueColor:
                const AlwaysStoppedAnimation<Color>(AppStatusColors.success),
          ),
          const SizedBox(height: 8),
          Text(
            '${_formatMinutes(dayCompletedMins)} completed • ${_formatMinutes((dayPlannedMins - dayCompletedMins).clamp(0, dayPlannedMins))} left',
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _showTaskDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Custom Session'),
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
    required List<PlannedTask> dayTasks,
    required int dayCapacity,
  }) {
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
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatNiceDate(_selectedDate),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${dayTasks.length} scheduled session${dayTasks.length == 1 ? '' : 's'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _showTaskDialog(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (dayTasks.isEmpty)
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
                        ? 'Taking scheduled rest days protects long-term retention. You can still add a light revision anytime.'
                        : 'Tap Auto-Plan above to schedule your syllabus automatically, or add a custom session here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            ...List.generate(dayTasks.length, (index) {
              final PlannedTask task = dayTasks[index];
              final Color typeColor = _taskTypeColor(task.taskType, task.color);
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == dayTasks.length - 1 ? 0 : 12,
                ),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.surfaceAlt,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: task.isCompleted
                          ? AppStatusColors.success.withAlpha(90)
                          : palette.border,
                    ),
                  ),
                  child: Row(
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
                                  label:
                                      '${task.timeSlot} • ${_formatMinutes(task.durationMinutes)}',
                                  color: palette.textSecondary,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              task.title,
                              style: TextStyle(
                                fontSize: 14,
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
                              icon: const Icon(Icons.play_arrow_rounded,
                                  size: 19),
                            ),
                          PopupMenuButton<String>(
                            onSelected: (choice) {
                              if (choice == 'edit') {
                                _showTaskDialog(existing: task);
                              } else if (choice == 'nextDay') {
                                pl.moveTaskToNextStudyDay(task.id);
                              } else if (choice == 'delete') {
                                pl.deleteTask(task.id);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'nextDay',
                                child: Text('Move to Next Study Day'),
                              ),
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit Session'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(
                                  'Delete',
                                  style:
                                      TextStyle(color: AppStatusColors.danger),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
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
