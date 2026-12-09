import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/keyless_web_engine.dart';

enum TopicStatus { notStarted, inProgress, completed }

enum DifficultyLevel { easy, medium, hard }

enum PriorityLevel { low, medium, high }

const List<Color> kSubjectColors = [
  Color(0xFF4F46E5),
  Color(0xFF0D9488),
  Color(0xFFF59E0B),
  Color(0xFF10B981),
  Color(0xFF7C3AED),
  Color(0xFF2563EB),
  Color(0xFFEF4444),
  Color(0xFFE11D48),
  Color(0xFF0891B2),
  Color(0xFFEA580C),
];

const List<IconData> kSubjectIcons = [
  Icons.science_rounded,
  Icons.calculate_rounded,
  Icons.biotech_rounded,
  Icons.menu_book_rounded,
  Icons.computer_rounded,
  Icons.history_edu_rounded,
  Icons.public_rounded,
  Icons.account_balance_rounded,
  Icons.psychology_rounded,
  Icons.translate_rounded,
];

class SyllabusLabels {
  final String subjectLabel;
  final String chapterLabel;
  final String topicLabel;
  final String subtopicLabel;

  const SyllabusLabels({
    this.subjectLabel = 'Subject',
    this.chapterLabel = 'Chapter',
    this.topicLabel = 'Topic',
    this.subtopicLabel = 'Subtopic',
  });

  Map<String, dynamic> toJson() => {
        'subjectLabel': subjectLabel,
        'chapterLabel': chapterLabel,
        'topicLabel': topicLabel,
        'subtopicLabel': subtopicLabel,
      };

  factory SyllabusLabels.fromJson(Map<String, dynamic> json) {
    return SyllabusLabels(
      subjectLabel: (json['subjectLabel'] as String?)?.trim().isNotEmpty == true
          ? json['subjectLabel'] as String
          : 'Subject',
      chapterLabel: (json['chapterLabel'] as String?)?.trim().isNotEmpty == true
          ? json['chapterLabel'] as String
          : 'Chapter',
      topicLabel: (json['topicLabel'] as String?)?.trim().isNotEmpty == true
          ? json['topicLabel'] as String
          : 'Topic',
      subtopicLabel:
          (json['subtopicLabel'] as String?)?.trim().isNotEmpty == true
              ? json['subtopicLabel'] as String
              : 'Subtopic',
    );
  }
}

/// Metadata for the active board/competitive duration blueprint.
class SyllabusPlanMeta {
  final String trackType; // 'Board' | 'Competitive' | 'Custom'
  final String boardOrExam; // e.g. 'CBSE', 'ICSE / ISC', 'JEE Main & Adv'
  final String studentClass; // e.g. 'Class 12', 'Class 10', 'Target / Aspirant'
  final int targetDays;
  final int dailyMinutesBudget;
  final int startDateMillis;

  const SyllabusPlanMeta({
    this.trackType = 'Board',
    this.boardOrExam = '',
    this.studentClass = '',
    this.targetDays = 60,
    this.dailyMinutesBudget = 180,
    this.startDateMillis = 0,
  });

  bool get hasActivePlan => boardOrExam.trim().isNotEmpty || startDateMillis > 0;

  DateTime get startDate => startDateMillis > 0
      ? DateTime.fromMillisecondsSinceEpoch(startDateMillis)
      : DateTime.now();

  DateTime get targetEndDate =>
      startDate.add(Duration(days: max(1, targetDays) - 1));

  int get coverageDays {
    if (targetDays <= 6) return max(1, targetDays);
    if (targetDays < 14) return max(1, (targetDays * 0.80).round());
    return (targetDays * 0.78).round().clamp(1, targetDays - 3);
  }

  int get revisionDays {
    if (targetDays <= 6) return 0;
    if (targetDays < 14) return max(0, targetDays - coverageDays);
    return (targetDays * 0.14).round().clamp(1, targetDays - coverageDays - 1);
  }

  int get mockDays => max(0, targetDays - coverageDays - revisionDays);

  SyllabusPlanMeta copyWith({
    String? trackType,
    String? boardOrExam,
    String? studentClass,
    int? targetDays,
    int? dailyMinutesBudget,
    int? startDateMillis,
  }) {
    return SyllabusPlanMeta(
      trackType: trackType ?? this.trackType,
      boardOrExam: boardOrExam ?? this.boardOrExam,
      studentClass: studentClass ?? this.studentClass,
      targetDays: targetDays ?? this.targetDays,
      dailyMinutesBudget: dailyMinutesBudget ?? this.dailyMinutesBudget,
      startDateMillis: startDateMillis ?? this.startDateMillis,
    );
  }

  Map<String, dynamic> toJson() => {
        'trackType': trackType,
        'boardOrExam': boardOrExam,
        'studentClass': studentClass,
        'targetDays': targetDays,
        'dailyMinutesBudget': dailyMinutesBudget,
        'startDateMillis': startDateMillis,
      };

  factory SyllabusPlanMeta.fromJson(Map<String, dynamic> json) {
    return SyllabusPlanMeta(
      trackType: (json['trackType'] as String?) ?? 'Board',
      boardOrExam: (json['boardOrExam'] as String?) ?? '',
      studentClass: (json['studentClass'] as String?) ?? '',
      targetDays: ((json['targetDays'] as num?)?.toInt() ?? 60).clamp(3, 365),
      dailyMinutesBudget:
          ((json['dailyMinutesBudget'] as num?)?.toInt() ?? 180)
              .clamp(30, 720),
      startDateMillis: (json['startDateMillis'] as num?)?.toInt() ?? 0,
    );
  }
}

class SubtopicItem {
  final String id;
  String title;
  bool isCompleted;

  SubtopicItem({
    required this.id,
    required this.title,
    this.isCompleted = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isCompleted': isCompleted,
      };

  factory SubtopicItem.fromJson(Map<String, dynamic> json) {
    return SubtopicItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}

class TopicItem {
  final String id;
  String title;
  TopicStatus status;
  DifficultyLevel difficulty;
  PriorityLevel weightage;
  int estimatedMinutes;
  bool isWeak;
  String notes;
  int revisionCount;
  bool theoryDone;
  bool notesDone;
  bool pyqDone;
  bool revisedDone;
  int confidenceRating; // 0 = unrated, 1..5 stars
  int lastRevisedMillis;
  int? plannedDay;
  List<SubtopicItem> subtopics;

  TopicItem({
    required this.id,
    required this.title,
    this.status = TopicStatus.notStarted,
    this.difficulty = DifficultyLevel.medium,
    this.weightage = PriorityLevel.medium,
    this.estimatedMinutes = 45,
    this.isWeak = false,
    this.notes = '',
    this.revisionCount = 0,
    this.theoryDone = false,
    this.notesDone = false,
    this.pyqDone = false,
    this.revisedDone = false,
    this.confidenceRating = 0,
    this.lastRevisedMillis = 0,
    this.plannedDay,
    List<SubtopicItem>? subtopics,
  }) : subtopics = subtopics ?? [];

  int get completedSubtopicsCount =>
      subtopics.where((s) => s.isCompleted).length;

  int get masteryStagesCompleted =>
      (theoryDone ? 1 : 0) +
      (notesDone ? 1 : 0) +
      (pyqDone ? 1 : 0) +
      (revisedDone ? 1 : 0);

  bool get needsRevision {
    if (status == TopicStatus.notStarted) return false;
    if (isWeak || (confidenceRating > 0 && confidenceRating <= 2)) return true;
    if (status == TopicStatus.completed && !revisedDone) return true;
    if (lastRevisedMillis > 0) {
      final int daysAgo = DateTime.now()
          .difference(DateTime.fromMillisecondsSinceEpoch(lastRevisedMillis))
          .inDays;
      return daysAgo >= 7;
    }
    return false;
  }

  double get progress {
    if (status == TopicStatus.completed) return 1.0;
    if (subtopics.isNotEmpty) {
      return completedSubtopicsCount / subtopics.length;
    }
    if (masteryStagesCompleted > 0) {
      return (masteryStagesCompleted / 4.0).clamp(0.0, 0.99);
    }
    if (status == TopicStatus.inProgress) return 0.5;
    return 0.0;
  }

  int get remainingMinutes {
    if (status == TopicStatus.completed) return 0;
    return (estimatedMinutes * (1.0 - progress)).round();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'status': status.index,
        'difficulty': difficulty.index,
        'weightage': weightage.index,
        'estimatedMinutes': estimatedMinutes,
        'isWeak': isWeak,
        'notes': notes,
        'revisionCount': revisionCount,
        'theoryDone': theoryDone,
        'notesDone': notesDone,
        'pyqDone': pyqDone,
        'revisedDone': revisedDone,
        'confidenceRating': confidenceRating,
        'lastRevisedMillis': lastRevisedMillis,
        'plannedDay': plannedDay,
        'subtopics': subtopics.map((s) => s.toJson()).toList(),
      };

  factory TopicItem.fromJson(Map<String, dynamic> json) {
    final int statusIdx = (json['status'] as num?)?.toInt() ?? 0;
    final int diffIdx = (json['difficulty'] as num?)?.toInt() ?? 1;
    final int weightIdx = (json['weightage'] as num?)?.toInt() ?? 1;
    final List<dynamic> rawSubs = json['subtopics'] as List<dynamic>? ?? [];

    return TopicItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      status:
          TopicStatus.values[statusIdx.clamp(0, TopicStatus.values.length - 1)],
      difficulty: DifficultyLevel
          .values[diffIdx.clamp(0, DifficultyLevel.values.length - 1)],
      weightage: PriorityLevel
          .values[weightIdx.clamp(0, PriorityLevel.values.length - 1)],
      estimatedMinutes:
          ((json['estimatedMinutes'] as num?)?.toInt() ?? 45).clamp(5, 600),
      isWeak: json['isWeak'] as bool? ?? false,
      notes: json['notes'] as String? ?? '',
      revisionCount: (json['revisionCount'] as num?)?.toInt() ?? 0,
      theoryDone: json['theoryDone'] as bool? ?? false,
      notesDone: json['notesDone'] as bool? ?? false,
      pyqDone: json['pyqDone'] as bool? ?? false,
      revisedDone: json['revisedDone'] as bool? ?? false,
      confidenceRating:
          ((json['confidenceRating'] as num?)?.toInt() ?? 0).clamp(0, 5),
      lastRevisedMillis: (json['lastRevisedMillis'] as num?)?.toInt() ?? 0,
      plannedDay: (json['plannedDay'] as num?)?.toInt(),
      subtopics: rawSubs
          .whereType>()
          .map(SubtopicItem.fromJson)
          .toList(),
    );
  }
}

class ChapterItem {
  final String id;
  String title;
  PriorityLevel weightage;
  List<TopicItem> topics;

  ChapterItem({
    required this.id,
    required this.title,
    this.weightage = PriorityLevel.medium,
    List<TopicItem>? topics,
  }) : topics = topics ?? [];

  int get totalTopics => topics.length;

  int get completedTopics =>
      topics.where((t) => t.status == TopicStatus.completed).length;

  int get inProgressTopics =>
      topics.where((t) => t.status == TopicStatus.inProgress).length;

  int get notStartedTopics =>
      topics.where((t) => t.status == TopicStatus.notStarted).length;

  int get weakTopicsCount => topics.where((t) => t.isWeak).length;

  int get remainingMinutes =>
      topics.fold(0, (sum, t) => sum + t.remainingMinutes);

