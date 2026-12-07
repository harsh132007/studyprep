import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../models/assessment_models.dart';
import '../models/syllabus_models.dart';
import 'student_sync_service.dart';

/// Zero-API-Key Internet Engine for StudyPrep:
/// 1) Cloud AI Relay via your deployed Google Apps Script Web App (developer key stays private on server)
/// 2) Direct Live Web Knowledge Engine via Wikipedia's free public API (requires ZERO API key!)
class KeylessWebEngine {
  static const String _wikiUserAgent =
      'StudyPrepAndroidApp/1.0 (https://github.com/studyprep; Educational Quiz Builder)';

  static const Set<String> _stopWords = {
    'the', 'and', 'for', 'that', 'this', 'with', 'from', 'into', 'when',
    'where', 'which', 'what', 'have', 'been', 'were', 'being', 'about',
    'between', 'through', 'during', 'before', 'after', 'above', 'below',
    'under', 'over', 'again', 'further', 'then', 'once', 'here', 'there',
    'their', 'they', 'them', 'these', 'those', 'because', 'while', 'also',
    'only', 'very', 'more', 'most', 'some', 'such', 'than', 'each', 'other',
    'called', 'known', 'used', 'using', 'occurs', 'means', 'refers', 'always',
    'first', 'second', 'third', 'often', 'usually', 'however', 'although',
    'therefore', 'within', 'without', 'since', 'until', 'could', 'would',
    'should', 'might', 'every', 'many', 'much', 'both', 'either', 'neither',
    'example', 'examples', 'including', 'include', 'includes', 'given',
    'general', 'various', 'several', 'different', 'important', 'common',
    'large', 'small', 'early', 'later', 'known', 'named', 'based', 'form',
    'forms', 'state', 'states', 'value', 'number', 'system', 'systems',
  };

  static const Set<String> _skipSections = {
    'see also',
    'references',
    'external links',
    'notes',
    'further reading',
    'bibliography',
    'citations',
    'sources',
    'footnotes',
    'gallery',
    'works cited',
    'notes and references',
  };

  // ==========================================================================
  // LAYER 1: CLOUD AI RELAY (ZERO API KEY FOR STUDENTS)
  // ==========================================================================

  static Future<List<QuizQuestion>> generateQuizViaCloudRelay({
    required String subject,
    required String chapter,
    required String subtopicsInput,
    required String studyNotesInput,
    required String examLevel,
    required int questionCount,
    required String difficultyMode,
  }) async {
    if (!StudentSyncService.isConfigured) return [];

    final Map<String, dynamic>? reply = await _postToCloudRelay({
      'action': 'generate_quiz',
      'subject': subject,
      'chapter': chapter,
      'subtopics': subtopicsInput,
      'notes': studyNotesInput.trim().length > 2000
          ? studyNotesInput.trim().substring(0, 2000)
          : studyNotesInput.trim(),
      'examLevel': examLevel,
      'questionCount': questionCount,
      'difficultyMode': difficultyMode,
    });

    if (reply == null || reply['status'] != 'ok') return [];
    final List<dynamic> rawQuestions =
        reply['questions'] as List<dynamic>? ?? [];
    final List<QuizQuestion> parsed = rawQuestions
        .whereType<Map>()
        .map((m) => QuizQuestion.fromJson(Map<String, dynamic>.from(m)))
        .toList();

    return parsed.length >= 10 ? parsed : [];
  }

