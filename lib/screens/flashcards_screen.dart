import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';
import '../models/flashcard_models.dart';
import '../models/syllabus_models.dart';
import '../theme/app_theme.dart';
import '../widgets/study_animations.dart';

class FlashcardsScreen extends StatefulWidget {
  final AppSettingsController settings;
  final SyllabusController syllabus;
  final String? initialSubject;

  const FlashcardsScreen({
    super.key,
    required this.settings,
    required this.syllabus,
    this.initialSubject,
  });

  /// Opens the 3D Flashcards Vault with a smooth depth-bloom transition.
  static Future<void> open(
    BuildContext context, {
    required AppSettingsController settings,
    required SyllabusController syllabus,
    String? initialSubject,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 360),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => FlashcardsScreen(
          settings: settings,
          syllabus: syllabus,
          initialSubject: initialSubject,
        ),
        transitionsBuilder: (_, animation, __, child) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutExpo,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  final FlashcardsController _vault = FlashcardsController.instance;
  late final TextEditingController _searchCtrl;
  String _filter = 'all'; // all | due | starred
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    final String initSubj = (widget.initialSubject ?? '').trim();
    _searchQuery = initSubj;
    _searchCtrl = TextEditingController(text: initSubj);
    _vault.ensureLoaded();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ---- LAUNCH 3D STUDY SESSION ----

  void _launchStudySession({
    required String title,
    required Color accentColor,
    required List<({FlashcardDeck deck, FlashcardItem card})> queue,
  }) {
    if (queue.isEmpty) {
      _toast('No cards to study in this set yet — add cards or import a Starter Pack!');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _Flashcard3DStudyPage(
          settings: widget.settings,
          vault: _vault,
          sessionTitle: title,
          accentColor: accentColor,
          initialQueue: queue,
        ),
      ),
    );
  }

