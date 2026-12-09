import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'syllabus_models.dart';

/// Scheduling strategy chosen by the student.
enum PlanStrategy {
  priorityFirst,
  balancedMix,
  hardestFirst,
  quickWins,
}

/// Type of study block in the planner.
enum PlanTaskType {
  study,
  revision,
  practice,
  mockTest,
}

/// Priority tag for each planned session.
enum TaskPriority {
  low,
  medium,
  high,
}

/// Mini step/checklist item inside a planned study session.
class TaskSubItem {
  final String id;
  String title;
  bool isDone;

  TaskSubItem({
    required this.id,
    required this.title,
    this.isDone = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isDone': isDone,
      };

  factory TaskSubItem.fromJson(Map<String, dynamic> json) {
    return TaskSubItem(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      isDone: json['isDone'] == true,
    );
  }
}

/// One slot inside a reusable day study template.
class DayTemplateSlot {
  final String title;
  final String subjectName;
  final int durationMinutes;
  final PlanTaskType taskType;
  final TaskPriority priority;
  final int colorIndex;
  final List<String> checklist;

  const DayTemplateSlot({
    required this.title,
    required this.subjectName,
    required this.durationMinutes,
    required this.taskType,
    this.priority = TaskPriority.medium,
    this.colorIndex = 0,
    this.checklist = const [],
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'subjectName': subjectName,
        'durationMinutes': durationMinutes,
        'taskType': taskType.index,
        'priority': priority.index,
        'colorIndex': colorIndex,
        'checklist': checklist,
      };

  factory DayTemplateSlot.fromJson(Map<String, dynamic> json) {
    final int typeIdx = (json['taskType'] as num?)?.toInt() ?? 0;
    final int prioIdx = (json['priority'] as num?)?.toInt() ?? 1;
    final List<dynamic> rawList = json['checklist'] as List<dynamic>? ?? [];
    return DayTemplateSlot(
      title: (json['title'] ?? 'Study Block').toString(),
      subjectName: (json['subjectName'] ?? 'General').toString(),
      durationMinutes:
          ((json['durationMinutes'] as num?)?.toInt() ?? 45).clamp(15, 240),
      taskType: PlanTaskType
          .values[typeIdx.clamp(0, PlanTaskType.values.length - 1)],
      priority: TaskPriority
          .values[prioIdx.clamp(0, TaskPriority.values.length - 1)],
      colorIndex: (json['colorIndex'] as num?)?.toInt() ?? 0,
      checklist: rawList.map((e) => e.toString()).toList(),
    );
  }
}

/// Reusable daily routine template (built-in or saved by the student).
class DayPlanTemplate {
  final String id;
  final String name;
  final String description;
  final bool isBuiltIn;
  final List<DayTemplateSlot> slots;

  const DayPlanTemplate({
    required this.id,
    required this.name,
    required this.description,
    this.isBuiltIn = false,
    required this.slots,
  });

  int get totalMinutes =>
      slots.fold(0, (sum, s) => sum + s.durationMinutes);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'isBuiltIn': isBuiltIn,
        'slots': slots.map((s) => s.toJson()).toList(),
      };

  factory DayPlanTemplate.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawSlots = json['slots'] as List<dynamic>? ?? [];
    return DayPlanTemplate(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Custom Routine').toString(),
      description: (json['description'] ?? '').toString(),
      isBuiltIn: json['isBuiltIn'] == true,
      slots: rawSlots
          .whereType<Map<String, dynamic>>()
          .map(DayTemplateSlot.fromJson)
          .toList(),
    );
  }
}

/// Built-in high-performing daily study routines.
const List<DayPlanTemplate> kBuiltInDayTemplates = [
  DayPlanTemplate(
    id: 'tpl_school_balanced',
    name: 'Balanced School Day (3h 15m)',
    description:
        'Ideal after classes: 2 focused concept blocks + active recall + quick practice.',
    isBuiltIn: true,
    slots: [
      DayTemplateSlot(
        title: 'Core Concept Block #1 (Hardest Subject)',
        subjectName: 'Priority Subject',
        durationMinutes: 60,
        taskType: PlanTaskType.study,
        priority: TaskPriority.high,
        colorIndex: 0,
        checklist: ['Read theory & derivations', 'Make concise notes'],
      ),
      DayTemplateSlot(
        title: 'Core Concept Block #2',
        subjectName: 'Subject 2',
        durationMinutes: 60,
        taskType: PlanTaskType.study,
        priority: TaskPriority.medium,
        colorIndex: 1,
        checklist: ['Cover key subtopics', 'Highlight tricky formulas'],
      ),
      DayTemplateSlot(
        title: 'Numerical / PYQ Practice Sprint',
        subjectName: 'Practice',
        durationMinutes: 45,
        taskType: PlanTaskType.practice,
        priority: TaskPriority.medium,
        colorIndex: 5,
        checklist: ['Solve 15 exam-style questions', 'Check mistakes'],
      ),
      DayTemplateSlot(
        title: 'Night Active-Recall Revision',
        subjectName: 'Revision',
        durationMinutes: 30,
        taskType: PlanTaskType.revision,
        priority: TaskPriority.high,
        colorIndex: 2,
        checklist: ['Recall key formulas without looking', 'Review weak points'],
      ),
    ],
  ),
  DayPlanTemplate(
    id: 'tpl_exam_crunch',
    name: 'Exam Crunch Power Day (5h 30m)',
    description:
        'High-output holiday/pre-exam schedule with deep study, timed test & error review.',
    isBuiltIn: true,
    slots: [
      DayTemplateSlot(
        title: 'Deep Focus Chapter Mastery #1',
        subjectName: 'Priority Subject',
        durationMinutes: 90,
        taskType: PlanTaskType.study,
        priority: TaskPriority.high,
        colorIndex: 0,
        checklist: ['Complete full chapter', 'Write 1-page summary sheet'],
      ),
      DayTemplateSlot(
        title: 'Deep Focus Chapter Mastery #2',
        subjectName: 'Subject 2',
        durationMinutes: 90,
        taskType: PlanTaskType.study,
        priority: TaskPriority.high,
        colorIndex: 3,
        checklist: ['Understand core concepts', 'Solve solved examples'],
      ),
      DayTemplateSlot(
        title: 'Timed Chapter / Section Mock Test',
        subjectName: 'Mock Exam',
        durationMinutes: 60,
        taskType: PlanTaskType.mockTest,
        priority: TaskPriority.high,
        colorIndex: 6,
        checklist: ['Attempt strictly timed', 'No peeking at solutions'],
      ),
      DayTemplateSlot(
        title: 'Error Analysis & Mistake Repair',
        subjectName: 'Revision',
        durationMinutes: 45,
        taskType: PlanTaskType.revision,
        priority: TaskPriority.medium,
        colorIndex: 2,
        checklist: ['Review wrong answers', 'Add traps to Mistake Notebook'],
      ),
      DayTemplateSlot(
        title: 'Speed Formula & Flashcard Drill',
        subjectName: 'Quick Recall',
        durationMinutes: 45,
        taskType: PlanTaskType.practice,
        priority: TaskPriority.low,
        colorIndex: 4,
      ),
    ],
  ),
  DayPlanTemplate(
    id: 'tpl_sunday_mock',
    name: 'Sunday Mock & Weak-Topic Repair (4h)',
    description:
        'Full mock paper + detailed analysis + repairing your weakest chapters.',
    isBuiltIn: true,
    slots: [
      DayTemplateSlot(
        title: 'Full-Length Mock Paper / Sample Paper',
        subjectName: 'Mock Exam',
        durationMinutes: 120,
        taskType: PlanTaskType.mockTest,
        priority: TaskPriority.high,
        colorIndex: 6,
        checklist: ['Strict exam conditions', 'Track time per section'],
      ),
      DayTemplateSlot(
        title: 'Deep Paper Analysis & Mistake Log',
        subjectName: 'Analysis',
        durationMinutes: 60,
        taskType: PlanTaskType.revision,
        priority: TaskPriority.high,
        colorIndex: 2,
        checklist: ['Identify silly vs conceptual errors', 'Re-solve missed Qs'],
      ),
      DayTemplateSlot(
        title: 'Weakest Syllabus Chapter Repair',
        subjectName: 'Weak Topic',
        durationMinutes: 60,
        taskType: PlanTaskType.study,
        priority: TaskPriority.medium,
        colorIndex: 7,
        checklist: ['Re-learn weak subtopic', 'Take 10–15 Q StudyPrep test'],
      ),
    ],
  ),
];

