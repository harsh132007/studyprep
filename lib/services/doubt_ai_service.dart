import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/assessment_models.dart';
import 'keyless_web_engine.dart';
import 'student_sync_service.dart';

/// Represents one chat bubble in the dedicated AI Doubt Solver.
class DoubtMessage {
  final String id;
  final bool isUser;
  final String text;
  final String subject;
  final String mode;
  final String engineLabel;
  final int timestampMillis;
  final bool isBookmarked;
  final bool hasImage;
  final String? imageBase64;

  const DoubtMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.subject,
    required this.mode,
    required this.engineLabel,
    required this.timestampMillis,
    this.isBookmarked = false,
    this.hasImage = false,
    this.imageBase64,
  });

  DoubtMessage copyWith({
    String? text,
    bool? isBookmarked,
  }) {
    return DoubtMessage(
      id: id,
      isUser: isUser,
      text: text ?? this.text,
      subject: subject,
      mode: mode,
      engineLabel: engineLabel,
      timestampMillis: timestampMillis,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      hasImage: hasImage,
      imageBase64: imageBase64,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'text': text,
        'subject': subject,
        'mode': mode,
        'engineLabel': engineLabel,
        'timestampMillis': timestampMillis,
        'isBookmarked': isBookmarked,
        'hasImage': hasImage,
      };

  factory DoubtMessage.fromJson(Map<String, dynamic> json) {
    return DoubtMessage(
      id: (json['id'] ?? '').toString(),
      isUser: json['isUser'] == true,
      text: (json['text'] ?? '').toString(),
      subject: (json['subject'] ?? 'General').toString(),
      mode: (json['mode'] ?? 'Step-by-Step').toString(),
      engineLabel: (json['engineLabel'] ?? '').toString(),
      timestampMillis: (json['timestampMillis'] is num)
          ? (json['timestampMillis'] as num).toInt()
          : 0,
      isBookmarked: json['isBookmarked'] == true,
      hasImage: json['hasImage'] == true,
    );
  }
}

class _AiDoubtReply {
  final String text;
  final String engineLabel;

  const _AiDoubtReply({
    required this.text,
    required this.engineLabel,
  });
}

/// Persistent controller for Doubt AI chat history & bookmarked explanations.
class DoubtChatController extends ChangeNotifier {
  DoubtChatController._();
  static final DoubtChatController instance = DoubtChatController._();

  static const String _storageKey = 'sp_doubt_ai_messages_v1';

  bool _loaded = false;
  bool _isThinking = false;
  List<DoubtMessage> _messages = [];

  bool get isLoaded => _loaded;
  bool get isThinking => _isThinking;
  List<DoubtMessage> get messages => List.unmodifiable(_messages);
  List<DoubtMessage> get bookmarkedMessages =>
      _messages.where((m) => !m.isUser && m.isBookmarked).toList();