  int? get plannedStartDay {
    int? minDay;
    for (final TopicItem t in topics) {
      if (t.plannedDay != null) {
        minDay = minDay == null ? t.plannedDay! : min(minDay, t.plannedDay!);
      }
    }
    return minDay;
  }

  int? get plannedEndDay {
    int? maxDay;
    for (final TopicItem t in topics) {
      if (t.plannedDay != null) {
        maxDay = maxDay == null ? t.plannedDay! : max(maxDay, t.plannedDay!);
      }
    }
    return maxDay;
  }

  double get progress {
    if (topics.isEmpty) return 0.0;
    final double sum = topics.fold(0.0, (acc, t) => acc + t.progress);
    return sum / topics.length;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'weightage': weightage.index,
        'topics': topics.map((t) => t.toJson()).toList(),
      };

  factory ChapterItem.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawTopics = json['topics'] as List<dynamic>? ?? [];
    final int weightIdx = (json['weightage'] as num?)?.toInt() ?? 1;
    return ChapterItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      weightage: PriorityLevel
          .values[weightIdx.clamp(0, PriorityLevel.values.length - 1)],
      topics: rawTopics
          .whereType>()
          .map(TopicItem.fromJson)
          .toList(),
    );
  }
}

class SubjectItem {
  final String id;
  String name;
  int colorIndex;
  int iconIndex;
  PriorityLevel priority;
  int examWeightPercent;
  String boardOrExam;
  String studentClass;
  List<ChapterItem> chapters;

  SubjectItem({
    required this.id,
    required this.name,
    this.colorIndex = 0,
    this.iconIndex = 0,
    this.priority = PriorityLevel.medium,
    this.examWeightPercent = 25,
    this.boardOrExam = '',
    this.studentClass = '',
    List<ChapterItem>? chapters,
  }) : chapters = chapters ?? [];

  Color get color =>
      kSubjectColors[colorIndex.clamp(0, kSubjectColors.length - 1)];

  IconData get icon =>
      kSubjectIcons[iconIndex.clamp(0, kSubjectIcons.length - 1)];

  int get totalTopics => chapters.fold(0, (sum, ch) => sum + ch.totalTopics);

  int get completedTopics =>
      chapters.fold(0, (sum, ch) => sum + ch.completedTopics);

  int get inProgressTopics =>
      chapters.fold(0, (sum, ch) => sum + ch.inProgressTopics);

  int get notStartedTopics =>
      chapters.fold(0, (sum, ch) => sum + ch.notStartedTopics);

  int get weakTopicsCount =>
      chapters.fold(0, (sum, ch) => sum + ch.weakTopicsCount);

  int get hardTopicsCount => chapters.fold(
        0,
        (sum, ch) =>
            sum +
            ch.topics
                .where((t) => t.difficulty == DifficultyLevel.hard)
                .length,
      );

  int get remainingMinutes =>
      chapters.fold(0, (sum, ch) => sum + ch.remainingMinutes);

  double get progress {
    if (totalTopics == 0) return 0.0;
    double weightedSum = 0.0;
    for (final ChapterItem ch in chapters) {
      for (final TopicItem t in ch.topics) {
        weightedSum += t.progress;
      }
    }
    return weightedSum / totalTopics;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'colorIndex': colorIndex,
        'iconIndex': iconIndex,
        'priority': priority.index,
        'examWeightPercent': examWeightPercent,
        'boardOrExam': boardOrExam,
        'studentClass': studentClass,
        'chapters': chapters.map((c) => c.toJson()).toList(),
      };

  factory SubjectItem.fromJson(Map<String, dynamic> json) {
    final int prioIdx = (json['priority'] as num?)?.toInt() ?? 1;
    final List<dynamic> rawChapters = json['chapters'] as List<dynamic>? ?? [];
    return SubjectItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      colorIndex: (json['colorIndex'] as num?)?.toInt() ?? 0,
      iconIndex: (json['iconIndex'] as num?)?.toInt() ?? 0,
      priority: PriorityLevel
          .values[prioIdx.clamp(0, PriorityLevel.values.length - 1)],
      examWeightPercent:
          ((json['examWeightPercent'] as num?)?.toInt() ?? 25).clamp(0, 100),
      boardOrExam: (json['boardOrExam'] as String?) ?? '',
      studentClass: (json['studentClass'] as String?) ?? '',
      chapters: rawChapters
          .whereType>()
          .map(ChapterItem.fromJson)
          .toList(),
    );
  }
}

/// One scheduled topic slot inside the Day-by-Day Roadmap view.
class RoadmapTopicSlot {
  final SubjectItem subject;
  final ChapterItem chapter;
  final TopicItem topic;

  const RoadmapTopicSlot({
    required this.subject,
    required this.chapter,
    required this.topic,
  });
}

class SyllabusController extends ChangeNotifier {
  static const String _kSyllabusStorageKey = 'sp_syllabus_data_v1';

  int _idSeed = 0;
  List<SubjectItem> subjects = [];
  SyllabusLabels labels = const SyllabusLabels();
  SyllabusPlanMeta planMeta = const SyllabusPlanMeta();

  String nextId(String prefix) {
    _idSeed++;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idSeed';
  }

  int get totalChapters =>
      subjects.fold(0, (sum, s) => sum + s.chapters.length);

  int get totalTopics => subjects.fold(0, (sum, s) => sum + s.totalTopics);

  int get completedTopics =>
      subjects.fold(0, (sum, s) => sum + s.completedTopics);

  int get inProgressTopics =>
      subjects.fold(0, (sum, s) => sum + s.inProgressTopics);

  int get notStartedTopics =>
      subjects.fold(0, (sum, s) => sum + s.notStartedTopics);

  int get weakTopicsCount =>
      subjects.fold(0, (sum, s) => sum + s.weakTopicsCount);

  int get hardTopicsCount =>
      subjects.fold(0, (sum, s) => sum + s.hardTopicsCount);

  int get remainingMinutes =>
      subjects.fold(0, (sum, s) => sum + s.remainingMinutes);

  int get needsRevisionCount {
    int count = 0;
    for (final SubjectItem s in subjects) {
      for (final ChapterItem c in s.chapters) {
        for (final TopicItem t in c.topics) {
          if (t.needsRevision) count++;
        }
      }
    }
    return count;
  }

  int get requiredDailyMinutes {
    if (remainingMinutes <= 0) return 0;
    final int cov = max(1, planMeta.coverageDays);
    return (remainingMinutes / cov).ceil();
  }

  double get overallProgress {
    if (totalTopics == 0) return 0.0;
    double sum = 0.0;
    for (final SubjectItem s in subjects) {
      for (final ChapterItem c in s.chapters) {
        for (final TopicItem t in c.topics) {
          sum += t.progress;
        }
      }
    }
    return sum / totalTopics;
  }

  SubjectItem? get lowestProgressSubject {
    final List<SubjectItem> withTopics =
        subjects.where((s) => s.totalTopics > 0).toList();
    if (withTopics.isEmpty) return null;
    SubjectItem lowest = withTopics.first;
    for (final SubjectItem s in withTopics) {
      if (s.progress < lowest.progress) {
        lowest = s;
      }
    }
    return lowest;
  }

