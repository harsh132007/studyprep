import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class QuizQuestion {
  final String id;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String subtopic;
  final String skillType; // Conceptual, Application, Recall, Problem Solving
  final int difficulty; // 1 = Easy, 2 = Medium, 3 = Hard
  final String explanation;

  const QuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.subtopic,
    required this.skillType,
    required this.difficulty,
    required this.explanation,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'question': question,
        'options': options,
        'correctIndex': correctIndex,
        'subtopic': subtopic,
        'skillType': skillType,
        'difficulty': difficulty,
        'explanation': explanation,
      };

  factory QuizQuestion.fromJson(Map<String, dynamic> json) {
    final List<String> rawOptions = (json['options'] as List<dynamic>? ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    while (rawOptions.length < 4) {
      rawOptions.add('Option ${rawOptions.length + 1}');
    }
    final int idx = (json['correctIndex'] is int)
        ? (json['correctIndex'] as int).clamp(0, rawOptions.length - 1)
        : 0;
    final int diff = (json['difficulty'] is int)
        ? (json['difficulty'] as int).clamp(1, 3)
        : 2;

    return QuizQuestion(
      id: (json['id'] ?? 'q_${DateTime.now().microsecondsSinceEpoch}')
          .toString(),
      question: (json['question'] ?? 'Question unavailable').toString().trim(),
      options: rawOptions.take(4).toList(),
      correctIndex: idx,
      subtopic: (json['subtopic'] ?? 'Core Concepts').toString().trim(),
      skillType: (json['skillType'] ?? 'Conceptual').toString().trim(),
      difficulty: diff,
      explanation: (json['explanation'] ??
              'Review this concept in your notes and verify the core rule.')
          .toString()
          .trim(),
    );
  }
}

class QuestionAttempt {
  final QuizQuestion question;
  final int? selectedIndex;
  final int timeSpentSeconds;

  const QuestionAttempt({
    required this.question,
    required this.selectedIndex,
    required this.timeSpentSeconds,
  });

  bool get isSkipped => selectedIndex == null;
  bool get isCorrect =>
      selectedIndex != null && selectedIndex == question.correctIndex;
  bool get isWrong =>
      selectedIndex != null && selectedIndex != question.correctIndex;

  Map<String, dynamic> toJson() => {
        'question': question.toJson(),
        'selectedIndex': selectedIndex,
        'timeSpentSeconds': timeSpentSeconds,
      };

  factory QuestionAttempt.fromJson(Map<String, dynamic> json) {
    return QuestionAttempt(
      question: QuizQuestion.fromJson(
        Map<String, dynamic>.from(json['question'] as Map),
      ),
      selectedIndex: json['selectedIndex'] as int?,
      timeSpentSeconds: (json['timeSpentSeconds'] as int?) ?? 0,
    );
  }
}

class WeakAreaInsight {
  final String areaName;
  final String category; // Subtopic or Skill
  final int correctCount;
  final int totalCount;
  final double accuracyPercent;
  final String severity; // Critical, Moderate, Watch
  final String advice;

  const WeakAreaInsight({
    required this.areaName,
    required this.category,
    required this.correctCount,
    required this.totalCount,
    required this.accuracyPercent,
    required this.severity,
    required this.advice,
  });

  Map<String, dynamic> toJson() => {
        'areaName': areaName,
        'category': category,
        'correctCount': correctCount,
        'totalCount': totalCount,
        'accuracyPercent': accuracyPercent,
        'severity': severity,
        'advice': advice,
      };

  factory WeakAreaInsight.fromJson(Map<String, dynamic> json) {
    return WeakAreaInsight(
      areaName: (json['areaName'] ?? '').toString(),
      category: (json['category'] ?? 'Subtopic').toString(),
      correctCount: (json['correctCount'] as int?) ?? 0,
      totalCount: (json['totalCount'] as int?) ?? 1,
      accuracyPercent: ((json['accuracyPercent'] as num?) ?? 0).toDouble(),
      severity: (json['severity'] ?? 'Moderate').toString(),
      advice: (json['advice'] ?? '').toString(),
    );
  }
}

class AssessmentReport {
  final String id;
  final String subject;
  final String chapter;
  final String subtopicsInput;
  final DateTime completedAt;
  final int studiedMinutes;
  final int totalQuestions;
  final int correctCount;
  final int wrongCount;
  final int skippedCount;
  final double accuracyPercent;
  final double ratingOutOf10;
  final String masteryLabel;
  final double avgSecondsPerQuestion;
  final bool usedAiEngine;
  final List<QuestionAttempt> attempts;
  final List<WeakAreaInsight> weakAreas;
  final List<String> strongAreas;
  final List<String> improvementSteps;

