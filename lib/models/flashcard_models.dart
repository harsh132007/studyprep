import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'syllabus_models.dart';

/// Spaced-repetition rating chosen after flipping a 3D flashcard.
enum FlashcardRating { again, hard, good, easy }

/// A single active-recall flashcard with SM-2 spaced repetition state.
class FlashcardItem {
  final String id;
  String front;
  String back;
  String hint;
  String tag; // e.g., Formula, Definition, Named Reaction, Concept, PYQ Trap
  bool isStarred;
  int repetitions;
  int intervalDays;
  double easeFactor;
  int nextReviewMillis;
  int lastReviewedMillis;

  FlashcardItem({
    required this.id,
    required this.front,
    required this.back,
    this.hint = '',
    this.tag = 'Concept',
    this.isStarred = false,
    this.repetitions = 0,
    this.intervalDays = 0,
    this.easeFactor = 2.5,
    this.nextReviewMillis = 0,
    this.lastReviewedMillis = 0,
  });

  bool get isDueNow {
    if (nextReviewMillis <= 0) return true;
    return DateTime.now().millisecondsSinceEpoch >= nextReviewMillis;
  }

  bool get isMastered => repetitions >= 2 && intervalDays >= 6;

  String get statusLabel {
    if (repetitions == 0) return 'New';
    if (isMastered) return 'Mastered';
    if (isDueNow) return 'Due Now';
    return 'Learning';
  }

  String get nextReviewLabel {
    if (nextReviewMillis <= 0) return 'Ready now';
    final int diffMs =
        nextReviewMillis - DateTime.now().millisecondsSinceEpoch;
    if (diffMs <= 0) return 'Due now';
    final int hrs = (diffMs / 3600000).ceil();
    if (hrs < 24) return 'In ${hrs}h';
    final int days = (hrs / 24).ceil();
    return 'In ${days}d';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'front': front,
        'back': back,
        'hint': hint,
        'tag': tag,
        'isStarred': isStarred,
        'repetitions': repetitions,
        'intervalDays': intervalDays,
        'easeFactor': easeFactor,
        'nextReviewMillis': nextReviewMillis,
        'lastReviewedMillis': lastReviewedMillis,
      };

  factory FlashcardItem.fromJson(Map<String, dynamic> json) {
    return FlashcardItem(
      id: (json['id'] ?? '').toString(),
      front: (json['front'] ?? '').toString(),
      back: (json['back'] ?? '').toString(),
      hint: (json['hint'] ?? '').toString(),
      tag: (json['tag'] ?? 'Concept').toString(),
      isStarred: json['isStarred'] == true,
      repetitions: (json['repetitions'] as num?)?.toInt() ?? 0,
      intervalDays: (json['intervalDays'] as num?)?.toInt() ?? 0,
      easeFactor:
          ((json['easeFactor'] as num?)?.toDouble() ?? 2.5).clamp(1.3, 3.2),
      nextReviewMillis: (json['nextReviewMillis'] as num?)?.toInt() ?? 0,
      lastReviewedMillis: (json['lastReviewedMillis'] as num?)?.toInt() ?? 0,
    );
  }
}

/// A subject/chapter deck inside the 3D Flashcards Vault.
class FlashcardDeck {
  final String id;
  String title;
  String subjectName;
  String description;
  int colorIndex;
  int iconIndex;
  List<FlashcardItem> cards;

  FlashcardDeck({
    required this.id,
    required this.title,
    required this.subjectName,
    this.description = '',
    this.colorIndex = 0,
    this.iconIndex = 0,
    List<FlashcardItem>? cards,
  }) : cards = cards ?? [];

  Color get color =>
      kSubjectColors[colorIndex.clamp(0, kSubjectColors.length - 1)];

  IconData get icon =>
      kSubjectIcons[iconIndex.clamp(0, kSubjectIcons.length - 1)];

  int get totalCards => cards.length;

