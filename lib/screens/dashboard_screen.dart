import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../theme/app_theme.dart';

class _DashboardTask {
  final String id;
  final String subject;
  final String chapter;
  final String topic;
  final String timeSlot;
  final int durationMinutes;
  final Color subjectColor;
  bool isCompleted;

  _DashboardTask({
    required this.id,
    required this.subject,
    required this.chapter,
    required this.topic,
    required this.timeSlot,
    required this.durationMinutes,
    required this.subjectColor,
    this.isCompleted = false,
  });
}

class _SubjectSnapshot {
  final String name;
  final int completedTopics;
  final int totalTopics;
  final Color color;

  const _SubjectSnapshot({
    required this.name,
    required this.completedTopics,
    required this.totalTopics,
    required this.color,
  });

  double get progress => totalTopics == 0 ? 0 : completedTopics / totalTopics;
}

class _DailyAnalyticsPoint {
  final String dayLabel;
  final int actualMinutes;
  final int sessionsCount;

  const _DailyAnalyticsPoint({
    required this.dayLabel,
    required this.actualMinutes,
    required this.sessionsCount,
  });
}

class DashboardScreen extends StatefulWidget {
  final AppSettingsController settings;
  final VoidCallback onStartStudyMode;
  final VoidCallback onOpenPlanner;
  final VoidCallback onOpenSyllabus;
  final VoidCallback onOpenAnalytics;
  final VoidCallback onOpenCustomize;

