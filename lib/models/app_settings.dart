import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/reminder_service.dart';
import '../services/student_sync_service.dart';

class AccentPreset {
  final String name;
  final Color color;
  final Color secondary;

  const AccentPreset({
    required this.name,
    required this.color,
    required this.secondary,
  });
}

const List<AccentPreset> kAccentPresets = [
  AccentPreset(
    name: 'Indigo',
    color: Color(0xFF4F46E5),
    secondary: Color(0xFF0D9488),
  ),
  AccentPreset(
    name: 'Emerald',
    color: Color(0xFF0D9488),
    secondary: Color(0xFF4F46E5),
  ),
  AccentPreset(
    name: 'Royal Purple',
    color: Color(0xFF7C3AED),
    secondary: Color(0xFF0EA5E9),
  ),
  AccentPreset(
    name: 'Ocean Blue',
    color: Color(0xFF2563EB),
    secondary: Color(0xFF10B981),
  ),
  AccentPreset(
    name: 'Crimson',
    color: Color(0xFFDC2626),
    secondary: Color(0xFFF59E0B),
  ),
  AccentPreset(
    name: 'Amber Gold',
    color: Color(0xFFD97706),
    secondary: Color(0xFF4F46E5),
  ),
  AccentPreset(
    name: 'Rose',
    color: Color(0xFFE11D48),
    secondary: Color(0xFF6366F1),
  ),
  AccentPreset(
    name: 'Cyan',
    color: Color(0xFF0891B2),
    secondary: Color(0xFF8B5CF6),
  ),
];

class StudyBuddyPreset {
  final String name;
  final String emoji;
  final Color pastelBg;
  final Color accent;

  const StudyBuddyPreset({
    required this.name,
    required this.emoji,
    required this.pastelBg,
    required this.accent,
  });
}

const List<StudyBuddyPreset> kStudyBuddies = [
  StudyBuddyPreset(
    name: 'Wise Owl',
    emoji: '🦉',
    pastelBg: Color(0xFFEDE9FE),
    accent: Color(0xFF7C3AED),
  ),
  StudyBuddyPreset(
    name: 'Panda Scholar',
    emoji: '🐼',
    pastelBg: Color(0xFFE0F2FE),
    accent: Color(0xFF0284C7),
  ),
  StudyBuddyPreset(
    name: 'Sparkle Cat',
    emoji: '🐱',
    pastelBg: Color(0xFFFCE7F3),
    accent: Color(0xFFDB2777),
  ),
  StudyBuddyPreset(
    name: 'Rocket Fox',
    emoji: '🦊',
    pastelBg: Color(0xFFFFEDD5),
    accent: Color(0xFFEA580C),
  ),
  StudyBuddyPreset(
    name: 'Star Bunny',
    emoji: '🐰',
    pastelBg: Color(0xFFDCFCE7),
    accent: Color(0xFF16A34A),
  ),
  StudyBuddyPreset(
    name: 'Space Bear',
    emoji: '🐻',
    pastelBg: Color(0xFFFEF3C7),
    accent: Color(0xFFD97706),
  ),
];

class AppSettingsController extends ChangeNotifier {
  static const String _kHasOnboarded = 'sp_has_onboarded_v1';
  static const String _kStudentId = 'sp_student_unique_id';
  static const String _kNeedsProfileSync = 'sp_needs_profile_sync';
  static const String _kStudentName = 'sp_student_name';
  static const String _kStudentClass = 'sp_student_class';
  static const String _kStudentAmbition = 'sp_student_ambition';
  static const String _kStudyStyle = 'sp_study_style';
  static const String _kAvatarIndex = 'sp_avatar_index';
  static const String _kExamName = 'sp_exam_name';
  static const String _kExamDateMs = 'sp_exam_date_ms';
  static const String _kHasSecondaryExam = 'sp_has_sec_exam';
  static const String _kSecondaryExamName = 'sp_sec_exam_name';
  static const String _kSecondaryExamDateMs = 'sp_sec_exam_date_ms';
  static const String _kTagline = 'sp_tagline';
  static const String _kDailyTargetMins = 'sp_daily_target_mins';
  static const String _kThemeModeIndex = 'sp_theme_mode_index';
  static const String _kAccentIndex = 'sp_accent_index';
  static const String _kCompactDensity = 'sp_compact_density';
  static const String _kShowHero = 'sp_show_hero';
  static const String _kShowWeeklyChart = 'sp_show_weekly_chart';
  static const String _kShowInsight = 'sp_show_insight';
  static const String _kShowSubjects = 'sp_show_subjects';
  static const String _kDailyReminderEnabled = 'sp_daily_reminder_enabled';
  static const String _kDailyReminderHour = 'sp_daily_reminder_hour';
  static const String _kDailyReminderMinute = 'sp_daily_reminder_minute';
  static const String _kInactivityReminderEnabled = 'sp_inactivity_enabled';
  static const String _kInactivityHours = 'sp_inactivity_hours';

