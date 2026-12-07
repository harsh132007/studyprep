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

/// Entry stored in the Student's Mistake Notebook for spaced re-testing.
class MistakeItem {
  final String id;
  final String subject;
  final String chapter;
  final QuizQuestion question;
  final int? lastWrongOptionIndex;
  final int missCount;
  final int streakCorrect; // Graduates to mastered once streakCorrect >= 2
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

      if (a.timeSpentSeconds > 45) {
        slowQuestionCount++;
      }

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

    final String masteryLabel = _masteryLabelFor(ratingOutOf10);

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

    final List<WeakAreaInsight> weakSkills =
        weakAreas.where((w) => w.category == 'Skill').toList();
    for (final WeakAreaInsight ws in weakSkills.take(2)) {
      improvementSteps.add('${ws.areaName} Gap: ${ws.advice}');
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
      final int recMinutes =
          ratingOutOf10 < 5.0 ? 35 : (ratingOutOf10 < 7.5 ? 20 : 12);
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

/// Persistent offline store for all post-study test reports, Mistake Notebook, & Gemini API key.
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

    final String? rawMistakes = prefs.getString(_mistakesKey);
    if (rawMistakes != null) {
      try {
        final List<dynamic> decodedM = jsonDecode(rawMistakes) as List<dynamic>;
        _mistakes = decodedM
            .map((e) =>
                MistakeItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        _mistakes = [];
      }
    } else if (_reports.isNotEmpty) {
      // Backfill Mistake Notebook from existing reports automatically
      for (final AssessmentReport rep in _reports.reversed) {
        _ingestMistakesFromReport(rep);
      }
      await _saveMistakes();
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

/// 3-Tier Topic-Accurate Quiz Engine
class QuizGeneratorService {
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

      discovered.sort((a, b) {
        int score(String s) {
          final String l = s.toLowerCase();
          if (l.contains('flash-lite')) return 0;
          if (l.contains('flash')) return 1;
          if (l.contains('hydrogen')) return 2;
          return 3;
        }

        return score(a).compareTo(score(b));
      });
      return discovered;
    } catch (_) {
      return [];
    } finally {
      client.close(force: true);
    }
  }

  static Future<ApiKeyTestResult> testGeminiKey(String rawKey) async {
    final String key = rawKey.trim();
    if (key.isEmpty) {
      return const ApiKeyTestResult(
        ok: false,
        message: 'Please paste a Gemini API key first.',
      );
    }

    final List<String> modelsToTry = List<String>.from(_preferredGeminiModels);
    final List<String> discovered = await _discoverFallbackModels(key);
    for (final String m in discovered) {
      if (!modelsToTry.contains(m)) modelsToTry.add(m);
    }

    String lastError = 'Could not reach Gemini API.';
    for (final String model in modelsToTry) {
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
            message: 'Connected! Ready to generate exact chapter tests ($model).',
          );
        }
        lastError = _extractApiError(body, res.statusCode);
        if (res.statusCode == 400 || res.statusCode == 403) {
          break;
        }
      } on SocketException {
        lastError = 'No internet connection on this tablet.';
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

    if (cleanKey.isNotEmpty) {
      String? aiError;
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
          final List<QuizQuestion> shuffled =
              aiQuestions.take(safeCount).map((q) => q.shuffled(rng)).toList();
          return GeneratedQuizResult(
            questions: shuffled,
            usedAiEngine: true,
            engineLabel: 'AI Custom Chapter Test',
          );
        }
      } catch (e) {
        aiError = e.toString().replaceAll('Exception: ', '');
      }

      final GeneratedQuizResult fallback = _buildOfflineBestMatch(
        subject: subject,
        chapter: chapter,
        subtopicsInput: subtopicsInput,
        studyNotesInput: studyNotesInput,
        count: safeCount,
        difficultyMode: difficultyMode,
        rng: rng,
      );
      return GeneratedQuizResult(
        questions: fallback.questions,
        usedAiEngine: false,
        engineLabel: fallback.engineLabel,
        noticeMessage:
            'AI connection failed ($aiError). Using ${fallback.engineLabel}.',
      );
    }

