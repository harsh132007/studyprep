import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Progress status for every syllabus topic.
enum TopicStatus { notStarted, inProgress, completed }

/// Perceived difficulty rating for analytics & weak-topic detection.
enum DifficultyLevel { easy, medium, hard }

/// Subject priority weight for smart planning.
enum PriorityLevel { low, medium, high }

/// Selectable subject colors (stored by index for stability across platforms).
const List<Color> kSubjectColors = [
  Color(0xFF4F46E5), // Indigo
  Color(0xFF0D9488), // Teal
  Color(0xFFF59E0B), // Amber
  Color(0xFF10B981), // Emerald
  Color(0xFF7C3AED), // Purple
  Color(0xFF2563EB), // Blue
  Color(0xFFEF4444), // Red
  Color(0xFFE11D48), // Rose
  Color(0xFF0891B2), // Cyan
  Color(0xFFEA580C), // Orange
];

/// Selectable subject icons (stored by index).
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

/// Customizable syllabus hierarchy labels (e.g., Subject / Chapter / Topic / Subtopic).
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

/// Smallest checklist item inside a Topic.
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

/// Individual study topic inside a Chapter.
class TopicItem {
  final String id;
  String title;
  TopicStatus status;
  DifficultyLevel difficulty;
  int estimatedMinutes;
  bool isWeak;
  String notes;
  int revisionCount;
  List<SubtopicItem> subtopics;

  TopicItem({
    required this.id,
    required this.title,
    this.status = TopicStatus.notStarted,
    this.difficulty = DifficultyLevel.medium,
    this.estimatedMinutes = 45,
    this.isWeak = false,
    this.notes = '',
    this.revisionCount = 0,
    List<SubtopicItem>? subtopics,
  }) : subtopics = subtopics ?? [];

  int get completedSubtopicsCount =>
      subtopics.where((s) => s.isCompleted).length;

  /// Smooth completion fraction (0.0 to 1.0) for analytics.
  double get progress {
    if (status == TopicStatus.completed) return 1.0;
    if (subtopics.isNotEmpty) {
      return completedSubtopicsCount / subtopics.length;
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
        'estimatedMinutes': estimatedMinutes,
        'isWeak': isWeak,
        'notes': notes,
        'revisionCount': revisionCount,
        'subtopics': subtopics.map((s) => s.toJson()).toList(),
      };

  factory TopicItem.fromJson(Map<String, dynamic> json) {
    final int statusIdx = (json['status'] as num?)?.toInt() ?? 0;
    final int diffIdx = (json['difficulty'] as num?)?.toInt() ?? 1;
    final List<dynamic> rawSubs = json['subtopics'] as List<dynamic>? ?? [];

    return TopicItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      status:
          TopicStatus.values[statusIdx.clamp(0, TopicStatus.values.length - 1)],
      difficulty: DifficultyLevel
          .values[diffIdx.clamp(0, DifficultyLevel.values.length - 1)],
      estimatedMinutes:
          ((json['estimatedMinutes'] as num?)?.toInt() ?? 45).clamp(5, 600),
      isWeak: json['isWeak'] as bool? ?? false,
      notes: json['notes'] as String? ?? '',
      revisionCount: (json['revisionCount'] as num?)?.toInt() ?? 0,
      subtopics: rawSubs
          .whereType<Map<String, dynamic>>()
          .map(SubtopicItem.fromJson)
          .toList(),
    );
  }
}

/// Chapter grouping topics inside a Subject.
class ChapterItem {
  final String id;
  String title;
  List<TopicItem> topics;

  ChapterItem({
    required this.id,
    required this.title,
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

  double get progress {
    if (topics.isEmpty) return 0.0;
    final double sum = topics.fold(0.0, (acc, t) => acc + t.progress);
    return sum / topics.length;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'topics': topics.map((t) => t.toJson()).toList(),
      };

  factory ChapterItem.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawTopics = json['topics'] as List<dynamic>? ?? [];
    return ChapterItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      topics: rawTopics
          .whereType<Map<String, dynamic>>()
          .map(TopicItem.fromJson)
          .toList(),
    );
  }
}

/// Top-level Subject with custom color, icon, priority, and exam weightage.
class SubjectItem {
  final String id;
  String name;
  int colorIndex;
  int iconIndex;
  PriorityLevel priority;
  int examWeightPercent;
  List<ChapterItem> chapters;

  SubjectItem({
    required this.id,
    required this.name,
    this.colorIndex = 0,
    this.iconIndex = 0,
    this.priority = PriorityLevel.medium,
    this.examWeightPercent = 25,
    List<ChapterItem>? chapters,
  }) : chapters = chapters ?? [];

  Color get color =>
      kSubjectColors[colorIndex.clamp(0, kSubjectColors.length - 1)];

  IconData get icon =>
      kSubjectIcons[iconIndex.clamp(0, kSubjectIcons.length - 1)];