  bool hasCompletedOnboarding = false;
  String studentId = '';
  bool _needsProfileSync = false;

  String studentName = 'Student';
  String studentClass = '';
  String studentAmbition = '';
  String studyStyle = 'Evening Flow';
  int avatarIndex = 0;

  String examName = 'Final Examination';
  DateTime examDate = DateTime.now().add(const Duration(days: 45));

  bool hasSecondaryExam = false;
  String secondaryExamName = 'Pre-Board / Mock Milestone';
  DateTime secondaryExamDate = DateTime.now().add(const Duration(days: 20));

  String tagline = 'Plan. Focus. Progress.';
  int dailyTargetMinutes = 240;

  int themeModeIndex = 0;
  int accentColorIndex = 0;

  bool isCompactDensity = false;
  bool showHeroCountdown = true;
  bool showWeeklyChart = true;
  bool showInsightsBanner = true;
  bool showSubjectBreakdown = true;

  // Smart Notification & 24-Hour Inactivity Reminder preferences
  bool dailyReminderEnabled = true;
  int dailyReminderHour = 19; // 7:00 PM default
  int dailyReminderMinute = 0;
  bool inactivityReminderEnabled = true;
  int inactivityHours = 24;

  bool _isLoaded = false;
  bool get isLoaded => _isLoaded;

  AccentPreset get currentAccent =>
      kAccentPresets[accentColorIndex.clamp(0, kAccentPresets.length - 1)];

  StudyBuddyPreset get currentBuddy =>
      kStudyBuddies[avatarIndex.clamp(0, kStudyBuddies.length - 1)];

  Color get accentColor => currentAccent.color;
  Color get secondaryColor => currentAccent.secondary;
  bool get isDarkOrAmoled => themeModeIndex != 0;

  String get themeModeLabel {
    switch (themeModeIndex) {
      case 1:
        return 'Dark';
      case 2:
        return 'AMOLED Black';
      default:
        return 'Light';
    }
  }

  String get dailyReminderTimeLabel {
    final int h12 = dailyReminderHour % 12 == 0 ? 12 : dailyReminderHour % 12;
    final String m = dailyReminderMinute.toString().padLeft(2, '0');
    final String amPm = dailyReminderHour >= 12 ? 'PM' : 'AM';
    return '$h12:$m $amPm';
  }

  int get daysUntilExam {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime target =
        DateTime(examDate.year, examDate.month, examDate.day);
    final int diff = target.difference(today).inDays;
    return diff < 0 ? 0 : diff;
  }

  int get daysUntilSecondaryExam {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime target = DateTime(
      secondaryExamDate.year,
      secondaryExamDate.month,
      secondaryExamDate.day,
    );
    final int diff = target.difference(today).inDays;
    return diff < 0 ? 0 : diff;
  }

  String _generateStudentId() {
    final Random rng = Random();
    final int r1 = rng.nextInt(900000) + 100000;
    final int ts = DateTime.now().millisecondsSinceEpoch % 1000000;
    return 'SP-$ts-$r1';
  }

  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      hasCompletedOnboarding = prefs.getBool(_kHasOnboarded) ?? false;
      studentId = prefs.getString(_kStudentId) ?? '';
      if (studentId.isEmpty) {
        studentId = _generateStudentId();
        await prefs.setString(_kStudentId, studentId);
      }
      _needsProfileSync = prefs.getBool(_kNeedsProfileSync) ?? false;

