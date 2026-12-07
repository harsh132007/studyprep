import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/assessment_models.dart';
import '../models/planner_models.dart';
import '../models/syllabus_models.dart';
import '../services/focus_guard_service.dart';
import '../theme/app_theme.dart';
import 'post_study_test_screen.dart';

Color _alpha(Color c, double opacity) {
  return c.withAlpha((opacity.clamp(0.0, 1.0) * 255).round());
}

class _DayActivity {
  final DateTime date;
  final String key;
  final int plannedMinutes;
  final int actualMinutes;
  final int focusSessions;
  final int blockedCount;

  const _DayActivity({
    required this.date,
    required this.key,
    required this.plannedMinutes,
    required this.actualMinutes,
    required this.focusSessions,
    required this.blockedCount,
  });
}

class _RevisionQueueItem {
  final String id;
  final String subject;
  final String chapter;
  final String subtitle;
  final String reasonBadge;
  final Color badgeColor;
  final double urgencyScore; // Higher = revise sooner
  final int colorIndex;
  final int revisionStep; // 0, 1, 2, 3+
  final DateTime? lastRevisedAt;

  const _RevisionQueueItem({
    required this.id,
    required this.subject,
    required this.chapter,
    required this.subtitle,
    required this.reasonBadge,
    required this.badgeColor,
    required this.urgencyScore,
    required this.colorIndex,
    required this.revisionStep,
    this.lastRevisedAt,
  });

  int get nextIntervalDays {
    const List<int> intervals = [1, 3, 7, 14, 30];
    return intervals[revisionStep.clamp(0, intervals.length - 1)];
  }

  DateTime? get nextDueDate =>
      lastRevisedAt?.add(Duration(days: nextIntervalDays));

  bool get isDueNow {
    if (lastRevisedAt == null) return true;
    final DateTime due = nextDueDate!;
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime dueDay = DateTime(due.year, due.month, due.day);
    return !dueDay.isAfter(today);
  }
}

class _RevisionLogEntry {
  final int count;
  final int lastRevisedMillis;

  const _RevisionLogEntry({
    required this.count,
    required this.lastRevisedMillis,
  });

  Map<String, dynamic> toJson() => {
        'count': count,
        'lastRevisedMillis': lastRevisedMillis,
      };

  factory _RevisionLogEntry.fromJson(Map<String, dynamic> json) {
    return _RevisionLogEntry(
      count: (json['count'] as num?)?.toInt() ?? 0,
      lastRevisedMillis: (json['lastRevisedMillis'] as num?)?.toInt() ?? 0,
    );
  }
}

class AnalyticsScreen extends StatefulWidget {
  final AppSettingsController settings;
  final SyllabusController syllabus;
  final PlannerController planner;
  final VoidCallback onOpenStudyMode;
  final VoidCallback onOpenPlanner;
  final VoidCallback onOpenSyllabus;