  /// Groups all planned topics by their assigned Day number (1..targetDays).
  Map<int, List<RoadmapTopicSlot>> get roadmapByDay {
    final Map<int, List<RoadmapTopicSlot>> map = {};
    for (final SubjectItem s in subjects) {
      for (final ChapterItem c in s.chapters) {
        for (final TopicItem t in c.topics) {
          final int? d = t.plannedDay;
          if (d != null && d > 0) {
            map.putIfAbsent(d, () => <RoadmapTopicSlot>[]).add(
                  RoadmapTopicSlot(subject: s, chapter: c, topic: t),
                );
          }
        }
      }
    }
    return map;
  }

  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_kSyllabusStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final Map<String, dynamic> decoded =
            jsonDecode(raw) as Map<String, dynamic>;
        if (decoded['labels'] is Map<String, dynamic>) {
          labels = SyllabusLabels.fromJson(
            decoded['labels'] as Map<String, dynamic>,
          );
        }
        if (decoded['planMeta'] is Map<String, dynamic>) {
          planMeta = SyllabusPlanMeta.fromJson(
            decoded['planMeta'] as Map<String, dynamic>,
          );
        }
        final List<dynamic> rawSubjects =
            decoded['subjects'] as List<dynamic>? ?? [];
        subjects = rawSubjects
            .whereType>()
            .map(SubjectItem.fromJson)
            .toList();
      } else {
        subjects = [];
      }
    } catch (_) {
      subjects = [];
    }
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String encoded = jsonEncode({
        'labels': labels.toJson(),
        'planMeta': planMeta.toJson(),
        'subjects': subjects.map((s) => s.toJson()).toList(),
      });
      await prefs.setString(_kSyllabusStorageKey, encoded);
    } catch (_) {}
  }

  SubjectItem addSubject({
    required String name,
    required int colorIndex,
    required int iconIndex,
    required PriorityLevel priority,
    required int examWeightPercent,
    String boardOrExam = '',
    String studentClass = '',
  }) {
    final SubjectItem created = SubjectItem(
      id: nextId('sub'),
      name: name.trim(),
      colorIndex: colorIndex,
      iconIndex: iconIndex,
      priority: priority,
      examWeightPercent: examWeightPercent,
      boardOrExam: boardOrExam.trim(),
      studentClass: studentClass.trim(),
    );
    subjects.add(created);
    notifyListeners();
    _save();
    return created;
  }

  SubjectItem importGeneratedSubject(SubjectItem subject) {
    subjects.add(subject);
    notifyListeners();
    _save();
    return subject;
  }

  /// Imports a complete Board or Competitive syllabus and builds its Day-by-Day Roadmap.
  void importBlueprintAndBuildPlan({
    required List<SubjectItem> newSubjects,
    required SyllabusPlanMeta meta,
    bool replaceExisting = false,
  }) {
    if (replaceExisting) {
      subjects = List<SubjectItem>.from(newSubjects);
    } else {
      subjects.addAll(newSubjects);
    }
    planMeta = meta.copyWith(
      startDateMillis: meta.startDateMillis > 0
          ? meta.startDateMillis
          : DateTime.now().millisecondsSinceEpoch,
    );
    _assignTopicsAcrossDays(onlyPending: false);
    notifyListeners();
    _save();
  }

  /// Recalculates the Day-by-Day schedule for all current subjects for a new duration.
  void recalculateDurationPlan({
    required int targetDays,
    required int dailyMinutesBudget,
    String? trackType,
    String? boardOrExam,
    String? studentClass,
    bool onlyPending = true,
  }) {
    planMeta = planMeta.copyWith(
      trackType: trackType ?? planMeta.trackType,
      boardOrExam: boardOrExam ?? planMeta.boardOrExam,
      studentClass: studentClass ?? planMeta.studentClass,
      targetDays: targetDays.clamp(3, 365),
      dailyMinutesBudget: dailyMinutesBudget.clamp(30, 720),
      startDateMillis: DateTime.now().millisecondsSinceEpoch,
    );
    _assignTopicsAcrossDays(onlyPending: onlyPending);
    notifyListeners();
    _save();
  }

  /// Round-robin chapter interleaving across subjects so each day stays balanced.
  void _assignTopicsAcrossDays({required bool onlyPending}) {
    final int covDays = max(1, planMeta.coverageDays);

    // Clear old day tags on topics being re-planned
    final List<List<TopicItem>> perSubjectQueues = [];
    for (final SubjectItem sub in subjects) {
      final List<TopicItem> q = [];
      for (final ChapterItem ch in sub.chapters) {
        for (final TopicItem t in ch.topics) {
          if (onlyPending && t.status == TopicStatus.completed) {
            t.plannedDay = null;
            continue;
          }
          q.add(t);
        }
      }
      if (q.isNotEmpty) {
        perSubjectQueues.add(q);
      }
    }

    if (perSubjectQueues.isEmpty) return;

    // Interleave 2 topics per subject at a time for smooth multi-subject daily study
    final List<TopicItem> ordered = [];
    final List<int> cursors = List<int>.filled(perSubjectQueues.length, 0);
    bool addedAny = true;
    while (addedAny) {
      addedAny = false;
      for (int sIdx = 0; sIdx < perSubjectQueues.length; sIdx++) {
        final List<TopicItem> q = perSubjectQueues[sIdx];
        for (int take = 0; take < 2; take++) {
          if (cursors[sIdx] < q.length) {
            ordered.add(q[cursors[sIdx]++]);
            addedAny = true;
          }
        }
      }
    }

    final int totalMins = ordered.fold(
      0,
      (sum, t) => sum + max(15, t.remainingMinutes > 0 ? t.remainingMinutes : t.estimatedMinutes),
    );
    final double targetPerDay = max(25.0, totalMins / covDays);

    int currentDay = 1;
    double accumulated = 0.0;

    for (int i = 0; i < ordered.length; i++) {
      final TopicItem t = ordered[i];
      final int mins = max(
        15,
        t.remainingMinutes > 0 ? t.remainingMinutes : t.estimatedMinutes,
      );

      if (accumulated > 0 &&
          (accumulated + mins) > (targetPerDay * 1.18) &&
          currentDay < covDays) {
        currentDay++;
        accumulated = 0.0;
      }

      t.plannedDay = currentDay;
      accumulated += mins;

      // Ensure topics spread smoothly up to covDays when there are fewer topics than days
      if (ordered.length <= covDays) {
        final int spreadDay =
            (((i + 1) * covDays) / ordered.length).ceil().clamp(1, covDays);
        t.plannedDay = spreadDay;
      }
    }
  }

  void updateSubject({
    required String subjectId,
    required String name,
    required int colorIndex,
    required int iconIndex,
    required PriorityLevel priority,
    required int examWeightPercent,
    String? boardOrExam,
    String? studentClass,
  }) {
    final SubjectItem? subject = _findSubject(subjectId);
    if (subject == null) return;
    subject.name = name.trim();
    subject.colorIndex = colorIndex;
    subject.iconIndex = iconIndex;
    subject.priority = priority;
    subject.examWeightPercent = examWeightPercent;
    if (boardOrExam != null) subject.boardOrExam = boardOrExam.trim();
    if (studentClass != null) subject.studentClass = studentClass.trim();
    notifyListeners();
    _save();
  }

  void deleteSubject(String subjectId) {
    subjects.removeWhere((s) => s.id == subjectId);
    notifyListeners();
    _save();
  }

  void addChapter({
    required String subjectId,
    required String title,
    PriorityLevel weightage = PriorityLevel.medium,
  }) {
    final SubjectItem? subject = _findSubject(subjectId);
    if (subject == null) return;
    subject.chapters.add(
      ChapterItem(
        id: nextId('ch'),
        title: title.trim(),
        weightage: weightage,
      ),
    );
    notifyListeners();
    _save();
  }

  void updateChapter({
    required String subjectId,
    required String chapterId,
    required String title,
    PriorityLevel? weightage,
  }) {
    final ChapterItem? chapter = _findChapter(subjectId, chapterId);
    if (chapter == null) return;
    chapter.title = title.trim();
    if (weightage != null) chapter.weightage = weightage;
    notifyListeners();
    _save();
  }

  void cycleChapterWeightage({
    required String subjectId,
    required String chapterId,
  }) {
    final ChapterItem? chapter = _findChapter(subjectId, chapterId);
    if (chapter == null) return;
    final int next = (chapter.weightage.index + 1) % PriorityLevel.values.length;
    chapter.weightage = PriorityLevel.values[next];
    notifyListeners();
    _save();
  }

  void deleteChapter({required String subjectId, required String chapterId}) {
    final SubjectItem? subject = _findSubject(subjectId);
    if (subject == null) return;
    subject.chapters.removeWhere((c) => c.id == chapterId);
    notifyListeners();
    _save();
  }

  void addTopic({
    required String subjectId,
    required String chapterId,
    required String title,
    required DifficultyLevel difficulty,
    required int estimatedMinutes,
    required bool isWeak,
    required String notes,
    PriorityLevel weightage = PriorityLevel.medium,
  }) {
    final ChapterItem? chapter = _findChapter(subjectId, chapterId);
    if (chapter == null) return;
    chapter.topics.add(
      TopicItem(
        id: nextId('top'),
        title: title.trim(),
        difficulty: difficulty,
        weightage: weightage,
        estimatedMinutes: estimatedMinutes,
        isWeak: isWeak,
        notes: notes.trim(),
      ),
    );
    notifyListeners();
    _save();
  }

  void updateTopic({
    required String subjectId,
    required String chapterId,
    required String topicId,
    required String title,
    required TopicStatus status,
    required DifficultyLevel difficulty,
    required int estimatedMinutes,
    required bool isWeak,
    required String notes,
    PriorityLevel? weightage,
    int? confidenceRating,
  }) {
    final TopicItem? topic = _findTopic(subjectId, chapterId, topicId);
    if (topic == null) return;
    topic.title = title.trim();
    topic.status = status;
    topic.difficulty = difficulty;
    if (weightage != null) topic.weightage = weightage;
    if (confidenceRating != null) {
      topic.confidenceRating = confidenceRating.clamp(0, 5);
    }
    topic.estimatedMinutes = estimatedMinutes;
    topic.isWeak = isWeak;
    topic.notes = notes.trim();
    notifyListeners();
    _save();
  }

  void deleteTopic({
    required String subjectId,
    required String chapterId,
    required String topicId,
  }) {
    final ChapterItem? chapter = _findChapter(subjectId, chapterId);
    if (chapter == null) return;
    chapter.topics.removeWhere((t) => t.id == topicId);
    notifyListeners();
    _save();
  }

  void cycleTopicStatus({
    required String subjectId,
    required String chapterId,
    required String topicId,
  }) {
    final TopicItem? topic = _findTopic(subjectId, chapterId, topicId);
    if (topic == null) return;
    switch (topic.status) {
      case TopicStatus.notStarted:
        topic.status = TopicStatus.inProgress;
        topic.theoryDone = true;
        break;
      case TopicStatus.inProgress:
        topic.status = TopicStatus.completed;
        topic.theoryDone = true;
        topic.notesDone = true;
        for (final SubtopicItem sub in topic.subtopics) {
          sub.isCompleted = true;
        }
        break;
      case TopicStatus.completed:
        topic.status = TopicStatus.notStarted;
        topic.theoryDone = false;
        topic.notesDone = false;
        topic.pyqDone = false;
        topic.revisedDone = false;
        for (final SubtopicItem sub in topic.subtopics) {
          sub.isCompleted = false;
        }
        break;
    }
    notifyListeners();
    _save();
  }

  /// Toggles one of the 4 mastery stages: 'theory', 'notes', 'pyq', 'revised'.
  void toggleTopicMasteryStage({
    required String subjectId,
    required String chapterId,
    required String topicId,
    required String stage,
  }) {
    final TopicItem? topic = _findTopic(subjectId, chapterId, topicId);
    if (topic == null) return;
    switch (stage) {
      case 'theory':
        topic.theoryDone = !topic.theoryDone;
        break;
      case 'notes':
        topic.notesDone = !topic.notesDone;
        break;
      case 'pyq':
        topic.pyqDone = !topic.pyqDone;
        break;
      case 'revised':
        topic.revisedDone = !topic.revisedDone;
        if (topic.revisedDone) {
          topic.revisionCount++;
          topic.lastRevisedMillis = DateTime.now().millisecondsSinceEpoch;
        }
        break;
    }

    if (topic.theoryDone &&
        topic.notesDone &&
        topic.pyqDone &&
        topic.revisedDone) {
      topic.status = TopicStatus.completed;
    } else if (topic.masteryStagesCompleted > 0) {
      if (topic.status == TopicStatus.notStarted) {
        topic.status = TopicStatus.inProgress;
      }
    } else if (topic.subtopics.isEmpty) {
      topic.status = TopicStatus.notStarted;
    }
    notifyListeners();
    _save();
  }

  void setTopicConfidence({
    required String subjectId,
    required String chapterId,
    required String topicId,
    required int stars,
  }) {
    final TopicItem? topic = _findTopic(subjectId, chapterId, topicId);
    if (topic == null) return;
    topic.confidenceRating = stars.clamp(0, 5);
    if (stars > 0 && stars <= 2) {
      topic.isWeak = true;
    }
    notifyListeners();
    _save();
  }

  void toggleTopicWeak({
    required String subjectId,
    required String chapterId,
    required String topicId,
  }) {
    final TopicItem? topic = _findTopic(subjectId, chapterId, topicId);
    if (topic == null) return;
    topic.isWeak = !topic.isWeak;
    notifyListeners();
    _save();
  }

  void addSubtopic({
    required String subjectId,
    required String chapterId,
    required String topicId,
    required String title,
  }) {
    final TopicItem? topic = _findTopic(subjectId, chapterId, topicId);
    if (topic == null) return;
    topic.subtopics.add(
      SubtopicItem(id: nextId('subt'), title: title.trim()),
    );
    if (topic.status == TopicStatus.completed) {
      topic.status = TopicStatus.inProgress;
    }
    notifyListeners();
    _save();
  }

  void toggleSubtopic({
    required String subjectId,
    required String chapterId,
    required String topicId,
    required String subtopicId,
  }) {
    final TopicItem? topic = _findTopic(subjectId, chapterId, topicId);
    if (topic == null) return;
    for (final SubtopicItem sub in topic.subtopics) {
      if (sub.id == subtopicId) {
        sub.isCompleted = !sub.isCompleted;
        break;
      }
    }
    if (topic.subtopics.isNotEmpty) {
      final int done = topic.completedSubtopicsCount;
      if (done == topic.subtopics.length) {
        topic.status = TopicStatus.completed;
      } else if (done > 0) {
        topic.status = TopicStatus.inProgress;
      } else {
        topic.status = TopicStatus.notStarted;
      }
    }
    notifyListeners();
    _save();
  }

  void deleteSubtopic({
    required String subjectId,
    required String chapterId,
    required String topicId,
    required String subtopicId,
  }) {
    final TopicItem? topic = _findTopic(subjectId, chapterId, topicId);
    if (topic == null) return;
    topic.subtopics.removeWhere((s) => s.id == subtopicId);
    notifyListeners();
    _save();
  }

  void updateLabels(SyllabusLabels newLabels) {
    labels = newLabels;
    notifyListeners();
    _save();
  }

  void clearAllSubjects() {
    subjects.clear();
    planMeta = const SyllabusPlanMeta();
    notifyListeners();
    _save();
  }

  void resetToSampleSyllabus() {
    labels = const SyllabusLabels();
    subjects = _buildStarterSyllabus();
    notifyListeners();
    _save();
  }

  SubjectItem? _findSubject(String subjectId) {
    for (final SubjectItem s in subjects) {
      if (s.id == subjectId) return s;
    }
    return null;
  }

  ChapterItem? _findChapter(String subjectId, String chapterId) {
    final SubjectItem? subject = _findSubject(subjectId);
    if (subject == null) return null;
    for (final ChapterItem c in subject.chapters) {
      if (c.id == chapterId) return c;
    }
    return null;
  }

  TopicItem? _findTopic(String subjectId, String chapterId, String topicId) {
    final ChapterItem? chapter = _findChapter(subjectId, chapterId);
    if (chapter == null) return null;
    for (final TopicItem t in chapter.topics) {
      if (t.id == topicId) return t;
    }
    return null;
  }

  List<SubjectItem> _buildStarterSyllabus() {
    return [
      SubjectItem(
        id: nextId('sub'),
        name: 'Physics',
        colorIndex: 0,
        iconIndex: 0,
        priority: PriorityLevel.high,
        examWeightPercent: 30,
        boardOrExam: 'CBSE',
        studentClass: 'Class 12',
        chapters: [
          ChapterItem(
            id: nextId('ch'),
            title: 'Electrostatics & Capacitance',
            weightage: PriorityLevel.high,
            topics: [
              TopicItem(
                id: nextId('top'),
                title: 'Coulomb\'s Law & Gauss\'s Law Applications',
                status: TopicStatus.notStarted,
                difficulty: DifficultyLevel.medium,
                weightage: PriorityLevel.high,
                estimatedMinutes: 60,
              ),
              TopicItem(
                id: nextId('top'),
                title: 'Parallel Plate Capacitor & Dielectrics',
                status: TopicStatus.notStarted,
                difficulty: DifficultyLevel.hard,
                weightage: PriorityLevel.high,
                estimatedMinutes: 70,
                isWeak: true,
              ),
            ],
          ),
        ],
      ),
    ];
  }
}

