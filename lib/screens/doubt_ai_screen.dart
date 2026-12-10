import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../models/syllabus_models.dart';
import '../services/doubt_ai_service.dart';
import '../services/focus_guard_service.dart';
import '../theme/app_theme.dart';
import '../widgets/study_animations.dart';

class DoubtAiScreen extends StatefulWidget {
  final AppSettingsController settings;
  final SyllabusController syllabus;

  const DoubtAiScreen({
    super.key,
    required this.settings,
    required this.syllabus,
  });

  @override
  State<DoubtAiScreen> createState() => _DoubtAiScreenState();
}

class _DoubtAiScreenState extends State<DoubtAiScreen> {
  final DoubtChatController _chat = DoubtChatController.instance;
  final FocusSessionController _focusStore = FocusSessionController.instance;
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  static const MethodChannel _nativeChannel =
      MethodChannel('com.example.studyprep/focus_guard');

  String _selectedSubject = 'General';
  String _selectedMode = 'Step-by-Step';
  bool _showSavedOnly = false;
  final Map<String, Uint8List> _decodedImageCache = {};
  String? _pendingImageBase64;
  String _pendingImageMime = 'image/jpeg';
  Uint8List? _pendingImageBytes;
  bool _pickingImage = false;

  static const List<String> _defaultSubjects = [
    'General',
    'Physics',
    'Chemistry',
    'Mathematics',
    'Biology',
    'Computer Science',
    'History & Polity',
    'Economics',
    'English',
  ];