  static Future<SubjectItem?> generateSyllabusViaCloudRelay({
    required SyllabusController syllabus,
    required String courseOrSubjectName,
    required String examLevel,
    required String rawSyllabusOutline,
    required int colorIndex,
    required int iconIndex,
    required PriorityLevel priority,
    required int examWeightPercent,
  }) async {
    if (!StudentSyncService.isConfigured) return null;

    final Map<String, dynamic>? reply = await _postToCloudRelay({
      'action': 'generate_syllabus',
      'subjectName': courseOrSubjectName,
      'examLevel': examLevel,
      'outline': rawSyllabusOutline,
    });

    if (reply == null || reply['status'] != 'ok') return null;
    final List<dynamic> rawChapters = reply['chapters'] as List<dynamic>? ?? [];
    if (rawChapters.isEmpty) return null;

    final List<ChapterItem> chapters = [];
    for (final dynamic rawCh in rawChapters) {
      if (rawCh is! Map) continue;
      final String chTitle = (rawCh['title'] ?? '').toString().trim();
      if (chTitle.isEmpty) continue;
      final List<dynamic> rawTopics = rawCh['topics'] as List<dynamic>? ?? [];
      final List<TopicItem> topics = [];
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
        final int mins =
            ((rawTop['estimatedMinutes'] as num?)?.toInt() ?? 45).clamp(15, 240);
        final String note = (rawTop['notes'] ?? '').toString().trim();

        topics.add(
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

    if (chapters.isEmpty) return null;
    final String finalName =
        (reply['subjectName'] ?? courseOrSubjectName).toString().trim();

    return SubjectItem(
      id: syllabus.nextId('sub'),
      name: finalName.isEmpty ? courseOrSubjectName.trim() : finalName,
      colorIndex: colorIndex,
      iconIndex: iconIndex,
      priority: priority,
      examWeightPercent: examWeightPercent,
      chapters: chapters,
    );
  }

  static Future<Map<String, dynamic>?> _postToCloudRelay(
    Map<String, dynamic> payload,
  ) async {
    final String url = StudentSyncService.webAppUrl.trim();
    if (url.isEmpty || url.endsWith('/dev')) return null;

    final List<int> bodyBytes = utf8.encode(jsonEncode(payload));
    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);

    try {
      final HttpClientRequest req = await client.postUrl(Uri.parse(url));
      req.followRedirects = false;
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        'text/plain; charset=utf-8',
      );
      req.contentLength = bodyBytes.length;
      req.add(bodyBytes);

      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 40));

      String rawBody;
      if (res.statusCode == 301 ||
          res.statusCode == 302 ||
          res.statusCode == 303 ||
          res.statusCode == 307) {
        final String loc = res.headers.value('location') ?? '';
        await res.drain<void>();
        if (loc.isEmpty || loc.contains('accounts.google.com')) return null;
        final HttpClientRequest getReq = await client.getUrl(Uri.parse(loc));
        getReq.followRedirects = true;
        final HttpClientResponse getRes =
            await getReq.close().timeout(const Duration(seconds: 25));
        rawBody = await getRes.transform(utf8.decoder).join();
      } else {
        rawBody = await res.transform(utf8.decoder).join();
      }

      final dynamic decoded = jsonDecode(rawBody.trim());
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  // ==========================================================================
  // LAYER 2: LIVE MOBILE INTERNET KNOWLEDGE ENGINE (100% ZERO API KEY!)
  // ==========================================================================