// =============================================================================
// MARKET-READY INDIAN BOARDS & COMPETITIVE EXAMS CURRICULUM ENGINE
// =============================================================================

class _ChapterSpec {
  final String title;
  final PriorityLevel weightage;
  final List<String> topics;
  final int minsPerTopic;
  final DifficultyLevel difficulty;

  const _ChapterSpec(
    this.title,
    this.weightage,
    this.topics, {
    this.minsPerTopic = 50,
    this.difficulty = DifficultyLevel.medium,
  });
}

class SyllabusCurriculumBank {
  static const List<String> schoolBoards = [
    'CBSE',
    'ICSE / ISC',
    'UP Board',
    'Maharashtra Board',
    'Bihar Board',
    'MP / RBSE / State Board',
  ];

  static const List<String> schoolClasses = [
    'Class 9',
    'Class 10',
    'Class 11',
    'Class 12',
  ];

  static const List<String> competitiveExams = [
    'JEE Main & Advanced',
    'NEET UG',
    'CUET UG',
    'NDA',
    'UPSC CSE',
    'SSC CGL',
    'Banking (IBPS / SBI)',
    'GATE (CS)',
    'CAT',
    'CLAT',
  ];

  static List<String> subjectsForSchoolClass(String studentClass) {
    switch (studentClass) {
      case 'Class 9':
      case 'Class 10':
        return const [
          'Mathematics',
          'Science',
          'Social Science',
          'English',
          'Hindi',
          'Computer / IT',
        ];
      case 'Class 11':
      case 'Class 12':
      default:
        return const [
          'Physics',
          'Chemistry',
          'Mathematics',
          'Biology',
          'Computer Science',
          'English',
          'Accountancy',
          'Economics',
          'Business Studies',
        ];
    }
  }

  static List<String> subjectsForCompetitiveExam(String exam) {
    switch (exam) {
      case 'JEE Main & Advanced':
        return const ['Physics', 'Chemistry', 'Mathematics'];
      case 'NEET UG':
        return const ['Physics', 'Chemistry', 'Botany', 'Zoology'];
      case 'CUET UG':
        return const [
          'English',
          'General Test',
          'Physics',
          'Chemistry',
          'Mathematics',
          'Biology',
          'Economics',
          'Accountancy',
        ];
      case 'NDA':
        return const [
          'NDA Mathematics',
          'English',
          'General Science',
          'General Studies',
        ];
      case 'UPSC CSE':
        return const [
          'GS-1 History & Geography',
          'GS-2 Polity & Governance',
          'GS-3 Economy & Sci-Tech',
          'GS-4 Ethics & Integrity',
          'CSAT Aptitude',
        ];
      case 'SSC CGL':
        return const [
          'Quantitative Aptitude',
          'Reasoning & Intelligence',
          'English Comprehension',
          'General Awareness',
        ];
      case 'Banking (IBPS / SBI)':
        return const [
          'Quantitative Aptitude',
          'Reasoning Ability',
          'English Language',
          'Banking & Financial Awareness',
        ];
      case 'GATE (CS)':
        return const [
          'Engineering & Discrete Maths',
          'DSA & Algorithms',
          'OS & DBMS',
          'Networks & COA',
          'TOC & Compiler Design',
        ];
      case 'CAT':
        return const [
          'VARC (Verbal & RC)',
          'DILR (Data & Logic)',
          'Quantitative Ability',
        ];
      case 'CLAT':
        return const [
          'Legal Reasoning',
          'Logical Reasoning',
          'English Language',
          'Current Affairs & GK',
          'Quantitative Techniques',
        ];
      default:
        return const ['Physics', 'Chemistry', 'Mathematics'];
    }
  }

  static int _iconIndexForSubject(String name) {
    final String l = name.toLowerCase();
    if (l.contains('math') || l.contains('quant') || l.contains('csat')) {
      return 1;
    }
    if (l.contains('bio') || l.contains('botany') || l.contains('zoology')) {
      return 2;
    }
    if (l.contains('comp') ||
        l.contains('dsa') ||
        l.contains('os') ||
        l.contains('network') ||
        l.contains('toc') ||
        l.contains('it')) {
      return 4;
    }
    if (l.contains('history') || l.contains('social') || l.contains('gk')) {
      return 5;
    }
    if (l.contains('geo') || l.contains('current') || l.contains('general')) {
      return 6;
    }
    if (l.contains('econ') ||
        l.contains('account') ||
        l.contains('bank') ||
        l.contains('polity') ||
        l.contains('business') ||
        l.contains('legal')) {
      return 7;
    }
    if (l.contains('reason') || l.contains('ethics') || l.contains('dilr')) {
      return 8;
    }
    if (l.contains('english') || l.contains('hindi') || l.contains('varc')) {
      return 9;
    }
    if (l.contains('phys') || l.contains('chem') || l.contains('science')) {
      return 0;
    }
    return 3;
  }

  /// Builds a rich, authentic Indian Board subject with board-specific nuances.
  static SubjectItem buildBoardSubject({
    required SyllabusController syllabus,
    required String board,
    required String studentClass,
    required String subjectName,
    required int colorIndex,
    int examWeightPercent = 25,
  }) {
    final bool isIsc = board.contains('ICSE');
    final bool isState = !board.contains('CBSE') && !isIsc;
    final List<_ChapterSpec> specs = _boardChapters(
      studentClass: studentClass,
      subjectName: subjectName,
      isIsc: isIsc,
      isState: isState,
    );

    final String boardTip = isIsc
        ? 'ISC/ICSE Focus: Practice crisp derivations, structured long answers & specimen papers.'
        : (isState
            ? '$board Focus: Cover full syllabus chapters, previous 5-year model papers & clean diagrams.'
            : 'CBSE Focus: Master NCERT back exercises, Assertion-Reason & Case-Study questions.');

    return _materializeSubject(
      syllabus: syllabus,
      name: subjectName,
      boardOrExam: board,
      studentClass: studentClass,
      colorIndex: colorIndex,
      examWeightPercent: examWeightPercent,
      specs: specs,
      defaultNote: boardTip,
    );
  }

  /// Builds a complete Competitive Exam subject with exam-tuned chapters & weightage.
  static SubjectItem buildCompetitiveSubject({
    required SyllabusController syllabus,
    required String exam,
    required String subjectName,
    required int colorIndex,
    int examWeightPercent = 30,
  }) {
    final List<_ChapterSpec> specs = _competitiveChapters(
      exam: exam,
      subjectName: subjectName,
    );

    final String examTip = exam.contains('JEE')
        ? 'JEE Target: Focus on multi-concept numericals & last 10 years JEE Main/Adv PYQs.'
        : (exam.contains('NEET')
            ? 'NEET Target: Line-by-line NCERT mastery + speed accuracy (45s/question).'
            : '$exam Target: Timed practice sets + PYQ pattern analysis.');

    return _materializeSubject(
      syllabus: syllabus,
      name: subjectName,
      boardOrExam: exam,
      studentClass: 'Competitive',
      colorIndex: colorIndex,
      examWeightPercent: examWeightPercent,
      specs: specs,
      defaultNote: examTip,
    );
  }

  /// Parses raw pasted syllabus text (NCERT index / coaching list) into a structured Subject.
  static SubjectItem buildFromBulkText({
    required SyllabusController syllabus,
    required String subjectName,
    required String rawText,
    required String boardOrExam,
    required String studentClass,
    required int colorIndex,
    int defaultTopicMinutes = 50,
  }) {
    final List<String> lines = rawText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final List<ChapterItem> chapters = [];
    ChapterItem? currentChapter;

    for (final String rawLine in lines) {
      // Detect "Chapter Name: topic1, topic2, topic3" format
      if (rawLine.contains(':') && !rawLine.startsWith('-') && !rawLine.startsWith('•')) {
        final int idx = rawLine.indexOf(':');
        final String chTitle = _cleanPrefix(rawLine.substring(0, idx));
        final String rest = rawLine.substring(idx + 1).trim();
        final List<String> splitTopics = rest
            .split(RegExp(r'[,;|]'))
            .map((t) => _cleanPrefix(t))
            .where((t) => t.isNotEmpty)
            .toList();

        currentChapter = ChapterItem(
          id: syllabus.nextId('ch'),
          title: chTitle.isEmpty ? 'Unit ${chapters.length + 1}' : chTitle,
          weightage: PriorityLevel.medium,
          topics: splitTopics.isEmpty
              ? [
                  TopicItem(
                    id: syllabus.nextId('top'),
                    title: '$chTitle — Core Concepts & Practice',
                    estimatedMinutes: defaultTopicMinutes,
                  ),
                ]
              : splitTopics
                  .map(
                    (t) => TopicItem(
                      id: syllabus.nextId('top'),
                      title: t,
                      estimatedMinutes: defaultTopicMinutes,
                    ),
                  )
                  .toList(),
        );
        chapters.add(currentChapter);
        continue;
      }

      // Detect sub-bullets belonging to current chapter
      final bool isSubBullet = rawLine.startsWith('-') ||
          rawLine.startsWith('•') ||
          rawLine.startsWith('*');
      final String cleaned = _cleanPrefix(rawLine);
      if (cleaned.isEmpty) continue;

      if (isSubBullet && currentChapter != null) {
        currentChapter.topics.add(
          TopicItem(
            id: syllabus.nextId('top'),
            title: cleaned,
            estimatedMinutes: defaultTopicMinutes,
          ),
        );
      } else {
        // Standalone chapter line -> create chapter with 2 structured study topics
        currentChapter = ChapterItem(
          id: syllabus.nextId('ch'),
          title: cleaned,
          weightage: PriorityLevel.medium,
          topics: [
            TopicItem(
              id: syllabus.nextId('top'),
              title: '$cleaned — Concepts & Notes',
              estimatedMinutes: defaultTopicMinutes,
            ),
            TopicItem(
              id: syllabus.nextId('top'),
              title: '$cleaned — Questions & PYQs',
              estimatedMinutes: (defaultTopicMinutes * 0.8).round().clamp(20, 120),
            ),
          ],
        );
        chapters.add(currentChapter);
      }
    }

    if (chapters.isEmpty) {
      chapters.add(
        ChapterItem(
          id: syllabus.nextId('ch'),
          title: 'Unit 1: Core Fundamentals',
          topics: [
            TopicItem(
              id: syllabus.nextId('top'),
              title: 'Core Concepts & Practice',
              estimatedMinutes: defaultTopicMinutes,
            ),
          ],
        ),
      );
    }

    return SubjectItem(
      id: syllabus.nextId('sub'),
      name: subjectName.trim(),
      colorIndex: colorIndex % kSubjectColors.length,
      iconIndex: _iconIndexForSubject(subjectName),
      priority: PriorityLevel.high,
      examWeightPercent: 25,
      boardOrExam: boardOrExam,
      studentClass: studentClass,
      chapters: chapters,
    );
  }