  Future<void> ensureLoaded({bool forceReload = false}) async {
    if (_loaded && !forceReload) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
        _messages = decoded
            .whereType<Map>()
            .map((m) => DoubtMessage.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      } else {
        _messages = [];
      }
    } catch (_) {
      _messages = [];
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<DoubtMessage> capped = _messages.length > 140
          ? _messages.sublist(_messages.length - 140)
          : _messages;
      await prefs.setString(
        _storageKey,
        jsonEncode(capped.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> sendDoubt({
    required String question,
    required String subject,
    required String mode,
    required String studentName,
    required String studentClass,
    required String targetExam,
    String? imageBase64,
    String imageMimeType = 'image/jpeg',
  }) async {
    final bool hasImg = imageBase64 != null && imageBase64.trim().isNotEmpty;
    final String cleanQ = question.trim().isNotEmpty
        ? question.trim()
        : (hasImg ? 'Solve the question shown in this photo step-by-step.' : '');
    if (cleanQ.isEmpty || _isThinking) return;

    await ensureLoaded();
    await AssessmentStore.instance.ensureLoaded();

    final int now = DateTime.now().millisecondsSinceEpoch;
    final DoubtMessage userMsg = DoubtMessage(
      id: 'u_$now',
      isUser: true,
      text: cleanQ,
      subject: subject,
      mode: mode,
      engineLabel: '',
      timestampMillis: now,
      hasImage: hasImg,
      imageBase64: hasImg ? imageBase64 : null,
    );

    final List<Map<String, String>> recentHistory = _messages
        .where((m) => m.text.trim().isNotEmpty)
        .toList()
        .reversed
        .take(8)
        .toList()
        .reversed
        .map((m) => {
              'role': m.isUser ? 'user' : 'assistant',
              'text': m.text.length > 700 ? m.text.substring(0, 700) : m.text,
            })
        .toList();

    _messages = [..._messages, userMsg];
    _isThinking = true;
    notifyListeners();
    await _save();

    final _AiDoubtReply reply = await _DoubtAiEngine.resolveDoubt(
      question: cleanQ,
      subject: subject,
      mode: mode,
      studentName: studentName,
      studentClass: studentClass,
      targetExam: targetExam,
      history: recentHistory,
      personalApiKey: AssessmentStore.instance.geminiApiKey,
      imageBase64: hasImg ? imageBase64 : null,
      imageMimeType: imageMimeType,
    );

    final DoubtMessage aiMsg = DoubtMessage(
      id: 'a_${DateTime.now().millisecondsSinceEpoch}',
      isUser: false,
      text: reply.text,
      subject: subject,
      mode: mode,
      engineLabel: reply.engineLabel,
      timestampMillis: DateTime.now().millisecondsSinceEpoch,
    );

    _messages = [..._messages, aiMsg];
    _isThinking = false;
    notifyListeners();
    await _save();
  }

  Future<void> toggleBookmark(String id) async {
    _messages = _messages
        .map((m) =>
            m.id == id ? m.copyWith(isBookmarked: !m.isBookmarked) : m)
        .toList();
    notifyListeners();
    await _save();
  }

  Future<void> deleteMessage(String id) async {
    _messages = _messages.where((m) => m.id != id).toList();
    notifyListeners();
    await _save();
  }

  Future<void> clearConversation({bool keepBookmarks = true}) async {
    if (keepBookmarks) {
      _messages = _messages.where((m) => m.isBookmarked).toList();
    } else {
      _messages = [];
    }
    notifyListeners();
    await _save();
  }
}

/// Multi-layer Doubt Solving Engine:
/// 1) StudyPrep Cloud AI Relay (Google Apps Script — ZERO API key for students)
/// 2) Optional Personal Gemini API Key (Gemini 3.5 / 3.8 / 4)
/// 3) Built-in Math Solver + Context-Aware Live Mobile Internet Tutor (Wikipedia + DuckDuckGo + Live MCQs)
class _DoubtAiEngine {
  static const List<String> _preferredModels = [
    'gemini-3.5-flash-lite',
    'gemini-3.8-flash',
    'gemini-4-hydrogen',
    'gemini-3.6-flash',
  ];

  static const String _wikiUserAgent =
      'StudyPrepAndroidApp/1.0 (https://github.com/studyprep; Student Doubt Tutor)';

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

  static Future<_AiDoubtReply> resolveDoubt({
    required String question,
    required String subject,
    required String mode,
    required String studentName,
    required String studentClass,
    required String targetExam,
    required List<Map<String, String>> history,
    required String personalApiKey,
    String? imageBase64,
    String imageMimeType = 'image/jpeg',
  }) async {
    final bool hasImage = imageBase64 != null && imageBase64.trim().isNotEmpty;

    // LAYER 1: Cloud AI Relay (Full multi-turn Gemini Vision AI — zero key needed for students)
    final String? relayAnswer = await _askViaCloudRelay(
      question: question,
      subject: subject,
      mode: mode,
      studentName: studentName,
      studentClass: studentClass,
      targetExam: targetExam,
      history: history,
      imageBase64: imageBase64,
      imageMimeType: imageMimeType,
    );
    if (relayAnswer != null && relayAnswer.trim().isNotEmpty) {
      return _AiDoubtReply(
        text: relayAnswer.trim(),
        engineLabel: hasImage ? 'Cloud AI Vision' : 'StudyPrep Cloud AI',
      );
    }

    // LAYER 2: Optional Personal Gemini Key (supports full Multimodal Photo Vision!)
    if (personalApiKey.trim().isNotEmpty) {
      final String? geminiAnswer = await _askDirectGemini(
        apiKey: personalApiKey.trim(),
        question: question,
        subject: subject,
        mode: mode,
        studentName: studentName,
        studentClass: studentClass,
        targetExam: targetExam,
        history: history,
        imageBase64: imageBase64,
        imageMimeType: imageMimeType,
      );
      if (geminiAnswer != null && geminiAnswer.trim().isNotEmpty) {
        return _AiDoubtReply(
          text: geminiAnswer.trim(),
          engineLabel: hasImage ? 'Gemini Vision Tutor' : 'Gemini AI Tutor',
        );
      }
    }

    if (hasImage) {
      return const _AiDoubtReply(
        text:
            '**Photo Received — Vision Engine Needs AI Connection**\n\n'
            'Reading handwritten/printed numericals directly from photos requires the **Cloud AI Relay (Vision)** or a free personal **Gemini API Key**.\n\n'
            '• Check that your mobile internet is ON.\n'
            '• Make sure your Google Apps Script relay handles `imageBase64` (or add a free Gemini API key in settings).\n'
            '• Meanwhile, you can also type the main formula or equation below and I will solve it right away!',
        engineLabel: 'Photo Scan Helper',
      );
    }

    // LAYER 3: Built-in Instant Math Solver
    final String? mathSolution = _LocalMathSolver.trySolve(question);
    if (mathSolution != null) {
      return _AiDoubtReply(
        text: mathSolution,
        engineLabel: 'Instant Math Solver',
      );
    }

    // Friendly greeting check
    final String? greetingReply = _tryFriendlyGreetingReply(
      question: question,
      studentName: studentName,
      subject: subject,
    );
    if (greetingReply != null) {
      return _AiDoubtReply(
        text: greetingReply,
        engineLabel: 'StudyPrep AI Tutor',
      );
    }

    // LAYER 4: Context-Aware Key-Free Live Mobile Internet Tutor
    final _WebTutorResult webResult = await _askLiveInternetKnowledgeTutor(
      question: question,
      subject: subject,
      mode: mode,
      history: history,
    );
    if (webResult.answer != null && webResult.answer!.trim().isNotEmpty) {
      return _AiDoubtReply(
        text: webResult.answer!.trim(),
        engineLabel: 'Live Internet Tutor (Key-Free)',
      );
    }

    if (webResult.noInternet) {
      return const _AiDoubtReply(
        text:
            'Your tablet appears to be offline right now.\n\n'
            '**Quick checks:**\n'
            '• Turn ON mobile data or Wi-Fi and try again.\n'
            '• Offline Math Solver still works anytime (e.g., *"solve 3x + 7 = 22"*).',
        engineLabel: 'Offline Helper',
      );
    }

    return _AiDoubtReply(
      text:
          'I couldn\'t find an exact encyclopedia match for **"$question"**.\n\n'
          '**Try one of these:**\n'
          '• Include the main topic name (e.g., *"Gauss\'s Law applications"*, *"Photosynthesis steps"*, *"Newton\'s Second Law"*).\n'
          '• To unlock full conversational AI answers for any open-ended question, make sure your Google Apps Script is deployed as a **New version** with `GEMINI_API_KEY` saved in Script Properties.',
      engineLabel: 'Live Internet Tutor (Key-Free)',
    );
  }

  // ---- LAYER 1: CLOUD AI RELAY ----

  static Future<String?> _askViaCloudRelay({
    required String question,
    required String subject,
    required String mode,
    required String studentName,
    required String studentClass,
    required String targetExam,
    required List<Map<String, String>> history,
    String? imageBase64,
    String imageMimeType = 'image/jpeg',
  }) async {
    if (!StudentSyncService.isConfigured) return null;
    final String url = StudentSyncService.webAppUrl.trim();
    if (url.isEmpty || url.endsWith('/dev')) return null;

    final Map<String, dynamic> payload = {
      'action': 'ask_doubt',
      'question': question,
      'subject': subject,
      'mode': mode,
      'studentName': studentName,
      'studentClass': studentClass,
      'targetExam': targetExam,
      'history': history,
      if (imageBase64 != null && imageBase64.trim().isNotEmpty) ...{
        'imageBase64': imageBase64.trim(),
        'imageMimeType': imageMimeType,
      },
    };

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
          await req.close().timeout(const Duration(seconds: 35));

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
      if (decoded is Map && decoded['status'] == 'ok') {
        final String ans = (decoded['answer'] ?? '').toString().trim();
        if (ans.isNotEmpty) return ans;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  // ---- LAYER 2: DIRECT GEMINI AI ----

  static Future<String?> _askDirectGemini({
    required String apiKey,
    required String question,
    required String subject,
    required String mode,
    required String studentName,
    required String studentClass,
    required String targetExam,
    required List<Map<String, String>> history,
    String? imageBase64,
    String imageMimeType = 'image/jpeg',
  }) async {
    final String classLine =
        studentClass.isNotEmpty ? studentClass : 'High School / Exam Aspirant';
    final String modeInstruction = _instructionForMode(mode);

    final StringBuffer convo = StringBuffer();
    if (history.isNotEmpty) {
      convo.writeln('Recent conversation context:');
      for (final Map<String, String> turn in history) {
        convo.writeln(
          '${turn['role'] == 'user' ? 'Student' : 'Tutor'}: ${turn['text']}',
        );
      }
      convo.writeln();
    }

    final String prompt = '''
You are StudyPrep Doubt AI, a warm, crystal-clear, expert tutor helping $studentName ($classLine, preparing for $targetExam).
Subject Focus: $subject
Requested Style: $mode ($modeInstruction)

$convo
Student's Doubt:
$question

Formatting Rules:
- Be accurate, encouraging, and directly answer the doubt with zero fluff.
- Use **bold** for key terms/headings and clean bullet points (•) or numbered steps (1., 2., 3.).
- Keep equations readable in plain Unicode text (e.g., F = ma, E = mc², ∫, Δ, →, √).
- End with a short 1-line **Exam Tip** or **Quick Check**.
''';

    for (final String model in _preferredModels) {
      final HttpClient client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 20);
      try {
        final Uri uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
        );
        final HttpClientRequest req = await client.postUrl(uri);
        req.headers.contentType = ContentType.json;
        req.write(
          jsonEncode({
            'contents': [
              {
                'role': 'user',
                'parts': [
                  {'text': prompt},
                  if (imageBase64 != null && imageBase64.trim().isNotEmpty)
                    {
                      'inlineData': {
                        'mimeType': imageMimeType,
                        'data': imageBase64.trim(),
                      }
                    },
                ]
              }
            ],
            'generationConfig': {
              'temperature': 0.35,
            },
          }),
        );

        final HttpClientResponse res =
            await req.close().timeout(const Duration(seconds: 35));
        if (res.statusCode != 200) continue;
        final String body = await res.transform(utf8.decoder).join();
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
        final String answer = buf.toString().trim();
        if (answer.isNotEmpty) return answer;
      } catch (_) {
        continue;
      } finally {
        client.close(force: true);
      }
    }
    return null;
  }

  static String _instructionForMode(String mode) {
    switch (mode) {
      case 'Explain Simply':
        return 'Explain like I am learning it for the first time using an easy everyday analogy.';
      case 'Exam Answer':
        return 'Write a crisp, high-scoring board/exam answer with definition, key points, and conclusion.';
      case 'Formula & Trick':
        return 'List the core formulas, SI units, memory tricks, and common exam traps to avoid.';
      case 'Practice MCQs':
        return 'Give a 2-line concept recap followed by 3 exam-style MCQs with answers & short explanations at the bottom.';
      default:
        return 'Break down the explanation step-by-step clearly with a worked example.';
    }
  }

  // ---- LAYER 4: CONTEXT-AWARE KEY-FREE LIVE INTERNET TUTOR ----

  static Future<_WebTutorResult> _askLiveInternetKnowledgeTutor({
    required String question,
    required String subject,
    required String mode,
    required List<Map<String, String>> history,
  }) async {
    final String lower = question.trim().toLowerCase();

    // Detect follow-up intent (long/detailed, simpler, example, quiz/MCQ, formula)
    final bool wantsLong = RegExp(
      r'\b(long|detail|detailed|deep|full|elaborate|more|briefly explain all|complete|expand|lengthy)\b',
    ).hasMatch(lower);
    final bool wantsSimple = RegExp(
      r'\b(simple|simpler|easy|easier|short|shortly|brief|analogy|kid|basic)\b',
    ).hasMatch(lower);
    final bool wantsQuiz = mode == 'Practice MCQs' ||
        RegExp(r'\b(quiz|mcq|mcqs|test me|practice question|questions)\b')
            .hasMatch(lower);
    final bool wantsExample =
        RegExp(r'\b(example|examples|application|applications|worked)\b')
            .hasMatch(lower);
    final bool wantsFormula = mode == 'Formula & Trick' ||
        RegExp(r'\b(formula|formulas|equation|equations|unit|units|trick)\b')
            .hasMatch(lower);

    // Resolve actual topic: if user asked a follow-up ("explain in long", "quiz me", etc.),
    // pull the topic automatically from the previous turn!
    String topicQuery = _extractTopicQuery(question);
    final bool looksLikeFollowUp = _isFollowUpQuery(question, topicQuery);

    if (looksLikeFollowUp) {
      final String? prevTopic = _extractPreviousTopicFromHistory(history);
      if (prevTopic != null && prevTopic.isNotEmpty) {
        topicQuery = prevTopic;
      }
    }

    if (topicQuery.isEmpty) {
      return const _WebTutorResult(answer: null, noInternet: false);
    }

    // If student requested Practice MCQs / "Quiz me", generate real live MCQs directly!
    if (wantsQuiz) {
      final List<QuizQuestion> mcqs =
          await KeylessWebEngine.generateQuizFromLiveInternet(
        subject: subject == 'General' ? '' : subject,
        chapter: topicQuery,
        subtopicsInput: '',
        targetCount: 3,
        rng: Random(),
      );
      if (mcqs.isNotEmpty) {
        final StringBuffer quizBuf = StringBuffer();
        quizBuf.writeln('**Practice MCQs on $topicQuery**');
        quizBuf.writeln();
        for (int i = 0; i < mcqs.length; i++) {
          final QuizQuestion q = mcqs[i];
          quizBuf.writeln('**Q${i + 1}.** ${q.question}');
          for (int opt = 0; opt < q.options.length; opt++) {
            final String letter = String.fromCharCode(65 + opt);
            quizBuf.writeln('   $letter) ${q.options[opt]}');
          }
          quizBuf.writeln();
        }
        quizBuf.writeln('**Answer Key & Explanations:**');
        for (int i = 0; i < mcqs.length; i++) {
          final QuizQuestion q = mcqs[i];
          final String ansLetter = String.fromCharCode(65 + q.correctIndex);
          quizBuf.writeln(
            '• **Q${i + 1} → $ansLetter (${q.options[q.correctIndex]}):** ${q.explanation}',
          );
        }
        return _WebTutorResult(answer: quizBuf.toString(), noInternet: false);
      }
    }

    // Search Wikipedia for the exact academic concept
    final List<String> searchQueries = [
      if (subject != 'General' &&
          !topicQuery.toLowerCase().contains(subject.toLowerCase()))
        '$topicQuery $subject',
      topicQuery,
    ];

    bool hadNetworkFailure = false;
    String? bestTitle;
    for (final String q in searchQueries) {
      final _JsonFetchResult res = await _searchWikipedia(q);
      if (res.networkError) hadNetworkFailure = true;
      final dynamic qObj = res.data?['query'];
      final List<dynamic> list =
          qObj is Map ? (qObj['search'] as List<dynamic>? ?? []) : [];
      final List<String> titles = list
          .whereType<Map>()
          .map((m) => (m['title'] ?? '').toString().trim())
          .where((t) => t.isNotEmpty)
          .toList();
      if (titles.isNotEmpty) {
        bestTitle = titles.first;
        break;
      }
    }

    // Fetch FULL multi-section plain-text extract (NO exintro flag!)
    List<_ArticleSection> sections = [];
    if (bestTitle != null) {
      final _JsonFetchResult extRes = await _fetchFullWikipediaExtract(bestTitle);
      if (extRes.networkError) hadNetworkFailure = true;
      final dynamic qObj = extRes.data?['query'];
      final dynamic pages = qObj is Map ? qObj['pages'] : null;
      if (pages is Map && pages.isNotEmpty) {
        final dynamic firstPage = pages.values.first;
        if (firstPage is Map) {
          final String rawExtract = (firstPage['extract'] ?? '').toString();
          if (rawExtract.trim().isNotEmpty) {
            sections = _parseArticleSections(rawExtract);
          }
        }
      }
    }

    // Secondary fallback: DuckDuckGo Instant Answer
    String ddgAbstract = '';
    if (sections.isEmpty) {
      final _JsonFetchResult ddgRes = await _fetchDuckDuckGo(topicQuery);
      if (ddgRes.networkError) hadNetworkFailure = true;
      ddgAbstract = (ddgRes.data?['AbstractText'] ?? '').toString().trim();
    }

    if (sections.isEmpty && ddgAbstract.isEmpty) {
      return _WebTutorResult(
        answer: null,
        noInternet: hadNetworkFailure,
      );
    }

    final String heading = bestTitle ?? topicQuery;
    final StringBuffer out = StringBuffer();

    // Format answer cleanly based on student's requested depth & style!
    if (sections.isEmpty) {
      out.writeln('**$heading** ($subject • $mode)');
      out.writeln();
      out.writeln(ddgAbstract);
      return _WebTutorResult(answer: out.toString(), noInternet: false);
    }

    final _ArticleSection intro = sections.first;
    final List<_ArticleSection> bodySections = sections.length > 1
        ? sections.sublist(1)
        : <_ArticleSection>[];

    if (wantsLong || mode == 'Exam Answer') {
      // FULL LONG-FORM EXPLANATION (Multiple real sections!)
      out.writeln('**$heading — Detailed Study Guide** ($subject)');
      out.writeln();
      out.writeln('**1. Overview & Definition**');
      for (final String para in intro.paragraphs.take(2)) {
        out.writeln(para);
        out.writeln();
      }

      int secNum = 2;
      for (final _ArticleSection sec in bodySections.take(5)) {
        out.writeln('**${secNum++}. ${sec.heading}**');
        for (final String para in sec.paragraphs.take(2)) {
          out.writeln('• $para');
        }
        out.writeln();
      }

      out.writeln(
        '**Exam Writing Tip:** For long-answer marks on **$heading**, structure your answer with the definition first, then key mathematical/conceptual laws, followed by 1–2 clear applications.',
      );
    } else if (wantsFormula) {
      // FORMULA & MATHEMATICAL FORM FOCUS
      out.writeln('**$heading — Key Equations & Principles** ($subject)');
      out.writeln();
      if (intro.paragraphs.isNotEmpty) {
        out.writeln(intro.paragraphs.first);
        out.writeln();
      }
      final List<_ArticleSection> mathSecs = bodySections.where((s) {
        final String h = s.heading.toLowerCase();
        return h.contains('form') ||
            h.contains('equation') ||
            h.contains('formula') ||
            h.contains('law') ||
            h.contains('math') ||
            h.contains('relation') ||
            h.contains('expression') ||
            h.contains('definition') ||
            h.contains('statement');
      }).toList();

      final List<_ArticleSection> chosen =
          mathSecs.isNotEmpty ? mathSecs : bodySections;
      for (final _ArticleSection sec in chosen.take(3)) {
        out.writeln('**${sec.heading}:**');
        for (final String p in sec.paragraphs.take(2)) {
          out.writeln('• $p');
        }
        out.writeln();
      }
      out.writeln(
        '**Memory Trick:** Note every symbol and its SI unit in **$heading** before solving numericals.',
      );
    } else if (wantsExample) {
      // APPLICATIONS & EXAMPLES FOCUS
      out.writeln('**$heading — Applications & Examples** ($subject)');
      out.writeln();
      final List<_ArticleSection> appSecs = bodySections.where((s) {
        final String h = s.heading.toLowerCase();
        return h.contains('application') ||
            h.contains('example') ||
            h.contains('use') ||
            h.contains('symmetry') ||
            h.contains('case') ||
            h.contains('effect');
      }).toList();

      final List<_ArticleSection> chosen =
          appSecs.isNotEmpty ? appSecs : bodySections;
      for (final _ArticleSection sec in chosen.take(3)) {
        out.writeln('**${sec.heading}:**');
        for (final String p in sec.paragraphs.take(2)) {
          out.writeln('• $p');
        }
        out.writeln();
      }
      if (chosen.isEmpty && intro.paragraphs.isNotEmpty) {
        out.writeln(intro.paragraphs.first);
        out.writeln();
      }
      out.writeln(
        '**Exam Tip:** Examiners love asking real-world applications of **$heading**—memorize at least 2 cases above!',
      );
    } else if (wantsSimple || mode == 'Explain Simply') {
      // CRISP & EASY EXPLANATION
      out.writeln('**$heading — Simple Explanation** ($subject)');
      out.writeln();
      if (intro.paragraphs.isNotEmpty) {
        out.writeln(intro.paragraphs.first);
      }
      if (bodySections.isNotEmpty) {
        out.writeln();
        out.writeln('**In Simple Points:**');
        for (final _ArticleSection sec in bodySections.take(3)) {
          if (sec.paragraphs.isNotEmpty) {
            final String firstSent = sec.paragraphs.first
                .split(RegExp(r'(?<=[.!?])\s+'))
                .first
                .trim();
            out.writeln('• **${sec.heading}:** $firstSent');
          }
        }
      }
      out.writeln();
      out.writeln(
        '**Study Tip:** Ask *"explain in long"* for a full detailed breakdown, or tap **Quiz me** to test yourself!',
      );
    } else {
      // BALANCED STEP-BY-STEP EXPLANATION
      out.writeln('**$heading** ($subject • $mode)');
      out.writeln();
      if (intro.paragraphs.isNotEmpty) {
        out.writeln(intro.paragraphs.first);
      }
      if (bodySections.isNotEmpty) {
        out.writeln();
        out.writeln('**Key Concepts Breakdown:**');
        int step = 1;
        for (final _ArticleSection sec in bodySections.take(3)) {
          if (sec.paragraphs.isNotEmpty) {
            final List<String> sents =
                sec.paragraphs.first.split(RegExp(r'(?<=[.!?])\s+'));
            final String snippet = sents.take(2).join(' ').trim();
            out.writeln('${step++}. **${sec.heading}:** $snippet');
          }
        }
      }
      out.writeln();
      out.writeln(
        '**Next Step:** Type *"explain in long"* for full notes, or tap a quick follow-up below!',
      );
    }

    return _WebTutorResult(answer: out.toString().trim(), noInternet: false);
  }

  static bool _isFollowUpQuery(String rawQuestion, String extractedTopic) {
    final String lower = rawQuestion.trim().toLowerCase();
    if (RegExp(
      r'\b(previous answer|this concept|on this|this topic|about it|explain it|more about|in long|in detail|in short|in brief|elaborate|simpler|easier|worked example|quiz me)\b',
    ).hasMatch(lower)) {
      return true;
    }
    // Check if stripping filler words leaves almost no real topic word
    final String stripped = extractedTopic
        .toLowerCase()
        .replaceAll(
          RegExp(
            r'\b(in|long|detail|detailed|short|brief|simple|simpler|words|easy|easier|more|full|complete|deep|deeply|elaborate|expand|please|me|it|this|that|previous|answer|concept|give|worked|example|examples|quiz|mcq|mcqs|quick|exam|level|formula|formulas|trick|tricks|1|2|3|one|two|three|with|an|everyday|analogy|even|step|by)\b',
          ),
          '',
        )
        .replaceAll(RegExp(r'[^a-z0-9]'), '')
        .trim();
    return stripped.length < 3;
  }

  static String? _extractPreviousTopicFromHistory(
    List<Map<String, String>> history,
  ) {
    // 1. Prefer the heading of the most recent AI answer (e.g., "**Gauss's law** (...)")
    for (int i = history.length - 1; i >= 0; i--) {
      final Map<String, String> turn = history[i];
      if (turn['role'] == 'assistant') {
        final String text = turn['text'] ?? '';
        final RegExpMatch? m = RegExp(r'^\*\*([^*]+)\*\*').firstMatch(text.trim());
        if (m != null) {
          String heading = m.group(1)!.trim();
          heading = heading
              .replaceAll(
                RegExp(
                  r'\s*[—\-]\s*(Detailed Study Guide|Simple Explanation|Key Equations.*|Applications.*)$',
                  caseSensitive: false,
                ),
                '',
              )
              .replaceFirst(
                RegExp(r'^Practice MCQs on\s+', caseSensitive: false),
                '',
              )
              .trim();
          if (heading.isNotEmpty &&
              !heading.toLowerCase().contains('quick checks') &&
              !heading.toLowerCase().contains('step-by-step')) {
            return heading;
          }
        }
      }
    }

    // 2. Fallback: look for the most recent user prompt that contained a real topic
    for (int i = history.length - 1; i >= 0; i--) {
      final Map<String, String> turn = history[i];
      if (turn['role'] == 'user') {
        final String raw = turn['text'] ?? '';
        final String candidate = _extractTopicQuery(raw);
        if (candidate.length >= 3 && !_isFollowUpQuery(raw, candidate)) {
          return candidate;
        }
      }
    }
    return null;
  }

  static String _extractTopicQuery(String raw) {
    String q = raw.trim();
    final List<RegExp> prefixes = [
      RegExp(
        r'^(please\s+)?(can you\s+)?(explain|define|describe|tell me about|what is|what are|who is|who was|how does|how do|why does|why do|write a note on|short note on|notes on|summary of|difference between|give me|give)\s+',
        caseSensitive: false,
      ),
      RegExp(
        r'\s+(in simple words|in detail|in long|in short|in brief|step by step|simply|with example|with an example|for exam|for board exams)$',
        caseSensitive: false,
      ),
    ];
    for (final RegExp rx in prefixes) {
      q = q.replaceAll(rx, '').trim();
    }
    q = q.replaceAll(RegExp(r'[?!.]+$'), '').trim();
    return q;
  }

  static List<_ArticleSection> _parseArticleSections(String raw) {
    final List<_ArticleSection> sections = [];
    String currentHeading = 'Overview';
    final List<String> currentParas = [];

    void flush() {
      if (currentParas.isNotEmpty &&
          !_skipSections.contains(currentHeading.toLowerCase())) {
        sections.add(
          _ArticleSection(
            heading: currentHeading,
            paragraphs: List<String>.from(currentParas),
          ),
        );
      }
      currentParas.clear();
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

      final String clean = line
          .replaceAll(RegExp(r'\[[^\]]*\]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      if (clean.length >= 38 && !clean.contains('{\\displaystyle')) {
        currentParas.add(clean);
      }
    }
    flush();
    return sections;
  }

  static String? _tryFriendlyGreetingReply({
    required String question,
    required String studentName,
    required String subject,
  }) {
    final String lower = question.trim().toLowerCase();
    if (RegExp(r'^(hi|hello|hey|namaste|good morning|good afternoon|good evening|hii+)\b')
            .hasMatch(lower) &&
        lower.length <= 24) {
      return 'Hello **$studentName**! 👋\n\n'
          'I am your dedicated **StudyPrep Doubt AI**. Ask me any doubt in **$subject** or any other subject:\n'
          '• **Concepts:** *"Explain Gauss\'s Law in simple words"*\n'
          '• **Follow-ups:** *"Explain in long"*, *"Give examples"*, *"Quiz me"*\n'
          '• **Math:** *"Solve 3x + 7 = 22"* or *"Calculate (45 * 12) + 36 / 4"*';
    }
    return null;
  }

  static Future<_JsonFetchResult> _getJson(Uri uri) async {
    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 12);
    try {
      final HttpClientRequest req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, _wikiUserAgent);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        return const _JsonFetchResult(data: null, networkError: false);
      }
      final String body = await res.transform(utf8.decoder).join();
      final dynamic decoded = jsonDecode(body);
      return _JsonFetchResult(
        data: decoded is Map<String, dynamic> ? decoded : null,
        networkError: false,
      );
    } on SocketException {
      return const _JsonFetchResult(data: null, networkError: true);
    } catch (_) {
      return const _JsonFetchResult(data: null, networkError: false);
    } finally {
      client.close(force: true);
    }
  }

  static Future<_JsonFetchResult> _fetchDuckDuckGo(String query) {
    final Uri uri = Uri.https('api.duckduckgo.com', '/', {
      'q': query,
      'format': 'json',
      'no_html': '1',
      'skip_disambig': '1',
    });
    return _getJson(uri);
  }

  static Future<_JsonFetchResult> _searchWikipedia(String query) {
    final Uri uri = Uri.https('en.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'list': 'search',
      'srsearch': query,
      'srlimit': '3',
      'format': 'json',
      'utf8': '1',
    });
    return _getJson(uri);
  }

  /// Fetches the FULL multi-section Wikipedia article (omitting `exintro` so all sections arrive!).
  static Future<_JsonFetchResult> _fetchFullWikipediaExtract(String title) {
    final Uri uri = Uri.https('en.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'prop': 'extracts',
      'explaintext': '1',
      'exchars': '7000',
      'titles': title,
      'format': 'json',
      'utf8': '1',
      'redirects': '1',
    });
    return _getJson(uri);
  }
}

