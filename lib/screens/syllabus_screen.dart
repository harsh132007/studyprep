import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/assessment_models.dart';
import '../models/syllabus_models.dart';
import '../services/focus_guard_service.dart';
import '../theme/app_theme.dart';

class SyllabusScreen extends StatefulWidget {
  final AppSettingsController settings;
  final SyllabusController syllabus;
  final VoidCallback? onStartStudyMode;
  final void Function(StudyFocusTarget target)? onStartStudyWithTarget;

  const SyllabusScreen({
    super.key,
    required this.settings,
    required this.syllabus,
    this.onStartStudyMode,
    this.onStartStudyWithTarget,
  });

  @override
  State<SyllabusScreen> createState() => _SyllabusScreenState();
}

class _SyllabusScreenState extends State<SyllabusScreen> {
  String? _selectedSubjectId;
  String _searchQuery = '';
  String _activeFilter = 'all';
  final Set<String> _expandedTopicIds = {};

  void _launchTopicInStudyMode({
    required SubjectItem subject,
    required ChapterItem chapter,
    required TopicItem topic,
  }) {
    final target = StudyFocusTarget(
      subject: subject.name,
      chapter: chapter.title,
      topic: topic.title,
      durationMinutes: topic.estimatedMinutes.clamp(1, 240),
      subjectId: subject.id,
      chapterId: chapter.id,
      topicId: topic.id,
    );
    if (widget.onStartStudyWithTarget != null) {
      widget.onStartStudyWithTarget!(target);
    } else if (widget.onStartStudyMode != null) {
      widget.onStartStudyMode!();
    }
  }