  static String _cleanPrefix(String s) {
    return s
        .replaceFirst(RegExp(r'^[\-\•\*\d]+[\.\)\:]?\s*'), '')
        .replaceFirst(RegExp(r'^(chapter|unit|ch)\s*\d*[\.\:\-]\s*', caseSensitive: false), '')
        .trim();
  }

  static SubjectItem _materializeSubject({
    required SyllabusController syllabus,
    required String name,
    required String boardOrExam,
    required String studentClass,
    required int colorIndex,
    required int examWeightPercent,
    required List<_ChapterSpec> specs,
    required String defaultNote,
  }) {
    final List<ChapterItem> chapters = specs.map((spec) {
      return ChapterItem(
        id: syllabus.nextId('ch'),
        title: spec.title,
        weightage: spec.weightage,
        topics: spec.topics.map((topicTitle) {
          return TopicItem(
            id: syllabus.nextId('top'),
            title: topicTitle,
            difficulty: spec.difficulty,
            weightage: spec.weightage,
            estimatedMinutes: spec.minsPerTopic,
            notes: defaultNote,
          );
        }).toList(),
      );
    }).toList();

    return SubjectItem(
      id: syllabus.nextId('sub'),
      name: name,
      colorIndex: colorIndex % kSubjectColors.length,
      iconIndex: _iconIndexForSubject(name),
      priority: PriorityLevel.high,
      examWeightPercent: examWeightPercent,
      boardOrExam: boardOrExam,
      studentClass: studentClass,
      chapters: chapters,
    );
  }