/// Customizable rules controlling how StudyPrep schedules your days.
class PlannerRules {
  final int weekdayMinutes;
  final int weekendMinutes;
  final int bufferPercent;
  final int startHour;
  final PlanStrategy strategy;
  final List<int> restWeekdays;
  final bool autoInsertRevisions;
  final int revisionEveryNTasks;
  final bool syncCompletionToSyllabus;

  const PlannerRules({
    this.weekdayMinutes = 240,
    this.weekendMinutes = 330,
    this.bufferPercent = 15,
    this.startHour = 9,
    this.strategy = PlanStrategy.balancedMix,
    this.restWeekdays = const [],
    this.autoInsertRevisions = true,
    this.revisionEveryNTasks = 3,
    this.syncCompletionToSyllabus = true,
  });

  PlannerRules copyWith({
    int? weekdayMinutes,
    int? weekendMinutes,
    int? bufferPercent,
    int? startHour,
    PlanStrategy? strategy,
    List<int>? restWeekdays,
    bool? autoInsertRevisions,
    int? revisionEveryNTasks,
    bool? syncCompletionToSyllabus,
  }) {
    return PlannerRules(
      weekdayMinutes: weekdayMinutes ?? this.weekdayMinutes,
      weekendMinutes: weekendMinutes ?? this.weekendMinutes,
      bufferPercent: bufferPercent ?? this.bufferPercent,
      startHour: startHour ?? this.startHour,
      strategy: strategy ?? this.strategy,
      restWeekdays: restWeekdays ?? this.restWeekdays,
      autoInsertRevisions: autoInsertRevisions ?? this.autoInsertRevisions,
      revisionEveryNTasks: revisionEveryNTasks ?? this.revisionEveryNTasks,
      syncCompletionToSyllabus:
          syncCompletionToSyllabus ?? this.syncCompletionToSyllabus,
    );
  }

  int usableMinutesForDate(DateTime date) {
    if (restWeekdays.contains(date.weekday)) return 0;
    final bool isWeekend =
        date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
    final int raw = isWeekend ? weekendMinutes : weekdayMinutes;
    final double factor = (100 - bufferPercent.clamp(0, 50)) / 100.0;
    return (raw * factor).round().clamp(30, 840);
  }

  int rawMinutesForDate(DateTime date) {
    if (restWeekdays.contains(date.weekday)) return 0;
    final bool isWeekend =
        date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
    return isWeekend ? weekendMinutes : weekdayMinutes;
  }

  Map<String, dynamic> toJson() => {
        'weekdayMinutes': weekdayMinutes,
        'weekendMinutes': weekendMinutes,
        'bufferPercent': bufferPercent,
        'startHour': startHour,
        'strategy': strategy.index,
        'restWeekdays': restWeekdays,
        'autoInsertRevisions': autoInsertRevisions,
        'revisionEveryNTasks': revisionEveryNTasks,
        'syncCompletionToSyllabus': syncCompletionToSyllabus,
      };

  factory PlannerRules.fromJson(Map<String, dynamic> json) {
    final int stratIdx = (json['strategy'] as num?)?.toInt() ?? 1;
    final List<dynamic> rawRest = json['restWeekdays'] as List<dynamic>? ?? [];
    return PlannerRules(
      weekdayMinutes:
          ((json['weekdayMinutes'] as num?)?.toInt() ?? 240).clamp(30, 840),
      weekendMinutes:
          ((json['weekendMinutes'] as num?)?.toInt() ?? 330).clamp(30, 840),
      bufferPercent:
          ((json['bufferPercent'] as num?)?.toInt() ?? 15).clamp(0, 35),
      startHour: ((json['startHour'] as num?)?.toInt() ?? 9).clamp(5, 16),
      strategy: PlanStrategy
          .values[stratIdx.clamp(0, PlanStrategy.values.length - 1)],
      restWeekdays: rawRest
          .whereType<num>()
          .map((n) => n.toInt())
          .where((d) => d >= 1 && d <= 7)
          .toList(),
      autoInsertRevisions: json['autoInsertRevisions'] as bool? ?? true,
      revisionEveryNTasks:
          ((json['revisionEveryNTasks'] as num?)?.toInt() ?? 3).clamp(2, 6),
      syncCompletionToSyllabus:
          json['syncCompletionToSyllabus'] as bool? ?? true,
    );
  }
}