  /// Searches Wikipedia over mobile internet (no API key needed) for the exact
  /// chapter & subject, parses real concepts/definitions/sections, and builds MCQs.
  static Future<List<QuizQuestion>> generateQuizFromLiveInternet({
    required String subject,
    required String chapter,
    required String subtopicsInput,
    required int targetCount,
    required Random rng,
  }) async {
    final List<String> queries = [
      if (chapter.trim().isNotEmpty && subject.trim().isNotEmpty)
        '${chapter.trim()} ${subject.trim()}',
      if (chapter.trim().isNotEmpty) chapter.trim(),
      if (subtopicsInput.trim().isNotEmpty)
        '${chapter.trim()} ${subtopicsInput.split(',').first.trim()}',
    ];

    List<String> titles = [];
    for (final String q in queries) {
      titles = await _searchWikipediaTitles(q, limit: 4);
      if (titles.isNotEmpty) break;
    }
    if (titles.isEmpty) return [];

    // Fetch clean plain-text extracts for the top 2 matching pages
    final List<_WikiSection> allSections = [];
    for (final String title in titles.take(2)) {
      final String? extract = await _fetchWikipediaExtract(title);
      if (extract != null && extract.trim().length > 180) {
        allSections.addAll(_parseWikiExtract(title, extract));
      }
    }

    if (allSections.isEmpty) return [];

    // Collect clean factual sentences + definitions + domain vocabulary
    final List<_FactSentence> facts = [];
    final List<_TermDef> definitions = [];
    final Set<String> vocabSet = {};
    final Set<String> sectionNames = {};

    for (final _WikiSection sec in allSections) {
      if (sec.sentences.isEmpty) continue;
      sectionNames.add(sec.heading);
      for (final String sentence in sec.sentences) {
        facts.add(_FactSentence(section: sec.heading, text: sentence));

        // Extract domain vocabulary terms
        for (final RegExpMatch m
            in RegExp(r'\b[A-Za-z][A-Za-z0-9\-]{4,24}\b').allMatches(sentence)) {
          final String w = m.group(0)!;
          if (!_stopWords.contains(w.toLowerCase())) {
            vocabSet.add(w);
          }
        }

        // Extract crisp "X is/are/refers to Y" definitional facts
        final RegExpMatch? defMatch = RegExp(
          r'^([A-Z][A-Za-z0-9\s\-\(\)]{2,42}?)\s+(?:is|are|refers to|describes|states that|represents|denotes)\s+(?:a |an |the )?(.{24,165})\.$',
        ).firstMatch(sentence);
        if (defMatch != null) {
          final String term = defMatch.group(1)!.trim();
          final String desc = defMatch.group(2)!.trim();
          if (term.split(' ').length <= 5 &&
              !_stopWords.contains(term.toLowerCase()) &&
              !definitions.any(
                  (d) => d.term.toLowerCase() == term.toLowerCase())) {
            definitions.add(
              _TermDef(term: term, desc: desc, section: sec.heading, full: sentence),
            );
          }
        }
      }
    }

    final List<String> vocab = vocabSet.toList();
    final List<QuizQuestion> generated = [];
    final Set<String> usedStems = {};
    int qNum = 1;

    // 1. Definition & Concept Identification Questions
    if (definitions.length >= 4) {
      final List<_TermDef> shuffledDefs = List<_TermDef>.from(definitions)
        ..shuffle(rng);
      for (final _TermDef item in shuffledDefs) {
        if (generated.length >= (targetCount * 0.45).ceil()) break;
        final List<String> wrongTerms = definitions
            .where((d) => d.term.toLowerCase() != item.term.toLowerCase())
            .map((d) => d.term)
            .toList()
          ..shuffle(rng);

        if (wrongTerms.length >= 3) {
          final String stem =
              'In "$chapter", which concept is accurately described as: "${item.desc}"?';
          if (usedStems.add(stem)) {
            generated.add(
              QuizQuestion(
                id: 'web_def_${qNum++}',
                question: stem,
                options: [item.term, wrongTerms[0], wrongTerms[1], wrongTerms[2]],
                correctIndex: 0,
                subtopic: item.section,
                skillType: 'Conceptual',
                difficulty: 2,
                explanation: item.full,
              ).shuffled(rng),
            );
          }
        }
      }
    }

    // 2. Subtopic / Section Classification Questions (when chapter has 4+ real sections)
    if (sectionNames.length >= 4 && facts.length >= 6) {
      final List<String> allSecList = sectionNames.toList();
      final List<_FactSentence> secFacts = facts
          .where((f) =>
              f.section != 'Overview' &&
              f.text.length >= 60 &&
              f.text.length <= 185 &&
              !f.text.toLowerCase().contains(f.section.toLowerCase()))
          .toList()
        ..shuffle(rng);

      int addedClassQs = 0;
      for (final _FactSentence f in secFacts) {
        if (generated.length >= targetCount || addedClassQs >= 3) break;
        final List<String> otherSecs = allSecList
            .where((s) => s != f.section)
            .toList()
          ..shuffle(rng);
        if (otherSecs.length < 3) continue;

        final String stem =
            'Which subtopic of "$chapter" directly deals with the following principle?\n"${f.text}"';
        if (usedStems.add(stem)) {
          generated.add(
            QuizQuestion(
              id: 'web_sec_${qNum++}',
              question: stem,
              options: [f.section, otherSecs[0], otherSecs[1], otherSecs[2]],
              correctIndex: 0,
              subtopic: f.section,
              skillType: 'Application',
              difficulty: 2,
              explanation: 'This principle belongs to the "${f.section}" section of $chapter.',
            ).shuffled(rng),
          );
          addedClassQs++;
        }
      }
    }

    // 3. Key-Term Fill-in-the-Blank (Active Recall) Questions from Real Chapter Facts
    if (vocab.length >= 6 && facts.isNotEmpty) {
      final List<_FactSentence> shuffledFacts = List<_FactSentence>.from(facts)
        ..shuffle(rng);

      for (final _FactSentence fact in shuffledFacts) {
        if (generated.length >= targetCount) break;
        if (fact.text.length < 48 || fact.text.length > 195) continue;

        final List<String> candidates = RegExp(r'\b[A-Za-z][A-Za-z0-9\-]{4,22}\b')
            .allMatches(fact.text)
            .map((m) => m.group(0)!)
            .where((w) =>
                !_stopWords.contains(w.toLowerCase()) &&
                w.toLowerCase() != chapter.trim().toLowerCase())
            .toList();
        if (candidates.isEmpty) continue;

        // Prefer distinctive technical / longer terms
        candidates.sort((a, b) => b.length.compareTo(a.length));
        final String answerWord = candidates.first;
        final bool isCap =
            answerWord[0] == answerWord[0].toUpperCase() &&
            answerWord[0] != answerWord[0].toLowerCase();

        // Pick plausible distractors matching capitalization style when possible
        final List<String> sameStyle = vocab
            .where((v) =>
                v.toLowerCase() != answerWord.toLowerCase() &&
                !fact.text.toLowerCase().contains(v.toLowerCase()) &&
                ((v[0] == v[0].toUpperCase()) == isCap))
            .toList()
          ..shuffle(rng);

        final List<String> distractors = sameStyle.take(3).toList();
        if (distractors.length < 3) {
          final List<String> anyOther = vocab
              .where((v) =>
                  v.toLowerCase() != answerWord.toLowerCase() &&
                  !distractors.contains(v) &&
                  !fact.text.toLowerCase().contains(v.toLowerCase()))
              .toList()
            ..shuffle(rng);
          distractors.addAll(anyOther.take(3 - distractors.length));
        }
        if (distractors.length < 3) continue;

        final String blanked = fact.text.replaceFirst(
          RegExp('\\b${RegExp.escape(answerWord)}\\b'),
          '________',
        );
        if (blanked == fact.text) continue;

        final String stem = 'Complete this fact from "$chapter":\n"$blanked"';
        if (usedStems.add(stem)) {
          generated.add(
            QuizQuestion(
              id: 'web_cloze_${qNum++}',
              question: stem,
              options: [
                answerWord,
                distractors[0],
                distractors[1],
                distractors[2],
              ],
              correctIndex: 0,
              subtopic: fact.section,
              skillType: fact.text.length > 125 ? 'Problem Solving' : 'Recall',
              difficulty: fact.text.length > 130 ? 3 : (fact.text.length > 85 ? 2 : 1),
              explanation: fact.text,
            ).shuffled(rng),
          );
        }
      }
    }

    return generated.take(targetCount).toList();
  }

