import 'dart:convert';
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
    required this.endTimeMillis,
    required this.enableDnd,
    required this.enableBlocker,
    required this.dndLevel,
    required this.sessionBlockedCount,
    required this.sessionBlockedLog,
  });

  /// True when our primary HyperOS-proof blocker engine (Overlay + Usage Access)
  /// OR live Accessibility is armed and ready.
  bool get isBlockerReady =>
      (overlayGranted && usageStatsGranted) || accessibilityConnected;

  factory FocusGuardStatus.empty() => const FocusGuardStatus(
        dndGranted: false,
        overlayGranted: false,
        usageStatsGranted: false,
        accessibilityEnabled: false,
        accessibilityConnected: false,
        isActive: false,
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
  final int dndLevel; // 0 = Alarms Only, 1 = Priority Only, 2 = Total Silence
  final bool enableAppBlocker;
  final bool strictHoldToExit;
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

class FocusGuardService {
  static const MethodChannel _channel =
      MethodChannel('com.example.studyprep/focus_guard');

  static const String _configKey = 'studyprep_study_mode_config_v1';
  static const String _historyKey = 'studyprep_focus_sessions_v1';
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
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('startFocusGuard', {
        'endTimeMillis': endTimeMillis,
        'enableDnd': enableDnd,
        'dndLevel': dndLevel,
        'enableBlocker': enableBlocker,
        'allowedPackages': allowedPackages,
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

  // --- Persistent Config & Analytics Storage ---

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
    final raw = prefs.getString(_historyKey);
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
    final existing = await loadHistory();
    existing.insert(0, record);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _historyKey,
      jsonEncode(existing.take(200).map((e) => e.toJson()).toList()),
    );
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