/// One scheduled study task on a specific calendar date.
class PlannedTask {
  final String id;
  String dateKey;
  String timeSlot;
  String subjectName;
  String chapterTitle;
  String title;
  int durationMinutes;
  int colorIndex;
  PlanTaskType taskType;
  TaskPriority priority;
  bool isCompleted;
  bool isAutoGenerated;
  String notes;
  List<TaskSubItem> checklist;

  String? subjectId;
  String? chapterId;
  String? topicId;

  PlannedTask({
    required this.id,
    required this.dateKey,
    required this.timeSlot,
    required this.subjectName,
    required this.chapterTitle,
    required this.title,
    required this.durationMinutes,
    this.colorIndex = 0,
    this.taskType = PlanTaskType.study,
    this.priority = TaskPriority.medium,
    this.isCompleted = false,
    this.isAutoGenerated = false,
    this.notes = '',
    List<TaskSubItem>? checklist,
    this.subjectId,
    this.chapterId,
    this.topicId,
  }) : checklist = checklist ?? [];

  Color get color =>
      kSubjectColors[colorIndex.clamp(0, kSubjectColors.length - 1)];

  int get completedChecklistCount =>
      checklist.where((item) => item.isDone).length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateKey': dateKey,
        'timeSlot': timeSlot,
        'subjectName': subjectName,
        'chapterTitle': chapterTitle,
        'title': title,
        'durationMinutes': durationMinutes,
        'colorIndex': colorIndex,
        'taskType': taskType.index,
        'priority': priority.index,
        'isCompleted': isCompleted,
        'isAutoGenerated': isAutoGenerated,
        'notes': notes,
        'checklist': checklist.map((c) => c.toJson()).toList(),
        'subjectId': subjectId,
        'chapterId': chapterId,
        'topicId': topicId,
      };

  factory PlannedTask.fromJson(Map<String, dynamic> json) {
    final int typeIdx = (json['taskType'] as num?)?.toInt() ?? 0;
    final int prioIdx = (json['priority'] as num?)?.toInt() ?? 1;
    final List<dynamic> rawChecks = json['checklist'] as List<dynamic>? ?? [];
    return PlannedTask(
      id: json['id'] as String? ?? '',
      dateKey: json['dateKey'] as String? ?? dateToKey(DateTime.now()),
      timeSlot: json['timeSlot'] as String? ?? '09:00 AM',
      subjectName: json['subjectName'] as String? ?? 'General',
      chapterTitle: json['chapterTitle'] as String? ?? '',
      title: json['title'] as String? ?? '',
      durationMinutes:
          ((json['durationMinutes'] as num?)?.toInt() ?? 45).clamp(10, 360),
      colorIndex: (json['colorIndex'] as num?)?.toInt() ?? 0,
      taskType: PlanTaskType
          .values[typeIdx.clamp(0, PlanTaskType.values.length - 1)],
      priority: TaskPriority
          .values[prioIdx.clamp(0, TaskPriority.values.length - 1)],
      isCompleted: json['isCompleted'] as bool? ?? false,
      isAutoGenerated: json['isAutoGenerated'] as bool? ?? false,
      notes: json['notes'] as String? ?? '',
      checklist: rawChecks
          .whereType<Map<String, dynamic>>()
          .map(TaskSubItem.fromJson)
          .toList(),
      subjectId: json['subjectId'] as String?,
      chapterId: json['chapterId'] as String?,
      topicId: json['topicId'] as String?,
    );
  }
}

/// Real-time exam readiness & schedule feasibility analysis.
class PlanFeasibilityReport {
  final int daysUntilExam;
  final int studyDaysAvailable;
  final int totalCapacityMinutes;
  final int remainingSyllabusMinutes;
  final int requiredMinutesPerStudyDay;
  final int avgConfiguredMinutesPerStudyDay;
  final int surplusMinutes;
  final String statusLabel;

  const PlanFeasibilityReport({
    required this.daysUntilExam,
    required this.studyDaysAvailable,
    required this.totalCapacityMinutes,
    required this.remainingSyllabusMinutes,
    required this.requiredMinutesPerStudyDay,
    required this.avgConfiguredMinutesPerStudyDay,
    required this.surplusMinutes,
    required this.statusLabel,
  });

  double get utilizationRatio {
    if (totalCapacityMinutes <= 0) {
      return remainingSyllabusMinutes > 0 ? 1.5 : 0.0;
    }
    return remainingSyllabusMinutes / totalCapacityMinutes;
  }
}

class _CandidateTopic {
  final SubjectItem subject;
  final ChapterItem chapter;
  final TopicItem topic;
  final int neededMinutes;

  const _CandidateTopic({
    required this.subject,
    required this.chapter,
    required this.topic,
    required this.neededMinutes,
  });
}

String dateToKey(DateTime date) {
  final String y = date.year.toString().padLeft(4, '0');
  final String m = date.month.toString().padLeft(2, '0');
  final String d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime keyToDate(String key) {
  final List<String> parts = key.split('-');
  if (parts.length != 3) {
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }
  final int y = int.tryParse(parts[0]) ?? DateTime.now().year;
  final int m = int.tryParse(parts[1]) ?? DateTime.now().month;
  final int d = int.tryParse(parts[2]) ?? DateTime.now().day;
  return DateTime(y, m, d);
}

String formatClockFromMinutes(int minutesFromMidnight) {
  final int clamped = minutesFromMidnight % (24 * 60);
  final int hour24 = clamped ~/ 60;
  final int min = clamped % 60;
  final String period = hour24 >= 12 ? 'PM' : 'AM';
  final int hour12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
  return '${hour12.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')} $period';
}

class PlannerController extends ChangeNotifier {
  static const String _kPlannerStorageKey = 'sp_planner_data_v1';

  int _idSeed = 0;
  PlannerRules rules = const PlannerRules();
  List<PlannedTask> tasks = [];
  List<DayPlanTemplate> customTemplates = [];

  String _nextId([String prefix = 'pt']) {
    _idSeed++;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idSeed';
  }