  String _formatMinutes(int totalMinutes) {
    if (totalMinutes <= 0) return '0m';
    final int h = totalMinutes ~/ 60;
    final int m = totalMinutes % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  String _statusLabel(TopicStatus status) {
    switch (status) {
      case TopicStatus.notStarted:
        return 'Not Started';
      case TopicStatus.inProgress:
        return 'In Progress';
      case TopicStatus.completed:
        return 'Completed';
    }
  }

  Color _statusColor(TopicStatus status) {
    switch (status) {
      case TopicStatus.notStarted:
        return const Color(0xFF64748B);
      case TopicStatus.inProgress:
        return AppStatusColors.warning;
      case TopicStatus.completed:
        return AppStatusColors.success;
    }
  }

  String _difficultyLabel(DifficultyLevel diff) {
    switch (diff) {
      case DifficultyLevel.easy:
        return 'Easy';
      case DifficultyLevel.medium:
        return 'Medium';
      case DifficultyLevel.hard:
        return 'Hard';
    }
  }

  Color _difficultyColor(DifficultyLevel diff) {
    switch (diff) {
      case DifficultyLevel.easy:
        return AppStatusColors.success;
      case DifficultyLevel.medium:
        return AppStatusColors.info;
      case DifficultyLevel.hard:
        return AppStatusColors.danger;
    }
  }

  String _priorityLabel(PriorityLevel p) {
    switch (p) {
      case PriorityLevel.low:
        return 'Low';
      case PriorityLevel.medium:
        return 'Medium';
      case PriorityLevel.high:
        return 'High';
    }
  }

  bool _matchesTopicFilter(TopicItem topic) {
    if (_searchQuery.trim().isNotEmpty) {
      final String q = _searchQuery.trim().toLowerCase();
      final bool titleMatch = topic.title.toLowerCase().contains(q);
      final bool noteMatch = topic.notes.toLowerCase().contains(q);
      final bool subMatch = topic.subtopics
          .any((sub) => sub.title.toLowerCase().contains(q));
      if (!titleMatch && !noteMatch && !subMatch) return false;
    }

    switch (_activeFilter) {
      case 'notStarted':
        return topic.status == TopicStatus.notStarted;
      case 'inProgress':
        return topic.status == TopicStatus.inProgress;
      case 'completed':
        return topic.status == TopicStatus.completed;
      case 'weak':
        return topic.isWeak;
      case 'hard':
        return topic.difficulty == DifficultyLevel.hard;
      default:
        return true;
    }
  }

  // ==========================================================================
  // AI 1-TAP SYLLABUS BUILDER DIALOG
  // ==========================================================================

  Future<void> _showAiSyllabusBuilderDialog() async {
    final AssessmentStore store = AssessmentStore.instance;
    await store.ensureLoaded();
    if (!mounted) return;

    final TextEditingController subjectCtrl = TextEditingController();
    final TextEditingController outlineCtrl = TextEditingController();
    final TextEditingController keyCtrl =
        TextEditingController(text: store.geminiApiKey);

    String examLevel = 'High School / Boards';
    int colorIndex =
        widget.syllabus.subjects.length % kSubjectColors.length;
    int iconIndex = widget.syllabus.subjects.length % kSubjectIcons.length;
    PriorityLevel priority = PriorityLevel.high;
    int examWeight = 25;
    bool generating = false;
    String? errorMsg;

    const List<String> quickExamples = [
      'Physics',
      'Chemistry',
      'Mathematics',
      'Biology',
      'Computer Science',
      'History & Polity',
      'Economics',
    ];

    const List<String> levels = [
      'High School / Boards',
      'JEE / NEET',
      'University / B.Tech',
      'UPSC / Competitive',
    ];

    await showDialog<void>(
      context: context,
      barrierDismissible: !generating,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.auto_awesome_rounded),
                SizedBox(width: 8),
                Expanded(child: Text('AI 1-Tap Syllabus Builder')),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Type any subject or exam course—Gemini AI will automatically generate all Chapters, Topics, Difficulty tags, and Time Estimates in seconds.',
                      style: TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: quickExamples.map((ex) {
                        return ActionChip(
                          label: Text(ex),
                          onPressed: generating
                              ? null
                              : () {
                                  setDialogState(() {
                                    subjectCtrl.text = ex;
                                  });
                                },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: subjectCtrl,
                      enabled: !generating,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Subject / Course Name *',
                        hintText:
                            'e.g., Class 12 Physics, Organic Chemistry, DSA',
                        prefixIcon: Icon(Icons.menu_book_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Exam / Level',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: levels.map((lvl) {
                        return ChoiceChip(
                          label: Text(lvl),
                          selected: examLevel == lvl,
                          onSelected: generating
                              ? null
                              : (_) => setDialogState(() => examLevel = lvl),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: outlineCtrl,
                      enabled: !generating,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText:
                            'Paste Chapter List / Custom Focus (Optional)',
                        hintText:
                            'Optional: Paste your official syllabus text or list specific chapters you want included.',
                        prefixIcon: Icon(Icons.notes_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (!store.hasApiKey) ...[
                      TextField(
                        controller: keyCtrl,
                        enabled: !generating,
                        decoration: const InputDecoration(
                          labelText: 'Free Gemini API Key (aistudio.google.com)',
                          hintText: 'AIzaSy...',
                          prefixIcon: Icon(Icons.key_rounded),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const Text(
                      'Color Theme',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(kSubjectColors.length, (i) {
                        final bool sel = i == colorIndex;
                        return InkWell(
                          onTap: generating
                              ? null
                              : () => setDialogState(() => colorIndex = i),
                          borderRadius: BorderRadius.circular(99),
                          child: Container(
                            width: 28,
                            height: 28,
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
                                    color: Colors.white, size: 15)
                                : null,
                          ),
                        );
                      }),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppStatusColors.danger.withAlpha(28),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          errorMsg!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppStatusColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: generating ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: generating
                    ? null
                    : () async {
                        final String subName = subjectCtrl.text.trim();
                        if (subName.isEmpty) {
                          setDialogState(() {
                            errorMsg = 'Please enter a subject or course name.';
                          });
                          return;
                        }
                        final String activeKey = keyCtrl.text.trim().isNotEmpty
                            ? keyCtrl.text.trim()
                            : store.geminiApiKey;
                        if (activeKey.isEmpty) {
                          setDialogState(() {
                            errorMsg =
                                'Please paste your free Gemini API key above.';
                          });
                          return;
                        }

                        setDialogState(() {
                          generating = true;
                          errorMsg = null;
                        });

                        if (keyCtrl.text.trim().isNotEmpty &&
                            keyCtrl.text.trim() != store.geminiApiKey) {
                          await store.saveApiKey(keyCtrl.text.trim());
                        }

                        try {
                          final SubjectItem generated =
                              await SyllabusAiBuilderService.generateSubject(
                            apiKey: activeKey,
                            syllabus: widget.syllabus,
                            courseOrSubjectName: subName,
                            examLevel: examLevel,
                            rawSyllabusOutline: outlineCtrl.text,
                            colorIndex: colorIndex,
                            iconIndex: iconIndex,
                            priority: priority,
                            examWeightPercent: examWeight,
                          );
                          widget.syllabus.importGeneratedSubject(generated);
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            setState(() {
                              _selectedSubjectId = generated.id;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Built "${generated.name}" with ${generated.chapters.length} chapters & ${generated.totalTopics} topics!',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            setDialogState(() {
                              generating = false;
                              errorMsg =
                                  e.toString().replaceAll('Exception: ', '');
                            });
                          }
                        }
                      },
                icon: generating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(generating ? 'Building...' : 'Build Syllabus'),
              ),
            ],
          );
        },
      ),
    );

    subjectCtrl.dispose();
    outlineCtrl.dispose();
    keyCtrl.dispose();
  }

  // ==========================================================================
  // STANDARD CRUD DIALOGS
  // ==========================================================================

  Future<void> _showSubjectDialog({SubjectItem? existing}) async {
    final SyllabusLabels labels = widget.syllabus.labels;
    String name = existing?.name ?? '';
    int colorIndex = existing?.colorIndex ??
        (widget.syllabus.subjects.length % kSubjectColors.length);
    int iconIndex = existing?.iconIndex ?? 0;
    PriorityLevel priority = existing?.priority ?? PriorityLevel.medium;
    int examWeight = existing?.examWeightPercent ?? 25;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(
              existing == null
                  ? 'Add ${labels.subjectLabel}'
                  : 'Edit ${labels.subjectLabel}',
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      initialValue: name,
                      autofocus: existing == null,
                      decoration: InputDecoration(
                        labelText: '${labels.subjectLabel} Name',
                        hintText: 'e.g., Physics, Economics, Anatomy',
                      ),
                      onChanged: (v) => name = v,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Color Theme',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: List.generate(kSubjectColors.length, (i) {
                        final bool selected = i == colorIndex;
                        return InkWell(
                          onTap: () => setDialogState(() => colorIndex = i),
                          borderRadius: BorderRadius.circular(99),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: kSubjectColors[i],
                              shape: BoxShape.circle,
                              border: selected
                                  ? Border.all(
                                      color: Theme.of(ctx)
                                          .colorScheme
                                          .onSurface,
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                            child: selected
                                ? const Icon(Icons.check_rounded,
                                    color: Colors.white, size: 18)
                                : null,
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Icon',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(kSubjectIcons.length, (i) {
                        final bool selected = i == iconIndex;
                        final Color activeColor = kSubjectColors[colorIndex];
                        return InkWell(
                          onTap: () => setDialogState(() => iconIndex = i),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: selected
                                  ? activeColor.withAlpha(36)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? activeColor
                                    : Theme.of(ctx).dividerColor,
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: Icon(
                              kSubjectIcons[i],
                              size: 20,
                              color: selected ? activeColor : null,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Priority Weight',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: PriorityLevel.values.map((p) {
                        return ChoiceChip(
                          label: Text(_priorityLabel(p)),
                          selected: priority == p,
                          onSelected: (_) =>
                              setDialogState(() => priority = p),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Exam Weightage',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '$examWeight%',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: kSubjectColors[colorIndex],
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: examWeight.toDouble(),
                      min: 5,
                      max: 100,
                      divisions: 19,
                      onChanged: (v) =>
                          setDialogState(() => examWeight = v.round()),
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
                  if (name.trim().isEmpty) return;
                  if (existing == null) {
                    final SubjectItem created = widget.syllabus.addSubject(
                      name: name,
                      colorIndex: colorIndex,
                      iconIndex: iconIndex,
                      priority: priority,
                      examWeightPercent: examWeight,
                    );
                    setState(() {
                      _selectedSubjectId = created.id;
                    });
                  } else {
                    widget.syllabus.updateSubject(
                      subjectId: existing.id,
                      name: name,
                      colorIndex: colorIndex,
                      iconIndex: iconIndex,
                      priority: priority,
                      examWeightPercent: examWeight,
                    );
                  }
                  Navigator.pop(ctx);
                },
                child: Text(existing == null ? 'Create' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showChapterDialog({
    required String subjectId,
    ChapterItem? existing,
  }) async {
    final SyllabusLabels labels = widget.syllabus.labels;
    String title = existing?.title ?? '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null
              ? 'Add ${labels.chapterLabel}'
              : 'Edit ${labels.chapterLabel}',
        ),
        content: TextFormField(
          initialValue: title,
          autofocus: true,
          decoration: InputDecoration(
            labelText: '${labels.chapterLabel} Title',
            hintText: 'e.g., Electrostatics, Thermodynamics',
          ),
          onChanged: (v) => title = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (title.trim().isEmpty) return;
              if (existing == null) {
                widget.syllabus.addChapter(subjectId: subjectId, title: title);
              } else {
                widget.syllabus.updateChapter(
                  subjectId: subjectId,
                  chapterId: existing.id,
                  title: title,
                );
              }
              Navigator.pop(ctx);
            },
            child: Text(existing == null ? 'Add' : 'Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showTopicDialog({
    required String subjectId,
    required String chapterId,
    TopicItem? existing,
  }) async {
    final SyllabusLabels labels = widget.syllabus.labels;
    String title = existing?.title ?? '';
    TopicStatus status = existing?.status ?? TopicStatus.notStarted;
    DifficultyLevel difficulty = existing?.difficulty ?? DifficultyLevel.medium;
    int estimatedMinutes = existing?.estimatedMinutes ?? 45;
    bool isWeak = existing?.isWeak ?? false;
    String notes = existing?.notes ?? '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(
              existing == null
                  ? 'Add ${labels.topicLabel}'
                  : 'Edit ${labels.topicLabel}',
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      initialValue: title,
                      autofocus: existing == null,
                      decoration: InputDecoration(
                        labelText: '${labels.topicLabel} Title',
                        hintText: 'e.g., Gauss\'s Law Applications',
                      ),
                      onChanged: (v) => title = v,
                    ),
                    const SizedBox(height: 14),
                    if (existing != null) ...[
                      const Text(
                        'Status',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: TopicStatus.values.map((st) {
                          return ChoiceChip(
                            label: Text(_statusLabel(st)),
                            selected: status == st,
                            onSelected: (_) =>
                                setDialogState(() => status = st),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                    ],
                    const Text(
                      'Difficulty Level',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: DifficultyLevel.values.map((d) {
                        return ChoiceChip(
                          label: Text(_difficultyLabel(d)),
                          selected: difficulty == d,
                          onSelected: (_) =>
                              setDialogState(() => difficulty = d),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Estimated Study Time',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          _formatMinutes(estimatedMinutes),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    Slider(
                      value: estimatedMinutes.toDouble(),
                      min: 15,
                      max: 240,
                      divisions: 15,
                      onChanged: (v) =>
                          setDialogState(() => estimatedMinutes = v.round()),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Mark as Weak / High-Revision Priority',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      value: isWeak,
                      onChanged: (v) => setDialogState(() => isWeak = v),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      initialValue: notes,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Quick Study Notes (Optional)',
                        hintText: 'Key formulas, page numbers, exam tips...',
                      ),
                      onChanged: (v) => notes = v,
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
                  if (title.trim().isEmpty) return;
                  if (existing == null) {
                    widget.syllabus.addTopic(
                      subjectId: subjectId,
                      chapterId: chapterId,
                      title: title,
                      difficulty: difficulty,
                      estimatedMinutes: estimatedMinutes,
                      isWeak: isWeak,
                      notes: notes,
                    );
                  } else {
                    widget.syllabus.updateTopic(
                      subjectId: subjectId,
                      chapterId: chapterId,
                      topicId: existing.id,
                      title: title,
                      status: status,
                      difficulty: difficulty,
                      estimatedMinutes: estimatedMinutes,
                      isWeak: isWeak,
                      notes: notes,
                    );
                  }
                  Navigator.pop(ctx);
                },
                child: Text(existing == null ? 'Add' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddSubtopicDialog({
    required String subjectId,
    required String chapterId,
    required String topicId,
  }) async {
    final SyllabusLabels labels = widget.syllabus.labels;
    String title = '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add ${labels.subtopicLabel}'),
        content: TextFormField(
          autofocus: true,
          decoration: InputDecoration(
            labelText: '${labels.subtopicLabel} Title',
            hintText: 'e.g., Formula derivations, Practice 10 MCQs',
          ),
          onChanged: (v) => title = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (title.trim().isEmpty) return;
              widget.syllabus.addSubtopic(
                subjectId: subjectId,
                chapterId: chapterId,
                topicId: topicId,
                title: title,
              );
              setState(() {
                _expandedTopicIds.add(topicId);
              });
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCustomizeSyllabusDialog() async {
    String subjectLabel = widget.syllabus.labels.subjectLabel;
    String chapterLabel = widget.syllabus.labels.chapterLabel;
    String topicLabel = widget.syllabus.labels.topicLabel;
    String subtopicLabel = widget.syllabus.labels.subtopicLabel;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Customize Syllabus Structure'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Quick Presets',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('School / Competitive'),
                          onPressed: () {
                            widget.syllabus.updateLabels(const SyllabusLabels(
                              subjectLabel: 'Subject',
                              chapterLabel: 'Chapter',
                              topicLabel: 'Topic',
                              subtopicLabel: 'Subtopic',
                            ));
                            Navigator.pop(ctx);
                          },
                        ),
                        ActionChip(
                          label: const Text('University / Courses'),
                          onPressed: () {
                            widget.syllabus.updateLabels(const SyllabusLabels(
                              subjectLabel: 'Course',
                              chapterLabel: 'Module',
                              topicLabel: 'Lesson',
                              subtopicLabel: 'Concept',
                            ));
                            Navigator.pop(ctx);
                          },
                        ),
                        ActionChip(
                          label: const Text('UPSC / Papers'),
                          onPressed: () {
                            widget.syllabus.updateLabels(const SyllabusLabels(
                              subjectLabel: 'Paper',
                              chapterLabel: 'Unit',
                              topicLabel: 'Section',
                              subtopicLabel: 'Point',
                            ));
                            Navigator.pop(ctx);
                          },
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    const Text(
                      'Custom Level Names',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: subjectLabel,
                      decoration: const InputDecoration(labelText: 'Level 1'),
                      onChanged: (v) => subjectLabel = v,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: chapterLabel,
                      decoration: const InputDecoration(labelText: 'Level 2'),
                      onChanged: (v) => chapterLabel = v,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: topicLabel,
                      decoration: const InputDecoration(labelText: 'Level 3'),
                      onChanged: (v) => topicLabel = v,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: subtopicLabel,
                      decoration: const InputDecoration(labelText: 'Level 4'),
                      onChanged: (v) => subtopicLabel = v,
                    ),
                    const Divider(height: 28),
                    const Text(
                      'Data Management',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            widget.syllabus.resetToSampleSyllabus();
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.restore_rounded, size: 18),
                          label: const Text('Load Sample Data'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppStatusColors.danger,
                          ),
                          onPressed: () {
                            widget.syllabus.clearAllSubjects();
                            setState(() {
                              _selectedSubjectId = null;
                            });
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                          label: const Text('Start Blank'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
              FilledButton(
                onPressed: () {
                  widget.syllabus.updateLabels(
                    SyllabusLabels(
                      subjectLabel: subjectLabel.trim().isEmpty
                          ? 'Subject'
                          : subjectLabel.trim(),
                      chapterLabel: chapterLabel.trim().isEmpty
                          ? 'Chapter'
                          : chapterLabel.trim(),
                      topicLabel: topicLabel.trim().isEmpty
                          ? 'Topic'
                          : topicLabel.trim(),
                      subtopicLabel: subtopicLabel.trim().isEmpty
                          ? 'Subtopic'
                          : subtopicLabel.trim(),
                    ),
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('Save Labels'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete({
    required String title,
    required String message,
    required VoidCallback onConfirm,
  }) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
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
    if (confirmed == true) {
      onConfirm();
    }
  }

  // ==========================================================================
  // MAIN BUILD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.settings, widget.syllabus]),
      builder: (context, _) {
        final AppSettingsController s = widget.settings;
        final SyllabusController syl = widget.syllabus;
        final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
        final Color primary = s.accentColor;

        SubjectItem? resolvedSubject;
        if (syl.subjects.isNotEmpty) {
          SubjectItem matched = syl.subjects.first;
          if (_selectedSubjectId != null) {
            for (final SubjectItem item in syl.subjects) {
              if (item.id == _selectedSubjectId) {
                matched = item;
                break;
              }
            }
          }
          resolvedSubject = matched;
          _selectedSubjectId = matched.id;
        } else {
          _selectedSubjectId = null;
        }
        final SubjectItem? activeSubject = resolvedSubject;

        return LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth >= 860;
            final double pad = isWide ? 24 : 14;

            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(pad, 14, pad, 10),
                  child: _buildAnalyticsHeader(
                    palette: palette,
                    primary: primary,
                    syl: syl,
                    isWide: isWide,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: pad),
                  child: _buildSearchAndFilters(
                    palette: palette,
                    primary: primary,
                    syl: syl,
                    isWide: isWide,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: activeSubject == null
                      ? _buildEmptyState(palette, primary, syl.labels)
                      : _buildSyllabusWorkspace(
                          isWide: isWide,
                          pad: pad,
                          palette: palette,
                          primary: primary,
                          syl: syl,
                          selectedSubject: activeSubject,
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildSyllabusWorkspace({
    required bool isWide,
    required double pad,
    required AppPalette palette,
    required Color primary,
    required SyllabusController syl,
    required SubjectItem selectedSubject,
  }) {
    if (isWide) {
      return Padding(
        padding: EdgeInsets.fromLTRB(pad, 0, pad, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 310,
              child: _buildSubjectsList(
                palette: palette,
                syl: syl,
                selectedSubjectId: selectedSubject.id,
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: _buildSubjectDetailPane(
                palette: palette,
                primary: primary,
                syl: syl,
                subject: selectedSubject,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 92,
          child: ListView.separated(
            padding: EdgeInsets.symmetric(horizontal: pad),
            scrollDirection: Axis.horizontal,
            itemCount: syl.subjects.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final SubjectItem sub = syl.subjects[index];
              final bool isSel = sub.id == selectedSubject.id;
              return _buildCompactSubjectChip(
                subject: sub,
                isSelected: isSel,
                palette: palette,
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(pad, 0, pad, 14),
            child: _buildSubjectDetailPane(
              palette: palette,
              primary: primary,
              syl: syl,
              subject: selectedSubject,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnalyticsHeader({
    required AppPalette palette,
    required Color primary,
    required SyllabusController syl,
    required bool isWide,
  }) {
    final int overallPct = (syl.overallProgress * 100).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Syllabus Manager • $overallPct% Mastered',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${syl.subjects.length} ${syl.labels.subjectLabel}s • ${syl.totalChapters} ${syl.labels.chapterLabel}s • ${syl.totalTopics} ${syl.labels.topicLabel}s',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Customize Syllabus Structure',
                onPressed: _showCustomizeSyllabusDialog,
                icon: const Icon(Icons.settings_suggest_rounded),
              ),
              const SizedBox(width: 4),
              FilledButton.tonalIcon(
                onPressed: _showAiSyllabusBuilderDialog,
                icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                label: const Text('AI Build'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => _showSubjectDialog(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text('Add ${syl.labels.subjectLabel}'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: syl.overallProgress,
            minHeight: 8,
            borderRadius: BorderRadius.circular(99),
            backgroundColor: primary.withAlpha(28),
            valueColor: AlwaysStoppedAnimation<Color>(primary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MiniStatPill(
                label: '${syl.completedTopics} Completed',
                color: AppStatusColors.success,
              ),
              _MiniStatPill(
                label: '${syl.inProgressTopics} In Progress',
                color: AppStatusColors.warning,
              ),
              _MiniStatPill(
                label: '${syl.notStartedTopics} Not Started',
                color: const Color(0xFF64748B),
              ),
              _MiniStatPill(
                label: '${_formatMinutes(syl.remainingMinutes)} Est. Left',
                color: primary,
              ),
              if (syl.weakTopicsCount > 0)
                _MiniStatPill(
                  label: '${syl.weakTopicsCount} Weak Flagged',
                  color: AppStatusColors.danger,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilters({
    required AppPalette palette,
    required Color primary,
    required SyllabusController syl,
    required bool isWide,
  }) {
    final List<Map<String, String>> filters = [
      {'id': 'all', 'label': 'All'},
      {'id': 'notStarted', 'label': 'Not Started'},
      {'id': 'inProgress', 'label': 'In Progress'},
      {'id': 'completed', 'label': 'Completed'},
      {'id': 'weak', 'label': 'Weak Only'},
      {'id': 'hard', 'label': 'Hard Only'},
    ];

    final Widget searchBox = TextField(
      decoration: InputDecoration(
        hintText: 'Search ${syl.labels.topicLabel.toLowerCase()}s or notes...',
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        isDense: true,
      ),
      onChanged: (val) => setState(() => _searchQuery = val),
    );

    final Widget chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((f) {
          final bool sel = _activeFilter == f['id'];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(f['label']!),
              selected: sel,
              onSelected: (_) => setState(() => _activeFilter = f['id']!),
            ),
          );
        }).toList(),
      ),
    );

    if (isWide) {
      return Row(
        children: [
          SizedBox(width: 310, child: searchBox),
          const SizedBox(width: 18),
          Expanded(child: chips),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        searchBox,
        const SizedBox(height: 8),
        chips,
      ],
    );
  }

  Widget _buildEmptyState(
    AppPalette palette,
    Color primary,
    SyllabusLabels labels,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_rounded, size: 48, color: primary),
              const SizedBox(height: 14),
              Text(
                'No ${labels.subjectLabel}s Yet',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Generate an entire syllabus in 5 seconds with AI, or build your custom ${labels.subjectLabel.toLowerCase()}s manually.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _showAiSyllabusBuilderDialog,
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: const Text('AI 1-Tap Syllabus Builder'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _showSubjectDialog(),
                    icon: const Icon(Icons.add_rounded),
                    label: Text('Add Manually'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubjectsList({
    required AppPalette palette,
    required SyllabusController syl,
    required String selectedSubjectId,
  }) {
    return ListView.separated(
      itemCount: syl.subjects.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final SubjectItem sub = syl.subjects[index];
        final bool isSel = sub.id == selectedSubjectId;
        final int pct = (sub.progress * 100).round();

        return InkWell(
          onTap: () => setState(() => _selectedSubjectId = sub.id),
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isSel ? sub.color.withAlpha(24) : palette.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isSel ? sub.color : palette.border,
                width: isSel ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: sub.color.withAlpha(32),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(sub.icon, color: sub.color, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sub.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${_priorityLabel(sub.priority)} Priority • ${sub.examWeightPercent}% weight',
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: sub.color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: sub.progress,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(99),
                  backgroundColor: sub.color.withAlpha(28),
                  valueColor: AlwaysStoppedAnimation<Color>(sub.color),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${sub.completedTopics}/${sub.totalTopics} done • ${_formatMinutes(sub.remainingMinutes)} left',
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    if (sub.weakTopicsCount > 0)
                      const Icon(
                        Icons.flag_rounded,
                        size: 14,
                        color: AppStatusColors.danger,
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompactSubjectChip({
    required SubjectItem subject,
    required bool isSelected,
    required AppPalette palette,
  }) {
    final int pct = (subject.progress * 100).round();
    return InkWell(
      onTap: () => setState(() => _selectedSubjectId = subject.id),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 170,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? subject.color.withAlpha(26) : palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? subject.color : palette.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(subject.icon, color: subject.color, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    subject.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '$pct%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: subject.color,
                  ),
                ),
              ],
            ),
            LinearProgressIndicator(
              value: subject.progress,
              minHeight: 5,
              borderRadius: BorderRadius.circular(99),
              backgroundColor: subject.color.withAlpha(28),
              valueColor: AlwaysStoppedAnimation<Color>(subject.color),
            ),
            Text(
              '${subject.completedTopics}/${subject.totalTopics} done • ${_formatMinutes(subject.remainingMinutes)} left',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: palette.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubjectDetailPane({
    required AppPalette palette,
    required Color primary,
    required SyllabusController syl,
    required SubjectItem subject,
  }) {
    final int pct = (subject.progress * 100).round();

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: subject.color.withAlpha(32),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(subject.icon, color: subject.color, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subject.name,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '$pct% complete • ${subject.chapters.length} ${syl.labels.chapterLabel}s • ${_formatMinutes(subject.remainingMinutes)} remaining',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit ${syl.labels.subjectLabel}',
                      onPressed: () => _showSubjectDialog(existing: subject),
                      icon: const Icon(Icons.edit_outlined, size: 20),
                    ),
                    IconButton(
                      tooltip: 'Delete ${syl.labels.subjectLabel}',
                      onPressed: () => _confirmDelete(
                        title: 'Delete ${subject.name}?',
                        message:
                            'All ${syl.labels.chapterLabel.toLowerCase()}s and ${syl.labels.topicLabel.toLowerCase()}s inside ${subject.name} will be removed.',
                        onConfirm: () => syl.deleteSubject(subject.id),
                      ),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: AppStatusColors.danger,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        value: subject.progress,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(99),
                        backgroundColor: subject.color.withAlpha(28),
                        valueColor:
                            AlwaysStoppedAnimation<Color>(subject.color),
                      ),
                    ),
                    const SizedBox(width: 14),
                    FilledButton.tonalIcon(
                      onPressed: () => _showChapterDialog(subjectId: subject.id),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text('Add ${syl.labels.chapterLabel}'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: palette.border),
          Expanded(
            child: subject.chapters.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'No ${syl.labels.chapterLabel}s in ${subject.name} yet.',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: palette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () =>
                                _showChapterDialog(subjectId: subject.id),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text('Add First ${syl.labels.chapterLabel}'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: subject.chapters.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final ChapterItem chapter = subject.chapters[index];
                      return _buildChapterCard(
                        palette: palette,
                        syl: syl,
                        subject: subject,
                        chapter: chapter,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildChapterCard({
    required AppPalette palette,
    required SyllabusController syl,
    required SubjectItem subject,
    required ChapterItem chapter,
  }) {
    final int chPct = (chapter.progress * 100).round();
    final List<TopicItem> visibleTopics =
        chapter.topics.where(_matchesTopicFilter).toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chapter.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${chapter.completedTopics}/${chapter.totalTopics} ${syl.labels.topicLabel.toLowerCase()}s • $chPct% • ${_formatMinutes(chapter.remainingMinutes)} left',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Add ${syl.labels.topicLabel}',
                onPressed: () => _showTopicDialog(
                  subjectId: subject.id,
                  chapterId: chapter.id,
                ),
                icon: Icon(Icons.add_circle_outline_rounded,
                    color: subject.color, size: 22),
              ),
              IconButton(
                tooltip: 'Edit ${syl.labels.chapterLabel}',
                onPressed: () => _showChapterDialog(
                  subjectId: subject.id,
                  existing: chapter,
                ),
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
              IconButton(
                tooltip: 'Delete ${syl.labels.chapterLabel}',
                onPressed: () => _confirmDelete(
                  title: 'Delete ${chapter.title}?',
                  message:
                      'All ${syl.labels.topicLabel.toLowerCase()}s in this ${syl.labels.chapterLabel.toLowerCase()} will be deleted.',
                  onConfirm: () => syl.deleteChapter(
                    subjectId: subject.id,
                    chapterId: chapter.id,
                  ),
                ),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: AppStatusColors.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: chapter.progress,
            minHeight: 5,
            borderRadius: BorderRadius.circular(99),
            backgroundColor: subject.color.withAlpha(28),
            valueColor: AlwaysStoppedAnimation<Color>(subject.color),
          ),
          const SizedBox(height: 12),
          if (chapter.topics.isEmpty)
            TextButton.icon(
              onPressed: () => _showTopicDialog(
                subjectId: subject.id,
                chapterId: chapter.id,
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text('Add first ${syl.labels.topicLabel.toLowerCase()}'),
            )
          else if (visibleTopics.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'No ${syl.labels.topicLabel.toLowerCase()}s match your current filter.',
                style: TextStyle(fontSize: 12, color: palette.textSecondary),
              ),
            )
          else
            ...visibleTopics.map(
              (topic) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildTopicTile(
                  palette: palette,
                  syl: syl,
                  subject: subject,
                  chapter: chapter,
                  topic: topic,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTopicTile({
    required AppPalette palette,
    required SyllabusController syl,
    required SubjectItem subject,
    required ChapterItem chapter,
    required TopicItem topic,
  }) {
    final bool isExpanded = _expandedTopicIds.contains(topic.id);
    final Color stColor = _statusColor(topic.status);
    final Color diffColor = _difficultyColor(topic.difficulty);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: topic.status == TopicStatus.completed
              ? AppStatusColors.success.withAlpha(90)
              : palette.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => syl.cycleTopicStatus(
                  subjectId: subject.id,
                  chapterId: chapter.id,
                  topicId: topic.id,
                ),
                borderRadius: BorderRadius.circular(99),
                child: Padding(
                  padding: const EdgeInsets.only(top: 2, right: 8),
                  child: Icon(
                    topic.status == TopicStatus.completed
                        ? Icons.check_circle_rounded
                        : topic.status == TopicStatus.inProgress
                            ? Icons.timelapse_rounded
                            : Icons.radio_button_unchecked_rounded,
                    color: stColor,
                    size: 24,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      topic.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        decoration: topic.status == TopicStatus.completed
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        color: topic.status == TopicStatus.completed
                            ? palette.textSecondary
                            : null,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        InkWell(
                          onTap: () => syl.cycleTopicStatus(
                            subjectId: subject.id,
                            chapterId: chapter.id,
                            topicId: topic.id,
                          ),
                          borderRadius: BorderRadius.circular(99),
                          child: _MiniStatPill(
                            label: _statusLabel(topic.status),
                            color: stColor,
                          ),
                        ),
                        _MiniStatPill(
                          label: _difficultyLabel(topic.difficulty),
                          color: diffColor,
                        ),
                        _MiniStatPill(
                          label: _formatMinutes(topic.estimatedMinutes),
                          color: subject.color,
                        ),
                        if (topic.subtopics.isNotEmpty)
                          _MiniStatPill(
                            label:
                                '${topic.completedSubtopicsCount}/${topic.subtopics.length} ${syl.labels.subtopicLabel}s',
                            color: AppStatusColors.info,
                          ),
                      ],
                    ),
                    if (topic.notes.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        topic.notes,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton.filledTonal(
                    tooltip: 'Focus on this topic in Study Mode',
                    onPressed: () => _launchTopicInStudyMode(
                      subject: subject,
                      chapter: chapter,
                      topic: topic,
                    ),
                    icon: Icon(
                      Icons.play_arrow_rounded,
                      size: 19,
                      color: subject.color,
                    ),
                  ),
                  IconButton(
                    tooltip: topic.isWeak
                        ? 'Remove Weak Flag'
                        : 'Mark as Weak Topic',
                    onPressed: () => syl.toggleTopicWeak(
                      subjectId: subject.id,
                      chapterId: chapter.id,
                      topicId: topic.id,
                    ),
                    icon: Icon(
                      topic.isWeak
                          ? Icons.flag_rounded
                          : Icons.outlined_flag_rounded,
                      size: 19,
                      color: topic.isWeak
                          ? AppStatusColors.danger
                          : palette.textSecondary,
                    ),
                  ),
                  IconButton(
                    tooltip: isExpanded
                        ? 'Hide ${syl.labels.subtopicLabel}s'
                        : 'Show / Add ${syl.labels.subtopicLabel}s',
                    onPressed: () {
                      setState(() {
                        if (isExpanded) {
                          _expandedTopicIds.remove(topic.id);
                        } else {
                          _expandedTopicIds.add(topic.id);
                        }
                      });
                    },
                    icon: Icon(
                      isExpanded
                          ? Icons.expand_less_rounded
                          : Icons.checklist_rounded,
                      size: 20,
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (choice) {
                      if (choice == 'edit') {
                        _showTopicDialog(
                          subjectId: subject.id,
                          chapterId: chapter.id,
                          existing: topic,
                        );
                      } else if (choice == 'subtopic') {
                        _showAddSubtopicDialog(
                          subjectId: subject.id,
                          chapterId: chapter.id,
                          topicId: topic.id,
                        );
                      } else if (choice == 'delete') {
                        _confirmDelete(
                          title: 'Delete ${topic.title}?',
                          message:
                              'This ${syl.labels.topicLabel.toLowerCase()} and its ${syl.labels.subtopicLabel.toLowerCase()}s will be removed.',
                          onConfirm: () => syl.deleteTopic(
                            subjectId: subject.id,
                            chapterId: chapter.id,
                            topicId: topic.id,
                          ),
                        );
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'subtopic',
                        child: Text('Add ${syl.labels.subtopicLabel}'),
                      ),
                      PopupMenuItem(
                        value: 'edit',
                        child: Text('Edit ${syl.labels.topicLabel}'),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Delete',
                          style: TextStyle(color: AppStatusColors.danger),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          if (isExpanded) ...[
            const Divider(height: 18),
            ...topic.subtopics.map(
              (sub) => Row(
                children: [
                  Checkbox(
                    value: sub.isCompleted,
                    onChanged: (_) => syl.toggleSubtopic(
                      subjectId: subject.id,
                      chapterId: chapter.id,
                      topicId: topic.id,
                      subtopicId: sub.id,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      sub.title,
                      style: TextStyle(
                        fontSize: 13,
                        decoration: sub.isCompleted
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        color: sub.isCompleted ? palette.textSecondary : null,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove',
                    onPressed: () => syl.deleteSubtopic(
                      subjectId: subject.id,
                      chapterId: chapter.id,
                      topicId: topic.id,
                      subtopicId: sub.id,
                    ),
                    icon: const Icon(Icons.close_rounded, size: 16),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _showAddSubtopicDialog(
                  subjectId: subject.id,
                  chapterId: chapter.id,
                  topicId: topic.id,
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: Text('Add ${syl.labels.subtopicLabel}'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniStatPill extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniStatPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
