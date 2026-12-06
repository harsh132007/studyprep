import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Represents one selectable brand accent color for StudyPrep.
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

/// Curated set of 8 clean, modern accent palettes.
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

/// Holds all customizable preferences and persists them locally.
class AppSettingsController extends ChangeNotifier {
  static const String _kStudentName = 'sp_student_name';
  static const String _kExamName = 'sp_exam_name';
  static const String _kExamDateMs = 'sp_exam_date_ms';
  static const String _kTagline = 'sp_tagline';
  static const String _kDailyTargetMins = 'sp_daily_target_mins';
  static const String _kThemeModeIndex = 'sp_theme_mode_index';
  static const String _kAccentIndex = 'sp_accent_index';
  static const String _kCompactDensity = 'sp_compact_density';
  static const String _kShowHero = 'sp_show_hero';
  static const String _kShowWeeklyChart = 'sp_show_weekly_chart';
  static const String _kShowInsight = 'sp_show_insight';
  static const String _kShowSubjects = 'sp_show_subjects';

  String studentName = 'Student';
  String examName = 'Final Examination';
  DateTime examDate = DateTime.now().add(const Duration(days: 45));
  String tagline = 'Plan. Focus. Progress.';
  int dailyTargetMinutes = 240; // 4 hours default

  /// 0 = Light, 1 = Dark, 2 = AMOLED Pure Black
  int themeModeIndex = 0;

  /// Index into kAccentPresets (0..7)
  int accentColorIndex = 0;

  bool isCompactDensity = false;
  bool showHeroCountdown = true;
  bool showWeeklyChart = true;
  bool showInsightsBanner = true;
  bool showSubjectBreakdown = true;

  bool _isLoaded = false;
  bool get isLoaded => _isLoaded;

  AccentPreset get currentAccent =>
      kAccentPresets[accentColorIndex.clamp(0, kAccentPresets.length - 1)];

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

  int get daysUntilExam {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime target =
        DateTime(examDate.year, examDate.month, examDate.day);
    final int diff = target.difference(today).inDays;
    return diff < 0 ? 0 : diff;
  }

  /// Loads saved settings from device storage on app startup.
  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      studentName = prefs.getString(_kStudentName) ?? studentName;
      examName = prefs.getString(_kExamName) ?? examName;
      tagline = prefs.getString(_kTagline) ?? tagline;
      dailyTargetMinutes =
          prefs.getInt(_kDailyTargetMins) ?? dailyTargetMinutes;
      themeModeIndex =
          (prefs.getInt(_kThemeModeIndex) ?? themeModeIndex).clamp(0, 2);
      accentColorIndex = (prefs.getInt(_kAccentIndex) ?? accentColorIndex)
          .clamp(0, kAccentPresets.length - 1);
      isCompactDensity = prefs.getBool(_kCompactDensity) ?? isCompactDensity;
      showHeroCountdown = prefs.getBool(_kShowHero) ?? showHeroCountdown;
      showWeeklyChart = prefs.getBool(_kShowWeeklyChart) ?? showWeeklyChart;
      showInsightsBanner = prefs.getBool(_kShowInsight) ?? showInsightsBanner;
      showSubjectBreakdown =
          prefs.getBool(_kShowSubjects) ?? showSubjectBreakdown;

      final int? savedDateMs = prefs.getInt(_kExamDateMs);
      if (savedDateMs != null) {
        examDate = DateTime.fromMillisecondsSinceEpoch(savedDateMs);
      }
    } catch (_) {
      // Fall back safely to defaults if storage is unavailable.
    }
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kStudentName, studentName);
      await prefs.setString(_kExamName, examName);
      await prefs.setInt(_kExamDateMs, examDate.millisecondsSinceEpoch);
      await prefs.setString(_kTagline, tagline);
      await prefs.setInt(_kDailyTargetMins, dailyTargetMinutes);
      await prefs.setInt(_kThemeModeIndex, themeModeIndex);
      await prefs.setInt(_kAccentIndex, accentColorIndex);
      await prefs.setBool(_kCompactDensity, isCompactDensity);
      await prefs.setBool(_kShowHero, showHeroCountdown);
      await prefs.setBool(_kShowWeeklyChart, showWeeklyChart);
      await prefs.setBool(_kShowInsight, showInsightsBanner);
      await prefs.setBool(_kShowSubjects, showSubjectBreakdown);
    } catch (_) {
      // Ignore storage write errors gracefully.
    }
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
  }) {
    studentName = newName.trim().isEmpty ? 'Student' : newName.trim();
    examName = newExamName.trim().isEmpty
        ? 'Final Examination'
        : newExamName.trim();
    tagline =
        newTagline.trim().isEmpty ? 'Plan. Focus. Progress.' : newTagline.trim();
    notifyListeners();
    _save();
  }

  void setExamDate(DateTime date) {
    examDate = date;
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
    examName = 'Final Examination';
    examDate = DateTime.now().add(const Duration(days: 45));
    tagline = 'Plan. Focus. Progress.';
    dailyTargetMinutes = 240;
    themeModeIndex = 0;
    accentColorIndex = 0;
    isCompactDensity = false;
    showHeroCountdown = true;
    showWeeklyChart = true;
    showInsightsBanner = true;
    showSubjectBreakdown = true;
    notifyListeners();
    _save();
  }
}
