import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';
import '../models/board_papers_models.dart';
import '../models/flashcard_models.dart';
import '../models/planner_models.dart';
import '../models/syllabus_models.dart';
import '../services/focus_guard_service.dart';
import '../theme/app_theme.dart';
import '../widgets/study_animations.dart';
import 'board_papers_screen.dart';
import 'flashcards_screen.dart';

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
  final FlashcardsController _flashcards = FlashcardsController.instance;
  final BoardPapersController _boardPapers = BoardPapersController.instance;
  static const MethodChannel _widgetChannel =
      MethodChannel('com.example.studyprep/focus_guard');

  final CelebrationController _celebration = CelebrationController();
  int _selectedChartDayIndex = 6;
  String _lastWidgetSyncSignature = '';

  static const List<String> _weekdayShorts = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];

  @override
  void initState() {
    super.initState();
    _focusStore.ensureLoaded();
    _flashcards.ensureLoaded();
    _boardPapers.ensureLoaded();
  }

  @override
  void dispose() {
    _celebration.dispose();
    super.dispose();
  }

  void _openFlashcardsVault() {
    FlashcardsScreen.open(
      context,
      settings: widget.settings,
      syllabus: widget.syllabus,
    );
  }

  void _openBoardPapersVault() {
    BoardPapersScreen.open(
      context,
      settings: widget.settings,
    );
  }

  void _syncHomeWidgetIfChanged({
    required String examName,
    required int daysLeft,
    required int streakDays,
    required int todayDone,
    required int todayTotal,
    required String studiedLabel,
    required String buddyEmoji,
    required int dailyPct,
  }) {
    final String sig =
        '$examName|$daysLeft|$streakDays|$todayDone|$todayTotal|$studiedLabel|$buddyEmoji|$dailyPct';
    if (sig == _lastWidgetSyncSignature) return;
    _lastWidgetSyncSignature = sig;
    _widgetChannel.invokeMethod<bool>('syncHomeWidget', {
      'examName': examName,
      'daysLeft': daysLeft,
      'streakDays': streakDays,
      'todayDone': todayDone,
      'todayTotal': todayTotal,
      'studiedLabel': studiedLabel,
      'buddyEmoji': buddyEmoji,
      'dailyPct': dailyPct,
    }).catchError((_) => false);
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

  void _syncRoadmapFromDashboard() {
    final int added = widget.planner.syncFromSyllabusRoadmap(
      syllabus: widget.syllabus,
      keepManualTasks: true,
    );
    if (!mounted) return;
    _celebration.burst();
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added > 0
              ? 'Synced $added Roadmap sessions into your Planner & Today\'s Schedule!'
              : 'Build a Day-by-Day Roadmap in Syllabus first to sync.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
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
          _flashcards,
          _boardPapers,
        ]),
        builder: (context, _) {
          final AppSettingsController s = widget.settings;
          final SyllabusController syl = widget.syllabus;
          final PlannerController pl = widget.planner;
          final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
          final Color primary = s.accentColor;
          final Color secondary = s.secondaryColor;
          final bool isDark = s.isDarkOrAmoled;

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

          _syncHomeWidgetIfChanged(
            examName: s.examName,
            daysLeft: s.daysUntilExam,
            streakDays: summary.currentStreak,
            todayDone: pl.completedTodayCount,
            todayTotal: pl.todayTasks.length,
            studiedLabel: _formatMinutes(studiedTodayMinutes),
            buddyEmoji: s.currentBuddy.emoji,
            dailyPct: (dailyGoalProgress * 100).round(),
          );

          final double sectionGap = s.isCompactDensity ? 14 : 18;
          final double cardPad = s.isCompactDensity ? 16 : 20;

          return LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 820;
              final double horizontalPadding = isWide ? 28 : 16;

              return RefreshIndicator(
                onRefresh: () async {
                  await _focusStore.ensureLoaded(forceReload: true);
                  await _flashcards.ensureLoaded(forceReload: true);
                  await _boardPapers.ensureLoaded(forceReload: true);
                },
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
                                dueFlashcardsCount: _flashcards.totalDueCards,
                                isWide: isWide,
                                primary: primary,
                                secondary: secondary,
                                onStartStudyMode: widget.onStartStudyMode,
                                onOpenFlashcards: _openFlashcardsVault,
                                onOpenCustomize: widget.onOpenCustomize,
                              ),
                            ),
                            SizedBox(height: sectionGap),
                          ],
                          StaggeredEntrance(
                            delayMs: 80,
                            child: _buildStatsGrid(
                              isWide: isWide,
                              isDark: isDark,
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
                          // STUDY VAULTS DOCK (3D FLASHCARDS + BOARD 10-YR PYQs)
                          StaggeredEntrance(
                            delayMs: 120,
                            child: _buildStudyVaultsDock(
                              isWide: isWide,
                              palette: palette,
                              primary: primary,
                              isDark: isDark,
                              cardPad: cardPad,
                            ),
                          ),
                          SizedBox(height: sectionGap),
                          if (s.showInsightsBanner) ...[
                            StaggeredEntrance(
                              delayMs: 160,
                              child: _buildSmartInsightBanner(
                                palette: palette,
                                primary: primary,
                                secondary: secondary,
                                isDark: isDark,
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
                              delayMs: 210,
                              child: _buildWeeklyAnalyticsCard(
                                palette: palette,
                                primary: primary,
                                secondary: secondary,
                                isDark: isDark,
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
                                          primary: primary,
                                          isDark: isDark,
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
                                              secondary: secondary,
                                              isDark: isDark,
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
                                                isDark: isDark,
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
                                        secondary: secondary,
                                        isDark: isDark,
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
                                        primary: primary,
                                        isDark: isDark,
                                        pl: pl,
                                        syl: syl,
                                        cardPad: cardPad,
                                      ),
                                      if (s.showSubjectBreakdown) ...[
                                        SizedBox(height: sectionGap),
                                        _buildSubjectSnapshotCard(
                                          palette: palette,
                                          isDark: isDark,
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

  Widget _buildStudyVaultsDock({
    required bool isWide,
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required double cardPad,
  }) {
    final Widget flashcardsCard = _buildFlashcardsVaultBanner(
      palette: palette,
      primary: primary,
      isDark: isDark,
      cardPad: cardPad,
    );
    final Widget boardPapersCard = _buildBoardPapersBanner(
      palette: palette,
      primary: primary,
      isDark: isDark,
      cardPad: cardPad,
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: boardPapersCard),
          const SizedBox(width: 14),
          Expanded(child: flashcardsCard),
        ],
      );
    }

    return Column(
      children: [
        boardPapersCard,
        const SizedBox(height: 12),
        flashcardsCard,
      ],
    );
  }

  Widget _buildBoardPapersBanner({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required double cardPad,
  }) {
    final int solved = _boardPapers.totalSolvedPapersCount;
    final int avgPct = _boardPapers.overallAveragePercentage.round();

    return TiltPressCard(
      onTap: _openBoardPapersVault,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(cardPad),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [
                    AppStatusColors.warning.withAlpha(56),
                    primary.withAlpha(38),
                    palette.surface,
                  ]
                : [
                    Colors.white.withAlpha(244),
                    AppStatusColors.warning.withAlpha(26),
                    primary.withAlpha(18),
                  ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppStatusColors.warning.withAlpha(isDark ? 115 : 85),
            width: 1.25,
          ),
          boxShadow: [
            BoxShadow(
              color: AppStatusColors.warning.withAlpha(isDark ? 30 : 22),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppStatusColors.warning, AppStatusColors.danger],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: AppStatusColors.warning.withAlpha(80),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.history_edu_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Flexible(
                        child: Text(
                          'Board PYQs & Samples',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppStatusColors.warning.withAlpha(32),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          solved > 0 ? '$solved Solved' : '10 YRS',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppStatusColors.warning,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    solved == 0
                        ? '${_boardPapers.selectedBoard} ${_boardPapers.selectedClass} • Past 10-Yr PYQs, Sample Sets & 3h Exam Timer.'
                        : '$solved paper(s) solved${avgPct > 0 ? ' • Avg $avgPct%' : ''} • Tap for 2016–2025 PYQs & 3h Timer.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: palette.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppStatusColors.warning, AppStatusColors.danger],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Open',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 15,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFlashcardsVaultBanner({
    required AppPalette palette,
    required Color primary,
    required bool isDark,
    required double cardPad,
  }) {
    final int decks = _flashcards.decks.length;
    final int cards = _flashcards.totalCards;
    final int due = _flashcards.totalDueCards;
    final int pct = (_flashcards.overallMastery * 100).round();

    return TiltPressCard(
      onTap: _openFlashcardsVault,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(cardPad),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [
                    AppStatusColors.violet.withAlpha(64),
                    AppStatusColors.pink.withAlpha(40),
                    palette.surface,
                  ]
                : [
                    Colors.white.withAlpha(244),
                    AppStatusColors.violet.withAlpha(26),
                    AppStatusColors.pink.withAlpha(22),
                  ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppStatusColors.violet.withAlpha(isDark ? 115 : 85),
            width: 1.25,
          ),
          boxShadow: [
            BoxShadow(
              color: AppStatusColors.violet.withAlpha(isDark ? 34 : 24),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [primary, AppStatusColors.pink],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: AppStatusColors.pink.withAlpha(80),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.threed_rotation_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Flexible(
                        child: Text(
                          '3D Flashcards Vault',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: (due > 0
                                  ? AppStatusColors.warning
                                  : AppStatusColors.violet)
                              .withAlpha(32),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          due > 0 ? '$due Due' : 'NEW 3D',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: due > 0
                                ? AppStatusColors.warning
                                : AppStatusColors.violet,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    decks == 0
                        ? 'Flip formulas & named reactions in 3D with Spaced Repetition & Starter Packs.'
                        : '$decks deck(s) • $cards cards • $pct% mastered — tap to launch 3D flip session.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: palette.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [primary, AppStatusColors.violet],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Open',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 15,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsGrid({
    required bool isWide,
    required bool isDark,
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
      TiltPressCard(
        onTap: widget.onStartStudyMode,
        borderRadius: BorderRadius.circular(20),
        child: _ColorfulMetricCard(
          title: 'Daily Target',
          value: _formatMinutes(studiedTodayMinutes),
          subtitle: 'of ${_formatMinutes(targetMinutes)} goal',
          icon: Icons.track_changes_rounded,
          accentColor: primary,
          gradientEnd: AppStatusColors.violet,
          palette: palette,
          isDark: isDark,
        ),
      ),
      TiltPressCard(
        onTap: widget.onOpenSyllabus,
        borderRadius: BorderRadius.circular(20),
        child: _ColorfulMetricCard(
          title: 'Syllabus Done',
          value: '${(syl.overallProgress * 100).round()}%',
          subtitle:
              '${syl.completedTopics} of ${syl.totalTopics} ${syl.labels.topicLabel.toLowerCase()}s',
          icon: Icons.pie_chart_rounded,
          accentColor: AppStatusColors.info,
          gradientEnd: secondary,
          palette: palette,
          isDark: isDark,
        ),
      ),
      TiltPressCard(
        onTap: widget.onOpenAnalytics,
        borderRadius: BorderRadius.circular(20),
        child: _ColorfulMetricCard(
          title: 'Study Streak',
          value: '$currentStreak ${currentStreak == 1 ? 'Day' : 'Days'}',
          subtitle: 'Best: $bestStreak ${bestStreak == 1 ? 'day' : 'days'}',
          icon: Icons.local_fire_department_rounded,
          customIcon: const AnimatedFlameBadge(
            color: Colors.white,
            size: 21,
          ),
          accentColor: AppStatusColors.warning,
          gradientEnd: AppStatusColors.danger,
          palette: palette,
          isDark: isDark,
        ),
      ),
      TiltPressCard(
        onTap: widget.onOpenPlanner,
        borderRadius: BorderRadius.circular(20),
        child: _ColorfulMetricCard(
          title: 'Total Studied',
          value: _formatMinutes(totalStudiedMinutes),
          subtitle: '${_formatMinutes(syl.remainingMinutes)} syllabus left',
          icon: Icons.schedule_rounded,
          accentColor: AppStatusColors.success,
          gradientEnd: const Color(0xFF06B6D4),
          palette: palette,
          isDark: isDark,
        ),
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
    required Color secondary,
    required bool isDark,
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
    final int revDue = syl.needsRevisionCount;

    String insightMessage;
    if (overdueCount > 0) {
      insightMessage =
          'You have $overdueCount unfinished session(s) from earlier. Open Planner to Smart Reschedule them in 1 tap!';
    } else if (weakest == null) {
      insightMessage =
          'Fresh start! Open Pro Syllabus Maker to build your Board or Competitive Roadmap, then sync it straight into Today\'s Schedule.';
    } else {
      final int weakestPct = (weakest.progress * 100).round();
      insightMessage =
          'Plan Pace: ${feasibility.statusLabel} (need ${_formatMinutes(feasibility.requiredMinutesPerStudyDay)}/day). ${weakest.name} is at $weakestPct%${revDue > 0 ? ' • $revDue topic(s) due for revision.' : '—${remainingTodayMinutes == 0 ? 'great work hitting today\'s target!' : 'complete ${_formatMinutes(remainingTodayMinutes)} more today to stay ahead.'}'}';
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(cardPad),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [
                  primary.withAlpha(56),
                  AppStatusColors.pink.withAlpha(36),
                ]
              : [
                  primary.withAlpha(34),
                  AppStatusColors.pink.withAlpha(26),
                  Colors.white.withAlpha(220),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primary.withAlpha(isDark ? 110 : 95)),
        boxShadow: [
          BoxShadow(
            color: primary.withAlpha(isDark ? 30 : 24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [primary, AppStatusColors.pink],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: primary.withAlpha(80),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Smart Study Insight',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : primary,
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
    required Color secondary,
    required bool isDark,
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

    const List<Color> daySpectrum = [
      Color(0xFF6366F1),
      Color(0xFF0EA5E9),
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFFF97316),
      Color(0xFFEC4899),
      Color(0xFF8B5CF6),
    ];

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(cardPad),
      decoration: _glassCardDecoration(
        palette: palette,
        accent: primary,
        isDark: isDark,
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
                  gradient: LinearGradient(
                    colors: [primary, AppStatusColors.info],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '7-Day Focus Analytics',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 1),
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
              FilledButton.tonalIcon(
                onPressed: widget.onOpenAnalytics,
                icon: const Icon(Icons.insights_rounded, size: 17),
                label: const Text('Full Stats'),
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
            height: 168,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(data.length, (i) {
                final _DailyAnalyticsPoint item = data[i];
                final bool isSelected = i == _selectedChartDayIndex;
                final bool metGoal =
                    targetMinutes > 0 && item.actualMinutes >= targetMinutes;
                final Color dayColor = daySpectrum[i % daySpectrum.length];
                final double barHeight = item.actualMinutes == 0
                    ? 12.0
                    : (110.0 * (item.actualMinutes / maxChartMinutes))
                        .clamp(16.0, 110.0);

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
                                isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected
                                ? dayColor
                                : palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Stack(
                              alignment: Alignment.bottomCenter,
                              children: [
                                Container(
                                  width: isSelected ? 32 : 24,
                                  height: 110,
                                  decoration: BoxDecoration(
                                    color: dayColor
                                        .withAlpha(isDark ? 34 : 24),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeOutCubic,
                                  width: isSelected ? 32 : 24,
                                  height: barHeight,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: item.actualMinutes == 0
                                          ? [
                                              dayColor.withAlpha(80),
                                              dayColor.withAlpha(45),
                                            ]
                                          : (metGoal
                                              ? [
                                                  AppStatusColors.success,
                                                  const Color(0xFF06B6D4),
                                                ]
                                              : [
                                                  dayColor,
                                                  Color.lerp(
                                                        dayColor,
                                                        Colors.white,
                                                        0.25,
                                                      ) ??
                                                      dayColor,
                                                ]),
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: isSelected
                                        ? Border.all(
                                            color: dayColor,
                                            width: 2,
                                          )
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? dayColor.withAlpha(28)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.dayLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: isSelected
                                  ? dayColor
                                  : palette.textSecondary,
                            ),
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
              gradient: LinearGradient(
                colors: [
                  primary.withAlpha(isDark ? 36 : 20),
                  secondary.withAlpha(isDark ? 28 : 16),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: primary.withAlpha(55)),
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
    required Color secondary,
    required bool isDark,
    required int targetMinutes,
    required double dailyGoalProgress,
    required int remainingTodayMinutes,
    required PlannerController pl,
    required double cardPad,
  }) {
    final int percent = (dailyGoalProgress * 100).round();

    return Container(
      padding: EdgeInsets.all(cardPad),
      decoration: _glassCardDecoration(
        palette: palette,
        accent: secondary,
        isDark: isDark,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LiquidWaveProgress(
                progress: dailyGoalProgress,
                color: primary,
                size: 74,
                child: AnimatedCounterText(
                  value: percent,
                  formatter: (v) => '${v.round()}%',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: dailyGoalProgress > 0.55
                        ? Colors.white
                        : palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Daily Focus Progress',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      remainingTodayMinutes == 0 && targetMinutes > 0
                          ? 'Amazing! You hit your daily target!'
                          : '${_formatMinutes(remainingTodayMinutes)} left of ${_formatMinutes(targetMinutes)} goal.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                        height: 1.35,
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
    required Color primary,
    required bool isDark,
    required PlannerController pl,
    required SyllabusController syl,
    required double cardPad,
  }) {
    final List<PlannedTask> todayList = pl.todayTasks;
    final bool hasRoadmap = syl.roadmapByDay.isNotEmpty;

    return Container(
      padding: EdgeInsets.all(cardPad),
      decoration: _glassCardDecoration(
        palette: palette,
        accent: AppStatusColors.info,
        isDark: isDark,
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
                        fontWeight: FontWeight.w800,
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
                gradient: LinearGradient(
                  colors: [
                    primary.withAlpha(isDark ? 32 : 20),
                    AppStatusColors.info.withAlpha(isDark ? 24 : 18),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: primary.withAlpha(55)),
              ),
              child: Column(
                children: [
                  Text(
                    hasRoadmap
                        ? 'Your ${syl.planMeta.targetDays}-Day Syllabus Roadmap is ready to sync!'
                        : 'No sessions scheduled for today yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      if (hasRoadmap)
                        FilledButton.icon(
                          onPressed: _syncRoadmapFromDashboard,
                          icon: const Icon(Icons.sync_rounded, size: 18),
                          label: const Text('Sync Roadmap to Today'),
                        ),
                      OutlinedButton.icon(
                        onPressed: widget.onOpenPlanner,
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: const Text('Open Smart Planner'),
                      ),
                    ],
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
    required bool isDark,
    required SyllabusController syl,
    required double cardPad,
  }) {
    return Container(
      padding: EdgeInsets.all(cardPad),
      decoration: _glassCardDecoration(
        palette: palette,
        accent: AppStatusColors.success,
        isDark: isDark,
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
                    fontWeight: FontWeight.w800,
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
                child: FilledButton.tonalIcon(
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
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: subject.color.withAlpha(32),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child:
                              Icon(subject.icon, color: subject.color, size: 15),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            subject.name,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${subject.completedTopics}/${subject.totalTopics}  ($pct%)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: subject.color,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: subject.progress),
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.easeOutCubic,
                      builder: (_, val, __) => LinearProgressIndicator(
                        value: val,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(99),
                        backgroundColor: subject.color.withAlpha(34),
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

  BoxDecoration _glassCardDecoration({
    required AppPalette palette,
    required Color accent,
    required bool isDark,
  }) {
    return BoxDecoration(
      color: palette.surface,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: isDark ? accent.withAlpha(65) : accent.withAlpha(48),
      ),
      boxShadow: [
        BoxShadow(
          color: accent.withAlpha(isDark ? 24 : 22),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }
}

/// Rich 3-Stop Vibrant Aurora Hero Card wrapped in NeonCometBorder + ShimmerSweep.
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
  final int dueFlashcardsCount;
  final bool isWide;
  final Color primary;
  final Color secondary;
  final VoidCallback onStartStudyMode;
  final VoidCallback onOpenFlashcards;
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
    required this.dueFlashcardsCount,
    required this.isWide,
    required this.primary,
    required this.secondary,
    required this.onStartStudyMode,
    required this.onOpenFlashcards,
    required this.onOpenCustomize,
  });

  @override
  Widget build(BuildContext context) {
    final String subtitleText;
    if (totalTodayCount == 0) {
      subtitleText =
          'No sessions scheduled yet today. Sync your Syllabus Roadmap, practice 3D Flashcards, or jump straight into Study Mode!';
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
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(46),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: Colors.white.withAlpha(70)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bolt_rounded,
                      color: Colors.amberAccent, size: 15),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      '$examName • ',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  RollingDigitText(
                    text: '$daysUntilExam',
                    autoDirection: true,
                    style: const TextStyle(
                      color: Colors.amberAccent,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Text(
                    ' Days Left',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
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
                  color: Colors.white.withAlpha(32),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  studentClass,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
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
                        '$secondaryExamName • ',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    RollingDigitText(
                      text: '$daysUntilSecondaryExam',
                      autoDirection: true,
                      style: const TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 12.2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text(
                      ' Days Left',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            GentleFloat(
              distance: 4.5,
              child: Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(48),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withAlpha(110),
                    width: 2,
                  ),
                ),
                child: Text(buddyEmoji, style: const TextStyle(fontSize: 26)),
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
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.4,
                    ),
                  ),
                  if (studentAmbition.isNotEmpty)
                    Text(
                      'Dream: $studentAmbition',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.amberAccent.withAlpha(248),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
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
            color: Colors.white.withAlpha(238),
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
              elevation: 4,
              shadowColor: Colors.black.withAlpha(60),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text(
              'Start Study Mode',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        SpringTapScale(
          child: OutlinedButton.icon(
            onPressed: onOpenFlashcards,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withAlpha(34),
              side: BorderSide(color: Colors.white.withAlpha(165)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            icon: const Icon(Icons.style_rounded, size: 18),
            label: Text(
              dueFlashcardsCount > 0
                  ? '3D Vault ($dueFlashcardsCount)'
                  : '3D Vault',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        SpringTapScale(
          child: OutlinedButton.icon(
            onPressed: onOpenCustomize,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withAlpha(24),
              side: BorderSide(color: Colors.white.withAlpha(140)),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: const Text(
              'Customize',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );

    final Color midVibrant =
        Color.lerp(primary, AppStatusColors.violet, 0.52) ?? primary;
    final Color endVibrant =
        Color.lerp(AppStatusColors.pink, secondary, 0.45) ?? secondary;

    return NeonCometBorder(
      primaryColor: Colors.white.withAlpha(210),
      secondaryColor: Colors.amberAccent,
      borderRadius: 26,
      strokeWidth: 2.2,
      child: ShimmerSweep(
        borderRadius: BorderRadius.circular(26),
        duration: const Duration(milliseconds: 4600),
        child: Container(
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primary, midVibrant, endVibrant],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: primary.withAlpha(78),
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
                    color: Colors.white.withAlpha(26),
                  ),
                ),
              ),
              Positioned(
                bottom: -55,
                left: -25,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.amberAccent.withAlpha(32),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorfulMetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Widget? customIcon;
  final Color accentColor;
  final Color gradientEnd;
  final AppPalette palette;
  final bool isDark;

  const _ColorfulMetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    this.customIcon,
    required this.accentColor,
    required this.gradientEnd,
    required this.palette,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [
                  accentColor.withAlpha(56),
                  palette.surface,
                ]
              : [
                  Colors.white.withAlpha(244),
                  accentColor.withAlpha(26),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accentColor.withAlpha(isDark ? 95 : 70),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withAlpha(isDark ? 28 : 26),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            bottom: -18,
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor.withAlpha(isDark ? 28 : 24),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [accentColor, gradientEnd],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: accentColor.withAlpha(75),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: customIcon ??
                          Icon(icon, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? Colors.white.withAlpha(220)
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: RollingDigitText(
                    text: value,
                    autoDirection: true,
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.4,
                      color: isDark ? Colors.white : palette.textPrimary,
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
                    fontWeight: FontWeight.w600,
                    color: accentColor.withAlpha(isDark ? 225 : 210),
                  ),
                ),
              ],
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
                ? AppStatusColors.success.withAlpha(18)
                : task.color.withAlpha(12),
            border: Border.all(
              color: task.isCompleted
                  ? AppStatusColors.success.withAlpha(110)
                  : task.color.withAlpha(55),
            ),
          ),
          child: Row(
            children: [
              AnimatedCheckBadge(
                isChecked: task.isCompleted,
                checkedColor: AppStatusColors.success,
                uncheckedColor: task.color,
                size: 24,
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
                            color: task.color.withAlpha(32),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            task.subjectName,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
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
                    AnimatedStrikeText(
                      text: task.title,
                      isCompleted: task.isCompleted,
                      completedColor: palette.textSecondary,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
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
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withAlpha(55)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