  DateTime get todayDate {
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  String get todayKey => dateToKey(todayDate);

  List<DayPlanTemplate> get allTemplates => [
        ...kBuiltInDayTemplates,
        ...customTemplates,
      ];

  List<PlannedTask> tasksForDate(DateTime date) {
    final String key = dateToKey(date);
    return tasks.where((t) => t.dateKey == key).toList();
  }

  List<PlannedTask> get todayTasks => tasksForDate(todayDate);

  int plannedMinutesForDate(DateTime date) =>
      tasksForDate(date).fold(0, (sum, t) => sum + t.durationMinutes);

  int completedMinutesForDate(DateTime date) => tasksForDate(date)
      .where((t) => t.isCompleted)
      .fold(0, (sum, t) => sum + t.durationMinutes);

  int get completedTodayMinutes => completedMinutesForDate(todayDate);

  int get completedTodayCount =>
      todayTasks.where((t) => t.isCompleted).length;

  int get pendingTodayCount =>
      todayTasks.where((t) => !t.isCompleted).length;

  List<PlannedTask> get overdueTasks {
    final String tKey = todayKey;
    return tasks
        .where((t) => !t.isCompleted && t.dateKey.compareTo(tKey) < 0)
        .toList();
  }

  int get totalCompletedPlannedMinutes => tasks
      .where((t) => t.isCompleted)
      .fold(0, (sum, t) => sum + t.durationMinutes);

  List<PlannedTask> searchTasks(String query) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    final List<PlannedTask> hits = tasks.where((t) {
      return t.title.toLowerCase().contains(q) ||
          t.subjectName.toLowerCase().contains(q) ||
          t.chapterTitle.toLowerCase().contains(q) ||
          t.notes.toLowerCase().contains(q);
    }).toList();
    hits.sort((a, b) => a.dateKey.compareTo(b.dateKey));
    return hits;
  }

  PlanFeasibilityReport computeFeasibility({
    required DateTime examDate,
    required SyllabusController syllabus,
  }) {
    final DateTime start = todayDate;
    final DateTime target =
        DateTime(examDate.year, examDate.month, examDate.day);
    final int rawDays = target.difference(start).inDays;
    final int daysLeft = rawDays < 1 ? 1 : rawDays;

    int studyDays = 0;
    int totalUsable = 0;
    for (int i = 0; i < daysLeft; i++) {
      final DateTime day = start.add(Duration(days: i));
      final int usable = rules.usableMinutesForDate(day);
      if (usable > 0) {
        studyDays++;
        totalUsable += usable;
      }
    }

    final int remainingMins = syllabus.remainingMinutes;
    final int requiredPerDay =
        studyDays == 0 ? remainingMins : (remainingMins / studyDays).ceil();
    final int avgConfigured =
        studyDays == 0 ? 0 : (totalUsable / studyDays).round();
    final int surplus = totalUsable - remainingMins;

    String status;
    if (remainingMins == 0) {
      status = 'Ahead';
    } else if (totalUsable == 0 || remainingMins > totalUsable * 1.15) {
      status = 'Overloaded';
    } else if (remainingMins > totalUsable * 0.88) {
      status = 'Tight';
    } else if (remainingMins <= totalUsable * 0.65) {
      status = 'Ahead';
    } else {
      status = 'On Track';
    }

    return PlanFeasibilityReport(
      daysUntilExam: rawDays < 0 ? 0 : rawDays,
      studyDaysAvailable: studyDays,
      totalCapacityMinutes: totalUsable,
      remainingSyllabusMinutes: remainingMins,
      requiredMinutesPerStudyDay: requiredPerDay,
      avgConfiguredMinutesPerStudyDay: avgConfigured,
      surplusMinutes: surplus,
      statusLabel: status,
    );
  }

  Future<void> load({
    required SyllabusController syllabus,
    required DateTime examDate,
  }) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_kPlannerStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final Map<String, dynamic> decoded =
            jsonDecode(raw) as Map<String, dynamic>;
        if (decoded['rules'] is Map<String, dynamic>) {
          rules =
              PlannerRules.fromJson(decoded['rules'] as Map<String, dynamic>);
        }
        final List<dynamic> rawTasks =
            decoded['tasks'] as List<dynamic>? ?? [];
        tasks = rawTasks
            .whereType<Map<String, dynamic>>()
            .map(PlannedTask.fromJson)
            .toList();