  void _openDeckDetail(FlashcardDeck deck) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _DeckDetailPage(
          settings: widget.settings,
          vault: _vault,
          deckId: deck.id,
        ),
      ),
    );
  }

  // ---- DIALOGS: CREATE/EDIT DECK, STARTER PACKS, SYNC FROM SYLLABUS ----

  Future<void> _showDeckEditorDialog({FlashcardDeck? existing}) async {
    final TextEditingController titleCtrl =
        TextEditingController(text: existing?.title ?? '');
    final TextEditingController subjectCtrl =
        TextEditingController(text: existing?.subjectName ?? '');
    final TextEditingController descCtrl =
        TextEditingController(text: existing?.description ?? '');
    int colorIndex =
        existing?.colorIndex ?? (_vault.decks.length % kSubjectColors.length);
    int iconIndex =
        existing?.iconIndex ?? (_vault.decks.length % kSubjectIcons.length);

    final List<String> quickSubjects = [
      ...widget.syllabus.subjects.map((s) => s.name),
      if (widget.syllabus.subjects.isEmpty) ...[
        'Physics',
        'Chemistry',
        'Mathematics',
        'Biology',
      ],
    ];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(existing == null ? 'Create Flashcard Deck' : 'Edit Deck'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      autofocus: existing == null,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Deck Title *',
                        hintText: 'e.g., Electrostatics Formulas, Organic Traps',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: subjectCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Subject',
                        hintText: 'e.g., Physics, Chemistry, Maths',
                      ),
                    ),
                    if (quickSubjects.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: quickSubjects.take(6).map((s) {
                          return ActionChip(
                            label: Text(s, style: const TextStyle(fontSize: 11.5)),
                            onPressed: () =>
                                setDialogState(() => subjectCtrl.text = s),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Short Description (Optional)',
                        hintText: 'What is inside this deck?',
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Deck Color',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(kSubjectColors.length, (i) {
                        final bool sel = i == colorIndex;
                        return InkWell(
                          onTap: () => setDialogState(() => colorIndex = i),
                          borderRadius: BorderRadius.circular(99),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: kSubjectColors[i],
                              shape: BoxShape.circle,
                              border: sel
                                  ? Border.all(
                                      color:
                                          Theme.of(ctx).colorScheme.onSurface,
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                            child: sel
                                ? const Icon(Icons.check_rounded,
                                    color: Colors.white, size: 16)
                                : null,
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Deck Icon',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(kSubjectIcons.length, (i) {
                        final bool sel = i == iconIndex;
                        final Color c = kSubjectColors[colorIndex];
                        return InkWell(
                          onTap: () => setDialogState(() => iconIndex = i),
                          borderRadius: BorderRadius.circular(11),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: sel ? c.withAlpha(36) : Colors.transparent,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: sel ? c : Theme.of(ctx).dividerColor,
                                width: sel ? 2 : 1,
                              ),
                            ),
                            child: Icon(
                              kSubjectIcons[i],
                              size: 19,
                              color: sel ? c : null,
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (titleCtrl.text.trim().isEmpty) return;
                  if (existing == null) {
                    final FlashcardDeck created = _vault.createDeck(
                      title: titleCtrl.text,
                      subjectName: subjectCtrl.text,
                      description: descCtrl.text,
                      colorIndex: colorIndex,
                      iconIndex: iconIndex,
                    );
                    Navigator.pop(ctx);
                    _openDeckDetail(created);
                  } else {
                    _vault.updateDeck(
                      deckId: existing.id,
                      title: titleCtrl.text,
                      subjectName: subjectCtrl.text,
                      description: descCtrl.text,
                      colorIndex: colorIndex,
                      iconIndex: iconIndex,
                    );
                    Navigator.pop(ctx);
                  }
                },
                child: Text(existing == null ? 'Create & Add Cards' : 'Save'),
              ),
            ],
          );
        },
      ),
    );

    titleCtrl.dispose();
    subjectCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _showStarterPacksSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withAlpha(110),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'High-Yield Exam Starter Packs',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Import battle-tested Board, JEE & NEET formula decks into your 3D Vault in 1 tap.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(ctx).hintColor,
                  ),
                ),
                const SizedBox(height: 14),
                ...FlashcardStarterPacks.all.map((pack) {
                  final Color c = kSubjectColors[
                      pack.colorIndex % kSubjectColors.length];
                  return Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: c.withAlpha(80)),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      leading: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: c.withAlpha(32),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          kSubjectIcons[pack.iconIndex % kSubjectIcons.length],
                          color: c,
                        ),
                      ),
                      title: Text(
                        pack.title,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${pack.cards.length} cards • ${pack.description}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () {
                          final FlashcardDeck added =
                              _vault.importStarterPack(pack.id);
                          Navigator.pop(ctx);
                          _toast(
                            'Imported "${added.title}" (${added.totalCards} cards)!',
                          );
                        },
                        child: const Text('Import'),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showSyncFromSyllabusSheet() async {
    final List<SubjectItem> subs =
        widget.syllabus.subjects.where((s) => s.totalTopics > 0).toList();
    if (subs.isEmpty) {
      _toast('Add subjects in the Syllabus tab first to auto-generate decks!');
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withAlpha(110),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Auto-Generate From Syllabus',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Turns all topics & notes of a subject into an Active Recall 3D Flashcard Deck.',
              style: TextStyle(fontSize: 12.5, color: Theme.of(ctx).hintColor),
            ),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: subs.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final SubjectItem sub = subs[i];
                  return Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                      side: BorderSide(color: sub.color.withAlpha(80)),
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: sub.color.withAlpha(32),
                        child: Icon(sub.icon, color: sub.color, size: 20),
                      ),
                      title: Text(
                        sub.name,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${sub.chapters.length} chapters • ${sub.totalTopics} recall cards',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () {
                          final FlashcardDeck? deck =
                              _vault.generateDeckFromSyllabusSubject(sub);
                          Navigator.pop(ctx);
                          if (deck != null) {
                            _toast(
                              'Created "${deck.title}" with ${deck.totalCards} cards!',
                            );
                          }
                        },
                        child: const Text('Build'),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteDeck(FlashcardDeck deck) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${deck.title}"?'),
        content: Text(
          'All ${deck.totalCards} flashcard(s) inside this deck will be permanently removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppStatusColors.danger,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      _vault.deleteDeck(deck.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.settings, widget.syllabus, _vault]),
      builder: (context, _) {
        final AppSettingsController s = widget.settings;
        final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
        final bool isDark = s.isDarkOrAmoled;
        final bool isAmoled = s.themeModeIndex == 2;
        final Color primary = s.accentColor;
        final Color secondary = s.secondaryColor;

        final List<FlashcardDeck> visibleDecks = _vault.decks.where((d) {
          if (_searchQuery.trim().isNotEmpty) {
            final String q = _searchQuery.trim().toLowerCase();
            final bool hit = d.title.toLowerCase().contains(q) ||
                d.subjectName.toLowerCase().contains(q) ||
                d.cards.any((c) =>
                    c.front.toLowerCase().contains(q) ||
                    c.back.toLowerCase().contains(q));
            if (!hit) return false;
          }
          if (_filter == 'due') return d.dueCount > 0;
          if (_filter == 'starred') return d.starredCount > 0;
          return true;
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primary, AppStatusColors.pink],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.style_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  '3D Flashcards Vault',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(2.5),
              child: AnimatedGradientBar(
                height: 2.5,
                colors: [
                  primary.withAlpha(200),
                  AppStatusColors.pink.withAlpha(165),
                  secondary.withAlpha(185),
                ],
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Starter Formula Packs',
                onPressed: _showStarterPacksSheet,
                icon: const Icon(Icons.auto_awesome_rounded),
              ),
              IconButton(
                tooltip: 'New Deck',
                onPressed: () => _showDeckEditorDialog(),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: AmbientAuraBackdrop(
            primary: primary,
            secondary: secondary,
            isDark: isDark,
            isAmoled: isAmoled,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final bool isWide = constraints.maxWidth >= 820;
                final double pad = isWide ? 24 : 16;

                return SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: pad, vertical: 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StaggeredEntrance(
                            delayMs: 0,
                            child: _buildVaultHeroBanner(
                              primary: primary,
                              secondary: secondary,
                              isWide: isWide,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Search + Filter Row
                          if (_vault.decks.isNotEmpty) ...[
                            StaggeredEntrance(
                              delayMs: 70,
                              child: _buildFilterToolbar(
                                palette: palette,
                                primary: primary,
                                isDark: isDark,
                                isWide: isWide,
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          if (_vault.decks.isEmpty)
                            StaggeredEntrance(
                              delayMs: 100,
                              child: _buildEmptyVaultState(
                                palette: palette,
                                primary: primary,
                                isDark: isDark,
                              ),
                            )
                          else if (visibleDecks.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: palette.surface,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: primary.withAlpha(65)),
                              ),
                              child: Column(
                                children: [
                                  Icon(Icons.style_outlined,
                                      size: 40, color: primary),
                                  const SizedBox(height: 10),
                                  Text(
                                    _searchQuery.isNotEmpty
                                        ? 'No decks found for "$_searchQuery" yet'
                                        : 'No decks match your filter.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Generate a deck from your Syllabus, import a Starter Pack, or view all decks.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      FilledButton.tonalIcon(
                                        onPressed: _showSyncFromSyllabusSheet,
                                        icon: const Icon(Icons.sync_rounded,
                                            size: 17),
                                        label: const Text('Sync From Syllabus'),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: _showStarterPacksSheet,
                                        icon: const Icon(
                                            Icons.auto_awesome_rounded,
                                            size: 17),
                                        label: const Text('Starter Packs'),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          _searchCtrl.clear();
                                          setState(() {
                                            _searchQuery = '';
                                            _filter = 'all';
                                          });
                                        },
                                        child: const Text('Show All Decks'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            )
                          else
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: isWide ? 2 : 1,
                                mainAxisSpacing: 14,
                                crossAxisSpacing: 14,
                                mainAxisExtent: 192,
                              ),
                              itemCount: visibleDecks.length,
                              itemBuilder: (context, idx) {
                                final FlashcardDeck deck = visibleDecks[idx];
                                return StaggeredEntrance(
                                  delayMs: 90 + (idx * 45).clamp(0, 260),
                                  child: _buildDeckCard(
                                    deck: deck,
                                    palette: palette,
                                    isDark: isDark,
                                  ),
                                );
                              },
                            ),
                          const SizedBox(height: 28),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildVaultHeroBanner({
    required Color primary,
    required Color secondary,
    required bool isWide,
  }) {
    final Color mid =
        Color.lerp(primary, AppStatusColors.violet, 0.52) ?? primary;
    final Color endCol =
        Color.lerp(AppStatusColors.pink, secondary, 0.45) ?? secondary;
    final int due = _vault.totalDueCards;
    final int masteredPct = (_vault.overallMastery * 100).round();

    Widget statTag(IconData icon, String label) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(36),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white.withAlpha(75)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: Colors.amberAccent),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    final Widget orb = LiquidWaveProgress(
      progress: _vault.overallMastery,
      color: Colors.white,
      size: 92,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedCounterText(
            value: masteredPct,
            formatter: (v) => '${v.round()}%',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: _vault.overallMastery > 0.55 ? primary : Colors.white,
            ),
          ),
          Text(
            'Mastered',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: _vault.overallMastery > 0.55
                  ? primary
                  : Colors.white.withAlpha(225),
            ),
          ),
        ],
      ),
    );

    final Widget infoCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            statTag(Icons.bolt_rounded, '$due Due Today'),
            statTag(Icons.style_rounded, '${_vault.totalCards} Total Cards'),
            statTag(Icons.verified_rounded,
                '${_vault.totalMasteredCards} Mastered'),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'Active Recall in 3D',
          style: TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Flip formulas, swipe left/right to rate memory, and let Spaced Repetition lock concepts before exam day.',
          style: TextStyle(
            color: Colors.white.withAlpha(232),
            fontSize: 13,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (due > 0)
              SpringTapScale(
                child: ElevatedButton.icon(
                  onPressed: () => _launchStudySession(
                    title: 'All Due Cards ($due)',
                    accentColor: primary,
                    queue: _vault.allDueEntries,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: primary,
                    elevation: 4,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 19),
                  label: Text(
                    'Study $due Due Cards',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            SpringTapScale(
              child: OutlinedButton.icon(
                onPressed: _showStarterPacksSheet,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withAlpha(28),
                  side: BorderSide(color: Colors.white.withAlpha(150)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                label: const Text(
                  'Starter Packs',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            SpringTapScale(
              child: OutlinedButton.icon(
                onPressed: _showSyncFromSyllabusSheet,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withAlpha(24),
                  side: BorderSide(color: Colors.white.withAlpha(140)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.sync_rounded, size: 17),
                label: const Text(
                  'Sync Syllabus',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            SpringTapScale(
              child: OutlinedButton.icon(
                onPressed: () => _showDeckEditorDialog(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withAlpha(22),
                  side: BorderSide(color: Colors.white.withAlpha(130)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('New Deck'),
              ),
            ),
          ],
        ),
      ],
    );

    return NeonCometBorder(
      primaryColor: Colors.white.withAlpha(215),
      secondaryColor: Colors.amberAccent,
      borderRadius: 26,
      strokeWidth: 2.2,
      child: ShimmerSweep(
        borderRadius: BorderRadius.circular(26),
        duration: const Duration(milliseconds: 4400),
        child: Container(
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primary, mid, endCol],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: primary.withAlpha(86),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                top: -45,
                right: -30,
                child: Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withAlpha(24),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: isWide
                    ? Row(
                        children: [
                          Expanded(child: infoCol),
                          const SizedBox(width: 22),
                          GentleFloat(distance: 4.0, child: orb),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              GentleFloat(distance: 3.5, child: orb),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      '3D Active Recall',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '$due due • ${_vault.totalCards} cards • ${_vault.totalReviewsDone} reviews',
                                      style: TextStyle(
                                        color: Colors.white.withAlpha(225),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (due > 0)
                                SpringTapScale(
                                  child: ElevatedButton.icon(
                                    onPressed: () => _launchStudySession(
                                      title: 'All Due Cards ($due)',
                                      accentColor: primary,
                                      queue: _vault.allDueEntries,
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: primary,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(13),
                                      ),
                                    ),
                                    icon: const Icon(Icons.play_arrow_rounded,
                                        size: 18),
                                    label: Text(
                                      'Study $due Due',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w900),
                                    ),
                                  ),
                                ),
                              OutlinedButton.icon(
                                onPressed: _showStarterPacksSheet,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor: Colors.white.withAlpha(28),
                                  side: BorderSide(
                                      color: Colors.white.withAlpha(140)),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                                icon: const Icon(Icons.auto_awesome_rounded,
                                    size: 16),
                                label: const Text('Starter Packs'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _showSyncFromSyllabusSheet,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor: Colors.white.withAlpha(24),
                                  side: BorderSide(
                                      color: Colors.white.withAlpha(130)),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                                icon: const Icon(Icons.sync_rounded, size: 16),
                                label: const Text('Sync Syllabus'),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterToolbar({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required bool isWide,
  }) {
    final Widget search = TextField(
      controller: _searchCtrl,
      decoration: InputDecoration(
        hintText: 'Search decks, formulas, or answers...',
        prefixIcon: Icon(Icons.search_rounded, size: 20, color: primary),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                tooltip: 'Clear filter',
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _searchQuery = '');
                },
              )
            : null,
        isDense: true,
        filled: true,
        fillColor:
            isDark ? Colors.white.withAlpha(14) : Colors.white.withAlpha(220),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: primary.withAlpha(55)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: primary.withAlpha(55)),
        ),
      ),
      onChanged: (v) => setState(() => _searchQuery = v),
    );

    Widget pill(String id, String label, Color c) {
      final bool sel = _filter == id;
      return SpringTapScale(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _filter = id);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            gradient: sel
                ? LinearGradient(colors: [c, AppStatusColors.violet])
                : null,
            color: sel
                ? null
                : (isDark
                    ? Colors.white.withAlpha(14)
                    : Colors.white.withAlpha(212)),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: sel ? c : c.withAlpha(55),
              width: sel ? 1.5 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: sel ? FontWeight.w800 : FontWeight.w700,
              color: sel
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF1E293B)),
            ),
          ),
        ),
      );
    }

    final Widget pills = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        pill('all', 'All Decks (${_vault.decks.length})', primary),
        pill('due', 'Due Now (${_vault.totalDueCards})', AppStatusColors.warning),
        pill('starred', 'Starred (${_vault.totalStarredCards})',
            AppStatusColors.pink),
      ],
    );

    if (isWide) {
      return Row(
        children: [
          SizedBox(width: 300, child: search),
          const SizedBox(width: 14),
          Expanded(child: Align(alignment: Alignment.centerRight, child: pills)),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        search,
        const SizedBox(height: 10),
        pills,
      ],
    );
  }

  Widget _buildEmptyVaultState({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [primary.withAlpha(36), const Color(0xD9121A34)]
              : [Colors.white.withAlpha(235), primary.withAlpha(18)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: primary.withAlpha(65)),
      ),
      child: Column(
        children: [
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [primary, AppStatusColors.pink],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: primary.withAlpha(85),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.style_rounded,
              color: Colors.white,
              size: 34,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Your 3D Flashcards Vault is Ready',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            'Import ready-made Physics, Organic Chemistry, Maths & Biology formula decks in 1 tap, auto-sync from your Syllabus, or create your own custom deck.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: palette.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              SpringTapScale(
                child: FilledButton.icon(
                  onPressed: _showStarterPacksSheet,
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('Browse Starter Packs'),
                ),
              ),
              SpringTapScale(
                child: FilledButton.tonalIcon(
                  onPressed: _showSyncFromSyllabusSheet,
                  icon: const Icon(Icons.sync_rounded, size: 18),
                  label: const Text('Generate From Syllabus'),
                ),
              ),
              SpringTapScale(
                child: OutlinedButton.icon(
                  onPressed: () => _showDeckEditorDialog(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Create Custom Deck'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDeckCard({
    required FlashcardDeck deck,
    required AppPalette palette,
    required bool isDark,
  }) {
    final int pct = (deck.masteryProgress * 100).round();
    final Color c = deck.color;

    return TiltPressCard(
      onTap: () => _openDeckDetail(deck),
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [c.withAlpha(46), const Color(0xD9121A34)]
                : [Colors.white.withAlpha(242), c.withAlpha(24)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDark ? c.withAlpha(92) : c.withAlpha(68),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: c.withAlpha(isDark ? 30 : 22),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        c,
                        Color.lerp(c, AppStatusColors.violet, 0.45) ?? c,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(deck.icon, color: Colors.white, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        deck.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${deck.subjectName} • ${deck.totalCards} cards',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: palette.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  onSelected: (v) {
                    if (v == 'edit') {
                      _showDeckEditorDialog(existing: deck);
                    } else if (v == 'delete') {
                      _confirmDeleteDeck(deck);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit Deck')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete Deck',
                        style: TextStyle(color: AppStatusColors.danger),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Spacer(),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: (deck.dueCount > 0
                            ? AppStatusColors.warning
                            : AppStatusColors.success)
                        .withAlpha(28),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    deck.dueCount > 0
                        ? '${deck.dueCount} Due Now'
                        : 'All Caught Up',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: deck.dueCount > 0
                          ? AppStatusColors.warning
                          : AppStatusColors.success,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '$pct% mastered',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: c,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: deck.masteryProgress,
                minHeight: 6.5,
                backgroundColor: c.withAlpha(32),
                valueColor: AlwaysStoppedAnimation<Color>(c),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SpringTapScale(
                    onTap: () {
                      final List<FlashcardItem> dueCards =
                          deck.cards.where((card) => card.isDueNow).toList();
                      final List<FlashcardItem> studyList =
                          dueCards.isNotEmpty ? dueCards : deck.cards;
                      _launchStudySession(
                        title: deck.title,
                        accentColor: c,
                        queue: studyList
                            .map((card) => (deck: deck, card: card))
                            .toList(),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            c,
                            Color.lerp(c, AppStatusColors.violet, 0.45) ?? c,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.threed_rotation_rounded,
                              color: Colors.white, size: 16),
                          SizedBox(width: 6),
                          Text(
                            'Study 3D',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SpringTapScale(
                  onTap: () => _openDeckDetail(deck),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 9,
                      horizontal: 14,
                    ),
                    decoration: BoxDecoration(
                      color: c.withAlpha(24),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.withAlpha(75)),
                    ),
                    child: Text(
                      'Cards',
                      style: TextStyle(
                        color: c,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// DECK DETAIL & CARD MANAGER PAGE (SINGLE ADD + BULK PASTE IMPORTER)
// =============================================================================

class _DeckDetailPage extends StatefulWidget {
  final AppSettingsController settings;
  final FlashcardsController vault;
  final String deckId;

  const _DeckDetailPage({
    required this.settings,
    required this.vault,
    required this.deckId,
  });

  @override
  State<_DeckDetailPage> createState() => _DeckDetailPageState();
}

class _DeckDetailPageState extends State<_DeckDetailPage> {
  String _query = '';
  bool _starredOnly = false;

  static const List<String> _cardTags = [
    'Formula',
    'Concept',
    'Definition',
    'Named Reaction',
    'PYQ Trap',
    'Shortcut',
  ];

  void _launchStudy(FlashcardDeck deck, {bool dueOnly = false}) {
    final List<FlashcardItem> list = dueOnly
        ? deck.cards.where((c) => c.isDueNow).toList()
        : (_starredOnly
            ? deck.cards.where((c) => c.isStarred).toList()
            : deck.cards);
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No cards available for this mode — add some cards first!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _Flashcard3DStudyPage(
          settings: widget.settings,
          vault: widget.vault,
          sessionTitle: deck.title,
          accentColor: deck.color,
          initialQueue: list.map((c) => (deck: deck, card: c)).toList(),
        ),
      ),
    );
  }

  Future<void> _showCardEditorDialog(
    FlashcardDeck deck, {
    FlashcardItem? existing,
  }) async {
    final TextEditingController frontCtrl =
        TextEditingController(text: existing?.front ?? '');
    final TextEditingController backCtrl =
        TextEditingController(text: existing?.back ?? '');
    final TextEditingController hintCtrl =
        TextEditingController(text: existing?.hint ?? '');
    String tag = existing?.tag ?? 'Formula';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add Flashcard' : 'Edit Flashcard'),
          content: SizedBox(
            width: 450,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: frontCtrl,
                    autofocus: existing == null,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Front (Question / Formula Name) *',
                      hintText: 'e.g., State Gauss\'s Law in Electrostatics',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: backCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Back (Answer / Formula / Key Points) *',
                      hintText: 'e.g., Φ = ∮ E·dA = q_enclosed / ε₀',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: hintCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Hint (Optional)',
                      hintText: 'Quick memory clue before flipping...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Card Tag',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _cardTags.map((t) {
                      return ChoiceChip(
                        label: Text(t),
                        selected: tag == t,
                        onSelected: (_) => setDialogState(() => tag = t),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (frontCtrl.text.trim().isEmpty ||
                    backCtrl.text.trim().isEmpty) {
                  return;
                }
                if (existing == null) {
                  widget.vault.addCard(
                    deckId: deck.id,
                    front: frontCtrl.text,
                    back: backCtrl.text,
                    hint: hintCtrl.text,
                    tag: tag,
                  );
                } else {
                  widget.vault.updateCard(
                    deckId: deck.id,
                    cardId: existing.id,
                    front: frontCtrl.text,
                    back: backCtrl.text,
                    hint: hintCtrl.text,
                    tag: tag,
                  );
                }
                Navigator.pop(ctx);
              },
              child: Text(existing == null ? 'Add Card' : 'Save'),
            ),
          ],
        ),
      ),
    );

    frontCtrl.dispose();
    backCtrl.dispose();
    hintCtrl.dispose();
  }

  Future<void> _showBulkImportDialog(FlashcardDeck deck) async {
    final TextEditingController textCtrl = TextEditingController();
    String tag = 'Formula';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.content_paste_rounded),
              SizedBox(width: 8),
              Expanded(child: Text('Bulk Paste Flashcards')),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Paste 1 card per line using "::", " - ", or "=" between Question & Answer:',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: textCtrl,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      hintText:
                          'Ohm Law :: V = I × R\nCoulomb Constant k :: 9 × 10⁹ N·m²/C²\nPower Factor :: cos φ = R / Z',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _cardTags.map((t) {
                      return ChoiceChip(
                        label: Text(t),
                        selected: tag == t,
                        onSelected: (_) => setDialogState(() => tag = t),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                final int count = widget.vault.importCardsFromBulkText(
                  deckId: deck.id,
                  rawText: textCtrl.text,
                  defaultTag: tag,
                );
                Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        count > 0
                            ? 'Imported $count flashcard(s) into "${deck.title}"!'
                            : 'No valid lines found. Use "Question :: Answer" format.',
                      ),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.bolt_rounded, size: 18),
              label: const Text('Import Cards'),
            ),
          ],
        ),
      ),
    );
    textCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.settings, widget.vault]),
      builder: (context, _) {
        final FlashcardDeck? deck = widget.vault.findDeck(widget.deckId);
        if (deck == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Deck')),
            body: const Center(child: Text('Deck not found.')),
          );
        }

        final AppSettingsController s = widget.settings;
        final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
        final bool isDark = s.isDarkOrAmoled;
        final bool isAmoled = s.themeModeIndex == 2;
        final Color c = deck.color;

        final List<FlashcardItem> visibleCards = deck.cards.where((card) {
          if (_starredOnly && !card.isStarred) return false;
          if (_query.trim().isNotEmpty) {
            final String q = _query.trim().toLowerCase();
            if (!card.front.toLowerCase().contains(q) &&
                !card.back.toLowerCase().contains(q) &&
                !card.tag.toLowerCase().contains(q)) {
              return false;
            }
          }
          return true;
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: Text(
              deck.title,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              IconButton(
                tooltip: 'Bulk Paste Cards',
                onPressed: () => _showBulkImportDialog(deck),
                icon: const Icon(Icons.content_paste_rounded),
              ),
              IconButton(
                tooltip: 'Add Card',
                onPressed: () => _showCardEditorDialog(deck),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: AmbientAuraBackdrop(
            primary: c,
            secondary: s.secondaryColor,
            isDark: isDark,
            isAmoled: isAmoled,
            child: Column(
              children: [
                // Deck Action Strip
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: SpringTapScale(
                                  onTap: () =>
                                      _launchStudy(deck, dueOnly: deck.dueCount > 0),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                      horizontal: 16,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          c,
                                          Color.lerp(c, AppStatusColors.violet,
                                                  0.45) ??
                                              c,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(15),
                                      boxShadow: [
                                        BoxShadow(
                                          color: c.withAlpha(80),
                                          blurRadius: 14,
                                          offset: const Offset(0, 5),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.threed_rotation_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          deck.dueCount > 0
                                              ? 'Study ${deck.dueCount} Due in 3D'
                                              : 'Practice All ${deck.totalCards} in 3D',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SpringTapScale(
                                child: FilledButton.tonalIcon(
                                  onPressed: () => _showCardEditorDialog(deck),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Card'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  decoration: InputDecoration(
                                    hintText: 'Search cards in this deck...',
                                    prefixIcon: Icon(
                                      Icons.search_rounded,
                                      size: 20,
                                      color: c,
                                    ),
                                    isDense: true,
                                    filled: true,
                                    fillColor: isDark
                                        ? Colors.white.withAlpha(14)
                                        : Colors.white.withAlpha(220),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide:
                                          BorderSide(color: c.withAlpha(55)),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide:
                                          BorderSide(color: c.withAlpha(55)),
                                    ),
                                  ),
                                  onChanged: (v) => setState(() => _query = v),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SpringTapScale(
                                onTap: () => setState(
                                    () => _starredOnly = !_starredOnly),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _starredOnly
                                        ? AppStatusColors.warning
                                        : (isDark
                                            ? Colors.white.withAlpha(14)
                                            : Colors.white.withAlpha(210)),
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(
                                      color: _starredOnly
                                          ? AppStatusColors.warning
                                          : palette.border,
                                    ),
                                  ),
                                  child: Icon(
                                    _starredOnly
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded,
                                    size: 20,
                                    color: _starredOnly
                                        ? Colors.white
                                        : AppStatusColors.warning,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Card List
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: visibleCards.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.style_outlined,
                                        size: 46, color: c),
                                    const SizedBox(height: 10),
                                    const Text(
                                      'No Cards Yet',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Add individual flashcards or use Bulk Paste to add 20 formulas in seconds.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          color: palette.textSecondary),
                                    ),
                                    const SizedBox(height: 14),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        FilledButton.icon(
                                          onPressed: () =>
                                              _showCardEditorDialog(deck),
                                          icon: const Icon(Icons.add_rounded),
                                          label: const Text('Add First Card'),
                                        ),
                                        OutlinedButton.icon(
                                          onPressed: () =>
                                              _showBulkImportDialog(deck),
                                          icon: const Icon(
                                              Icons.content_paste_rounded),
                                          label: const Text('Bulk Paste'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              itemCount: visibleCards.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, idx) {
                                final FlashcardItem card = visibleCards[idx];
                                return Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: palette.surface,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: card.isMastered
                                          ? AppStatusColors.success
                                              .withAlpha(95)
                                          : c.withAlpha(55),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: c.withAlpha(28),
                                              borderRadius:
                                                  BorderRadius.circular(99),
                                            ),
                                            child: Text(
                                              card.tag,
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: c,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${card.statusLabel} • ${card.nextReviewLabel}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: card.isMastered
                                                  ? AppStatusColors.success
                                                  : palette.textSecondary,
                                            ),
                                          ),
                                          const Spacer(),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () => widget.vault
                                                .toggleCardStar(
                                                    deck.id, card.id),
                                            icon: Icon(
                                              card.isStarred
                                                  ? Icons.star_rounded
                                                  : Icons.star_outline_rounded,
                                              size: 20,
                                              color: card.isStarred
                                                  ? AppStatusColors.warning
                                                  : palette.textSecondary,
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () =>
                                                _showCardEditorDialog(
                                              deck,
                                              existing: card,
                                            ),
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              size: 18,
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () => widget.vault
                                                .deleteCard(deck.id, card.id),
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              size: 18,
                                              color: AppStatusColors.danger,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        card.front,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const Divider(height: 16),
                                      Text(
                                        card.back,
                                        style: TextStyle(
                                          fontSize: 13,
                                          height: 1.4,
                                          color: palette.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// FLAGSHIP 3D FLIP & SWIPE STUDY ARENA
// =============================================================================

class _Flashcard3DStudyPage extends StatefulWidget {
  final AppSettingsController settings;
  final FlashcardsController vault;
  final String sessionTitle;
  final Color accentColor;
  final List<({FlashcardDeck deck, FlashcardItem card})> initialQueue;

  const _Flashcard3DStudyPage({
    required this.settings,
    required this.vault,
    required this.sessionTitle,
    required this.accentColor,
    required this.initialQueue,
  });

  @override
  State<_Flashcard3DStudyPage> createState() => _Flashcard3DStudyPageState();
}

class _Flashcard3DStudyPageState extends State<_Flashcard3DStudyPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipCtrl;
  late final Animation<double> _flipAnim;
  final CelebrationController _celebration = CelebrationController();

  late List<({FlashcardDeck deck, FlashcardItem card})> _queue;
  int _index = 0;
  bool _isFlipped = false;
  bool _showHint = false;
  bool _sessionComplete = false;
  double _dragOffsetX = 0.0;

  int _easyCount = 0;
  int _goodCount = 0;
  int _hardCount = 0;
  int _againCount = 0;

  @override
  void initState() {
    super.initState();
    _queue = List.of(widget.initialQueue);
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _flipAnim = CurvedAnimation(
      parent: _flipCtrl,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    _celebration.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    HapticFeedback.selectionClick();
    if (_isFlipped) {
      _flipCtrl.reverse();
    } else {
      _flipCtrl.forward();
    }
    setState(() => _isFlipped = !_isFlipped);
  }

  void _rateCurrentCard(FlashcardRating rating) {
    if (_sessionComplete || _index >= _queue.length) return;
    final current = _queue[_index];

    widget.vault.rateCard(
      deckId: current.deck.id,
      cardId: current.card.id,
      rating: rating,
    );

    HapticFeedback.mediumImpact();

    setState(() {
      _dragOffsetX = 0.0;
      _showHint = false;
      switch (rating) {
        case FlashcardRating.again:
          _againCount++;
          // Re-insert into queue for immediate recall reinforcement!
          _queue.add(current);
          break;
        case FlashcardRating.hard:
          _hardCount++;
          break;
        case FlashcardRating.good:
          _goodCount++;
          break;
        case FlashcardRating.easy:
          _easyCount++;
          break;
      }

      if (_index + 1 >= _queue.length) {
        _sessionComplete = true;
        _celebration.burst();
      } else {
        _index++;
        _isFlipped = false;
        _flipCtrl.reset();
      }
    });
  }

  void _restartSession() {
    setState(() {
      _queue = List.of(widget.initialQueue)..shuffle(Random());
      _index = 0;
      _isFlipped = false;
      _showHint = false;
      _sessionComplete = false;
      _dragOffsetX = 0.0;
      _easyCount = 0;
      _goodCount = 0;
      _hardCount = 0;
      _againCount = 0;
      _flipCtrl.reset();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppSettingsController s = widget.settings;
    final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
    final bool isDark = s.isDarkOrAmoled;
    final bool isAmoled = s.themeModeIndex == 2;
    final Color accent = widget.accentColor;

    return CelebrationOverlay(
      controller: _celebration,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.sessionTitle,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
          ),
          actions: [
            if (!_sessionComplete)
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withAlpha(28),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '${_index + 1} / ${_queue.length}',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12.5,
                        color: accent,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: AmbientAuraBackdrop(
          primary: accent,
          secondary: s.secondaryColor,
          isDark: isDark,
          isAmoled: isAmoled,
          child: SafeArea(
            child: _sessionComplete
                ? _buildCompletionView(palette, accent, isDark)
                : _buildActive3DArena(palette, accent, isDark),
          ),
        ),
      ),
    );
  }

  Widget _buildActive3DArena(AppPalette palette, Color accent, bool isDark) {
    final current = _queue[_index];
    final FlashcardItem card = current.card;
    final double sessionProgress = (_index + 1) / max(1, _queue.length);
    final double swipeRatio = (_dragOffsetX / 130.0).clamp(-1.0, 1.0);
    final bool swipingRight = _dragOffsetX > 22;
    final bool swipingLeft = _dragOffsetX < -22;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            children: [
              // Smooth Session Progress Bar
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: sessionProgress),
                  duration: const Duration(milliseconds: 360),
                  curve: Curves.easeOutCubic,
                  builder: (_, val, __) => LinearProgressIndicator(
                    value: val,
                    minHeight: 7,
                    backgroundColor: accent.withAlpha(32),
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Swipe Direction Indicator Pill
              AnimatedOpacity(
                opacity: (swipingLeft || swipingRight) ? 1.0 : 0.65,
                duration: const Duration(milliseconds: 150),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: swipingRight
                        ? AppStatusColors.success.withAlpha(34)
                        : (swipingLeft
                            ? AppStatusColors.danger.withAlpha(34)
                            : Colors.transparent),
                    borderRadius: BorderRadius.circular(99),
                    border: (swipingRight || swipingLeft)
                        ? Border.all(
                            color: swipingRight
                                ? AppStatusColors.success
                                : AppStatusColors.danger,
                          )
                        : null,
                  ),
                  child: Text(
                    swipingRight
                        ? 'Release → GOT IT (Good)'
                        : (swipingLeft
                            ? 'Release ← AGAIN (Retry Later)'
                            : (_isFlipped
                                ? 'Swipe Left (Again) • Swipe Right (Got It) • Or Tap Rating'
                                : 'Tap Card to Flip in 3D')),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: swipingRight
                          ? AppStatusColors.success
                          : (swipingLeft
                              ? AppStatusColors.danger
                              : palette.textSecondary),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Interactive 3D Flippable & Swipeable Flashcard
              Expanded(
                child: GestureDetector(
                  onTap: _toggleFlip,
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _dragOffsetX += details.delta.dx;
                    });
                  },
                  onHorizontalDragEnd: (_) {
                    if (_dragOffsetX > 95) {
                      _rateCurrentCard(FlashcardRating.good);
                    } else if (_dragOffsetX < -95) {
                      _rateCurrentCard(FlashcardRating.again);
                    } else {
                      setState(() => _dragOffsetX = 0.0);
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    transform: Matrix4.identity()
                      ..translate(_dragOffsetX, 0.0)
                      ..rotateZ(swipeRatio * 0.08),
                    transformAlignment: Alignment.center,
                    child: AnimatedBuilder(
                      animation: _flipAnim,
                      builder: (context, _) {
                        final double angle = _flipAnim.value * pi;
                        final bool showBack = angle > (pi / 2);

                        final Matrix4 mat = Matrix4.identity()
                          ..setEntry(3, 2, 0.0014)
                          ..rotateY(angle);

                        return Transform(
                          alignment: Alignment.center,
                          transform: mat,
                          child: showBack
                              ? Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()..rotateY(pi),
                                  child: _buildCardFace(
                                    isFront: false,
                                    deck: current.deck,
                                    card: card,
                                    palette: palette,
                                    accent: accent,
                                    isDark: isDark,
                                    swipeColor: swipingRight
                                        ? AppStatusColors.success
                                        : (swipingLeft
                                            ? AppStatusColors.danger
                                            : null),
                                  ),
                                )
                              : _buildCardFace(
                                  isFront: true,
                                  deck: current.deck,
                                  card: card,
                                  palette: palette,
                                  accent: accent,
                                  isDark: isDark,
                                  swipeColor: swipingRight
                                      ? AppStatusColors.success
                                      : (swipingLeft
                                          ? AppStatusColors.danger
                                          : null),
                                ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Bottom Action Area: Flip Button OR 4-Tier SM-2 Rating Controls
              if (!_isFlipped)
                SpringTapScale(
                  onTap: _toggleFlip,
                  child: Container(
                    width: double.infinity,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accent,
                          Color.lerp(accent, AppStatusColors.violet, 0.5) ??
                              accent,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withAlpha(88),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.threed_rotation_rounded,
                            color: Colors.white, size: 21),
                        SizedBox(width: 8),
                        Text(
                          'Reveal Answer (3D Flip)',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Row(
                  children: [
                    _ratingBtn(
                      label: 'Again',
                      sub: 'Now',
                      color: AppStatusColors.danger,
                      onTap: () => _rateCurrentCard(FlashcardRating.again),
                    ),
                    const SizedBox(width: 8),
                    _ratingBtn(
                      label: 'Hard',
                      sub: '1d',
                      color: AppStatusColors.warning,
                      onTap: () => _rateCurrentCard(FlashcardRating.hard),
                    ),
                    const SizedBox(width: 8),
                    _ratingBtn(
                      label: 'Good',
                      sub: '3d+',
                      color: accent,
                      onTap: () => _rateCurrentCard(FlashcardRating.good),
                    ),
                    const SizedBox(width: 8),
                    _ratingBtn(
                      label: 'Easy',
                      sub: '7d+',
                      color: AppStatusColors.success,
                      onTap: () => _rateCurrentCard(FlashcardRating.easy),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardFace({
    required bool isFront,
    required FlashcardDeck deck,
    required FlashcardItem card,
    required AppPalette palette,
    required Color accent,
    required bool isDark,
    Color? swipeColor,
  }) {
    final Color borderPrimary =
        swipeColor ?? (isFront ? accent : AppStatusColors.success);
    final Color borderSecondary =
        swipeColor ?? (isFront ? AppStatusColors.pink : AppStatusColors.info);

    return NeonCometBorder(
      primaryColor: borderPrimary,
      secondaryColor: borderSecondary,
      borderRadius: 28,
      strokeWidth: 2.3,
      child: Container(
        width: double.infinity,
        height: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isFront
                ? (isDark
                    ? [accent.withAlpha(42), const Color(0xEB111933)]
                    : [Colors.white.withAlpha(246), accent.withAlpha(24)])
                : (isDark
                    ? [
                        AppStatusColors.success.withAlpha(44),
                        const Color(0xEB0E1E2B),
                      ]
                    : [
                        Colors.white.withAlpha(248),
                        AppStatusColors.success.withAlpha(26),
                      ]),
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: borderPrimary.withAlpha(isDark ? 55 : 36),
              blurRadius: 26,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                  decoration: BoxDecoration(
                    color: (isFront ? accent : AppStatusColors.success)
                        .withAlpha(32),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isFront
                            ? Icons.help_outline_rounded
                            : Icons.verified_rounded,
                        size: 14,
                        color: isFront ? accent : AppStatusColors.success,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isFront
                            ? '${deck.subjectName} • ${card.tag}'
                            : 'ANSWER & KEY POINTS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isFront ? accent : AppStatusColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (!isFront)
                  IconButton(
                    tooltip: 'Copy Answer',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: card.back));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Answer copied!'),
                          duration: Duration(seconds: 1),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                  ),
                IconButton(
                  tooltip: card.isStarred ? 'Unstar' : 'Star for Exam Revision',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    widget.vault.toggleCardStar(deck.id, card.id);
                    setState(() {});
                  },
                  icon: Icon(
                    card.isStarred
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 22,
                    color: card.isStarred
                        ? AppStatusColors.warning
                        : palette.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isFront ? card.front : card.back,
                        textAlign: isFront ? TextAlign.center : TextAlign.left,
                        style: TextStyle(
                          fontSize: isFront ? 22 : 17,
                          height: 1.48,
                          fontWeight:
                              isFront ? FontWeight.w900 : FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      if (isFront && card.hint.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        if (_showHint)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppStatusColors.warning.withAlpha(24),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppStatusColors.warning.withAlpha(85),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.lightbulb_rounded,
                                  size: 16,
                                  color: AppStatusColors.warning,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    card.hint,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          TextButton.icon(
                            onPressed: () => setState(() => _showHint = true),
                            icon: const Icon(
                              Icons.lightbulb_outline_rounded,
                              size: 17,
                            ),
                            label: const Text('Show Hint'),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.touch_app_rounded,
                    size: 15,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isFront ? 'Tap anywhere to flip' : 'Tap to view question',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ratingBtn({
    required String label,
    required String sub,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: SpringTapScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                color,
                Color.lerp(color, Colors.black, 0.14) ?? color,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: color.withAlpha(78),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                sub,
                style: TextStyle(
                  color: Colors.white.withAlpha(220),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompletionView(AppPalette palette, Color accent, bool isDark) {
    final int total = max(1, _easyCount + _goodCount + _hardCount + _againCount);
    final double recallRate =
        ((_easyCount + _goodCount) / total).clamp(0.0, 1.0);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppStatusColors.success.withAlpha(90)),
            boxShadow: [
              BoxShadow(
                color: AppStatusColors.success.withAlpha(35),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LiquidWaveProgress(
                progress: recallRate,
                color: AppStatusColors.success,
                size: 116,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedCounterText(
                      value: (recallRate * 100).round(),
                      formatter: (v) => '${v.round()}%',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                        color: recallRate > 0.55
                            ? Colors.white
                            : AppStatusColors.success,
                      ),
                    ),
                    Text(
                      'Recall',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: recallRate > 0.55
                            ? Colors.white.withAlpha(225)
                            : palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Session Mastered!',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                'Spaced repetition intervals updated. Your memory retention just leveled up!',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _summaryPill('Easy: $_easyCount', AppStatusColors.success),
                  _summaryPill('Good: $_goodCount', accent),
                  _summaryPill('Hard: $_hardCount', AppStatusColors.warning),
                  _summaryPill('Again: $_againCount', AppStatusColors.danger),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _restartSession,
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: const Text('Shuffle Again'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Back to Vault'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withAlpha(65)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}
