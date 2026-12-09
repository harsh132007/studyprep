import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InstalledAppItem {
  final String name;
  final String packageName;

  const InstalledAppItem({
    required this.name,
    required this.packageName,
  });

  factory InstalledAppItem.fromMap(Map<dynamic, dynamic> map) {
    return InstalledAppItem(
      name: (map['name'] ?? '').toString(),
      packageName: (map['packageName'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'packageName': packageName,
      };
}

class BlockedAttempt {
  final String packageName;
  final String appName;
  final int timestamp;

  const BlockedAttempt({
    required this.packageName,
    required this.appName,
    required this.timestamp,
  });

  factory BlockedAttempt.fromMap(Map<dynamic, dynamic> map) {
    return BlockedAttempt(
      packageName: (map['packageName'] ?? '').toString(),
      appName: (map['appName'] ?? '').toString(),
      timestamp:
          (map['timestamp'] is num) ? (map['timestamp'] as num).toInt() : 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'packageName': packageName,
        'appName': appName,
        'timestamp': timestamp,
      };
}

class FocusGuardStatus {
  final bool dndGranted;
  final bool overlayGranted;
  final bool usageStatsGranted;
  final bool accessibilityEnabled;
  final bool accessibilityConnected;
  final bool isActive;
  final bool passcodeLocked;
  final int endTimeMillis;
  final bool enableDnd;
  final bool enableBlocker;
  final int dndLevel;
  final int sessionBlockedCount;
  final List<BlockedAttempt> sessionBlockedLog;

  const FocusGuardStatus({
    required this.dndGranted,
    required this.overlayGranted,
    required this.usageStatsGranted,
    required this.accessibilityEnabled,
    required this.accessibilityConnected,
    required this.isActive,
    required this.passcodeLocked,
    required this.endTimeMillis,
    required this.enableDnd,
    required this.enableBlocker,
    required this.dndLevel,
    required this.sessionBlockedCount,
    required this.sessionBlockedLog,
  });

  bool get isBlockerReady =>
      (overlayGranted && usageStatsGranted) || accessibilityConnected;

  factory FocusGuardStatus.empty() => const FocusGuardStatus(
        dndGranted: false,
        overlayGranted: false,
        usageStatsGranted: false,
        accessibilityEnabled: false,
        accessibilityConnected: false,
        isActive: false,
        passcodeLocked: false,
        endTimeMillis: 0,
        enableDnd: true,
        enableBlocker: true,
        dndLevel: 0,
        sessionBlockedCount: 0,
        sessionBlockedLog: [],
      );

  factory FocusGuardStatus.fromMap(Map<dynamic, dynamic> map) {
    final rawLog = map['sessionBlockedLog'];
    final List<BlockedAttempt> parsedLog = [];
    if (rawLog is List) {
      for (final item in rawLog) {
        if (item is Map) {
          parsedLog.add(BlockedAttempt.fromMap(item));
        }
      }
    }
    return FocusGuardStatus(
      dndGranted: map['dndGranted'] == true,
      overlayGranted: map['overlayGranted'] == true,
      usageStatsGranted: map['usageStatsGranted'] == true,
      accessibilityEnabled: map['accessibilityEnabled'] == true,
      accessibilityConnected: map['accessibilityConnected'] == true,
      isActive: map['isActive'] == true,
      passcodeLocked: map['passcodeLocked'] == true,
      endTimeMillis: (map['endTimeMillis'] is num)
          ? (map['endTimeMillis'] as num).toInt()
          : 0,
      enableDnd: map['enableDnd'] != false,
      enableBlocker: map['enableBlocker'] != false,
      dndLevel:
          (map['dndLevel'] is num) ? (map['dndLevel'] as num).toInt() : 0,
      sessionBlockedCount: (map['sessionBlockedCount'] is num)
          ? (map['sessionBlockedCount'] as num).toInt()
          : 0,
      sessionBlockedLog: parsedLog,
    );
  }
}

class StudyFocusTarget {
  final String subject;
  final String chapter;
  final String topic;
  final int durationMinutes;
  final String? plannerTaskId;
  final String? subjectId;
  final String? chapterId;
  final String? topicId;

  const StudyFocusTarget({
    required this.subject,
    required this.chapter,
    required this.topic,
    required this.durationMinutes,
    this.plannerTaskId,
    this.subjectId,
    this.chapterId,
    this.topicId,
  });

  String get displayTitle {
    if (topic.trim().isNotEmpty) return topic.trim();
    if (chapter.trim().isNotEmpty) return chapter.trim();
    return subject.trim().isEmpty ? 'Focused Session' : subject.trim();
  }

  String get testChapterLabel {
    final String c = chapter.trim();
    final String t = topic.trim();
    if (c.isNotEmpty && t.isNotEmpty && c.toLowerCase() != t.toLowerCase()) {
      return '$c — $t';
    }
    if (t.isNotEmpty) return t;
    return c;
  }

  Map<String, dynamic> toJson() => {
        'subject': subject,
        'chapter': chapter,
        'topic': topic,
        'durationMinutes': durationMinutes,
        'plannerTaskId': plannerTaskId,
        'subjectId': subjectId,
        'chapterId': chapterId,
        'topicId': topicId,
      };

  factory StudyFocusTarget.fromJson(Map<String, dynamic> json) {
    return StudyFocusTarget(
      subject: (json['subject'] ?? '').toString(),
      chapter: (json['chapter'] ?? '').toString(),
      topic: (json['topic'] ?? '').toString(),
      durationMinutes: (json['durationMinutes'] is num)
          ? (json['durationMinutes'] as num).toInt().clamp(1, 240)
          : 45,
      plannerTaskId: json['plannerTaskId'] as String?,
      subjectId: json['subjectId'] as String?,
      chapterId: json['chapterId'] as String?,
      topicId: json['topicId'] as String?,
    );
  }
}

class StudyDoubtNote {
  final String id;
  final String text;
  final String contextTag;
  final int createdAtMillis;
  final bool isResolved;

  const StudyDoubtNote({
    required this.id,
    required this.text,
    required this.contextTag,
    required this.createdAtMillis,
    this.isResolved = false,
  });

  StudyDoubtNote copyWith({
    String? text,
    bool? isResolved,
  }) {
    return StudyDoubtNote(
      id: id,
      text: text ?? this.text,
      contextTag: contextTag,
      createdAtMillis: createdAtMillis,
      isResolved: isResolved ?? this.isResolved,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'contextTag': contextTag,
        'createdAtMillis': createdAtMillis,
        'isResolved': isResolved,
      };

  factory StudyDoubtNote.fromJson(Map<String, dynamic> json) {
    return StudyDoubtNote(
      id: (json['id'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
      contextTag: (json['contextTag'] ?? '').toString(),
      createdAtMillis: (json['createdAtMillis'] is num)
          ? (json['createdAtMillis'] as num).toInt()
          : 0,
      isResolved: json['isResolved'] == true,
    );
  }
}

class StudySessionRecord {
  final String id;
  final String tag;
  final int plannedMinutes;
  final int actualMinutes;
  final bool completed;
  final int blockedCount;
  final Map<String, int> blockedApps;
  final int startedAtMillis;
  final int endedAtMillis;

  const StudySessionRecord({
    required this.id,
    required this.tag,
    required this.plannedMinutes,
    required this.actualMinutes,
    required this.completed,
    required this.blockedCount,
    required this.blockedApps,
    required this.startedAtMillis,
    required this.endedAtMillis,
  });

  factory StudySessionRecord.fromJson(Map<String, dynamic> json) {
    final rawMap = json['blockedApps'];
    final Map<String, int> parsedApps = {};
    if (rawMap is Map) {
      rawMap.forEach((k, v) {
        if (v is num) parsedApps[k.toString()] = v.toInt();
      });
    }
    return StudySessionRecord(
      id: (json['id'] ?? '').toString(),
      tag: (json['tag'] ?? 'Deep Study').toString(),
      plannedMinutes: (json['plannedMinutes'] is num)
          ? (json['plannedMinutes'] as num).toInt()
          : 25,
      actualMinutes: (json['actualMinutes'] is num)
          ? (json['actualMinutes'] as num).toInt()
          : 0,
      completed: json['completed'] == true,
      blockedCount: (json['blockedCount'] is num)
          ? (json['blockedCount'] as num).toInt()
          : 0,
      blockedApps: parsedApps,
      startedAtMillis: (json['startedAtMillis'] is num)
          ? (json['startedAtMillis'] as num).toInt()
          : 0,
      endedAtMillis: (json['endedAtMillis'] is num)
          ? (json['endedAtMillis'] as num).toInt()
          : 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tag': tag,
        'plannedMinutes': plannedMinutes,
        'actualMinutes': actualMinutes,
        'completed': completed,
        'blockedCount': blockedCount,
        'blockedApps': blockedApps,
        'startedAtMillis': startedAtMillis,
        'endedAtMillis': endedAtMillis,
      };
}

class StudyModeConfig {
  final bool autoDnd;
  final int dndLevel;
  final bool enableAppBlocker;
  final bool strictHoldToExit;
  final bool keepScreenOn;
  final bool playCompletionChime;
  final int ambientSoundMode;
  final bool pomodoroMode;
  final int focusMinutes;
  final int breakMinutes;
  final int pomodoroCycles;
  final bool unlockDuringBreak;
  final String lastTag;
  final List<String> allowedPackages;
  final Map<String, String> allowedAppNames;

  const StudyModeConfig({
    this.autoDnd = true,
    this.dndLevel = 0,
    this.enableAppBlocker = true,
    this.strictHoldToExit = true,
    this.keepScreenOn = true,
    this.playCompletionChime = true,
    this.ambientSoundMode = 0,
    this.pomodoroMode = false,
    this.focusMinutes = 45,
    this.breakMinutes = 10,
    this.pomodoroCycles = 3,
    this.unlockDuringBreak = true,
    this.lastTag = 'Deep Focus',
    this.allowedPackages = const [],
    this.allowedAppNames = const {},
  });

  StudyModeConfig copyWith({
    bool? autoDnd,
    int? dndLevel,
    bool? enableAppBlocker,
    bool? strictHoldToExit,
    bool? keepScreenOn,
    bool? playCompletionChime,
    int? ambientSoundMode,
    bool? pomodoroMode,
    int? focusMinutes,
    int? breakMinutes,
    int? pomodoroCycles,
    bool? unlockDuringBreak,
    String? lastTag,
    List<String>? allowedPackages,
    Map<String, String>? allowedAppNames,
  }) {
    return StudyModeConfig(
      autoDnd: autoDnd ?? this.autoDnd,
      dndLevel: dndLevel ?? this.dndLevel,
      enableAppBlocker: enableAppBlocker ?? this.enableAppBlocker,
      strictHoldToExit: strictHoldToExit ?? this.strictHoldToExit,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      playCompletionChime: playCompletionChime ?? this.playCompletionChime,
      ambientSoundMode: ambientSoundMode ?? this.ambientSoundMode,
      pomodoroMode: pomodoroMode ?? this.pomodoroMode,
      focusMinutes: focusMinutes ?? this.focusMinutes,
      breakMinutes: breakMinutes ?? this.breakMinutes,
      pomodoroCycles: pomodoroCycles ?? this.pomodoroCycles,
      unlockDuringBreak: unlockDuringBreak ?? this.unlockDuringBreak,
      lastTag: lastTag ?? this.lastTag,
      allowedPackages: allowedPackages ?? this.allowedPackages,
      allowedAppNames: allowedAppNames ?? this.allowedAppNames,
    );
  }

  Map<String, dynamic> toJson() => {
        'autoDnd': autoDnd,
        'dndLevel': dndLevel,
        'enableAppBlocker': enableAppBlocker,
        'strictHoldToExit': strictHoldToExit,
        'keepScreenOn': keepScreenOn,
        'playCompletionChime': playCompletionChime,
        'ambientSoundMode': ambientSoundMode,
        'pomodoroMode': pomodoroMode,
        'focusMinutes': focusMinutes,
        'breakMinutes': breakMinutes,
        'pomodoroCycles': pomodoroCycles,
        'unlockDuringBreak': unlockDuringBreak,
        'lastTag': lastTag,
        'allowedPackages': allowedPackages,
        'allowedAppNames': allowedAppNames,
      };

  factory StudyModeConfig.fromJson(Map<String, dynamic> json) {
    final pkgs = <String>[];
    if (json['allowedPackages'] is List) {
      for (final p in json['allowedPackages']) {
        pkgs.add(p.toString());
      }
    }
    final names = <String, String>{};
    if (json['allowedAppNames'] is Map) {
      (json['allowedAppNames'] as Map).forEach((k, v) {
        names[k.toString()] = v.toString();
      });
    }
    return StudyModeConfig(
      autoDnd: json['autoDnd'] != false,
      dndLevel:
          (json['dndLevel'] is num) ? (json['dndLevel'] as num).toInt() : 0,
      enableAppBlocker: json['enableAppBlocker'] != false,
      strictHoldToExit: json['strictHoldToExit'] != false,
      keepScreenOn: json['keepScreenOn'] != false,
      playCompletionChime: json['playCompletionChime'] != false,
      ambientSoundMode: (json['ambientSoundMode'] is num)
          ? (json['ambientSoundMode'] as num).toInt().clamp(0, 3)
          : 0,
      pomodoroMode: json['pomodoroMode'] == true,
      focusMinutes: (json['focusMinutes'] is num)
          ? (json['focusMinutes'] as num).toInt()
          : 45,
      breakMinutes: (json['breakMinutes'] is num)
          ? (json['breakMinutes'] as num).toInt()
          : 10,
      pomodoroCycles: (json['pomodoroCycles'] is num)
          ? (json['pomodoroCycles'] as num).toInt()
          : 3,
      unlockDuringBreak: json['unlockDuringBreak'] != false,
      lastTag: (json['lastTag'] ?? 'Deep Focus').toString(),
      allowedPackages: pkgs,
      allowedAppNames: names,
    );
  }
}

class FocusSessionController extends ChangeNotifier {
  FocusSessionController._();
  static final FocusSessionController instance = FocusSessionController._();

  static const String _doubtsKey = 'studyprep_doubt_notes_v1';

  bool _loaded = false;
  bool _isStudyLocked = false;
  List<StudySessionRecord> _history = [];
  List<StudyDoubtNote> _doubts = [];
  StudyFocusTarget? _pendingTarget;

  bool get isStudyLocked => _isStudyLocked;
  List<StudySessionRecord> get history => List.unmodifiable(_history);
  List<StudyDoubtNote> get doubts => List.unmodifiable(_doubts);
  int get unresolvedDoubtsCount => _doubts.where((d) => !d.isResolved).length;
  StudyFocusTarget? get pendingTarget => _pendingTarget;

  void setStudyLocked(bool locked) {
    if (_isStudyLocked == locked) return;
    _isStudyLocked = locked;
    notifyListeners();
  }

  Future<void> ensureLoaded({bool forceReload = false}) async {
    if (_loaded && !forceReload) return;
    _history = await FocusGuardService.loadHistory();
    await _loadDoubts();
    final status = await FocusGuardService.getStatus();
    _isStudyLocked = status.isActive;
    _loaded = true;
    notifyListeners();
  }

  Future<void> _loadDoubts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_doubtsKey);
      if (raw == null || raw.isEmpty) {
        _doubts = [];
        return;
      }
      final decoded = jsonDecode(raw) as List<dynamic>;
      _doubts = decoded
          .whereType<Map<String, dynamic>>()
          .map(StudyDoubtNote.fromJson)
          .toList();
    } catch (_) {
      _doubts = [];
    }
  }

  Future<void> _saveDoubts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _doubtsKey,
        jsonEncode(_doubts.take(150).map((d) => d.toJson()).toList()),
      );
    } catch (_) {}
  }

  void setPendingTarget(StudyFocusTarget? target) {
    _pendingTarget = target;
    notifyListeners();
  }

  void clearPendingTarget() {
    if (_pendingTarget == null) return;
    _pendingTarget = null;
    notifyListeners();
  }

  Future<void> addSessionRecord(StudySessionRecord record) async {
    await ensureLoaded();
    _history = [record, ..._history].take(200).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      FocusGuardService.historyStorageKey,
      jsonEncode(_history.map((e) => e.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<StudyDoubtNote> addDoubt(
    String text, {
    String contextTag = '',
  }) async {
    await ensureLoaded();
    final now = DateTime.now().millisecondsSinceEpoch;
    final note = StudyDoubtNote(
      id: 'dbt_$now',
      text: text.trim(),
      contextTag: contextTag.trim(),
      createdAtMillis: now,
      isResolved: false,
    );
    _doubts = [note, ..._doubts];
    await _saveDoubts();
    notifyListeners();
    return note;
  }

  Future<void> toggleDoubtResolved(String id) async {
    await ensureLoaded();
    _doubts = _doubts
        .map((d) => d.id == id ? d.copyWith(isResolved: !d.isResolved) : d)
        .toList();
    await _saveDoubts();
    notifyListeners();
  }

  Future<void> deleteDoubt(String id) async {
    await ensureLoaded();
    _doubts = _doubts.where((d) => d.id != id).toList();
    await _saveDoubts();
    notifyListeners();
  }

  List<StudyDoubtNote> doubtsCreatedSince(int startMillis) {
    if (startMillis <= 0) return [];
    return _doubts.where((d) => d.createdAtMillis >= startMillis).toList();
  }
}

class FocusGuardService {
  static const MethodChannel _channel =
      MethodChannel('com.example.studyprep/focus_guard');

  static const String _configKey = 'studyprep_study_mode_config_v1';
  static const String historyStorageKey = 'studyprep_focus_sessions_v1';
  static const String _activeMetaKey = 'studyprep_active_session_meta_v1';

  static Future<FocusGuardStatus> getStatus() async {
    try {
      final result = await _channel.invokeMethod<dynamic>('getStatus');
      if (result is Map) {
        return FocusGuardStatus.fromMap(result);
      }
    } catch (_) {}
    return FocusGuardStatus.empty();
  }

  static Future<void> openDndSettings() async {
    try {
      await _channel.invokeMethod('openDndSettings');
    } catch (_) {}
  }

  static Future<void> openOverlaySettings() async {
    try {
      await _channel.invokeMethod('openOverlaySettings');
    } catch (_) {}
  }

  static Future<void> openUsageAccessSettings() async {
    try {
      await _channel.invokeMethod('openUsageAccessSettings');
    } catch (_) {}
  }

  static Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod('openAccessibilitySettings');
    } catch (_) {}
  }

  static Future<void> openAppInfoSettings() async {
    try {
      await _channel.invokeMethod('openAppInfoSettings');
    } catch (_) {}
  }

  static Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod('setKeepScreenOn', {'enabled': enabled});
    } catch (_) {}
  }

  static Future<void> playCompletionChime() async {
    try {
      await _channel.invokeMethod('playCompletionChime');
    } catch (_) {}
  }

  static Future<void> startAmbientSound(int mode) async {
    try {
      await _channel.invokeMethod('startAmbientSound', {'mode': mode});
    } catch (_) {}
  }

  static Future<void> stopAmbientSound() async {
    try {
      await _channel.invokeMethod('stopAmbientSound');
    } catch (_) {}
  }

  static Future<List<InstalledAppItem>> getInstalledApps() async {
    try {
      final result = await _channel.invokeMethod<dynamic>('getInstalledApps');
      if (result is List) {
        return result
            .whereType<Map>()
            .map((m) => InstalledAppItem.fromMap(m))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<bool> startFocusGuard({
    required int endTimeMillis,
    required bool enableDnd,
    required int dndLevel,
    required bool enableBlocker,
    required List<String> allowedPackages,
    bool passcodeLocked = true,
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('startFocusGuard', {
        'endTimeMillis': endTimeMillis,
        'enableDnd': enableDnd,
        'dndLevel': dndLevel,
        'enableBlocker': enableBlocker,
        'allowedPackages': allowedPackages,
        'passcodeLocked': passcodeLocked,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> stopFocusGuard() async {
    try {
      final result = await _channel.invokeMethod<dynamic>('stopFocusGuard');
      if (result is Map) {
        final rawLog = result['sessionBlockedLog'];
        final List<BlockedAttempt> parsedLog = [];
        if (rawLog is List) {
          for (final item in rawLog) {
            if (item is Map) parsedLog.add(BlockedAttempt.fromMap(item));
          }
        }
        return {
          'sessionBlockedCount': (result['sessionBlockedCount'] is num)
              ? (result['sessionBlockedCount'] as num).toInt()
              : 0,
          'sessionBlockedLog': parsedLog,
        };
      }
    } catch (_) {}
    return {
      'sessionBlockedCount': 0,
      'sessionBlockedLog': <BlockedAttempt>[],
    };
  }

  static Future<bool> launchApp(String packageName) async {
    try {
      final ok = await _channel.invokeMethod<bool>('launchApp', {
        'packageName': packageName,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<StudyModeConfig> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_configKey);
    if (raw == null || raw.isEmpty) return const StudyModeConfig();
    try {
      return StudyModeConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const StudyModeConfig();
    }
  }

  static Future<void> saveConfig(StudyModeConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_configKey, jsonEncode(config.toJson()));
  }

  static Future<List<StudySessionRecord>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(historyStorageKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(StudySessionRecord.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveSessionRecord(StudySessionRecord record) async {
    await FocusSessionController.instance.addSessionRecord(record);
  }

  static Future<void> saveActiveSessionMeta(Map<String, dynamic>? meta) async {
    final prefs = await SharedPreferences.getInstance();
    if (meta == null) {
      await prefs.remove(_activeMetaKey);
    } else {
      await prefs.setString(_activeMetaKey, jsonEncode(meta));
    }
  }

  static Future<Map<String, dynamic>?> loadActiveSessionMeta() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_activeMetaKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }
}