  static List<_ChapterSpec> _boardChapters({
    required String studentClass,
    required String subjectName,
    required bool isIsc,
    required bool isState,
  }) {
    final String sub = subjectName.toLowerCase();

    // ---------------- CLASS 12 ----------------
    if (studentClass == 'Class 12') {
      if (sub == 'physics') {
        return [
          const _ChapterSpec('Electric Charges & Fields', PriorityLevel.high, ['Coulomb\'s Law & Electric Field', 'Electric Dipole & Torque', 'Gauss\'s Law & Applications'], minsPerTopic: 55),
          const _ChapterSpec('Electrostatic Potential & Capacitance', PriorityLevel.high, ['Electric Potential & Equipotential Surfaces', 'Parallel Plate Capacitor & Dielectrics'], minsPerTopic: 55, difficulty: DifficultyLevel.hard),
          const _ChapterSpec('Current Electricity', PriorityLevel.high, ['Drift Velocity, Ohm\'s Law & Cells', 'Kirchhoff\'s Laws & Wheatstone Bridge'], minsPerTopic: 50),
          const _ChapterSpec('Moving Charges & Magnetism', PriorityLevel.high, ['Biot-Savart & Ampere\'s Circuital Law', 'Lorentz Force, Cyclotron & Galvanometer'], minsPerTopic: 55, difficulty: DifficultyLevel.hard),
          const _ChapterSpec('Magnetism & Matter', PriorityLevel.low, ['Bar Magnet & Magnetic Properties of Materials'], minsPerTopic: 40, difficulty: DifficultyLevel.easy),
          const _ChapterSpec('Electromagnetic Induction', PriorityLevel.medium, ['Faraday\'s & Lenz\'s Law', 'Motional EMF, Self & Mutual Inductance'], minsPerTopic: 50),
          const _ChapterSpec('Alternating Current', PriorityLevel.high, ['LCR Series Circuit & Resonance', 'Power Factor, AC Generator & Transformer'], minsPerTopic: 55),
          const _ChapterSpec('Electromagnetic Waves', PriorityLevel.low, ['Displacement Current & EM Spectrum Uses'], minsPerTopic: 35, difficulty: DifficultyLevel.easy),
          const _ChapterSpec('Ray Optics & Optical Instruments', PriorityLevel.high, ['Refraction, TIR & Lens Maker Formula', 'Prism, Microscope & Telescope'], minsPerTopic: 60),
          const _ChapterSpec('Wave Optics', PriorityLevel.high, ['Huygens Principle & YDSE Interference', 'Single Slit Diffraction'], minsPerTopic: 55, difficulty: DifficultyLevel.hard),
          const _ChapterSpec('Dual Nature of Radiation & Matter', PriorityLevel.medium, ['Photoelectric Effect & Einstein Equation', 'de Broglie Matter Waves'], minsPerTopic: 45, difficulty: DifficultyLevel.easy),
          const _ChapterSpec('Atoms & Nuclei', PriorityLevel.medium, ['Bohr Model & Hydrogen Spectrum', 'Binding Energy, Fission & Fusion'], minsPerTopic: 45),
          const _ChapterSpec('Semiconductor Electronics', PriorityLevel.high, ['p-n Junction Diode & Rectifiers', 'Energy Bands & Logic Overview'], minsPerTopic: 50),
          if (isIsc || isState)
            const _ChapterSpec('Communication Systems', PriorityLevel.low, ['Modulation, Bandwidth & Signal Propagation'], minsPerTopic: 40, difficulty: DifficultyLevel.easy),
        ];
      }
      if (sub == 'chemistry') {
        return [
          if (isState) const _ChapterSpec('The Solid State', PriorityLevel.medium, ['Unit Cells, Packing Efficiency & Defects'], minsPerTopic: 50),
          const _ChapterSpec('Solutions', PriorityLevel.high, ['Concentration Terms & Raoult\'s Law', 'Colligative Properties & van\'t Hoff Factor'], minsPerTopic: 50),
          const _ChapterSpec('Electrochemistry', PriorityLevel.high, ['Nernst Equation & Gibbs Energy', 'Conductance, Kohlrausch Law & Batteries'], minsPerTopic: 55, difficulty: DifficultyLevel.hard),
          const _ChapterSpec('Chemical Kinetics', PriorityLevel.high, ['Rate Law, Zero & First Order Reactions', 'Arrhenius Equation & Collision Theory'], minsPerTopic: 50),
          if (isState) const _ChapterSpec('Surface Chemistry & p-Block', PriorityLevel.medium, ['Adsorption, Colloids & Group 15–18 Trends'], minsPerTopic: 55),
          const _ChapterSpec('d- and f-Block Elements', PriorityLevel.medium, ['Transition Element Trends & KMnO4/K2Cr2O7', 'Lanthanoid Contraction & Actinoids'], minsPerTopic: 50),
          const _ChapterSpec('Coordination Compounds', PriorityLevel.high, ['IUPAC Naming & Isomerism', 'VBT, CFT & Colour in Complexes'], minsPerTopic: 55, difficulty: DifficultyLevel.hard),
          const _ChapterSpec('Haloalkanes & Haloarenes', PriorityLevel.medium, ['SN1 vs SN2 Mechanisms & Stereochemistry', 'Haloarene Reactions & Polyhalogen Uses'], minsPerTopic: 50),
          const _ChapterSpec('Alcohols, Phenols & Ethers', PriorityLevel.high, ['Preparation & Acidity of Phenols', 'Named Reactions & Williamson Synthesis'], minsPerTopic: 55),
          const _ChapterSpec('Aldehydes, Ketones & Carboxylic Acids', PriorityLevel.high, ['Nucleophilic Addition, Aldol & Cannizzaro', 'Carboxylic Acid Acidity & Conversions'], minsPerTopic: 60, difficulty: DifficultyLevel.hard),
          const _ChapterSpec('Amines', PriorityLevel.medium, ['Basicity Order, Gabriel & Hoffmann Reactions', 'Diazonium Salts & Synthetic Conversions'], minsPerTopic: 50),
          const _ChapterSpec('Biomolecules', PriorityLevel.medium, ['Carbohydrates & Glucose Structure', 'Proteins, Enzymes, Vitamins & Nucleic Acids'], minsPerTopic: 45, difficulty: DifficultyLevel.easy),
        ];
      }
      if (sub == 'mathematics') {
        return [
          const _ChapterSpec('Relations & Functions', PriorityLevel.medium, ['Equivalence Relations & Types of Functions'], minsPerTopic: 50),
          const _ChapterSpec('Inverse Trigonometric Functions', PriorityLevel.low, ['Principal Value Branch & Properties'], minsPerTopic: 45, difficulty: DifficultyLevel.easy),
          const _ChapterSpec('Matrices & Determinants', PriorityLevel.high, ['Matrix Operations & Symmetric Matrices', 'Determinants, Adjoint, Inverse & Linear Systems'], minsPerTopic: 55),
          const _ChapterSpec('Continuity & Differentiability', PriorityLevel.high, ['Continuity, Chain Rule & Logarithmic Diff.', 'Second Order Derivatives & Parametric Form'], minsPerTopic: 55),
          const _ChapterSpec('Applications of Derivatives', PriorityLevel.high, ['Rate of Change & Increasing/Decreasing', 'Maxima & Minima Word Problems'], minsPerTopic: 60, difficulty: DifficultyLevel.hard),
          const _ChapterSpec('Integrals', PriorityLevel.high, ['Substitution, Partial Fractions & By Parts', 'Definite Integrals & King\'s Property'], minsPerTopic: 65, difficulty: DifficultyLevel.hard),
          const _ChapterSpec('Applications of Integrals', PriorityLevel.medium, ['Area Under Curves & Bounded Regions'], minsPerTopic: 50),
          const _ChapterSpec('Differential Equations', PriorityLevel.high, ['Variable Separable & Homogeneous Equations', 'Linear Differential Equations (IF Method)'], minsPerTopic: 55),
          const _ChapterSpec('Vector Algebra', PriorityLevel.medium, ['Dot Product, Cross Product & Projections'], minsPerTopic: 50),
          const _ChapterSpec('Three Dimensional Geometry', PriorityLevel.high, ['Direction Cosines & Equation of Line', 'Shortest Distance Between Skew Lines'], minsPerTopic: 60, difficulty: DifficultyLevel.hard),
          const _ChapterSpec('Linear Programming', PriorityLevel.low, ['Graphical Corner Point Optimization'], minsPerTopic: 40, difficulty: DifficultyLevel.easy),
          const _ChapterSpec('Probability', PriorityLevel.high, ['Conditional Probability & Independence', 'Bayes\' Theorem & Probability Distribution'], minsPerTopic: 55),
        ];
      }
      if (sub == 'biology') {
        return [
          const _ChapterSpec('Sexual Reproduction in Flowering Plants', PriorityLevel.high, ['Micro/Megasporogenesis & Pollination', 'Double Fertilisation & Embryo Development'], minsPerTopic: 50),
          const _ChapterSpec('Human Reproduction & Health', PriorityLevel.high, ['Gametogenesis, Menstrual Cycle & Embryo', 'Contraception, ART & STIs'], minsPerTopic: 50),
          const _ChapterSpec('Principles of Inheritance', PriorityLevel.high, ['Mendelian Crosses & Deviations', 'Chromosomal & Mendelian Disorders'], minsPerTopic: 55, difficulty: DifficultyLevel.hard),
          const _ChapterSpec('Molecular Basis of Inheritance', PriorityLevel.high, ['DNA Replication & Transcription', 'Genetic Code, Translation & Lac Operon'], minsPerTopic: 60, difficulty: DifficultyLevel.hard),
          const _ChapterSpec('Evolution', PriorityLevel.medium, ['Hardy-Weinberg Principle & Human Evolution'], minsPerTopic: 45),
          const _ChapterSpec('Human Health, Disease & Microbes', PriorityLevel.high, ['Immunity, Vaccines, AIDS & Cancer', 'Microbes in Industry, Sewage & Biocontrol'], minsPerTopic: 50),
          const _ChapterSpec('Biotechnology & Applications', PriorityLevel.high, ['Restriction Enzymes, PCR & Vectors', 'Bt Cotton, RNAi & Gene Therapy'], minsPerTopic: 55),
          const _ChapterSpec('Ecology & Biodiversity', PriorityLevel.medium, ['Population Interactions & Ecological Pyramids', 'Biodiversity Conservation Strategies'], minsPerTopic: 45, difficulty: DifficultyLevel.easy),
        ];
      }
      if (sub == 'computer science') {
        return isIsc
            ? [
                const _ChapterSpec('Boolean Algebra & Logic Gates', PriorityLevel.high, ['K-Maps, De Morgan Laws & Combinational Circuits'], minsPerTopic: 55),
                const _ChapterSpec('Java OOP & Recursion', PriorityLevel.high, ['Inheritance, Interfaces & Recursive Methods', 'String & 2D Array Matrix Programs'], minsPerTopic: 60, difficulty: DifficultyLevel.hard),
                const _ChapterSpec('Data Structures in Java', PriorityLevel.high, ['Stacks, Queues, Deques & Linked Lists', 'Binary Tree Traversals & Complexity'], minsPerTopic: 60, difficulty: DifficultyLevel.hard),
              ]
            : [
                const _ChapterSpec('Python Functions & File Handling', PriorityLevel.high, ['Functions, Scope & Exception Handling', 'Text, Binary (Pickle) & CSV Files'], minsPerTopic: 50),
                const _ChapterSpec('Data Structures (Stacks)', PriorityLevel.medium, ['Stack Push/Pop Implementation in Python'], minsPerTopic: 45),
                const _ChapterSpec('Computer Networks', PriorityLevel.high, ['Topologies, Protocols, TCP/IP & Security'], minsPerTopic: 45, difficulty: DifficultyLevel.easy),
                const _ChapterSpec('Database & SQL + Python Interface', PriorityLevel.high, ['SQL Queries, Joins, Group By & Constraints', 'MySQL-Python Connectivity Programs'], minsPerTopic: 55),
              ];
      }
      if (sub == 'accountancy') {
        return const [
          _ChapterSpec('Partnership Fundamentals & Goodwill', PriorityLevel.high, ['P&L Appropriation & Capital Accounts', 'Goodwill Valuation & Change in PSR']),
          _ChapterSpec('Admission, Retirement & Dissolution', PriorityLevel.high, ['Revaluation & Partner Capital Adjustment', 'Realisation Account & Dissolution'], difficulty: DifficultyLevel.hard),
          _ChapterSpec('Company Accounts: Shares & Debentures', PriorityLevel.high, ['Pro-rata Allotment & Forfeiture of Shares', 'Issue & Redemption Terms of Debentures'], difficulty: DifficultyLevel.hard),
          _ChapterSpec('Financial Statement Analysis', PriorityLevel.high, ['Accounting Ratios', 'Cash Flow Statement (Operating/Investing/Financing)']),
        ];
      }
      if (sub == 'economics') {
        return const [
          _ChapterSpec('National Income & Money Banking', PriorityLevel.high, ['GDP, Value Added, Income & Expenditure Methods', 'Money Creation & RBI Credit Control']),
          _ChapterSpec('Income Determination & Govt Budget', PriorityLevel.high, ['AD-AS Equilibrium & Investment Multiplier', 'Fiscal Deficit, Revenue vs Capital Budget']),
          _ChapterSpec('Balance of Payments & Forex', PriorityLevel.medium, ['BoP Components & Exchange Rate Determination']),
          _ChapterSpec('Indian Economic Development', PriorityLevel.high, ['1947–1991 Reforms, LPG Policy', 'Human Capital, Rural Dev & Sustainable Growth']),
        ];
      }
      if (sub == 'business studies') {
        return const [
          _ChapterSpec('Management Principles & Environment', PriorityLevel.medium, ['Fayol & Taylor Principles', 'Dimensions of Business Environment']),
          _ChapterSpec('Planning, Organising, Staffing & Directing', PriorityLevel.high, ['Organisational Structures & Delegation', 'Motivation, Leadership & Communication']),
          _ChapterSpec('Financial Management & Markets', PriorityLevel.high, ['Capital Structure & Working Capital', 'SEBI & Stock Exchange Functions']),
          _ChapterSpec('Marketing & Consumer Protection', PriorityLevel.high, ['Marketing Mix (4Ps)', 'Consumer Rights & Redressal Agencies']),
        ];
      }
    }

    // ---------------- CLASS 11 ----------------
    if (studentClass == 'Class 11') {
      if (sub == 'physics') {
        return const [
          _ChapterSpec('Units, Measurements & Kinematics', PriorityLevel.medium, ['Dimensional Analysis & Error Propagation', 'Motion in Straight Line, Graphs & Projectiles']),
          _ChapterSpec('Laws of Motion & Friction', PriorityLevel.high, ['Newton\'s Laws, FBDs & Tension', 'Friction & Banking of Roads'], difficulty: DifficultyLevel.hard),
          _ChapterSpec('Work, Energy, Power & Collisions', PriorityLevel.high, ['Work-Energy Theorem & Conservation', 'Elastic & Inelastic Collisions']),
          _ChapterSpec('Rotational Motion & Gravitation', PriorityLevel.high, ['Moment of Inertia, Torque & Rolling', 'Kepler\'s Laws, Escape & Orbital Velocity'], difficulty: DifficultyLevel.hard),
          _ChapterSpec('Properties of Matter & Fluids', PriorityLevel.medium, ['Elasticity, Bernoulli\'s Theorem & Surface Tension']),
          _ChapterSpec('Thermodynamics & Kinetic Theory', PriorityLevel.high, ['First & Second Law, Carnot Engine', 'Degrees of Freedom & Ideal Gas Laws']),
          _ChapterSpec('Oscillations & Waves', PriorityLevel.high, ['SHM Equations, Pendulum & Energy', 'Standing Waves, Organ Pipes & Beats']),
        ];
      }
      if (sub == 'chemistry') {
        return const [
          _ChapterSpec('Mole Concept & Atomic Structure', PriorityLevel.high, ['Stoichiometry & Limiting Reagent', 'Quantum Numbers & Bohr Model']),
          _ChapterSpec('Periodicity & Chemical Bonding', PriorityLevel.high, ['Periodic Trends', 'VSEPR, Hybridisation & MOT'], difficulty: DifficultyLevel.hard),
          _ChapterSpec('Thermodynamics & Equilibrium', PriorityLevel.high, ['Enthalpy, Hess\'s Law & Gibbs Free Energy', 'Chemical & Ionic Equilibrium (pH, Buffer)'], difficulty: DifficultyLevel.hard),
          _ChapterSpec('Redox & Organic Basics (GOC)', PriorityLevel.high, ['Oxidation Number & Balancing', 'IUPAC, Inductive, Resonance & Isomerism']),
          _ChapterSpec('Hydrocarbons', PriorityLevel.high, ['Alkanes, Alkenes, Alkynes & Benzene Reactions']),
        ];
      }
      if (sub == 'mathematics') {
        return const [
          _ChapterSpec('Sets, Relations & Functions', PriorityLevel.medium, ['Venn Diagrams, Domain & Range']),
          _ChapterSpec('Trigonometry & Complex Numbers', PriorityLevel.high, ['Trigonometric Identities & Equations', 'Argand Plane & Quadratic Equations']),
          _ChapterSpec('Permutations, Combinations & Binomial', PriorityLevel.high, ['Counting Principle & General Term'], difficulty: DifficultyLevel.hard),
          _ChapterSpec('Sequences, Straight Lines & Conics', PriorityLevel.high, ['AP/GP & Line Equations', 'Circle, Parabola, Ellipse & Hyperbola'], difficulty: DifficultyLevel.hard),
          _ChapterSpec('Limits, Derivatives, Stats & Prob.', PriorityLevel.high, ['Standard Limits & First Principle', 'Variance, Standard Deviation & Probability']),
        ];
      }
      if (sub == 'biology') {
        return const [
          _ChapterSpec('Diversity & Plant/Animal Kingdom', PriorityLevel.high, ['Five Kingdom Classification & Chordates']),
          _ChapterSpec('Cell Structure, Biomolecules & Division', PriorityLevel.high, ['Organelles, Mitosis & Meiosis']),
          _ChapterSpec('Plant Physiology', PriorityLevel.high, ['Photosynthesis (C3/C4), Respiration & PGRs'], difficulty: DifficultyLevel.hard),
          _ChapterSpec('Human Physiology', PriorityLevel.high, ['Breathing, Circulation & Excretion', 'Neural Control & Endocrine Coordination'], difficulty: DifficultyLevel.hard),
        ];
      }
    }

    // ---------------- CLASS 9 & 10 ----------------
    if (studentClass == 'Class 10' || studentClass == 'Class 9') {
      if (sub == 'mathematics') {
        return studentClass == 'Class 10'
            ? const [
                _ChapterSpec('Real Numbers & Polynomials', PriorityLevel.medium, ['Euclid/Prime Factorisation & Zeroes Relation']),
                _ChapterSpec('Linear & Quadratic Equations', PriorityLevel.high, ['Pair of Linear Equations', 'Quadratic Formula, Nature of Roots & Word Problems']),
                _ChapterSpec('Arithmetic Progressions & Triangles', PriorityLevel.high, ['nth Term & Sum of AP', 'BPT & Similarity Criteria']),
                _ChapterSpec('Coordinate Geometry & Trigonometry', PriorityLevel.high, ['Distance & Section Formula', 'Trig Identities & Heights and Distances']),
                _ChapterSpec('Circles, Areas & Surface Volumes', PriorityLevel.high, ['Tangent Theorems', 'Sectors, Combinations of Solids']),
                _ChapterSpec('Statistics & Probability', PriorityLevel.medium, ['Mean, Median, Mode & Classical Probability']),
              ]
            : const [
                _ChapterSpec('Number Systems & Polynomials', PriorityLevel.high, ['Irrational Numbers & Algebraic Identities']),
                _ChapterSpec('Lines, Angles & Triangles', PriorityLevel.high, ['Parallel Lines & Congruence Criteria']),
                _ChapterSpec('Quadrilaterals, Circles & Heron\'s Formula', PriorityLevel.medium, ['Mid-Point Theorem, Cyclic Quads & Area']),
                _ChapterSpec('Surface Areas, Volumes & Statistics', PriorityLevel.medium, ['Cones, Spheres & Histograms']),
              ];
      }
      if (sub == 'science') {
        return studentClass == 'Class 10'
            ? const [
                _ChapterSpec('Chemical Reactions, Acids & Metals', PriorityLevel.high, ['Types of Reactions & Balancing', 'pH Scale, Salts & Reactivity Series']),
                _ChapterSpec('Carbon & its Compounds', PriorityLevel.high, ['Homologous Series, IUPAC, Ethanol & Ethanoic Acid']),
                _ChapterSpec('Life Processes, Control & Heredity', PriorityLevel.high, ['Nutrition, Respiration, Circulation & Excretion', 'Nervous System, Reproduction & Mendel\'s Laws']),
                _ChapterSpec('Light & The Human Eye', PriorityLevel.high, ['Mirror/Lens Ray Diagrams & Numericals', 'Defects of Vision & Dispersion']),
                _ChapterSpec('Electricity & Magnetic Effects', PriorityLevel.high, ['Ohm\'s Law, Series/Parallel & Power', 'Magnetic Field Lines, Solenoid & Domestic Circuits']),
              ]
            : const [
                _ChapterSpec('Matter, Atoms & Structure of Atom', PriorityLevel.high, ['States of Matter, Laws of Combination & Bohr Model']),
                _ChapterSpec('Cell & Tissues', PriorityLevel.high, ['Plant/Animal Cell & Meristematic/Animal Tissues']),
                _ChapterSpec('Motion, Force, Gravitation & Work', PriorityLevel.high, ['Equations of Motion, Newton\'s Laws & Archimedes']),
                _ChapterSpec('Sound & Food Resources', PriorityLevel.medium, ['Echo, Wave Properties & Crop Improvement']),
              ];
      }
      if (sub == 'social science') {
        return const [
          _ChapterSpec('History: Modern World & Nationalism', PriorityLevel.high, ['Nationalism in Europe & India', 'Industrialisation & Print Culture']),
          _ChapterSpec('Geography: Resources & Economy', PriorityLevel.medium, ['Resources, Agriculture & Water', 'Minerals, Manufacturing & Map Work']),
          _ChapterSpec('Civics: Democratic Politics', PriorityLevel.high, ['Power Sharing, Federalism & Political Parties']),
          _ChapterSpec('Economics: Development & Globalisation', PriorityLevel.medium, ['Sectors of Economy, Money & Credit']),
        ];
      }
    }

    // Universal fallback for English, Hindi, or any additional Board subject
    return [
      _ChapterSpec(
        '$subjectName — Core Concepts & Reading',
        PriorityLevel.high,
        const [
          'Unit 1: Core Chapters & Key Definitions',
          'Unit 2: Comprehension & Analytical Questions',
        ],
        minsPerTopic: 45,
      ),
      _ChapterSpec(
        '$subjectName — Writing, Grammar & Application',
        PriorityLevel.high,
        const [
          'Structured Long/Short Answer Formats',
          'Grammar Rules & Error Practice',
        ],
        minsPerTopic: 45,
      ),
      _ChapterSpec(
        '$subjectName — Board PYQs & Sample Papers',
        PriorityLevel.medium,
        const [
          'Last 5 Years Board Paper Drill',
          'Full Syllabus Timed Mock Review',
        ],
        minsPerTopic: 55,
      ),
    ];
  }