  /// Builds a complete editable Subject → Chapters → Topics syllabus tree directly
  /// from live mobile internet (Wikipedia Table of Contents) with ZERO API key!
  static Future<SubjectItem?> buildSyllabusFromLiveInternet({
    required SyllabusController syllabus,
    required String courseOrSubjectName,
    required String rawSyllabusOutline,
    required int colorIndex,
    required int iconIndex,
    required PriorityLevel priority,
    required int examWeightPercent,
  }) async {
    // If student pasted their own outline lines, parse them directly first!
    if (rawSyllabusOutline.trim().isNotEmpty) {
      final List<String> lines = rawSyllabusOutline
          .split(RegExp(r'[\n\r,]+'))
          .map((s) => s.replaceAll(RegExp(r'^[\-\*\u2022\d\.\)\s]+'), '').trim())
          .where((s) => s.length >= 3)
          .toList();
      if (lines.length >= 2) {
        final List<ChapterItem> outlineChapters = [];
        for (final String chName in lines.take(15)) {
          outlineChapters.add(
            ChapterItem(
              id: syllabus.nextId('ch'),
              title: chName,
              topics: [
                TopicItem(
                  id: syllabus.nextId('top'),
                  title: '$chName — Core Theory & Concepts',
                  difficulty: DifficultyLevel.medium,
                  estimatedMinutes: 50,
                ),
                TopicItem(
                  id: syllabus.nextId('top'),
                  title: '$chName — Practice Questions & Revision',
                  difficulty: DifficultyLevel.medium,
                  estimatedMinutes: 40,
                ),
              ],
            ),
          );
        }
        return SubjectItem(
          id: syllabus.nextId('sub'),
          name: courseOrSubjectName.trim(),
          colorIndex: colorIndex,
          iconIndex: iconIndex,
          priority: priority,
          examWeightPercent: examWeightPercent,
          chapters: outlineChapters,
        );
      }
    }

    // Otherwise fetch real structure from Wikipedia over mobile internet
    final List<String> titles =
        await _searchWikipediaTitles(courseOrSubjectName.trim(), limit: 3);
    if (titles.isEmpty) return null;

    final String mainTitle = titles.first;
    final List<Map<String, dynamic>> rawSections =
        await _fetchWikipediaSections(mainTitle);
    if (rawSections.isEmpty) return null;

    final List<ChapterItem> chapters = [];
    ChapterItem? currentChapter;

    for (final Map<String, dynamic> sec in rawSections) {
      final String line = (sec['line'] ?? '')
          .toString()
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .trim();
      final int tocLevel = (sec['toclevel'] as num?)?.toInt() ?? 1;
      if (line.isEmpty || _skipSections.contains(line.toLowerCase())) continue;

      if (tocLevel == 1) {
        if (chapters.length >= 12) break;
        currentChapter = ChapterItem(
          id: syllabus.nextId('ch'),
          title: line,
          topics: [],
        );
        chapters.add(currentChapter);
      } else if (tocLevel == 2 && currentChapter != null) {
        if (currentChapter.topics.length < 6) {
          currentChapter.topics.add(
            TopicItem(
              id: syllabus.nextId('top'),
              title: line,
              difficulty: DifficultyLevel.medium,
              estimatedMinutes: 45,
            ),
          );
        }
      }
    }

    // Ensure every chapter has at least 2 actionable study topics
    for (final ChapterItem ch in chapters) {
      if (ch.topics.isEmpty) {
        ch.topics.addAll([
          TopicItem(
            id: syllabus.nextId('top'),
            title: '${ch.title} — Core Concepts',
            difficulty: DifficultyLevel.medium,
            estimatedMinutes: 45,
          ),
          TopicItem(
            id: syllabus.nextId('top'),
            title: '${ch.title} — Applications & Practice',
            difficulty: DifficultyLevel.hard,
            estimatedMinutes: 45,
          ),
        ]);
      }
    }

    if (chapters.isEmpty) return null;

    return SubjectItem(
      id: syllabus.nextId('sub'),
      name: courseOrSubjectName.trim(),
      colorIndex: colorIndex,
      iconIndex: iconIndex,
      priority: priority,
      examWeightPercent: examWeightPercent,
      chapters: chapters,
    );
  }