  const AssessmentReport({
    required this.id,
    required this.subject,
    required this.chapter,
    required this.subtopicsInput,
    required this.completedAt,
    required this.studiedMinutes,
    required this.totalQuestions,
    required this.correctCount,
    required this.wrongCount,
    required this.skippedCount,
    required this.accuracyPercent,
    required this.ratingOutOf10,
    required this.masteryLabel,
    required this.avgSecondsPerQuestion,
    required this.usedAiEngine,
    required this.attempts,
    required this.weakAreas,
    required this.strongAreas,
    required this.improvementSteps,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'subject': subject,
        'chapter': chapter,
        'subtopicsInput': subtopicsInput,
        'completedAt': completedAt.toIso8601String(),
        'studiedMinutes': studiedMinutes,
        'totalQuestions': totalQuestions,
        'correctCount': correctCount,
        'wrongCount': wrongCount,
        'skippedCount': skippedCount,
        'accuracyPercent': accuracyPercent,
        'ratingOutOf10': ratingOutOf10,
        'masteryLabel': masteryLabel,
        'avgSecondsPerQuestion': avgSecondsPerQuestion,
        'usedAiEngine': usedAiEngine,
        'attempts': attempts.map((a) => a.toJson()).toList(),
        'weakAreas': weakAreas.map((w) => w.toJson()).toList(),
        'strongAreas': strongAreas,
        'improvementSteps': improvementSteps,
      };

  factory AssessmentReport.fromJson(Map<String, dynamic> json) {
    return AssessmentReport(
      id: (json['id'] ?? '').toString(),
      subject: (json['subject'] ?? 'General').toString(),
      chapter: (json['chapter'] ?? 'Untitled Topic').toString(),
      subtopicsInput: (json['subtopicsInput'] ?? '').toString(),
      completedAt:
          DateTime.tryParse((json['completedAt'] ?? '').toString()) ??
              DateTime.now(),
      studiedMinutes: (json['studiedMinutes'] as int?) ?? 25,
      totalQuestions: (json['totalQuestions'] as int?) ?? 10,
      correctCount: (json['correctCount'] as int?) ?? 0,
      wrongCount: (json['wrongCount'] as int?) ?? 0,
      skippedCount: (json['skippedCount'] as int?) ?? 0,
      accuracyPercent: ((json['accuracyPercent'] as num?) ?? 0).toDouble(),
      ratingOutOf10: ((json['ratingOutOf10'] as num?) ?? 1.0).toDouble(),
      masteryLabel: (json['masteryLabel'] ?? 'Developing').toString(),
      avgSecondsPerQuestion:
          ((json['avgSecondsPerQuestion'] as num?) ?? 0).toDouble(),
      usedAiEngine: (json['usedAiEngine'] as bool?) ?? false,
      attempts: (json['attempts'] as List<dynamic>? ?? [])
          .map((e) => QuestionAttempt.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      weakAreas: (json['weakAreas'] as List<dynamic>? ?? [])
          .map((e) => WeakAreaInsight.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      strongAreas: (json['strongAreas'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      improvementSteps: (json['improvementSteps'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class GeneratedQuizResult {
  final List<QuizQuestion> questions;
  final bool usedAiEngine;
  final String? noticeMessage;

  const GeneratedQuizResult({
    required this.questions,
    required this.usedAiEngine,
    this.noticeMessage,
  });
}

/// Evaluates student answers, calculates a 1.0–10.0 topic rating,
/// isolates weak subtopics/skills, and builds an actionable improvement plan.
class AssessmentAnalyzer {
  static AssessmentReport evaluate({
    required String subject,
    required String chapter,
    required String subtopicsInput,
    required int studiedMinutes,
    required bool usedAiEngine,
    required List<QuestionAttempt> attempts,
  }) {
    final int total = attempts.isEmpty ? 1 : attempts.length;
    int correct = 0;
    int wrong = 0;
    int skipped = 0;
    int totalSeconds = 0;

    double earnedWeight = 0;
    double maxWeight = 0;
    int rushedWrongCount = 0;
    int slowQuestionCount = 0;

    final Map<String, List<QuestionAttempt>> bySubtopic = {};
    final Map<String, List<QuestionAttempt>> bySkill = {};

    for (final QuestionAttempt a in attempts) {
      totalSeconds += a.timeSpentSeconds;
      final double diffWeight = a.question.difficulty == 3
          ? 1.4
          : (a.question.difficulty == 2 ? 1.15 : 1.0);
      maxWeight += diffWeight;

      if (a.isCorrect) {
        correct++;
        earnedWeight += diffWeight;
      } else if (a.isSkipped) {
        skipped++;
      } else {
        wrong++;
        if (a.timeSpentSeconds > 0 && a.timeSpentSeconds < 6) {
          rushedWrongCount++;
        }
      }

      if (a.timeSpentSeconds > 45) {
        slowQuestionCount++;
      }

      bySubtopic.putIfAbsent(a.question.subtopic, () => []).add(a);
      bySkill.putIfAbsent(a.question.skillType, () => []).add(a);
    }

    final double accuracyRatio = correct / total;
    final double weightedRatio = maxWeight > 0 ? (earnedWeight / maxWeight) : 0;
    final double avgSec = totalSeconds / total;

    // Speed & decisiveness factor (0.0 to 1.0)
    double paceFactor = 1.0;
    if (avgSec > 60) {
      paceFactor = 0.72;
    } else if (avgSec > 40) {
      paceFactor = 0.85;
    } else if (avgSec < 4 && accuracyRatio < 0.7) {
      paceFactor = 0.65; // guessing too fast
    }

    // Blended mastery ratio -> mapped strictly onto 1.0 to 10.0 scale
    final double composite =
        (accuracyRatio * 0.68) + (weightedRatio * 0.22) + (paceFactor * accuracyRatio * 0.10);
    final double rawRating = 1.0 + (composite.clamp(0.0, 1.0) * 9.0);
    final double ratingOutOf10 = double.parse(
      rawRating.clamp(1.0, 10.0).toStringAsFixed(1),
    );

    final String masteryLabel = _masteryLabelFor(ratingOutOf10);

    final List<WeakAreaInsight> weakAreas = [];
    final List<String> strongAreas = [];

    // Analyze Subtopics
    bySubtopic.forEach((String subtopic, List<QuestionAttempt> list) {
      final int subCorrect = list.where((e) => e.isCorrect).length;
      final double subAcc = (subCorrect / list.length) * 100.0;
      if (subAcc < 70.0) {
        final String severity =
            subAcc < 40.0 ? 'Critical' : (subAcc < 60.0 ? 'Moderate' : 'Watch');
        weakAreas.add(
          WeakAreaInsight(
            areaName: subtopic,
            category: 'Subtopic',
            correctCount: subCorrect,
            totalCount: list.length,
            accuracyPercent: subAcc,
            severity: severity,
            advice: subAcc < 40.0
                ? 'Re-study "$subtopic" from core theory and solve 5 foundational examples before retrying.'
                : 'Review your wrong answers in "$subtopic" and write 3 concise summary bullets to seal the gap.',
          ),
        );
      } else if (subAcc >= 80.0) {
        strongAreas.add('$subtopic (${subAcc.round()}%)');
      }
    });

    // Analyze Skill Categories
    bySkill.forEach((String skill, List<QuestionAttempt> list) {
      final int skillCorrect = list.where((e) => e.isCorrect).length;
      final double skillAcc = (skillCorrect / list.length) * 100.0;
      if (skillAcc < 70.0) {
        final String severity = skillAcc < 40.0
            ? 'Critical'
            : (skillAcc < 60.0 ? 'Moderate' : 'Watch');
        weakAreas.add(
          WeakAreaInsight(
            areaName: skill,
            category: 'Skill',
            correctCount: skillCorrect,
            totalCount: list.length,
            accuracyPercent: skillAcc,
            severity: severity,
            advice: _adviceForSkill(skill),
          ),
        );
      }
    });

    weakAreas.sort((a, b) => a.accuracyPercent.compareTo(b.accuracyPercent));

    // Build Concrete Improvement Steps
    final List<String> improvementSteps = [];

    final List<WeakAreaInsight> weakSubtopics =
        weakAreas.where((w) => w.category == 'Subtopic').toList();
    if (weakSubtopics.isNotEmpty) {
      final String topNames = weakSubtopics
          .take(3)
          .map((e) => '"${e.areaName}" (${e.correctCount}/${e.totalCount})')
          .join(', ');
      improvementSteps.add(
        'Priority Revision Topics: Focus immediately on $topNames—these pulled your chapter rating down the most.',
      );
    }

    final List<WeakAreaInsight> weakSkills =
        weakAreas.where((w) => w.category == 'Skill').toList();
    for (final WeakAreaInsight ws in weakSkills.take(2)) {
      improvementSteps.add('${ws.areaName} Gap:${ws.advice}');
    }

    if (rushedWrongCount >= 2) {
      improvementSteps.add(
        'Slow Down on Question Stems: You answered $rushedWrongCount wrong questions in under 6 seconds—watch out for keywords like "NOT", "except", or unit conversions.',
      );
    }

    if (slowQuestionCount >= 3) {
      improvementSteps.add(
        'Build Recall Speed: $slowQuestionCount questions took over 45 seconds. Create a 1-page formula/concept sheet for "$chapter" and drill it for 10 minutes tomorrow.',
      );
    }

    if (skipped > 0) {
      improvementSteps.add(
        'Eliminate Unattempted Gaps: You skipped $skipped question(s). Read their explanations below and add those specific subtopics to your next revision block.',
      );
    }

    if (improvementSteps.isEmpty) {
      improvementSteps.add(
        'Excellent mastery of "$chapter"! Lock it into long-term memory with a quick 10-minute spaced-repetition review in 3 days and try Exam-Level difficulty next.',
      );
    } else {
      final int recMinutes = ratingOutOf10 < 5.0
          ? 35
          : (ratingOutOf10 < 7.5 ? 20 : 12);
      improvementSteps.add(
        'Recommended Next Step: Spend ~$recMinutes minutes revising the highlighted wrong answers below, then retake a fresh 10–15 question test to push "$chapter" above 8.5/10.',
      );
    }

    return AssessmentReport(
      id: 'rep_${DateTime.now().millisecondsSinceEpoch}',
      subject: subject.trim().isEmpty ? 'General Studies' : subject.trim(),
      chapter: chapter.trim().isEmpty ? 'Study Session Topic' : chapter.trim(),
      subtopicsInput: subtopicsInput.trim(),
      completedAt: DateTime.now(),
      studiedMinutes: studiedMinutes,
      totalQuestions: attempts.length,
      correctCount: correct,
      wrongCount: wrong,
      skippedCount: skipped,
      accuracyPercent: accuracyRatio * 100.0,
      ratingOutOf10: ratingOutOf10,
      masteryLabel: masteryLabel,
      avgSecondsPerQuestion: avgSec,
      usedAiEngine: usedAiEngine,
      attempts: attempts,
      weakAreas: weakAreas,
      strongAreas: strongAreas,
      improvementSteps: improvementSteps,
    );
  }

  static String _masteryLabelFor(double rating) {
    if (rating >= 9.0) return 'Exam Ready (Mastered)';
    if (rating >= 7.5) return 'Strong Understanding';
    if (rating >= 6.0) return 'Developing Grip';
    if (rating >= 4.0) return 'Needs Revision';
    return 'Critical Gap — Re-study';
  }

  static String _adviceForSkill(String skill) {
    switch (skill.toLowerCase()) {
      case 'conceptual':
        return 'Focus on "why" rules work—draw a quick mind map or teach the concept aloud in your own words.';
      case 'application':
        return 'Move beyond passive reading: solve 6–8 real-world or exam-style applied questions on this chapter.';
      case 'problem solving':
        return 'Practice step-by-step derivations and numericals without looking at the solution first.';
      case 'recall':
        return 'Convert key definitions, dates, terms, and formulas into active-recall flashcards.';
      default:
        return 'Re-examine your incorrect answers and write down the exact rule you missed.';
    }
  }
}

/// Persistent offline store for all post-study test reports + Gemini API key.
class AssessmentStore extends ChangeNotifier {
  AssessmentStore._();
  static final AssessmentStore instance = AssessmentStore._();

  static const String _reportsKey = 'studyprep_assessments_v1';
  static const String _apiKeyPref = 'studyprep_gemini_api_key';

  bool _loaded = false;
  List<AssessmentReport> _reports = [];
  String _geminiApiKey = '';

  List<AssessmentReport> get reports => List.unmodifiable(_reports);
  String get geminiApiKey => _geminiApiKey;
  bool get hasApiKey => _geminiApiKey.trim().isNotEmpty;

  double get averageRating {
    if (_reports.isEmpty) return 0.0;
    final double sum =
        _reports.fold<double>(0.0, (prev, r) => prev + r.ratingOutOf10);
    return double.parse((sum / _reports.length).toStringAsFixed(1));
  }

  List<AssessmentReport> get priorityWeakReports {
    final List<AssessmentReport> copy = List<AssessmentReport>.from(_reports);
    copy.sort((a, b) => a.ratingOutOf10.compareTo(b.ratingOutOf10));
    return copy;
  }

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _geminiApiKey = prefs.getString(_apiKeyPref) ?? '';
    final String? raw = prefs.getString(_reportsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
        _reports = decoded
            .map((e) =>
                AssessmentReport.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        _reports = [];
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> saveReport(AssessmentReport report) async {
    await ensureLoaded();
    _reports.insert(0, report);
    if (_reports.length > 100) {
      _reports = _reports.take(100).toList();
    }
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _reportsKey,
      jsonEncode(_reports.map((r) => r.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<void> deleteReport(String id) async {
    await ensureLoaded();
    _reports.removeWhere((r) => r.id == id);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _reportsKey,
      jsonEncode(_reports.map((r) => r.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<void> saveApiKey(String key) async {
    await ensureLoaded();
    _geminiApiKey = key.trim();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiKeyPref, _geminiApiKey);
    notifyListeners();
  }
}

/// Generates 10–15 targeted MCQs via Gemini AI (when key is set)
/// or falls back seamlessly to the built-in Smart Offline Question Engine.
class QuizGeneratorService {
  static Future<GeneratedQuizResult> generateQuiz({
    required String subject,
    required String chapter,
    required String subtopicsInput,
    required int questionCount,
    required String difficultyMode,
    required String apiKey,
  }) async {
    final int safeCount = questionCount.clamp(10, 15);
    final String cleanKey = apiKey.trim();

    if (cleanKey.isNotEmpty) {
      try {
        final List<QuizQuestion> aiQuestions = await _generateWithGemini(
          apiKey: cleanKey,
          subject: subject,
          chapter: chapter,
          subtopicsInput: subtopicsInput,
          questionCount: safeCount,
          difficultyMode: difficultyMode,
        );
        if (aiQuestions.length >= 10) {
          return GeneratedQuizResult(
            questions: aiQuestions.take(safeCount).toList(),
            usedAiEngine: true,
          );
        }
      } catch (e) {
        final List<QuizQuestion> fallback = _OfflineQuestionBank.buildQuestions(
          subject: subject,
          chapter: chapter,
          subtopicsInput: subtopicsInput,
          count: safeCount,
          difficultyMode: difficultyMode,
        );
        return GeneratedQuizResult(
          questions: fallback,
          usedAiEngine: false,
          noticeMessage:
              'AI request could not connect (${e.toString().replaceAll('Exception: ', '')}). Switched to Smart Offline Engine.',
        );
      }
    }

    final List<QuizQuestion> offlineQuestions =
        _OfflineQuestionBank.buildQuestions(
      subject: subject,
      chapter: chapter,
      subtopicsInput: subtopicsInput,
      count: safeCount,
      difficultyMode: difficultyMode,
    );
    return GeneratedQuizResult(
      questions: offlineQuestions,
      usedAiEngine: false,
      noticeMessage: cleanKey.isEmpty
          ? 'Running Smart Offline Engine. Add a free Gemini API key in AI Settings for 100% custom chapter questions on any topic.'
          : null,
    );
  }

  static Future<List<QuizQuestion>> _generateWithGemini({
    required String apiKey,
    required String subject,
    required String chapter,
    required String subtopicsInput,
    required int questionCount,
    required String difficultyMode,
  }) async {
    final Uri uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$apiKey',
    );

    final String subtopicLine = subtopicsInput.trim().isEmpty
        ? 'Cover all major core concepts, formulas, applications, and common exam traps of this chapter.'
        : 'Pay special attention to these subtopics: $subtopicsInput.';

    final String prompt = '''
You are an expert exam coach creating a diagnostic test for a student who just finished studying.
Subject: $subject
Chapter / Topic: $chapter$subtopicLine
Difficulty Mode: $difficultyMode
Number of questions: EXACTLY $questionCount multiple-choice questions.

Rules:
1. Every question must be factually accurate, clear, and directly test "$chapter" in "$subject".
2. Each question must have EXACTLY 4 distinct options and 1 unambiguously correct answer.
3. Spread questions across 3 to 5 specific subtopics inside "$chapter" and across skill types: "Conceptual", "Application", "Recall", "Problem Solving".
4. Provide a concise 1–2 sentence explanation for every answer.
5. Return ONLY a valid JSON object matching this exact structure:
{
  "questions": [
    {
      "id": "q1",
      "question": "Question text here?",
      "options": ["Option A", "Option B", "Option C", "Option D"],
      "correctIndex": 0,
      "subtopic": "Specific Subtopic Name",
      "skillType": "Conceptual",
      "difficulty": 2,
      "explanation": "Why the correct option is right."
    }
  ]
}
''';

    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 25);

    try {
      final HttpClientRequest request = await client.postUrl(uri);
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {
            'temperature': 0.45,
            'responseMimeType': 'application/json',
          },
        }),
      );

      final HttpClientResponse response =
          await request.close().timeout(const Duration(seconds: 35));
      final String body = await response.transform(utf8.decoder).join();

      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final Map<String, dynamic> outer =
          jsonDecode(body) as Map<String, dynamic>;
      final List<dynamic> candidates =
          outer['candidates'] as List<dynamic>? ?? [];
      if (candidates.isEmpty) {
        throw Exception('Empty AI response');
      }

      final Map<String, dynamic> content =
          candidates.first['content'] as Map<String, dynamic>;
      final List<dynamic> parts = content['parts'] as List<dynamic>? ?? [];
      String rawText = parts.isNotEmpty ? (parts.first['text'] ?? '').toString() : '';

      // Clean possible markdown fences
      rawText = rawText.trim();
      if (rawText.startsWith('```json')) {
        rawText = rawText.substring(7);
      } else if (rawText.startsWith('```')) {
        rawText = rawText.substring(3);
      }
      if (rawText.endsWith('```')) {
        rawText = rawText.substring(0, rawText.length - 3);
      }
      rawText = rawText.trim();

      final dynamic parsed = jsonDecode(rawText);
      final List<dynamic> qList = parsed is Map<String, dynamic>
          ? (parsed['questions'] as List<dynamic>? ?? [])
          : (parsed is List<dynamic> ? parsed : []);

      return qList
          .whereType<Map>()
          .map((m) => QuizQuestion.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } finally {
      client.close(force: true);
    }
  }
}

/// Built-in Offline Question Engine with rich subject banks + adaptive topic questions.
class _OfflineQuestionBank {
  static List<QuizQuestion> buildQuestions({
    required String subject,
    required String chapter,
    required String subtopicsInput,
    required int count,
    required String difficultyMode,
  }) {
    final String combined = '${subject.toLowerCase()} ${chapter.toLowerCase()} ${subtopicsInput.toLowerCase()}';
    final List<QuizQuestion> pool = [];

    if (_matchesAny(combined, [
      'physics', 'motion', 'force', 'newton', 'energy', 'work', 'power',
      'optics', 'light', 'electric', 'electrostat', 'magnet', 'wave', 'thermo',
      'gravitation', 'kinematics', 'rotational', 'current', 'circuit', 'quantum'
    ])) {
      pool.addAll(_physicsBank);
    } else if (_matchesAny(combined, [
      'chem', 'organic', 'inorganic', 'atom', 'mole', 'acid', 'base',
      'bond', 'periodic', 'equilibrium', 'kinetics', 'alkane', 'alcohol',
      'redox', 'solution', 'electrochem', 'hydrocarbon', 'polymer'
    ])) {
      pool.addAll(_chemistryBank);
    } else if (_matchesAny(combined, [
      'math', 'algebra', 'calculus', 'integral', 'derivative', 'matrix',
      'matrices', 'vector', 'trig', 'geometry', 'probability', 'statistics',
      'quadratic', 'function', 'limit', 'sequence', 'series', 'coordinate'
    ])) {
      pool.addAll(_mathBank);
    } else if (_matchesAny(combined, [
      'bio', 'cell', 'genetic', 'dna', 'rna', 'anatomy', 'plant', 'human',
      'ecology', 'evolution', 'enzyme', 'photosynthesis', 'respiration',
      'nervous', 'hormone', 'reproduction', 'microbe', 'immun'
    ])) {
      pool.addAll(_biologyBank);
    } else if (_matchesAny(combined, [
      'computer', 'coding', 'program', 'python', 'java', 'dart', 'flutter',
      'algorithm', 'data structure', 'dsa', 'sql', 'database', 'network',
      'os', 'operating system', 'array', 'tree', 'graph', 'oop'
    ])) {
      pool.addAll(_csBank);
    } else if (_matchesAny(combined, [
      'history', 'polity', 'civics', 'geography', 'economics', 'constitution',
      'revolution', 'war', 'empire', 'gdp', 'inflation', 'parliament', 'social'
    ])) {
      pool.addAll(_humanitiesBank);
    } else {
      pool.addAll(_buildUniversalDiagnosticBank(
        subject: subject,
        chapter: chapter,
        subtopicsInput: subtopicsInput,
      ));
    }

    // Filter / prioritize difficulty if requested
    final List<QuizQuestion> ordered = List<QuizQuestion>.from(pool);
    ordered.shuffle(Random());

    if (difficultyMode == 'Exam-Level') {
      ordered.sort((a, b) => b.difficulty.compareTo(a.difficulty));
    } else if (difficultyMode == 'Conceptual') {
      ordered.sort((a, b) =>
          (a.skillType == 'Conceptual' ? 0 : 1)
              .compareTo(b.skillType == 'Conceptual' ? 0 : 1));
    }

    // Ensure exact requested count (10–15)
    final List<QuizQuestion> selected = ordered.take(count).toList();
    if (selected.length < count) {
      final List<QuizQuestion> extra = _buildUniversalDiagnosticBank(
        subject: subject,
        chapter: chapter,
        subtopicsInput: subtopicsInput,
      );
      for (final QuizQuestion q in extra) {
        if (selected.length >= count) break;
        selected.add(q);
      }
    }
    return selected;
  }

  static bool _matchesAny(String text, List<String> keywords) {
    for (final String k in keywords) {
      if (text.contains(k)) return true;
    }
    return false;
  }

  static List<QuizQuestion> _buildUniversalDiagnosticBank({
    required String subject,
    required String chapter,
    required String subtopicsInput,
  }) {
    final String topic = chapter.trim().isEmpty ? 'this chapter' : chapter.trim();
    final List<String> subs = subtopicsInput
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    String subAt(int i, String fallback) =>
        subs.isNotEmpty ? subs[i % subs.length] : fallback;

    return [
      QuizQuestion(
        id: 'u1',
        question:
            'In "$topic", what is the most reliable way to verify you truly understand a core principle rather than memorizing words?',
        options: [
          'Explaining how it works on an unfamiliar example without notes',
          'Re-reading the highlighted paragraph three times',
          'Copying the textbook definition word for word',
          'Recognizing the heading when you see it in the index',
        ],
        correctIndex: 0,
        subtopic: subAt(0, 'Core Principles'),
        skillType: 'Conceptual',
        difficulty: 1,
        explanation:
            'Transferring a principle to a new unseen example proves conceptual understanding rather than surface familiarity.',
      ),
      QuizQuestion(
        id: 'u2',
        question:
            'When solving an exam question on "${subAt(1, topic)}", which step prevents the highest number of avoidable mistakes?',
        options: [
          'Identifying given conditions, constraints, and what is actually asked before solving',
          'Jumping directly to the longest formula you remember',
          'Skipping unit or condition checks to save 5 seconds',
          'Picking the option that looks most mathematically complex',
        ],
        correctIndex: 0,
        subtopic: subAt(1, 'Problem Framing'),
        skillType: 'Application',
        difficulty: 2,
        explanation:
            'Most exam errors come from misreading constraints, units, or boundary conditions before applying a rule.',
      ),
      QuizQuestion(
        id: 'u3',
        question:
            'Suppose two concepts inside "$topic" look nearly identical in an exam. What is the best test to distinguish them?',
        options: [
          'Compare their necessary conditions and an edge case where one fails while the other holds',
          'Check which concept appeared earlier in the chapter',
          'Memorize only the shorter definition',
          'Assume both always produce the same output',
        ],
        correctIndex: 0,
        subtopic: subAt(2, 'Concept Contrast'),
        skillType: 'Conceptual',
        difficulty: 2,
        explanation:
            'Boundary conditions and counterexamples cleanly separate easily confused concepts.',
      ),
      QuizQuestion(
        id: 'u4',
        question:
            'Which revision habit best strengthens long-term retention of "$topic" after today\'s study session?',
        options: [
          'Active recall quizzes spaced at 1 day, 3 days, and 7 days',
          'Passive re-reading of the full chapter every single night',
          'Highlighting 80% of the textbook page in bright colors',
          'Waiting until the night before the exam to revisit it',
        ],
        correctIndex: 0,
        subtopic: subAt(3, 'Retention Strategy'),
        skillType: 'Recall',
        difficulty: 1,
        explanation:
            'Spaced active recall forces retrieval pathways to strengthen and exposes weak spots early.',
      ),
      QuizQuestion(
        id: 'u5',
        question:
            'In "$topic", when a standard rule or formula gives an unexpected result, what should you check FIRST?',
        options: [
          'Whether the underlying assumptions or domain conditions of that rule are satisfied',
          'Whether the textbook printed a typo',
          'Whether reversing the sign randomly fixes the answer',
          'Whether ignoring half the given data simplifies it',
        ],
        correctIndex: 0,
        subtopic: subAt(0, 'Assumptions & Limits'),
        skillType: 'Problem Solving',
        difficulty: 3,
        explanation:
            'Every rule has validity conditions; applying a rule outside its valid domain is a classic exam trap.',
      ),
      QuizQuestion(
        id: 'u6',
        question:
            'While testing yourself on "${subAt(1, topic)}", you hesitate for 40 seconds before recalling a key term. What does that signal?',
        options: [
          'Fragile recall—the concept needs targeted practice before exam pressure',
          'Complete mastery that needs zero further review',
          'You should delete the topic from your syllabus',
          'Time spent thinking never affects exam performance',
        ],
        correctIndex: 0,
        subtopic: subAt(1, 'Retrieval Fluency'),
        skillType: 'Recall',
        difficulty: 2,
        explanation:
            'Slow retrieval indicates fragile memory traces that often break down under timed exam stress.',
      ),
      QuizQuestion(
        id: 'u7',
        question:
            'In a multi-step question from "$topic", how do you verify your final answer quickly?',
        options: [
          'Plug the result back into the original condition or test an extreme/limiting case',
          'Check if the answer is a round integer',
          'Re-read only the final line of your scratch work',
          'Assume the first calculation is always error-free',
        ],
        correctIndex: 0,
        subtopic: subAt(2, 'Verification'),
        skillType: 'Problem Solving',
        difficulty: 3,
        explanation:
            'Back-substitution and limiting-case sanity checks catch sign, scale, and logic errors immediately.',
      ),
      QuizQuestion(
        id: 'u8',
        question:
            'Why do tricky multiple-choice questions on "$topic" include "distractor" options?',
        options: [
          'They match the exact outputs produced by the most common student misconceptions',
          'They are chosen completely at random without relation to the topic',
          'They are always the shortest answers',
          'They are meant to be chosen whenever you are unsure',
        ],
        correctIndex: 0,
        subtopic: subAt(3, 'Exam Traps'),
        skillType: 'Application',
        difficulty: 2,
        explanation:
            'Recognizing common mistakes (sign flips, missing factors, swapped definitions) helps eliminate distractors.',
      ),
      QuizQuestion(
        id: 'u9',
        question:
            'How should you connect "$topic" with earlier chapters in "$subject"?',
        options: [
          'Map how prerequisites feed into this chapter and which future topics depend on it',
          'Treat every chapter as completely isolated facts',
          'Skip prerequisite links to save time',
          'Only study links if they appear in bold text',
        ],
        correctIndex: 0,
        subtopic: subAt(0, 'Topic Synthesis'),
        skillType: 'Conceptual',
        difficulty: 2,
        explanation:
            'High-weightage exam questions frequently combine ideas across linked chapters.',
      ),
      QuizQuestion(
        id: 'u10',
        question:
            'If you get a question wrong on "${subAt(2, topic)}", what turns that mistake into guaranteed improvement?',
        options: [
          'Logging the exact reason you missed it and solving a similar variant 24 hours later',
          'Glancing at the answer key and immediately closing the book',
          'Blaming the question wording and skipping the topic',
          'Memorizing only the letter (A/B/C/D) of the answer',
        ],
        correctIndex: 0,
        subtopic: subAt(2, 'Error Analysis'),
        skillType: 'Application',
        difficulty: 1,
        explanation:
            'Error logs paired with delayed re-testing permanently remove recurring weak spots.',
      ),
      QuizQuestion(
        id: 'u11',
        question:
            'Which diagram or visual aid is most powerful when summarizing "$topic" onto a single revision sheet?',
        options: [
          'A structured cause-effect flowchart or comparison table highlighting exceptions',
          'A full-page block of copied textbook paragraphs',
          'Decorative borders with minimal conceptual links',
          'Unlabeled sketches without key rules',
        ],
        correctIndex: 0,
        subtopic: subAt(1, 'Visual Synthesis'),
        skillType: 'Recall',
        difficulty: 2,
        explanation:
            'Comparison tables and flowcharts compress relationships and exceptions for rapid pre-exam scanning.',
      ),
      QuizQuestion(
        id: 'u12',
        question:
            'When an exam question asks for the "best" or "most direct" conclusion in "$topic", what is required?',
        options: [
          'Evaluating all four choices against the exact premise rather than stopping at the first plausible phrase',
          'Selecting whichever choice uses the most technical jargon',
          'Always choosing option C when two options seem close',
          'Ignoring qualifiers like "always", "only", or "primarily"',
        ],
        correctIndex: 0,
        subtopic: subAt(3, 'Critical Elimination'),
        skillType: 'Problem Solving',
        difficulty: 3,
        explanation:
            'Qualifiers and precise premises distinguish partially true distractors from the fully accurate answer.',
      ),
      QuizQuestion(
        id: 'u13',
        question:
            'What indicates that you are ready to move from basic practice to timed exam-level drills in "$topic"?',
        options: [
          'Consistently scoring above 80% accuracy on untimed mixed questions with clear reasoning',
          'Finishing reading the chapter once without solving any questions',
          'Watching a single summary video at 2x speed',
          'Feeling confident before attempting a single test',
        ],
        correctIndex: 0,
        subtopic: subAt(0, 'Mastery Readiness'),
        skillType: 'Application',
        difficulty: 2,
        explanation:
            'Accuracy must come before speed; drilling speed too early reinforces flawed habits.',
      ),
      QuizQuestion(
        id: 'u14',
        question:
            'In "$topic", what is the biggest danger of "illusion of competence" right after a long study block?',
        options: [
          'Recognizing solved examples while looking at them, yet freezing when solving from a blank page',
          'Testing yourself too soon after reading',
          'Writing short self-explanations in the margin',
          'Timing your practice questions',
        ],
        correctIndex: 0,
        subtopic: subAt(1, 'Metacognition'),
        skillType: 'Conceptual',
        difficulty: 2,
        explanation:
            'Blank-page testing immediately exposes the gap between recognition and true problem-solving ability.',
      ),
      QuizQuestion(
        id: 'u15',
        question:
            'If a subtopic of "$topic" scores under 50% on today\'s diagnostic, how should you schedule your next session?',
        options: [
          'Break it into smaller micro-concepts, re-learn the core rule, and re-test within 48 hours',
          'Ignore it for three weeks and hope it feels easier later',
          'Only study chapters you already score 95% on',
          'Increase reading speed without checking comprehension',
        ],
        correctIndex: 0,
        subtopic: subAt(2, 'Targeted Remediation'),
        skillType: 'Problem Solving',
        difficulty: 1,
        explanation:
            'Targeted micro-remediation within 48 hours yields the highest score jump per hour studied.',
      ),
    ];
  }

  static final List<QuizQuestion> _physicsBank = [
    const QuizQuestion(
      id: 'p1',
      question:
          'If the net external force acting on a moving body suddenly becomes zero, what happens to its velocity?',
      options: [
        'It remains constant in both magnitude and direction',
        'It drops immediately to zero',
        'It decreases uniformly until the body stops',
        'It changes direction but keeps constant speed',
      ],
      correctIndex: 0,
      subtopic: 'Laws of Motion',
      skillType: 'Conceptual',
      difficulty: 1,
      explanation:
          'By Newton\'s First Law, zero net force means zero acceleration, so velocity stays constant.',
    ),
    const QuizQuestion(
      id: 'p2',
      question:
          'A body of mass 2 kg moves with velocity 4 m/s. What is its kinetic energy?',
      options: ['16 J', '8 J', '32 J', '4 J'],
      correctIndex: 0,
      subtopic: 'Work, Energy & Power',
      skillType: 'Problem Solving',
      difficulty: 1,
      explanation: 'KE = 1/2 * m * v^2 = 0.5 * 2 * 16 = 16 J.',
    ),
    const QuizQuestion(
      id: 'p3',
      question:
          'Which quantity is conserved in BOTH elastic and inelastic collisions (with no external impulse)?',
      options: [
        'Total linear momentum',
        'Total kinetic energy',
        'Velocity of each individual particle',
        'Mechanical energy only',
      ],
      correctIndex: 0,
      subtopic: 'Momentum & Collisions',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation:
          'Total linear momentum is always conserved in isolated systems, whereas kinetic energy is only conserved in elastic collisions.',
    ),
    const QuizQuestion(
      id: 'p4',
      question:
          'If the distance between two point charges is doubled, the electrostatic force between them becomes:',
      options: ['One-fourth', 'Half', 'Double', 'Four times'],
      correctIndex: 0,
      subtopic: 'Electrostatics',
      skillType: 'Application',
      difficulty: 1,
      explanation:
          'Coulomb\'s Law follows an inverse-square relationship (F proportional to 1/r^2), so doubling r reduces F by 4.',
    ),
    const QuizQuestion(
      id: 'p5',
      question:
          'Two identical resistors of 6 Ohm each are connected in parallel. What is their equivalent resistance?',
      options: ['3 Ohm', '12 Ohm', '6 Ohm', '1.5 Ohm'],
      correctIndex: 0,
      subtopic: 'Current Electricity',
      skillType: 'Problem Solving',
      difficulty: 1,
      explanation: 'For two equal resistors in parallel, R_eq = R/2 = 6/2 = 3 Ohm.',
    ),
    const QuizQuestion(
      id: 'p6',
      question:
          'For a projectile launched on level ground (ignoring air resistance), at the highest point of its trajectory:',
      options: [
        'Vertical velocity is zero, but acceleration is still g downward',
        'Both velocity and acceleration are zero',
        'Horizontal velocity is zero and acceleration is upward',
        'Speed is maximum and acceleration is zero',
      ],
      correctIndex: 0,
      subtopic: 'Kinematics',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation:
          'Gravity acts continuously downward (a = g), while only the vertical component of velocity becomes zero at peak height.',
    ),
    const QuizQuestion(
      id: 'p7',
      question:
          'What is the SI unit of magnetic flux?',
      options: ['Weber (Wb)', 'Tesla (T)', 'Henry (H)', 'Farad (F)'],
      correctIndex: 0,
      subtopic: 'Magnetism & EMI',
      skillType: 'Recall',
      difficulty: 1,
      explanation:
          'Magnetic flux is measured in Webers (Wb = T * m^2); Tesla is magnetic field strength.',
    ),
    const QuizQuestion(
      id: 'p8',
      question:
          'In an isothermal process for an ideal gas, which quantity remains zero?',
      options: [
        'Change in internal energy (Delta U)',
        'Work done by the gas (W)',
        'Heat transferred (Q)',
        'Change in pressure (Delta P)',
      ],
      correctIndex: 0,
      subtopic: 'Thermodynamics',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation:
          'Internal energy of an ideal gas depends only on temperature; constant T implies Delta U = 0.',
    ),
    const QuizQuestion(
      id: 'p9',
      question:
          'When light travels from air into glass (denser medium), which property remains unchanged?',
      options: ['Frequency', 'Wavelength', 'Speed', 'Direction at oblique incidence'],
      correctIndex: 0,
      subtopic: 'Optics',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation:
          'Frequency depends solely on the source; speed and wavelength decrease proportionally in a denser medium.',
    ),
    const QuizQuestion(
      id: 'p10',
      question:
          'The slope of a velocity-time graph at any instant represents:',
      options: ['Instantaneous acceleration', 'Displacement', 'Instantaneous speed', 'Jerk'],
      correctIndex: 0,
      subtopic: 'Kinematics',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'dv/dt is acceleration, whereas the area under the v-t graph gives displacement.',
    ),
    const QuizQuestion(
      id: 'p11',
      question:
          'A torque of 10 N*m acts on a wheel with moment of inertia 2 kg*m^2. What is its angular acceleration?',
      options: ['5 rad/s^2', '20 rad/s^2', '0.2 rad/s^2', '8 rad/s^2'],
      correctIndex: 0,
      subtopic: 'Rotational Motion',
      skillType: 'Problem Solving',
      difficulty: 2,
      explanation: 'Using tau = I * alpha, alpha = 10 / 2 = 5 rad/s^2.',
    ),
    const QuizQuestion(
      id: 'p12',
      question:
          'Lenz\'s Law is a direct consequence of the law of conservation of:',
      options: ['Energy', 'Charge', 'Angular momentum', 'Mass'],
      correctIndex: 0,
      subtopic: 'Magnetism & EMI',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation:
          'Induced current opposes the change causing it so mechanical work must be done to generate electrical energy.',
    ),
    const QuizQuestion(
      id: 'p13',
      question:
          'If a wire is stretched to double its original length (keeping volume constant), its resistance becomes:',
      options: ['4 times', '2 times', 'Half', '8 times'],
      correctIndex: 0,
      subtopic: 'Current Electricity',
      skillType: 'Application',
      difficulty: 3,
      explanation:
          'Doubling L halves cross-sectional area A to keep volume constant; R = rho*L/A increases by 2 / (1/2) = 4 times.',
    ),
    const QuizQuestion(
      id: 'p14',
      question:
          'In Simple Harmonic Motion, where is the restoring force maximum?',
      options: [
        'At the extreme positions',
        'At the mean (equilibrium) position',
        'Halfway between mean and extreme',
        'It is constant everywhere',
      ],
      correctIndex: 0,
      subtopic: 'Oscillations & Waves',
      skillType: 'Application',
      difficulty: 2,
      explanation: 'Since F = -k*x, force magnitude peaks where displacement x is maximum (extreme positions).',
    ),
    const QuizQuestion(
      id: 'p15',
      question:
          'In the photoelectric effect, increasing the intensity of light above threshold frequency increases:',
      options: [
        'The number of emitted photoelectrons per second (photocurrent)',
        'The maximum kinetic energy of each photoelectron',
        'The work function of the metal',
        'The threshold wavelength',
      ],
      correctIndex: 0,
      subtopic: 'Modern Physics',
      skillType: 'Conceptual',
      difficulty: 3,
      explanation:
          'Intensity controls photon count (current), whereas frequency determines maximum kinetic energy.',
    ),
  ];

  static final List<QuizQuestion> _chemistryBank = [
    const QuizQuestion(
      id: 'c1',
      question: 'Which quantum number determines the shape of an atomic orbital?',
      options: [
        'Azimuthal quantum number (l)',
        'Principal quantum number (n)',
        'Magnetic quantum number (m)',
        'Spin quantum number (s)',
      ],
      correctIndex: 0,
      subtopic: 'Atomic Structure',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'n gives shell/size, l gives subshell shape (s, p, d, f), m gives orientation, and s gives spin.',
    ),
    const QuizQuestion(
      id: 'c2',
      question: 'Across a period from left to right in the periodic table, electronegativity generally:',
      options: ['Increases', 'Decreases', 'Remains constant', 'First decreases then increases'],
      correctIndex: 0,
      subtopic: 'Periodic Trends',
      skillType: 'Conceptual',
      difficulty: 1,
      explanation: 'Effective nuclear charge increases and atomic radius decreases across a period, pulling bonding electrons more strongly.',
    ),
    const QuizQuestion(
      id: 'c3',
      question: 'What is the hybridization of carbon in methane (CH4)?',
      options: ['sp3', 'sp2', 'sp', 'sp3d'],
      correctIndex: 0,
      subtopic: 'Chemical Bonding',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'Carbon forms 4 sigma bonds with no lone pairs, giving tetrahedral sp3 hybridization.',
    ),
    const QuizQuestion(
      id: 'c4',
      question: 'According to Le Chatelier\'s principle, increasing temperature shifts an endothermic equilibrium toward:',
      options: [
        'The products (forward direction)',
        'The reactants (reverse direction)',
        'No shift occurs',
        'Only solid phases',
      ],
      correctIndex: 0,
      subtopic: 'Chemical Equilibrium',
      skillType: 'Application',
      difficulty: 2,
      explanation: 'Endothermic reactions absorb heat; adding heat drives equilibrium forward to consume the added heat.',
    ),
    const QuizQuestion(
      id: 'c5',
      question: 'What is the pH of a 0.001 M strong monoprotic acid (HCl) solution at 25°C?',
      options: ['3', '1', '11', '4'],
      correctIndex: 0,
      subtopic: 'Acids & Bases',
      skillType: 'Problem Solving',
      difficulty: 1,
      explanation: '[H+] = 10^-3 M, so pH = -log10(10^-3) = 3.',
    ),
    const QuizQuestion(
      id: 'c6',
      question: 'In a redox reaction, an oxidizing agent:',
      options: [
        'Gains electrons and gets reduced',
        'Loses electrons and gets oxidized',
        'Neither gains nor loses electrons',
        'Increases its oxidation state',
      ],
      correctIndex: 0,
      subtopic: 'Redox Reactions',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'An oxidizing agent oxidizes another species by accepting electrons, thereby reducing itself.',
    ),
    const QuizQuestion(
      id: 'c7',
      question: 'Which factor changes the value of the equilibrium constant (K) for a given reaction?',
      options: [
        'Temperature only',
        'Adding a catalyst',
        'Changing initial reactant concentrations',
        'Increasing total pressure at constant temperature',
      ],
      correctIndex: 0,
      subtopic: 'Chemical Equilibrium',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'Equilibrium constant K depends solely on temperature; catalysts only speed up reaching equilibrium.',
    ),
    const QuizQuestion(
      id: 'c8',
      question: 'Which intermolecular force explains the unusually high boiling point of water (H2O)?',
      options: [
        'Hydrogen bonding',
        'London dispersion forces only',
        'Metallic bonding',
        'Ionic lattice energy',
      ],
      correctIndex: 0,
      subtopic: 'Chemical Bonding',
      skillType: 'Application',
      difficulty: 1,
      explanation: 'Strong hydrogen bonds between H and highly electronegative O require extra energy to break.',
    ),
    const QuizQuestion(
      id: 'c9',
      question: 'For a first-order reaction, the half-life (t_1/2) is:',
      options: [
        'Independent of initial reactant concentration',
        'Directly proportional to initial concentration',
        'Inversely proportional to initial concentration',
        'Always equal to zero',
      ],
      correctIndex: 0,
      subtopic: 'Chemical Kinetics',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'For first-order kinetics, t_1/2 = 0.693 / k, which does not depend on [A]0.',
    ),
    const QuizQuestion(
      id: 'c10',
      question: 'How many moles are present in 36 g of water (molar mass = 18 g/mol)?',
      options: ['2 moles', '0.5 moles', '18 moles', '4 moles'],
      correctIndex: 0,
      subtopic: 'Mole Concept',
      skillType: 'Problem Solving',
      difficulty: 1,
      explanation: 'Moles = mass / molar mass = 36 / 18 = 2 moles.',
    ),
    const QuizQuestion(
      id: 'c11',
      question: 'Which carbocation is the MOST stable in organic reactions?',
      options: [
        'Tertiary (3°) carbocation',
        'Secondary (2°) carbocation',
        'Primary (1°) carbocation',
        'Methyl carbocation',
      ],
      correctIndex: 0,
      subtopic: 'Organic Mechanisms',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'Greater +I inductive effect and more hyperconjugation structures stabilize tertiary carbocations.',
    ),
    const QuizQuestion(
      id: 'c12',
      question: 'A reaction is spontaneous at constant T and P when Gibbs free energy change (Delta G) is:',
      options: ['Negative (Delta G < 0)', 'Positive (Delta G > 0)', 'Zero (Delta G = 0)', 'Infinite'],
      correctIndex: 0,
      subtopic: 'Thermodynamics',
      skillType: 'Recall',
      difficulty: 2,
      explanation: 'Delta G < 0 indicates a thermodynamically spontaneous process.',
    ),
    const QuizQuestion(
      id: 'c13',
      question: 'Which mechanism proceeds in a single concerted step with inversion of configuration?',
      options: ['SN2', 'SN1', 'E1', 'Free radical substitution'],
      correctIndex: 0,
      subtopic: 'Organic Mechanisms',
      skillType: 'Application',
      difficulty: 3,
      explanation: 'SN2 involves backside nucleophilic attack in one step, causing Walden inversion.',
    ),
    const QuizQuestion(
      id: 'c14',
      question: 'Adding a non-volatile solute to a pure solvent causes its boiling point to:',
      options: ['Increase (boiling point elevation)', 'Decrease', 'Stay unchanged', 'Drop to freezing point'],
      correctIndex: 0,
      subtopic: 'Solutions & Colligative Properties',
      skillType: 'Application',
      difficulty: 2,
      explanation: 'Non-volatile solutes lower vapor pressure, requiring a higher temperature to reach atmospheric pressure.',
    ),
    const QuizQuestion(
      id: 'c15',
      question: 'What is the oxidation state of Chromium (Cr) in K2Cr2O7?',
      options: ['+6', '+3', '+7', '+4'],
      correctIndex: 0,
      subtopic: 'Redox Reactions',
      skillType: 'Problem Solving',
      difficulty: 3,
      explanation: '2(+1) + 2x + 7(-2) = 0 => 2x = 12 => x = +6.',
    ),
  ];

  static final List<QuizQuestion> _mathBank = [
    const QuizQuestion(
      id: 'm1',
      question: 'What is the derivative of f(x) = x^3 + 5x with respect to x?',
      options: ['3x^2 + 5', '3x^2', 'x^2 + 5', '3x^3 + 5'],
      correctIndex: 0,
      subtopic: 'Differential Calculus',
      skillType: 'Problem Solving',
      difficulty: 1,
      explanation: 'By the power rule, d/dx(x^3) = 3x^2 and d/dx(5x) = 5.',
    ),
    const QuizQuestion(
      id: 'm2',
      question: 'For a quadratic equation ax^2 + bx + c = 0 to have real and equal roots, the discriminant (b^2 - 4ac) must be:',
      options: ['Equal to 0', 'Strictly greater than 0', 'Strictly less than 0', 'Equal to 1'],
      correctIndex: 0,
      subtopic: 'Quadratic Equations',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'D = 0 gives a single repeated real root x = -b / (2a).',
    ),
    const QuizQuestion(
      id: 'm3',
      question: 'What is the value of sin^2(theta) + cos^2(theta) for any real angle theta?',
      options: ['1', '0', '2', 'tan(theta)'],
      correctIndex: 0,
      subtopic: 'Trigonometry',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'This is the fundamental Pythagorean trigonometric identity.',
    ),
    const QuizQuestion(
      id: 'm4',
      question: 'If a square matrix A has determinant det(A) = 0, then matrix A is:',
      options: ['Singular (not invertible)', 'Always invertible', 'An identity matrix', 'Always orthogonal'],
      correctIndex: 0,
      subtopic: 'Matrices & Determinants',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'A matrix inverse requires dividing by det(A); when det(A) = 0, no inverse exists.',
    ),
    const QuizQuestion(
      id: 'm5',
      question: 'What is the value of lim (x -> 0) [sin(x) / x] (with x in radians)?',
      options: ['1', '0', 'Infinity', 'Undefined'],
      correctIndex: 0,
      subtopic: 'Limits & Continuity',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'Standard calculus limit: sin(x)/x approaches 1 as x approaches 0 in radians.',
    ),
    const QuizQuestion(
      id: 'm6',
      question: 'Two fair dice are rolled once. What is the probability that the sum is 7?',
      options: ['1/6', '1/12', '7/36', '1/9'],
      correctIndex: 0,
      subtopic: 'Probability',
      skillType: 'Problem Solving',
      difficulty: 2,
      explanation: '6 outcomes out of 36 sum to 7: (1,6), (2,5), (3,4), (4,3), (5,2), (6,1) => 6/36 = 1/6.',
    ),
    const QuizQuestion(
      id: 'm7',
      question: 'If two non-zero vectors A and B are perpendicular, their dot product A . B equals:',
      options: ['0', '1', '|A|*|B|', '-1'],
      correctIndex: 0,
      subtopic: 'Vectors',
      skillType: 'Conceptual',
      difficulty: 1,
      explanation: 'A . B = |A||B|cos(90°) = 0.',
    ),
    const QuizQuestion(
      id: 'm8',
      question: 'Evaluate the definite integral of 2x from x = 0 to x = 3:',
      options: ['9', '6', '18', '3'],
      correctIndex: 0,
      subtopic: 'Integral Calculus',
      skillType: 'Problem Solving',
      difficulty: 2,
      explanation: 'Antiderivative of 2x is x^2; evaluated from 0 to 3 gives 3^2 - 0^2 = 9.',
    ),
    const QuizQuestion(
      id: 'm9',
      question: 'A function f(x) has a local minimum at critical point x = c if f\'(c) = 0 and:',
      options: ['f\'\'(c) > 0', 'f\'\'(c) < 0', 'f(c) = 0', 'f\'(x) is always negative'],
      correctIndex: 0,
      subtopic: 'Differential Calculus',
      skillType: 'Application',
      difficulty: 2,
      explanation: 'Positive second derivative means concave upward, indicating a local minimum.',
    ),
    const QuizQuestion(
      id: 'm10',
      question: 'What is the sum of the first 10 positive integers (1 + 2 + ... + 10)?',
      options: ['55', '45', '50', '60'],
      correctIndex: 0,
      subtopic: 'Sequences & Series',
      skillType: 'Problem Solving',
      difficulty: 1,
      explanation: 'Using n(n+1)/2 = 10 * 11 / 2 = 55.',
    ),
    const QuizQuestion(
      id: 'm11',
      question: 'If log_10(x) = 2, what is the value of x?',
      options: ['100', '20', '10', '1000'],
      correctIndex: 0,
      subtopic: 'Logarithms & Functions',
      skillType: 'Problem Solving',
      difficulty: 1,
      explanation: 'log_10(x) = 2 translates to x = 10^2 = 100.',
    ),
    const QuizQuestion(
      id: 'm12',
      question: 'Two lines with slopes m1 and m2 (non-vertical) are perpendicular if and only if:',
      options: ['m1 * m2 = -1', 'm1 = m2', 'm1 + m2 = 0', 'm1 * m2 = 1'],
      correctIndex: 0,
      subtopic: 'Coordinate Geometry',
      skillType: 'Recall',
      difficulty: 2,
      explanation: 'Perpendicular lines have negative reciprocal slopes: m1 * m2 = -1.',
    ),
    const QuizQuestion(
      id: 'm13',
      question: 'If events A and B are independent, then P(A and B) equals:',
      options: ['P(A) * P(B)', 'P(A) + P(B)', '0', 'P(A) - P(B)'],
      correctIndex: 0,
      subtopic: 'Probability',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'Independence means one event does not alter the probability of the other: P(A ∩ B) = P(A)P(B).',
    ),
    const QuizQuestion(
      id: 'm14',
      question: 'How many ways can 4 distinct books be arranged on a shelf?',
      options: ['24', '16', '12', '8'],
      correctIndex: 0,
      subtopic: 'Permutations & Combinations',
      skillType: 'Problem Solving',
      difficulty: 2,
      explanation: '4! = 4 * 3 * 2 * 1 = 24 arrangements.',
    ),
    const QuizQuestion(
      id: 'm15',
      question: 'If f(x) is continuous on [a, b] and differentiable on (a, b), the Mean Value Theorem guarantees some c in (a, b) where:',
      options: [
        'f\'(c) = [f(b) - f(a)] / (b - a)',
        'f\'(c) = 0 always',
        'f(c) = 0 always',
        'f\'\'(c) = f(b) - f(a)',
      ],
      correctIndex: 0,
      subtopic: 'Differential Calculus',
      skillType: 'Conceptual',
      difficulty: 3,
      explanation: 'MVT states instantaneous rate of change equals average rate of change at least once in (a, b).',
    ),
  ];

  static final List<QuizQuestion> _biologyBank = [
    const QuizQuestion(
      id: 'b1',
      question: 'Which organelle is the primary site of ATP generation via oxidative phosphorylation?',
      options: ['Mitochondrion', 'Golgi apparatus', 'Lysosome', 'Ribosome'],
      correctIndex: 0,
      subtopic: 'Cell Biology',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'Mitochondria house the electron transport chain and ATP synthase on their inner membrane.',
    ),
    const QuizQuestion(
      id: 'b2',
      question: 'During DNA replication, which enzyme synthesizes the new complementary DNA strand?',
      options: ['DNA polymerase', 'RNA helicase', 'Amylase', 'Pepsin'],
      correctIndex: 0,
      subtopic: 'Molecular Genetics',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'DNA polymerase adds complementary deoxyribonucleotides in the 5\' to 3\' direction.',
    ),
    const QuizQuestion(
      id: 'b3',
      question: 'In a monohybrid cross between two heterozygotes (Tt x Tt), what is the expected phenotypic ratio?',
      options: ['3 : 1', '1 : 2 : 1', '9 : 3 : 3 : 1', '1 : 1'],
      correctIndex: 0,
      subtopic: 'Mendelian Genetics',
      skillType: 'Problem Solving',
      difficulty: 2,
      explanation: 'Genotypes are 1 TT : 2 Tt : 1 tt, yielding 3 dominant : 1 recessive phenotype.',
    ),
    const QuizQuestion(
      id: 'b4',
      question: 'Where do the light-independent reactions (Calvin Cycle) of photosynthesis occur?',
      options: ['Stroma of the chloroplast', 'Thylakoid lumen', 'Mitochondrial matrix', 'Nucleolus'],
      correctIndex: 0,
      subtopic: 'Plant Physiology',
      skillType: 'Recall',
      difficulty: 2,
      explanation: 'Light reactions occur on thylakoid membranes; the Calvin cycle fixes CO2 in the stroma.',
    ),
    const QuizQuestion(
      id: 'b5',
      question: 'How do enzymes speed up biochemical reactions?',
      options: [
        'By lowering the activation energy barrier',
        'By changing the overall Delta G of the reaction',
        'By being permanently consumed during catalysis',
        'By raising cellular temperature dramatically',
      ],
      correctIndex: 0,
      subtopic: 'Biomolecules & Enzymes',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'Enzymes stabilize the transition state to lower activation energy without altering thermodynamics.',
    ),
    const QuizQuestion(
      id: 'b6',
      question: 'Which blood vessel carries oxygenated blood from the lungs back to the left atrium?',
      options: ['Pulmonary vein', 'Pulmonary artery', 'Superior vena cava', 'Aorta'],
      correctIndex: 0,
      subtopic: 'Human Physiology',
      skillType: 'Recall',
      difficulty: 2,
      explanation: 'Pulmonary veins are the exception among veins—they transport oxygen-rich blood to the heart.',
    ),
    const QuizQuestion(
      id: 'b7',
      question: 'Crossing over between homologous chromosomes occurs during which stage of meiosis?',
      options: ['Prophase I', 'Metaphase II', 'Anaphase I', 'Telophase II'],
      correctIndex: 0,
      subtopic: 'Cell Division',
      skillType: 'Recall',
      difficulty: 2,
      explanation: 'Genetic recombination occurs during pachytene of Prophase I.',
    ),
    const QuizQuestion(
      id: 'b8',
      question: 'Which hormone lowers blood glucose levels by promoting cellular uptake of glucose?',
      options: ['Insulin', 'Glucagon', 'Adrenaline', 'Cortisol'],
      correctIndex: 0,
      subtopic: 'Endocrine System',
      skillType: 'Application',
      difficulty: 1,
      explanation: 'Beta cells of the pancreas secrete insulin to decrease blood sugar.',
    ),
    const QuizQuestion(
      id: 'b9',
      question: 'In an energy pyramid of an ecosystem, roughly what percentage of energy transfers to the next trophic level?',
      options: ['About 10%', 'About 50%', 'About 90%', '100%'],
      correctIndex: 0,
      subtopic: 'Ecology',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'Lindeman\'s 10% law: ~90% is lost mostly as metabolic heat at each trophic transfer.',
    ),
    const QuizQuestion(
      id: 'b10',
      question: 'What happens to an animal cell placed in a strongly hypertonic salt solution?',
      options: [
        'Water moves out by osmosis and the cell shrinks',
        'Water rushes in and the cell bursts',
        'No net movement of water occurs',
        'The cell immediately divides by mitosis',
      ],
      correctIndex: 0,
      subtopic: 'Cell Biology',
      skillType: 'Application',
      difficulty: 2,
      explanation: 'Water diffuses down its water potential gradient toward the higher solute concentration outside.',
    ),
    const QuizQuestion(
      id: 'b11',
      question: 'Which type of RNA carries amino acids to the ribosome during translation?',
      options: ['tRNA', 'mRNA', 'rRNA', 'snRNA'],
      correctIndex: 0,
      subtopic: 'Molecular Genetics',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'Transfer RNA (tRNA) matches its anticodon to mRNA codons while delivering the corresponding amino acid.',
    ),
    const QuizQuestion(
      id: 'b12',
      question: 'Which part of the human brain primarily coordinates balance and fine muscular movements?',
      options: ['Cerebellum', 'Medulla oblongata', 'Hypothalamus', 'Thalamus'],
      correctIndex: 0,
      subtopic: 'Nervous System',
      skillType: 'Recall',
      difficulty: 2,
      explanation: 'The cerebellum integrates sensory feedback for posture, balance, and precision motor control.',
    ),
    const QuizQuestion(
      id: 'b13',
      question: 'Natural selection acts directly on an organism\'s:',
      options: ['Phenotype', 'Introns only', 'Individual silent mutations', 'Atomic composition'],
      correctIndex: 0,
      subtopic: 'Evolution',
      skillType: 'Conceptual',
      difficulty: 3,
      explanation: 'Environmental pressures select expressed traits (phenotype), which shifts underlying allele frequencies.',
    ),
    const QuizQuestion(
      id: 'b14',
      question: 'Which cells produce antibodies during the adaptive humoral immune response?',
      options: ['B lymphocytes (plasma cells)', 'Red blood cells', 'Platelets', 'Neurons'],
      correctIndex: 0,
      subtopic: 'Immunology',
      skillType: 'Recall',
      difficulty: 2,
      explanation: 'Activated B cells differentiate into plasma cells that secrete specific immunoglobulins.',
    ),
    const QuizQuestion(
      id: 'b15',
      question: 'In the kidney nephron, where does ultrafiltration of blood plasma take place?',
      options: ['Glomerulus / Bowman\'s capsule', 'Collecting duct', 'Loop of Henle', 'Ureter'],
      correctIndex: 0,
      subtopic: 'Human Physiology',
      skillType: 'Application',
      difficulty: 2,
      explanation: 'High glomerular capillary pressure forces water and small solutes into Bowman\'s capsule.',
    ),
  ];

  static final List<QuizQuestion> _csBank = [
    const QuizQuestion(
      id: 'cs1',
      question: 'What is the worst-case time complexity of Binary Search on a sorted array of n elements?',
      options: ['O(log n)', 'O(n)', 'O(1)', 'O(n log n)'],
      correctIndex: 0,
      subtopic: 'Algorithms & Complexity',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'Binary search halves the remaining search space on every comparison, taking at most log2(n) steps.',
    ),
    const QuizQuestion(
      id: 'cs2',
      question: 'Which data structure strictly follows Last-In, First-Out (LIFO) ordering?',
      options: ['Stack', 'Queue', 'Hash Map', 'Binary Heap'],
      correctIndex: 0,
      subtopic: 'Data Structures',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'Stacks push and pop from the same top end (LIFO); queues are FIFO.',
    ),
    const QuizQuestion(
      id: 'cs3',
      question: 'What is the average-case lookup time complexity of a well-designed Hash Table?',
      options: ['O(1)', 'O(log n)', 'O(n)', 'O(n^2)'],
      correctIndex: 0,
      subtopic: 'Data Structures',
      skillType: 'Conceptual',
      difficulty: 1,
      explanation: 'Direct bucket indexing via a good hash function yields constant-time average lookup.',
    ),
    const QuizQuestion(
      id: 'cs4',
      question: 'Which traversal of a Binary Search Tree (BST) outputs all keys in sorted ascending order?',
      options: ['In-order traversal', 'Pre-order traversal', 'Post-order traversal', 'Level-order traversal'],
      correctIndex: 0,
      subtopic: 'Trees & Graphs',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'Visiting Left -> Root -> Right respects BST ordering and outputs sorted elements.',
    ),
    const QuizQuestion(
      id: 'cs5',
      question: 'Which SQL clause filters grouped rows AFTER aggregation (such as COUNT or SUM)?',
      options: ['HAVING', 'WHERE', 'ORDER BY', 'DISTINCT'],
      correctIndex: 0,
      subtopic: 'Databases & SQL',
      skillType: 'Application',
      difficulty: 2,
      explanation: 'WHERE filters individual rows before GROUP BY; HAVING filters aggregated groups.',
    ),
    const QuizQuestion(
      id: 'cs6',
      question: 'In Object-Oriented Programming, polymorphism allows:',
      options: [
        'A single interface or base reference to invoke different subclass implementations',
        'A class to store only primitive integers',
        'Eliminating all constructors from code',
        'Running code without memory allocation',
      ],
      correctIndex: 0,
      subtopic: 'OOP Concepts',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'Polymorphism enables dynamic method dispatch across derived classes sharing an interface.',
    ),
    const QuizQuestion(
      id: 'cs7',
      question: 'Which graph traversal algorithm guarantees the shortest path in an UNWEIGHTED graph?',
      options: ['Breadth-First Search (BFS)', 'Depth-First Search (DFS)', 'Kruskal\'s Algorithm', 'Bubble Sort'],
      correctIndex: 0,
      subtopic: 'Trees & Graphs',
      skillType: 'Application',
      difficulty: 2,
      explanation: 'BFS explores vertices level by level (minimum edge count first).',
    ),
    const QuizQuestion(
      id: 'cs8',
      question: 'What condition is required for Deadlock to occur in an Operating System?',
      options: [
        'Mutual exclusion, Hold & Wait, No Preemption, and Circular Wait simultaneously',
        'Only high CPU usage',
        'Having more than one thread in memory',
        'Using virtual memory paging',
      ],
      correctIndex: 0,
      subtopic: 'Operating Systems',
      skillType: 'Conceptual',
      difficulty: 3,
      explanation: 'All four Coffman conditions must hold simultaneously for a deadlock to occur.',
    ),
    const QuizQuestion(
      id: 'cs9',
      question: 'Which sorting algorithm guarantees O(n log n) worst-case time complexity?',
      options: ['Merge Sort', 'Quick Sort (basic pivot)', 'Insertion Sort', 'Selection Sort'],
      correctIndex: 0,
      subtopic: 'Algorithms & Complexity',
      skillType: 'Recall',
      difficulty: 2,
      explanation: 'Merge Sort always splits evenly and merges in linear time, guaranteeing O(n log n) even in worst case.',
    ),
    const QuizQuestion(
      id: 'cs10',
      question: 'Which HTTP status code indicates that a resource was NOT found on the server?',
      options: ['404', '200', '201', '500'],
      correctIndex: 0,
      subtopic: 'Networking & Web',
      skillType: 'Recall',
      difficulty: 1,
      explanation: '404 = Not Found, 200 = OK, 201 = Created, 500 = Internal Server Error.',
    ),
    const QuizQuestion(
      id: 'cs11',
      question: 'In Dynamic Programming, what two properties must a problem satisfy?',
      options: [
        'Optimal substructure and overlapping subproblems',
        'Sorted input and prime array length',
        'Only greedy local choices',
        'Zero recursion depth',
      ],
      correctIndex: 0,
      subtopic: 'Dynamic Programming',
      skillType: 'Conceptual',
      difficulty: 3,
      explanation: 'DP avoids recomputing overlapping subproblems by caching results built from optimal substructures.',
    ),
    const QuizQuestion(
      id: 'cs12',
      question: 'What is the main advantage of a Linked List over a fixed-size Array?',
      options: [
        'O(1) insertion/deletion when given the node reference without shifting elements',
        'O(1) random index access',
        'Better CPU cache locality',
        'Lower memory overhead per element',
      ],
      correctIndex: 0,
      subtopic: 'Data Structures',
      skillType: 'Application',
      difficulty: 2,
      explanation: 'Linked lists update pointers directly instead of shifting contiguous memory blocks.',
    ),
    const QuizQuestion(
      id: 'cs13',
      question: 'In database transactions, what does the "A" in ACID stand for?',
      options: ['Atomicity', 'Asynchronous', 'Allocation', 'Authentication'],
      correctIndex: 0,
      subtopic: 'Databases & SQL',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'Atomicity ensures a transaction executes completely or rolls back completely—never halfway.',
    ),
    const QuizQuestion(
      id: 'cs14',
      question: 'In Flutter, which widget rebuilds its UI when mutable internal state changes via setState()?',
      options: ['StatefulWidget', 'StatelessWidget', 'SizedBox', 'Spacer'],
      correctIndex: 0,
      subtopic: 'App Architecture',
      skillType: 'Application',
      difficulty: 1,
      explanation: 'StatefulWidget pairs with a persistent State object that triggers rebuilds via setState().',
    ),
    const QuizQuestion(
      id: 'cs15',
      question: 'Why does TCP provide reliable delivery while UDP does not?',
      options: [
        'TCP uses handshakes, sequence numbers, acknowledgments, and retransmission',
        'TCP compresses all packets to 1 byte',
        'UDP cannot send packets over Wi-Fi',
        'TCP bypasses the IP layer entirely',
      ],
      correctIndex: 0,
      subtopic: 'Networking & Web',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'TCP tracks ordered delivery and retransmits lost packets; UDP prioritizes minimal latency.',
    ),
  ];

  static final List<QuizQuestion> _humanitiesBank = [
    const QuizQuestion(
      id: 'h1',
      question: 'What is the primary distinction between a Primary Source and a Secondary Source in historical analysis?',
      options: [
        'A primary source is created during the period studied; a secondary source analyzes it later',
        'Primary sources are always modern textbooks',
        'Secondary sources are never written by historians',
        'Primary sources cannot contain bias',
      ],
      correctIndex: 0,
      subtopic: 'Historical Methodology',
      skillType: 'Conceptual',
      difficulty: 1,
      explanation: 'Primary sources are contemporaneous accounts/artifacts; secondary sources interpret primary evidence.',
    ),
    const QuizQuestion(
      id: 'h2',
      question: 'In a democratic system, the principle of "Separation of Powers" divides government authority among:',
      options: [
        'Legislature, Executive, and Judiciary',
        'Central bank, Military, and Media',
        'Only State and Local councils',
        'Political parties and private corporations',
      ],
      correctIndex: 0,
      subtopic: 'Polity & Governance',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'Dividing law-making, execution, and judicial review prevents concentration of power.',
    ),
    const QuizQuestion(
      id: 'h3',
      question: 'In economics, if demand for a good rises sharply while supply stays fixed in the short run, equilibrium price will:',
      options: ['Increase', 'Decrease', 'Stay fixed', 'Drop to zero'],
      correctIndex: 0,
      subtopic: 'Microeconomics',
      skillType: 'Application',
      difficulty: 1,
      explanation: 'A rightward shift in demand against fixed supply creates excess demand, driving price upward.',
    ),
    const QuizQuestion(
      id: 'h4',
      question: 'What does Gross Domestic Product (GDP) measure?',
      options: [
        'Total monetary value of all final goods and services produced within a country\'s borders in a period',
        'Only government tax revenue collected in a year',
        'Total foreign aid received by a nation',
        'The average savings account balance of households',
      ],
      correctIndex: 0,
      subtopic: 'Macroeconomics',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'GDP counts final domestic output to avoid double-counting intermediate goods.',
    ),
    const QuizQuestion(
      id: 'h5',
      question: 'Which geographical factor most directly determines a region\'s average solar insolation and climate zone?',
      options: ['Latitude', 'Longitude', 'Time zone boundary', 'Political borders'],
      correctIndex: 0,
      subtopic: 'Physical Geography',
      skillType: 'Conceptual',
      difficulty: 1,
      explanation: 'Latitude controls the angle of incoming sunlight and seasonal day length.',
    ),
    const QuizQuestion(
      id: 'h6',
      question: 'What is "Inflation" in macroeconomics?',
      options: [
        'A sustained rise in the general price level reducing purchasing power of money',
        'A single store raising the price of one product for a weekend',
        'An increase in exports over imports',
        'A drop in unemployment to zero',
      ],
      correctIndex: 0,
      subtopic: 'Macroeconomics',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'Inflation reflects economy-wide upward price pressure across a broad basket of goods.',
    ),
    const QuizQuestion(
      id: 'h7',
      question: 'Why is "Judicial Review" considered a cornerstone of constitutional democracy?',
      options: [
        'It empowers courts to strike down laws or executive actions that violate the Constitution',
        'It allows judges to campaign in elections',
        'It replaces Parliament in drafting annual budgets',
        'It removes all fundamental rights during peacetime',
      ],
      correctIndex: 0,
      subtopic: 'Polity & Governance',
      skillType: 'Application',
      difficulty: 2,
      explanation: 'Judicial review safeguards constitutional supremacy and fundamental citizen rights.',
    ),
    const QuizQuestion(
      id: 'h8',
      question: 'In geography, monsoon winds reverse direction seasonally primarily because of:',
      options: [
        'Differential heating and cooling of landmass and adjacent oceans',
        'Tidal pull of the Moon alone',
        'Earthquake activity along coastlines',
        'Changes in Earth\'s rotational speed',
      ],
      correctIndex: 0,
      subtopic: 'Physical Geography',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'Land heats and cools faster than sea, creating seasonal low/high pressure gradients that drive wind reversal.',
    ),
    const QuizQuestion(
      id: 'h9',
      question: 'In history, what distinguishes a "Revolution" from a routine political reform?',
      options: [
        'A fundamental transformation of political, social, or economic structures',
        'Passing a minor tax amendment',
        'Holding a scheduled municipal election',
        'Signing a bilateral trade treaty',
      ],
      correctIndex: 0,
      subtopic: 'Modern History',
      skillType: 'Conceptual',
      difficulty: 2,
      explanation: 'Revolutions overturn foundational institutions or power structures rather than making incremental tweaks.',
    ),
    const QuizQuestion(
      id: 'h10',
      question: 'What is "Opportunity Cost" in economic decision-making?',
      options: [
        'The value of the next best alternative foregone when making a choice',
        'The total money printed by a central bank',
        'Only the out-of-pocket cash expense on a receipt',
        'Fixed overhead cost that cannot be recovered',
      ],
      correctIndex: 0,
      subtopic: 'Microeconomics',
      skillType: 'Application',
      difficulty: 2,
      explanation: 'Every scarce resource allocation sacrifices the value of the best unchosen alternative.',
    ),
    const QuizQuestion(
      id: 'h11',
      question: 'Which tool is used by a Central Bank to curb high inflation?',
      options: [
        'Raising policy interest rates to cool borrowing and spending',
        'Printing unlimited currency notes',
        'Cutting interest rates to zero immediately',
        'Eliminating bank reserve requirements',
      ],
      correctIndex: 0,
      subtopic: 'Macroeconomics',
      skillType: 'Application',
      difficulty: 3,
      explanation: 'Higher interest rates reduce credit growth and aggregate demand, easing inflationary pressure.',
    ),
    const QuizQuestion(
      id: 'h12',
      question: 'In a Federal system of government, sovereignty and powers are:',
      options: [
        'Constitutionally divided between a national government and regional/state governments',
        'Held exclusively by a single monarch',
        'Controlled only by city mayors',
        'Undefined and altered daily without law',
      ],
      correctIndex: 0,
      subtopic: 'Polity & Governance',
      skillType: 'Recall',
      difficulty: 2,
      explanation: 'Federalism establishes dual levels of government with constitutionally demarcated jurisdictions.',
    ),
    const QuizQuestion(
      id: 'h13',
      question: 'Which plate tectonic boundary is most closely associated with forming high fold mountain ranges like the Himalayas?',
      options: [
        'Convergent continental-continental boundary',
        'Divergent mid-ocean ridge',
        'Transform fault boundary',
        'Passive coastal plain',
      ],
      correctIndex: 0,
      subtopic: 'Physical Geography',
      skillType: 'Recall',
      difficulty: 2,
      explanation: 'Colliding continental plates crumple and uplift crust into massive fold mountains.',
    ),
    const QuizQuestion(
      id: 'h14',
      question: 'When evaluating historical causation, what is the error of confusing correlation with causation?',
      options: [
        'Assuming Event A caused Event B merely because A happened before B',
        'Cross-checking two independent archives',
        'Analyzing economic and social factors together',
        'Citing dates accurately in chronological order',
      ],
      correctIndex: 0,
      subtopic: 'Historical Methodology',
      skillType: 'Problem Solving',
      difficulty: 3,
      explanation: 'Chronological sequence alone does not prove causal mechanism without supporting evidence.',
    ),
    const QuizQuestion(
      id: 'h15',
      question: 'What does a "Fiscal Deficit" indicate about a government\'s annual budget?',
      options: [
        'Total government expenditure exceeds total non-borrowing receipts',
        'Exports exceed imports',
        'Tax collections exceed total spending',
        'Inflation has fallen below zero',
      ],
      correctIndex: 0,
      subtopic: 'Macroeconomics',
      skillType: 'Recall',
      difficulty: 2,
      explanation: 'Fiscal deficit represents the government\'s total borrowing requirement for the fiscal year.',
    ),
  ];
}