  int get dueCount => cards.where((c) => c.isDueNow).length;

  int get masteredCount => cards.where((c) => c.isMastered).length;

  int get starredCount => cards.where((c) => c.isStarred).length;

  double get masteryProgress =>
      cards.isEmpty ? 0.0 : (masteredCount / cards.length).clamp(0.0, 1.0);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subjectName': subjectName,
        'description': description,
        'colorIndex': colorIndex,
        'iconIndex': iconIndex,
        'cards': cards.map((c) => c.toJson()).toList(),
      };

  factory FlashcardDeck.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawCards = json['cards'] as List<dynamic>? ?? [];
    return FlashcardDeck(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Study Deck').toString(),
      subjectName: (json['subjectName'] ?? 'General').toString(),
      description: (json['description'] ?? '').toString(),
      colorIndex: (json['colorIndex'] as num?)?.toInt() ?? 0,
      iconIndex: (json['iconIndex'] as num?)?.toInt() ?? 0,
      cards: rawCards
          .whereType<Map<String, dynamic>>()
          .map(FlashcardItem.fromJson)
          .toList(),
    );
  }
}

/// Persistent singleton controller for the 3D Flashcards Vault.
/// Uses `sp_` prefix so it is automatically included in 1-Tap Backup & Restore!
class FlashcardsController extends ChangeNotifier {
  FlashcardsController._();
  static final FlashcardsController instance = FlashcardsController._();

  static const String _storageKey = 'sp_flashcards_vault_v1';

  bool _loaded = false;
  int _seed = 0;
  List<FlashcardDeck> decks = [];
  int totalReviewsDone = 0;

  bool get isLoaded => _loaded;

  String nextId(String prefix) {
    _seed++;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_seed';
  }

  int get totalCards => decks.fold(0, (sum, d) => sum + d.totalCards);

  int get totalDueCards => decks.fold(0, (sum, d) => sum + d.dueCount);

  int get totalMasteredCards =>
      decks.fold(0, (sum, d) => sum + d.masteredCount);

  int get totalStarredCards => decks.fold(0, (sum, d) => sum + d.starredCount);

  double get overallMastery =>
      totalCards == 0 ? 0.0 : (totalMasteredCards / totalCards).clamp(0.0, 1.0);