        final List<dynamic> rawTemplates =
            decoded['customTemplates'] as List<dynamic>? ?? [];
        customTemplates = rawTemplates
            .whereType<Map<String, dynamic>>()
            .map(DayPlanTemplate.fromJson)
            .toList();
      } else {
        if (syllabus.roadmapByDay.isNotEmpty) {
          syncFromSyllabusRoadmap(
            syllabus: syllabus,
            keepManualTasks: true,
          );
        } else if (syllabus.totalTopics > 0) {
          generateSmartPlan(
            syllabus: syllabus,
            examDate: examDate,
            keepManualTasks: true,
          );
        }
      }
    } catch (_) {
      tasks = [];
    }
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String encoded = jsonEncode({
        'rules': rules.toJson(),
        'tasks': tasks.map((t) => t.toJson()).toList(),
        'customTemplates': customTemplates.map((c) => c.toJson()).toList(),
      });
      await prefs.setString(_kPlannerStorageKey, encoded);
    } catch (_) {}
  }

  void updateRules(PlannerRules newRules) {
    rules = newRules;
    notifyListeners();
    _save();
  }

  void addTask({
    required DateTime date,
    required String timeSlot,
    required String subjectName,
    required String chapterTitle,
    required String title,
    required int durationMinutes,
    required int colorIndex,
    required PlanTaskType taskType,
    TaskPriority priority = TaskPriority.medium,
    List<String> checklistItems = const [],
    String notes = '',
    String? subjectId,
    String? chapterId,
    String? topicId,
  }) {
    final List<TaskSubItem> subItems = checklistItems
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .map((s) => TaskSubItem(id: _nextId('sub'), title: s))
        .toList();

    tasks.add(
      PlannedTask(
        id: _nextId(),
        dateKey: dateToKey(date),
        timeSlot: timeSlot,
        subjectName: subjectName.trim().isEmpty ? 'General' : subjectName.trim(),
        chapterTitle: chapterTitle.trim(),
        title: title.trim(),
        durationMinutes: durationMinutes.clamp(10, 360),
        colorIndex: colorIndex,
        taskType: taskType,
        priority: priority,
        isCompleted: false,
        isAutoGenerated: false,
        notes: notes.trim(),
        checklist: subItems,
        subjectId: subjectId,
        chapterId: chapterId,
        topicId: topicId,
      ),
    );
    notifyListeners();
    _save();
  }

  void updateTask({
    required String taskId,
    required DateTime date,
    required String timeSlot,
    required String subjectName,
    required String chapterTitle,
    required String title,
    required int durationMinutes,
    required int colorIndex,
    required PlanTaskType taskType,
    required String notes,
    TaskPriority? priority,
    List<TaskSubItem>? checklist,
    String? subjectId,
    String? chapterId,
    String? topicId,
  }) {
    for (final PlannedTask t in tasks) {
      if (t.id == taskId) {
        t.dateKey = dateToKey(date);
        t.timeSlot = timeSlot;
        t.subjectName =
            subjectName.trim().isEmpty ? 'General' : subjectName.trim();
        t.chapterTitle = chapterTitle.trim();
        t.title = title.trim();
        t.durationMinutes = durationMinutes.clamp(10, 360);
        t.colorIndex = colorIndex;
        t.taskType = taskType;
        t.notes = notes.trim();
        if (priority != null) t.priority = priority;
        if (checklist != null) t.checklist = checklist;
        if (subjectId != null) t.subjectId = subjectId;
        if (chapterId != null) t.chapterId = chapterId;
        if (topicId != null) t.topicId = topicId;
        break;
      }
    }
    notifyListeners();
    _save();
  }

  void deleteTask(String taskId) {
    tasks.removeWhere((t) => t.id == taskId);
    notifyListeners();
    _save();
  }

  void toggleTaskCompletion(
    String taskId, {
    SyllabusController? syllabus,
  }) {
    PlannedTask? target;
    for (final PlannedTask t in tasks) {
      if (t.id == taskId) {
        t.isCompleted = !t.isCompleted;
        if (t.isCompleted) {
          for (final TaskSubItem item in t.checklist) {
            item.isDone = true;
          }
        }
        target = t;
        break;
      }
    }

    if (target != null &&
        rules.syncCompletionToSyllabus &&
        syllabus != null &&
        target.taskType == PlanTaskType.study &&
        target.subjectId != null &&
        target.chapterId != null &&
        target.topicId != null) {
      _syncTopicStatus(
        syllabus: syllabus,
        subjectId: target.subjectId!,
        chapterId: target.chapterId!,
        topicId: target.topicId!,
        completed: target.isCompleted,
      );
    }

    notifyListeners();
    _save();
  }

  void toggleChecklistItem(
    String taskId,
    String subItemId, {
    SyllabusController? syllabus,
  }) {
    for (final PlannedTask t in tasks) {
      if (t.id != taskId) continue;
      for (final TaskSubItem item in t.checklist) {
        if (item.id == subItemId) {
          item.isDone = !item.isDone;
          break;
        }
      }
      if (t.checklist.isNotEmpty) {
        final bool allDone = t.checklist.every((i) => i.isDone);
        if (allDone && !t.isCompleted) {
          toggleTaskCompletion(taskId, syllabus: syllabus);
          return;
        }
      }
      break;
    }
    notifyListeners();
    _save();
  }

  void addChecklistItem(String taskId, String title) {
    final String clean = title.trim();
    if (clean.isEmpty) return;
    for (final PlannedTask t in tasks) {
      if (t.id == taskId) {
        t.checklist.add(TaskSubItem(id: _nextId('sub'), title: clean));
        break;
      }
    }
    notifyListeners();
    _save();
  }

  void _syncTopicStatus({
    required SyllabusController syllabus,
    required String subjectId,
    required String chapterId,
    required String topicId,
    required bool completed,
  }) {
    for (final SubjectItem sub in syllabus.subjects) {
      if (sub.id != subjectId) continue;
      for (final ChapterItem ch in sub.chapters) {
        if (ch.id != chapterId) continue;
        for (final TopicItem top in ch.topics) {
          if (top.id != topicId) continue;
          syllabus.updateTopic(
            subjectId: subjectId,
            chapterId: chapterId,
            topicId: topicId,
            title: top.title,
            status: completed ? TopicStatus.completed : TopicStatus.inProgress,
            difficulty: top.difficulty,
            estimatedMinutes: top.estimatedMinutes,
            isWeak: top.isWeak,
            notes: top.notes,
          );
          return;
        }
      }
    }
  }

  void reorderTaskOnDate(DateTime date, String taskId, bool moveUp) {
    final String key = dateToKey(date);
    final List<int> indices = [];
    for (int i = 0; i < tasks.length; i++) {
      if (tasks[i].dateKey == key) indices.add(i);
    }
    final int pos = indices.indexWhere((idx) => tasks[idx].id == taskId);
    if (pos == -1) return;
    final int swapPos = moveUp ? pos - 1 : pos + 1;
    if (swapPos < 0 || swapPos >= indices.length) return;

    final int idxA = indices[pos];
    final int idxB = indices[swapPos];
    final PlannedTask temp = tasks[idxA];
    tasks[idxA] = tasks[idxB];
    tasks[idxB] = temp;

    reflowTimeSlotsForDate(date);
  }

  void reflowTimeSlotsForDate(DateTime date) {
    final String key = dateToKey(date);
    int cursorMinutes = rules.startHour * 60;
    for (final PlannedTask t in tasks) {
      if (t.dateKey != key) continue;
      t.timeSlot = formatClockFromMinutes(cursorMinutes);
      cursorMinutes += t.durationMinutes + 15;
    }
    notifyListeners();
    _save();
  }

  void duplicateTaskToDate(String taskId, DateTime targetDate) {
    PlannedTask? source;
    for (final PlannedTask t in tasks) {
      if (t.id == taskId) {
        source = t;
        break;
      }
    }
    if (source == null) return;
    final int used = plannedMinutesForDate(targetDate);
    final int count = tasksForDate(targetDate).length;
    final String slot =
        formatClockFromMinutes(rules.startHour * 60 + used + count * 15);

    tasks.add(
      PlannedTask(
        id: _nextId(),
        dateKey: dateToKey(targetDate),
        timeSlot: slot,
        subjectName: source.subjectName,
        chapterTitle: source.chapterTitle,
        title: source.title,
        durationMinutes: source.durationMinutes,
        colorIndex: source.colorIndex,
        taskType: source.taskType,
        priority: source.priority,
        isCompleted: false,
        isAutoGenerated: false,
        notes: source.notes,
        checklist: source.checklist
            .map((c) => TaskSubItem(id: _nextId('sub'), title: c.title))
            .toList(),
        subjectId: source.subjectId,
        chapterId: source.chapterId,
        topicId: source.topicId,
      ),
    );
    notifyListeners();
    _save();
  }

  int copyDayTasksToDate(DateTime fromDate, DateTime toDate) {
    final List<PlannedTask> sourceList = tasksForDate(fromDate);
    if (sourceList.isEmpty) return 0;
    final String destKey = dateToKey(toDate);

    for (final PlannedTask src in sourceList) {
      tasks.add(
        PlannedTask(
          id: _nextId(),
          dateKey: destKey,
          timeSlot: src.timeSlot,
          subjectName: src.subjectName,
          chapterTitle: src.chapterTitle,
          title: src.title,
          durationMinutes: src.durationMinutes,
          colorIndex: src.colorIndex,
          taskType: src.taskType,
          priority: src.priority,
          isCompleted: false,
          isAutoGenerated: false,
          notes: src.notes,
          checklist: src.checklist
              .map((c) => TaskSubItem(id: _nextId('sub'), title: c.title))
              .toList(),
          subjectId: src.subjectId,
          chapterId: src.chapterId,
          topicId: src.topicId,
        ),
      );
    }
    reflowTimeSlotsForDate(toDate);
    return sourceList.length;
  }

  int lightenDay(DateTime date) {
    final List<PlannedTask> pending =
        tasksForDate(date).where((t) => !t.isCompleted).toList();
    if (pending.length <= 1) return 0;

    final List<PlannedTask> candidatesToMove = List<PlannedTask>.from(pending)
      ..sort((a, b) {
        final int prioCmp = a.priority.index.compareTo(b.priority.index);
        if (prioCmp != 0) return prioCmp;
        return b.durationMinutes.compareTo(a.durationMinutes);
      });

    final int moveTargetCount =
        (pending.length / 2).ceil().clamp(1, pending.length - 1);
    final List<PlannedTask> toMove =
        candidatesToMove.take(moveTargetCount).toList();

    final Map<String, int> usedPerDay = {};
    for (final PlannedTask t in tasks) {
      usedPerDay[t.dateKey] = (usedPerDay[t.dateKey] ?? 0) + t.durationMinutes;
    }

    int dayOffset = 1;
    int moved = 0;
    for (final PlannedTask task in toMove) {
      bool placed = false;
      while (dayOffset < 45 && !placed) {
        final DateTime targetDate = date.add(Duration(days: dayOffset));
        final int cap = rules.usableMinutesForDate(targetDate);
        final String targetKey = dateToKey(targetDate);
        final int used = usedPerDay[targetKey] ?? 0;

        if (cap > 0 && (used + task.durationMinutes <= cap || used == 0)) {
          task.dateKey = targetKey;
          usedPerDay[targetKey] = used + task.durationMinutes;
          placed = true;
          moved++;
        } else {
          dayOffset++;
        }
      }
      if (!placed) {
        final DateTime fallback = date.add(const Duration(days: 1));
        task.dateKey = dateToKey(fallback);
        moved++;
      }
    }

    reflowTimeSlotsForDate(date);
    return moved;
  }

  void clearPendingTasksForDate(DateTime date) {
    final String key = dateToKey(date);
    tasks.removeWhere((t) => t.dateKey == key && !t.isCompleted);
    notifyListeners();
    _save();
  }

  int applyTemplateToDate(
    DayPlanTemplate template,
    DateTime date, {
    required SyllabusController syllabus,
  }) {
    final String key = dateToKey(date);
    final List<SubjectItem> subs = syllabus.subjects;
    int subIdx = 0;

    for (final DayTemplateSlot slot in template.slots) {
      String finalSubj = slot.subjectName;
      int finalColor = slot.colorIndex;
      if (slot.isBuiltInPlaceholder && subs.isNotEmpty) {
        final SubjectItem realSub = subs[subIdx % subs.length];
        subIdx++;
        finalSubj = realSub.name;
        finalColor = realSub.colorIndex;
      }

      tasks.add(
        PlannedTask(
          id: _nextId(),
          dateKey: key,
          timeSlot: formatClockFromMinutes(rules.startHour * 60),
          subjectName: finalSubj,
          chapterTitle: '',
          title: slot.title,
          durationMinutes: slot.durationMinutes,
          colorIndex: finalColor,
          taskType: slot.taskType,
          priority: slot.priority,
          isCompleted: false,
          isAutoGenerated: false,
          notes: 'Created from "${template.name}" template.',
          checklist: slot.checklist
              .map((c) => TaskSubItem(id: _nextId('sub'), title: c))
              .toList(),
        ),
      );
    }

    reflowTimeSlotsForDate(date);
    return template.slots.length;
  }

  bool saveDateAsTemplate(DateTime date, String templateName) {
    final List<PlannedTask> dayList = tasksForDate(date);
    if (dayList.isEmpty || templateName.trim().isEmpty) return false;

    final List<DayTemplateSlot> slots = dayList
        .map(
          (t) => DayTemplateSlot(
            title: t.title,
            subjectName: t.subjectName,
            durationMinutes: t.durationMinutes,
            taskType: t.taskType,
            priority: t.priority,
            colorIndex: t.colorIndex,
            checklist: t.checklist.map((c) => c.title).toList(),
          ),
        )
        .toList();

    customTemplates.add(
      DayPlanTemplate(
        id: _nextId('tpl'),
        name: templateName.trim(),
        description: '${slots.length} sessions saved from your timetable.',
        isBuiltIn: false,
        slots: slots,
      ),
    );
    notifyListeners();
    _save();
    return true;
  }

  void deleteCustomTemplate(String templateId) {
    customTemplates.removeWhere((t) => t.id == templateId);
    notifyListeners();
    _save();
  }

  void moveTaskToNextStudyDay(String taskId) {
    for (final PlannedTask t in tasks) {
      if (t.id == taskId) {
        DateTime nextDay = keyToDate(t.dateKey).add(const Duration(days: 1));
        for (int tries = 0; tries < 7; tries++) {
          if (rules.usableMinutesForDate(nextDay) > 0) break;
          nextDay = nextDay.add(const Duration(days: 1));
        }
        t.dateKey = dateToKey(nextDay);
        reflowTimeSlotsForDate(nextDay);
        return;
      }
    }
    notifyListeners();
    _save();
  }

  int rescheduleOverdueTasks() {
    final List<PlannedTask> missed = overdueTasks;
    if (missed.isEmpty) return 0;

    final Map<String, int> usedPerDay = {};
    final String tKey = todayKey;
    for (final PlannedTask t in tasks) {
      if (t.dateKey.compareTo(tKey) >= 0) {
        usedPerDay[t.dateKey] = (usedPerDay[t.dateKey] ?? 0) + t.durationMinutes;
      }
    }

    int dayOffset = 0;
    for (final PlannedTask task in missed) {
      bool placed = false;
      while (dayOffset < 60 && !placed) {
        final DateTime candidate = todayDate.add(Duration(days: dayOffset));
        final int cap = rules.usableMinutesForDate(candidate);
        final String key = dateToKey(candidate);
        final int used = usedPerDay[key] ?? 0;

        if (cap > 0 && (used + task.durationMinutes <= cap || used == 0)) {
          final int slotStart = rules.startHour * 60 + used;
          task.dateKey = key;
          task.timeSlot = formatClockFromMinutes(slotStart);
          usedPerDay[key] = used + task.durationMinutes;
          placed = true;
        } else {
          dayOffset++;
        }
      }
      if (!placed) {
        task.dateKey = todayKey;
      }
    }

    notifyListeners();
    _save();
    return missed.length;
  }

  /// Directly imports the Day-by-Day Roadmap from SyllabusController into the Planner calendar,
  /// including Phase 1 (Core Coverage), Phase 2 (Revision), and Phase 3 (PYQs & Mocks).
  int syncFromSyllabusRoadmap({
    required SyllabusController syllabus,
    bool keepManualTasks = true,
  }) {
    final Map<int, List<RoadmapTopicSlot>> roadmap = syllabus.roadmapByDay;
    if (roadmap.isEmpty) return 0;

    final String tKey = todayKey;
    tasks.removeWhere((t) {
      if (t.isCompleted) return false;
      if (t.dateKey.compareTo(tKey) < 0) return false;
      if (keepManualTasks && !t.isAutoGenerated) return false;
      return true;
    });

    final SyllabusPlanMeta meta = syllabus.planMeta;
    final DateTime rawStart = meta.startDate;
    final DateTime start = DateTime(rawStart.year, rawStart.month, rawStart.day);
    final int totalDays = meta.targetDays < 1 ? 1 : meta.targetDays;
    final int covDays = meta.coverageDays;
    final int revDays = meta.revisionDays;
    final String examLabel =
        meta.boardOrExam.isNotEmpty ? meta.boardOrExam : 'Exam';

    int addedCount = 0;
    final Set<String> touchedKeys = {};

    for (int dayNum = 1; dayNum <= totalDays; dayNum++) {
      final DateTime dayDate = start.add(Duration(days: dayNum - 1));
      final String dKey = dateToKey(dayDate);

      if (dayNum <= covDays) {
        final List<RoadmapTopicSlot> slots = roadmap[dayNum] ?? [];
        for (final RoadmapTopicSlot sl in slots) {
          if (sl.topic.status == TopicStatus.completed) continue;
          final TaskPriority prio =
              (sl.topic.isWeak || sl.topic.weightage == PriorityLevel.high)
                  ? TaskPriority.high
                  : (sl.topic.weightage == PriorityLevel.low
                      ? TaskPriority.low
                      : TaskPriority.medium);

          final List<TaskSubItem> subChecks = sl.topic.subtopics
              .where((s) => !s.isCompleted)
              .take(5)
              .map((s) => TaskSubItem(id: _nextId('sub'), title: s.title))
              .toList();

          tasks.add(
            PlannedTask(
              id: _nextId(),
              dateKey: dKey,
              timeSlot: formatClockFromMinutes(rules.startHour * 60),
              subjectName: sl.subject.name,
              chapterTitle: sl.chapter.title,
              title: sl.topic.title,
              durationMinutes: sl.topic.estimatedMinutes.clamp(15, 240),
              colorIndex: sl.subject.colorIndex,
              taskType: PlanTaskType.study,
              priority: prio,
              isCompleted: false,
              isAutoGenerated: true,
              notes: sl.topic.notes.isNotEmpty
                  ? sl.topic.notes
                  : 'Synced from Day $dayNum of your $examLabel Roadmap.',
              checklist: subChecks,
              subjectId: sl.subject.id,
              chapterId: sl.chapter.id,
              topicId: sl.topic.id,
            ),
          );
          touchedKeys.add(dKey);
          addedCount++;
        }
      } else if (dayNum <= covDays + revDays) {
        tasks.add(
          PlannedTask(
            id: _nextId(),
            dateKey: dKey,
            timeSlot: formatClockFromMinutes(rules.startHour * 60),
            subjectName: 'Revision',
            chapterTitle: '$examLabel • Phase 2',
            title: 'Weak Topics & Active Recall Revision (Day $dayNum)',
            durationMinutes: 60,
            colorIndex: 2,
            taskType: PlanTaskType.revision,
            priority: TaskPriority.high,
            isCompleted: false,
            isAutoGenerated: true,
            notes:
                'Revise flagged weak chapters, formulas, and incomplete PYQ/Revised stages.',
          ),
        );
        touchedKeys.add(dKey);
        addedCount++;
      } else {
        tasks.add(
          PlannedTask(
            id: _nextId(),
            dateKey: dKey,
            timeSlot: formatClockFromMinutes(rules.startHour * 60),
            subjectName: 'Mock Exam',
            chapterTitle: '$examLabel • Phase 3',
            title: 'Full Timed PYQ / Mock Test Sprint (Day $dayNum)',
            durationMinutes: 90,
            colorIndex: 6,
            taskType: PlanTaskType.mockTest,
            priority: TaskPriority.high,
            isCompleted: false,
            isAutoGenerated: true,
            notes:
                'Attempt strictly timed paper under exam conditions & analyze every mistake.',
          ),
        );
        touchedKeys.add(dKey);
        addedCount++;
      }
    }

    for (final String key in touchedKeys) {
      int cursorMinutes = rules.startHour * 60;
      for (final PlannedTask t in tasks) {
        if (t.dateKey != key) continue;
        t.timeSlot = formatClockFromMinutes(cursorMinutes);
        cursorMinutes += t.durationMinutes + 15;
      }
    }

    notifyListeners();
    _save();
    return addedCount;
  }

  int generateSmartPlan({
    required SyllabusController syllabus,
    required DateTime examDate,
    bool keepManualTasks = true,
  }) {
    final String tKey = todayKey;

    tasks.removeWhere((t) {
      if (t.isCompleted) return false;
      if (t.dateKey.compareTo(tKey) < 0) return false;
      if (keepManualTasks && !t.isAutoGenerated) return false;
      return true;
    });

    final List<_CandidateTopic> candidates = [];
    for (final SubjectItem sub in syllabus.subjects) {
      for (final ChapterItem ch in sub.chapters) {
        for (final TopicItem top in ch.topics) {
          if (top.status != TopicStatus.completed) {
            final int mins = top.remainingMinutes > 0
                ? top.remainingMinutes
                : top.estimatedMinutes;
            candidates.add(
              _CandidateTopic(
                subject: sub,
                chapter: ch,
                topic: top,
                neededMinutes: mins.clamp(15, 240),
              ),
            );
          }
        }
      }
    }

    if (candidates.isEmpty) {
      notifyListeners();
      _save();
      return 0;
    }

    final List<_CandidateTopic> ordered = _orderCandidates(candidates);
    final List<PlannedTask> queue = [];
    int studyCounter = 0;
    final List<_CandidateTopic> weakOrHardPool = ordered
        .where((c) => c.topic.isWeak || c.topic.difficulty == DifficultyLevel.hard)
        .toList();
    int revPoolIdx = 0;

    for (final _CandidateTopic item in ordered) {
      final TaskPriority prio =
          (item.topic.isWeak || item.subject.priority == PriorityLevel.high)
              ? TaskPriority.high
              : (item.subject.priority == PriorityLevel.low
                  ? TaskPriority.low
                  : TaskPriority.medium);

      final List<TaskSubItem> subChecks = item.topic.subtopics
          .where((s) => !s.isCompleted)
          .take(5)
          .map((s) => TaskSubItem(id: _nextId('sub'), title: s.title))
          .toList();

      queue.add(
        PlannedTask(
          id: _nextId(),
          dateKey: tKey,
          timeSlot: formatClockFromMinutes(rules.startHour * 60),
          subjectName: item.subject.name,
          chapterTitle: item.chapter.title,
          title: item.topic.title,
          durationMinutes: item.neededMinutes,
          colorIndex: item.subject.colorIndex,
          taskType: PlanTaskType.study,
          priority: prio,
          isCompleted: false,
          isAutoGenerated: true,
          notes: item.topic.notes,
          checklist: subChecks,
          subjectId: item.subject.id,
          chapterId: item.chapter.id,
          topicId: item.topic.id,
        ),
      );
      studyCounter++;

      if (rules.autoInsertRevisions &&
          studyCounter % rules.revisionEveryNTasks == 0) {
        final _CandidateTopic revSource = weakOrHardPool.isNotEmpty
            ? weakOrHardPool[revPoolIdx % weakOrHardPool.length]
            : item;
        revPoolIdx++;
        queue.add(
          PlannedTask(
            id: _nextId(),
            dateKey: tKey,
            timeSlot: formatClockFromMinutes(rules.startHour * 60),
            subjectName: revSource.subject.name,
            chapterTitle: revSource.chapter.title,
            title: 'Active Recall Revision: ${revSource.topic.title}',
            durationMinutes: 30,
            colorIndex: revSource.subject.colorIndex,
            taskType: PlanTaskType.revision,
            priority: TaskPriority.high,
            isCompleted: false,
            isAutoGenerated: true,
            notes: 'Quick review + key formulas & weak points.',
            subjectId: revSource.subject.id,
            chapterId: revSource.chapter.id,
            topicId: revSource.topic.id,
          ),
        );
      }
    }

    final Map<String, int> usedPerDay = {};
    final Map<String, int> countPerDay = {};
    for (final PlannedTask existing in tasks) {
      usedPerDay[existing.dateKey] =
          (usedPerDay[existing.dateKey] ?? 0) + existing.durationMinutes;
      countPerDay[existing.dateKey] = (countPerDay[existing.dateKey] ?? 0) + 1;
    }

    final int maxPlanHorizon = examDate.difference(todayDate).inDays.clamp(7, 180);

    int dayOffset = 0;
    int placedCount = 0;
    for (final PlannedTask item in queue) {
      bool placed = false;
      while (dayOffset <= maxPlanHorizon + 30 && !placed) {
        final DateTime date = todayDate.add(Duration(days: dayOffset));
        final int cap = rules.usableMinutesForDate(date);
        final String key = dateToKey(date);
        final int used = usedPerDay[key] ?? 0;

        if (cap > 0 && (used + item.durationMinutes <= cap || used == 0)) {
          final int breakPadding = (countPerDay[key] ?? 0) * 15;
          final int slotStart = rules.startHour * 60 + used + breakPadding;
          item.dateKey = key;
          item.timeSlot = formatClockFromMinutes(slotStart);
          tasks.add(item);
          usedPerDay[key] = used + item.durationMinutes;
          countPerDay[key] = (countPerDay[key] ?? 0) + 1;
          placedCount++;
          placed = true;
        } else {
          dayOffset++;
        }
      }
    }

    notifyListeners();
    _save();
    return placedCount;
  }

  List<_CandidateTopic> _orderCandidates(List<_CandidateTopic> input) {
    final List<_CandidateTopic> list = List<_CandidateTopic>.from(input);
    switch (rules.strategy) {
      case PlanStrategy.priorityFirst:
        list.sort((a, b) {
          final int prioCmp = b.subject.priority.index
              .compareTo(a.subject.priority.index);
          if (prioCmp != 0) return prioCmp;
          final int weakCmp = (b.topic.isWeak ? 1 : 0)
              .compareTo(a.topic.isWeak ? 1 : 0);
          if (weakCmp != 0) return weakCmp;
          return b.subject.examWeightPercent
              .compareTo(a.subject.examWeightPercent);
        });
        return list;

      case PlanStrategy.hardestFirst:
        list.sort((a, b) {
          final int diffCmp = b.topic.difficulty.index
              .compareTo(a.topic.difficulty.index);
          if (diffCmp != 0) return diffCmp;
          return (b.topic.isWeak ? 1 : 0).compareTo(a.topic.isWeak ? 1 : 0);
        });
        return list;

      case PlanStrategy.quickWins:
        list.sort((a, b) => a.neededMinutes.compareTo(b.neededMinutes));
        return list;

      case PlanStrategy.balancedMix:
        final Map<String, List<_CandidateTopic>> buckets = {};
        for (final _CandidateTopic c in list) {
          buckets.putIfAbsent(c.subject.id, () => []).add(c);
        }
        final List<_CandidateTopic> interleaved = [];
        bool addedAny = true;
        int round = 0;
        while (addedAny) {
          addedAny = false;
          for (final List<_CandidateTopic> bucket in buckets.values) {
            if (round < bucket.length) {
              interleaved.add(bucket[round]);
              addedAny = true;
            }
          }
          round++;
        }
        return interleaved;
    }
  }

  void clearFutureTasks() {
    final String tKey = todayKey;
    tasks.removeWhere((t) => !t.isCompleted && t.dateKey.compareTo(tKey) >= 0);
    notifyListeners();
    _save();
  }
}

extension _SlotPlaceholderHelper on DayTemplateSlot {
  bool get isBuiltInPlaceholder =>
      subjectName == 'Priority Subject' || subjectName == 'Subject 2';
}
