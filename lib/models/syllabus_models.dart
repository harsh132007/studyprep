import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum TopicStatus { notStarted, inProgress, completed }

enum DifficultyLevel { easy, medium, hard }

enum PriorityLevel { low, medium, high }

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

class SyllabusController extends ChangeNotifier {
  static const String _kSyllabusStorageKey = 'sp_syllabus_data_v1';

  int _idSeed = 0;
  List<SubjectItem> subjects = [];
  SyllabusLabels labels = const SyllabusLabels();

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
  }) {
    final SubjectItem created = SubjectItem(
      id: nextId('sub'),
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

  /// Inserts a complete AI-generated Subject (with all Chapters & Topics) in 1 step.
  SubjectItem importGeneratedSubject(SubjectItem subject) {
    subjects.add(subject);
    notifyListeners();
    _save();
    return subject;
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

  void addChapter({required String subjectId, required String title}) {
    final SubjectItem? subject = _findSubject(subjectId);
    if (subject == null) return;
    subject.chapters.add(
      ChapterItem(id: nextId('ch'), title: title.trim()),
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
        id: nextId('top'),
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
        chapters: [
          ChapterItem(
            id: nextId('ch'),
            title: 'Laws of Motion',
            topics: [
              TopicItem(
                id: nextId('top'),
                title: 'Newton\'s Laws & Free Body Diagrams',
                status: TopicStatus.notStarted,
                difficulty: DifficultyLevel.medium,
                estimatedMinutes: 60,
              ),
              TopicItem(
                id: nextId('top'),
                title: 'Friction & Inclined Planes',
                status: TopicStatus.notStarted,
                difficulty: DifficultyLevel.hard,
                estimatedMinutes: 75,
                isWeak: true,
              ),
            ],
          ),
        ],
      ),
      SubjectItem(
        id: nextId('sub'),
        name: 'Mathematics',
        colorIndex: 1,
        iconIndex: 1,
        priority: PriorityLevel.high,
        examWeightPercent: 30,
        chapters: [
          ChapterItem(
            id: nextId('ch'),
            title: 'Integrals',
            topics: [
              TopicItem(
                id: nextId('top'),
                title: 'Integration by Substitution',
                status: TopicStatus.notStarted,
                difficulty: DifficultyLevel.easy,
                estimatedMinutes: 55,
              ),
              TopicItem(
                id: nextId('top'),
                title: 'Definite Integrals & Properties',
                status: TopicStatus.notStarted,
                difficulty: DifficultyLevel.hard,
                estimatedMinutes: 90,
                isWeak: true,
              ),
            ],
          ),
        ],
      ),
    ];
  }
}

/// AI 1-Tap Syllabus Builder using Gemini 3.5 / 3.8 / 4 + auto-discovery.
class SyllabusAiBuilderService {
  static const List<String> _preferredGeminiModels = [
    'gemini-3.5-flash-lite',
    'gemini-3.8-flash',
    'gemini-4-hydrogen',
    'gemini-3.6-flash',
  ];

  static Future<List<String>> _discoverFallbackModels(String apiKey) async {
    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 10);
    try {
      final Uri uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models?key=$apiKey',
      );
      final HttpClientRequest req = await client.getUrl(uri);
      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return [];
      final String body = await res.transform(utf8.decoder).join();
      final Map<String, dynamic> decoded =
          jsonDecode(body) as Map<String, dynamic>;
      final List<dynamic> models = decoded['models'] as List<dynamic>? ?? [];
      final List<String> discovered = [];

      for (final dynamic item in models) {
        if (item is! Map) continue;
        final String fullName = (item['name'] ?? '').toString();
        if (!fullName.startsWith('models/gemini-')) continue;
        final String shortName = fullName.replaceFirst('models/', '');
        final String lower = shortName.toLowerCase();

        if (lower.contains('image') ||
            lower.contains('tts') ||
            lower.contains('live') ||
            lower.contains('transcribe') ||
            lower.contains('embedding') ||
            lower.contains('audio') ||
            lower.contains('nano-banana') ||
            lower.contains('2.0') ||
            lower.contains('2.5')) {
          continue;
        }

        final List<dynamic> methods =
            item['supportedGenerationMethods'] as List<dynamic>? ?? [];
        if (methods.any((m) => m.toString() == 'generateContent')) {
          discovered.add(shortName);
        }
      }
      return discovered;
    } catch (_) {
      return [];
    } finally {
      client.close(force: true);
    }
  }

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
    final String cleanKey = apiKey.trim();
    if (cleanKey.isEmpty) {
      throw Exception('Please enter your free Gemini API key first.');
    }

    final String outlineBlock = rawSyllabusOutline.trim().isEmpty
        ? 'Generate a comprehensive, well-structured official syllabus covering all major chapters and key topics for "$courseOrSubjectName" ($examLevel).'
        : 'Organize and expand the following syllabus outline into structured chapters and focused study topics:\n"""\n${rawSyllabusOutline.trim()}\n"""';

    final String prompt = '''
You are an expert academic curriculum designer creating a clean, actionable study syllabus tree for a student.

Subject / Course Name: $courseOrSubjectName
Target Exam / Level: $examLevel
$outlineBlock

Rules:
1. Create 5 to 12 logical Chapters in proper learning sequence.
2. Inside each Chapter, create 2 to 6 crisp, specific study Topics (each sized for 30 to 90 minutes of focused study).
3. For each Topic, assign:
   - "difficulty": "easy", "medium", or "hard"
   - "estimatedMinutes": integer between 30 and 120
   - "notes": optional 1-sentence exam focus tip (or empty string "")
4. Return ONLY valid JSON matching this exact structure:
{
  "subjectName": "$courseOrSubjectName",
  "chapters": [
    {
      "title": "Chapter 1: Chapter Name",
      "topics": [
        {
          "title": "Specific Topic Name",
          "difficulty": "medium",
          "estimatedMinutes": 60,
          "notes": "Key exam focus tip"
        }
      ]
    }
  ]
}
''';

    final List<String> modelsToTry = List<String>.from(_preferredGeminiModels);
    bool triedDiscovery = false;
    String lastError = 'Could not connect to Gemini AI.';

    int idx = 0;
    while (idx < modelsToTry.length) {
      final String model = modelsToTry[idx];
      idx++;

      final HttpClient client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 25);

      try {
        final Uri uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$cleanKey',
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
            await request.close().timeout(const Duration(seconds: 45));
        final String body = await response.transform(utf8.decoder).join();

        if (response.statusCode != 200) {
          lastError = _extractApiError(body, response.statusCode);
          if (response.statusCode == 403 ||
              (response.statusCode == 400 &&
                  lastError.toLowerCase().contains('api key'))) {
            throw Exception(lastError);
          }
          if (!triedDiscovery && idx >= _preferredGeminiModels.length) {
            triedDiscovery = true;
            final List<String> live = await _discoverFallbackModels(cleanKey);
            for (final String m in live) {
              if (!modelsToTry.contains(m)) modelsToTry.add(m);
            }
          }
          continue;
        }

        final Map<String, dynamic> outer =
            jsonDecode(body) as Map<String, dynamic>;
        final List<dynamic> candidates =
            outer['candidates'] as List<dynamic>? ?? [];
        if (candidates.isEmpty) {
          lastError = 'Empty response from AI.';
          continue;
        }

        final Map<String, dynamic> content =
            candidates.first['content'] as Map<String, dynamic>;
        final List<dynamic> parts = content['parts'] as List<dynamic>? ?? [];

        final StringBuffer buffer = StringBuffer();
        for (final dynamic part in parts) {
          if (part is Map && part['thought'] != true && part['text'] != null) {
            buffer.write(part['text'].toString());
          }
        }
        String rawText = buffer.toString().trim();
        if (rawText.isEmpty && parts.isNotEmpty && parts.last is Map) {
          rawText = (parts.last['text'] ?? '').toString().trim();
        }

        final dynamic parsed = _extractJsonPayload(rawText);
        if (parsed is! Map<String, dynamic>) {
          lastError = 'Unexpected JSON format from AI.';
          continue;
        }

        final String finalName =
            (parsed['subjectName'] ?? courseOrSubjectName).toString().trim();
        final List<dynamic> rawChapters =
            parsed['chapters'] as List<dynamic>? ?? [];

        final List<ChapterItem> builtChapters = [];
        for (final dynamic rawCh in rawChapters) {
          if (rawCh is! Map) continue;
          final String chTitle = (rawCh['title'] ?? '').toString().trim();
          if (chTitle.isEmpty) continue;

          final List<dynamic> rawTopics =
              rawCh['topics'] as List<dynamic>? ?? [];
          final List<TopicItem> builtTopics = [];
          for (final dynamic rawTop in rawTopics) {
            if (rawTop is! Map) continue;
            final String topTitle = (rawTop['title'] ?? '').toString().trim();
            if (topTitle.isEmpty) continue;

            final String diffStr =
                (rawTop['difficulty'] ?? 'medium').toString().toLowerCase();
            final DifficultyLevel diff = diffStr == 'easy'
                ? DifficultyLevel.easy
                : (diffStr == 'hard'
                    ? DifficultyLevel.hard
                    : DifficultyLevel.medium);

            final int mins = ((rawTop['estimatedMinutes'] as num?)?.toInt() ?? 45)
                .clamp(15, 240);
            final String note = (rawTop['notes'] ?? '').toString().trim();

            builtTopics.add(
              TopicItem(
                id: syllabus.nextId('top'),
                title: topTitle,
                status: TopicStatus.notStarted,
                difficulty: diff,
                estimatedMinutes: mins,
                notes: note,
              ),
            );
          }

          if (builtTopics.isNotEmpty) {
            builtChapters.add(
              ChapterItem(
                id: syllabus.nextId('ch'),
                title: chTitle,
                topics: builtTopics,
              ),
            );
          }
        }

        if (builtChapters.isEmpty) {
          lastError = 'AI returned an empty chapter list. Try a clearer name.';
          continue;
        }

        return SubjectItem(
          id: syllabus.nextId('sub'),
          name: finalName.isEmpty ? courseOrSubjectName.trim() : finalName,
          colorIndex: colorIndex,
          iconIndex: iconIndex,
          priority: priority,
          examWeightPercent: examWeightPercent,
          chapters: builtChapters,
        );
      } on SocketException {
        throw Exception('No internet connection on this tablet.');
      } catch (e) {
        lastError = e.toString().replaceAll('Exception: ', '');
        if (lastError.toLowerCase().contains('api key') ||
            lastError.contains('HTTP 403')) {
          rethrow;
        }
      } finally {
        client.close(force: true);
      }
    }

    throw Exception(lastError);
  }

  static dynamic _extractJsonPayload(String rawText) {
    String clean = rawText.trim();
    if (clean.startsWith('```json')) {
      clean = clean.substring(7);
    } else if (clean.startsWith('```')) {
      clean = clean.substring(3);
    }
    if (clean.endsWith('```')) {
      clean = clean.substring(0, clean.length - 3);
    }
    clean = clean.trim();

    try {
      return jsonDecode(clean);
    } catch (_) {
      final int firstBrace = clean.indexOf('{');
      final int lastBrace = clean.lastIndexOf('}');
      if (firstBrace != -1 && lastBrace > firstBrace) {
        return jsonDecode(clean.substring(firstBrace, lastBrace + 1));
      }
      rethrow;
    }
  }

  static String _extractApiError(String body, int statusCode) {
    try {
      final dynamic decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is Map) {
        final String msg = (decoded['error']['message'] ?? '').toString();
        if (msg.isNotEmpty) return 'HTTP $statusCode: $msg';
      }
    } catch (_) {}
    return 'HTTP $statusCode';
  }
}