      studentName = prefs.getString(_kStudentName) ?? 'Student';
      studentClass = prefs.getString(_kStudentClass) ?? '';
      studentAmbition = prefs.getString(_kStudentAmbition) ?? '';
      studyStyle = prefs.getString(_kStudyStyle) ?? 'Evening Flow';
      avatarIndex =
          (prefs.getInt(_kAvatarIndex) ?? 0).clamp(0, kStudyBuddies.length - 1);
      examName = prefs.getString(_kExamName) ?? 'Final Examination';
      hasSecondaryExam = prefs.getBool(_kHasSecondaryExam) ?? false;
      secondaryExamName =
          prefs.getString(_kSecondaryExamName) ?? 'Pre-Board / Mock Milestone';
      tagline = prefs.getString(_kTagline) ?? 'Plan. Focus. Progress.';
      dailyTargetMinutes = prefs.getInt(_kDailyTargetMins) ?? 240;
      themeModeIndex = (prefs.getInt(_kThemeModeIndex) ?? 0).clamp(0, 2);
      accentColorIndex =
          (prefs.getInt(_kAccentIndex) ?? 0).clamp(0, kAccentPresets.length - 1);
      isCompactDensity = prefs.getBool(_kCompactDensity) ?? false;
      showHeroCountdown = prefs.getBool(_kShowHero) ?? true;
      showWeeklyChart = prefs.getBool(_kShowWeeklyChart) ?? true;
      showInsightsBanner = prefs.getBool(_kShowInsight) ?? true;
      showSubjectBreakdown = prefs.getBool(_kShowSubjects) ?? true;

      dailyReminderEnabled = prefs.getBool(_kDailyReminderEnabled) ?? true;
      dailyReminderHour = (prefs.getInt(_kDailyReminderHour) ?? 19).clamp(0, 23);
      dailyReminderMinute =
          (prefs.getInt(_kDailyReminderMinute) ?? 0).clamp(0, 59);
      inactivityReminderEnabled =
          prefs.getBool(_kInactivityReminderEnabled) ?? true;
      inactivityHours = (prefs.getInt(_kInactivityHours) ?? 24).clamp(1, 168);