  Future<void> ensureLoaded({bool forceReload = false}) async {
    if (_loaded && !forceReload) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final Map<String, dynamic> decoded =
            jsonDecode(raw) as Map<String, dynamic>;
        totalReviewsDone =
            (decoded['totalReviewsDone'] as num?)?.toInt() ?? 0;
        final List<dynamic> rawDecks =
            decoded['decks'] as List<dynamic>? ?? [];
        decks = rawDecks
            .whereType<Map<String, dynamic>>()
            .map(FlashcardDeck.fromJson)
            .toList();
      } else {
        decks = [];
      }
    } catch (_) {
      decks = [];
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode({
          'totalReviewsDone': totalReviewsDone,
          'decks': decks.map((d) => d.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  FlashcardDeck createDeck({
    required String title,
    required String subjectName,
    String description = '',
    int colorIndex = 0,
    int iconIndex = 0,
    List<FlashcardItem>? initialCards,
  }) {
    final FlashcardDeck deck = FlashcardDeck(
      id: nextId('deck'),
      title: title.trim(),
      subjectName:
          subjectName.trim().isEmpty ? 'General' : subjectName.trim(),
      description: description.trim(),
      colorIndex: colorIndex % kSubjectColors.length,
      iconIndex: iconIndex % kSubjectIcons.length,
      cards: initialCards ?? [],
    );
    decks.insert(0, deck);
    notifyListeners();
    _save();
    return deck;
  }

  void updateDeck({
    required String deckId,
    required String title,
    required String subjectName,
    required String description,
    required int colorIndex,
    required int iconIndex,
  }) {
    final FlashcardDeck? d = findDeck(deckId);
    if (d == null) return;
    d.title = title.trim();
    d.subjectName =
        subjectName.trim().isEmpty ? 'General' : subjectName.trim();
    d.description = description.trim();
    d.colorIndex = colorIndex % kSubjectColors.length;
    d.iconIndex = iconIndex % kSubjectIcons.length;
    notifyListeners();
    _save();
  }

  void deleteDeck(String deckId) {
    decks.removeWhere((d) => d.id == deckId);
    notifyListeners();
    _save();
  }

  FlashcardDeck? findDeck(String deckId) {
    for (final FlashcardDeck d in decks) {
      if (d.id == deckId) return d;
    }
    return null;
  }

  FlashcardItem? addCard({
    required String deckId,
    required String front,
    required String back,
    String hint = '',
    String tag = 'Concept',
  }) {
    final FlashcardDeck? d = findDeck(deckId);
    if (d == null) return null;
    final FlashcardItem item = FlashcardItem(
      id: nextId('fc'),
      front: front.trim(),
      back: back.trim(),
      hint: hint.trim(),
      tag: tag.trim().isEmpty ? 'Concept' : tag.trim(),
    );
    d.cards.insert(0, item);
    notifyListeners();
    _save();
    return item;
  }

  void updateCard({
    required String deckId,
    required String cardId,
    required String front,
    required String back,
    required String hint,
    required String tag,
  }) {
    final FlashcardDeck? d = findDeck(deckId);
    if (d == null) return;
    for (final FlashcardItem c in d.cards) {
      if (c.id == cardId) {
        c.front = front.trim();
        c.back = back.trim();
        c.hint = hint.trim();
        c.tag = tag.trim().isEmpty ? 'Concept' : tag.trim();
        break;
      }
    }
    notifyListeners();
    _save();
  }

  void deleteCard(String deckId, String cardId) {
    final FlashcardDeck? d = findDeck(deckId);
    if (d == null) return;
    d.cards.removeWhere((c) => c.id == cardId);
    notifyListeners();
    _save();
  }

  void toggleCardStar(String deckId, String cardId) {
    final FlashcardDeck? d = findDeck(deckId);
    if (d == null) return;
    for (final FlashcardItem c in d.cards) {
      if (c.id == cardId) {
        c.isStarred = !c.isStarred;
        break;
      }
    }
    notifyListeners();
    _save();
  }

  /// Applies SM-2 spaced-repetition scheduling to a card.
  void rateCard({
    required String deckId,
    required String cardId,
    required FlashcardRating rating,
  }) {
    final FlashcardDeck? d = findDeck(deckId);
    if (d == null) return;
    final int now = DateTime.now().millisecondsSinceEpoch;

    for (final FlashcardItem c in d.cards) {
      if (c.id != cardId) continue;
      c.lastReviewedMillis = now;
      totalReviewsDone++;

      switch (rating) {
        case FlashcardRating.again:
          c.repetitions = 0;
          c.intervalDays = 0;
          c.easeFactor = (c.easeFactor - 0.2).clamp(1.3, 3.2);
          c.nextReviewMillis = now; // Due immediately in next loop
          break;
        case FlashcardRating.hard:
          c.repetitions = c.repetitions == 0 ? 1 : c.repetitions;
          c.intervalDays = 1;
          c.easeFactor = (c.easeFactor - 0.12).clamp(1.3, 3.2);
          c.nextReviewMillis = now + const Duration(days: 1).inMilliseconds;
          break;
        case FlashcardRating.good:
          c.repetitions += 1;
          if (c.repetitions == 1) {
            c.intervalDays = 3;
          } else if (c.repetitions == 2) {
            c.intervalDays = 7;
          } else {
            c.intervalDays = (c.intervalDays * c.easeFactor).round().clamp(7, 90);
          }
          c.nextReviewMillis =
              now + Duration(days: c.intervalDays).inMilliseconds;
          break;
        case FlashcardRating.easy:
          c.repetitions += 2;
          c.easeFactor = (c.easeFactor + 0.15).clamp(1.3, 3.2);
          c.intervalDays = c.intervalDays < 7
              ? 7
              : (c.intervalDays * c.easeFactor * 1.25).round().clamp(14, 120);
          c.nextReviewMillis =
              now + Duration(days: c.intervalDays).inMilliseconds;
          break;
      }
      break;
    }

    notifyListeners();
    _save();
  }

  /// Parses lines like "Question :: Answer" or "Term - Definition" into cards.
  int importCardsFromBulkText({
    required String deckId,
    required String rawText,
    String defaultTag = 'Formula',
  }) {
    final FlashcardDeck? d = findDeck(deckId);
    if (d == null) return 0;

    int added = 0;
    for (final String rawLine in rawText.split('\n')) {
      final String line = rawLine.trim();
      if (line.isEmpty) continue;

      String front = '';
      String back = '';
      if (line.contains('::')) {
        final int idx = line.indexOf('::');
        front = line.substring(0, idx).trim();
        back = line.substring(idx + 2).trim();
      } else if (line.contains(' - ')) {
        final int idx = line.indexOf(' - ');
        front = line.substring(0, idx).trim();
        back = line.substring(idx + 3).trim();
      } else if (line.contains('=')) {
        final int idx = line.indexOf('=');
        front = line.substring(0, idx).trim();
        back = line.substring(idx + 1).trim();
      } else if (line.contains(':')) {
        final int idx = line.indexOf(':');
        front = line.substring(0, idx).trim();
        back = line.substring(idx + 1).trim();
      }

      if (front.isNotEmpty && back.isNotEmpty) {
        d.cards.add(
          FlashcardItem(
            id: nextId('fc'),
            front: front,
            back: back,
            tag: defaultTag,
          ),
        );
        added++;
      }
    }

    if (added > 0) {
      notifyListeners();
      _save();
    }
    return added;
  }

  /// Auto-generates an Active Recall Deck directly from any Syllabus Subject!
  FlashcardDeck? generateDeckFromSyllabusSubject(SubjectItem subject) {
    final List<FlashcardItem> built = [];
    for (final ChapterItem ch in subject.chapters) {
      for (final TopicItem t in ch.topics) {
        final String front =
            'Explain key concepts, formulas & exam traps for:\n"${t.title}"';
        final String back = t.notes.trim().isNotEmpty
            ? '${t.notes.trim()}\n\nChapter: ${ch.title} • Est. ${_fmtMins(t.estimatedMinutes)}'
            : 'Chapter: ${ch.title}\n• Recall core definitions & laws\n• Write all key formulas + SI units\n• Practice 3–5 PYQs from this topic';
        built.add(
          FlashcardItem(
            id: nextId('fc'),
            front: front,
            back: back,
            hint: 'Chapter: ${ch.title}',
            tag: t.isWeak ? 'Weak Priority' : 'Syllabus Recall',
            isStarred: t.isWeak,
          ),
        );
      }
    }
    if (built.isEmpty) return null;

    return createDeck(
      title: '${subject.name} — Syllabus Recall Deck',
      subjectName: subject.name,
      description:
          'Auto-synced from your ${subject.name} syllabus (${built.length} active-recall cards).',
      colorIndex: subject.colorIndex,
      iconIndex: subject.iconIndex,
      initialCards: built,
    );
  }

  /// Imports one of the built-in high-yield Indian Board / JEE / NEET starter packs.
  FlashcardDeck importStarterPack(String packId) {
    final _StarterDeckSpec spec = FlashcardStarterPacks.all.firstWhere(
      (p) => p.id == packId,
      orElse: () => FlashcardStarterPacks.all.first,
    );
    final List<FlashcardItem> items = spec.cards
        .map(
          (c) => FlashcardItem(
            id: nextId('fc'),
            front: c.front,
            back: c.back,
            hint: c.hint,
            tag: c.tag,
          ),
        )
        .toList();
    return createDeck(
      title: spec.title,
      subjectName: spec.subject,
      description: spec.description,
      colorIndex: spec.colorIndex,
      iconIndex: spec.iconIndex,
      initialCards: items,
    );
  }

  /// Returns all due cards across the entire vault paired with their deck ID & color.
  List<({FlashcardDeck deck, FlashcardItem card})> get allDueEntries {
    final List<({FlashcardDeck deck, FlashcardItem card})> out = [];
    for (final FlashcardDeck d in decks) {
      for (final FlashcardItem c in d.cards) {
        if (c.isDueNow) {
          out.add((deck: d, card: c));
        }
      }
    }
    return out;
  }

  String _fmtMins(int m) {
    final int h = m ~/ 60;
    final int rem = m % 60;
    if (h == 0) return '${rem}m';
    if (rem == 0) return '${h}h';
    return '${h}h ${rem}m';
  }
}

class _StarterCardSpec {
  final String front;
  final String back;
  final String hint;
  final String tag;

  const _StarterCardSpec({
    required this.front,
    required this.back,
    this.hint = '',
    this.tag = 'Formula',
  });
}

class _StarterDeckSpec {
  final String id;
  final String title;
  final String subject;
  final String description;
  final int colorIndex;
  final int iconIndex;
  final List<_StarterCardSpec> cards;

  const _StarterDeckSpec({
    required this.id,
    required this.title,
    required this.subject,
    required this.description,
    required this.colorIndex,
    required this.iconIndex,
    required this.cards,
  });
}

/// Curated High-Yield Starter Packs for Indian Boards, JEE & NEET.
class FlashcardStarterPacks {
  static const List<_StarterDeckSpec> all = [
    _StarterDeckSpec(
      id: 'pack_phy_12',
      title: 'Class 12 Physics — Gold Formulas',
      subject: 'Physics',
      description:
          'Electrostatics, Current, Magnetism, AC, Optics & Modern Physics must-know formulas.',
      colorIndex: 0,
      iconIndex: 0,
      cards: [
        _StarterCardSpec(
          front: 'Gauss\'s Law in Electrostatics (Integral Form)',
          back: 'Φ = ∮ E · dA = q_enclosed / ε₀\n\n• ε₀ = 8.854 × 10⁻¹² C² N⁻¹ m⁻²\n• Flux depends ONLY on enclosed charge, not shape/size.',
          hint: 'Relates electric flux to enclosed charge',
          tag: 'Formula',
        ),
        _StarterCardSpec(
          front: 'Electric Field due to an Infinite Line Charge (linear density λ)',
          back: 'E = λ / (2πε₀r) = 2kλ / r\n\n• Direction: radially outward for +λ\n• Varies inversely with distance (1/r).',
          hint: 'Derived using a cylindrical Gaussian surface',
          tag: 'Formula',
        ),
        _StarterCardSpec(
          front: 'Capacitance of Parallel Plate Capacitor with Dielectric Slab (thickness t)',
          back: 'C = ε₀A / [ d − t + (t / K) ]\n\n• If completely filled (t = d): C = K ε₀A / d\n• Energy stored: U = ½CV² = Q² / 2C.',
          hint: 'Effective air distance reduces by t(1 − 1/K)',
          tag: 'Formula',
        ),
        _StarterCardSpec(
          front: 'Drift Velocity (v_d) & Current Relation',
          back: 'v_d = (e E τ) / m\nI = n e A v_d\n\n• τ = relaxation time\n• Mobility μ = v_d / E = eτ / m.',
          hint: 'Connects microscopic electron drift to macroscopic current I',
          tag: 'Formula',
        ),
        _StarterCardSpec(
          front: 'Magnetic Field at the Centre of a Circular Current Loop (N turns)',
          back: 'B = (μ₀ N I) / (2 R)\n\n• Along axis at distance x: B = μ₀ N I R² / [2(R² + x²)^(3/2)].',
          hint: 'From Biot-Savart Law; check factor of 2 in denominator',
          tag: 'Formula',
        ),
        _StarterCardSpec(
          front: 'LCR Series Circuit Impedance (Z) & Resonance Frequency (f₀)',
          back: 'Z = √[ R² + (X_L − X_C)² ]\nf₀ = 1 / (2π √(LC))\n\n• At resonance: X_L = X_C, Z = R (min), Power factor cos φ = 1.',
          hint: 'Inductive reactance cancels capacitive reactance at resonance',
          tag: 'Formula',
        ),
        _StarterCardSpec(
          front: 'Lens Maker\'s Formula',
          back: '1/f = (n₂₁ − 1) [ (1/R₁) − (1/R₂) ]\n\n• Sign convention: R₁ > 0, R₂ < 0 for a biconvex lens.\n• If dipped in liquid with n_liquid > n_lens, convex acts as diverging!',
          hint: 'Relates focal length to refractive index & two radii',
          tag: 'PYQ Trap',
        ),
        _StarterCardSpec(
          front: 'YDSE Fringe Width (β) & Constructive Interference Condition',
          back: 'β = λ D / d\n\n• Bright fringe path diff: Δx = nλ\n• Dark fringe path diff: Δx = (2n − 1) λ/2\n• In medium of index μ: β\' = β / μ.',
          hint: 'Directly proportional to wavelength λ and screen distance D',
          tag: 'Formula',
        ),
        _StarterCardSpec(
          front: 'Einstein\'s Photoelectric Equation & Stopping Potential (V₀)',
          back: 'K_max = e V₀ = hν − φ₀ = (hc / λ) − φ₀\n\n• φ₀ = hν₀ (Work function)\n• K_max depends ONLY on frequency, NOT intensity!',
          hint: 'Intensity changes photocurrent, frequency changes K_max',
          tag: 'PYQ Trap',
        ),
        _StarterCardSpec(
          front: 'Bohr\'s Radius & Energy of nth Orbit (Hydrogen-like Atom)',
          back: 'r_n = 0.529 × (n² / Z) Å\nE_n = −13.6 × (Z² / n²) eV\n\n• Total E = −KE = PE / 2.',
          hint: 'Ground state of H (n=1, Z=1) is −13.6 eV',
          tag: 'Formula',
        ),
      ],
    ),
    _StarterDeckSpec(
      id: 'pack_org_chem',
      title: 'Organic Chemistry — Named Reactions',
      subject: 'Chemistry',
      description:
          'Top high-weightage Class 12 / JEE / NEET named reactions with reagents & products.',
      colorIndex: 1,
      iconIndex: 0,
      cards: [
        _StarterCardSpec(
          front: 'Aldol Condensation — Condition, Reagent & Product',
          back: '• Condition: Aldehyde/Ketone MUST have at least one α-Hydrogen.\n• Reagent: Dilute NaOH (followed by Δ).\n• Product: β-hydroxy aldehyde (Aldol) → α,β-unsaturated carbonyl.',
          hint: 'Think α-H + dilute base',
          tag: 'Named Reaction',
        ),
        _StarterCardSpec(
          front: 'Cannizzaro Reaction — Condition & Products',
          back: '• Condition: Aldehydes with NO α-Hydrogen (e.g., HCHO, Benzaldehyde).\n• Reagent: Conc. NaOH / KOH.\n• Product: Disproportionation → 1° Alcohol + Carboxylate salt.',
          hint: 'Opposite condition of Aldol; uses concentrated base',
          tag: 'Named Reaction',
        ),
        _StarterCardSpec(
          front: 'Reimer-Tiemann Reaction',
          back: '• Reactants: Phenol + CHCl₃ + aq. NaOH (then H⁺).\n• Product: Salicylaldehyde (2-hydroxybenzaldehyde, major ortho).\n• Intermediate: Dichlorocarbene (:CCl₂).',
          hint: 'Introduces −CHO group at ortho position of phenol',
          tag: 'Named Reaction',
        ),
        _StarterCardSpec(
          front: 'Hoffmann Bromamide Degradation Reaction',
          back: 'R−CONH₂ + Br₂ + 4 NaOH → R−NH₂ + Na₂CO₃ + 2NaBr + 2H₂O\n\n• Step-down reaction: Primary amine formed has ONE carbon LESS than amide!',
          hint: 'Used to step down carbon chain by 1',
          tag: 'PYQ Trap',
        ),
        _StarterCardSpec(
          front: 'Gabriel Phthalimide Synthesis — Limitation?',
          back: '• Used to prepare pure aliphatic 1° amines (Phthalimide + KOH + R−X).\n• LIMITATION: Aromatic 1° amines (like Aniline) CANNOT be prepared because aryl halides don\'t undergo nucleophilic substitution easily.',
          hint: 'Check why Aniline cannot be made by this method',
          tag: 'PYQ Trap',
        ),
        _StarterCardSpec(
          front: 'Williamson Ether Synthesis — Best Substrate Choice',
          back: 'R−O⁻Na⁺ + R\'−X → R−O−R\' + NaX (SN2 mechanism)\n\n• For unsymmetrical ethers with 3° group: Alkyl halide MUST be 1° and Alkoxide should be 3° (else elimination gives alkene!).',
          hint: 'SN2 favours least hindered alkyl halide',
          tag: 'Named Reaction',
        ),
        _StarterCardSpec(
          front: 'Sandmeyer vs Gattermann Reaction',
          back: '• Converts Benzene Diazonium Chloride (ArN₂⁺Cl⁻) to Ar−Cl / Ar−Br / Ar−CN.\n• Sandmeyer uses Cu₂Cl₂/HCl or CuCN/KCN (better yield).\n• Gattermann uses Copper powder + HCl/HBr.',
          hint: 'Both start from diazonium salt at 0–5°C',
          tag: 'Named Reaction',
        ),
        _StarterCardSpec(
          front: 'Rosenmund Reduction',
          back: 'R−COCl + H₂ —(Pd / BaSO₄)→ R−CHO + HCl\n\n• BaSO₄ poisons the Pd catalyst so aldehyde does NOT over-reduce to alcohol.',
          hint: 'Acid chloride to aldehyde using poisoned catalyst',
          tag: 'Named Reaction',
        ),
      ],
    ),
    _StarterDeckSpec(
      id: 'pack_math_12',
      title: 'Maths — Calculus & Vectors Shortcuts',
      subject: 'Mathematics',
      description:
          'Integration properties, ILATE, Differential Equations, 3D Geometry & Bayes Theorem.',
      colorIndex: 4,
      iconIndex: 1,
      cards: [
        _StarterCardSpec(
          front: 'King\'s Property of Definite Integrals',
          back: '∫[a to b] f(x) dx = ∫[a to b] f(a + b − x) dx\n\n• Special case [0 to a]: ∫ f(x) dx = ∫ f(a − x) dx.\n• Best trick for sin^n(x) / (sin^n(x) + cos^n(x)) = (b − a) / 2!',
          hint: 'Add original integral I and transformed integral I → 2I',
          tag: 'Shortcut',
        ),
        _StarterCardSpec(
          front: 'Integration by Parts & ILATE Priority Rule',
          back: '∫ u·v dx = u ∫v dx − ∫ [ (du/dx) · ∫v dx ] dx\n\n• Choose u (1st function) in order:\nI (Inverse trig) → L (Log) → A (Algebraic) → T (Trig) → E (Exponential).',
          hint: 'Remember the acronym I-L-A-T-E',
          tag: 'Formula',
        ),
        _StarterCardSpec(
          front: 'Euler\'s Special Integral: ∫ eˣ [ f(x) + f\'(x) ] dx',
          back: '∫ eˣ [ f(x) + f\'(x) ] dx = eˣ · f(x) + C\n\n• Super high-yield Board & JEE shortcut!',
          hint: 'Spot a function and its exact derivative inside the bracket',
          tag: 'Shortcut',
        ),
        _StarterCardSpec(
          front: 'Linear Differential Equation (Integrating Factor Method)',
          back: 'Form: dy/dx + P(x)·y = Q(x)\n\n• Integrating Factor: IF = e^(∫ P dx)\n• General Solution: y · (IF) = ∫ Q · (IF) dx + C.',
          hint: 'Always make coefficient of dy/dx equal to 1 first',
          tag: 'Formula',
        ),
        _StarterCardSpec(
          front: 'Shortest Distance Between Two Skew Lines in 3D',
          back: 'Lines: r = a₁ + λb₁ and r = a₂ + μb₂\n\nd = | (b₁ × b₂) · (a₂ − a₁) | / | b₁ × b₂ |\n\n• If parallel (b₁ = b₂ = b): d = | b × (a₂ − a₁) | / |b|.',
          hint: 'Projection of (a₂ − a₁) onto the common perpendicular (b₁ × b₂)',
          tag: 'Formula',
        ),
        _StarterCardSpec(
          front: 'Bayes\' Theorem Formula',
          back: 'P(Eᵢ | A) = [ P(Eᵢ) · P(A | Eᵢ) ] / Σ [ P(Eⱼ) · P(A | Eⱼ) ]\n\n• Used for reverse probability (finding cause given the observed outcome A).',
          hint: 'Favourable branch divided by sum of all branches',
          tag: 'Formula',
        ),
      ],
    ),
    _StarterDeckSpec(
      id: 'pack_bio_ncert',
      title: 'Biology / NEET — High-Yield NCERT Traps',
      subject: 'Biology',
      description:
          'Genetics, Biotech PCR, Immunity & Reproduction line-by-line NCERT concepts.',
      colorIndex: 3,
      iconIndex: 2,
      cards: [
        _StarterCardSpec(
          front: '3 Steps of PCR (Polymerase Chain Reaction) & Enzyme Used',
          back: '1. Denaturation (~94°C) — dsDNA separates\n2. Annealing (~55°C) — Primers bind\n3. Extension (~72°C) — Taq DNA polymerase synthesizes strand\n\n• Source of Taq polymerase: Thermus aquaticus (thermostable).',
          hint: 'D → A → E order; heat-stable bacterium',
          tag: 'Concept',
        ),
        _StarterCardSpec(
          front: 'Lac Operon — Role of Lactose & Structural Genes (z, y, a)',
          back: '• Lactose (Allolactose) acts as INDUCER — binds & inactivates repressor.\n• z gene → β-galactosidase\n• y gene → Permease\n• a gene → Transacetylase.',
          hint: 'Negative regulation by repressor protein',
          tag: 'Concept',
        ),
        _StarterCardSpec(
          front: 'Double Fertilisation in Angiosperms (Products & Ploidy)',
          back: '1. Syngamy: Male gamete (n) + Egg (n) → Zygote (2n)\n2. Triple Fusion: Male gamete (n) + 2 Polar nuclei (n+n) → PEN (3n, Triploid Endosperm).',
          hint: 'Unique to flowering plants (angiosperms)',
          tag: 'PYQ Trap',
        ),
        _StarterCardSpec(
          front: 'Hardy-Weinberg Equilibrium Equation & 5 Disturbing Factors',
          back: 'p + q = 1  and  p² + 2pq + q² = 1\n\n• 5 Factors affecting equilibrium:\n1. Gene migration/flow\n2. Genetic drift\n3. Mutation\n4. Genetic recombination\n5. Natural selection.',
          hint: '2pq represents heterozygous frequency',
          tag: 'Formula',
        ),
      ],
    ),
  ];
}