    return _buildOfflineBestMatch(
      subject: subject,
      chapter: chapter,
      subtopicsInput: subtopicsInput,
      studyNotesInput: studyNotesInput,
      count: safeCount,
      difficultyMode: difficultyMode,
      rng: rng,
    );
  }

  static GeneratedQuizResult _buildOfflineBestMatch({
    required String subject,
    required String chapter,
    required String subtopicsInput,
    required String studyNotesInput,
    required int count,
    required String difficultyMode,
    required Random rng,
  }) {
    if (studyNotesInput.trim().length >= 60) {
      final List<QuizQuestion> notesQs = _OfflineNotesQuizBuilder.fromNotes(
        chapter: chapter,
        subtopicsInput: subtopicsInput,
        notes: studyNotesInput,
        targetCount: count,
        rng: rng,
      );
      if (notesQs.length >= 4) {
        final List<QuizQuestion> combined = List<QuizQuestion>.from(notesQs);
        if (combined.length < count) {
          final _OfflineMatchResult extra = _OfflineQuestionBank.buildQuestions(
            subject: subject,
            chapter: chapter,
            subtopicsInput: subtopicsInput,
            count: count - combined.length,
            difficultyMode: difficultyMode,
            rng: rng,
          );
          combined.addAll(extra.questions);
        }
        return GeneratedQuizResult(
          questions: combined.take(count).toList(),
          usedAiEngine: false,
          engineLabel: 'Your Notes Quiz (${notesQs.length} from notes)',
          noticeMessage: notesQs.length >= count
              ? 'Generated all $count questions directly from your pasted "$chapter" notes!'
              : 'Built ${notesQs.length} questions from your pasted notes + ${count - notesQs.length} related questions.',
        );
      }
    }

    final _OfflineMatchResult match = _OfflineQuestionBank.buildQuestions(
      subject: subject,
      chapter: chapter,
      subtopicsInput: subtopicsInput,
      count: count,
      difficultyMode: difficultyMode,
      rng: rng,
    );

    String notice;
    if (match.chapterMatchedCount >= count) {
      notice =
          'Offline Chapter Bank matched "$chapter" (${match.chapterMatchedCount}/$count chapter-specific). Add a free Gemini API key for unlimited custom questions.';
    } else if (match.chapterMatchedCount > 0) {
      notice =
          'Offline Bank found ${match.chapterMatchedCount} exact "$chapter" question(s) and filled the rest from $subject. Add a free Gemini API key or paste your notes for 100% exact "$chapter" questions.';
    } else {
      notice =
          'No built-in offline bank for "$chapter" yet—showing related $subject questions. Tap "Set Free Key" (or paste your chapter notes) to get 100% exact "$chapter" questions!';
    }

    return GeneratedQuizResult(
      questions: match.questions,
      usedAiEngine: false,
      engineLabel: match.chapterMatchedCount > 0
          ? 'Offline Chapter Match'
          : 'Offline Fallback Bank',
      noticeMessage: notice,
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
        ? 'Spread questions evenly across the core concepts, formulas, definitions, applications, and common exam traps strictly inside "$chapter".'
        : 'Focus specifically on these subtopics inside "$chapter": $subtopicsInput.';

    final String notesBlock = studyNotesInput.trim().isEmpty
        ? ''
        : '\nStudent Study Notes / Key Points (prioritize testing these concepts too):\n"""\n${studyNotesInput.trim().substring(0, min(studyNotesInput.trim().length, 2500))}\n"""\n';

    final String prompt = '''
You are an expert exam professor creating a diagnostic multiple-choice test for a student who JUST finished studying a specific chapter.

Subject: $subject
EXACT Chapter / Topic Studied: $chapter
Student Level / Exam: $examLevel
Difficulty Style: $difficultyMode
Number of Questions: EXACTLY $questionCount
$subtopicLine
$notesBlock

STRICT RELEVANCE RULES (MANDATORY):
1. 100% of the $questionCount questions MUST belong STRICTLY to the chapter/topic "$chapter" (within "$subject"). NEVER include questions from unrelated chapters.
2. Each question must have EXACTLY 4 clear, distinct options and 1 unambiguously correct answer.
3. Vary "correctIndex" randomly across 0, 1, 2, and 3 (do NOT put every correct answer at index 0).
4. Set "subtopic" to the specific subtopic inside "$chapter" being tested (3 to 5 distinct subtopics across the test so weak areas can be pinpointed accurately).
5. Set "skillType" to one of: "Conceptual", "Application", "Recall", "Problem Solving".
6. Set "difficulty" to 1 (Easy), 2 (Medium), or 3 (Hard) matching "$difficultyMode" and "$examLevel".
7. Give a concise 1–2 sentence "explanation" proving why the correct option is right.
8. Return ONLY valid JSON matching this exact schema (no markdown fences or extra commentary):
{
  "questions": [
    {
      "id": "q1",
      "question": "Specific question strictly about $chapter?",
      "options": ["Choice A", "Choice B", "Choice C", "Choice D"],
      "correctIndex": 2,
      "subtopic": "Specific Subtopic of $chapter",
      "skillType": "Conceptual",
      "difficulty": 2,
      "explanation": "Clear explanation."
    }
  ]
}
''';

    final List<String> modelsToTry = List<String>.from(_preferredGeminiModels);
    bool triedDiscovery = false;
    String lastError = 'Unknown AI error';

    int idx = 0;
    while (idx < modelsToTry.length) {
      final String model = modelsToTry[idx];
      idx++;

      final HttpClient client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 25);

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
            final List<String> liveModels =
                await _discoverFallbackModels(apiKey);
            for (final String lm in liveModels) {
              if (!modelsToTry.contains(lm)) modelsToTry.add(lm);
            }
          }
          continue;
        }

        final Map<String, dynamic> outer =
            jsonDecode(body) as Map<String, dynamic>;
        final List<dynamic> candidates =
            outer['candidates'] as List<dynamic>? ?? [];
        if (candidates.isEmpty) {
          lastError = 'Empty AI response';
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
        final List<dynamic> qList = parsed is Map<String, dynamic>
            ? (parsed['questions'] as List<dynamic>? ?? [])
            : (parsed is List<dynamic> ? parsed : []);

        final List<QuizQuestion> built = qList
            .whereType<Map>()
            .map((m) => QuizQuestion.fromJson(Map<String, dynamic>.from(m)))
            .toList();

        if (built.length >= 10) {
          return built;
        }
        lastError = 'AI returned fewer than 10 questions';
      } on SocketException {
        throw Exception('No internet connection');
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
      final int firstBracket = clean.indexOf('[');
      final int lastBracket = clean.lastIndexOf(']');
      if (firstBracket != -1 && lastBracket > firstBracket) {
        return jsonDecode(clean.substring(firstBracket, lastBracket + 1));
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

class _OfflineNotesQuizBuilder {
  static const Set<String> _stopWords = {
    'the', 'and', 'for', 'that', 'this', 'with', 'from', 'into', 'when',
    'where', 'which', 'what', 'have', 'been', 'were', 'being', 'about',
    'between', 'through', 'during', 'before', 'after', 'above', 'below',
    'under', 'over', 'again', 'further', 'then', 'once', 'here', 'there',
    'their', 'they', 'them', 'these', 'those', 'because', 'while', 'also',
    'only', 'very', 'more', 'most', 'some', 'such', 'than', 'each', 'other',
    'called', 'known', 'used', 'using', 'occurs', 'means', 'refers', 'always',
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

    final List<MapEntry<String, String>> pairs = [];
    for (final String line in rawChunks) {
      final RegExpMatch? colonMatch =
          RegExp(r'^([^:=\-]{3,45})\s*[:=\-]\s*(.{8,220})$').firstMatch(line);
      if (colonMatch != null) {
        pairs.add(MapEntry(
          colonMatch.group(1)!.trim(),
          colonMatch.group(2)!.trim(),
        ));
        continue;
      }
      final RegExpMatch? isMatch = RegExp(
        r'^([A-Za-z0-9\s\(\)]{3,40}?)\s+(?:is|are|means|refers to|states that)\s+(.{10,200})$',
        caseSensitive: false,
      ).firstMatch(line);
      if (isMatch != null) {
        pairs.add(MapEntry(isMatch.group(1)!.trim(), isMatch.group(2)!.trim()));
      }
    }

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

    final List<String> subs = subtopicsInput
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final List<QuizQuestion> generated = [];
    int qNum = 1;

    if (pairs.length >= 4) {
      for (int i = 0; i < pairs.length && generated.length < targetCount; i++) {
        final MapEntry<String, String> item = pairs[i];
        final List<String> distractorDefs = pairs
            .where((p) => p.key != item.key)
            .map((p) => p.value)
            .toList()
          ..shuffle(rng);

        if (distractorDefs.length >= 3) {
          final String sub = subs.isNotEmpty ? subs[i % subs.length] : item.key;
          generated.add(
            QuizQuestion(
              id: 'note_def_${qNum++}',
              question:
                  'In "$chapter", which statement accurately describes "${item.key}"?',
              options: [
                item.value,
                distractorDefs[0],
                distractorDefs[1],
                distractorDefs[2],
              ],
              correctIndex: 0,
              subtopic: sub,
              skillType: 'Recall',
              difficulty: 2,
              explanation:
                  'From your notes on "$chapter": ${item.key} — ${item.value}.',
            ).shuffled(rng),
          );
        }

        if (generated.length < targetCount && pairs.length >= 4) {
          final List<String> distractorTerms = pairs
              .where((p) => p.key != item.key)
              .map((p) => p.key)
              .toList()
            ..shuffle(rng);
          if (distractorTerms.length >= 3) {
            generated.add(
              QuizQuestion(
                id: 'note_term_${qNum++}',
                question:
                    'Which concept in "$chapter" matches: "${item.value}"?',
                options: [
                  item.key,
                  distractorTerms[0],
                  distractorTerms[1],
                  distractorTerms[2],
                ],
                correctIndex: 0,
                subtopic: item.key,
                skillType: 'Conceptual',
                difficulty: 2,
                explanation:
                    '"${item.key}" corresponds directly to: ${item.value}.',
              ).shuffled(rng),
            );
          }
        }
      }
    }

    if (vocab.length >= 4) {
      final List<String> shuffledChunks = List<String>.from(rawChunks)
        ..shuffle(rng);
      for (int i = 0;
          i < shuffledChunks.length && generated.length < targetCount;
          i++) {
        final String sentence = shuffledChunks[i];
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
        final String sub =
            subs.isNotEmpty ? subs[i % subs.length] : '$chapter Key Concepts';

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
            subtopic: sub,
            skillType: 'Recall',
            difficulty: 2,
            explanation: 'Complete statement from your notes: "$sentence".',
          ).shuffled(rng),
        );
      }
    }

    return generated;
  }
}

