import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/keyless_web_engine.dart';

class QuizQuestion {
  final String id;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String subtopic;
  final String skillType;
  final int difficulty;
  final String explanation;
  final List<String> keywords;

  const QuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.subtopic,
    required this.skillType,
    required this.difficulty,
    required this.explanation,
    this.keywords = const [],
  });

  QuizQuestion shuffled(Random rng) {
    if (options.length < 2) return this;
    final List<int> indices = List<int>.generate(options.length, (i) => i);
    indices.shuffle(rng);
    final List<String> newOptions = indices.map((i) => options[i]).toList();
    final int newCorrect = indices.indexOf(correctIndex);
    return QuizQuestion(
      id: id,
      question: question,
      options: newOptions,
      correctIndex: newCorrect < 0 ? 0 : newCorrect,
      subtopic: subtopic,
      skillType: skillType,
      difficulty: difficulty,
      explanation: explanation,
      keywords: keywords,
    );
  }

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
    final int idx = (json['correctIndex'] is num)
        ? (json['correctIndex'] as num).toInt().clamp(0, rawOptions.length - 1)
        : 0;
    final int diff = (json['difficulty'] is num)
        ? (json['difficulty'] as num).toInt().clamp(1, 3)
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
      selectedIndex: (json['selectedIndex'] as num?)?.toInt(),
      timeSpentSeconds: (json['timeSpentSeconds'] as num?)?.toInt() ?? 0,
    );
  }
}

class WeakAreaInsight {
  final String areaName;
  final String category;
  final int correctCount;
  final int totalCount;
  final double accuracyPercent;
  final String severity;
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
      correctCount: (json['correctCount'] as num?)?.toInt() ?? 0,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 1,
      accuracyPercent: ((json['accuracyPercent'] as num?) ?? 0).toDouble(),
      severity: (json['severity'] ?? 'Moderate').toString(),
      advice: (json['advice'] ?? '').toString(),
    );
  }
}

class MistakeItem {
  final String id;
  final String subject;
  final String chapter;
  final QuizQuestion question;
  final int? lastWrongOptionIndex;
  final int missCount;
  final int streakCorrect;
  final bool isMastered;
  final int lastSeenMillis;

  const MistakeItem({
    required this.id,
    required this.subject,
    required this.chapter,
    required this.question,
    required this.lastWrongOptionIndex,
    required this.missCount,
    required this.streakCorrect,
    required this.isMastered,
    required this.lastSeenMillis,
  });