  static List<_ChapterSpec> _competitiveChapters({
    required String exam,
    required String subjectName,
  }) {
    final String sub = subjectName.toLowerCase();

    if (exam == 'JEE Main & Advanced') {
      if (sub == 'physics') {
        return const [
          _ChapterSpec('Mechanics I: Kinematics, NLM & WEP', PriorityLevel.high, ['Relative Motion & Projectiles', 'NLM, Friction & Circular Dynamics', 'Work-Energy & Centre of Mass'], minsPerTopic: 65, difficulty: DifficultyLevel.hard),
          _ChapterSpec('Rotational Dynamics & Gravitation', PriorityLevel.high, ['Torque, Angular Momentum & Rolling', 'Gravitation & Satellites'], minsPerTopic: 70, difficulty: DifficultyLevel.hard),
          _ChapterSpec('Thermal Physics & SHM/Waves', PriorityLevel.high, ['Thermodynamics & KTG', 'SHM, Sound Waves & Doppler'], minsPerTopic: 60),
          _ChapterSpec('Electrostatics, Capacitance & Current', PriorityLevel.high, ['Gauss Law, Potential & Dipoles', 'Capacitor Circuits & Current Electricity'], minsPerTopic: 65, difficulty: DifficultyLevel.hard),
          _ChapterSpec('Magnetism, EMI & AC', PriorityLevel.high, ['Magnetic Force, Biot-Savart & Torque', 'Faraday Law, Inductance & LCR'], minsPerTopic: 65, difficulty: DifficultyLevel.hard),
          _ChapterSpec('Optics & Modern Physics (High ROI)', PriorityLevel.high, ['Ray & Wave Optics (YDSE)', 'Photoelectric, Bohr Model, Nuclei & Semiconductors'], minsPerTopic: 60),
        ];
      }
      if (sub == 'chemistry') {
        return const [
          _ChapterSpec('Physical Chemistry Core', PriorityLevel.high, ['Mole, Atomic Structure & Thermodynamics', 'Equilibrium, Solutions, Kinetics & Electrochemistry'], minsPerTopic: 60, difficulty: DifficultyLevel.hard),
          _ChapterSpec('Inorganic Chemistry (NCERT Gold)', PriorityLevel.high, ['Chemical Bonding & Periodic Trends', 'Coordination Compounds & d/f/p-Block'], minsPerTopic: 55),
          _ChapterSpec('Organic Chemistry Mechanisms', PriorityLevel.high, ['GOC, Isomerism & Hydrocarbons', 'Haloalkanes, Alcohols, Carbonyls & Amines'], minsPerTopic: 65, difficulty: DifficultyLevel.hard),
        ];
      }
      if (sub == 'mathematics') {
        return const [
          _ChapterSpec('Algebra High-Weightage', PriorityLevel.high, ['Quadratic, Complex & Sequences', 'P&C, Binomial, Matrices & Probability'], minsPerTopic: 65, difficulty: DifficultyLevel.hard),
          _ChapterSpec('Coordinate Geometry', PriorityLevel.high, ['Straight Lines & Circles', 'Parabola, Ellipse & Hyperbola'], minsPerTopic: 65, difficulty: DifficultyLevel.hard),
          _ChapterSpec('Calculus (Highest Weightage)', PriorityLevel.high, ['Limits, Continuity & AOD', 'Indefinite, Definite Integrals, Area & DE'], minsPerTopic: 70, difficulty: DifficultyLevel.hard),
          _ChapterSpec('Vectors, 3D Geometry & Stats', PriorityLevel.high, ['Vector Algebra & 3D Lines/Planes', 'Statistics & Trigonometry'], minsPerTopic: 60),
        ];
      }
    }

    if (exam == 'NEET UG') {
      if (sub == 'botany') {
        return const [
          _ChapterSpec('Cell Biology & Molecular Genetics', PriorityLevel.high, ['Cell Cycle, Division & Biomolecules', 'Molecular Basis & Principles of Inheritance'], minsPerTopic: 55, difficulty: DifficultyLevel.hard),
          _ChapterSpec('Plant Diversity & Anatomy', PriorityLevel.high, ['Biological Classification & Plant Kingdom', 'Morphology & Anatomy of Flowering Plants'], minsPerTopic: 50),
          _ChapterSpec('Plant Physiology & Ecology', PriorityLevel.high, ['Photosynthesis, Respiration & PGR', 'Organisms, Ecosystem & Biodiversity'], minsPerTopic: 55),
        ];
      }
      if (sub == 'zoology') {
        return const [
          _ChapterSpec('Human Physiology (Super High ROI)', PriorityLevel.high, ['Breathing, Body Fluids & Excretion', 'Locomotion, Neural & Chemical Coordination'], minsPerTopic: 55, difficulty: DifficultyLevel.hard),
          _ChapterSpec('Human Reproduction & Biotechnology', PriorityLevel.high, ['Reproduction, Health & Evolution', 'Biotechnology Principles & Applications'], minsPerTopic: 55),
          _ChapterSpec('Animal Kingdom & Human Health', PriorityLevel.high, ['Animal Kingdom Phyla & Tissues', 'Immunity, Diseases & Microbes'], minsPerTopic: 50),
        ];
      }
      if (sub == 'physics' || sub == 'chemistry') {
        return _competitiveChapters(
          exam: 'JEE Main & Advanced',
          subjectName: subjectName,
        );
      }
    }

    if (exam == 'UPSC CSE') {
      if (sub.contains('gs-1')) {
        return const [
          _ChapterSpec('Modern, Ancient & Medieval History', PriorityLevel.high, ['Indus Valley to Mughals & Art/Culture', '1857 Revolt, Freedom Struggle & Post-Independence'], minsPerTopic: 65),
          _ChapterSpec('Indian & World Geography', PriorityLevel.high, ['Geomorphology, Climatology & Oceanography', 'Indian Monsoon, Rivers, Soils & Resources'], minsPerTopic: 60),
          _ChapterSpec('Indian Society', PriorityLevel.medium, ['Diversity, Urbanisation & Social Empowerment'], minsPerTopic: 50),
        ];
      }
      if (sub.contains('gs-2')) {
        return const [
          _ChapterSpec('Indian Polity & Constitution', PriorityLevel.high, ['Fundamental Rights, DPSP & Parliament', 'Judiciary, Federalism & Constitutional Bodies'], minsPerTopic: 60),
          _ChapterSpec('Governance & International Relations', PriorityLevel.high, ['Welfare Schemes & Citizen Charters', 'India & Neighbourhood, Global Groupings'], minsPerTopic: 55),
        ];
      }
      if (sub.contains('gs-3')) {
        return const [
          _ChapterSpec('Indian Economy & Budget', PriorityLevel.high, ['Monetary Policy, Inflation, Fiscal Policy & Agriculture'], minsPerTopic: 60),
          _ChapterSpec('Environment, Ecology & Sci-Tech', PriorityLevel.high, ['Biodiversity, Climate Treaties & Space/AI/Biotech'], minsPerTopic: 55),
          _ChapterSpec('Internal Security & Disaster Mgmt', PriorityLevel.medium, ['Cyber Security, Border Mgmt & NDMA Framework'], minsPerTopic: 45),
        ];
      }
      if (sub.contains('gs-4')) {
        return const [
          _ChapterSpec('Ethics Theory & Thinkers', PriorityLevel.high, ['Emotional Intelligence, Integrity & Moral Thinkers'], minsPerTopic: 55),
          _ChapterSpec('Case Studies Mastery', PriorityLevel.high, ['Administrative Dilemmas & Stakeholder Frameworks'], minsPerTopic: 60),
        ];
      }
    }

    if (sub.contains('quant') || sub.contains('csat')) {
      return const [
        _ChapterSpec('Arithmetic Core', PriorityLevel.high, ['Percentage, Profit-Loss & SI/CI', 'Ratio, Time-Work & Time-Speed-Distance'], minsPerTopic: 50),
        _ChapterSpec('Number System & Algebra', PriorityLevel.high, ['Divisibility, LCM-HCF & Surds', 'Linear/Quadratic Equations & Identities'], minsPerTopic: 55),
        _ChapterSpec('Geometry, Mensuration & DI', PriorityLevel.high, ['Triangles, Circles, 2D/3D Mensuration', 'Tables, Pie/Bar Charts & Caselets'], minsPerTopic: 55, difficulty: DifficultyLevel.hard),
      ];
    }

    if (sub.contains('reason') || sub.contains('dilr')) {
      return const [
        _ChapterSpec('Analytical & Verbal Reasoning', PriorityLevel.high, ['Syllogism, Coding-Decoding & Blood Relations', 'Direction Sense, Ranking & Inequality'], minsPerTopic: 45),
        _ChapterSpec('Puzzles & Seating Arrangements', PriorityLevel.high, ['Linear/Circular Seating & Floor Puzzles', 'Data Sufficiency & Logical Deduction'], minsPerTopic: 55, difficulty: DifficultyLevel.hard),
      ];
    }

    if (sub.contains('legal')) {
      return const [
        _ChapterSpec('Constitutional & Criminal Law', PriorityLevel.high, ['Fundamental Rights, Writs & Landmark Judgments', 'BNS/Criminal Principles & Mens Rea'], minsPerTopic: 55),
        _ChapterSpec('Contracts & Law of Torts', PriorityLevel.high, ['Offer, Acceptance, Breach & Negligence/Defamation'], minsPerTopic: 50),
      ];
    }

    if (sub.contains('dsa')) {
      return const [
        _ChapterSpec('Linear & Tree Data Structures', PriorityLevel.high, ['Arrays, Stacks, Queues & Linked Lists', 'BST, AVL, Heaps & Hashing'], minsPerTopic: 60, difficulty: DifficultyLevel.hard),
        _ChapterSpec('Algorithms & Complexity', PriorityLevel.high, ['Sorting, Greedy & Divide-Conquer', 'Dynamic Programming & Graph Shortest Paths'], minsPerTopic: 70, difficulty: DifficultyLevel.hard),
      ];
    }

    if (sub.contains('os') || sub.contains('dbms')) {
      return const [
        _ChapterSpec('Operating Systems', PriorityLevel.high, ['CPU Scheduling, Synchronization & Deadlocks', 'Paging, Virtual Memory & File Systems'], minsPerTopic: 60, difficulty: DifficultyLevel.hard),
        _ChapterSpec('DBMS & SQL', PriorityLevel.high, ['ER Model, Normalization & Relational Algebra', 'Transactions, ACID, Indexing & B+ Trees'], minsPerTopic: 60),
      ];
    }

    // Fallback to Class 12 Board depth for Physics/Chem/Maths/Bio/Eco/Acc in CUET/NDA, or smart general pack
    final List<String> known12 = [
      'physics',
      'chemistry',
      'mathematics',
      'biology',
      'economics',
      'accountancy',
    ];
    for (final String k in known12) {
      if (sub.contains(k)) {
        return _boardChapters(
          studentClass: 'Class 12',
          subjectName: k,
          isIsc: false,
          isState: false,
        );
      }
    }

    return [
      _ChapterSpec(
        '$subjectName — Foundation & Concepts',
        PriorityLevel.high,
        const ['Core Syllabus Theory & Rules', 'Standard Formulae & Shortcuts'],
        minsPerTopic: 50,
      ),
      _ChapterSpec(
        '$subjectName — High-Weightage Practice',
        PriorityLevel.high,
        const ['Topic-Wise PYQ Drill', 'Speed & Accuracy Timed Sets'],
        minsPerTopic: 55,
      ),
      _ChapterSpec(
        '$subjectName — Full Mock & Revision',
        PriorityLevel.medium,
        const ['Sectional Tests & Error Log', 'Rapid Revision Capsules'],
        minsPerTopic: 45,
      ),
    ];
  }
}