  // ==========================================================================
  // WIKIPEDIA PUBLIC API HELPERS (NO API KEY NEEDED)
  // ==========================================================================

  static Future<Map<String, dynamic>?> _getJson(Uri uri) async {
    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 12);
    try {
      final HttpClientRequest req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, _wikiUserAgent);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final String body = await res.transform(utf8.decoder).join();
      final dynamic decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<List<String>> _searchWikipediaTitles(
    String query, {
    int limit = 4,
  }) async {
    final Uri uri = Uri.https('en.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'list': 'search',
      'srsearch': query,
      'srlimit': '$limit',
      'format': 'json',
      'utf8': '1',
    });
    final Map<String, dynamic>? json = await _getJson(uri);
    final List<dynamic> list =
        (json?['query']?['search'] as List<dynamic>?) ?? [];
    return list
        .whereType<Map>()
        .map((m) => (m['title'] ?? '').toString().trim())
        .where((t) => t.isNotEmpty)
        .toList();
  }

  static Future<String?> _fetchWikipediaExtract(String title) async {
    final Uri uri = Uri.https('en.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'prop': 'extracts',
      'explaintext': '1',
      'titles': title,
      'format': 'json',
      'utf8': '1',
      'redirects': '1',
    });
    final Map<String, dynamic>? json = await _getJson(uri);
    final Map<String, dynamic>? pages =
        json?['query']?['pages'] as Map<String, dynamic>?;
    if (pages == null || pages.isEmpty) return null;
    final dynamic firstPage = pages.values.first;
    if (firstPage is Map) {
      return (firstPage['extract'] ?? '').toString();
    }
    return null;
  }

  static Future<List<Map<String, dynamic>>> _fetchWikipediaSections(
    String title,
  ) async {
    final Uri uri = Uri.https('en.wikipedia.org', '/w/api.php', {
      'action': 'parse',
      'page': title,
      'prop': 'sections',
      'format': 'json',
      'utf8': '1',
      'redirects': '1',
    });
    final Map<String, dynamic>? json = await _getJson(uri);
    final List<dynamic> raw =
        (json?['parse']?['sections'] as List<dynamic>?) ?? [];
    return raw
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
  }

  static List<_WikiSection> _parseWikiExtract(String title, String raw) {
    final List<_WikiSection> sections = [];
    String currentHeading = 'Core Concepts';
    final List<String> currentSentences = [];

    void flush() {
      if (currentSentences.isNotEmpty &&
          !_skipSections.contains(currentHeading.toLowerCase())) {
        sections.add(
          _WikiSection(
            heading: currentHeading,
            sentences: List<String>.from(currentSentences),
          ),
        );
      }
      currentSentences.clear();
    }

    for (final String rawLine in raw.split('\n')) {
      final String line = rawLine.trim();
      if (line.isEmpty) continue;

      final RegExpMatch? headMatch =
          RegExp(r'^={2,4}\s*(.+?)\s*={2,4}$').firstMatch(line);
      if (headMatch != null) {
        flush();
        currentHeading = headMatch.group(1)!.trim();
        continue;
      }

      if (_skipSections.contains(currentHeading.toLowerCase())) continue;

      // Split paragraph cleanly into sentences
      final List<String> parts = line.split(RegExp(r'(?<=[.!?])\s+'));
      for (final String p in parts) {
        final String clean = p
            .replaceAll(RegExp(r'\[[^\]]*\]'), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        if (clean.length >= 48 &&
            clean.length <= 210 &&
            clean.endsWith('.') &&
            !clean.contains('http') &&
            RegExp(r'^[A-Z]').hasMatch(clean)) {
          currentSentences.add(clean);
        }
      }
    }
    flush();
    return sections;
  }
}

class _WikiSection {
  final String heading;
  final List<String> sentences;
  const _WikiSection({required this.heading, required this.sentences});
}

class _FactSentence {
  final String section;
  final String text;
  const _FactSentence({required this.section, required this.text});
}

class _TermDef {
  final String term;
  final String desc;
  final String section;
  final String full;
  const _TermDef({
    required this.term,
    required this.desc,
    required this.section,
    required this.full,
  });
}