  MistakeItem copyWith({
    int? lastWrongOptionIndex,
    int? missCount,
    int? streakCorrect,
    bool? isMastered,
    int? lastSeenMillis,
  }) {
    return MistakeItem(
      id: id,
      subject: subject,
      chapter: chapter,
      question: question,
      lastWrongOptionIndex: lastWrongOptionIndex ?? this.lastWrongOptionIndex,
      missCount: missCount ?? this.missCount,
      streakCorrect: streakCorrect ?? this.streakCorrect,
      isMastered: isMastered ?? this.isMastered,
      lastSeenMillis: lastSeenMillis ?? this.lastSeenMillis,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subject': subject,
        'chapter': chapter,
        'question': question.toJson(),
        'lastWrongOptionIndex': lastWrongOptionIndex,
        'missCount': missCount,
        'streakCorrect': streakCorrect,
        'isMastered': isMastered,
        'lastSeenMillis': lastSeenMillis,
      };

  factory MistakeItem.fromJson(Map<String, dynamic> json) {
    return MistakeItem(
      id: (json['id'] ?? '').toString(),
      subject: (json['subject'] ?? 'General Studies').toString(),
      chapter: (json['chapter'] ?? 'Topic').toString(),
      question: QuizQuestion.fromJson(
        Map<String, dynamic>.from(json['question'] as Map),
      ),
      lastWrongOptionIndex: (json['lastWrongOptionIndex'] as num?)?.toInt(),
      missCount: (json['missCount'] as num?)?.toInt() ?? 1,
      streakCorrect: (json['streakCorrect'] as num?)?.toInt() ?? 0,
      isMastered: json['isMastered'] == true,
      lastSeenMillis: (json['lastSeenMillis'] as num?)?.toInt() ?? 0,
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
      studiedMinutes: (json['studiedMinutes'] as num?)?.toInt() ?? 25,
      totalQuestions: (json['totalQuestions'] as num?)?.toInt() ?? 10,
      correctCount: (json['correctCount'] as num?)?.toInt() ?? 0,
      wrongCount: (json['wrongCount'] as num?)?.toInt() ?? 0,
      skippedCount: (json['skippedCount'] as num?)?.toInt() ?? 0,
      accuracyPercent: ((json['accuracyPercent'] as num?) ?? 0).toDouble(),
      ratingOutOf10: ((json['ratingOutOf10'] as num?) ?? 1.0).toDouble(),
      masteryLabel: (json['masteryLabel'] ?? 'Developing').toString(),
      avgSecondsPerQuestion:
          ((json['avgSecondsPerQuestion'] as num?) ?? 0).toDouble(),
      usedAiEngine: (json['usedAiEngine'] as bool?) ?? false,
      attempts: (json['attempts'] as List<dynamic>? ?? [])
          .map((e) =>
              QuestionAttempt.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      weakAreas: (json['weakAreas'] as List<dynamic>? ?? [])
          .map((e) =>
              WeakAreaInsight.fromJson(Map<String, dynamic>.from(e as Map)))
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
  final String engineLabel;
  final String? noticeMessage;

  const GeneratedQuizResult({
    required this.questions,
    required this.usedAiEngine,
    required this.engineLabel,
    this.noticeMessage,
  });
}

class ApiKeyTestResult {
  final bool ok;
  final String message;

  const ApiKeyTestResult({required this.ok, required this.message});
}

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

      if (a.timeSpentSeconds > 45) slowQuestionCount++;

      bySubtopic.putIfAbsent(a.question.subtopic, () => []).add(a);
      bySkill.putIfAbsent(a.question.skillType, () => []).add(a);
    }

    final double accuracyRatio = correct / total;
    final double weightedRatio = maxWeight > 0 ? (earnedWeight / maxWeight) : 0;
    final double avgSec = totalSeconds / total;

    double paceFactor = 1.0;
    if (avgSec > 60) {
      paceFactor = 0.72;
    } else if (avgSec > 40) {
      paceFactor = 0.85;
    } else if (avgSec < 4 && accuracyRatio < 0.7) {
      paceFactor = 0.65;
    }

    final double composite = (accuracyRatio * 0.68) +
        (weightedRatio * 0.22) +
        (paceFactor * accuracyRatio * 0.10);
    final double rawRating = 1.0 + (composite.clamp(0.0, 1.0) * 9.0);
    final double ratingOutOf10 = double.parse(
      rawRating.clamp(1.0, 10.0).toStringAsFixed(1),
    );

    final List<WeakAreaInsight> weakAreas = [];
    final List<String> strongAreas = [];

    bySubtopic.forEach((String subtopic, List<QuestionAttempt> list) {
      final int subCorrect = list.where((e) => e.isCorrect).length;
      final double subAcc = (subCorrect / list.length) * 100.0;
      if (subAcc < 70.0) {
        final String severity = subAcc < 40.0
            ? 'Critical'
            : (subAcc < 60.0 ? 'Moderate' : 'Watch');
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

    for (final WeakAreaInsight ws
        in weakAreas.where((w) => w.category == 'Skill').take(2)) {
      improvementSteps.add('${ws.areaName} Gap: ${ws.advice}');
    }

    if (rushedWrongCount >= 2) {
      improvementSteps.add(
        'Slow Down on Question Stems: You answered $rushedWrongCount wrong questions in under 6 seconds—watch for keywords like "NOT" or unit conversions.',
      );
    }
    if (slowQuestionCount >= 3) {
      improvementSteps.add(
        'Build Recall Speed: $slowQuestionCount questions took over 45 seconds. Create a 1-page formula/concept sheet for "$chapter" and drill it tomorrow.',
      );
    }
    if (skipped > 0) {
      improvementSteps.add(
        'Eliminate Unattempted Gaps: You skipped $skipped question(s). Read their explanations below and add them to your next revision block.',
      );
    }

    if (improvementSteps.isEmpty) {
      improvementSteps.add(
        'Excellent mastery of "$chapter"! Lock it into long-term memory with a quick 10-minute review in 3 days.',
      );
    } else {
      final int recMinutes =
          ratingOutOf10 < 5.0 ? 35 : (ratingOutOf10 < 7.5 ? 20 : 12);
      improvementSteps.add(
        'Recommended Next Step: Spend ~$recMinutes minutes revising the highlighted wrong answers below, then retake a fresh test to push "$chapter" above 8.5/10.',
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
      masteryLabel: _masteryLabelFor(ratingOutOf10),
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

class AssessmentStore extends ChangeNotifier {
  AssessmentStore._();
  static final AssessmentStore instance = AssessmentStore._();

  static const String _reportsKey = 'studyprep_assessments_v1';
  static const String _mistakesKey = 'studyprep_mistake_notebook_v1';
  static const String _apiKeyPref = 'studyprep_gemini_api_key';

  bool _loaded = false;
  List<AssessmentReport> _reports = [];
  List<MistakeItem> _mistakes = [];
  String _geminiApiKey = '';

  List<AssessmentReport> get reports => List.unmodifiable(_reports);
  List<MistakeItem> get allMistakes => List.unmodifiable(_mistakes);
  List<MistakeItem> get activeMistakes =>
      _mistakes.where((m) => !m.isMastered).toList();
  int get activeMistakeCount =>
      _mistakes.where((m) => !m.isMastered).length;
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

  String _mistakeKeyForQuestion(QuizQuestion q) {
    final String normalized =
        q.question.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return 'msk_${normalized.hashCode}';
  }

  Future<void> ensureLoaded({bool forceReload = false}) async {
    if (_loaded && !forceReload) return;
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
    } else {
      _reports = [];
    }

    final String? rawMistakes = prefs.getString(_mistakesKey);
    if (rawMistakes != null && rawMistakes.isNotEmpty) {
      try {
        final List<dynamic> decodedM = jsonDecode(rawMistakes) as List<dynamic>;
        _mistakes = decodedM
            .map((e) =>
                MistakeItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        _mistakes = [];
      }
    } else {
      _mistakes = [];
      if (_reports.isNotEmpty) {
        for (final AssessmentReport rep in _reports.reversed) {
          _ingestMistakesFromReport(rep);
        }
        await _saveMistakes();
      }
    }

    _loaded = true;
    notifyListeners();
  }

  void _ingestMistakesFromReport(AssessmentReport report) {
    final int now = report.completedAt.millisecondsSinceEpoch;
    for (final QuestionAttempt att in report.attempts) {
      if (att.isCorrect) continue;
      final String key = _mistakeKeyForQuestion(att.question);
      final int existingIdx = _mistakes.indexWhere((m) => m.id == key);
      if (existingIdx != -1) {
        final MistakeItem prev = _mistakes[existingIdx];
        _mistakes[existingIdx] = prev.copyWith(
          lastWrongOptionIndex: att.selectedIndex,
          missCount: prev.missCount + 1,
          streakCorrect: 0,
          isMastered: false,
          lastSeenMillis: now,
        );
      } else {
        _mistakes.insert(
          0,
          MistakeItem(
            id: key,
            subject: report.subject,
            chapter: report.chapter,
            question: att.question,
            lastWrongOptionIndex: att.selectedIndex,
            missCount: 1,
            streakCorrect: 0,
            isMastered: false,
            lastSeenMillis: now,
          ),
        );
      }
    }
    if (_mistakes.length > 250) {
      _mistakes = _mistakes.take(250).toList();
    }
  }

  Future<void> _saveMistakes() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _mistakesKey,
        jsonEncode(_mistakes.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> saveReport(AssessmentReport report) async {
    await ensureLoaded();
    _reports.insert(0, report);
    if (_reports.length > 100) {
      _reports = _reports.take(100).toList();
    }
    _ingestMistakesFromReport(report);

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _reportsKey,
      jsonEncode(_reports.map((r) => r.toJson()).toList()),
    );
    await _saveMistakes();
    notifyListeners();
  }

  Future<void> recordMistakeDrillResults(List<QuestionAttempt> attempts) async {
    await ensureLoaded();
    final int now = DateTime.now().millisecondsSinceEpoch;
    for (final QuestionAttempt att in attempts) {
      final String key = _mistakeKeyForQuestion(att.question);
      final int idx = _mistakes.indexWhere((m) => m.id == key);
      if (idx == -1) continue;
      final MistakeItem prev = _mistakes[idx];
      if (att.isCorrect) {
        final int nextStreak = prev.streakCorrect + 1;
        _mistakes[idx] = prev.copyWith(
          streakCorrect: nextStreak,
          isMastered: nextStreak >= 2,
          lastSeenMillis: now,
        );
      } else {
        _mistakes[idx] = prev.copyWith(
          lastWrongOptionIndex: att.selectedIndex,
          missCount: prev.missCount + 1,
          streakCorrect: 0,
          isMastered: false,
          lastSeenMillis: now,
        );
      }
    }
    await _saveMistakes();
    notifyListeners();
  }

  Future<void> toggleMistakeMastered(String id) async {
    await ensureLoaded();
    _mistakes = _mistakes.map((m) {
      if (m.id != id) return m;
      final bool nextMastered = !m.isMastered;
      return m.copyWith(
        isMastered: nextMastered,
        streakCorrect: nextMastered ? 2 : 0,
      );
    }).toList();
    await _saveMistakes();
    notifyListeners();
  }

  Future<void> deleteMistake(String id) async {
    await ensureLoaded();
    _mistakes.removeWhere((m) => m.id == id);
    await _saveMistakes();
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

/// Zero-API-Key Multi-Layer Quiz Engine:
/// 1) StudyPrep Cloud AI Relay (developer key stored safely on Google Apps Script)
/// 2) Optional Personal Gemini Key (if set)
/// 3) Live Mobile Internet Knowledge Engine (Wikipedia public API — 0 API key needed!)
/// 4) Offline Notes-to-MCQ & Built-in Chapter Bank (when completely offline)
class QuizGeneratorService {
  static const List<String> _preferredGeminiModels = [
    'gemini-3.5-flash-lite',
    'gemini-3.8-flash',
    'gemini-4-hydrogen',
    'gemini-3.6-flash',
  ];

  static Future<ApiKeyTestResult> testGeminiKey(String rawKey) async {
    final String key = rawKey.trim();
    if (key.isEmpty) {
      return const ApiKeyTestResult(
        ok: false,
        message: 'No custom key entered — StudyPrep works automatically without one!',
      );
    }

    String lastError = 'Could not reach Gemini API.';
    for (final String model in _preferredGeminiModels) {
      final HttpClient client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 12);
      try {
        final Uri uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$key',
        );
        final HttpClientRequest req = await client.postUrl(uri);
        req.headers.contentType = ContentType.json;
        req.write(
          jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': 'Reply with OK'}
                ]
              }
            ],
          }),
        );
        final HttpClientResponse res =
            await req.close().timeout(const Duration(seconds: 15));
        final String body = await res.transform(utf8.decoder).join();
        if (res.statusCode == 200) {
          return ApiKeyTestResult(
            ok: true,
            message: 'Connected! Custom Gemini key ready ($model).',
          );
        }
        lastError = _extractApiError(body, res.statusCode);
        if (res.statusCode == 400 || res.statusCode == 403) break;
      } on SocketException {
        lastError = 'No internet connection on this device.';
        break;
      } catch (e) {
        lastError = e.toString().replaceAll('Exception: ', '');
      } finally {
        client.close(force: true);
      }
    }

    return ApiKeyTestResult(ok: false, message: lastError);
  }

  static Future<GeneratedQuizResult> generateQuiz({
    required String subject,
    required String chapter,
    required String subtopicsInput,
    required String studyNotesInput,
    required String examLevel,
    required int questionCount,
    required String difficultyMode,
    required String apiKey,
  }) async {
    final int safeCount = questionCount.clamp(10, 15);
    final String cleanKey = apiKey.trim();
    final Random rng = Random();

    // LAYER 1: Keyless Cloud AI Relay (students need ZERO API key!)
    final List<QuizQuestion> relayQuestions =
        await KeylessWebEngine.generateQuizViaCloudRelay(
      subject: subject,
      chapter: chapter,
      subtopicsInput: subtopicsInput,
      studyNotesInput: studyNotesInput,
      examLevel: examLevel,
      questionCount: safeCount,
      difficultyMode: difficultyMode,
    );
    if (relayQuestions.length >= 10) {
      return GeneratedQuizResult(
        questions:
            relayQuestions.take(safeCount).map((q) => q.shuffled(rng)).toList(),
        usedAiEngine: true,
        engineLabel: 'Cloud AI Quiz (No Key Needed)',
      );
    }

    // LAYER 2: Optional Personal Gemini Key (if manually saved)
    if (cleanKey.isNotEmpty) {
      try {
        final List<QuizQuestion> aiQuestions = await _generateWithGemini(
          apiKey: cleanKey,
          subject: subject,
          chapter: chapter,
          subtopicsInput: subtopicsInput,
          studyNotesInput: studyNotesInput,
          examLevel: examLevel,
          questionCount: safeCount,
          difficultyMode: difficultyMode,
        );
        if (aiQuestions.length >= 10) {
          return GeneratedQuizResult(
            questions:
                aiQuestions.take(safeCount).map((q) => q.shuffled(rng)).toList(),
            usedAiEngine: true,
            engineLabel: 'AI Custom Chapter Test',
          );
        }
      } catch (_) {
        // Fall through seamlessly to Keyless Live Mobile Internet Engine
      }
    }

    // LAYER 3: Direct Live Mobile Internet Knowledge Engine (100% Zero API Key!)
    final List<QuizQuestion> liveWebQuestions =
        await KeylessWebEngine.generateQuizFromLiveInternet(
      subject: subject,
      chapter: chapter,
      subtopicsInput: subtopicsInput,
      targetCount: safeCount,
      rng: rng,
    );

    if (liveWebQuestions.isNotEmpty) {
      final List<QuizQuestion> combined = List<QuizQuestion>.from(liveWebQuestions);
      if (combined.length < safeCount && studyNotesInput.trim().length >= 50) {
        final List<QuizQuestion> noteQs = _OfflineNotesQuizBuilder.fromNotes(
          chapter: chapter,
          subtopicsInput: subtopicsInput,
          notes: studyNotesInput,
          targetCount: safeCount - combined.length,
          rng: rng,
        );
        combined.addAll(noteQs);
      }
      if (combined.length < safeCount) {
        final List<QuizQuestion> extra = _buildOfflineFallback(
          subject: subject,
          chapter: chapter,
          subtopicsInput: subtopicsInput,
          count: safeCount - combined.length,
          rng: rng,
        );
        combined.addAll(extra);
      }
      return GeneratedQuizResult(
        questions: combined.take(safeCount).toList(),
        usedAiEngine: true,
        engineLabel: 'Live Internet Quiz (Key-Free)',
        noticeMessage:
            'Generated ${liveWebQuestions.length} live internet question(s) directly on "$chapter" — zero API key required!',
      );
    }

    // LAYER 4: Offline Notes-to-MCQ / Offline Fallback (when mobile internet is off)
    if (studyNotesInput.trim().length >= 50) {
      final List<QuizQuestion> notesQs = _OfflineNotesQuizBuilder.fromNotes(
        chapter: chapter,
        subtopicsInput: subtopicsInput,
        notes: studyNotesInput,
        targetCount: safeCount,
        rng: rng,
      );
      if (notesQs.length >= 4) {
        final List<QuizQuestion> combined = List<QuizQuestion>.from(notesQs);
        if (combined.length < safeCount) {
          combined.addAll(_buildOfflineFallback(
            subject: subject,
            chapter: chapter,
            subtopicsInput: subtopicsInput,
            count: safeCount - combined.length,
            rng: rng,
          ));
        }
        return GeneratedQuizResult(
          questions: combined.take(safeCount).toList(),
          usedAiEngine: false,
          engineLabel: 'Your Notes Quiz',
          noticeMessage:
              'Built ${notesQs.length} questions directly from your pasted "$chapter" notes!',
        );
      }
    }

    return GeneratedQuizResult(
      questions: _buildOfflineFallback(
        subject: subject,
        chapter: chapter,
        subtopicsInput: subtopicsInput,
        count: safeCount,
        rng: rng,
      ),
      usedAiEngine: false,
      engineLabel: 'Offline Mode',
      noticeMessage:
          'No internet connection detected—using offline practice questions. Turn on mobile data for live chapter tests!',
    );
  }

  static Future<List<QuizQuestion>> _generateWithGemini({
    required String apiKey,
    required String subject,
    required String chapter,
    required String subtopicsInput,
    required String studyNotesInput,
    required String examLevel,
    required int questionCount,
    required String difficultyMode,
  }) async {
    final String subtopicLine = subtopicsInput.trim().isEmpty
        ? 'Spread questions across core concepts, formulas, definitions, and applications strictly inside "$chapter".'
        : 'Focus specifically on these subtopics inside "$chapter": $subtopicsInput.';

    final String notesBlock = studyNotesInput.trim().isEmpty
        ? ''
        : '\nStudent Study Notes:\n"""\n${studyNotesInput.trim().substring(0, min(studyNotesInput.trim().length, 2000))}\n"""\n';

    final String prompt = '''
Create EXACTLY $questionCount multiple-choice questions strictly on "$chapter" in "$subject" ($examLevel, $difficultyMode).
$subtopicLine
$notesBlock
Return ONLY valid JSON:
{"questions":[{"id":"q1","question":"...","options":["A","B","C","D"],"correctIndex":0,"subtopic":"...","skillType":"Conceptual","difficulty":2,"explanation":"..."}]}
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
              'temperature': 0.4,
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
        final List<dynamic> qList = parsed is Map<String, dynamic>
            ? (parsed['questions'] as List<dynamic>? ?? [])
            : (parsed is List<dynamic> ? parsed : []);

        final List<QuizQuestion> built = qList
            .whereType<Map>()
            .map((m) => QuizQuestion.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        if (built.length >= 10) return built;
      } catch (_) {
        continue;
      } finally {
        client.close(force: true);
      }
    }
    return [];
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

  static List<QuizQuestion> _buildOfflineFallback({
    required String subject,
    required String chapter,
    required String subtopicsInput,
    required int count,
    required Random rng,
  }) {
    final String topic =
        chapter.trim().isEmpty ? 'this chapter' : chapter.trim();
    final List<String> subs = subtopicsInput
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    String subAt(int i, String fallback) =>
        subs.isNotEmpty ? subs[i % subs.length] : fallback;

    final List<QuizQuestion> list = [
      QuizQuestion(
        id: 'u1',
        question:
            'In "$topic", what best confirms you truly understand a core concept rather than memorizing words?',
        options: [
          'Applying the principle to an unfamiliar example without notes',
          'Re-reading the highlighted paragraph three times',
          'Copying the textbook heading word for word',
          'Recognizing the term in the table of contents',
        ],
        correctIndex: 0,
        subtopic: subAt(0, 'Core Principles'),
        skillType: 'Conceptual',
        difficulty: 1,
        explanation:
            'Transferring a principle to a new unseen example proves conceptual understanding.',
      ),
      QuizQuestion(
        id: 'u2',
        question:
            'When solving an exam problem on "${subAt(1, topic)}", which first step prevents avoidable mistakes?',
        options: [
          'Identifying given conditions, units, and constraints before solving',
          'Jumping directly to the longest formula you remember',
          'Skipping condition checks to save 5 seconds',
          'Picking the option that looks longest',
        ],
        correctIndex: 0,
        subtopic: subAt(1, 'Problem Framing'),
        skillType: 'Application',
        difficulty: 2,
        explanation:
            'Most exam errors come from misreading constraints or units before applying a rule.',
      ),
      QuizQuestion(
        id: 'u3',
        question:
            'If two concepts in "$topic" seem nearly identical, how do you distinguish them cleanly?',
        options: [
          'Compare their validity conditions and an edge case where one fails',
          'Check which one appeared earlier in the book',
          'Memorize only the shorter definition',
          'Assume both always give identical results',
        ],
        correctIndex: 0,
        subtopic: subAt(2, 'Concept Contrast'),
        skillType: 'Conceptual',
        difficulty: 2,
        explanation:
            'Boundary conditions and counterexamples separate easily confused concepts.',
      ),
      QuizQuestion(
        id: 'u4',
        question:
            'Which revision schedule gives the strongest long-term memory for "$topic"?',
        options: [
          'Spaced active-recall tests at 1 day, 3 days, and 7 days',
          'Passive re-reading of the full chapter every night',
          'Highlighting 80% of the textbook page',
          'Waiting until the night before the exam',
        ],
        correctIndex: 0,
        subtopic: subAt(3, 'Retention Strategy'),
        skillType: 'Recall',
        difficulty: 1,
        explanation:
            'Spaced active recall strengthens memory retrieval pathways.',
      ),
      QuizQuestion(
        id: 'u5',
        question:
            'When a rule in "$topic" produces an unexpected answer, what should you verify FIRST?',
        options: [
          'Whether the underlying assumptions or domain limits of that rule hold',
          'Whether reversing the sign randomly fixes it',
          'Whether ignoring half the given data simplifies it',
          'Whether the textbook has a printing error',
        ],
        correctIndex: 0,
        subtopic: subAt(0, 'Assumptions & Limits'),
        skillType: 'Problem Solving',
        difficulty: 3,
        explanation:
            'Applying a rule outside its valid assumptions is a classic exam trap.',
      ),
      QuizQuestion(
        id: 'u6',
        question:
            'How can you quickly verify a multi-step answer in "$topic" during a timed exam?',
        options: [
          'Plug the result back into the original condition or test a limiting case',
          'Check if the number looks round',
          'Re-read only the final line of scratch work',
          'Assume the first calculation has no sign error',
        ],
        correctIndex: 0,
        subtopic: subAt(1, 'Verification'),
        skillType: 'Problem Solving',
        difficulty: 3,
        explanation:
            'Back-substitution and limiting cases catch sign and logic errors immediately.',
      ),
      QuizQuestion(
        id: 'u7',
        question:
            'Why do multiple-choice questions on "$topic" include tempting wrong options?',
        options: [
          'They match the exact outputs of the most common student misconceptions',
          'They are chosen purely at random',
          'They are always the shortest words',
          'They are meant to be picked when unsure',
        ],
        correctIndex: 0,
        subtopic: subAt(2, 'Exam Traps'),
        skillType: 'Application',
        difficulty: 2,
        explanation:
            'Spotting common misconceptions lets you eliminate distractors fast.',
      ),
      QuizQuestion(
        id: 'u8',
        question:
            'How should you connect "$topic" with earlier chapters in "$subject"?',
        options: [
          'Map prerequisite rules feeding into this chapter and future dependent topics',
          'Treat every chapter as completely isolated facts',
          'Skip prerequisite links to save time',
          'Only connect concepts if they share the same page',
        ],
        correctIndex: 0,
        subtopic: subAt(3, 'Topic Synthesis'),
        skillType: 'Conceptual',
        difficulty: 2,
        explanation:
            'High-weightage exam questions frequently combine ideas across linked chapters.',
      ),
      QuizQuestion(
        id: 'u9',
        question:
            'After missing a question on "$topic", what guarantees you will not miss it again?',
        options: [
          'Logging why you missed it and re-testing a similar question 24 hours later',
          'Glancing at the answer letter and closing the app',
          'Skipping that subtopic completely',
          'Memorizing only the letter A/B/C/D',
        ],
        correctIndex: 0,
        subtopic: subAt(0, 'Error Analysis'),
        skillType: 'Application',
        difficulty: 1,
        explanation:
            'Error notebooks paired with delayed re-testing permanently remove recurring weak spots.',
      ),
      QuizQuestion(
        id: 'u10',
        question:
            'What exposes the "illusion of competence" right after finishing "$topic"?',
        options: [
          'Testing yourself from a blank page without looking at solved examples',
          'Watching a summary video at 2x speed',
          'Reading solved examples while nodding along',
          'Organizing colored pens before studying',
        ],
        correctIndex: 0,
        subtopic: subAt(1, 'Active Recall'),
        skillType: 'Conceptual',
        difficulty: 2,
        explanation:
            'Blank-page testing immediately separates recognition from true mastery.',
      ),
      QuizQuestion(
        id: 'u11',
        question:
            'Which summary format makes "$topic" fastest to revise 1 day before the exam?',
        options: [
          'A 1-page flowchart or comparison table highlighting exceptions & key rules',
          'Copying 6 full textbook pages word for word',
          'Unlabeled sketches without formulas',
          'Long unstructured paragraphs',
        ],
        correctIndex: 0,
        subtopic: subAt(2, 'Visual Synthesis'),
        skillType: 'Recall',
        difficulty: 1,
        explanation:
            'Structured comparison tables compress relationships and exceptions for rapid recall.',
      ),
      QuizQuestion(
        id: 'u12',
        question:
            'When a question in "$topic" uses words like "ONLY", "ALWAYS", or "EXCEPT", what should you do?',
        options: [
          'Test every choice against counterexamples and check the exact qualifier',
          'Ignore the qualifier and pick the first familiar phrase',
          'Always pick option C',
          'Skip the question immediately',
        ],
        correctIndex: 0,
        subtopic: subAt(3, 'Critical Elimination'),
        skillType: 'Problem Solving',
        difficulty: 2,
        explanation:
            'Qualifiers flip truth values and are one of the top causes of negative marks.',
      ),
      QuizQuestion(
        id: 'u13',
        question:
            'When are you ready to switch "$topic" from untimed practice to timed exam sprints?',
        options: [
          'After scoring consistently above 80% accuracy with clear reasoning',
          'Right after skimming the chapter titles once',
          'Before solving any basic examples',
          'Only after forgetting the formulas',
        ],
        correctIndex: 0,
        subtopic: subAt(0, 'Mastery Readiness'),
        skillType: 'Application',
        difficulty: 2,
        explanation:
            'Accuracy must come before speed so timed drills reinforce right habits.',
      ),
      QuizQuestion(
        id: 'u14',
        question:
            'Taking 45+ seconds to recall a basic definition in "$topic" signals:',
        options: [
          'Fragile recall that needs quick flashcard or mistake-drill reinforcement',
          'Permanent mastery requiring zero review',
          'That the topic will not appear in exams',
          'That timing never matters',
        ],
        correctIndex: 0,
        subtopic: subAt(1, 'Retrieval Fluency'),
        skillType: 'Recall',
        difficulty: 2,
        explanation:
            'Slow retrieval breaks down under exam pressure; brief drills make recall automatic.',
      ),
      QuizQuestion(
        id: 'u15',
        question:
            'If one subtopic of "$topic" scores below 50%, what is the highest-impact move?',
        options: [
          'Break it into micro-concepts, re-learn the core rule, and re-test within 48 hours',
          'Avoid it until exam week',
          'Only re-test chapters you already score 95% on',
          'Read twice as fast without checking answers',
        ],
        correctIndex: 0,
        subtopic: subAt(2, 'Targeted Remediation'),
        skillType: 'Problem Solving',
        difficulty: 1,
        explanation:
            'Targeted remediation within 48 hours produces the fastest score jump.',
      ),
    ];

    list.shuffle(rng);
    return list.take(count).map((q) => q.shuffled(rng)).toList();
  }
}

class _OfflineNotesQuizBuilder {
  static const Set<String> _stopWords = {
    'the', 'and', 'for', 'that', 'this', 'with', 'from', 'into', 'when',
    'where', 'which', 'what', 'have', 'been', 'were', 'being', 'about',
    'between', 'through', 'during', 'before', 'after', 'their', 'they',
    'these', 'those', 'because', 'while', 'also', 'only', 'very', 'more',
    'most', 'some', 'such', 'than', 'each', 'other', 'called', 'known',
  };

  static List<QuizQuestion> fromNotes({
    required String chapter,
    required String subtopicsInput,
    required String notes,
    required int targetCount,
    required Random rng,
  }) {
    final List<String> rawChunks = notes
        .split(RegExp(r'[\n\r]+|(?<=[.!?])\s+'))
        .map((s) => s.replaceAll(RegExp(r'^[\-\*\u2022\d\.\)\s]+'), '').trim())
        .where((s) => s.length >= 18)
        .toList();

    if (rawChunks.length < 3) return [];

    final List<String> vocab = [];
    for (final String chunk in rawChunks) {
      for (final RegExpMatch m
          in RegExp(r'\b[A-Za-z][A-Za-z0-9\-]{4,24}\b').allMatches(chunk)) {
        final String word = m.group(0)!;
        if (!_stopWords.contains(word.toLowerCase()) &&
            !vocab.any((v) => v.toLowerCase() == word.toLowerCase())) {
          vocab.add(word);
        }
      }
    }
    if (vocab.length < 4) return [];

    final List<QuizQuestion> generated = [];
    final List<String> shuffledChunks = List<String>.from(rawChunks)
      ..shuffle(rng);
    int qNum = 1;

    for (final String sentence in shuffledChunks) {
      if (generated.length >= targetCount) break;
      final List<String> candidates = RegExp(r'\b[A-Za-z][A-Za-z0-9\-]{4,24}\b')
          .allMatches(sentence)
          .map((m) => m.group(0)!)
          .where((w) => !_stopWords.contains(w.toLowerCase()))
          .toList();
      if (candidates.isEmpty) continue;

      candidates.sort((a, b) => b.length.compareTo(a.length));
      final String targetWord = candidates.first;
      final List<String> distractors = vocab
          .where((v) => v.toLowerCase() != targetWord.toLowerCase())
          .toList()
        ..shuffle(rng);
      if (distractors.length < 3) continue;

      final String blanked = sentence.replaceFirst(
        RegExp('\\b${RegExp.escape(targetWord)}\\b'),
        '________',
      );
      generated.add(
        QuizQuestion(
          id: 'note_cloze_${qNum++}',
          question: 'Complete this key fact from "$chapter":\n"$blanked"',
          options: [
            targetWord,
            distractors[0],
            distractors[1],
            distractors[2],
          ],
          correctIndex: 0,
          subtopic: '$chapter Notes',
          skillType: 'Recall',
          difficulty: 2,
          explanation: 'From your notes: "$sentence".',
        ).shuffled(rng),
      );
    }

    return generated;
  }
}