class _JsonFetchResult {
  final Map<String, dynamic>? data;
  final bool networkError;
  const _JsonFetchResult({required this.data, required this.networkError});
}

class _WebTutorResult {
  final String? answer;
  final bool noInternet;
  const _WebTutorResult({required this.answer, required this.noInternet});
}

class _ArticleSection {
  final String heading;
  final List<String> paragraphs;
  const _ArticleSection({required this.heading, required this.paragraphs});
}

/// Built-in Offline Math & Linear Equation Solver.
class _LocalMathSolver {
  static String? trySolve(String input) {
    final String cleaned = input
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .trim();

    final RegExpMatch? lin = RegExp(
      r'([+-]?\d*\.?\d*)\s*x\s*([+-]\s*\d+\.?\d*)?\s*=\s*([+-]?\d+\.?\d*)',
      caseSensitive: false,
    ).firstMatch(cleaned.replaceAll(' ', ''));

    if (lin != null &&
        !cleaned.toLowerCase().contains('x^2') &&
        !cleaned.contains('x²')) {
      final String aStr = lin.group(1) ?? '1';
      final double a = (aStr.isEmpty || aStr == '+')
          ? 1.0
          : (aStr == '-' ? -1.0 : (double.tryParse(aStr) ?? 0.0));
      final double b = double.tryParse(lin.group(2) ?? '0') ?? 0.0;
      final double c = double.tryParse(lin.group(3) ?? '0') ?? 0.0;
      if (a != 0) {
        final double rhs = c - b;
        final double x = rhs / a;
        return '**Step-by-Step Linear Equation Solution**\n\n'
            'Given: `${lin.group(0)}`\n'
            '1. Move constant term to the right side: `${_fmt(a)}x = ${_fmt(c)} - (${_fmt(b)}) = ${_fmt(rhs)}`\n'
            '2. Divide both sides by `${_fmt(a)}`: `x = ${_fmt(rhs)} / ${_fmt(a)}`\n\n'
            '**Final Answer:** `x = ${_fmt(x)}`';
      }
    }

    final String exprCandidate = cleaned
        .replaceFirst(
          RegExp(r'^(calculate|compute|evaluate|solve|what is)\s+',
              caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'[?=]+$'), '')
        .trim();

    if (RegExp(r'^[\d\.\+\-\*\/\(\)\^\s]+$').hasMatch(exprCandidate) &&
        RegExp(r'[\+\-\*\/\^]').hasMatch(exprCandidate)) {
      try {
        final double val = _ExprParser(exprCandidate).parse();
        if (val.isFinite) {
          return '**Instant Calculation Result**\n\n'
              'Expression: `$exprCandidate`\n'
              '• Follow **BODMAS / PEMDAS** order (Brackets → Powers → Division/Multiplication → Addition/Subtraction).\n\n'
              '**Final Answer:** `${_fmt(val)}`';
        }
      } catch (_) {}
    }

    return null;
  }