  const AnalyticsScreen({
    super.key,
    required this.settings,
    required this.syllabus,
    required this.planner,
    required this.onOpenStudyMode,
    required this.onOpenPlanner,
    required this.onOpenSyllabus,
  });

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen>
    with WidgetsBindingObserver {
  static const String _revisionPrefsKey = 'studyprep_revision_log_v1';

  final AssessmentStore _assessments = AssessmentStore.instance;
  List<StudySessionRecord> _focusHistory = [];
  Map<String, _RevisionLogEntry> _revisionLog = {};
  bool _loading = true;

  // Interactive controls
  int _sectionIndex = 0; // 0 = Overview, 1 = Mastery & Tests, 2 = Revision Studio
  int _rangeDays = 7; // 7, 14, 30
  int _selectedBarIndex = 6;
  String? _selectedHeatmapKey;

  static const List<String> _weekdayShorts = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];
  static const List<String> _monthShorts = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshExternalData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshExternalData();
    }
  }

  Future<void> _refreshExternalData() async {
    await _assessments.ensureLoaded();
    final List<StudySessionRecord> sessions =
        await FocusGuardService.loadHistory();
    final Map<String, _RevisionLogEntry> revMap = await _loadRevisionLog();

    if (!mounted) return;
    setState(() {
      _focusHistory = sessions;
      _revisionLog = revMap;
      _loading = false;
    });
  }

  Future<Map<String, _RevisionLogEntry>> _loadRevisionLog() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_revisionPrefsKey);
      if (raw == null || raw.isEmpty) return {};
      final Map<String, dynamic> decoded =
          jsonDecode(raw) as Map<String, dynamic>;
      final Map<String, _RevisionLogEntry> parsed = {};
      decoded.forEach((k, v) {
        if (v is Map) {
          parsed[k] = _RevisionLogEntry.fromJson(Map<String, dynamic>.from(v));
        }
      });
      return parsed;
    } catch (_) {
      return {};
    }
  }

  Future<void> _markItemRevised(String itemId, String label) async {
    final _RevisionLogEntry prev = _revisionLog[itemId] ??
        const _RevisionLogEntry(count: 0, lastRevisedMillis: 0);
    final _RevisionLogEntry updated = _RevisionLogEntry(
      count: prev.count + 1,
      lastRevisedMillis: DateTime.now().millisecondsSinceEpoch,
    );

    setState(() {
      _revisionLog[itemId] = updated;
    });

    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, dynamic> serialized = {};
      _revisionLog.forEach((k, v) => serialized[k] = v.toJson());
      await prefs.setString(_revisionPrefsKey, jsonEncode(serialized));
    } catch (_) {}

    if (!mounted) return;
    const List<int> intervals = [1, 3, 7, 14, 30];
    final int nextDays =
        intervals[updated.count.clamp(0, intervals.length - 1)];
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Revision #${updated.count} logged for "$label"! Next spaced review in $nextDays day(s).',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _scheduleRevisionIntoPlanner(_RevisionQueueItem item) {
    final DateTime today = widget.planner.todayDate;
    final int existingTodayMins = widget.planner.plannedMinutesForDate(today);
    final String slot = formatClockFromMinutes(
      widget.planner.rules.startHour * 60 + existingTodayMins,
    );

    widget.planner.addTask(
      date: today,
      timeSlot: slot,
      subjectName: item.subject,
      chapterTitle: item.chapter,
      title: 'Revision: ${item.chapter}',
      durationMinutes: 30,
      colorIndex: item.colorIndex,
      taskType: PlanTaskType.revision,
      notes: 'Scheduled from Analytics Revision Studio (${item.reasonBadge}).',
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Added 30m revision for "${item.chapter}" to Today\'s Planner ($slot)!',
        ),
        action: SnackBarAction(
          label: 'Open Planner',
          onPressed: widget.onOpenPlanner,
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ==========================================================================
  // LIVE DATA AGGREGATION (COMBINES PLANNER + FOCUS GUARD + SYLLABUS + TESTS)
  // ==========================================================================

  Map<String, _DayActivity> _buildDailyActivityMap(int totalDaysBack) {
    final DateTime today = widget.planner.todayDate;
    final Map<String, int> focusMinsByDay = {};
    final Map<String, int> focusCountByDay = {};
    final Map<String, int> blockedByDay = {};

    for (final StudySessionRecord s in _focusHistory) {
      final int ts = s.endedAtMillis > 0 ? s.endedAtMillis : s.startedAtMillis;
      if (ts <= 0) continue;
      final DateTime dt = DateTime.fromMillisecondsSinceEpoch(ts);
      final String key = dateToKey(dt);
      focusMinsByDay[key] = (focusMinsByDay[key] ?? 0) + s.actualMinutes;
      focusCountByDay[key] = (focusCountByDay[key] ?? 0) + 1;
      blockedByDay[key] = (blockedByDay[key] ?? 0) + s.blockedCount;
    }

    final Map<String, _DayActivity> result = {};
    for (int i = totalDaysBack - 1; i >= 0; i--) {
      final DateTime d = today.subtract(Duration(days: i));
      final String key = dateToKey(d);
      final int planned = widget.planner.plannedMinutesForDate(d);
      final int plannerDone = widget.planner.completedMinutesForDate(d);
      final int focusMins = focusMinsByDay[key] ?? 0;

      // Combine real study minutes without double-counting if user did both
      final int actual = max(plannerDone, focusMins) +
          (plannerDone > 0 && focusMins > 0
              ? (min(plannerDone, focusMins) * 0.35).round()
              : 0);

      result[key] = _DayActivity(
        date: d,
        key: key,
        plannedMinutes: planned,
        actualMinutes: actual,
        focusSessions: focusCountByDay[key] ?? 0,
        blockedCount: blockedByDay[key] ?? 0,
      );
    }
    return result;
  }

  ({int currentStreak, int bestStreak, int activeDays}) _computeStreaks(
    Map<String, _DayActivity> map,
  ) {
    final List<_DayActivity> ordered = map.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    int best = 0;
    int running = 0;
    int activeDays = 0;

    for (final _DayActivity day in ordered) {
      if (day.actualMinutes > 0) {
        activeDays++;
        running++;
        if (running > best) best = running;
      } else {
        running = 0;
      }
    }

    // Current streak counts backwards from today (or yesterday if today not studied yet)
    int current = 0;
    for (int i = ordered.length - 1; i >= 0; i--) {
      final _DayActivity day = ordered[i];
      if (day.actualMinutes > 0) {
        current++;
      } else {
        // Allow today to be 0 if yesterday had an active streak
        if (i == ordered.length - 1) continue;
        break;
      }
    }

    return (currentStreak: current, bestStreak: best, activeDays: activeDays);
  }

  ({
    int readinessScore,
    String label,
    double syllabusScore,
    double paceScore,
    double testScore,
    double disciplineScore,
  }) _computeExamReadiness(
    PlanFeasibilityReport feasibility,
    Map<String, _DayActivity> activity84,
  ) {
    final double syllabusScore = widget.syllabus.overallProgress.clamp(0.0, 1.0);

    final double paceScore;
    switch (feasibility.statusLabel) {
      case 'Ahead':
        paceScore = 1.0;
        break;
      case 'On Track':
        paceScore = 0.85;
        break;
      case 'Tight':
        paceScore = 0.62;
        break;
      default:
        paceScore = 0.35;
        break;
    }

    final double testScore = _assessments.reports.isNotEmpty
        ? (_assessments.averageRating / 10.0).clamp(0.0, 1.0)
        : syllabusScore;

    // Discipline: blend of focus session completion rate & last 7-day consistency
    double sessionCompletion = 0.75;
    if (_focusHistory.isNotEmpty) {
      final int completed = _focusHistory.where((s) => s.completed).length;
      sessionCompletion = completed / _focusHistory.length;
    }
    final DateTime today = widget.planner.todayDate;
    int activeLast7 = 0;
    for (int i = 0; i < 7; i++) {
      final String key = dateToKey(today.subtract(Duration(days: i)));
      if ((activity84[key]?.actualMinutes ?? 0) > 0) activeLast7++;
    }
    final double consistency7 = activeLast7 / 7.0;
    final double disciplineScore =
        ((sessionCompletion * 0.55) + (consistency7 * 0.45)).clamp(0.0, 1.0);

    final double blended = (syllabusScore * 0.35) +
        (testScore * 0.30) +
        (paceScore * 0.20) +
        (disciplineScore * 0.15);
    final int score = (blended * 100).round().clamp(0, 100);

    String label;
    if (score >= 82) {
      label = 'Exam Ready';
    } else if (score >= 65) {
      label = 'Strong Momentum';
    } else if (score >= 45) {
      label = 'Building Pace';
    } else {
      label = 'Needs Acceleration';
    }

    return (
      readinessScore: score,
      label: label,
      syllabusScore: syllabusScore,
      paceScore: paceScore,
      testScore: testScore,
      disciplineScore: disciplineScore,
    );
  }

  List<_RevisionQueueItem> _buildRevisionQueue() {
    final List<_RevisionQueueItem> items = [];
    final Set<String> seenKeys = {};

    // 1. Pull chapters rated below 7.5/10 from Post-Study Assessments
    final Map<String, AssessmentReport> latestByChapter = {};
    for (final AssessmentReport r in _assessments.reports) {
      final String normKey =
          '${r.subject.toLowerCase()}::${r.chapter.toLowerCase()}';
      latestByChapter.putIfAbsent(normKey, () => r);
    }

    latestByChapter.forEach((String normKey, AssessmentReport r) {
      if (r.ratingOutOf10 < 8.0) {
        final String id = 'test_$normKey';
        final _RevisionLogEntry? log = _revisionLog[id];
        final DateTime? lastRev = (log != null && log.lastRevisedMillis > 0)
            ? DateTime.fromMillisecondsSinceEpoch(log.lastRevisedMillis)
            : null;
        final bool critical = r.ratingOutOf10 < 5.5;
        final int subjColorIdx = _colorIndexForSubjectName(r.subject);
        seenKeys.add(normKey);

        items.add(
          _RevisionQueueItem(
            id: id,
            subject: r.subject,
            chapter: r.chapter,
            subtitle:
                'Test Rating: ${r.ratingOutOf10.toStringAsFixed(1)}/10 • ${r.weakAreas.length} weak area(s) detected',
            reasonBadge: critical ? 'Low Test Score' : 'Boost Mastery',
            badgeColor:
                critical ? AppStatusColors.danger : AppStatusColors.warning,
            urgencyScore: (10.0 - r.ratingOutOf10) * 12.0 +
                (lastRev == null ? 15.0 : 0.0),
            colorIndex: subjColorIdx,
            revisionStep: log?.count ?? 0,
            lastRevisedAt: lastRev,
          ),
        );
      }
    });

    // 2. Pull Weak or Hard topics from Syllabus Manager
    for (final SubjectItem sub in widget.syllabus.subjects) {
      for (final ChapterItem ch in sub.chapters) {
        for (final TopicItem top in ch.topics) {
          if (!top.isWeak && top.difficulty != DifficultyLevel.hard) continue;
          final String normKey =
              '${sub.name.toLowerCase()}::${top.title.toLowerCase()}';
          if (seenKeys.contains(normKey)) continue;
          seenKeys.add(normKey);

          final String id = 'syl_${top.id}';
          final _RevisionLogEntry? log = _revisionLog[id];
          final DateTime? lastRev = (log != null && log.lastRevisedMillis > 0)
              ? DateTime.fromMillisecondsSinceEpoch(log.lastRevisedMillis)
              : null;

          items.add(
            _RevisionQueueItem(
              id: id,
              subject: sub.name,
              chapter: top.title,
              subtitle:
                  '${ch.title} • ${top.isWeak ? 'Flagged Weak' : 'Hard Difficulty'} • ${_formatMinutes(top.estimatedMinutes)}',
              reasonBadge: top.isWeak ? 'Weak Topic' : 'Hard Topic',
              badgeColor: top.isWeak
                  ? AppStatusColors.danger
                  : AppStatusColors.info,
              urgencyScore:
                  (top.isWeak ? 75.0 : 55.0) + (lastRev == null ? 10.0 : 0.0),
              colorIndex: sub.colorIndex,
              revisionStep: log?.count ?? 0,
              lastRevisedAt: lastRev,
            ),
          );
        }
      }
    }

    // Sort: Due now first, then highest urgency
    items.sort((a, b) {
      if (a.isDueNow != b.isDueNow) return a.isDueNow ? -1 : 1;
      return b.urgencyScore.compareTo(a.urgencyScore);
    });
    return items;
  }

  int _colorIndexForSubjectName(String name) {
    final String lower = name.trim().toLowerCase();
    for (final SubjectItem s in widget.syllabus.subjects) {
      if (s.name.trim().toLowerCase() == lower) return s.colorIndex;
    }
    return lower.hashCode.abs() % kSubjectColors.length;
  }

  String _formatMinutes(int totalMinutes) {
    final int mins = totalMinutes.abs();
    final int h = mins ~/ 60;
    final int m = mins % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  String _formatShortDate(DateTime d) =>
      '${d.day} ${_monthShorts[d.month - 1]}';

  // ==========================================================================
  // MAIN BUILD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.settings,
        widget.syllabus,
        widget.planner,
        _assessments,
      ]),
      builder: (context, _) {
        final AppSettingsController s = widget.settings;
        final SyllabusController syl = widget.syllabus;
        final PlannerController pl = widget.planner;
        final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
        final Color primary = s.accentColor;

        final Map<String, _DayActivity> activity84 = _buildDailyActivityMap(84);
        final PlanFeasibilityReport feasibility = pl.computeFeasibility(
          examDate: s.examDate,
          syllabus: syl,
        );
        final streaks = _computeStreaks(activity84);
        final readiness = _computeExamReadiness(feasibility, activity84);
        final List<_RevisionQueueItem> revisionQueue = _buildRevisionQueue();
        final int dueRevisionsCount =
            revisionQueue.where((r) => r.isDueNow).length;

        return LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth >= 860;
            final double pad = isWide ? 24 : 14;

            return RefreshIndicator(
              onRefresh: _refreshExternalData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(horizontal: pad, vertical: 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // TOP HEADER + STUDIO SECTION TABS
                        _buildStudioHeader(
                          palette: palette,
                          primary: primary,
                          dueRevisionsCount: dueRevisionsCount,
                          isWide: isWide,
                        ),
                        const SizedBox(height: 16),

                        // SECTION 0: OVERVIEW & CONSISTENCY
                        if (_sectionIndex == 0) ...[
                          _buildReadinessHeroCard(
                            palette: palette,
                            primary: primary,
                            s: s,
                            feasibility: feasibility,
                            readiness: readiness,
                            isWide: isWide,
                          ),
                          const SizedBox(height: 16),
                          _buildKpiRow(
                            palette: palette,
                            primary: primary,
                            syl: syl,
                            streaks: streaks,
                            isWide: isWide,
                          ),
                          const SizedBox(height: 16),
                          _buildPlannedVsActualChartCard(
                            palette: palette,
                            primary: primary,
                            s: s,
                            activity84: activity84,
                          ),
                          const SizedBox(height: 16),
                          if (isWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: _buildConsistencyHeatmapCard(
                                    palette: palette,
                                    primary: primary,
                                    s: s,
                                    activity84: activity84,
                                    streaks: streaks,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 4,
                                  child: _buildTimeOfDayCard(
                                    palette: palette,
                                    primary: primary,
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            _buildConsistencyHeatmapCard(
                              palette: palette,
                              primary: primary,
                              s: s,
                              activity84: activity84,
                              streaks: streaks,
                            ),
                            const SizedBox(height: 16),
                            _buildTimeOfDayCard(
                              palette: palette,
                              primary: primary,
                            ),
                          ],
                        ],

                        // SECTION 1: SUBJECT MASTERY, 1-10 TEST TRENDS & DISTRACTIONS
                        if (_sectionIndex == 1) ...[
                          if (isWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: _buildTestRatingTrendCard(
                                    palette: palette,
                                    primary: primary,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 4,
                                  child: _buildSkillAccuracyCard(
                                    palette: palette,
                                    primary: primary,
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            _buildTestRatingTrendCard(
                              palette: palette,
                              primary: primary,
                            ),
                            const SizedBox(height: 16),
                            _buildSkillAccuracyCard(
                              palette: palette,
                              primary: primary,
                            ),
                          ],
                          const SizedBox(height: 16),
                          if (isWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: _buildSubjectMasteryMatrixCard(
                                    palette: palette,
                                    primary: primary,
                                    syl: syl,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 4,
                                  child: _buildDistractionAuditCard(
                                    palette: palette,
                                    primary: primary,
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            _buildSubjectMasteryMatrixCard(
                              palette: palette,
                              primary: primary,
                              syl: syl,
                            ),
                            const SizedBox(height: 16),
                            _buildDistractionAuditCard(
                              palette: palette,
                              primary: primary,
                            ),
                          ],
                        ],

                        // SECTION 2: SPACED-REPETITION REVISION STUDIO
                        if (_sectionIndex == 2) ...[
                          _buildRevisionStudioCard(
                            palette: palette,
                            primary: primary,
                            queue: revisionQueue,
                            dueCount: dueRevisionsCount,
                          ),
                        ],

                        const SizedBox(height: 28),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStudioHeader({
    required AppPalette palette,
    required Color primary,
    required int dueRevisionsCount,
    required bool isWide,
  }) {
    final Widget titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pro Analytics & Revision Studio',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          'Live insights across Syllabus, Planner, Focus Guard & 1–10 Topic Tests',
          style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
        ),
      ],
    );

    final Widget switcher = SegmentedButton<int>(
      segments: [
        const ButtonSegment<int>(
          value: 0,
          icon: Icon(Icons.insights_rounded, size: 17),
          label: Text('Overview'),
        ),
        const ButtonSegment<int>(
          value: 1,
          icon: Icon(Icons.radar_rounded, size: 17),
          label: Text('Mastery'),
        ),
        ButtonSegment<int>(
          value: 2,
          icon: const Icon(Icons.auto_fix_high_rounded, size: 17),
          label: Text(
            dueRevisionsCount > 0 ? 'Revise ($dueRevisionsCount)' : 'Revise',
          ),
        ),
      ],
      selected: {_sectionIndex},
      onSelectionChanged: (sel) => setState(() => _sectionIndex = sel.first),
    );

    final Widget refreshBtn = IconButton(
      tooltip: 'Refresh Live Analytics',
      onPressed: _refreshExternalData,
      icon: const Icon(Icons.refresh_rounded),
    );

    if (isWide) {
      return Row(
        children: [
          Expanded(child: titleBlock),
          switcher,
          const SizedBox(width: 6),
          refreshBtn,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: titleBlock),
            refreshBtn,
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: switcher),
      ],
    );
  }

  Widget _buildReadinessHeroCard({
    required AppPalette palette,
    required Color primary,
    required AppSettingsController s,
    required PlanFeasibilityReport feasibility,
    required ({
      int readinessScore,
      String label,
      double syllabusScore,
      double paceScore,
      double testScore,
      double disciplineScore,
    }) readiness,
    required bool isWide,
  }) {
    final Color scoreColor = readiness.readinessScore >= 80
        ? AppStatusColors.success
        : (readiness.readinessScore >= 60
            ? primary
            : (readiness.readinessScore >= 40
                ? AppStatusColors.warning
                : AppStatusColors.danger));

    final Widget gauge = SizedBox(
      width: 132,
      height: 132,
      child: CustomPaint(
        painter: _CircularScorePainter(
          progress: readiness.readinessScore / 100.0,
          color: scoreColor,
          trackColor: _alpha(scoreColor, 0.16),
          strokeWidth: 12,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${readiness.readinessScore}%',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: scoreColor,
                ),
              ),
              Text(
                'Readiness',
                style: TextStyle(fontSize: 11, color: palette.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );

    final Widget pillars = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _AnalyticsPill(
              label: '${s.examName} • ${s.daysUntilExam}d left',
              color: primary,
            ),
            _AnalyticsPill(
              label: readiness.label,
              color: scoreColor,
            ),
            _AnalyticsPill(
              label:
                  'Pace: ${feasibility.statusLabel} (${_formatMinutes(feasibility.requiredMinutesPerStudyDay)}/day needed)',
              color: AppStatusColors.info,
            ),
          ],
        ),
        const SizedBox(height: 14),
        _pillarBar(
          'Syllabus Completion',
          readiness.syllabusScore,
          primary,
          palette,
        ),
        const SizedBox(height: 8),
        _pillarBar(
          _assessments.reports.isNotEmpty
              ? 'Topic Test Mastery (Avg ${_assessments.averageRating}/10)'
              : 'Topic Test Mastery (Take a test to calibrate)',
          readiness.testScore,
          AppStatusColors.success,
          palette,
        ),
        const SizedBox(height: 8),
        _pillarBar(
          'Schedule Feasibility Pace',
          readiness.paceScore,
          AppStatusColors.info,
          palette,
        ),
        const SizedBox(height: 8),
        _pillarBar(
          'Focus Guard Discipline',
          readiness.disciplineScore,
          AppStatusColors.warning,
          palette,
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _alpha(scoreColor, 0.35), width: 1.4),
      ),
      child: isWide
          ? Row(
              children: [
                gauge,
                const SizedBox(width: 24),
                Expanded(child: pillars),
              ],
            )
          : Column(
              children: [
                gauge,
                const SizedBox(height: 18),
                pillars,
              ],
            ),
    );
  }

  Widget _pillarBar(
    String label,
    double value,
    Color color,
    AppPalette palette,
  ) {
    final int pct = (value * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '$pct%',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: _alpha(color, 0.16),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _buildKpiRow({
    required AppPalette palette,
    required Color primary,
    required SyllabusController syl,
    required ({int currentStreak, int bestStreak, int activeDays}) streaks,
    required bool isWide,
  }) {
    final int totalFocusMins =
        _focusHistory.fold<int>(0, (sum, s) => sum + s.actualMinutes);
    final int totalBlocked =
        _focusHistory.fold<int>(0, (sum, s) => sum + s.blockedCount);
    final String avgRatingText = _assessments.reports.isEmpty
        ? '—'
        : '${_assessments.averageRating.toStringAsFixed(1)}/10';

    final List<Widget> tiles = [
      _KpiBox(
        title: 'Current Streak',
        value: '${streaks.currentStreak}d',
        subtitle: 'Best: ${streaks.bestStreak}d • ${streaks.activeDays} active',
        icon: Icons.local_fire_department_rounded,
        color: AppStatusColors.warning,
        palette: palette,
      ),
      _KpiBox(
        title: 'Avg Test Rating',
        value: avgRatingText,
        subtitle: '${_assessments.reports.length} chapter test(s)',
        icon: Icons.workspace_premium_rounded,
        color: AppStatusColors.success,
        palette: palette,
      ),
      _KpiBox(
        title: 'Deep Focus Time',
        value: _formatMinutes(totalFocusMins),
        subtitle: '${_focusHistory.length} Study Mode sessions',
        icon: Icons.timer_rounded,
        color: primary,
        palette: palette,
      ),
      _KpiBox(
        title: 'Distractions Stopped',
        value: '$totalBlocked',
        subtitle: '${syl.weakTopicsCount} weak syllabus topics',
        icon: Icons.gpp_good_rounded,
        color: AppStatusColors.info,
        palette: palette,
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          Expanded(child: tiles[0]),
          const SizedBox(width: 12),
          Expanded(child: tiles[1]),
          const SizedBox(width: 12),
          Expanded(child: tiles[2]),
          const SizedBox(width: 12),
          Expanded(child: tiles[3]),
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: tiles[0]),
            const SizedBox(width: 10),
            Expanded(child: tiles[1]),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: tiles[2]),
            const SizedBox(width: 10),
            Expanded(child: tiles[3]),
          ],
        ),
      ],
    );
  }

  Widget _buildPlannedVsActualChartCard({
    required AppPalette palette,
    required Color primary,
    required AppSettingsController s,
    required Map<String, _DayActivity> activity84,
  }) {
    final DateTime today = widget.planner.todayDate;
    final List<_DayActivity> window = [];
    for (int i = _rangeDays - 1; i >= 0; i--) {
      final DateTime d = today.subtract(Duration(days: i));
      final String key = dateToKey(d);
      window.add(
        activity84[key] ??
            _DayActivity(
              date: d,
              key: key,
              plannedMinutes: 0,
              actualMinutes: 0,
              focusSessions: 0,
              blockedCount: 0,
            ),
      );
    }

    final int safeIndex = _selectedBarIndex.clamp(0, window.length - 1);
    final _DayActivity selected = window[safeIndex];
    final int target = s.dailyTargetMinutes;

    int maxVal = target;
    int totalActual = 0;
    int totalPlanned = 0;
    int goalHitDays = 0;
    for (final _DayActivity d in window) {
      totalActual += d.actualMinutes;
      totalPlanned += d.plannedMinutes;
      if (d.actualMinutes >= target) goalHitDays++;
      if (d.actualMinutes > maxVal) maxVal = d.actualMinutes;
      if (d.plannedMinutes > maxVal) maxVal = d.plannedMinutes;
    }
    if (maxVal < 60) maxVal = 60;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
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
                    const Text(
                      'Planned vs. Actual Study Hours',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Tap any day to inspect planned load vs. real focus completed',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 6,
                children: [7, 14, 30].map((days) {
                  return ChoiceChip(
                    label: Text('${days}D'),
                    selected: _rangeDays == days,
                    onSelected: (_) {
                      setState(() {
                        _rangeDays = days;
                        _selectedBarIndex = days - 1;
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _AnalyticsPill(
                label: 'Actual: ${_formatMinutes(totalActual)}',
                color: primary,
              ),
              _AnalyticsPill(
                label: 'Planned: ${_formatMinutes(totalPlanned)}',
                color: AppStatusColors.info,
              ),
              _AnalyticsPill(
                label: 'Target Hit: $goalHitDays/$_rangeDays days',
                color: AppStatusColors.success,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Dual Bar Chart
          SizedBox(
            height: 170,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(window.length, (i) {
                  final _DayActivity item = window[i];
                  final bool isSel = i == safeIndex;
                  final double plannedH =
                      (item.plannedMinutes / maxVal).clamp(0.03, 1.0) * 112;
                  final double actualH =
                      (item.actualMinutes / maxVal).clamp(0.03, 1.0) * 112;
                  final bool hitGoal = item.actualMinutes >= target;
                  final double slotWidth = _rangeDays == 7 ? 56 : 36;

                  return GestureDetector(
                    onTap: () => setState(() => _selectedBarIndex = i),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: slotWidth,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: isSel
                            ? _alpha(primary, 0.10)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (_rangeDays == 7)
                            Text(
                              item.actualMinutes == 0
                                  ? '0'
                                  : _formatMinutes(item.actualMinutes),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: isSel
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: palette.textSecondary,
                              ),
                            ),
                          const SizedBox(height: 4),
                          Expanded(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  width: _rangeDays == 7 ? 12 : 9,
                                  height: item.plannedMinutes == 0 ? 4 : plannedH,
                                  decoration: BoxDecoration(
                                    color: _alpha(AppStatusColors.info, 0.45),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                                const SizedBox(width: 3),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  width: _rangeDays == 7 ? 14 : 10,
                                  height: item.actualMinutes == 0 ? 4 : actualH,
                                  decoration: BoxDecoration(
                                    color: hitGoal
                                        ? AppStatusColors.success
                                        : primary,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _rangeDays == 7
                                ? (i == window.length - 1
                                    ? 'Today'
                                    : _weekdayShorts[item.date.weekday - 1])
                                : '${item.date.day}',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight:
                                  isSel ? FontWeight.w800 : FontWeight.w500,
                              color: isSel ? primary : palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Legend & Selected Inspector
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today_rounded, size: 17, color: primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${_formatShortDate(selected.date)}: Actual ${_formatMinutes(selected.actualMinutes)} vs Planned ${_formatMinutes(selected.plannedMinutes)} • ${selected.focusSessions} Focus session(s) • ${selected.blockedCount} blocked',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConsistencyHeatmapCard({
    required AppPalette palette,
    required Color primary,
    required AppSettingsController s,
    required Map<String, _DayActivity> activity84,
    required ({int currentStreak, int bestStreak, int activeDays}) streaks,
  }) {
    final List<_DayActivity> ordered = activity84.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final int target = max(30, s.dailyTargetMinutes);
    final _DayActivity? picked =
        _selectedHeatmapKey != null ? activity84[_selectedHeatmapKey] : null;

    Color cellColor(int mins) {
      if (mins <= 0) return _alpha(palette.border, 0.55);
      final double ratio = mins / target;
      if (ratio >= 1.0) return primary;
      if (ratio >= 0.65) return _alpha(primary, 0.72);
      if (ratio >= 0.30) return _alpha(primary, 0.45);
      return _alpha(primary, 0.24);
    }

    // Group into 12 columns of 7 days
    final int colCount = (ordered.length / 7).ceil();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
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
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '12-Week Study Consistency Heatmap',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Tap any square to see exact hours studied that day',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              _AnalyticsPill(
                label: '${streaks.activeDays}/84 active',
                color: AppStatusColors.success,
              ),
            ],
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(colCount, (col) {
                return Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: Column(
                    children: List.generate(7, (row) {
                      final int idx = col * 7 + row;
                      if (idx >= ordered.length) {
                        return const SizedBox(width: 18, height: 18);
                      }
                      final _DayActivity day = ordered[idx];
                      final bool isSel = day.key == _selectedHeatmapKey;
                      return GestureDetector(
                        onTap: () =>
                            setState(() => _selectedHeatmapKey = day.key),
                        child: Container(
                          width: 18,
                          height: 18,
                          margin: const EdgeInsets.only(bottom: 5),
                          decoration: BoxDecoration(
                            color: cellColor(day.actualMinutes),
                            borderRadius: BorderRadius.circular(4),
                            border: isSel
                                ? Border.all(
                                    color: palette.textPrimary,
                                    width: 1.6,
                                  )
                                : null,
                          ),
                        ),
                      );
                    }),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'Less',
                style: TextStyle(fontSize: 11, color: palette.textSecondary),
              ),
              const SizedBox(width: 6),
              ...[0, (target * 0.25).round(), (target * 0.55).round(), target]
                  .map(
                (v) => Container(
                  width: 13,
                  height: 13,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    color: cellColor(v),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Text(
                'More',
                style: TextStyle(fontSize: 11, color: palette.textSecondary),
              ),
              const Spacer(),
              if (picked != null)
                Text(
                  '${_formatShortDate(picked.date)}: ${_formatMinutes(picked.actualMinutes)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimeOfDayCard({
    required AppPalette palette,
    required Color primary,
  }) {
    final List<({String label, String range, IconData icon, int mins})> buckets;
    int morning = 0;
    int afternoon = 0;
    int evening = 0;
    int night = 0;

    for (final StudySessionRecord s in _focusHistory) {
      final int ts = s.startedAtMillis > 0 ? s.startedAtMillis : s.endedAtMillis;
      if (ts <= 0) continue;
      final int hr = DateTime.fromMillisecondsSinceEpoch(ts).hour;
      if (hr >= 5 && hr < 12) {
        morning += s.actualMinutes;
      } else if (hr >= 12 && hr < 17) {
        afternoon += s.actualMinutes;
      } else if (hr >= 17 && hr < 21) {
        evening += s.actualMinutes;
      } else {
        night += s.actualMinutes;
      }
    }

    // Also count assessment sessions if focus history is empty
    if (morning + afternoon + evening + night == 0) {
      for (final AssessmentReport r in _assessments.reports) {
        final int hr = r.completedAt.hour;
        if (hr >= 5 && hr < 12) {
          morning += r.studiedMinutes;
        } else if (hr >= 12 && hr < 17) {
          afternoon += r.studiedMinutes;
        } else if (hr >= 17 && hr < 21) {
          evening += r.studiedMinutes;
        } else {
          night += r.studiedMinutes;
        }
      }
    }

    buckets = [
      (
        label: 'Morning',
        range: '5 AM – 12 PM',
        icon: Icons.wb_sunny_rounded,
        mins: morning,
      ),
      (
        label: 'Afternoon',
        range: '12 PM – 5 PM',
        icon: Icons.light_mode_rounded,
        mins: afternoon,
      ),
      (
        label: 'Evening',
        range: '5 PM – 9 PM',
        icon: Icons.wb_twilight_rounded,
        mins: evening,
      ),
      (
        label: 'Late Night',
        range: '9 PM – 5 AM',
        icon: Icons.nights_stay_rounded,
        mins: night,
      ),
    ];

    final int total = morning + afternoon + evening + night;
    final int maxBucket =
        buckets.fold<int>(1, (acc, b) => max(acc, b.mins));
    final bestBucket = buckets.reduce((a, b) => a.mins >= b.mins ? a : b);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Peak Focus Time-of-Day',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(
            total == 0
                ? 'Complete a Study Mode session to discover your peak focus window.'
                : 'Your strongest focus window is ${bestBucket.label} (${_formatMinutes(bestBucket.mins)}).',
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 16),
          ...buckets.map((b) {
            final double frac = total == 0 ? 0.0 : b.mins / maxBucket;
            final bool isBest = total > 0 && b.label == bestBucket.label;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        b.icon,
                        size: 16,
                        color: isBest ? primary : palette.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${b.label} (${b.range})',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                isBest ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        _formatMinutes(b.mins),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isBest ? primary : palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: frac.clamp(0.0, 1.0),
                      minHeight: 7,
                      backgroundColor: _alpha(primary, 0.14),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isBest ? primary : _alpha(primary, 0.55),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ==========================================================================
  // SECTION 1: MASTERY & 1-10 TEST TRENDS
  // ==========================================================================

  Widget _buildTestRatingTrendCard({
    required AppPalette palette,
    required Color primary,
  }) {
    final List<AssessmentReport> chronological =
        _assessments.reports.reversed.toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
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
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '1–10 Chapter Mastery Trend',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Tracks every Post-Study Test rating over time',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () async {
                  await PostStudyTestScreen.launch(
                    context,
                    triggeredFromStudyEnd: false,
                  );
                  _refreshExternalData();
                },
                icon: const Icon(Icons.quiz_rounded, size: 17),
                label: const Text('Take Test'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (chronological.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Icon(Icons.show_chart_rounded, size: 38, color: primary),
                  const SizedBox(height: 8),
                  const Text(
                    'No Chapter Tests Yet',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Finish a Study Mode session or tap "Take Test" to see your 1–10 mastery curve here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
                  ),
                ],
              ),
            )
          else ...[
            SizedBox(
              height: 170,
              width: double.infinity,
              child: CustomPaint(
                painter: _RatingTrendLinePainter(
                  ratings: chronological
                      .map((r) => r.ratingOutOf10)
                      .toList(),
                  lineColor: primary,
                  gridColor: palette.border,
                  labelColor: palette.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Recent Chapter Ratings',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () => PostStudyTestScreen.openHistory(context),
                  child: const Text('View All'),
                ),
              ],
            ),
            ..._assessments.reports.take(4).map((r) {
              final Color c = r.ratingOutOf10 >= 8.0
                  ? AppStatusColors.success
                  : (r.ratingOutOf10 >= 6.0
                      ? primary
                      : AppStatusColors.danger);
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _alpha(c, 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    r.ratingOutOf10.toStringAsFixed(1),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: c,
                    ),
                  ),
                ),
                title: Text(
                  r.chapter,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${r.subject} • ${r.correctCount}/${r.totalQuestions} (${r.accuracyPercent.round()}%)',
                  style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                ),
                trailing: TextButton(
                  onPressed: () async {
                    await PostStudyTestScreen.launch(
                      context,
                      initialSubject: r.subject,
                      initialTopic: r.chapter,
                      triggeredFromStudyEnd: false,
                    );
                    _refreshExternalData();
                  },
                  child: const Text('Retest'),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildSkillAccuracyCard({
    required AppPalette palette,
    required Color primary,
  }) {
    final Map<String, ({int ok, int total})> skillStats = {};
    for (final AssessmentReport rep in _assessments.reports) {
      for (final QuestionAttempt att in rep.attempts) {
        final String sk = att.question.skillType;
        final prev = skillStats[sk] ?? (ok: 0, total: 0);
        skillStats[sk] = (
          ok: prev.ok + (att.isCorrect ? 1 : 0),
          total: prev.total + 1,
        );
      }
    }

    final List<MapEntry<String, ({int ok, int total})>> sorted =
        skillStats.entries.toList()
          ..sort((a, b) {
            final double accA = a.value.ok / max(1, a.value.total);
            final double accB = b.value.ok / max(1, b.value.total);
            return accA.compareTo(accB); // Weakest skill first!
          });

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Skill Accuracy Breakdown',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(
            'Ranked weakest-first across all chapter tests',
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 16),
          if (sorted.isEmpty)
            Text(
              'Complete your first Post-Study Test to see your accuracy across Conceptual, Recall, Application, and Problem Solving questions.',
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            )
          else
            ...sorted.map((entry) {
              final double acc = entry.value.ok / max(1, entry.value.total);
              final int pct = (acc * 100).round();
              final Color barCol = pct >= 80
                  ? AppStatusColors.success
                  : (pct >= 60
                      ? AppStatusColors.warning
                      : AppStatusColors.danger);
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.key,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${entry.value.ok}/${entry.value.total} ($pct%)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: barCol,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: acc.clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: _alpha(barCol, 0.16),
                        valueColor: AlwaysStoppedAnimation<Color>(barCol),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildSubjectMasteryMatrixCard({
    required AppPalette palette,
    required Color primary,
    required SyllabusController syl,
  }) {
    // Average test rating per subject
    final Map<String, List<double>> ratingsBySubject = {};
    for (final AssessmentReport r in _assessments.reports) {
      ratingsBySubject
          .putIfAbsent(r.subject.trim().toLowerCase(), () => [])
          .add(r.ratingOutOf10);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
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
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Subject Mastery & Balance',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Syllabus progress paired with real 1–10 test scores',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: widget.onOpenSyllabus,
                child: const Text('Syllabus'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (syl.subjects.isEmpty)
            Text(
              'Add subjects in the Syllabus tab to track balance and exam weightage.',
              style: TextStyle(color: palette.textSecondary),
            )
          else
            ...syl.subjects.map((sub) {
              final int pct = (sub.progress * 100).round();
              final List<double>? scores =
                  ratingsBySubject[sub.name.trim().toLowerCase()];
              final String testBadge = (scores == null || scores.isEmpty)
                  ? 'No test yet'
                  : 'Avg ${(scores.reduce((a, b) => a + b) / scores.length).toStringAsFixed(1)}/10';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(sub.icon, color: sub.color, size: 19),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            sub.name,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        _AnalyticsPill(label: testBadge, color: sub.color),
                        const SizedBox(width: 6),
                        Text(
                          '$pct%',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: sub.color,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: sub.progress.clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: _alpha(sub.color, 0.16),
                        valueColor: AlwaysStoppedAnimation<Color>(sub.color),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${sub.completedTopics}/${sub.totalTopics} done • ${_formatMinutes(sub.remainingMinutes)} left • ${sub.examWeightPercent}% exam weight • ${sub.weakTopicsCount} weak',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildDistractionAuditCard({
    required AppPalette palette,
    required Color primary,
  }) {
    final int totalSessions = _focusHistory.length;
    final int completed = _focusHistory.where((s) => s.completed).length;
    final int completionPct =
        totalSessions == 0 ? 100 : ((completed / totalSessions) * 100).round();
    final int totalBlocked =
        _focusHistory.fold<int>(0, (sum, s) => sum + s.blockedCount);

    final Map<String, int> appCounts = {};
    for (final StudySessionRecord s in _focusHistory) {
      s.blockedApps.forEach((app, cnt) {
        appCounts[app] = (appCounts[app] ?? 0) + cnt;
      });
    }
    final List<MapEntry<String, int>> topApps = appCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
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
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Focus Guard Distraction Audit',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Real apps blocked during Study Mode',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: widget.onOpenStudyMode,
                child: const Text('Study'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _AnalyticsPill(
                label: 'Completion: $completionPct%',
                color: AppStatusColors.success,
              ),
              _AnalyticsPill(
                label: 'Blocked: $totalBlocked attempts',
                color: AppStatusColors.warning,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (topApps.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                totalSessions == 0
                    ? 'Start a Study Mode session to track focus efficiency and blocked distractions.'
                    : 'Zero blocked distraction attempts logged so far—outstanding focus discipline!',
                style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
              ),
            )
          else
            ...topApps.take(5).map((e) {
              final double ratio = e.value / max(1, topApps.first.value);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            e.key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '${e.value}x blocked',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppStatusColors.warning,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: ratio.clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: _alpha(AppStatusColors.warning, 0.16),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppStatusColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  // ==========================================================================
  // SECTION 2: SPACED-REPETITION REVISION STUDIO
  // ==========================================================================

  Widget _buildRevisionStudioCard({
    required AppPalette palette,
    required Color primary,
    required List<_RevisionQueueItem> queue,
    required int dueCount,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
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
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _alpha(primary, 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.auto_fix_high_rounded, color: primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Smart Spaced-Repetition Revision Queue',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Combines weak/hard Syllabus topics + chapters rated below 8.0/10 • Intervals: 1d → 3d → 7d → 14d',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              _AnalyticsPill(
                label: '$dueCount Due Now',
                color: dueCount > 0
                    ? AppStatusColors.danger
                    : AppStatusColors.success,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (queue.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.verified_rounded,
                    size: 42,
                    color: AppStatusColors.success,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'All Caught Up!',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Flag any weak topics in Syllabus or take a Post-Study Test to automatically populate your spaced-repetition queue.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.textSecondary),
                  ),
                ],
              ),
            )
          else
            ...queue.map((item) {
              final String statusText = item.isDueNow
                  ? (item.revisionStep == 0
                      ? 'Due Now (0 revisions)'
                      : 'Revision #${item.revisionStep + 1} Due Now')
                  : 'Revised ${item.revisionStep}x • Next: ${_formatShortDate(item.nextDueDate!)}';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: item.isDueNow
                        ? _alpha(item.badgeColor, 0.45)
                        : palette.border,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _AnalyticsPill(
                          label: item.subject,
                          color: kSubjectColors[item.colorIndex
                              .clamp(0, kSubjectColors.length - 1)],
                        ),
                        _AnalyticsPill(
                          label: item.reasonBadge,
                          color: item.badgeColor,
                        ),
                        _AnalyticsPill(
                          label: statusText,
                          color: item.isDueNow
                              ? AppStatusColors.danger
                              : AppStatusColors.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.chapter,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: () =>
                              _markItemRevised(item.id, item.chapter),
                          icon: const Icon(Icons.check_rounded, size: 17),
                          label: const Text('Mark Revised'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _scheduleRevisionIntoPlanner(item),
                          icon: const Icon(Icons.event_available_rounded,
                              size: 17),
                          label: const Text('Add to Today'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await PostStudyTestScreen.launch(
                              context,
                              initialSubject: item.subject,
                              initialTopic: item.chapter,
                              triggeredFromStudyEnd: false,
                            );
                            _refreshExternalData();
                          },
                          icon: const Icon(Icons.quiz_outlined, size: 17),
                          label: const Text('Test Now'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ============================================================================
// CUSTOM PAINTERS & COMPACT UI HELPERS
// ============================================================================

class _CircularScorePainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  const _CircularScorePainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    this.strokeWidth = 10,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (min(size.width, size.height) / 2) - strokeWidth / 2;

    final Paint track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final Paint arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, track);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress.clamp(0.0, 1.0),
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant _CircularScorePainter old) =>
      old.progress != progress || old.color != color;
}

class _RatingTrendLinePainter extends CustomPainter {
  final List<double> ratings;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;

  const _RatingTrendLinePainter({
    required this.ratings,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double leftPad = 32;
    const double rightPad = 14;
    const double topPad = 14;
    const double bottomPad = 22;

    final double chartW = size.width - leftPad - rightPad;
    final double chartH = size.height - topPad - bottomPad;
    if (chartW <= 0 || chartH <= 0 || ratings.isEmpty) return;

    final Paint gridPaint = Paint()
      ..color = _alpha(gridColor, 0.7)
      ..strokeWidth = 1;

    // Draw horizontal guide lines at 2, 5, 8, 10
    for (final double val in [2.0, 5.0, 8.0, 10.0]) {
      final double y = topPad + chartH * (1.0 - (val / 10.0));
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(size.width - rightPad, y),
        gridPaint,
      );
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: val.toInt().toString(),
          style: TextStyle(fontSize: 10, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(4, y - tp.height / 2));
    }

    final List<Offset> points = [];
    for (int i = 0; i < ratings.length; i++) {
      final double x = ratings.length == 1
          ? leftPad + chartW / 2
          : leftPad + (chartW * (i / (ratings.length - 1)));
      final double y =
          topPad + chartH * (1.0 - (ratings[i].clamp(1.0, 10.0) / 10.0));
      points.add(Offset(x, y));
    }

    // Soft shaded area under line
    if (points.length >= 2) {
      final Path fillPath = Path()..moveTo(points.first.dx, topPad + chartH);
      for (final Offset p in points) {
        fillPath.lineTo(p.dx, p.dy);
      }
      fillPath
        ..lineTo(points.last.dx, topPad + chartH)
        ..close();

      final Paint fillPaint = Paint()
        ..shader = LinearGradient(
          colors: [_alpha(lineColor, 0.28), _alpha(lineColor, 0.02)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH));
      canvas.drawPath(fillPath, fillPaint);

      final Path linePath = Path()..moveTo(points.first.dx, points.first.dy);
      for (int i = 1; i < points.length; i++) {
        linePath.lineTo(points[i].dx, points[i].dy);
      }
      final Paint strokePaint = Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(linePath, strokePaint);
    }

    // Draw data dots + labels
    final Paint dotFill = Paint()..color = lineColor;
    final Paint dotBorder = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (int i = 0; i < points.length; i++) {
      final Offset p = points[i];
      canvas.drawCircle(p, 5, dotFill);
      canvas.drawCircle(p, 5, dotBorder);

      if (points.length <= 10 || i == 0 || i == points.length - 1) {
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: ratings[i].toStringAsFixed(1),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: lineColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(p.dx - tp.width / 2, p.dy - 17));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RatingTrendLinePainter old) =>
      old.ratings != ratings || old.lineColor != lineColor;
}

class _KpiBox extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final AppPalette palette;

  const _KpiBox({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _alpha(color, 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _AnalyticsPill extends StatelessWidget {
  final String label;
  final Color color;

  const _AnalyticsPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _alpha(color, 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
