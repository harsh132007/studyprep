import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/assessment_models.dart';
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

  const DoubtMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.subject,
    required this.mode,
    required this.engineLabel,
    required this.timestampMillis,
    this.isBookmarked = false,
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

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
        _messages = decoded
            .whereType<Map>()
            .map((m) => DoubtMessage.fromJson(Map<String, dynamic>.from(m)))
            .toList();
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
  }) async {
    final String cleanQ = question.trim();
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
    );

    // Grab recent conversation turns for natural follow-up context
    final List<Map<String, String>> recentHistory = _messages
        .where((m) => m.text.trim().isNotEmpty)
        .toList()
        .reversed
        .take(6)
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
/// 3) Built-in Math Evaluator + Live Mobile Internet Knowledge Tutor (DuckDuckGo + Wikipedia)
class _DoubtAiEngine {
  static const List<String> _preferredModels = [
    'gemini-3.5-flash-lite',
    'gemini-3.8-flash',
    'gemini-4-hydrogen',
    'gemini-3.6-flash',
  ];

  static const String _wikiUserAgent =
      'StudyPrepAndroidApp/1.0 (https://github.com/studyprep; Student Doubt Tutor)';

  static Future<_AiDoubtReply> resolveDoubt({
    required String question,
    required String subject,
    required String mode,
    required String studentName,
    required String studentClass,
    required String targetExam,
    required List<Map<String, String>> history,
    required String personalApiKey,
  }) async {
    // LAYER 1: Cloud AI Relay (Zero API key needed on student devices!)
    final String? relayAnswer = await _askViaCloudRelay(
      question: question,
      subject: subject,
      mode: mode,
      studentName: studentName,
      studentClass: studentClass,
      targetExam: targetExam,
      history: history,
    );
    if (relayAnswer != null && relayAnswer.trim().isNotEmpty) {
      return _AiDoubtReply(
        text: relayAnswer.trim(),
        engineLabel: 'StudyPrep Cloud AI',
      );
    }

    // LAYER 2: Optional Personal Gemini Key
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
      );
      if (geminiAnswer != null && geminiAnswer.trim().isNotEmpty) {
        return _AiDoubtReply(
          text: geminiAnswer.trim(),
          engineLabel: 'Gemini AI Tutor',
        );
      }
    }

    // LAYER 3: Built-in Math Solver + Keyless Live Mobile Internet Tutor
    final String? mathSolution = _LocalMathSolver.trySolve(question);
    if (mathSolution != null) {
      return _AiDoubtReply(
        text: mathSolution,
        engineLabel: 'Instant Math Solver',
      );
    }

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

    final String? webAnswer = await _askLiveInternetKnowledgeTutor(
      question: question,
      subject: subject,
      mode: mode,
    );
    if (webAnswer != null && webAnswer.trim().isNotEmpty) {
      return _AiDoubtReply(
        text: webAnswer.trim(),
        engineLabel: 'Live Internet Tutor (Key-Free)',
      );
    }

    return const _AiDoubtReply(
      text:
          'I could not reach the internet right now to look up this doubt.\n\n'
          '**Quick checks:**\n'
          '• Make sure mobile data or Wi-Fi is turned ON.\n'
          '• Try phrasing your doubt with the main topic keyword (e.g., *"Gauss Law"*, *"Mitosis vs Meiosis"*, or *"solve 3x + 7 = 22"*).\n'
          '• For full conversational AI tutoring on any complex numerical, deploy the `ask_doubt` update in your Google Apps Script.',
      engineLabel: 'Offline Helper',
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
                  {'text': prompt}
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

  // ---- LAYER 3: KEYLESS LIVE MOBILE INTERNET TUTOR ----

  static Future<String?> _askLiveInternetKnowledgeTutor({
    required String question,
    required String subject,
    required String mode,
  }) async {
    final String coreQuery = _extractTopicQuery(question);
    if (coreQuery.isEmpty) return null;

    // 1. Try DuckDuckGo Instant Answer API (free, no key)
    final Map<String, dynamic>? ddg = await _fetchDuckDuckGo(coreQuery);
    final String ddgAbstract = (ddg?['AbstractText'] ?? '').toString().trim();
    final String ddgHeading = (ddg?['Heading'] ?? '').toString().trim();

    // 2. Search Wikipedia for the exact academic concept
    final List<String> searchQueries = [
      if (subject != 'General' &&
          !coreQuery.toLowerCase().contains(subject.toLowerCase()))
        '$coreQuery $subject',
      coreQuery,
    ];

    String? bestTitle;
    for (final String q in searchQueries) {
      final List<String> titles = await _searchWikipedia(q);
      if (titles.isNotEmpty) {
        bestTitle = titles.first;
        break;
      }
    }

    String wikiIntro = '';
    List<String> keyPoints = [];
    if (bestTitle != null) {
      final String? extract = await _fetchWikipediaExtract(bestTitle);
      if (extract != null && extract.trim().isNotEmpty) {
        final List<String> paragraphs = extract
            .split('\n')
            .map((p) => p.replaceAll(RegExp(r'\[[^\]]*\]'), '').trim())
            .where((p) => p.length > 40 && !p.startsWith('=='))
            .toList();
        if (paragraphs.isNotEmpty) {
          wikiIntro = paragraphs.first;
          for (final String para in paragraphs.skip(1).take(4)) {
            final List<String> sents = para.split(RegExp(r'(?<=[.!?])\s+'));
            if (sents.isNotEmpty && sents.first.length >= 35) {
              keyPoints.add(sents.first.trim());
            }
          }
        }
      }
    }

    if (ddgAbstract.isEmpty && wikiIntro.isEmpty) return null;

    final String heading = bestTitle ?? (ddgHeading.isNotEmpty ? ddgHeading : coreQuery);
    final String mainSummary = wikiIntro.isNotEmpty ? wikiIntro : ddgAbstract;

    final StringBuffer out = StringBuffer();
    out.writeln('**$heading** ($subject • $mode)');
    out.writeln();
    out.writeln(mainSummary);

    if (keyPoints.isNotEmpty) {
      out.writeln();
      out.writeln('**Key Points to Remember:**');
      for (final String pt in keyPoints.take(4)) {
        out.writeln('• $pt');
      }
    }

    out.writeln();
    if (mode == 'Exam Answer') {
      out.writeln(
        '**Exam Writing Tip:** Start with the clear 2-line definition above, then present the key points as numbered bullets with a labeled diagram or formula if applicable.',
      );
    } else if (mode == 'Formula & Trick') {
      out.writeln(
        '**Revision Tip:** Write down the core relationship and units from "$heading" on a flashcard and test yourself without looking after 10 minutes.',
      );
    } else {
      out.writeln(
        '**Study Tip:** Try explaining "$heading" aloud in 2 simple sentences—or tap **Quiz me** below to test your understanding!',
      );
    }

    return out.toString().trim();
  }

  static String _extractTopicQuery(String raw) {
    String q = raw.trim();
    final List<RegExp> prefixes = [
      RegExp(r'^(please\s+)?(can you\s+)?(explain|define|describe|tell me about|what is|what are|who is|who was|how does|how do|why does|why do|write a note on|short note on|notes on|summary of|difference between)\s+',
          caseSensitive: false),
      RegExp(r'^(in\s+simple\s+words|step\s+by\s+step|simply)\s*',
          caseSensitive: false),
    ];
    for (final RegExp rx in prefixes) {
      q = q.replaceFirst(rx, '');
    }
    q = q.replaceAll(RegExp(r'[?!.]+$'), '').trim();
    return q.isEmpty ? raw.trim() : q;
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
          '• **Concepts:** *"Explain Gauss\'s Law step by step"*\n'
          '• **Comparisons:** *"Difference between Mitosis and Meiosis"*\n'
          '• **Math:** *"Solve 3x + 7 = 22"* or *"Calculate (45 * 12) + 36 / 4"*\n'
          '• **Exam Prep:** Switch modes above for **Exam Answers**, **Formulas**, or **Practice MCQs**!';
    }
    return null;
  }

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

  static Future<Map<String, dynamic>?> _fetchDuckDuckGo(String query) {
    final Uri uri = Uri.https('api.duckduckgo.com', '/', {
      'q': query,
      'format': 'json',
      'no_html': '1',
      'skip_disambig': '1',
    });
    return _getJson(uri);
  }

  static Future<List<String>> _searchWikipedia(String query) async {
    final Uri uri = Uri.https('en.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'list': 'search',
      'srsearch': query,
      'srlimit': '3',
      'format': 'json',
      'utf8': '1',
    });
    final Map<String, dynamic>? json = await _getJson(uri);
    final dynamic qObj = json?['query'];
    final List<dynamic> list =
        qObj is Map ? (qObj['search'] as List<dynamic>? ?? []) : [];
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
      'exintro': '0',
      'exchars': '2400',
      'titles': title,
      'format': 'json',
      'utf8': '1',
      'redirects': '1',
    });
    final Map<String, dynamic>? json = await _getJson(uri);
    final dynamic qObj = json?['query'];
    final dynamic pages = qObj is Map ? qObj['pages'] : null;
    if (pages is! Map || pages.isEmpty) return null;
    final dynamic firstPage = pages.values.first;
    if (firstPage is Map) {
      return (firstPage['extract'] ?? '').toString();
    }
    return null;
  }
}

