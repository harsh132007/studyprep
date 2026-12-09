import 'dart:math';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/planner_models.dart';
import '../models/syllabus_models.dart';
import '../services/focus_guard_service.dart';
import '../theme/app_theme.dart';
import '../widgets/study_animations.dart';

class _DailyAnalyticsPoint {
  final DateTime date;
  final String dayLabel;
  final int actualMinutes;
  final int sessionsCount;

  const _DailyAnalyticsPoint({
    required this.date,
    required this.dayLabel,
    required this.actualMinutes,
    required this.sessionsCount,
  });
}

class DashboardScreen extends StatefulWidget {
  final AppSettingsController settings;
  final SyllabusController syllabus;
  final PlannerController planner;
  final VoidCallback onStartStudyMode;
  final void Function(StudyFocusTarget target)? onStartStudyWithTarget;
  final VoidCallback onOpenPlanner;
  final VoidCallback onOpenSyllabus;
  final VoidCallback onOpenAnalytics;
  final VoidCallback onOpenCustomize;

  const DashboardScreen({
    super.key,
    required this.settings,
    required this.syllabus,
    required this.planner,
    required this.onStartStudyMode,
    this.onStartStudyWithTarget,
    required this.onOpenPlanner,
    required this.onOpenSyllabus,
    required this.onOpenAnalytics,
    required this.onOpenCustomize,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final FocusSessionController _focusStore = FocusSessionController.instance;
  final CelebrationController _celebration = CelebrationController();
  int _selectedChartDayIndex = 6;

  static const List<String> _weekdayShorts = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];

  @override
  void initState() {
    super.initState();
    _focusStore.ensureLoaded();
  }

  @override
  void dispose() {
    _celebration.dispose();
    super.dispose();
  }

  Map<String, ({int minutes, int sessions})> _buildRealDailyTotals(
    PlannerController pl,
    List<StudySessionRecord> focusHistory,
  ) {
    final Map<String, int> plannerMins = {};
    final Map<String, int> plannerCount = {};
    for (final PlannedTask t in pl.tasks) {
      if (!t.isCompleted) continue;
      plannerMins[t.dateKey] = (plannerMins[t.dateKey] ?? 0) + t.durationMinutes;
      plannerCount[t.dateKey] = (plannerCount[t.dateKey] ?? 0) + 1;
    }

    final Map<String, int> focusMins = {};
    final Map<String, int> focusCount = {};
    for (final StudySessionRecord s in focusHistory) {
      if (s.actualMinutes <= 0) continue;
      final int ts = s.endedAtMillis > 0 ? s.endedAtMillis : s.startedAtMillis;
      if (ts <= 0) continue;
      final String key = dateToKey(DateTime.fromMillisecondsSinceEpoch(ts));
      focusMins[key] = (focusMins[key] ?? 0) + s.actualMinutes;
      focusCount[key] = (focusCount[key] ?? 0) + 1;
    }

    final Set<String> allKeys = {...plannerMins.keys, ...focusMins.keys};
    final Map<String, ({int minutes, int sessions})> combined = {};
    for (final String key in allKeys) {
      final int pM = plannerMins[key] ?? 0;
      final int fM = focusMins[key] ?? 0;
      final int totalM = max(pM, fM) +
          (pM > 0 && fM > 0 ? (min(pM, fM) * 0.35).round() : 0);
      final int totalS = (plannerCount[key] ?? 0) + (focusCount[key] ?? 0);
      combined[key] = (minutes: totalM, sessions: totalS);
    }
    return combined;
  }

  List<_DailyAnalyticsPoint> _buildWeeklyData(
    PlannerController pl,
    Map<String, ({int minutes, int sessions})> dailyTotals,
  ) {
    final DateTime today = pl.todayDate;
    final List<_DailyAnalyticsPoint> points = [];
    for (int i = 6; i >= 0; i--) {
      final DateTime d = today.subtract(Duration(days: i));
      final String key = dateToKey(d);
      final entry = dailyTotals[key];
      points.add(
        _DailyAnalyticsPoint(
          date: d,
          dayLabel: i == 0 ? 'Today' : _weekdayShorts[d.weekday - 1],
          actualMinutes: entry?.minutes ?? 0,
          sessionsCount: entry?.sessions ?? 0,
        ),
      );
    }
    return points;
  }

  ({int currentStreak, int bestStreak, int totalMinutes}) _computeRealSummary(
    PlannerController pl,
    Map<String, ({int minutes, int sessions})> dailyTotals,
  ) {
    int totalMins = 0;
    dailyTotals.forEach((_, v) => totalMins += v.minutes);

    if (dailyTotals.isEmpty) {
      return (currentStreak: 0, bestStreak: 0, totalMinutes: 0);
    }

    final DateTime today = pl.todayDate;
    int best = 0;
    int running = 0;
    for (int i = 364; i >= 0; i--) {
      final String key = dateToKey(today.subtract(Duration(days: i)));
      if ((dailyTotals[key]?.minutes ?? 0) > 0) {
        running++;
        if (running > best) best = running;
      } else {
        running = 0;
      }
    }

    int current = 0;
    for (int i = 0; i < 365; i++) {
      final String key = dateToKey(today.subtract(Duration(days: i)));
      if ((dailyTotals[key]?.minutes ?? 0) > 0) {
        current++;
      } else {
        if (i == 0) continue;
        break;
      }
    }

    return (
      currentStreak: current,
      bestStreak: best,
      totalMinutes: totalMins,
    );
  }

  String _formatMinutes(int totalMinutes) {
    final int hours = totalMinutes ~/ 60;
    final int mins = totalMinutes % 60;
    if (hours == 0) return '${mins}m';
    if (mins == 0) return '${hours}h';
    return '${hours}h ${mins}m';
  }

  String _getTimeGreeting() {
    final int hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _launchTaskInStudyMode(PlannedTask task) {
    final target = StudyFocusTarget(
      subject: task.subjectName,
      chapter: task.chapterTitle,
      topic: task.title,
      durationMinutes: task.durationMinutes,
      plannerTaskId: task.id,
      subjectId: task.subjectId,
      chapterId: task.chapterId,
      topicId: task.topicId,
    );
    if (widget.onStartStudyWithTarget != null) {
      widget.onStartStudyWithTarget!(target);
    } else {
      widget.onStartStudyMode();
    }
  }

  @override
  Widget build(BuildContext context) {
    return CelebrationOverlay(
      controller: _celebration,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          widget.syllabus,
          widget.planner,
          _focusStore,
        ]),
        builder: (context, _) {
          final AppSettingsController s = widget.settings;
          final SyllabusController syl = widget.syllabus;
          final PlannerController pl = widget.planner;
          final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
          final Color primary = s.accentColor;
          final Color secondary = s.secondaryColor;

          final dailyTotals = _buildRealDailyTotals(pl, _focusStore.history);
          final summary = _computeRealSummary(pl, dailyTotals);
          final int studiedTodayMinutes =
              dailyTotals[pl.todayKey]?.minutes ?? 0;

          final int targetMinutes = s.dailyTargetMinutes;
          final double dailyGoalProgress = targetMinutes == 0
              ? 0
              : (studiedTodayMinutes / targetMinutes).clamp(0.0, 1.0);
          final int remainingTodayMinutes =
              (targetMinutes - studiedTodayMinutes).clamp(0, targetMinutes);

          final double sectionGap = s.isCompactDensity ? 14 : 20;
          final double cardPad = s.isCompactDensity ? 16 : 20;

          return LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 820;
              final double horizontalPadding = isWide ? 28 : 16;

              return RefreshIndicator(
                onRefresh: () => _focusStore.ensureLoaded(forceReload: true),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: s.isCompactDensity ? 14 : 20,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1160),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (s.showHeroCountdown) ...[
                            StaggeredEntrance(
                              delayMs: 0,
                              child: _WelcomeHeroCard(
                                greeting: _getTimeGreeting(),
                                studentName: s.studentName,
                                studentClass: s.studentClass,
                                studentAmbition: s.studentAmbition,
                                buddyEmoji: s.currentBuddy.emoji,
                                examName: s.examName,
                                daysUntilExam: s.daysUntilExam,
                                hasSecondaryExam: s.hasSecondaryExam,
                                secondaryExamName: s.secondaryExamName,
                                daysUntilSecondaryExam:
                                    s.daysUntilSecondaryExam,
                                totalTodayCount: pl.todayTasks.length,
                                pendingCount: pl.pendingTodayCount,
                                isWide: isWide,
                                primary: primary,
                                secondary: secondary,
                                onStartStudyMode: widget.onStartStudyMode,
                                onOpenCustomize: widget.onOpenCustomize,
                              ),
                            ),
                            SizedBox(height: sectionGap),
                          ],
                          StaggeredEntrance(
                            delayMs: 80,
                            child: _buildStatsGrid(
                              isWide: isWide,
                              palette: palette,
                              primary: primary,
                              secondary: secondary,
                              studiedTodayMinutes: studiedTodayMinutes,
                              targetMinutes: targetMinutes,
                              currentStreak: summary.currentStreak,
                              bestStreak: summary.bestStreak,
                              totalStudiedMinutes: summary.totalMinutes,
                              syl: syl,
                            ),
                          ),
                          SizedBox(height: sectionGap),
                          if (s.showInsightsBanner) ...[
                            StaggeredEntrance(
                              delayMs: 140,
                              child: _buildSmartInsightBanner(
                                palette: palette,
                                primary: primary,
                                remainingTodayMinutes: remainingTodayMinutes,
                                syl: syl,
                                pl: pl,
                                s: s,
                                cardPad: cardPad,
                              ),
                            ),
                            SizedBox(height: sectionGap),
                          ],
                          if (s.showWeeklyChart) ...[
                            StaggeredEntrance(
                              delayMs: 200,
                              child: _buildWeeklyAnalyticsCard(
                                palette: palette,
                                primary: primary,
                                targetMinutes: targetMinutes,
                                pl: pl,
                                dailyTotals: dailyTotals,
                                cardPad: cardPad,
                              ),
                            ),
                            SizedBox(height: sectionGap),
                          ],
                          StaggeredEntrance(
                            delayMs: 260,
                            child: isWide
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 6,
                                        child: _buildTodayScheduleCard(
                                          palette: palette,
                                          pl: pl,
                                          syl: syl,
                                          cardPad: cardPad,
                                        ),
                                      ),
                                      SizedBox(width: sectionGap),
                                      Expanded(
                                        flex: 4,
                                        child: Column(
                                          children: [
                                            _buildDailyTargetCard(
                                              palette: palette,
                                              primary: primary,
                                              targetMinutes: targetMinutes,
                                              dailyGoalProgress:
                                                  dailyGoalProgress,
                                              remainingTodayMinutes:
                                                  remainingTodayMinutes,
                                              pl: pl,
                                              cardPad: cardPad,
                                            ),
                                            if (s.showSubjectBreakdown) ...[
                                              SizedBox(height: sectionGap),
                                              _buildSubjectSnapshotCard(
                                                palette: palette,
                                                syl: syl,
                                                cardPad: cardPad,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      _buildDailyTargetCard(
                                        palette: palette,
                                        primary: primary,
                                        targetMinutes: targetMinutes,
                                        dailyGoalProgress: dailyGoalProgress,
                                        remainingTodayMinutes:
                                            remainingTodayMinutes,
                                        pl: pl,
                                        cardPad: cardPad,
                                      ),
                                      SizedBox(height: sectionGap),
                                      _buildTodayScheduleCard(
                                        palette: palette,
                                        pl: pl,
                                        syl: syl,
                                        cardPad: cardPad,
                                      ),
                                      if (s.showSubjectBreakdown) ...[
                                        SizedBox(height: sectionGap),
                                        _buildSubjectSnapshotCard(
                                          palette: palette,
                                          syl: syl,
                                          cardPad: cardPad,
                                        ),
                                      ],
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildStatsGrid({
    required bool isWide,
    required AppPalette palette,
    required Color primary,
    required Color secondary,
    required int studiedTodayMinutes,
    required int targetMinutes,
    required int currentStreak,
    required int bestStreak,
    required int totalStudiedMinutes,
    required SyllabusController syl,
  }) {
    final List<Widget> cards = [
      _MetricCard(
        title: 'Daily Target',
        value: _formatMinutes(studiedTodayMinutes),
        subtitle: 'of ${_formatMinutes(targetMinutes)} goal',
        icon: Icons.track_changes_rounded,
        accentColor: primary,
        palette: palette,
      ),
      _MetricCard(
        title: 'Syllabus Done',
        value: '${(syl.overallProgress * 100).round()}%',
        subtitle:
            '${syl.completedTopics} of ${syl.totalTopics} ${syl.labels.topicLabel.toLowerCase()}s',
        icon: Icons.pie_chart_rounded,
        accentColor: secondary,
        palette: palette,
      ),
      _MetricCard(
        title: 'Study Streak',
        value: '$currentStreak ${currentStreak == 1 ? 'Day' : 'Days'}',
        subtitle: 'Best: $bestStreak ${bestStreak == 1 ? 'day' : 'days'}',
        icon: Icons.local_fire_department_rounded,
        accentColor: AppStatusColors.warning,
        palette: palette,
      ),
      _MetricCard(
        title: 'Total Studied',
        value: _formatMinutes(totalStudiedMinutes),
        subtitle: '${_formatMinutes(syl.remainingMinutes)} syllabus left',
        icon: Icons.schedule_rounded,
        accentColor: AppStatusColors.success,
        palette: palette,
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          Expanded(child: cards[0]),
          const SizedBox(width: 14),
          Expanded(child: cards[1]),
          const SizedBox(width: 14),
          Expanded(child: cards[2]),
          const SizedBox(width: 14),
          Expanded(child: cards[3]),
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 12),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 12),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }

  Widget _buildSmartInsightBanner({
    required AppPalette palette,
    required Color primary,
    required int remainingTodayMinutes,
    required SyllabusController syl,
    required PlannerController pl,
    required AppSettingsController s,
    required double cardPad,
  }) {
    final PlanFeasibilityReport feasibility = pl.computeFeasibility(
      examDate: s.examDate,
      syllabus: syl,
    );
    final SubjectItem? weakest = syl.lowestProgressSubject;
    final int overdueCount = pl.overdueTasks.length;

    String insightMessage;
    if (overdueCount > 0) {
      insightMessage =
          'You have $overdueCount unfinished session(s) from earlier. Open Planner to Smart Reschedule them in 1 tap!';
    } else if (weakest == null) {
      insightMessage =
          'Fresh start! Add your subjects in the Syllabus tab or start a Study Mode session to begin tracking your real progress.';
    } else {
      final int weakestPct = (weakest.progress * 100).round();
      insightMessage =
          'Plan Pace: ${feasibility.statusLabel} (need ${_formatMinutes(feasibility.requiredMinutesPerStudyDay)}/day). ${weakest.name} is at $weakestPct%—${remainingTodayMinutes == 0 ? 'great work hitting today\'s target!' : 'complete ${_formatMinutes(remainingTodayMinutes)} more today to stay ahead.'}';
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(cardPad),
      decoration: BoxDecoration(
        color: primary.withAlpha(18),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: primary.withAlpha(70)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: primary.withAlpha(32),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.auto_graph_rounded, color: primary, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Smart Study Insight',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  insightMessage,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyAnalyticsCard({
    required AppPalette palette,
    required Color primary,
    required int targetMinutes,
    required PlannerController pl,
    required Map<String, ({int minutes, int sessions})> dailyTotals,
    required double cardPad,
  }) {
    final List<_DailyAnalyticsPoint> data = _buildWeeklyData(pl, dailyTotals);
    final int totalWeekMins =
        data.fold(0, (sum, d) => sum + d.actualMinutes);
    final int avgDayMins = (totalWeekMins / data.length).round();
    final int targetHitDays = data
        .where((d) => d.actualMinutes >= targetMinutes && targetMinutes > 0)
        .length;

    int maxChartMinutes = targetMinutes;
    for (final _DailyAnalyticsPoint d in data) {
      if (d.actualMinutes > maxChartMinutes) {
        maxChartMinutes = d.actualMinutes;
      }
    }
    if (maxChartMinutes < 60) maxChartMinutes = 60;

    final _DailyAnalyticsPoint selected =
        data[_selectedChartDayIndex.clamp(0, data.length - 1)];
    final int selectedHitPct = targetMinutes == 0
        ? 0
        : ((selected.actualMinutes / targetMinutes) * 100).round();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(cardPad),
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
                      '7-Day Focus Analytics',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Updates live after every Study Mode & Planner session',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: widget.onOpenAnalytics,
                icon: const Icon(Icons.bar_chart_rounded, size: 18),
                label: const Text('Full Analytics'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _StatusPill(
                label: 'Week Total: ${_formatMinutes(totalWeekMins)}',
                color: primary,
              ),
              _StatusPill(
                label: 'Daily Avg: ${_formatMinutes(avgDayMins)}',
                color: AppStatusColors.info,
              ),
              _StatusPill(
                label: 'Target Hit: $targetHitDays/7 days',
                color: AppStatusColors.success,
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 165,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(data.length, (i) {
                final _DailyAnalyticsPoint item = data[i];
                final bool isSelected = i == _selectedChartDayIndex;
                final bool metGoal =
                    targetMinutes > 0 && item.actualMinutes >= targetMinutes;
                final double barHeight = item.actualMinutes == 0
                    ? 6.0
                    : (115.0 * (item.actualMinutes / maxChartMinutes))
                        .clamp(10.0, 115.0);
                final Color barColor = item.actualMinutes == 0
                    ? palette.border
                    : (metGoal
                        ? AppStatusColors.success
                        : (isSelected ? primary : primary.withAlpha(135)));

                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedChartDayIndex = i;
                      });
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          _formatMinutes(item.actualMinutes),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w500,
                            color: isSelected
                                ? palette.textPrimary
                                : palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOutCubic,
                              width: isSelected ? 34 : 26,
                              height: barHeight,
                              decoration: BoxDecoration(
                                color: barColor,
                                borderRadius: BorderRadius.circular(10),
                                border: isSelected
                                    ? Border.all(
                                        color: primary,
                                        width: 1.5,
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.dayLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w500,
                            color: isSelected
                                ? primary
                                : palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.insights_rounded, size: 18, color: primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${selected.dayLabel}: ${_formatMinutes(selected.actualMinutes)} studied across ${selected.sessionsCount} session(s) ($selectedHitPct% of ${_formatMinutes(targetMinutes)} target)',
                    style: const TextStyle(
                      fontSize: 13,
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

  Widget _buildDailyTargetCard({
    required AppPalette palette,
    required Color primary,
    required int targetMinutes,
    required double dailyGoalProgress,
    required int remainingTodayMinutes,
    required PlannerController pl,
    required double cardPad,
  }) {
    final int percent = (dailyGoalProgress * 100).round();

    return Container(
      padding: EdgeInsets.all(cardPad),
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
                child: Text(
                  'Daily Focus Progress',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: primary.withAlpha(24),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '$percent%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: dailyGoalProgress),
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutCubic,
            builder: (_, val, __) => LinearProgressIndicator(
              value: val,
              minHeight: 10,
              borderRadius: BorderRadius.circular(99),
              backgroundColor: primary.withAlpha(28),
              valueColor: AlwaysStoppedAnimation<Color>(primary),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            remainingTodayMinutes == 0 && targetMinutes > 0
                ? 'Amazing work! You hit your daily study target!'
                : '${_formatMinutes(remainingTodayMinutes)} left to reach your ${_formatMinutes(targetMinutes)} daily target.',
            style: TextStyle(
              fontSize: 13,
              color: palette.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatusPill(
                label: '${pl.completedTodayCount} Completed',
                color: AppStatusColors.success,
              ),
              _StatusPill(
                label: '${pl.pendingTodayCount} Pending',
                color: AppStatusColors.warning,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTodayScheduleCard({
    required AppPalette palette,
    required PlannerController pl,
    required SyllabusController syl,
    required double cardPad,
  }) {
    final List<PlannedTask> todayList = pl.todayTasks;

    return Container(
      padding: EdgeInsets.all(cardPad),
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
                      'Today\'s Study Schedule',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tap a session to celebrate completion • Tap ▶ for Study Mode',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: widget.onOpenPlanner,
                icon: const Icon(Icons.calendar_month_rounded, size: 18),
                label: const Text('Planner'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (todayList.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text(
                    'No sessions scheduled for today yet.',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: widget.onOpenPlanner,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('Open Smart Planner'),
                  ),
                ],
              ),
            )
          else
            ...List.generate(todayList.length, (index) {
              final PlannedTask task = todayList[index];
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == todayList.length - 1 ? 0 : 12,
                ),
                child: _ScheduleTaskTile(
                  task: task,
                  palette: palette,
                  onToggle: () {
                    final bool completingNow = !task.isCompleted;
                    pl.toggleTaskCompletion(task.id, syllabus: syl);
                    if (completingNow) {
                      _celebration.burst();
                    }
                  },
                  onStartFocus: () => _launchTaskInStudyMode(task),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildSubjectSnapshotCard({
    required AppPalette palette,
    required SyllabusController syl,
    required double cardPad,
  }) {
    return Container(
      padding: EdgeInsets.all(cardPad),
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
                child: Text(
                  'Live Syllabus Snapshot',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: widget.onOpenSyllabus,
                child: const Text('Manage'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (syl.subjects.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: OutlinedButton.icon(
                  onPressed: widget.onOpenSyllabus,
                  icon: const Icon(Icons.add_rounded),
                  label: Text('Add ${syl.labels.subjectLabel}s'),
                ),
              ),
            )
          else
            ...syl.subjects.map((subject) {
              final int pct = (subject.progress * 100).round();
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(subject.icon, color: subject.color, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            subject.name,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '${subject.completedTopics}/${subject.totalTopics}  ($pct%)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: subject.progress),
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.easeOutCubic,
                      builder: (_, val, __) => LinearProgressIndicator(
                        value: val,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(99),
                        backgroundColor: subject.color.withAlpha(28),
                        valueColor:
                            AlwaysStoppedAnimation<Color>(subject.color),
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
}

class _WelcomeHeroCard extends StatelessWidget {
  final String greeting;
  final String studentName;
  final String studentClass;
  final String studentAmbition;
  final String buddyEmoji;
  final String examName;
  final int daysUntilExam;
  final bool hasSecondaryExam;
  final String secondaryExamName;
  final int daysUntilSecondaryExam;
  final int totalTodayCount;
  final int pendingCount;
  final bool isWide;
  final Color primary;
  final Color secondary;
  final VoidCallback onStartStudyMode;
  final VoidCallback onOpenCustomize;

  const _WelcomeHeroCard({
    required this.greeting,
    required this.studentName,
    required this.studentClass,
    required this.studentAmbition,
    required this.buddyEmoji,
    required this.examName,
    required this.daysUntilExam,
    required this.hasSecondaryExam,
    required this.secondaryExamName,
    required this.daysUntilSecondaryExam,
    required this.totalTodayCount,
    required this.pendingCount,
    required this.isWide,
    required this.primary,
    required this.secondary,
    required this.onStartStudyMode,
    required this.onOpenCustomize,
  });

  @override
  Widget build(BuildContext context) {
    final String subtitleText;
    if (totalTodayCount == 0) {
      subtitleText =
          'No sessions scheduled yet today. Add your syllabus, build a plan, or jump straight into Study Mode!';
    } else if (pendingCount == 0) {
      subtitleText =
          'All $totalTodayCount scheduled session(s) for today are done. Outstanding discipline!';
    } else {
      subtitleText =
          'You have $pendingCount study session(s) left today. Stay focused and build momentum.';
    }

    final Widget textContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(38),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bolt_rounded, color: Colors.white, size: 15),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      '$examName • $daysUntilExam Days Left',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (studentClass.isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(28),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  studentClass,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (hasSecondaryExam)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withAlpha(55),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.flag_rounded,
                        color: Colors.amberAccent, size: 14),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '$secondaryExamName • $daysUntilSecondaryExam Days Left',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            GentleFloat(
              distance: 4.5,
              child: Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(42),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withAlpha(80)),
                ),
                child: Text(buddyEmoji, style: const TextStyle(fontSize: 24)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$greeting, $studentName!',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  if (studentAmbition.isNotEmpty)
                    Text(
                      'Dream: $studentAmbition',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.amberAccent.withAlpha(245),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          subtitleText,
          style: TextStyle(
            color: Colors.white.withAlpha(232),
            fontSize: 14,
            height: 1.4,
          ),
        ),
      ],
    );

    final Widget actions = Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        SpringTapScale(
          child: ElevatedButton.icon(
            onPressed: onStartStudyMode,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: primary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text(
              'Start Study Mode',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        SpringTapScale(
          child: OutlinedButton.icon(
            onPressed: onOpenCustomize,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withAlpha(140)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: const Text(
              'Customize',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primary, Color.lerp(primary, Colors.black, 0.28) ?? primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: primary.withAlpha(50),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: isWide
          ? Row(
              children: [
                Expanded(child: textContent),
                const SizedBox(width: 24),
                actions,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                textContent,
                const SizedBox(height: 18),
                actions,
              ],
            ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final AppPalette palette;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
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
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accentColor.withAlpha(28),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accentColor, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: Text(
              value,
              key: ValueKey<String>(value),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleTaskTile extends StatelessWidget {
  final PlannedTask task;
  final AppPalette palette;
  final VoidCallback onToggle;
  final VoidCallback onStartFocus;

  const _ScheduleTaskTile({
    required this.task,
    required this.palette,
    required this.onToggle,
    required this.onStartFocus,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: task.isCompleted
                ? AppStatusColors.success.withAlpha(12)
                : Colors.transparent,
            border: Border.all(
              color: task.isCompleted
                  ? AppStatusColors.success.withAlpha(110)
                  : palette.border,
            ),
          ),
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Icon(
                  task.isCompleted
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  key: ValueKey<bool>(task.isCompleted),
                  color: task.isCompleted
                      ? AppStatusColors.success
                      : palette.textSecondary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: task.color.withAlpha(28),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            task.subjectName,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: task.color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${task.timeSlot} • ${task.durationMinutes} min',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      task.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        color:
                            task.isCompleted ? palette.textSecondary : null,
                      ),
                    ),
                    if (task.chapterTitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        task.chapterTitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!task.isCompleted) ...[
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Focus on this topic',
                  onPressed: onStartFocus,
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusPill({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