/// Zero-API-Key Smart Syllabus Builder:
/// 1) StudyPrep Cloud AI Relay (zero student API key)
/// 2) Optional Personal Gemini Key (if saved)
/// 3) Direct Live Mobile Internet Syllabus Builder (Wikipedia TOC — 0 API key needed!)
class SyllabusAiBuilderService {
  static const List<String> _preferredGeminiModels = [
    'gemini-3.5-flash-lite',
    'gemini-3.8-flash',
    'gemini-4-hydrogen',
    'gemini-3.6-flash',
  ];

  static Future<SubjectItem> generateSubject({
    required String apiKey,
    required SyllabusController syllabus,
    required String courseOrSubjectName,
    required String examLevel,
    required String rawSyllabusOutline,
    required int colorIndex,
    required int iconIndex,
    required PriorityLevel priority,
    required int examWeightPercent,
  }) async {
    // LAYER 1: Keyless Cloud AI Relay
    final SubjectItem? relayBuilt =
        await KeylessWebEngine.generateSyllabusViaCloudRelay(
      syllabus: syllabus,
      courseOrSubjectName: courseOrSubjectName,
      examLevel: examLevel,
      rawSyllabusOutline: rawSyllabusOutline,
      colorIndex: colorIndex,
      iconIndex: iconIndex,
      priority: priority,
      examWeightPercent: examWeightPercent,
    );
    if (relayBuilt != null) return relayBuilt;

    // LAYER 2: Optional Personal Key
    final String cleanKey = apiKey.trim();
    if (cleanKey.isNotEmpty) {
      final SubjectItem? aiBuilt = await _tryDirectGemini(
        apiKey: cleanKey,
        syllabus: syllabus,
        courseOrSubjectName: courseOrSubjectName,
        examLevel: examLevel,
        rawSyllabusOutline: rawSyllabusOutline,
        colorIndex: colorIndex,
        iconIndex: iconIndex,
        priority: priority,
        examWeightPercent: examWeightPercent,
      );
      if (aiBuilt != null) return aiBuilt;
    }

    // LAYER 3: Direct Live Mobile Internet Builder (100% Zero API Key!)
    final SubjectItem? webBuilt =
        await KeylessWebEngine.buildSyllabusFromLiveInternet(
      syllabus: syllabus,
      courseOrSubjectName: courseOrSubjectName,
      rawSyllabusOutline: rawSyllabusOutline,
      colorIndex: colorIndex,
      iconIndex: iconIndex,
      priority: priority,
      examWeightPercent: examWeightPercent,
    );
    if (webBuilt != null) return webBuilt;

    // LAYER 4: Smart Bulk Fallback if outline was pasted
    if (rawSyllabusOutline.trim().isNotEmpty) {
      return SyllabusCurriculumBank.buildFromBulkText(
        syllabus: syllabus,
        subjectName: courseOrSubjectName,
        rawText: rawSyllabusOutline,
        boardOrExam: examLevel,
        studentClass: examLevel,
        colorIndex: colorIndex,
      );
    }

    throw Exception(
      'Could not fetch chapters over mobile internet. Check your connection or use the Board / Competitive / Bulk Paste tabs!',
    );
  }

  static Future<SubjectItem?> _tryDirectGemini({
    required String apiKey,
    required SyllabusController syllabus,
    required String courseOrSubjectName,
    required String examLevel,
    required String rawSyllabusOutline,
    required int colorIndex,
    required int iconIndex,
    required PriorityLevel priority,
    required int examWeightPercent,
  }) async {
    final String outlineBlock = rawSyllabusOutline.trim().isEmpty
        ? 'Generate 5 to 10 logical chapters with 2 to 5 study topics each for "$courseOrSubjectName" ($examLevel).'
        : 'Organize this syllabus outline into chapters and topics:\n${rawSyllabusOutline.trim()}';

    final String prompt = '''
Build a structured study syllabus JSON for "$courseOrSubjectName" ($examLevel).
$outlineBlock
Return ONLY valid JSON:
{"subjectName":"$courseOrSubjectName","chapters":[{"title":"Chapter 1","topics":[{"title":"Topic 1","difficulty":"medium","estimatedMinutes":50,"notes":""}]}]}
''';

    for (final String model in _preferredGeminiModels) {
      final HttpClient client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 20);
      try {
        final Uri uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
        );
        final HttpClientRequest request = await client.postUrl(uri);
        request.headers.contentType = ContentType.json;
        request.write(
          jsonEncode({
            'contents': [
              {
                'role': 'user',
                'parts': [
                  {'text': prompt}
                ]
              }
            ],
            'generationConfig': {
              'temperature': 0.35,
              'responseMimeType': 'application/json',
            },
          }),
        );

        final HttpClientResponse response =
            await request.close().timeout(const Duration(seconds: 40));
        if (response.statusCode != 200) continue;
        final String body = await response.transform(utf8.decoder).join();
        final Map<String, dynamic> outer =
            jsonDecode(body) as Map<String, dynamic>;
        final List<dynamic> candidates =
            outer['candidates'] as List<dynamic>? ?? [];
        if (candidates.isEmpty) continue;

        final List<dynamic> parts =
            (candidates.first['content']?['parts'] as List<dynamic>?) ?? [];
        final StringBuffer buf = StringBuffer();
        for (final dynamic p in parts) {
          if (p is Map && p['thought'] != true && p['text'] != null) {
            buf.write(p['text'].toString());
          }
        }
        String rawText = buf.toString().trim();
        if (rawText.startsWith('```json')) rawText = rawText.substring(7);
        if (rawText.startsWith('```')) rawText = rawText.substring(3);
        if (rawText.endsWith('```')) {
          rawText = rawText.substring(0, rawText.length - 3);
        }
        final dynamic parsed = jsonDecode(rawText.trim());
        if (parsed is! Map<String, dynamic>) continue;

        final List<ChapterItem> chapters = [];
        for (final dynamic rawCh in (parsed['chapters'] as List<dynamic>? ?? [])) {
          if (rawCh is! Map) continue;
          final String chTitle = (rawCh['title'] ?? '').toString().trim();
          if (chTitle.isEmpty) continue;
          final List<TopicItem> topics = [];
          for (final dynamic rawTop in (rawCh['topics'] as List<dynamic>? ?? [])) {
            if (rawTop is! Map) continue;
            final String t = (rawTop['title'] ?? '').toString().trim();
            if (t.isEmpty) continue;
            final String d =
                (rawTop['difficulty'] ?? 'medium').toString().toLowerCase();
            topics.add(
              TopicItem(
                id: syllabus.nextId('top'),
                title: t,
                difficulty: d == 'easy'
                    ? DifficultyLevel.easy
                    : (d == 'hard'
                        ? DifficultyLevel.hard
                        : DifficultyLevel.medium),
                estimatedMinutes:
                    ((rawTop['estimatedMinutes'] as num?)?.toInt() ?? 45)
                        .clamp(15, 240),
                notes: (rawTop['notes'] ?? '').toString().trim(),
              ),
            );
          }
          if (topics.isNotEmpty) {
            chapters.add(
              ChapterItem(
                id: syllabus.nextId('ch'),
                title: chTitle,
                topics: topics,
              ),
            );
          }
        }
        if (chapters.isNotEmpty) {
          return SubjectItem(
            id: syllabus.nextId('sub'),
            name: (parsed['subjectName'] ?? courseOrSubjectName)
                .toString()
                .trim(),
            colorIndex: colorIndex,
            iconIndex: iconIndex,
            priority: priority,
            examWeightPercent: examWeightPercent,
            boardOrExam: examLevel,
            chapters: chapters,
          );
        }
      } catch (_) {
        continue;
      } finally {
        client.close(force: true);
      }
    }
    return null;
  }
}