  static String _fmt(double n) {
    if ((n - n.roundToDouble()).abs() < 1e-9) {
      return n.round().toString();
    }
    return double.parse(n.toStringAsFixed(4)).toString();
  }
}

class _ExprParser {
  final String _src;
  int _pos = 0;

  _ExprParser(String input) : _src = input.replaceAll(' ', '');

  double parse() {
    final double v = _parseAddSub();
    if (_pos < _src.length) throw const FormatException('Unexpected char');
    return v;
  }

  double _parseAddSub() {
    double left = _parseMulDiv();
    while (_pos < _src.length && (_src[_pos] == '+' || _src[_pos] == '-')) {
      final String op = _src[_pos++];
      final double right = _parseMulDiv();
      left = op == '+' ? left + right : left - right;
    }
    return left;
  }

  double _parseMulDiv() {
    double left = _parsePower();
    while (_pos < _src.length && (_src[_pos] == '*' || _src[_pos] == '/')) {
      final String op = _src[_pos++];
      final double right = _parsePower();
      if (op == '/' && right == 0) throw const FormatException('Div by zero');
      left = op == '*' ? left * right : left / right;
    }
    return left;
  }

  double _parsePower() {
    double base = _parseUnary();
    if (_pos < _src.length && _src[_pos] == '^') {
      _pos++;
      final double exp = _parsePower();
      return pow(base, exp).toDouble();
    }
    return base;
  }

  double _parseUnary() {
    if (_pos < _src.length && _src[_pos] == '-') {
      _pos++;
      return -_parseUnary();
    }
    if (_pos < _src.length && _src[_pos] == '+') {
      _pos++;
      return _parseUnary();
    }
    if (_pos < _src.length && _src[_pos] == '(') {
      _pos++;
      final double v = _parseAddSub();
      if (_pos >= _src.length || _src[_pos] != ')') {
        throw const FormatException('Missing )');
      }
      _pos++;
      return v;
    }
    final int start = _pos;
    while (_pos < _src.length && RegExp(r'[\d\.]').hasMatch(_src[_pos])) {
      _pos++;
    }
    if (start == _pos) throw const FormatException('Expected number');
    return double.parse(_src.substring(start, _pos));
  }
}