class _OfflineMatchResult {
  final List<QuizQuestion> questions;
  final int chapterMatchedCount;

  const _OfflineMatchResult({
    required this.questions,
    required this.chapterMatchedCount,
  });
}

class _OfflineQuestionBank {
  static _OfflineMatchResult buildQuestions({
    required String subject,
    required String chapter,
    required String subtopicsInput,
    required int count,
    required String difficultyMode,
    required Random rng,
  }) {
    final String chapterQuery =
        '${chapter.toLowerCase()} ${subtopicsInput.toLowerCase()}';
    final List<String> chapterTokens = _tokenize(chapterQuery);

    final List<QuizQuestion> subjectPool = _pickSubjectPool(subject, chapterQuery);

    final List<MapEntry<QuizQuestion, int>> scored = [];
    for (final QuizQuestion q in subjectPool) {
      int score = 0;
      final String qMeta =
          '${q.subtopic.toLowerCase()} ${q.keywords.join(' ').toLowerCase()} ${q.question.toLowerCase()}';
      for (final String token in chapterTokens) {
        if (q.subtopic.toLowerCase().contains(token)) {
          score += 5;
        } else if (q.keywords.any((k) => k.toLowerCase().contains(token))) {
          score += 4;
        } else if (qMeta.contains(token)) {
          score += 2;
        }
      }
      scored.add(MapEntry(q, score));
    }

    final List<MapEntry<QuizQuestion, int>> matched =
        scored.where((e) => e.value > 0).toList();
    final List<MapEntry<QuizQuestion, int>> unmatched =
        scored.where((e) => e.value == 0).toList();

    matched.shuffle(rng);
    matched.sort((a, b) => b.value.compareTo(a.value));
    unmatched.shuffle(rng);

    if (difficultyMode == 'Exam-Level') {
      unmatched.sort((a, b) => b.key.difficulty.compareTo(a.key.difficulty));
    } else if (difficultyMode == 'Conceptual') {
      unmatched.sort((a, b) => (a.key.skillType == 'Conceptual' ? 0 : 1)
          .compareTo(b.key.skillType == 'Conceptual' ? 0 : 1));
    }

    final List<QuizQuestion> finalList = [];
    for (final MapEntry<QuizQuestion, int> e in matched) {
      if (finalList.length >= count) break;
      finalList.add(e.key.shuffled(rng));
    }
    final int chapterMatchedCount = finalList.length;

    for (final MapEntry<QuizQuestion, int> e in unmatched) {
      if (finalList.length >= count) break;
      finalList.add(e.key.shuffled(rng));
    }

    if (finalList.length < count) {
      final List<QuizQuestion> universal = _buildUniversalDiagnosticBank(
        subject: subject,
        chapter: chapter,
        subtopicsInput: subtopicsInput,
      )..shuffle(rng);
      for (final QuizQuestion q in universal) {
        if (finalList.length >= count) break;
        finalList.add(q.shuffled(rng));
      }
    }

    return _OfflineMatchResult(
      questions: finalList.take(count).toList(),
      chapterMatchedCount: chapterMatchedCount,
    );
  }