/// Built-in Offline Math & Linear/Quadratic Equation Solver for instant step-by-step math answers.
class _LocalMathSolver {
  static String? trySolve(String input) {
    final String cleaned = input
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .trim();

    // 1. Check simple linear equation: ax + b = c (e.g., "solve 3x + 7 = 22")
    final RegExpMatch? lin = RegExp(
      r'([+-]?\d*\.?\d*)\s*x\s*([+-]\s*\d+\.?\d*)?\s*=\s*([+-]?\d+\.?\d*)',
      caseSensitive: false,
    ).firstMatch(cleaned.replaceAll(' ', ''));

    if (lin != null && !cleaned.toLowerCase().contains('x^2') && !cleaned.contains('x²')) {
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
            '1. Move constant term to the right side: `${_fmt(a)}x =${_fmt(c)} - (${_fmt(b)}) =${_fmt(rhs)}`\n'
            '2. Divide both sides by `${_fmt(a)}`: `x = ${_fmt(rhs)} / ${_fmt(a)}`\n\n' '**Final Answer:** `x = ${_fmt(x)}`';
      }
    }

    // 2. Check pure arithmetic expression (e.g., "(25 * 4) + 18 / 3" or "calculate 12^2 + 5")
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
              'Expression: `$exprCandidate`\n' '• Follow **BODMAS / PEMDAS** order (Brackets → Powers → Division/Multiplication → Addition/Subtraction).\n\n' '**Final Answer:** `${_fmt(val)}`';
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
    while (_pos < _src.length &&
        (RegExp(r'[\d\.]').hasMatch(_src[_pos]))) {
      _pos++;
    }
    if (start == _pos) throw const FormatException('Expected number');
    return double.parse(_src.substring(start, _pos));
  }
}