  const DashboardScreen({
    super.key,
    required this.settings,
    required this.onStartStudyMode,
    required this.onOpenPlanner,
    required this.onOpenSyllabus,
    required this.onOpenAnalytics,
    required this.onOpenCustomize,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const int _previousTotalMinutes = 2160; // 36h earlier this month
  static const int _studyStreakDays = 7;

  // Selected day index in the 7-day analytics chart (6 = Today)
  int _selectedChartDayIndex = 6;

  final List<_DashboardTask> _todayTasks = [
    _DashboardTask(
      id: 't1',
      subject: 'Physics',
      chapter: 'Ch 4 • Laws of Motion',
      topic: 'Newton\'s Second Law & Free Body Diagrams',
      timeSlot: '09:00 AM',
      durationMinutes: 60,
      subjectColor: const Color(0xFF4F46E5),
      isCompleted: true,
    ),
    _DashboardTask(
      id: 't2',
      subject: 'Mathematics',
      chapter: 'Ch 7 • Integrals',
      topic: 'Integration by Substitution Practice',
      timeSlot: '11:30 AM',
      durationMinutes: 75,
      subjectColor: const Color(0xFF0D9488),
      isCompleted: true,
    ),
    _DashboardTask(
      id: 't3',
      subject: 'Chemistry',
      chapter: 'Ch 3 • Chemical Bonding',
      topic: 'VSEPR Theory & Molecular Shapes',
      timeSlot: '04:00 PM',
      durationMinutes: 60,
      subjectColor: AppStatusColors.warning,
      isCompleted: false,
    ),
    _DashboardTask(
      id: 't4',
      subject: 'Biology',
      chapter: 'Ch 10 • Cell Cycle',
      topic: 'Mitosis vs Meiosis Revision Notes',
      timeSlot: '07:00 PM',
      durationMinutes: 45,
      subjectColor: AppStatusColors.success,
      isCompleted: false,
    ),
  ];

  final List<_SubjectSnapshot> _subjects = const [
    _SubjectSnapshot(
      name: 'Physics',
      completedTopics: 9,
      totalTopics: 15,
      color: Color(0xFF4F46E5),
    ),
    _SubjectSnapshot(
      name: 'Mathematics',
      completedTopics: 7,
      totalTopics: 16,
      color: Color(0xFF0D9488),
    ),
    _SubjectSnapshot(
      name: 'Chemistry',
      completedTopics: 4,
      totalTopics: 12,
      color: AppStatusColors.warning,
    ),
    _SubjectSnapshot(
      name: 'Biology',
      completedTopics: 5,
      totalTopics: 10,
      color: AppStatusColors.success,
    ),
  ];

  int get _completedTasksCount =>
      _todayTasks.where((task) => task.isCompleted).length;

  int get _pendingTasksCount =>
      _todayTasks.where((task) => !task.isCompleted).length;

  int get _studiedTodayMinutes => _todayTasks
      .where((task) => task.isCompleted)
      .fold(0, (sum, task) => sum + task.durationMinutes);

  double get _overallSyllabusProgress {
    final int done =
        _subjects.fold(0, (sum, item) => sum + item.completedTopics);
    final int total =
        _subjects.fold(0, (sum, item) => sum + item.totalTopics);
    return total == 0 ? 0.0 : done / total;
  }

  List<_DailyAnalyticsPoint> get _weeklyData => [
        const _DailyAnalyticsPoint(
          dayLabel: 'Mon',
          actualMinutes: 210,
          sessionsCount: 4,
        ),
        const _DailyAnalyticsPoint(
          dayLabel: 'Tue',
          actualMinutes: 265,
          sessionsCount: 5,
        ),
        const _DailyAnalyticsPoint(
          dayLabel: 'Wed',
          actualMinutes: 180,
          sessionsCount: 3,
        ),
        const _DailyAnalyticsPoint(
          dayLabel: 'Thu',
          actualMinutes: 290,
          sessionsCount: 6,
        ),
        const _DailyAnalyticsPoint(
          dayLabel: 'Fri',
          actualMinutes: 240,
          sessionsCount: 5,
        ),
        const _DailyAnalyticsPoint(
          dayLabel: 'Sat',
          actualMinutes: 310,
          sessionsCount: 6,
        ),
        _DailyAnalyticsPoint(
          dayLabel: 'Today',
          actualMinutes: _studiedTodayMinutes,
          sessionsCount: _completedTasksCount,
        ),
      ];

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

  void _toggleTask(_DashboardTask task) {
    setState(() {
      task.isCompleted = !task.isCompleted;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppSettingsController s = widget.settings;
    final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
    final Color primary = s.accentColor;
    final Color secondary = s.secondaryColor;

    final int targetMinutes = s.dailyTargetMinutes;
    final double dailyGoalProgress =
        targetMinutes == 0 ? 0 : (_studiedTodayMinutes / targetMinutes).clamp(0.0, 1.0);
    final int remainingTodayMinutes =
        (targetMinutes - _studiedTodayMinutes).clamp(0, targetMinutes);

    final double sectionGap = s.isCompactDensity ? 14 : 20;
    final double cardPad = s.isCompactDensity ? 16 : 20;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth >= 820;
        final double horizontalPadding = isWide ? 28 : 16;

        final int totalCompletedTopics =
            _subjects.fold(0, (sum, item) => sum + item.completedTopics);
        final int totalTopics =
            _subjects.fold(0, (sum, item) => sum + item.totalTopics);

        return SingleChildScrollView(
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
                  // 1. PERSONALIZED WELCOME & EXAM COUNTDOWN BANNER
                  if (s.showHeroCountdown) ...[
                    _WelcomeHeroCard(
                      greeting: _getTimeGreeting(),
                      studentName: s.studentName,
                      examName: s.examName,
                      daysUntilExam: s.daysUntilExam,
                      pendingCount: _pendingTasksCount,
                      isWide: isWide,
                      primary: primary,
                      secondary: secondary,
                      onStartStudyMode: widget.onStartStudyMode,
                      onOpenCustomize: widget.onOpenCustomize,
                    ),
                    SizedBox(height: sectionGap),
                  ],

                  // 2. FOUR CORE METRIC CARDS
                  _buildStatsGrid(
                    isWide: isWide,
                    palette: palette,
                    primary: primary,
                    secondary: secondary,
                    targetMinutes: targetMinutes,
                    totalCompletedTopics: totalCompletedTopics,
                    totalTopics: totalTopics,
                  ),
                  SizedBox(height: sectionGap),

                  // 3. SMART STUDY INSIGHT CARD (TOGGLEABLE)
                  if (s.showInsightsBanner) ...[
                    _buildSmartInsightBanner(
                      palette: palette,
                      primary: primary,
                      remainingTodayMinutes: remainingTodayMinutes,
                      cardPad: cardPad,
                    ),
                    SizedBox(height: sectionGap),
                  ],

                  // 4. INTERACTIVE 7-DAY ANALYTICS CHART (TOGGLEABLE)
                  if (s.showWeeklyChart) ...[
                    _buildWeeklyAnalyticsCard(
                      palette: palette,
                      primary: primary,
                      targetMinutes: targetMinutes,
                      cardPad: cardPad,
                    ),
                    SizedBox(height: sectionGap),
                  ],

                  // 5. MAIN CONTENT: TODAY'S SCHEDULE + DAILY PROGRESS + SUBJECTS
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: _buildTodayScheduleCard(
                            palette: palette,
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
                                dailyGoalProgress: dailyGoalProgress,
                                remainingTodayMinutes: remainingTodayMinutes,
                                cardPad: cardPad,
                              ),
                              if (s.showSubjectBreakdown) ...[
                                SizedBox(height: sectionGap),
                                _buildSubjectSnapshotCard(
                                  palette: palette,
                                  cardPad: cardPad,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _buildDailyTargetCard(
                      palette: palette,
                      primary: primary,
                      targetMinutes: targetMinutes,
                      dailyGoalProgress: dailyGoalProgress,
                      remainingTodayMinutes: remainingTodayMinutes,
                      cardPad: cardPad,
                    ),
                    SizedBox(height: sectionGap),
                    _buildTodayScheduleCard(
                      palette: palette,
                      cardPad: cardPad,
                    ),
                    if (s.showSubjectBreakdown) ...[
                      SizedBox(height: sectionGap),
                      _buildSubjectSnapshotCard(
                        palette: palette,
                        cardPad: cardPad,
                      ),
                    ],
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatsGrid({
    required bool isWide,
    required AppPalette palette,
    required Color primary,
    required Color secondary,
    required int targetMinutes,
    required int totalCompletedTopics,
    required int totalTopics,
  }) {
    final List<Widget> cards = [
      _MetricCard(
        title: 'Daily Target',
        value: _formatMinutes(_studiedTodayMinutes),
        subtitle: 'of ${_formatMinutes(targetMinutes)} goal',
        icon: Icons.track_changes_rounded,
        accentColor: primary,
        palette: palette,
      ),
      _MetricCard(
        title: 'Syllabus Done',
        value: '${(_overallSyllabusProgress * 100).round()}%',
        subtitle: '$totalCompletedTopics of $totalTopics topics',
        icon: Icons.pie_chart_rounded,
        accentColor: secondary,
        palette: palette,
      ),
      _MetricCard(
        title: 'Study Streak',
        value: '$_studyStreakDays Days',
        subtitle: 'Best: 12 days',
        icon: Icons.local_fire_department_rounded,
        accentColor: AppStatusColors.warning,
        palette: palette,
      ),
      _MetricCard(
        title: 'Total Studied',
        value: _formatMinutes(_previousTotalMinutes + _studiedTodayMinutes),
        subtitle: 'This month',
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
    required double cardPad,
  }) {
    // Find subject with lowest completion percentage
    _SubjectSnapshot weakest = _subjects.first;
    for (final _SubjectSnapshot sub in _subjects) {
      if (sub.progress < weakest.progress) {
        weakest = sub;
      }
    }
    final int weakestPct = (weakest.progress * 100).round();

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
                  remainingTodayMinutes == 0
                      ? 'Daily target complete! Consider a quick 20m revision of ${weakest.name} ($weakestPct% done) to stay ahead.'
                      : '${weakest.name} is your lowest-progress subject ($weakestPct%). Complete your next ${_formatMinutes(remainingTodayMinutes)} focus block to stay on track.',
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
    required double cardPad,
  }) {
    final List<_DailyAnalyticsPoint> data = _weeklyData;
    final int totalWeekMins =
        data.fold(0, (sum, d) => sum + d.actualMinutes);
    final int avgDayMins = (totalWeekMins / data.length).round();
    final int targetHitDays =
        data.where((d) => d.actualMinutes >= targetMinutes).length;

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
                      'Tap any bar to inspect daily study performance',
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

          // Summary mini-pills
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

          // Interactive Bar Chart
          SizedBox(
            height: 165,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(data.length, (i) {
                final _DailyAnalyticsPoint item = data[i];
                final bool isSelected = i == _selectedChartDayIndex;
                final bool metGoal = item.actualMinutes >= targetMinutes;
                final double barHeightFraction =
                    (item.actualMinutes / maxChartMinutes).clamp(0.06, 1.0);
                final Color barColor = metGoal
                    ? AppStatusColors.success
                    : (isSelected ? primary : primary.withAlpha(135));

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
                              duration: const Duration(milliseconds: 240),
                              width: isSelected ? 34 : 26,
                              height: 115 * barHeightFraction,
                              decoration: BoxDecoration(
                                color: barColor,
                                borderRadius: BorderRadius.circular(10),
                                border: isSelected
                                    ? Border.all(
                                        color: palette.textPrimary,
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

          // Selected Day Inspector Strip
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
                    '${selected.dayLabel}: ${_formatMinutes(selected.actualMinutes)} studied across ${selected.sessionsCount} sessions ($selectedHitPct% of ${_formatMinutes(targetMinutes)} target)',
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
          LinearProgressIndicator(
            value: dailyGoalProgress,
            minHeight: 10,
            borderRadius: BorderRadius.circular(99),
            backgroundColor: primary.withAlpha(28),
            valueColor: AlwaysStoppedAnimation<Color>(primary),
          ),
          const SizedBox(height: 12),
          Text(
            remainingTodayMinutes == 0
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
                label: '$_completedTasksCount Completed',
                color: AppStatusColors.success,
              ),
              _StatusPill(
                label: '$_pendingTasksCount Pending',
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
                      'Tap any session to mark it completed',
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
          ...List.generate(_todayTasks.length, (index) {
            final _DashboardTask task = _todayTasks[index];
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == _todayTasks.length - 1 ? 0 : 12,
              ),
              child: _ScheduleTaskTile(
                task: task,
                palette: palette,
                onToggle: () => _toggleTask(task),
                onStartFocus: widget.onStartStudyMode,
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSubjectSnapshotCard({
    required AppPalette palette,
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
                  'Syllabus Snapshot',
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
          ..._subjects.map((subject) {
            final int pct = (subject.progress * 100).round();
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: subject.color,
                          shape: BoxShape.circle,
                        ),
                      ),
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
                  LinearProgressIndicator(
                    value: subject.progress,
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(99),
                    backgroundColor: subject.color.withAlpha(28),
                    valueColor: AlwaysStoppedAnimation<Color>(subject.color),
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
  final String examName;
  final int daysUntilExam;
  final int pendingCount;
  final bool isWide;
  final Color primary;
  final Color secondary;
  final VoidCallback onStartStudyMode;
  final VoidCallback onOpenCustomize;

  const _WelcomeHeroCard({
    required this.greeting,
    required this.studentName,
    required this.examName,
    required this.daysUntilExam,
    required this.pendingCount,
    required this.isWide,
    required this.primary,
    required this.secondary,
    required this.onStartStudyMode,
    required this.onOpenCustomize,
  });

  @override
  Widget build(BuildContext context) {
    final Widget textContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
        const SizedBox(height: 12),
        Text(
          '$greeting, $studentName!',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          pendingCount == 0
              ? 'All scheduled tasks for today are done. Outstanding discipline!'
              : 'You have $pendingCount study sessions left today. Stay focused and build momentum.',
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
        ElevatedButton.icon(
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
        OutlinedButton.icon(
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
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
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
  final _DashboardTask task;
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
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: task.isCompleted
                  ? AppStatusColors.success.withAlpha(90)
                  : palette.border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                task.isCompleted
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: task.isCompleted
                    ? AppStatusColors.success
                    : palette.textSecondary,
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
                            color: task.subjectColor.withAlpha(28),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            task.subject,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: task.subjectColor,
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
                      task.topic,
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
                    const SizedBox(height: 2),
                    Text(
                      task.chapter,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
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
