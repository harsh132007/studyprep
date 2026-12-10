import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'syllabus_models.dart';

enum PaperCategory { pyq, samplePaper, customMock }

enum PaperStatus { notAttempted, inProgress, solved }

/// Section breakdown inside an official board exam paper blueprint.
class PaperSectionSpec {
  final String sectionName;
  final String questionType;
  final int questionCount;
  final int marksEach;
  final int suggestedMinutes;

  const PaperSectionSpec({
    required this.sectionName,
    required this.questionType,
    required this.questionCount,
    required this.marksEach,
    required this.suggestedMinutes,
  });

  int get totalMarks => questionCount * marksEach;
}

/// Official exam pattern metadata for a Board + Subject combination.
class BoardPaperBlueprint {
  final int maxMarks;
  final int durationMinutes;
  final int readingMinutes;
  final List<PaperSectionSpec> sections;

  const BoardPaperBlueprint({
    required this.maxMarks,
    this.durationMinutes = 180,
    this.readingMinutes = 15,
    required this.sections,
  });
}

/// Verified official board academic archive portal reference.
class BoardOfficialPortal {
  final String boardName;
  final String portalLabel;
  final String url;
  final String tip;

  const BoardOfficialPortal({
    required this.boardName,
    required this.portalLabel,
    required this.url,
    required this.tip,
  });
}

/// Curated high-yield recurring board exam question with marking-scheme key points.
class HighYieldBoardQuestion {
  final String id;
  final String subject;
  final String studentClass;
  final String chapter;
  final int marks;
  final String frequencyTag; // Most Repeated | Derivation Must | Case Study | Numerical
  final String question;
  final String markingSchemePoints;

  const HighYieldBoardQuestion({
    required this.id,
    required this.subject,
    required this.studentClass,
    required this.chapter,
    required this.marks,
    required this.frequencyTag,
    required this.question,
    required this.markingSchemePoints,
  });
}

/// Persistent attempt & progress record for one Past-10-Year PYQ or Sample Paper.
class BoardPaperEntry {
  final String id;
  final String board;
  final String studentClass;
  final String subject;
  final PaperCategory category;
  final int year; // 2016..2025 for PYQs, 2026 for Latest Sample Papers
  final String title;
  final String subtitle;
  final int maxMarks;
  final int durationMinutes;
  final bool isCustom;

  PaperStatus status;
  int? marksObtained;
  int timeTakenMinutes;
  int sillyMistakes;
  int conceptualGaps;
  String weakChaptersNote;
  String customPdfUrl;
  bool isBookmarked;
  int solvedAtMillis;

  BoardPaperEntry({
    required this.id,
    required this.board,
    required this.studentClass,
    required this.subject,
    required this.category,
    required this.year,
    required this.title,
    required this.subtitle,
    required this.maxMarks,
    this.durationMinutes = 180,
    this.isCustom = false,
    this.status = PaperStatus.notAttempted,
    this.marksObtained,
    this.timeTakenMinutes = 0,
    this.sillyMistakes = 0,
    this.conceptualGaps = 0,
    this.weakChaptersNote = '',
    this.customPdfUrl = '',
    this.isBookmarked = false,
    this.solvedAtMillis = 0,
  });

  double? get percentage {
    if (marksObtained == null || maxMarks <= 0) return null;
    return ((marksObtained! / maxMarks) * 100.0).clamp(0.0, 100.0);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'board': board,
        'studentClass': studentClass,
        'subject': subject,
        'category': category.index,
        'year': year,
        'title': title,
        'subtitle': subtitle,
        'maxMarks': maxMarks,
        'durationMinutes': durationMinutes,
        'isCustom': isCustom,
        'status': status.index,
        'marksObtained': marksObtained,
        'timeTakenMinutes': timeTakenMinutes,
        'sillyMistakes': sillyMistakes,
        'conceptualGaps': conceptualGaps,
        'weakChaptersNote': weakChaptersNote,
        'customPdfUrl': customPdfUrl,
        'isBookmarked': isBookmarked,
        'solvedAtMillis': solvedAtMillis,
      };