  int get totalTopics =>
      chapters.fold(0, (sum, ch) => sum + ch.totalTopics);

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
      chapters: rawChapters
          .whereType<Map<String, dynamic>>()
          .map(ChapterItem.fromJson)
          .toList(),
    );
  }
}

/// Manages all syllabus data, real-time analytics calculations, and offline persistence.
class SyllabusController extends ChangeNotifier {
  static const String _kSyllabusStorageKey = 'sp_syllabus_data_v1';

  int _idSeed = 0;
  List<SubjectItem> subjects = [];
  SyllabusLabels labels = const SyllabusLabels();

  String _nextId(String prefix) {
    _idSeed++;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idSeed';
  }

  // ---- REAL-TIME OVERALL ANALYTICS GETTERS ----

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

  // ---- LOAD & SAVE (LOCAL PERSISTENCE) ----

  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_kSyllabusStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final Map<String, dynamic> decoded =
            jsonDecode(raw) as Map<String, dynamic>;
        if (decoded['labels'] is Map<String, dynamic>) {
          labels = SyllabusLabels.fromJson(
              decoded['labels'] as Map<String, dynamic>);
        }
        final List<dynamic> rawSubjects =
            decoded['subjects'] as List<dynamic>? ?? [];
        subjects = rawSubjects
            .whereType<Map<String, dynamic>>()
            .map(SubjectItem.fromJson)
            .toList();
      } else {
        subjects = _buildStarterSyllabus();
        await _save();
      }
    } catch (_) {
      subjects = _buildStarterSyllabus();
    }
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String encoded = jsonEncode({
        'labels': labels.toJson(),
        'subjects': subjects.map((s) => s.toJson()).toList(),
      });
      await prefs.setString(_kSyllabusStorageKey, encoded);
    } catch (_) {
      // Ignore storage failures gracefully.
    }
  }

  // ---- SUBJECT CRUD ----

  SubjectItem addSubject({
    required String name,
    required int colorIndex,
    required int iconIndex,
    required PriorityLevel priority,
    required int examWeightPercent,
  }) {
    final SubjectItem created = SubjectItem(
      id: _nextId('sub'),
      name: name.trim(),
      colorIndex: colorIndex,
      iconIndex: iconIndex,
      priority: priority,
      examWeightPercent: examWeightPercent,
    );
    subjects.add(created);
    notifyListeners();
    _save();
    return created;
  }

  void updateSubject({
    required String subjectId,
    required String name,
    required int colorIndex,
    required int iconIndex,
    required PriorityLevel priority,
    required int examWeightPercent,
  }) {
    final SubjectItem? subject = _findSubject(subjectId);
    if (subject == null) return;
    subject.name = name.trim();
    subject.colorIndex = colorIndex;
    subject.iconIndex = iconIndex;
    subject.priority = priority;
    subject.examWeightPercent = examWeightPercent;
    notifyListeners();
    _save();
  }

  void deleteSubject(String subjectId) {
    subjects.removeWhere((s) => s.id == subjectId);
    notifyListeners();
    _save();
  }

  // ---- CHAPTER CRUD ----

  void addChapter({required String subjectId, required String title}) {
    final SubjectItem? subject = _findSubject(subjectId);
    if (subject == null) return;
    subject.chapters.add(
      ChapterItem(id: _nextId('ch'), title: title.trim()),
    );
    notifyListeners();
    _save();
  }

  void updateChapter({
    required String subjectId,
    required String chapterId,
    required String title,
  }) {
    final ChapterItem? chapter = _findChapter(subjectId, chapterId);
    if (chapter == null) return;
    chapter.title = title.trim();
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

  // ---- TOPIC CRUD ----

  void addTopic({
    required String subjectId,
    required String chapterId,
    required String title,
    required DifficultyLevel difficulty,
    required int estimatedMinutes,
    required bool isWeak,
    required String notes,
  }) {
    final ChapterItem? chapter = _findChapter(subjectId, chapterId);
    if (chapter == null) return;
    chapter.topics.add(
      TopicItem(
        id: _nextId('top'),
        title: title.trim(),
        difficulty: difficulty,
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
  }) {
    final TopicItem? topic = _findTopic(subjectId, chapterId, topicId);
    if (topic == null) return;
    topic.title = title.trim();
    topic.status = status;
    topic.difficulty = difficulty;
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
        break;
      case TopicStatus.inProgress:
        topic.status = TopicStatus.completed;
        for (final SubtopicItem sub in topic.subtopics) {
          sub.isCompleted = true;
        }
        break;
      case TopicStatus.completed:
        topic.status = TopicStatus.notStarted;
        for (final SubtopicItem sub in topic.subtopics) {
          sub.isCompleted = false;
        }
        break;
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

  // ---- SUBTOPIC CRUD ----

  void addSubtopic({
    required String subjectId,
    required String chapterId,
    required String topicId,
    required String title,
  }) {
    final TopicItem? topic = _findTopic(subjectId, chapterId, topicId);
    if (topic == null) return;
    topic.subtopics.add(
      SubtopicItem(id: _nextId('subt'), title: title.trim()),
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
    // Auto-sync parent topic status based on subtopic checklist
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

  // ---- CUSTOMIZATION & RESET ----

  void updateLabels(SyllabusLabels newLabels) {
    labels = newLabels;
    notifyListeners();
    _save();
  }

  void clearAllSubjects() {
    subjects.clear();
    notifyListeners();
    _save();
  }

  void resetToSampleSyllabus() {
    labels = const SyllabusLabels();
    subjects = _buildStarterSyllabus();
    notifyListeners();
    _save();
  }

  // ---- HELPERS ----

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
        id: _nextId('sub'),
        name: 'Physics',
        colorIndex: 0,
        iconIndex: 0,
        priority: PriorityLevel.high,
        examWeightPercent: 30,
        chapters: [
          ChapterItem(
            id: _nextId('ch'),
            title: 'Laws of Motion',
            topics: [
              TopicItem(
                id: _nextId('top'),
                title: 'Newton\'s Laws & Free Body Diagrams',
                status: TopicStatus.completed,
                difficulty: DifficultyLevel.medium,
                estimatedMinutes: 60,
                notes: 'Focus on tension & pulley constraints.',
                subtopics: [
                  SubtopicItem(
                    id: _nextId('subt'),
                    title: 'Inertia & First Law Concepts',
                    isCompleted: true,
                  ),
                  SubtopicItem(
                    id: _nextId('subt'),
                    title: 'F = ma & Block-Pulley Problems',
                    isCompleted: true,
                  ),
                ],
              ),
              TopicItem(
                id: _nextId('top'),
                title: 'Friction & Inclined Planes',
                status: TopicStatus.inProgress,
                difficulty: DifficultyLevel.hard,
                estimatedMinutes: 75,
                isWeak: true,
                notes: 'Practice angle of repose numericals.',
                subtopics: [
                  SubtopicItem(
                    id: _nextId('subt'),
                    title: 'Static vs Kinetic Friction',
                    isCompleted: true,
                  ),
                  SubtopicItem(
                    id: _nextId('subt'),
                    title: 'Two-Block Friction Numericals',
                    isCompleted: false,
                  ),
                ],
              ),
            ],
          ),
          ChapterItem(
            id: _nextId('ch'),
            title: 'Work, Energy & Power',
            topics: [
              TopicItem(
                id: _nextId('top'),
                title: 'Work-Energy Theorem',
                status: TopicStatus.notStarted,
                difficulty: DifficultyLevel.medium,
                estimatedMinutes: 50,
              ),
            ],
          ),
        ],
      ),
      SubjectItem(
        id: _nextId('sub'),
        name: 'Mathematics',
        colorIndex: 1,
        iconIndex: 1,
        priority: PriorityLevel.high,
        examWeightPercent: 30,
        chapters: [
          ChapterItem(
            id: _nextId('ch'),
            title: 'Integrals',
            topics: [
              TopicItem(
                id: _nextId('top'),
                title: 'Integration by Substitution',
                status: TopicStatus.completed,
                difficulty: DifficultyLevel.easy,
                estimatedMinutes: 55,
              ),
              TopicItem(
                id: _nextId('top'),
                title: 'Definite Integrals & Properties',
                status: TopicStatus.inProgress,
                difficulty: DifficultyLevel.hard,
                estimatedMinutes: 90,
                isWeak: true,
                notes: 'Review King\'s property shortcuts.',
              ),
            ],
          ),
        ],
      ),
      SubjectItem(
        id: _nextId('sub'),
        name: 'Chemistry',
        colorIndex: 2,
        iconIndex: 2,
        priority: PriorityLevel.medium,
        examWeightPercent: 20,
        chapters: [
          ChapterItem(
            id: _nextId('ch'),
            title: 'Chemical Bonding',
            topics: [
              TopicItem(
                id: _nextId('top'),
                title: 'VSEPR Theory & Molecular Geometry',
                status: TopicStatus.notStarted,
                difficulty: DifficultyLevel.medium,
                estimatedMinutes: 60,
                isWeak: true,
              ),
              TopicItem(
                id: _nextId('top'),
                title: 'Hybridization & Bond Order',
                status: TopicStatus.notStarted,
                difficulty: DifficultyLevel.hard,
                estimatedMinutes: 70,
              ),
            ],
          ),
        ],
      ),
      SubjectItem(
        id: _nextId('sub'),
        name: 'Biology',
        colorIndex: 3,
        iconIndex: 3,
        priority: PriorityLevel.medium,
        examWeightPercent: 20,
        chapters: [
          ChapterItem(
            id: _nextId('ch'),
            title: 'Cell Cycle & Division',
            topics: [
              TopicItem(
                id: _nextId('top'),
                title: 'Mitosis vs Meiosis Phases',
                status: TopicStatus.completed,
                difficulty: DifficultyLevel.easy,
                estimatedMinutes: 45,
              ),
            ],
          ),
        ],
      ),
    ];
  }
}