  static List<String> _tokenize(String input) {
    const Set<String> ignore = {
      'chapter', 'topic', 'unit', 'part', 'class', 'the', 'and', 'of', 'in',
      'to', 'for', 'on', 'with', 'basic', 'basics', 'introduction', 'intro',
    };
    return RegExp(r'[a-z0-9]{3,}')
        .allMatches(input.toLowerCase())
        .map((m) => m.group(0)!)
        .where((t) => !ignore.contains(t))
        .toSet()
        .toList();
  }

  static List<QuizQuestion> _pickSubjectPool(String subject, String chapterQuery) {
    final String combined = '${subject.toLowerCase()} $chapterQuery';
    if (_matchesAny(combined, [
      'physics', 'motion', 'force', 'newton', 'energy', 'work', 'power',
      'optics', 'light', 'electric', 'electrostat', 'charge', 'coulomb', 'gauss',
      'capacitor', 'magnet', 'wave', 'thermo', 'gravitation', 'kinematics',
      'rotational', 'current', 'circuit', 'ohm', 'quantum', 'photoelectric'
    ])) {
      return _physicsBank;
    }
    if (_matchesAny(combined, [
      'chem', 'organic', 'inorganic', 'atom', 'mole', 'acid', 'base', 'ph',
      'bond', 'periodic', 'equilibrium', 'kinetics', 'alkane', 'alcohol',
      'redox', 'solution', 'electrochem', 'hydrocarbon', 'polymer', 'carbocation'
    ])) {
      return _chemistryBank;
    }
    if (_matchesAny(combined, [
      'math', 'algebra', 'calculus', 'integral', 'derivative', 'differentiation',
      'matrix', 'matrices', 'determinant', 'vector', 'trig', 'geometry',
      'probability', 'statistics', 'quadratic', 'function', 'limit', 'sequence',
      'series', 'coordinate', 'logarithm', 'permutation', 'combination'
    ])) {
      return _mathBank;
    }
    if (_matchesAny(combined, [
      'bio', 'cell', 'mitosis', 'meiosis', 'genetic', 'dna', 'rna', 'anatomy',
      'plant', 'human', 'ecology', 'evolution', 'enzyme', 'photosynthesis',
      'respiration', 'nervous', 'hormone', 'reproduction', 'microbe', 'immun',
      'kidney', 'heart', 'blood'
    ])) {
      return _biologyBank;
    }
    if (_matchesAny(combined, [
      'computer', 'coding', 'program', 'python', 'java', 'dart', 'flutter',
      'algorithm', 'data structure', 'dsa', 'sql', 'database', 'network',
      'os', 'operating system', 'array', 'tree', 'graph', 'oop', 'stack',
      'queue', 'sorting', 'dynamic programming', 'tcp', 'http'
    ])) {
      return _csBank;
    }
    if (_matchesAny(combined, [
      'history', 'polity', 'civics', 'geography', 'economics', 'constitution',
      'revolution', 'war', 'empire', 'gdp', 'inflation', 'parliament', 'social',
      'monsoon', 'fiscal', 'federal'
    ])) {
      return _humanitiesBank;
    }
    return [];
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
    final String topic =
        chapter.trim().isEmpty ? 'this chapter' : chapter.trim();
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
          'Picking the option that looks most complex',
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
            'Recognizing common mistakes helps eliminate distractors rapidly.',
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
      keywords: ['newton', 'inertia', 'force', 'motion', 'laws'],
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
      keywords: ['work', 'energy', 'power', 'kinetic'],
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
      keywords: ['electrostatics', 'coulomb', 'charge', 'electric', 'field', 'gauss'],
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
      keywords: ['current', 'electricity', 'circuit', 'resistor', 'ohm', 'parallel'],
    ),
  ];

  static final List<QuizQuestion> _chemistryBank = [
    const QuizQuestion(
      id: 'c3',
      question: 'What is the hybridization of carbon in methane (CH4)?',
      options: ['sp3', 'sp2', 'sp', 'sp3d'],
      correctIndex: 0,
      subtopic: 'Chemical Bonding',
      skillType: 'Recall',
      difficulty: 1,
      explanation: 'Carbon forms 4 sigma bonds with no lone pairs, giving tetrahedral sp3 hybridization.',
      keywords: ['bonding', 'chemical', 'hybridization', 'vsepr', 'molecular'],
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
      keywords: ['acid', 'base', 'ph', 'salt', 'ionic', 'equilibrium'],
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
      keywords: ['calculus', 'derivative', 'differentiation', 'differential'],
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
      keywords: ['integral', 'integrals', 'integration', 'calculus'],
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
      keywords: ['cell', 'organelle', 'mitochondria', 'atp', 'respiration'],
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
      keywords: ['algorithm', 'search', 'binary', 'complexity', 'dsa', 'array'],
    ),
  ];

  static final List<QuizQuestion> _humanitiesBank = [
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
      keywords: ['polity', 'constitution', 'civics', 'democracy', 'parliament'],
    ),
  ];
}