  factory BoardPaperEntry.fromJson(Map<String, dynamic> json) {
    final int catIdx = (json['category'] as num?)?.toInt() ?? 0;
    final int stIdx = (json['status'] as num?)?.toInt() ?? 0;
    return BoardPaperEntry(
      id: (json['id'] ?? '').toString(),
      board: (json['board'] ?? 'CBSE').toString(),
      studentClass: (json['studentClass'] ?? 'Class 12').toString(),
      subject: (json['subject'] ?? 'Physics').toString(),
      category: PaperCategory
          .values[catIdx.clamp(0, PaperCategory.values.length - 1)],
      year: (json['year'] as num?)?.toInt() ?? 2025,
      title: (json['title'] ?? 'Board Paper').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      maxMarks: ((json['maxMarks'] as num?)?.toInt() ?? 70).clamp(10, 200),
      durationMinutes:
          ((json['durationMinutes'] as num?)?.toInt() ?? 180).clamp(30, 300),
      isCustom: json['isCustom'] == true,
      status:
          PaperStatus.values[stIdx.clamp(0, PaperStatus.values.length - 1)],
      marksObtained: (json['marksObtained'] as num?)?.toInt(),
      timeTakenMinutes: (json['timeTakenMinutes'] as num?)?.toInt() ?? 0,
      sillyMistakes: (json['sillyMistakes'] as num?)?.toInt() ?? 0,
      conceptualGaps: (json['conceptualGaps'] as num?)?.toInt() ?? 0,
      weakChaptersNote: (json['weakChaptersNote'] ?? '').toString(),
      customPdfUrl: (json['customPdfUrl'] ?? '').toString(),
      isBookmarked: json['isBookmarked'] == true,
      solvedAtMillis: (json['solvedAtMillis'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Persistent singleton controller for Board Past-10-Year PYQs & Sample Papers.
/// Uses `sp_` storage prefix so it is automatically included in 1-Tap Backup!
class BoardPapersController extends ChangeNotifier {
  BoardPapersController._();
  static final BoardPapersController instance = BoardPapersController._();

  static const String _storageKey = 'sp_board_papers_vault_v1';

  bool _loaded = false;
  String selectedBoard = 'CBSE';
  String selectedClass = 'Class 12';

  /// Progress map keyed by paper ID for built-in 10-year PYQs & Sample Papers.
  final Map<String, BoardPaperEntry> _savedEntries = {};

  /// Extra custom Pre-Board / Coaching papers created by the student.
  final List<BoardPaperEntry> _customPapers = [];

  /// Practiced IDs from the High-Yield Repeated PYQ Bank.
  final Set<String> _practicedQuestionIds = {};

  bool get isLoaded => _loaded;

  Future<void> ensureLoaded({bool forceReload = false}) async {
    if (_loaded && !forceReload) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final Map<String, dynamic> decoded =
            jsonDecode(raw) as Map<String, dynamic>;
        selectedBoard = (decoded['selectedBoard'] ?? 'CBSE').toString();
        selectedClass = (decoded['selectedClass'] ?? 'Class 12').toString();

        _savedEntries.clear();
        final dynamic rawMap = decoded['savedEntries'];
        if (rawMap is Map) {
          rawMap.forEach((k, v) {
            if (v is Map) {
              _savedEntries[k.toString()] =
                  BoardPaperEntry.fromJson(Map<String, dynamic>.from(v));
            }
          });
        }

        _customPapers.clear();
        final List<dynamic> rawCustom =
            decoded['customPapers'] as List<dynamic>? ?? [];
        for (final dynamic item in rawCustom) {
          if (item is Map) {
            _customPapers
                .add(BoardPaperEntry.fromJson(Map<String, dynamic>.from(item)));
          }
        }

        _practicedQuestionIds.clear();
        final List<dynamic> rawPracticed =
            decoded['practicedQuestionIds'] as List<dynamic>? ?? [];
        for (final dynamic qId in rawPracticed) {
          _practicedQuestionIds.add(qId.toString());
        }
      }
    } catch (_) {}
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, dynamic> serializedMap = {};
      _savedEntries.forEach((k, v) => serializedMap[k] = v.toJson());

      await prefs.setString(
        _storageKey,
        jsonEncode({
          'selectedBoard': selectedBoard,
          'selectedClass': selectedClass,
          'savedEntries': serializedMap,
          'customPapers': _customPapers.map((e) => e.toJson()).toList(),
          'practicedQuestionIds': _practicedQuestionIds.toList(),
        }),
      );
    } catch (_) {}
  }

  void setBoardAndClass({String? board, String? studentClass}) {
    if (board != null && board.trim().isNotEmpty) selectedBoard = board.trim();
    if (studentClass != null && studentClass.trim().isNotEmpty) {
      selectedClass = studentClass.trim();
    }
    notifyListeners();
    _save();
  }

  bool isQuestionPracticed(String qId) => _practicedQuestionIds.contains(qId);

  void toggleQuestionPracticed(String qId) {
    if (_practicedQuestionIds.contains(qId)) {
      _practicedQuestionIds.remove(qId);
    } else {
      _practicedQuestionIds.add(qId);
    }
    notifyListeners();
    _save();
  }

  int get totalSolvedPapersCount {
    int count = 0;
    for (final BoardPaperEntry e in _savedEntries.values) {
      if (e.status == PaperStatus.solved) count++;
    }
    for (final BoardPaperEntry e in _customPapers) {
      if (e.status == PaperStatus.solved) count++;
    }
    return count;
  }

  double get overallAveragePercentage {
    double sum = 0.0;
    int count = 0;
    for (final BoardPaperEntry e in _savedEntries.values) {
      final double? pct = e.percentage;
      if (e.status == PaperStatus.solved && pct != null) {
        sum += pct;
        count++;
      }
    }
    for (final BoardPaperEntry e in _customPapers) {
      final double? pct = e.percentage;
      if (e.status == PaperStatus.solved && pct != null) {
        sum += pct;
        count++;
      }
    }
    return count == 0 ? 0.0 : (sum / count);
  }

  /// Generates the Past-10-Year PYQ archive (2025 down to 2016) for any Board, Class & Subject.
  List<BoardPaperEntry> pyqsFor({
    required String board,
    required String studentClass,
    required String subject,
  }) {
    final BoardPaperBlueprint bp = BoardPaperCatalog.blueprintFor(
      board: board,
      studentClass: studentClass,
      subject: subject,
    );
    final String slug = _slug('$board|$studentClass|$subject');
    final List<BoardPaperEntry> list = [];

    for (int year = 2025; year >= 2016; year--) {
      final String id = 'pyq_${slug}_$year';
      final BoardPaperEntry? existing = _savedEntries[id];
      if (existing != null) {
        list.add(existing);
      } else {
        final String tagNote = year >= 2023
            ? 'Latest Competency & Case-Study Pattern'
            : (year == 2021
                ? 'Special Assessment / Compartment Set'
                : 'Full Board Theory Paper (Set 1/2/3)');
        list.add(
          BoardPaperEntry(
            id: id,
            board: board,
            studentClass: studentClass,
            subject: subject,
            category: PaperCategory.pyq,
            year: year,
            title: '$board $studentClass $subject — $year PYQ',
            subtitle: tagNote,
            maxMarks: bp.maxMarks,
            durationMinutes: bp.durationMinutes,
          ),
        );
      }
    }
    return list;
  }

  /// Generates 5 Official-Pattern Sample Papers + any Custom Mocks for that subject.
  List<BoardPaperEntry> samplePapersFor({
    required String board,
    required String studentClass,
    required String subject,
  }) {
    final BoardPaperBlueprint bp = BoardPaperCatalog.blueprintFor(
      board: board,
      studentClass: studentClass,
      subject: subject,
    );
    final String slug = _slug('$board|$studentClass|$subject');
    const List<String> setDescs = [
      'Official Board Sample Paper (SQP) • Latest 2026 Pattern',
      'High-Weightage Expected Board Set • Balanced Difficulty',
      'Competency & Case-Study Focus Set • Tricky MCQs',
      'Numerical & Derivation Heavy Drill • Topper Benchmark',
      'Final Full-Syllabus Pre-Board Dress Rehearsal',
    ];

    final List<BoardPaperEntry> list = [];
    for (int setNum = 1; setNum <= 5; setNum++) {
      final String id = 'sqp_${slug}_set$setNum';
      final BoardPaperEntry? existing = _savedEntries[id];
      if (existing != null) {
        list.add(existing);
      } else {
        list.add(
          BoardPaperEntry(
            id: id,
            board: board,
            studentClass: studentClass,
            subject: subject,
            category: PaperCategory.samplePaper,
            year: 2026,
            title: '$subject Sample Paper — Set $setNum',
            subtitle: setDescs[setNum - 1],
            maxMarks: bp.maxMarks,
            durationMinutes: bp.durationMinutes,
          ),
        );
      }
    }

    // Append matching custom Pre-Board / Coaching papers
    for (final BoardPaperEntry custom in _customPapers) {
      if (custom.board == board &&
          custom.studentClass == studentClass &&
          custom.subject == subject) {
        list.add(custom);
      }
    }
    return list;
  }

  void savePaperAttempt({
    required BoardPaperEntry paper,
    required PaperStatus status,
    int? marksObtained,
    int? timeTakenMinutes,
    int? sillyMistakes,
    int? conceptualGaps,
    String? weakChaptersNote,
    String? customPdfUrl,
  }) {
    paper.status = status;
    paper.marksObtained = marksObtained;
    if (timeTakenMinutes != null) paper.timeTakenMinutes = timeTakenMinutes;
    if (sillyMistakes != null) paper.sillyMistakes = sillyMistakes;
    if (conceptualGaps != null) paper.conceptualGaps = conceptualGaps;
    if (weakChaptersNote != null) {
      paper.weakChaptersNote = weakChaptersNote.trim();
    }
    if (customPdfUrl != null) paper.customPdfUrl = customPdfUrl.trim();
    if (status == PaperStatus.solved) {
      paper.solvedAtMillis = DateTime.now().millisecondsSinceEpoch;
    }

    if (!paper.isCustom) {
      _savedEntries[paper.id] = paper;
    }
    notifyListeners();
    _save();
  }

  void togglePaperBookmark(BoardPaperEntry paper) {
    paper.isBookmarked = !paper.isBookmarked;
    if (!paper.isCustom) {
      _savedEntries[paper.id] = paper;
    }
    notifyListeners();
    _save();
  }

  void addCustomPaper({
    required String board,
    required String studentClass,
    required String subject,
    required String title,
    required int maxMarks,
    required int durationMinutes,
    String customPdfUrl = '',
  }) {
    final BoardPaperEntry custom = BoardPaperEntry(
      id: 'cust_${DateTime.now().microsecondsSinceEpoch}',
      board: board,
      studentClass: studentClass,
      subject: subject,
      category: PaperCategory.customMock,
      year: DateTime.now().year,
      title: title.trim(),
      subtitle: 'Custom Pre-Board / School / Coaching Paper',
      maxMarks: maxMarks.clamp(10, 200),
      durationMinutes: durationMinutes.clamp(30, 240),
      isCustom: true,
      customPdfUrl: customPdfUrl.trim(),
    );
    _customPapers.insert(0, custom);
    notifyListeners();
    _save();
  }

  void deleteCustomPaper(String id) {
    _customPapers.removeWhere((p) => p.id == id);
    notifyListeners();
    _save();
  }

  String _slug(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
}

// =============================================================================
// OFFICIAL BOARD BLUEPRINTS, VERIFIED PORTALS & HIGH-YIELD PYQ BANK
// =============================================================================

class BoardPaperCatalog {
  static const List<String> boards = [
    'CBSE',
    'ICSE / ISC',
    'UP Board',
    'Maharashtra Board',
    'Bihar Board',
    'MP / RBSE / State Board',
  ];

  static const List<String> boardClasses = [
    'Class 12',
    'Class 10',
  ];

  static List<String> subjectsForClass(String studentClass) {
    if (studentClass == 'Class 10') {
      return const [
        'Mathematics',
        'Science',
        'Social Science',
        'English',
        'Hindi',
        'Computer / IT',
      ];
    }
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
      'Hindi',
    ];
  }

  static Color colorForSubject(String subject) {
    final String l = subject.toLowerCase();
    if (l.contains('phys')) return kSubjectColors[0];
    if (l.contains('chem')) return kSubjectColors[1];
    if (l.contains('math')) return kSubjectColors[4];
    if (l.contains('bio')) return kSubjectColors[3];
    if (l.contains('comp') || l.contains('it')) return kSubjectColors[5];
    if (l.contains('eng')) return kSubjectColors[7];
    if (l.contains('sci')) return kSubjectColors[0];
    if (l.contains('soc')) return kSubjectColors[2];
    if (l.contains('econ')) return kSubjectColors[8];
    if (l.contains('acc')) return kSubjectColors[9];
    return kSubjectColors[6];
  }

  static IconData iconForSubject(String subject) {
    final String l = subject.toLowerCase();
    if (l.contains('math')) return Icons.calculate_rounded;
    if (l.contains('bio')) return Icons.biotech_rounded;
    if (l.contains('comp') || l.contains('it')) return Icons.computer_rounded;
    if (l.contains('eng') || l.contains('hindi')) return Icons.translate_rounded;
    if (l.contains('soc')) return Icons.public_rounded;
    if (l.contains('econ') || l.contains('acc') || l.contains('bus')) {
      return Icons.account_balance_rounded;
    }
    return Icons.science_rounded;
  }

  /// Verified official board academic websites (zero fabricated deep PDF links).
  static BoardOfficialPortal portalForBoard(String board) {
    if (board.contains('CBSE')) {
      return const BoardOfficialPortal(
        boardName: 'CBSE',
        portalLabel: 'CBSE Official Academic & PYQ Portal',
        url: 'https://www.cbse.gov.in/cbsenew/question-paper.html',
        tip:
            'Official CBSE Previous Year Papers & Sample Question Papers (cbseacademic.nic.in) with Marking Schemes.',
      );
    }
    if (board.contains('ICSE')) {
      return const BoardOfficialPortal(
        boardName: 'ICSE / ISC',
        portalLabel: 'CISCE Official Specimen & PYQ Portal',
        url: 'https://cisce.org/publications/',
        tip:
            'Official CISCE portal for ICSE (Class 10) & ISC (Class 12) Specimen Papers and Pupil Performance Analysis.',
      );
    }
    if (board.contains('UP')) {
      return const BoardOfficialPortal(
        boardName: 'UP Board',
        portalLabel: 'UPMSP Official Model Paper Portal',
        url: 'https://upmsp.edu.in/ModelPaper.html',
        tip:
            'Official UPMSP portal for Class 10 & Class 12 Model Papers and updated syllabus.',
      );
    }
    if (board.contains('Maharashtra')) {
      return const BoardOfficialPortal(
        boardName: 'Maharashtra Board',
        portalLabel: 'MSBSHSE / SCERT Question Bank Portal',
        url: 'https://www.maa.ac.in/',
        tip:
            'Official Maharashtra SCERT portal for SSC (10th) & HSC (12th) Subject-wise Question Banks.',
      );
    }
    if (board.contains('Bihar')) {
      return const BoardOfficialPortal(
        boardName: 'Bihar Board',
        portalLabel: 'BSEB Official Model Paper Portal',
        url: 'https://biharboardonline.bihar.gov.in/',
        tip:
            'Official BSEB portal for Inter (12th) & Matric (10th) Model Question Papers.',
      );
    }
    return const BoardOfficialPortal(
      boardName: 'State Board',
      portalLabel: 'NCERT Official Exemplar & Textbook Portal',
      url: 'https://ncert.nic.in/exemplar-problems.php',
      tip:
          'Official NCERT Exemplar problems (basis for CBSE & most State Board papers).',
    );
  }

  /// Official section-wise blueprint for realistic 3-hour pacing.
  static BoardPaperBlueprint blueprintFor({
    required String board,
    required String studentClass,
    required String subject,
  }) {
    final String sub = subject.toLowerCase();
    final bool isPractical70 = studentClass == 'Class 12' &&
        (sub.contains('phys') ||
            sub.contains('chem') ||
            sub.contains('bio') ||
            sub.contains('comp'));

    if (isPractical70) {
      return const BoardPaperBlueprint(
        maxMarks: 70,
        durationMinutes: 180,
        readingMinutes: 15,
        sections: [
          PaperSectionSpec(
            sectionName: 'Section A',
            questionType: 'MCQs & Assertion-Reason',
            questionCount: 16,
            marksEach: 1,
            suggestedMinutes: 25,
          ),
          PaperSectionSpec(
            sectionName: 'Section B',
            questionType: 'Very Short Answer',
            questionCount: 5,
            marksEach: 2,
            suggestedMinutes: 25,
          ),
          PaperSectionSpec(
            sectionName: 'Section C',
            questionType: 'Short Answer / Numericals',
            questionCount: 7,
            marksEach: 3,
            suggestedMinutes: 50,
          ),
          PaperSectionSpec(
            sectionName: 'Section D',
            questionType: 'Case-Study Based',
            questionCount: 2,
            marksEach: 4,
            suggestedMinutes: 25,
          ),
          PaperSectionSpec(
            sectionName: 'Section E',
            questionType: 'Long Derivations / Mechanisms',
            questionCount: 3,
            marksEach: 5,
            suggestedMinutes: 45,
          ),
        ],
      );
    }

    return const BoardPaperBlueprint(
      maxMarks: 80,
      durationMinutes: 180,
      readingMinutes: 15,
      sections: [
        PaperSectionSpec(
          sectionName: 'Section A',
          questionType: 'MCQs & Assertion-Reason',
          questionCount: 20,
          marksEach: 1,
          suggestedMinutes: 30,
        ),
        PaperSectionSpec(
          sectionName: 'Section B',
          questionType: 'Very Short Answer',
          questionCount: 5,
          marksEach: 2,
          suggestedMinutes: 25,
        ),
        PaperSectionSpec(
          sectionName: 'Section C',
          questionType: 'Short Answer',
          questionCount: 6,
          marksEach: 3,
          suggestedMinutes: 45,
        ),
        PaperSectionSpec(
          sectionName: 'Section D',
          questionType: 'Long Answer / Proofs',
          questionCount: 4,
          marksEach: 5,
          suggestedMinutes: 50,
        ),
        PaperSectionSpec(
          sectionName: 'Section E',
          questionType: 'Case-Study Questions',
          questionCount: 3,
          marksEach: 4,
          suggestedMinutes: 20,
        ),
      ],
    );
  }

  /// Authentic, curated High-Yield Board Questions & Marking-Scheme Key Points.
  static List<HighYieldBoardQuestion> highYieldQuestionsFor({
    required String studentClass,
    required String subject,
  }) {
    final String sub = subject.toLowerCase();
    final List<HighYieldBoardQuestion> exact = _bank
        .where((q) =>
            q.studentClass == studentClass &&
            q.subject.toLowerCase() == sub)
        .toList();
    if (exact.isNotEmpty) return exact;

    // Smart subject-matched fallback so every single subject has structured board drill items
    return [
      HighYieldBoardQuestion(
        id: 'gen_${studentClass}_${sub}_1',
        subject: subject,
        studentClass: studentClass,
        chapter: 'Core High-Weightage Unit',
        marks: 2,
        frequencyTag: 'Most Repeated',
        question:
            'Define the core principle / key terms from Unit 1 of $studentClass $subject and state two important applications.',
        markingSchemePoints:
            '• 1 Mark: Crisp standard textbook definition with exact keywords.\n• 1 Mark: Two clear bullet-point applications or examples.',
      ),
      HighYieldBoardQuestion(
        id: 'gen_${studentClass}_${sub}_2',
        subject: subject,
        studentClass: studentClass,
        chapter: 'Competency & Application',
        marks: 3,
        frequencyTag: 'High Weightage',
        question:
            'Distinguish clearly (in tabular form with 3 points) between two major contrasting concepts in $subject.',
        markingSchemePoints:
            '• Always draw a 2-column comparison table (Examiners award full marks faster).\n• Include basis of comparison + 1 concrete example.',
      ),
      HighYieldBoardQuestion(
        id: 'gen_${studentClass}_${sub}_3',
        subject: subject,
        studentClass: studentClass,
        chapter: 'Full-Length Answer Practice',
        marks: 5,
        frequencyTag: '5M Long Answer',
        question:
            'Attempt a full 5-mark structured answer from your highest-weightage chapter in $studentClass $subject on copy-pen in under 12 minutes.',
        markingSchemePoints:
            '• 1M: Diagram / Flow / Formula setup\n• 3M: Step-by-step logical explanation with underlined keywords\n• 1M: Final boxed conclusion / SI unit verification.',
      ),
    ];
  }

  static const List<HighYieldBoardQuestion> _bank = [
    // ================= CLASS 12 PHYSICS =================
    HighYieldBoardQuestion(
      id: 'phy12_1',
      subject: 'Physics',
      studentClass: 'Class 12',
      chapter: 'Electric Charges & Fields',
      marks: 5,
      frequencyTag: 'Derivation Must',
      question:
          'State Gauss\'s Theorem in electrostatics. Using it, derive an expression for the electric field intensity due to an infinitely long straight uniformly charged wire of linear charge density λ.',
      markingSchemePoints:
          '• 1M: Statement + Φ = ∮ E·dA = q_enc / ε₀\n• 1M: Neat cylindrical Gaussian surface diagram (radius r, length l)\n• 2M: Flux through flat caps = 0; curved surface Φ = E(2πrl); q_enc = λl\n• 1M: Final result E = λ / (2πε₀r) + E vs r graph.',
    ),
    HighYieldBoardQuestion(
      id: 'phy12_2',
      subject: 'Physics',
      studentClass: 'Class 12',
      chapter: 'Electrostatic Potential & Capacitance',
      marks: 3,
      frequencyTag: 'Most Repeated',
      question:
          'Derive the expression for the capacitance of a parallel plate capacitor when a dielectric slab of thickness t (t < d) and dielectric constant K is inserted between its plates.',
      markingSchemePoints:
          '• 1M: E₀ = σ/ε₀ in air (distance d − t), E = E₀/K inside slab (thickness t)\n• 1M: V = E₀(d − t) + (E₀/K)t = (Q / ε₀A)[d − t + t/K]\n• 1M: C = Q/V = ε₀A / [d − t + t/K].',
    ),
    HighYieldBoardQuestion(
      id: 'phy12_3',
      subject: 'Physics',
      studentClass: 'Class 12',
      chapter: 'Current Electricity',
      marks: 3,
      frequencyTag: 'Most Repeated',
      question:
          'Define drift velocity and relaxation time. Derive the relation I = n e A v_d and hence deduce Ohm\'s Law in terms of resistivity ρ.',
      markingSchemePoints:
          '• 1M: Definitions of drift velocity v_d & relaxation time τ\n• 1M: Charge crossing in Δt: Δq = n A (v_d Δt) e ⇒ I = n e A v_d\n• 1M: Substitute v_d = (eEτ)/m ⇒ ρ = m / (n e² τ).',
    ),
    HighYieldBoardQuestion(
      id: 'phy12_4',
      subject: 'Physics',
      studentClass: 'Class 12',
      chapter: 'Alternating Current',
      marks: 5,
      frequencyTag: 'Derivation Must',
      question:
          'With the help of a phasor diagram, derive the expression for impedance Z and phase angle φ of a series LCR circuit connected to an AC source V = V₀ sin ωt. State the condition for resonance.',
      markingSchemePoints:
          '• 1M: Neat phasor diagram showing V_R, V_L, V_C\n• 2M: V = √[V_R² + (V_L − V_C)²] ⇒ Z = √[R² + (X_L − X_C)²]\n• 1M: tan φ = (X_L − X_C) / R\n• 1M: Resonance: X_L = X_C ⇒ ω₀ = 1/√(LC), Z_min = R.',
    ),
    HighYieldBoardQuestion(
      id: 'phy12_5',
      subject: 'Physics',
      studentClass: 'Class 12',
      chapter: 'Ray Optics',
      marks: 5,
      frequencyTag: 'Most Repeated',
      question:
          'Derive the Lens Maker\'s Formula 1/f = (n₂₁ − 1)(1/R₁ − 1/R₂) for a double convex lens. Mention two key assumptions made.',
      markingSchemePoints:
          '• 1M: Ray diagram showing refraction at both spherical surfaces\n• 1M: Assumptions: thin lens, small aperture, point object on principal axis\n• 2M: Apply refraction formula twice & add equations\n• 1M: Substitute u = ∞, v = f to get final formula.',
    ),
    HighYieldBoardQuestion(
      id: 'phy12_6',
      subject: 'Physics',
      studentClass: 'Class 12',
      chapter: 'Wave Optics',
      marks: 3,
      frequencyTag: 'Most Repeated',
      question:
          'Using Huygens\' Principle, verify the laws of refraction (Snell\'s Law) when a plane wavefront travels from a rarer medium to a denser medium.',
      markingSchemePoints:
          '• 1M: Neat wavefront diagram showing incident & refracted wavefronts\n• 1M: sin i = v₁t / AC and sin r = v₂t / AC\n• 1M: sin i / sin r = v₁ / v₂ = n₂ / n₁ (Snell\'s Law verified).',
    ),
    HighYieldBoardQuestion(
      id: 'phy12_7',
      subject: 'Physics',
      studentClass: 'Class 12',
      chapter: 'Semiconductor Electronics',
      marks: 3,
      frequencyTag: 'Most Repeated',
      question:
          'Explain the working of a p-n junction diode as a Full-Wave Rectifier with a labelled circuit diagram and draw its input and output waveforms.',
      markingSchemePoints:
          '• 1M: Centre-tap transformer + 2 diodes (D₁, D₂) + load R_L diagram\n• 1M: D₁ conducts in +ve half cycle, D₂ in −ve half cycle → unidirectional current\n• 1M: Clear input AC and pulsating DC output waveform.',
    ),

    // ================= CLASS 12 CHEMISTRY =================
    HighYieldBoardQuestion(
      id: 'chem12_1',
      subject: 'Chemistry',
      studentClass: 'Class 12',
      chapter: 'Electrochemistry',
      marks: 3,
      frequencyTag: 'Numerical',
      question:
          'State Kohlrausch\'s Law of Independent Migration of Ions. Write the Nernst equation at 298 K for a Daniell cell and calculate E_cell when [Zn²⁺] = 0.1 M and [Cu²⁺] = 0.01 M (E°_cell = 1.10 V).',
      markingSchemePoints:
          '• 1M: Limiting molar conductivity = sum of individual ionic conductivities\n• 1M: E_cell = E°_cell − (0.0591 / 2) log([Zn²⁺] / [Cu²⁺])\n• 1M: E_cell = 1.10 − 0.02955 log(10) = 1.070 V.',
    ),
    HighYieldBoardQuestion(
      id: 'chem12_2',
      subject: 'Chemistry',
      studentClass: 'Class 12',
      chapter: 'Chemical Kinetics',
      marks: 3,
      frequencyTag: 'Most Repeated',
      question:
          'Show that for a first-order reaction, the time required for 99.9% completion is approximately 10 times its half-life (t₁/₂).',
      markingSchemePoints:
          '• 1M: Integrated rate law k = (2.303 / t) log([R]₀ / [R])\n• 1M: t_99.9% = (2.303 / k) log(100 / 0.1) = (2.303 × 3) / k = 6.909 / k\n• 1M: t₁/₂ = 0.693 / k ⇒ t_99.9% / t₁/₂ = 6.909 / 0.693 ≈ 10.',
    ),
    HighYieldBoardQuestion(
      id: 'chem12_3',
      subject: 'Chemistry',
      studentClass: 'Class 12',
      chapter: 'Coordination Compounds',
      marks: 3,
      frequencyTag: 'Most Repeated',
      question:
          'Using Valence Bond Theory (VBT), predict the hybridisation, geometry, and magnetic behaviour of [Ni(CN)₄]²⁻ and [NiCl₄]²⁻.',
      markingSchemePoints:
          '• 1.5M: [Ni(CN)₄]²⁻ → CN⁻ is strong field ligand → pairing occurs → dsp², square planar, diamagnetic (0 unpaired e⁻).\n• 1.5M: [NiCl₄]²⁻ → Cl⁻ is weak field → no pairing → sp³, tetrahedral, paramagnetic (2 unpaired e⁻).',
    ),
    HighYieldBoardQuestion(
      id: 'chem12_4',
      subject: 'Chemistry',
      studentClass: 'Class 12',
      chapter: 'Aldehydes, Ketones & Carboxylic Acids',
      marks: 5,
      frequencyTag: 'Most Repeated',
      question:
          'Write chemical equations for: (i) Aldol Condensation (ii) Cannizzaro Reaction (iii) Rosenmund Reduction (iv) Hell-Volhard-Zelinsky (HVZ) Reaction (v) Clemmensen Reduction.',
      markingSchemePoints:
          '• 1M each for balanced equation with exact reagents:\n(i) dil. NaOH / Δ  (ii) conc. KOH\n(iii) H₂, Pd/BaSO₄  (iv) X₂ / Red P, H₂O\n(v) Zn-Hg / conc. HCl.',
    ),
    HighYieldBoardQuestion(
      id: 'chem12_5',
      subject: 'Chemistry',
      studentClass: 'Class 12',
      chapter: 'Amines',
      marks: 3,
      frequencyTag: 'PYQ Trap',
      question:
          'Account for the following: (a) Aniline does not undergo Friedel-Crafts reaction. (b) In aqueous solution, (CH₃)₂NH is more basic than (CH₃)₃N. (c) Gabriel phthalimide synthesis is not used for aromatic 1° amines.',
      markingSchemePoints:
          '• 1M (a): Aniline forms salt with Lewis acid AlCl₃; N acquires +ve charge & deactivates ring.\n• 1M (b): Combined effect of +I, steric hindrance & hydration favours 2° amine.\n• 1M (c): Aryl halides resist nucleophilic substitution with phthalimide anion.',
    ),

    // ================= CLASS 12 MATHEMATICS =================
    HighYieldBoardQuestion(
      id: 'math12_1',
      subject: 'Mathematics',
      studentClass: 'Class 12',
      chapter: 'Matrices & Determinants',
      marks: 5,
      frequencyTag: 'Most Repeated',
      question:
          'Using the Matrix Method (X = A⁻¹B), solve a system of 3 linear equations in x, y, z. State the condition for a unique solution.',
      markingSchemePoints:
          '• 1M: Write AX = B and compute |A| ≠ 0 (non-singular condition)\n• 2M: Find all 9 cofactors accurately and write adj(A) = Cᵀ\n• 1M: Compute A⁻¹ = adj(A) / |A|\n• 1M: Multiply X = A⁻¹B & clearly state x, y, z.',
    ),
    HighYieldBoardQuestion(
      id: 'math12_2',
      subject: 'Mathematics',
      studentClass: 'Class 12',
      chapter: 'Integrals',
      marks: 5,
      frequencyTag: 'Most Repeated',
      question:
          'Evaluate ∫[0 to π/2] log(sin x) dx using properties of definite integrals.',
      markingSchemePoints:
          '• 1M: Let I = ∫ log(sin x) dx; apply King\'s property → I = ∫ log(cos x) dx\n• 2M: Add both: 2I = ∫ log(sin x cos x) dx = ∫ log(sin 2x) dx − (π/2) log 2\n• 1M: Put 2x = t to show ∫[0 to π/2] log(sin 2x) dx = I\n• 1M: Final result I = −(π/2) log 2.',
    ),
    HighYieldBoardQuestion(
      id: 'math12_3',
      subject: 'Mathematics',
      studentClass: 'Class 12',
      chapter: 'Three Dimensional Geometry',
      marks: 5,
      frequencyTag: 'Most Repeated',
      question:
          'Find the shortest distance between two skew lines r = a₁ + λb₁ and r = a₂ + μb₂. Also find the foot of perpendicular from a given point to a line.',
      markingSchemePoints:
          '• 1M: Identify a₁, b₁, a₂, b₂\n• 1.5M: Compute (a₂ − a₁) and cross product (b₁ × b₂)\n• 1.5M: Compute |(b₁ × b₂)·(a₂ − a₁)| and |b₁ × b₂|\n• 1M: Substitute in d = |(b₁ × b₂)·(a₂ − a₁)| / |b₁ × b₂| + write "units".',
    ),
    HighYieldBoardQuestion(
      id: 'math12_4',
      subject: 'Mathematics',
      studentClass: 'Class 12',
      chapter: 'Probability',
      marks: 4,
      frequencyTag: 'Case Study',
      question:
          'A factory has 3 machines A, B, C producing 25%, 35%, 40% of items with defect rates 5%, 4%, 2%. An item drawn at random is found defective. Using Bayes\' Theorem, find the probability it was produced by Machine B.',
      markingSchemePoints:
          '• 1M: Define events E₁, E₂, E₃ and D; list P(Eᵢ) & P(D|Eᵢ)\n• 1M: Write Bayes\' Theorem formula\n• 2M: P(E₂|D) = (0.35×0.04) / (0.25×0.05 + 0.35×0.04 + 0.40×0.02) = 140 / 345 = 28/69.',
    ),

    // ================= CLASS 12 BIOLOGY =================
    HighYieldBoardQuestion(
      id: 'bio12_1',
      subject: 'Biology',
      studentClass: 'Class 12',
      chapter: 'Molecular Basis of Inheritance',
      marks: 5,
      frequencyTag: 'Most Repeated',
      question:
          'Explain the Lac Operon model of gene regulation in E. coli in the absence and presence of lactose with a neat labelled schematic diagram.',
      markingSchemePoints:
          '• 1.5M: Diagram with i, p, o, z, y, a genes\n• 1.5M: Switched OFF (no lactose): repressor binds operator, blocks RNA polymerase\n• 2M: Switched ON (lactose present): lactose acts as inducer, binds repressor → z (β-gal), y (permease), a (transacetylase) transcribed.',
    ),
    HighYieldBoardQuestion(
      id: 'bio12_2',
      subject: 'Biology',
      studentClass: 'Class 12',
      chapter: 'Biotechnology Principles',
      marks: 3,
      frequencyTag: 'Most Repeated',
      question:
          'Explain the three steps involved in Polymerase Chain Reaction (PCR). Name the source organism of the heat-stable DNA polymerase used.',
      markingSchemePoints:
          '• 2M: 1. Denaturation (94°C)  2. Annealing (55°C, primers)  3. Extension (72°C)\n• 1M: Taq DNA polymerase isolated from bacterium Thermus aquaticus.',
    ),

    // ================= CLASS 10 MATHEMATICS & SCIENCE =================
    HighYieldBoardQuestion(
      id: 'math10_1',
      subject: 'Mathematics',
      studentClass: 'Class 10',
      chapter: 'Triangles',
      marks: 5,
      frequencyTag: 'Derivation Must',
      question:
          'State and prove the Basic Proportionality Theorem (Thales Theorem).',
      markingSchemePoints:
          '• 1M: Statement + neat ΔABC diagram with DE ∥ BC\n• 1M: Given, To Prove, Construction (perpendiculars EN ⊥ AB, DM ⊥ AC; join BE, CD)\n• 2M: Area ratios ar(ADE)/ar(BDE) = AD/DB and ar(ADE)/ar(CDE) = AE/EC\n• 1M: ar(BDE) = ar(CDE) (same base DE, same parallels) ⇒ AD/DB = AE/EC.',
    ),
    HighYieldBoardQuestion(
      id: 'math10_2',
      subject: 'Mathematics',
      studentClass: 'Class 10',
      chapter: 'Real Numbers',
      marks: 3,
      frequencyTag: 'Most Repeated',
      question:
          'Prove that √5 is an irrational number, and hence prove that 3 + 2√5 is irrational.',
      markingSchemePoints:
          '• 1M: Assume √5 = a/b (coprime integers, b ≠ 0)\n• 1M: Show 5 divides both a and b → contradiction\n• 1M: For 3 + 2√5 = p/q ⇒ √5 = (p − 3q)/2q (rational = irrational, contradiction).',
    ),
    HighYieldBoardQuestion(
      id: 'sci10_1',
      subject: 'Science',
      studentClass: 'Class 10',
      chapter: 'Electricity',
      marks: 5,
      frequencyTag: 'Most Repeated',
      question:
          'State Joule\'s Law of Heating. Derive H = I²Rt. Why are alloys like Nichrome used in heating elements instead of pure metals?',
      markingSchemePoints:
          '• 1.5M: Statement of Joule\'s Law (H ∝ I², R, t)\n• 2M: W = VQ = (IR)(It) = I²Rt\n• 1.5M: Alloys have high resistivity and do not oxidise (burn) easily at high temperatures.',
    ),
    HighYieldBoardQuestion(
      id: 'sci10_2',
      subject: 'Science',
      studentClass: 'Class 10',
      chapter: 'Life Processes',
      marks: 5,
      frequencyTag: 'Most Repeated',
      question:
          'Explain Double Circulation in human beings with a neat schematic flowchart. Why is it necessary in mammals and birds?',
      markingSchemePoints:
          '• 2M: Pulmonary circulation (Heart → Lungs → Heart) + Systemic circulation (Heart → Body → Heart)\n• 1.5M: Clean labelled schematic arrows showing oxygenated & deoxygenated blood\n• 1.5M: Prevents mixing of O₂-rich & CO₂-rich blood for high energy demand (warm-blooded).',
    ),
  ];
}