  static const List<({String label, IconData icon})> _answerModes = [
    (label: 'Step-by-Step', icon: Icons.format_list_numbered_rounded),
    (label: 'Explain Simply', icon: Icons.lightbulb_outline_rounded),
    (label: 'Exam Answer', icon: Icons.edit_document),
    (label: 'Formula & Trick', icon: Icons.functions_rounded),
    (label: 'Practice MCQs', icon: Icons.quiz_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _chat.ensureLoaded();
    _focusStore.ensureLoaded();
    _chat.addListener(_onChatUpdated);
  }

  @override
  void dispose() {
    _chat.removeListener(_onChatUpdated);
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onChatUpdated() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients && !_showSavedOnly) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  List<String> _buildSubjectOptions() {
    final Set<String> merged = {'General'};
    for (final SubjectItem s in widget.syllabus.subjects) {
      if (s.name.trim().isNotEmpty) merged.add(s.name.trim());
    }
    merged.addAll(_defaultSubjects);
    return merged.toList();
  }

  List<String> _starterPromptsFor(String subject) {
    final String lower = subject.toLowerCase();
    if (lower.contains('phys')) {
      return const [
        'Explain Gauss\'s Law with a simple example',
        'Difference between conservative and non-conservative forces',
        'Key formulas of Rotational Motion & tricks to remember',
        'Why does internal energy stay constant in isothermal process?',
      ];
    }
    if (lower.contains('chem')) {
      return const [
        'Compare SN1 vs SN2 reactions in a quick table',
        'Explain Le Chatelier\'s Principle with exam examples',
        'How to quickly find hybridization of any molecule?',
        'What is the difference between molarity and molality?',
      ];
    }
    if (lower.contains('math')) {
      return const [
        'Solve 3x + 7 = 22 step by step',
        'Explain integration by parts (ILATE rule) with an example',
        'When is a matrix singular and non-invertible?',
        'Key shortcuts for Bayes Theorem in probability',
      ];
    }
    if (lower.contains('bio')) {
      return const [
        'Difference between Mitosis and Meiosis for board exams',
        'Explain the Calvin Cycle step by step',
        'How does DNA replication work on leading vs lagging strand?',
        'Explain insulin vs glucagon blood sugar regulation',
      ];
    }
    return const [
      'Explain Gauss\'s Law in simple words',
      'Difference between Mitosis and Meiosis',
      'Solve 4x - 9 = 23 step by step',
      'Give me 3 high-yield exam questions on Chemical Bonding',
    ];
  }

  Future<void> _pickQuestionPhoto(String source) async {
    if (_pickingImage) return;
    setState(() => _pickingImage = true);
    try {
      final dynamic raw = await _nativeChannel.invokeMethod<dynamic>(
        'pickQuestionImage',
        {'source': source},
      );
      if (!mounted) return;
      if (raw is Map && raw['base64'] is String) {
        final String b64 = (raw['base64'] as String).trim();
        final String mime = (raw['mimeType'] ?? 'image/jpeg').toString();
        if (b64.isNotEmpty) {
          setState(() {
            _pendingImageBase64 = b64;
            _pendingImageMime = mime;
            _pendingImageBytes = base64Decode(b64);
          });
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open Camera/Gallery on this device.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  Future<void> _showPhotoSourceSheet() async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
              'Scan Question From Photo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Snap a Physics numerical, Maths integral, or Organic Chemistry reaction from your book or copy.',
              style: TextStyle(fontSize: 12.5, color: Theme.of(ctx).hintColor),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pickQuestionPhoto('camera');
                    },
                    icon: const Icon(Icons.camera_alt_rounded, size: 19),
                    label: const Text('Camera'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pickQuestionPhoto('gallery');
                    },
                    icon: const Icon(Icons.photo_library_rounded, size: 19),
                    label: const Text('Gallery'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendQuestion(String text) async {
    final String clean = text.trim();
    final String? attachedImg = _pendingImageBase64;
    final String attachedMime = _pendingImageMime;
    final bool hasImg = attachedImg != null && attachedImg.isNotEmpty;
    if ((clean.isEmpty && !hasImg) || _chat.isThinking) return;

    _inputCtrl.clear();
    setState(() {
      if (_showSavedOnly) _showSavedOnly = false;
      _pendingImageBase64 = null;
      _pendingImageBytes = null;
    });

    await _chat.sendDoubt(
      question: clean,
      subject: _selectedSubject,
      mode: _selectedMode,
      studentName: widget.settings.studentName,
      studentClass: widget.settings.studentClass,
      targetExam: widget.settings.examName,
      imageBase64: attachedImg,
      imageMimeType: attachedMime,
    );
  }

  Future<void> _openScratchpadDoubtsSheet() async {
    final List<StudyDoubtNote> openDoubts =
        _focusStore.doubts.where((d) => !d.isResolved).toList();

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
              const SizedBox(height: 14),
              const Text(
                'Doubts Captured in Study Mode',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Tap any saved doubt to ask Doubt AI immediately!',
                style: TextStyle(fontSize: 12.5, color: Theme.of(ctx).hintColor),
              ),
              const SizedBox(height: 12),
              if (openDoubts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No open doubts in your Study Mode Scratchpad right now.',
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: openDoubts.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final StudyDoubtNote d = openDoubts[i];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.auto_awesome_rounded),
                        title: Text(
                          d.text,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: d.contextTag.isEmpty
                            ? null
                            : Text(
                                d.contextTag,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                        trailing: FilledButton.tonal(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _focusStore.toggleDoubtResolved(d.id);
                            _sendQuestion(d.text);
                          },
                          child: const Text('Ask AI'),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmClearChat() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start a Fresh Chat?'),
        content: const Text(
          'This clears your current chat history while keeping your Bookmarked AI answers safe.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear Chat'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _chat.clearConversation(keepBookmarks: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.settings,
        widget.syllabus,
        _chat,
        _focusStore,
      ]),
      builder: (context, _) {
        final AppSettingsController s = widget.settings;
        final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
        final bool isDark = s.isDarkOrAmoled;
        final Color primary = s.accentColor;
        final List<String> subjectOptions = _buildSubjectOptions();
        if (!subjectOptions.contains(_selectedSubject)) {
          _selectedSubject = 'General';
        }

        final int openScratchpadCount = _focusStore.unresolvedDoubtsCount;
        final List<DoubtMessage> visibleMessages = _showSavedOnly
            ? _chat.bookmarkedMessages
            : _chat.messages;

        return Column(
          children: [
            // 1. TOP FROSTED GLASS DOUBT AI CONTROL BAR
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: isDark
                            ? AppStatusColors.pink.withAlpha(76)
                            : AppStatusColors.pink.withAlpha(52),
                        width: 1.15,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppStatusColors.pink.withAlpha(isDark ? 26 : 18),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ShimmerSweep(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [primary, AppStatusColors.pink],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppStatusColors.pink.withAlpha(78),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.auto_awesome_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'StudyPrep Doubt AI',
                                    style: TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '24/7 Instant Doubt Solver • No API Key Needed',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (openScratchpadCount > 0)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: SpringTapScale(
                                  child: FilledButton.tonalIcon(
                                    onPressed: _openScratchpadDoubtsSheet,
                                    icon: const Icon(
                                      Icons.edit_note_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      'Scratchpad ($openScratchpadCount)',
                                    ),
                                  ),
                                ),
                              ),
                            SpringTapScale(
                              child: IconButton(
                                tooltip: _showSavedOnly
                                    ? 'Back to Live Chat'
                                    : 'Saved AI Answers (${_chat.bookmarkedMessages.length})',
                                onPressed: () => setState(
                                    () => _showSavedOnly = !_showSavedOnly),
                                icon: Icon(
                                  _showSavedOnly
                                      ? Icons.chat_rounded
                                      : Icons.bookmarks_rounded,
                                  color: _showSavedOnly ? primary : null,
                                ),
                              ),
                            ),
                            if (_chat.messages.isNotEmpty)
                              SpringTapScale(
                                child: IconButton(
                                  tooltip: 'New Chat',
                                  onPressed: _confirmClearChat,
                                  icon: const Icon(
                                    Icons.cleaning_services_rounded,
                                    size: 20,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: subjectOptions.map((subj) {
                              final bool sel = _selectedSubject == subj;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(subj),
                                  selected: sel,
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) =>
                                      setState(() => _selectedSubject = subj),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 6),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: _answerModes.map((m) {
                              final bool sel = _selectedMode == m.label;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilterChip(
                                  avatar: Icon(
                                    m.icon,
                                    size: 15,
                                    color: sel ? primary : palette.textSecondary,
                                  ),
                                  label: Text(
                                    m.label,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  selected: sel,
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) =>
                                      setState(() => _selectedMode = m.label),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 2. CHAT STREAM OR ANIMATED WELCOME EMPTY STATE
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: visibleMessages.isEmpty
                      ? _buildEmptyState(palette, primary, s, isDark)
                      : ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                          itemCount: visibleMessages.length +
                              (_chat.isThinking ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == visibleMessages.length) {
                              return _buildThinkingBubble(
                                  palette, primary, isDark);
                            }
                            final DoubtMessage msg = visibleMessages[index];
                            final bool isLastAi = !msg.isUser &&
                                index == visibleMessages.length - 1 &&
                                !_showSavedOnly;
                            return StaggeredEntrance(
                              key: ValueKey<String>(msg.id),
                              durationMs: 320,
                              slideOffsetY: 14,
                              child: _buildMessageBubble(
                                msg: msg,
                                palette: palette,
                                primary: primary,
                                secondary: s.secondaryColor,
                                isDark: isDark,
                                showFollowUps: isLastAi,
                              ),
                            );
                          },
                        ),
                ),
              ),
            ),

            // 3. FLOATING FROSTED GLASS BOTTOM COMPOSER BAR
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: isDark
                            ? primary.withAlpha(78)
                            : palette.border,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withAlpha(isDark ? 28 : 16),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_pendingImageBytes != null) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: primary.withAlpha(isDark ? 36 : 18),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: primary.withAlpha(80)),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.memory(
                                    _pendingImageBytes!,
                                    width: 54,
                                    height: 54,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Question Photo Attached',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        'Tap Send to solve, or add extra instructions.',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Remove Photo',
                                  onPressed: () {
                                    setState(() {
                                      _pendingImageBase64 = null;
                                      _pendingImageBytes = null;
                                    });
                                  },
                                  icon: const Icon(Icons.close_rounded,
                                      size: 18),
                                ),
                              ],
                            ),
                          ),
                        ],
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            SpringTapScale(
                              onTap: (_chat.isThinking || _pickingImage)
                                  ? null
                                  : _showPhotoSourceSheet,
                              child: Container(
                                height: 46,
                                width: 46,
                                decoration: BoxDecoration(
                                  color: primary.withAlpha(isDark ? 42 : 24),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: primary.withAlpha(90),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: _pickingImage
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: primary,
                                        ),
                                      )
                                    : Icon(
                                        Icons.camera_alt_rounded,
                                        color: primary,
                                        size: 21,
                                      ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _inputCtrl,
                                minLines: 1,
                                maxLines: 4,
                                textInputAction: TextInputAction.send,
                                onSubmitted: _sendQuestion,
                                decoration: InputDecoration(
                                  hintText: _pendingImageBytes != null
                                      ? 'Optional note (or tap Send to solve photo)...'
                                      : 'Ask any $_selectedSubject doubt or tap 📷 to scan...',
                              filled: true,
                              fillColor: palette.surfaceAlt,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide:
                                    BorderSide(color: primary, width: 1.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SpringTapScale(
                          onTap: _chat.isThinking
                              ? null
                              : () => _sendQuestion(_inputCtrl.text),
                          child: Container(
                            height: 46,
                            width: 46,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [primary, AppStatusColors.pink],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(15),
                              boxShadow: [
                                BoxShadow(
                                  color: primary.withAlpha(88),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: _chat.isThinking
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.send_rounded,
                                    color: Colors.white,
                                    size: 20,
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
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyState(
    AppPalette palette,
    Color primary,
    AppSettingsController s,
    bool isDark,
  ) {
    if (_showSavedOnly) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.bookmark_border_rounded,
                  size: 56,
                  color: primary.withAlpha(160),
                ),
                const SizedBox(height: 12),
                const Text(
                  'No Saved AI Explanations Yet',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tap the Bookmark icon on any AI answer to save it here for quick pre-exam revision.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.textSecondary),
                ),
                const SizedBox(height: 16),
                SpringTapScale(
                  child: FilledButton.tonal(
                    onPressed: () => setState(() => _showSavedOnly = false),
                    child: const Text('Back to Chat'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final List<String> prompts = _starterPromptsFor(_selectedSubject);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 8),
          GentleFloat(
            distance: 6.0,
            child: NeonCometBorder(
              primaryColor: primary,
              secondaryColor: AppStatusColors.pink,
              borderRadius: 26,
              strokeWidth: 2.2,
              child: PulseGlowWrapper(
                glowColor: primary,
                borderRadius: BorderRadius.circular(26),
                child: ShimmerSweep(
                  borderRadius: BorderRadius.circular(26),
                  child: Container(
                    width: 80,
                    height: 80,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          primary,
                          AppStatusColors.pink,
                          s.secondaryColor,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 40,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          StaggeredEntrance(
            delayMs: 60,
            child: Text(
              'Hi ${s.studentName}, what\'s your doubt?',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(height: 6),
          StaggeredEntrance(
            delayMs: 110,
            child: Text(
              'Ask anything in $_selectedSubject — get $_selectedMode explanations, solved equations, exam answers, or quick MCQs immediately.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: palette.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'TRY ASKING',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: palette.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ...List.generate(prompts.length, (i) {
            final String prompt = prompts[i];
            return StaggeredEntrance(
              delayMs: 140 + (i * 60),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TiltPressCard(
                  onTap: () => _sendQuestion(prompt),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark
                            ? primary.withAlpha(68)
                            : primary.withAlpha(45),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withAlpha(isDark ? 18 : 14),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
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
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.tips_and_updates_rounded,
                            size: 17,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            prompt,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 14,
                          color: primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildThinkingBubble(
    AppPalette palette,
    Color primary,
    bool isDark,
  ) {
    return Align(
      alignment: Alignment.centerLeft,
      child: StaggeredEntrance(
        durationMs: 240,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: primary.withAlpha(95)),
            boxShadow: [
              BoxShadow(
                color: primary.withAlpha(isDark ? 28 : 20),
                blurRadius: 14,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TypingDotsWave(color: primary, dotSize: 7.5),
              const SizedBox(width: 12),
              Text(
                'Doubt AI is thinking ($_selectedMode)...',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble({
    required DoubtMessage msg,
    required AppPalette palette,
    required Color primary,
    required Color secondary,
    required bool isDark,
    required bool showFollowUps,
  }) {
    if (msg.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 620),
          margin: const EdgeInsets.only(bottom: 12, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                primary,
                Color.lerp(primary, AppStatusColors.violet, 0.55) ?? primary,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(5),
            ),
            boxShadow: [
              BoxShadow(
                color: primary.withAlpha(isDark ? 72 : 55),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (msg.imageBase64 != null && msg.imageBase64!.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.hardEdge,
                  child: Image.memory(
                    _decodedImageCache.putIfAbsent(
                      msg.id,
                      () => base64Decode(msg.imageBase64!),
                    ),
                    width: 220,
                    height: 150,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
                const SizedBox(height: 8),
              ] else if (msg.hasImage) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(36),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.camera_alt_rounded,
                          size: 13, color: Colors.white),
                      SizedBox(width: 5),
                      Text(
                        'Scanned Question Photo',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Text(
                msg.text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${msg.subject} • ${msg.mode}',
                style: TextStyle(
                  color: Colors.white.withAlpha(200),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 740),
        margin: const EdgeInsets.only(bottom: 16, right: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
            bottomLeft: Radius.circular(5),
          ),
          border: Border.all(
            color: msg.isBookmarked
                ? AppStatusColors.warning.withAlpha(155)
                : (isDark ? primary.withAlpha(65) : palette.border),
            width: msg.isBookmarked ? 1.5 : 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: (msg.isBookmarked ? AppStatusColors.warning : primary)
                  .withAlpha(isDark ? 24 : 18),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primary, AppStatusColors.pink],
                    ),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    msg.engineLabel.isEmpty ? 'Doubt AI' : msg.engineLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Copy Answer',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: msg.text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Answer copied to clipboard!'),
                        duration: Duration(seconds: 2),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 17),
                ),
                IconButton(
                  tooltip: msg.isBookmarked
                      ? 'Remove Bookmark'
                      : 'Save for Exam Revision',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _chat.toggleBookmark(msg.id),
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, anim) =>
                        ScaleTransition(scale: anim, child: child),
                    child: Icon(
                      msg.isBookmarked
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      key: ValueKey<bool>(msg.isBookmarked),
                      size: 19,
                      color: msg.isBookmarked ? AppStatusColors.warning : null,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _FormattedAiText(
              text: msg.text,
              baseColor: palette.textPrimary,
              accentColor: primary,
            ),
            if (showFollowUps && !_chat.isThinking) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  SpringTapScale(
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: const Text(
                        'Explain in long',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () {
                        setState(() => _selectedMode = 'Exam Answer');
                        _sendQuestion(
                            'Explain this in long with full details.');
                      },
                    ),
                  ),
                  SpringTapScale(
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: const Text(
                        'Explain simpler',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () {
                        setState(() => _selectedMode = 'Explain Simply');
                        _sendQuestion(
                          'Explain your previous answer even more simply with an everyday analogy.',
                        );
                      },
                    ),
                  ),
                  SpringTapScale(
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: const Text(
                        'Give 1 worked example',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () {
                        setState(() => _selectedMode = 'Step-by-Step');
                        _sendQuestion(
                          'Give one clear step-by-step worked exam example for this concept.',
                        );
                      },
                    ),
                  ),
                  SpringTapScale(
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: const Text(
                        'Quiz me (2 MCQs)',
                        style: TextStyle(fontSize: 12),
                      ),
                      onPressed: () {
                        setState(() => _selectedMode = 'Practice MCQs');
                        _sendQuestion(
                          'Give me 2 quick exam-level MCQs with answers to test me on this.',
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FormattedAiText extends StatelessWidget {
  final String text;
  final Color baseColor;
  final Color accentColor;

  const _FormattedAiText({
    required this.text,
    required this.baseColor,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final List<TextSpan> spans = [];
    final RegExp tokenRegex = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`');
    int lastEnd = 0;

    for (final RegExpMatch match in tokenRegex.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      if (match.group(1) != null) {
        spans.add(
          TextSpan(
            text: match.group(1),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        );
      } else if (match.group(2) != null) {
        spans.add(
          TextSpan(
            text: match.group(2),
            style: TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
              color: accentColor,
            ),
          ),
        );
      }
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }

    return SelectableText.rich(
      TextSpan(
        style: TextStyle(
          fontSize: 14.2,
          height: 1.5,
          color: baseColor,
        ),
        children: spans,
      ),
    );
  }
}