      final int? savedDateMs = prefs.getInt(_kExamDateMs);
      if (savedDateMs != null) {
        examDate = DateTime.fromMillisecondsSinceEpoch(savedDateMs);
      }
      final int? savedSecMs = prefs.getInt(_kSecondaryExamDateMs);
      if (savedSecMs != null) {
        secondaryExamDate = DateTime.fromMillisecondsSinceEpoch(savedSecMs);
      }
    } catch (_) {}
    _isLoaded = true;
    notifyListeners();

    syncRemindersToNative();

    if (hasCompletedOnboarding && _needsProfileSync) {
      syncProfileNow();
    }
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kHasOnboarded, hasCompletedOnboarding);
      await prefs.setString(_kStudentId, studentId);
      await prefs.setBool(_kNeedsProfileSync, _needsProfileSync);
      await prefs.setString(_kStudentName, studentName);
      await prefs.setString(_kStudentClass, studentClass);
      await prefs.setString(_kStudentAmbition, studentAmbition);
      await prefs.setString(_kStudyStyle, studyStyle);
      await prefs.setInt(_kAvatarIndex, avatarIndex);
      await prefs.setString(_kExamName, examName);
      await prefs.setInt(_kExamDateMs, examDate.millisecondsSinceEpoch);
      await prefs.setBool(_kHasSecondaryExam, hasSecondaryExam);
      await prefs.setString(_kSecondaryExamName, secondaryExamName);
      await prefs.setInt(
          _kSecondaryExamDateMs, secondaryExamDate.millisecondsSinceEpoch);
      await prefs.setString(_kTagline, tagline);
      await prefs.setInt(_kDailyTargetMins, dailyTargetMinutes);
      await prefs.setInt(_kThemeModeIndex, themeModeIndex);
      await prefs.setInt(_kAccentIndex, accentColorIndex);
      await prefs.setBool(_kCompactDensity, isCompactDensity);
      await prefs.setBool(_kShowHero, showHeroCountdown);
      await prefs.setBool(_kShowWeeklyChart, showWeeklyChart);
      await prefs.setBool(_kShowInsight, showInsightsBanner);
      await prefs.setBool(_kShowSubjects, showSubjectBreakdown);
      await prefs.setBool(_kDailyReminderEnabled, dailyReminderEnabled);
      await prefs.setInt(_kDailyReminderHour, dailyReminderHour);
      await prefs.setInt(_kDailyReminderMinute, dailyReminderMinute);
      await prefs.setBool(
          _kInactivityReminderEnabled, inactivityReminderEnabled);
      await prefs.setInt(_kInactivityHours, inactivityHours);
    } catch (_) {}
  }

  /// Syncs Daily Study Reminder + 24-Hour Inactivity Reminder to native Android AlarmManager.
  Future<void> syncRemindersToNative() async {
    await ReminderService.syncReminders(
      dailyEnabled: dailyReminderEnabled,
      dailyHour: dailyReminderHour,
      dailyMinute: dailyReminderMinute,
      inactivityEnabled: inactivityReminderEnabled,
      inactivityHours: inactivityHours,
      studentName: studentName,
      examName: examName,
      ambition: studentAmbition,
      buddyEmoji: currentBuddy.emoji,
      daysLeft: daysUntilExam,
    );
  }

  Future<void> setDailyReminder({
    bool? enabled,
    int? hour,
    int? minute,
  }) async {
    if (enabled != null) dailyReminderEnabled = enabled;
    if (hour != null) dailyReminderHour = hour.clamp(0, 23);
    if (minute != null) dailyReminderMinute = minute.clamp(0, 59);
    notifyListeners();
    await _save();
    await syncRemindersToNative();
  }

  Future<void> setInactivityReminder({
    bool? enabled,
    int? hours,
  }) async {
    if (enabled != null) inactivityReminderEnabled = enabled;
    if (hours != null) inactivityHours = hours.clamp(1, 168);
    notifyListeners();
    await _save();
    await syncRemindersToNative();
  }

  Future<StudentSyncResult> syncProfileNow() async {
    if (studentId.isEmpty) {
      studentId = _generateStudentId();
    }
    final StudentSyncResult res =
        await StudentSyncService.syncStudentProfileDetailed(
      studentId: studentId,
      name: studentName,
      studentClass: studentClass,
      targetExam: examName,
      ambition: studentAmbition,
      examDate: examDate,
      dailyTargetMinutes: dailyTargetMinutes,
      studyStyle: studyStyle,
      studyBuddy: '${currentBuddy.emoji} ${currentBuddy.name}',
      motto: tagline,
      themeMode: themeModeLabel,
    );

    _needsProfileSync = !res.ok;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kNeedsProfileSync, _needsProfileSync);
    } catch (_) {}
    return res;
  }

  Future<void> completeOnboarding({
    required String name,
    required String classLevel,
    required String targetExam,
    required String ambition,
    required DateTime targetExamDate,
    required int dailyMins,
    required String preferredStudyStyle,
    required int buddyIndex,
    required String personalTagline,
    required int themeIndex,
    required int accentIdx,
  }) async {
    studentName = name.trim().isEmpty ? 'Student' : name.trim();
    studentClass = classLevel.trim();
    examName = targetExam.trim().isEmpty
        ? 'Final Examination'
        : targetExam.trim();
    studentAmbition = ambition.trim();
    examDate = targetExamDate;
    dailyTargetMinutes = dailyMins.clamp(60, 840);
    studyStyle = preferredStudyStyle.trim().isEmpty
        ? 'Evening Flow'
        : preferredStudyStyle.trim();
    avatarIndex = buddyIndex.clamp(0, kStudyBuddies.length - 1);
    tagline = personalTagline.trim().isEmpty
        ? 'Plan. Focus. Progress.'
        : personalTagline.trim();
    themeModeIndex = themeIndex.clamp(0, 2);
    accentColorIndex = accentIdx.clamp(0, kAccentPresets.length - 1);
    hasCompletedOnboarding = true;
    _needsProfileSync = true;
    notifyListeners();
    await _save();
    await ReminderService.requestPermission();
    await syncRemindersToNative();
    syncProfileNow();
  }

  void skipOnboarding() {
    hasCompletedOnboarding = true;
    notifyListeners();
    _save();
    syncRemindersToNative();
  }

  void replayOnboarding() {
    hasCompletedOnboarding = false;
    notifyListeners();
    _save();
  }

  void setAvatarIndex(int index) {
    avatarIndex = index.clamp(0, kStudyBuddies.length - 1);
    notifyListeners();
    _save();
    syncRemindersToNative();
  }

  void setStudyStyle(String style) {
    studyStyle = style;
    notifyListeners();
    _save();
  }

  void cycleThemeMode() {
    themeModeIndex = (themeModeIndex + 1) % 3;
    notifyListeners();
    _save();
  }

  void setThemeMode(int index) {
    themeModeIndex = index.clamp(0, 2);
    notifyListeners();
    _save();
  }

  void setAccentColor(int index) {
    accentColorIndex = index.clamp(0, kAccentPresets.length - 1);
    notifyListeners();
    _save();
  }

  void setCompactDensity(bool value) {
    isCompactDensity = value;
    notifyListeners();
    _save();
  }

  void updateProfile({
    required String newName,
    required String newExamName,
    required String newTagline,
    String? newSecondaryExamName,
    String? newStudentClass,
    String? newStudentAmbition,
    bool autoSync = true,
  }) {
    studentName = newName.trim().isEmpty ? 'Student' : newName.trim();
    examName = newExamName.trim().isEmpty
        ? 'Final Examination'
        : newExamName.trim();
    tagline =
        newTagline.trim().isEmpty ? 'Plan. Focus. Progress.' : newTagline.trim();
    if (newSecondaryExamName != null) {
      secondaryExamName = newSecondaryExamName.trim().isEmpty
          ? 'Pre-Board / Mock Milestone'
          : newSecondaryExamName.trim();
    }
    if (newStudentClass != null) {
      studentClass = newStudentClass.trim();
    }
    if (newStudentAmbition != null) {
      studentAmbition = newStudentAmbition.trim();
    }
    _needsProfileSync = true;
    notifyListeners();
    _save();
    syncRemindersToNative();
    if (autoSync) {
      syncProfileNow();
    }
  }

  void setExamDate(DateTime date) {
    examDate = date;
    _needsProfileSync = true;
    notifyListeners();
    _save();
    syncRemindersToNative();
    syncProfileNow();
  }

  void setSecondaryExam({
    bool? enabled,
    String? name,
    DateTime? date,
  }) {
    if (enabled != null) hasSecondaryExam = enabled;
    if (name != null) {
      secondaryExamName =
          name.trim().isEmpty ? 'Pre-Board / Mock Milestone' : name.trim();
    }
    if (date != null) secondaryExamDate = date;
    notifyListeners();
    _save();
  }

  void setDailyTargetMinutes(int minutes) {
    dailyTargetMinutes = minutes.clamp(60, 840);
    notifyListeners();
    _save();
  }

  void setWidgetVisibility({
    bool? hero,
    bool? weeklyChart,
    bool? insights,
    bool? subjects,
  }) {
    if (hero != null) showHeroCountdown = hero;
    if (weeklyChart != null) showWeeklyChart = weeklyChart;
    if (insights != null) showInsightsBanner = insights;
    if (subjects != null) showSubjectBreakdown = subjects;
    notifyListeners();
    _save();
  }

  void resetToDefaults() {
    studentName = 'Student';
    studentClass = '';
    studentAmbition = '';
    studyStyle = 'Evening Flow';
    avatarIndex = 0;
    examName = 'Final Examination';
    examDate = DateTime.now().add(const Duration(days: 45));
    hasSecondaryExam = false;
    secondaryExamName = 'Pre-Board / Mock Milestone';
    secondaryExamDate = DateTime.now().add(const Duration(days: 20));
    tagline = 'Plan. Focus. Progress.';
    dailyTargetMinutes = 240;
    themeModeIndex = 0;
    accentColorIndex = 0;
    isCompactDensity = false;
    showHeroCountdown = true;
    showWeeklyChart = true;
    showInsightsBanner = true;
    showSubjectBreakdown = true;
    dailyReminderEnabled = true;
    dailyReminderHour = 19;
    dailyReminderMinute = 0;
    inactivityReminderEnabled = true;
    inactivityHours = 24;
    notifyListeners();
    _save();
    syncRemindersToNative();
  }
}
