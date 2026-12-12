import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:studyprep/models/assessment_models.dart';
import 'package:studyprep/models/planner_models.dart';
import 'package:studyprep/models/syllabus_models.dart';
import 'package:studyprep/services/focus_guard_service.dart';
import 'package:studyprep/theme/app_theme.dart';
import 'package:studyprep/widgets/study_animations.dart';
import 'post_study_test_screen.dart';

class StudyModeScreen extends StatefulWidget {
  final SyllabusController? syllabus;
  final PlannerController? planner;

  const StudyModeScreen({
    super.key,
    this.syllabus,
    this.planner,
  });

  @override
  State<StudyModeScreen> createState() => _StudyModeScreenState();
}

class _StudyModeScreenState extends State<StudyModeScreen>
    with WidgetsBindingObserver {
  final FocusSessionController _sessionStore = FocusSessionController.instance;
  final TextEditingController _doubtController = TextEditingController();

  FocusGuardStatus _status = FocusGuardStatus.empty();
  StudyModeConfig _config = const StudyModeConfig();
  List<InstalledAppItem> _installedApps = [];
  bool _loading = true;
  bool _loadingApps = false;
  bool _showGuardDetails = false;

  StudyFocusTarget? _linkedTarget;

  Timer? _tickTimer;
  int _sessionStartMillis = 0;
  int _plannedMinutes = 45;
  int _currentCycle = 1;
  bool _isBreakPhase = false;
  int _breakEndMillis = 0;
  String _activeTag = 'Deep Focus';

  String _activeSessionPasscode = '';
  int _wrongPasscodeAttempts = 0;

  final List<String> _quickTags = const [
    'Deep Focus',
    'Mathematics',
    'Physics',
    'Chemistry',
    'Revision',
    'Mock Test',
    'Coding',
  ];

  static const List<({int mode, String label, String sub, IconData icon, Color tint})>
      _ambientOptions = [
    (
      mode: 0,
      label: 'Silent',
      sub: 'Pure quiet',
      icon: Icons.volume_off_rounded,
      tint: Color(0xFF64748B),
    ),
    (
      mode: 1,
      label: 'Soft Rain',
      sub: 'Calm drops',
      icon: Icons.water_drop_rounded,
      tint: Color(0xFF0EA5E9),
    ),
    (
      mode: 2,
      label: 'Brown Noise',
      sub: 'Deep mask',
      icon: Icons.waves_rounded,
      tint: Color(0xFF8B5CF6),
    ),
    (
      mode: 3,
      label: 'Library Hum',
      sub: 'Study hall',
      icon: Icons.local_library_rounded,
      tint: Color(0xFF10B981),
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionStore.addListener(_onSessionStoreChanged);
    _initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionStore.removeListener(_onSessionStoreChanged);
    _tickTimer?.cancel();
    _doubtController.dispose();
    FocusGuardService.setKeepScreenOn(false);
    FocusGuardService.stopAmbientSound();
    super.dispose();
  }

  void _onSessionStoreChanged() {
    if (!mounted) return;
    if (_sessionStore.pendingTarget != null &&
        !_status.isActive &&
        !_isBreakPhase) {
      _consumeIncomingTarget();
    } else {
      setState(() {});
    }
  }

  void _consumeIncomingTarget() {
    final StudyFocusTarget? incoming = _sessionStore.pendingTarget;
    if (incoming == null) return;
    _sessionStore.clearPendingTarget();
    final int mins = incoming.durationMinutes.clamp(1, 240);
    final String subj = incoming.subject.trim().isEmpty
        ? 'Deep Focus'
        : incoming.subject.trim();
    setState(() {
      _linkedTarget = incoming;
      _activeTag = subj;
      _config = _config.copyWith(focusMinutes: mins, lastTag: subj);
    });
    FocusGuardService.saveConfig(_config);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncNativeStatus();
    }
  }

  Future<void> _initialize() async {
    await _sessionStore.ensureLoaded();
    final config = await FocusGuardService.loadConfig();
    final status = await FocusGuardService.getStatus();
    final activeMeta = await FocusGuardService.loadActiveSessionMeta();

    if (!mounted) return;
    setState(() {
      _config = config;
      _status = status;
      _activeTag = config.lastTag;
      _loading = false;
    });

    if (activeMeta != null) {
      _sessionStartMillis = (activeMeta['startMillis'] as num?)?.toInt() ?? 0;
      _plannedMinutes = (activeMeta['plannedMinutes'] as num?)?.toInt() ??
          config.focusMinutes;
      _currentCycle = (activeMeta['currentCycle'] as num?)?.toInt() ?? 1;
      _activeTag = (activeMeta['tag'] ?? config.lastTag).toString();
      _activeSessionPasscode = (activeMeta['sessionPasscode'] ?? '').toString();
      if (activeMeta['linkedTarget'] is Map) {
        _linkedTarget = StudyFocusTarget.fromJson(
          Map<String, dynamic>.from(activeMeta['linkedTarget'] as Map),
        );
      }

      if (status.isActive) {
        _sessionStore.setStudyLocked(true);
        FocusGuardService.setKeepScreenOn(config.keepScreenOn);
        if (config.ambientSoundMode > 0) {
          FocusGuardService.startAmbientSound(config.ambientSoundMode);
        }
        _startTickLoop();
      } else {
        await _finalizeAutoCompletedSession(activeMeta, status);
      }
    } else if (status.isActive) {
      _sessionStartMillis = DateTime.now().millisecondsSinceEpoch;
      _plannedMinutes = config.focusMinutes;
      _sessionStore.setStudyLocked(true);
      FocusGuardService.setKeepScreenOn(config.keepScreenOn);
      _startTickLoop();
    } else {
      _sessionStore.setStudyLocked(false);
      if (_sessionStore.pendingTarget != null) {
        _consumeIncomingTarget();
      }
    }
  }

  Future<void> _syncNativeStatus() async {
    final status = await FocusGuardService.getStatus();
    final activeMeta = await FocusGuardService.loadActiveSessionMeta();
    if (!mounted) return;

    setState(() {
      _status = status;
    });

    if (!status.isActive && activeMeta != null && !_isBreakPhase) {
      await _finalizeAutoCompletedSession(activeMeta, status);
    }
  }

  Future<void> _finalizeAutoCompletedSession(
    Map<String, dynamic> meta,
    FocusGuardStatus status,
  ) async {
    _tickTimer?.cancel();
    _sessionStore.setStudyLocked(false);
    FocusGuardService.setKeepScreenOn(false);
    FocusGuardService.stopAmbientSound();
    if (_config.playCompletionChime) {
      FocusGuardService.playCompletionChime();
    }
    await FocusGuardService.saveActiveSessionMeta(null);

    final startMs = (meta['startMillis'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    final plannedMins =
        (meta['plannedMinutes'] as num?)?.toInt() ?? _config.focusMinutes;
    final tag = (meta['tag'] ?? 'Deep Focus').toString();
    final StudyFocusTarget? finishedTarget = meta['linkedTarget'] is Map
        ? StudyFocusTarget.fromJson(
            Map<String, dynamic>.from(meta['linkedTarget'] as Map),
          )
        : _linkedTarget;

    final blockedMap = _aggregateBlockedApps(status.sessionBlockedLog);

    final record = StudySessionRecord(
      id: 'sess_$startMs',
      tag: tag,
      plannedMinutes: plannedMins,
      actualMinutes: plannedMins,
      completed: true,
      blockedCount: status.sessionBlockedCount,
      blockedApps: blockedMap,
      startedAtMillis: startMs,
      endedAtMillis: DateTime.now().millisecondsSinceEpoch,
    );

    await FocusGuardService.saveSessionRecord(record);

    if (!mounted) return;
    setState(() {
      _isBreakPhase = false;
      _linkedTarget = null;
      _activeSessionPasscode = '';
      _wrongPasscodeAttempts = 0;
    });

    await _launchPostStudyFlow(
      record: record,
      target: finishedTarget,
      sessionStartMillis: startMs,
    );
  }

  Map<String, int> _aggregateBlockedApps(List<BlockedAttempt> log) {
    final Map<String, int> counts = {};
    for (final attempt in log) {
      counts[attempt.appName] = (counts[attempt.appName] ?? 0) + 1;
    }
    return counts;
  }

  Future<void> _updateConfig(StudyModeConfig updated) async {
    setState(() {
      _config = updated;
    });
    await FocusGuardService.saveConfig(updated);
    if (_status.isActive && !_isBreakPhase) {
      FocusGuardService.setKeepScreenOn(updated.keepScreenOn);
      if (updated.ambientSoundMode > 0) {
        FocusGuardService.startAmbientSound(updated.ambientSoundMode);
      } else {
        FocusGuardService.stopAmbientSound();
      }
    }
  }

  void _startTickLoop() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted) return;

      if (_isBreakPhase) {
        final remaining =
            _breakEndMillis - DateTime.now().millisecondsSinceEpoch;
        if (remaining <= 0) {
          if (_config.playCompletionChime) {
            FocusGuardService.playCompletionChime();
          }
          setState(() {
            _isBreakPhase = false;
            _currentCycle += 1;
          });
          await _startStudySession(isNextCycle: true);
        } else {
          setState(() {});
        }
        return;
      }

      if (_status.isActive) {
        final now = DateTime.now().millisecondsSinceEpoch;
        if (_status.endTimeMillis > 0 && now >= _status.endTimeMillis) {
          await _handleTimerNaturallyEnded();
        } else {
          if ((now ~/ 1000) % 3 == 0) {
            final fresh = await FocusGuardService.getStatus();
            if (mounted) {
              setState(() => _status = fresh);
            }
          } else {
            setState(() {});
          }
        }
      }
    });
  }

  Future<String?> _showCreateSessionPasscodeDialog() async {
    final TextEditingController passCtrl = TextEditingController();
    final TextEditingController confirmCtrl = TextEditingController();
    bool obscurePass = true;
    String? errMsg;

    final String? createdPasscode = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final Color primary = Theme.of(ctx).colorScheme.primary;
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.lock_rounded, color: primary, size: 22),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Set New Study Passcode',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Create a new passcode for this session. Study Mode will stay locked and cannot be ended or minimized without entering this passcode (until the timer finishes).',
                      style: TextStyle(fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: passCtrl,
                      autofocus: true,
                      obscureText: obscurePass,
                      keyboardType: TextInputType.visiblePassword,
                      decoration: InputDecoration(
                        labelText: 'New Passcode (min 4 characters)',
                        hintText: 'e.g., 4829 or focus2026',
                        prefixIcon: const Icon(Icons.pin_rounded),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscurePass
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                          ),
                          onPressed: () => setDialogState(
                              () => obscurePass = !obscurePass),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmCtrl,
                      obscureText: obscurePass,
                      keyboardType: TextInputType.visiblePassword,
                      decoration: const InputDecoration(
                        labelText: 'Confirm New Passcode',
                        hintText: 'Re-enter passcode',
                        prefixIcon: Icon(Icons.verified_user_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.tips_and_updates_rounded, size: 17),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Pro Tip: Ask a parent or friend to type this passcode for unbreakable focus! Study Mode still unlocks automatically at 00:00.',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (errMsg != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errMsg!,
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, null),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: () {
                  final String p1 = passCtrl.text.trim();
                  final String p2 = confirmCtrl.text.trim();
                  if (p1.length < 4) {
                    setDialogState(() {
                      errMsg = 'Passcode must be at least 4 characters long.';
                    });
                    return;
                  }
                  if (p1 != p2) {
                    setDialogState(() {
                      errMsg = 'Passcodes do not match. Please check again.';
                    });
                    return;
                  }
                  Navigator.pop(ctx, p1);
                },
                icon: const Icon(Icons.lock_rounded, size: 18),
                label: const Text('Lock & Start Study'),
              ),
            ],
          );
        },
      ),
    );

    passCtrl.dispose();
    confirmCtrl.dispose();
    return createdPasscode;
  }

  Future<void> _requestPasscodeToUnlockAndStop() async {
    final TextEditingController inputCtrl = TextEditingController();
    bool obscure = true;
    String? errMsg;

    final bool? unlocked = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: const Row(
              children: [
                Icon(Icons.lock_open_rounded, color: Colors.red),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Enter Passcode to Unlock',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Study Mode cannot be ended or minimized without the session passcode you set when entering.',
                    style: TextStyle(fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: inputCtrl,
                    autofocus: true,
                    obscureText: obscure,
                    keyboardType: TextInputType.visiblePassword,
                    decoration: InputDecoration(
                      labelText: 'Session Passcode',
                      prefixIcon: const Icon(Icons.key_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscure
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                        ),
                        onPressed: () =>
                            setDialogState(() => obscure = !obscure),
                      ),
                    ),
                  ),
                  if (errMsg != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        errMsg!,
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Stay Focused'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () {
                  final String attempt = inputCtrl.text.trim();
                  if (_activeSessionPasscode.isNotEmpty &&
                      attempt == _activeSessionPasscode) {
                    Navigator.pop(ctx, true);
                  } else {
                    setState(() => _wrongPasscodeAttempts += 1);
                    setDialogState(() {
                      errMsg =
                          'Incorrect passcode! Stay focused — unlock blocked (Attempt #$_wrongPasscodeAttempts).';
                    });
                    inputCtrl.clear();
                  }
                },
                icon: const Icon(Icons.lock_open_rounded, size: 18),
                label: const Text('Unlock & End'),
              ),
            ],
          );
        },
      ),
    );

    inputCtrl.dispose();
    if (unlocked == true) {
      await _stopSessionEarly();
    }
  }

  Future<void> _startStudySession({bool isNextCycle = false}) async {
    final freshStatus = await FocusGuardService.getStatus();
    if (!mounted) return;
    setState(() => _status = freshStatus);

    String sessionPasscode = _activeSessionPasscode;

    if (!isNextCycle) {
      final missingDnd = _config.autoDnd && !freshStatus.dndGranted;
      final missingOverlay = !freshStatus.overlayGranted;
      final missingUsage = !freshStatus.usageStatsGranted;

      if (missingDnd || missingOverlay || missingUsage) {
        final proceed = await _showPermissionsRequiredDialog(
          missingDnd: missingDnd,
          missingOverlay: missingOverlay,
          missingUsage: missingUsage,
        );
        if (!proceed) return;
      }

      final String? newPasscode = await _showCreateSessionPasscodeDialog();
      if (newPasscode == null || newPasscode.isEmpty || !mounted) return;
      sessionPasscode = newPasscode;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final durationMs = _config.focusMinutes * 60 * 1000;
    final endTimeMillis = now + durationMs;

    await FocusGuardService.startFocusGuard(
      endTimeMillis: endTimeMillis,
      enableDnd: _config.autoDnd,
      dndLevel: _config.dndLevel,
      enableBlocker: true,
      allowedPackages: _config.allowedPackages,
      passcodeLocked: true,
    );

    _sessionStore.setStudyLocked(true);
    FocusGuardService.setKeepScreenOn(_config.keepScreenOn);
    if (_config.ambientSoundMode > 0) {
      FocusGuardService.startAmbientSound(_config.ambientSoundMode);
    }

    final cycle = isNextCycle ? _currentCycle : 1;
    await FocusGuardService.saveActiveSessionMeta({
      'startMillis': now,
      'plannedMinutes': _config.focusMinutes,
      'currentCycle': cycle,
      'tag': _activeTag,
      'sessionPasscode': sessionPasscode,
      if (_linkedTarget != null) 'linkedTarget': _linkedTarget!.toJson(),
    });

    final updatedStatus = await FocusGuardService.getStatus();
    if (!mounted) return;

    setState(() {
      _status = updatedStatus;
      _sessionStartMillis = now;
      _plannedMinutes = _config.focusMinutes;
      _currentCycle = cycle;
      _isBreakPhase = false;
      _activeSessionPasscode = sessionPasscode;
      _wrongPasscodeAttempts = 0;
    });

    _startTickLoop();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _linkedTarget != null
              ? '🔒 Passcode Locked for "${_linkedTarget!.displayTitle}" until ${_formatClockTime(endTimeMillis)}.'
              : '🔒 Passcode Locked! Study Mode cannot be ended or minimized without your passcode until ${_formatClockTime(endTimeMillis)}.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleTimerNaturallyEnded() async {
    _tickTimer?.cancel();
    FocusGuardService.setKeepScreenOn(false);
    FocusGuardService.stopAmbientSound();
    if (_config.playCompletionChime) {
      FocusGuardService.playCompletionChime();
    }

    final stopData = await FocusGuardService.stopFocusGuard();
    await FocusGuardService.saveActiveSessionMeta(null);

    final blockedCount = (stopData['sessionBlockedCount'] as int?) ?? 0;
    final blockedLog =
        (stopData['sessionBlockedLog'] as List<BlockedAttempt>?) ?? [];
    final StudyFocusTarget? finishedTarget = _linkedTarget;
    final int startMs = _sessionStartMillis;

    final record = StudySessionRecord(
      id: 'sess_${DateTime.now().millisecondsSinceEpoch}',
      tag: _activeTag,
      plannedMinutes: _plannedMinutes,
      actualMinutes: _plannedMinutes,
      completed: true,
      blockedCount: blockedCount,
      blockedApps: _aggregateBlockedApps(blockedLog),
      startedAtMillis: startMs,
      endedAtMillis: DateTime.now().millisecondsSinceEpoch,
    );

    await FocusGuardService.saveSessionRecord(record);
    final freshStatus = await FocusGuardService.getStatus();

    if (!mounted) return;
    setState(() {
      _status = freshStatus;
    });

    if (_config.pomodoroMode && _currentCycle < _config.pomodoroCycles) {
      setState(() {
        _isBreakPhase = true;
        _breakEndMillis = DateTime.now().millisecondsSinceEpoch +
            (_config.breakMinutes * 60 * 1000);
      });
      if (!_config.unlockDuringBreak) {
        await FocusGuardService.startFocusGuard(
          endTimeMillis: _breakEndMillis,
          enableDnd: _config.autoDnd,
          dndLevel: _config.dndLevel,
          enableBlocker: true,
          allowedPackages: _config.allowedPackages,
          passcodeLocked: true,
        );
      }
      _startTickLoop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cycle $_currentCycle complete! Enjoy a ${_config.breakMinutes}m break.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      _sessionStore.setStudyLocked(false);
      setState(() {
        _linkedTarget = null;
        _activeSessionPasscode = '';
        _wrongPasscodeAttempts = 0;
      });
      await _launchPostStudyFlow(
        record: record,
        target: finishedTarget,
        sessionStartMillis: startMs,
      );
    }
  }

  Future<void> _launchPostStudyFlow({
    required StudySessionRecord record,
    required StudyFocusTarget? target,
    required int sessionStartMillis,
  }) async {
    final String prefillSubject =
        (target != null && target.subject.trim().isNotEmpty)
            ? target.subject.trim()
            : (record.tag == 'Deep Focus' ? '' : record.tag);
    final String prefillTopic = target?.testChapterLabel ?? '';

    final AssessmentReport? report = await PostStudyTestScreen.launch(
      context,
      studiedMinutes: record.actualMinutes,
      initialSubject: prefillSubject,
      initialTopic: prefillTopic,
      triggeredFromStudyEnd: true,
    );

    if (!mounted) return;

    final List<StudyDoubtNote> sessionDoubts =
        _sessionStore.doubtsCreatedSince(sessionStartMillis);

    if ((report != null && target != null) || sessionDoubts.isNotEmpty) {
      await _showSmartPostSessionSyncDialog(
        report: report,
        target: target,
        sessionDoubts: sessionDoubts,
      );
    }
  }

  Future<void> _showSmartPostSessionSyncDialog({
    required AssessmentReport? report,
    required StudyFocusTarget? target,
    required List<StudyDoubtNote> sessionDoubts,
  }) async {
    final double? rating = report?.ratingOutOf10;
    final bool strongScore = rating != null && rating >= 7.5;
    final bool weakScore = rating != null && rating < 6.5;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              strongScore
                  ? Icons.verified_rounded
                  : (weakScore ? Icons.flag_rounded : Icons.sync_rounded),
              color: strongScore
                  ? Colors.green
                  : (weakScore ? Colors.deepOrange : Colors.indigo),
            ),
            const SizedBox(width: 10),
            const Expanded(child: Text('Smart Study Sync')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (report != null && target != null) ...[
                Text(
                  'You scored ${report.ratingOutOf10.toStringAsFixed(1)}/10 on "${target.displayTitle}".',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strongScore
                      ? 'Great mastery! Want to automatically mark this task & topic Completed?'
                      : (weakScore
                          ? 'This topic needs reinforcement. Want to flag it Weak and schedule a 30m revision block for tomorrow?'
                          : 'Solid progress! Choose whether to mark it Completed or add a 30m revision tomorrow.'),
                  style: const TextStyle(fontSize: 13),
                ),
              ],
              if (sessionDoubts.isNotEmpty) ...[
                if (report != null && target != null) const Divider(height: 22),
                Text(
                  'Doubts Captured During Session (${sessionDoubts.length}):',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                ...sessionDoubts.map(
                  (d) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('• ',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        Expanded(
                          child:
                              Text(d.text, style: const TextStyle(fontSize: 13)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          if (report != null && target != null && !strongScore)
            OutlinedButton.icon(
              onPressed: () {
                _flagWeakAndScheduleRevision(target, report);
                Navigator.pop(ctx);
              },
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: const Text('Flag Weak + Revise Tomorrow'),
            ),
          if (report != null && target != null && !weakScore)
            FilledButton.icon(
              onPressed: () {
                _markTargetCompleted(target);
                Navigator.pop(ctx);
              },
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('Mark Completed'),
            ),
        ],
      ),
    );
  }

  void _markTargetCompleted(StudyFocusTarget target) {
    final PlannerController? pl = widget.planner;
    final SyllabusController? syl = widget.syllabus;

    bool markedPlanner = false;
    if (pl != null && target.plannerTaskId != null) {
      for (final PlannedTask t in pl.tasks) {
        if (t.id == target.plannerTaskId && !t.isCompleted) {
          pl.toggleTaskCompletion(t.id, syllabus: syl);
          markedPlanner = true;
          break;
        }
      }
    }

    if (!markedPlanner &&
        syl != null &&
        target.subjectId != null &&
        target.chapterId != null &&
        target.topicId != null) {
      _updateLinkedSyllabusTopic(
        syl: syl,
        target: target,
        newStatus: TopicStatus.completed,
      );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Marked "${target.displayTitle}" as Completed!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _flagWeakAndScheduleRevision(
    StudyFocusTarget target,
    AssessmentReport report,
  ) {
    final SyllabusController? syl = widget.syllabus;
    final PlannerController? pl = widget.planner;

    if (syl != null &&
        target.subjectId != null &&
        target.chapterId != null &&
        target.topicId != null) {
      _updateLinkedSyllabusTopic(
        syl: syl,
        target: target,
        markWeak: true,
      );
    }

    if (pl != null) {
      final DateTime tomorrow = pl.todayDate.add(const Duration(days: 1));
      final int existing = pl.plannedMinutesForDate(tomorrow);
      final String slot =
          formatClockFromMinutes(pl.rules.startHour * 60 + existing);
      pl.addTask(
        date: tomorrow,
        timeSlot: slot,
        subjectName: target.subject.isEmpty ? 'Revision' : target.subject,
        chapterTitle: target.chapter,
        title: 'Revise: ${target.displayTitle}',
        durationMinutes: 30,
        colorIndex: 2,
        taskType: PlanTaskType.revision,
        notes:
            'Auto-scheduled after scoring ${report.ratingOutOf10.toStringAsFixed(1)}/10 on Post-Study Test.',
        subjectId: target.subjectId,
        chapterId: target.chapterId,
        topicId: target.topicId,
      );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Flagged "${target.displayTitle}" & scheduled a 30m revision tomorrow!',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _updateLinkedSyllabusTopic({
    required SyllabusController syl,
    required StudyFocusTarget target,
    TopicStatus? newStatus,
    bool? markWeak,
  }) {
    for (final SubjectItem sub in syl.subjects) {
      if (sub.id != target.subjectId) continue;
      for (final ChapterItem ch in sub.chapters) {
        if (ch.id != target.chapterId) continue;
        for (final TopicItem top in ch.topics) {
          if (top.id != target.topicId) continue;
          syl.updateTopic(
            subjectId: sub.id,
            chapterId: ch.id,
            topicId: top.id,
            title: top.title,
            status: newStatus ?? top.status,
            difficulty: top.difficulty,
            estimatedMinutes: top.estimatedMinutes,
            isWeak: markWeak ?? top.isWeak,
            notes: top.notes,
          );
          return;
        }
      }
    }
  }

  Future<void> _stopSessionEarly() async {
    _tickTimer?.cancel();
    _sessionStore.setStudyLocked(false);
    FocusGuardService.setKeepScreenOn(false);
    FocusGuardService.stopAmbientSound();

    final stopData = await FocusGuardService.stopFocusGuard();
    await FocusGuardService.saveActiveSessionMeta(null);

    final now = DateTime.now().millisecondsSinceEpoch;
    final elapsedMins = ((now - _sessionStartMillis) / 60000)
        .floor()
        .clamp(0, _plannedMinutes);
    final blockedCount = (stopData['sessionBlockedCount'] as int?) ?? 0;
    final blockedLog =
        (stopData['sessionBlockedLog'] as List<BlockedAttempt>?) ?? [];

    if (elapsedMins >= 1 || blockedCount > 0) {
      final record = StudySessionRecord(
        id: 'sess_$now',
        tag: _activeTag,
        plannedMinutes: _plannedMinutes,
        actualMinutes: elapsedMins,
        completed: false,
        blockedCount: blockedCount,
        blockedApps: _aggregateBlockedApps(blockedLog),
        startedAtMillis: _sessionStartMillis,
        endedAtMillis: now,
      );
      await FocusGuardService.saveSessionRecord(record);
    }

    final freshStatus = await FocusGuardService.getStatus();

    if (!mounted) return;
    setState(() {
      _status = freshStatus;
      _isBreakPhase = false;
      _activeSessionPasscode = '';
      _wrongPasscodeAttempts = 0;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
            'Passcode verified! Study Mode, DND & App Blocker turned OFF.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _saveQuickDoubt() async {
    final String text = _doubtController.text.trim();
    if (text.isEmpty) return;
    final String ctxTag = _linkedTarget != null
        ? '${_linkedTarget!.subject} • ${_linkedTarget!.displayTitle}'
        : _activeTag;
    await _sessionStore.addDoubt(text, contextTag: ctxTag);
    _doubtController.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Doubt saved to your scratchpad! Stay focused.'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<bool> _showPermissionsRequiredDialog({
    required bool missingDnd,
    required bool missingOverlay,
    required bool missingUsage,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.shield_outlined),
              SizedBox(width: 10),
              Expanded(child: Text('Enable HyperOS-Proof Passcode Lock')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Grant these one-time permissions so Passcode Lock blocks minimizing and non-selected apps every single session:',
                ),
                const SizedBox(height: 14),
                if (missingDnd)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.do_not_disturb_on_rounded),
                    title: const Text('1. Do Not Disturb Access'),
                    subtitle: const Text('Toggles DND on & off automatically.'),
                    trailing: FilledButton.tonal(
                      onPressed: () => FocusGuardService.openDndSettings(),
                      child: const Text('Grant'),
                    ),
                  ),
                if (missingOverlay)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.layers_rounded),
                    title: const Text('2. Display Over Other Apps'),
                    subtitle: const Text(
                        'Draws the Passcode Lock Shield & prevents minimizing.'),
                    trailing: FilledButton.tonal(
                      onPressed: () => FocusGuardService.openOverlaySettings(),
                      child: const Text('Grant'),
                    ),
                  ),
                if (missingUsage)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.data_usage_rounded),
                    title: const Text('3. Usage Access (App Monitor)'),
                    subtitle: const Text(
                        'Ensures Passcode Lock never stops on HyperOS/Android!'),
                    trailing: FilledButton.tonal(
                      onPressed: () =>
                          FocusGuardService.openUsageAccessSettings(),
                      child: const Text('Grant'),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );
    await _syncNativeStatus();
    return result == true;
  }

  Future<void> _openAllowedAppsPicker() async {
    setState(() => _loadingApps = true);
    final apps = await FocusGuardService.getInstalledApps();
    if (!mounted) return;
    setState(() {
      _installedApps = apps;
      _loadingApps = false;
    });

    final selected = Set<String>.from(_config.allowedPackages);
    final selectedNames = Map<String, String>.from(_config.allowedAppNames);
    String searchQuery = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = _installedApps.where((app) {
              if (searchQuery.trim().isEmpty) return true;
              final q = searchQuery.toLowerCase();
              return app.name.toLowerCase().contains(q) ||
                  app.packageName.toLowerCase().contains(q);
            }).toList();

            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.82,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Allowed Apps During Study Mode',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${selected.length} apps allowed • Every other app will be blocked',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(ctx).hintColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (selected.isNotEmpty)
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                selected.clear();
                                selectedNames.clear();
                              });
                            },
                            child: const Text('Clear All'),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText:
                            'Search installed apps (Calculator, Notes, PDF...)',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      ),
                      onChanged: (val) =>
                          setSheetState(() => searchQuery = val),
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text('No matching apps found on this device.'),
                          )
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (_, idx) {
                              final app = filtered[idx];
                              final isChecked =
                                  selected.contains(app.packageName);
                              return CheckboxListTile(
                                value: isChecked,
                                title: Text(
                                  app.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  app.packageName,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                secondary: CircleAvatar(
                                  backgroundColor: Theme.of(ctx)
                                      .colorScheme
                                      .primary
                                      .withValues(alpha: 0.14),
                                  child: Text(
                                    app.name.isNotEmpty
                                        ? app.name[0].toUpperCase()
                                        : '?',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(ctx).colorScheme.primary,
                                    ),
                                  ),
                                ),
                                onChanged: (checked) {
                                  setSheetState(() {
                                    if (checked == true) {
                                      selected.add(app.packageName);
                                      selectedNames[app.packageName] = app.name;
                                    } else {
                                      selected.remove(app.packageName);
                                      selectedNames.remove(app.packageName);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          _updateConfig(
                            _config.copyWith(
                              allowedPackages: selected.toList(),
                              allowedAppNames: selectedNames,
                            ),
                          );
                          Navigator.pop(ctx);
                        },
                        icon: const Icon(Icons.check_circle_outline),
                        label: Text('Save Allowed Apps (${selected.length})'),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _formatRemaining(int endMillis) {
    final diffSec =
        ((endMillis - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
    final safe = diffSec < 0 ? 0 : diffSec;
    final hours = safe ~/ 3600;
    final mins = (safe % 3600) ~/ 60;
    final secs = safe % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String _formatClockTime(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final suffix = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $suffix';
  }

  String _dndLevelLabel(int level) {
    switch (level) {
      case 1:
        return 'Priority Only';
      case 2:
        return 'Total Silence';
      default:
        return 'Alarms Only';
    }
  }

  // ---- UNIFIED SANCTUARY VISUAL HELPERS ----

  Widget _sanctuaryWrapper(BuildContext context, {required Widget child}) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color primary = theme.colorScheme.primary;
    final Color secondary = theme.colorScheme.secondary;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [
                  Color.lerp(const Color(0xFF0A0F24), primary, 0.14) ??
                      const Color(0xFF0A0F24),
                  const Color(0xFF080C1D),
                  Color.lerp(const Color(0xFF0A0F24), secondary, 0.12) ??
                      const Color(0xFF0A0F24),
                ]
              : [
                  Color.lerp(const Color(0xFFF3EEFF), primary, 0.11) ??
                      const Color(0xFFF3EEFF),
                  const Color(0xFFFAF6FF),
                  Color.lerp(const Color(0xFFECFEFF), secondary, 0.10) ??
                      const Color(0xFFECFEFF),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: child,
    );
  }

  BoxDecoration _glassPanel(
    BuildContext context, {
    required Color accent,
    double radius = 22,
  }) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    return BoxDecoration(
      gradient: LinearGradient(
        colors: isDark
            ? [
                accent.withAlpha(32),
                const Color(0xD9121A34),
              ]
            : [
                Colors.white.withAlpha(232),
                accent.withAlpha(18),
              ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isDark ? accent.withAlpha(88) : accent.withAlpha(62),
        width: 1.2,
      ),
      boxShadow: [
        BoxShadow(
          color: accent.withAlpha(isDark ? 32 : 24),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  Widget _gradientIconBadge(IconData icon, Color start, Color end) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [start, end],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(13),
        boxShadow: [
          BoxShadow(
            color: start.withAlpha(85),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 20),
    );
  }

  /// High-contrast, neon-glowing pill button replacing washed-out ChoiceChips.
  Widget _focusPill({
    required BuildContext context,
    required String label,
    required bool selected,
    required Color color,
    IconData? icon,
    required VoidCallback onTap,
  }) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color gradEnd =
        Color.lerp(color, AppStatusColors.violet, 0.5) ?? color;

    return SpringTapScale(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected
              ? LinearGradient(
                  colors: [color, gradEnd],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: selected
              ? null
              : (isDark
                  ? Colors.white.withAlpha(14)
                  : Colors.white.withAlpha(210)),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected
                ? color
                : (isDark
                    ? Colors.white.withAlpha(32)
                    : color.withAlpha(55)),
            width: selected ? 1.5 : 1.0,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: color.withAlpha(isDark ? 95 : 70),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 15,
                color: selected
                    ? Colors.white
                    : (isDark ? Colors.white70 : color),
              ),
              const SizedBox(width: 6),
            ] else if (selected) ...[
              const Icon(Icons.check_rounded, size: 15, color: Colors.white),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : (isDark
                          ? const Color(0xFFE2E8F0)
                          : const Color(0xFF1E293B)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Sleek accent-matched segmented switcher (no clashing teal).
  Widget _glassModeToggle({
    required BuildContext context,
    required bool isPomodoro,
    required ValueChanged<bool> onChanged,
  }) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color primary = theme.colorScheme.primary;

    Widget tab(String label, IconData icon, bool value) {
      final bool active = isPomodoro == value;
      return Expanded(
        child: SpringTapScale(
          onTap: () {
            HapticFeedback.selectionClick();
            onChanged(value);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
            decoration: BoxDecoration(
              gradient: active
                  ? LinearGradient(colors: [primary, AppStatusColors.violet])
                  : null,
              borderRadius: BorderRadius.circular(11),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: primary.withAlpha(80),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: active
                      ? Colors.white
                      : (isDark ? Colors.white70 : const Color(0xFF475569)),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w700,
                      color: active
                          ? Colors.white
                          : (isDark
                              ? Colors.white70
                              : const Color(0xFF334155)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withAlpha(14) : Colors.white.withAlpha(185),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: primary.withAlpha(55)),
      ),
      child: Row(
        children: [
          tab('Deep Focus', Icons.bolt_rounded, false),
          const SizedBox(width: 4),
          tab('Pomodoro', Icons.timelapse_rounded, true),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return _sanctuaryWrapper(
      context,
      child: (_status.isActive || _isBreakPhase)
          ? _buildActiveFocusCockpit(context)
          : _buildSetupAndAnalyticsView(context),
    );
  }

  // ==========================================================================
  // ACTIVE LOCKED FOCUS COCKPIT
  // ==========================================================================

  Widget _buildActiveFocusCockpit(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final secondary = theme.colorScheme.secondary;
    final Color activeColor = _isBreakPhase ? AppStatusColors.success : primary;
    final targetEnd = _isBreakPhase ? _breakEndMillis : _status.endTimeMillis;
    final totalMs =
        (_isBreakPhase ? _config.breakMinutes : _plannedMinutes) * 60 * 1000;
    final remainingMs =
        (targetEnd - DateTime.now().millisecondsSinceEpoch).clamp(0, totalMs);
    final progress = totalMs > 0 ? 1.0 - (remainingMs / totalMs) : 0.0;
    final List<StudyDoubtNote> sessionDoubts =
        _sessionStore.doubtsCreatedSince(_sessionStartMillis);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            children: [
              StaggeredEntrance(
                delayMs: 0,
                child: NeonCometBorder(
                  primaryColor: Colors.white.withAlpha(220),
                  secondaryColor: Colors.amberAccent,
                  borderRadius: 24,
                  strokeWidth: 2.2,
                  child: ShimmerSweep(
                    borderRadius: BorderRadius.circular(24),
                    duration: const Duration(milliseconds: 4200),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            activeColor,
                            Color.lerp(activeColor, AppStatusColors.violet, 0.5) ??
                                activeColor,
                            secondary,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: activeColor.withAlpha(90),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: Colors.white.withAlpha(46),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  _isBreakPhase
                                      ? Icons.coffee_rounded
                                      : Icons.lock_rounded,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _isBreakPhase
                                        ? 'Pomodoro Break (Cycle $_currentCycle/${_config.pomodoroCycles})'
                                        : (_linkedTarget != null
                                            ? 'Studying: ${_linkedTarget!.displayTitle}'
                                            : 'Passcode Locked • $_activeTag'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15.5,
                                    ),
                                  ),
                                  Text(
                                    'Auto-unlocks at ${_formatClockTime(targetEnd)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.white.withAlpha(220),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _heroGlassTag(
                                Icons.lock_rounded,
                                'Passcode Lock ON',
                              ),
                              _heroGlassTag(
                                Icons.do_not_disturb_on,
                                _status.enableDnd && !_isBreakPhase
                                    ? _dndLevelLabel(_status.dndLevel)
                                    : 'DND Off',
                              ),
                              _heroGlassTag(
                                Icons.apps_rounded,
                                !_isBreakPhase
                                    ? '${_config.allowedPackages.length} Allowed'
                                    : 'Break',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Breathing Glowing Aura + Orbiting Spark Focus Ring!
              StaggeredEntrance(
                delayMs: 80,
                child: LayoutBuilder(
                  builder: (context, ringConstraints) {
                    final double ringSize =
                        min(286.0, ringConstraints.maxWidth.clamp(220.0, 286.0));
                    return BreathingFocusRing(
                      progress: progress.clamp(0.0, 1.0),
                      color: activeColor,
                      size: ringSize,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: activeColor.withAlpha(30),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                _isBreakPhase
                                    ? 'RECHARGE BREAK'
                                    : 'PASSCODE LOCKED',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w800,
                                  color: activeColor,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: RollingDigitText(
                                text: _formatRemaining(targetEnd),
                                rollDown: true,
                                duration: const Duration(milliseconds: 280),
                                style: const TextStyle(
                                  fontSize: 46,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Distractions Blocked: ${_status.sessionBlockedCount}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: _status.sessionBlockedCount > 0
                                      ? AppStatusColors.warning
                                      : AppStatusColors.success,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 22),

              if (!_isBreakPhase) ...[
                StaggeredEntrance(
                  delayMs: 140,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration:
                        _glassPanel(context, accent: AppStatusColors.info),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _gradientIconBadge(
                              Icons.headphones_rounded,
                              AppStatusColors.info,
                              AppStatusColors.violet,
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'Offline Focus Ambience',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _ambientOptions.map((opt) {
                            return _focusPill(
                              context: context,
                              label: opt.label,
                              icon: opt.icon,
                              selected: _config.ambientSoundMode == opt.mode,
                              color: opt.tint,
                              onTap: () => _updateConfig(
                                _config.copyWith(ambientSoundMode: opt.mode),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              if (_config.allowedPackages.isNotEmpty && !_isBreakPhase) ...[
                StaggeredEntrance(
                  delayMs: 180,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: _glassPanel(
                      context,
                      accent: AppStatusColors.success,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _gradientIconBadge(
                              Icons.apps_rounded,
                              AppStatusColors.success,
                              AppStatusColors.info,
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'Allowed Apps Quick Dock (1-Tap Launch)',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: _config.allowedPackages.map((pkg) {
                            final name = _config.allowedAppNames[pkg] ?? pkg;
                            return _focusPill(
                              context: context,
                              label: name,
                              icon: Icons.open_in_new_rounded,
                              selected: false,
                              color: AppStatusColors.success,
                              onTap: () => FocusGuardService.launchApp(pkg),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              StaggeredEntrance(
                delayMs: 220,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: _glassPanel(context, accent: primary),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _gradientIconBadge(
                            Icons.edit_note_rounded,
                            primary,
                            AppStatusColors.pink,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Quick Doubt & Thought Scratchpad',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Capture doubts in 3 seconds without leaving Study Mode.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: theme.hintColor,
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
                          Expanded(
                            child: TextField(
                              controller: _doubtController,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _saveQuickDoubt(),
                              decoration: InputDecoration(
                                hintText:
                                    'e.g., Check derivation of dipole torque...',
                                isDense: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SpringTapScale(
                            child: FilledButton.tonalIcon(
                              onPressed: _saveQuickDoubt,
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Save'),
                            ),
                          ),
                        ],
                      ),
                      if (sessionDoubts.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        ...sessionDoubts.map(
                          (d) => Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.bookmark_border_rounded,
                                  size: 16,
                                  color: primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    d.text,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon:
                                      const Icon(Icons.close_rounded, size: 16),
                                  onPressed: () =>
                                      _sessionStore.deleteDoubt(d.id),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 22),

              SpringTapScale(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppStatusColors.danger,
                      side: BorderSide(
                        color: AppStatusColors.danger.withValues(alpha: 0.65),
                        width: 1.5,
                      ),
                      backgroundColor:
                          AppStatusColors.danger.withValues(alpha: 0.12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _requestPasscodeToUnlockAndStop,
                      icon: const Icon(Icons.lock_open_rounded),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Unlock & End Study Mode (Passcode)',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Cannot be minimized or ended without your session passcode.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: theme.hintColor),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // SETUP VIEW — HERO FOCUS LAUNCHER FIRST + COMPACT SHIELD STRIP
  // ==========================================================================

  Widget _buildSetupAndAnalyticsView(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth >= 860;
        final double pad = isWide ? 24 : 16;

        final leftColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StaggeredEntrance(
              delayMs: 60,
              child: _buildCompactFocusShieldCard(context),
            ),
            const SizedBox(height: 16),
            StaggeredEntrance(
              delayMs: 120,
              child: _buildTimerConfigCard(context),
            ),
          ],
        );

        final rightColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StaggeredEntrance(
              delayMs: 90,
              child: _buildAllowedAppsCard(context),
            ),
            const SizedBox(height: 16),
            StaggeredEntrance(
              delayMs: 150,
              child: _buildFocusAnalyticsCard(context),
            ),
            if (_sessionStore.doubts.isNotEmpty) ...[
              const SizedBox(height: 16),
              StaggeredEntrance(
                delayMs: 210,
                child: _buildDoubtScratchpadHistoryCard(context),
              ),
            ],
          ],
        );

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: pad, vertical: 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. FLAGSHIP AURORA FOCUS LAUNCHER HERO AT TOP
                  StaggeredEntrance(
                    delayMs: 0,
                    child: _buildFocusHeroLauncherCard(context, isWide),
                  ),
                  const SizedBox(height: 18),

                  // 2. BENTO WORKSPACE
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: leftColumn),
                        const SizedBox(width: 20),
                        Expanded(flex: 5, child: rightColumn),
                      ],
                    )
                  else ...[
                    leftColumn,
                    const SizedBox(height: 16),
                    rightColumn,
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

  Widget _buildFocusHeroLauncherCard(BuildContext context, bool isWide) {
    final Color primary = Theme.of(context).colorScheme.primary;
    final Color secondary = Theme.of(context).colorScheme.secondary;
    final Color mid =
        Color.lerp(primary, AppStatusColors.violet, 0.55) ?? primary;
    final Color endCol =
        Color.lerp(AppStatusColors.pink, secondary, 0.45) ?? secondary;
    final int endPreview = DateTime.now().millisecondsSinceEpoch +
        (_config.focusMinutes * 60 * 1000);

    final int missingPerms = (_config.autoDnd && !_status.dndGranted ? 1 : 0) +
        (!_status.overlayGranted ? 1 : 0) +
        (!_status.usageStatsGranted ? 1 : 0);

    final Widget dialPreview = Container(
      width: isWide ? 118 : 102,
      height: isWide ? 118 : 102,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withAlpha(32),
        border: Border.all(color: Colors.white.withAlpha(155), width: 2.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(45),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          RollingDigitText(
            text: '${_config.focusMinutes}',
            autoDirection: true,
            duration: const Duration(milliseconds: 240),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.w900,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'MIN FOCUS',
            style: TextStyle(
              color: Colors.white.withAlpha(220),
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '→ ${_formatClockTime(endPreview)}',
            style: const TextStyle(
              color: Colors.amberAccent,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );

    final Widget heroDetails = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _heroGlassTag(
              Icons.lock_rounded,
              'Passcode Lock Active',
            ),
            _heroGlassTag(
              _config.pomodoroMode
                  ? Icons.timelapse_rounded
                  : Icons.bolt_rounded,
              _config.pomodoroMode
                  ? 'Pomodoro (${_config.pomodoroCycles}x)'
                  : 'Deep Focus',
            ),
            _heroGlassTag(
              missingPerms == 0
                  ? Icons.verified_user_rounded
                  : Icons.shield_outlined,
              missingPerms == 0
                  ? 'Shield Ready'
                  : '$missingPerms Permission${missingPerms == 1 ? '' : 's'} Needed',
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          _linkedTarget != null
              ? _linkedTarget!.displayTitle
              : 'Focus Sanctuary • $_activeTag',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.4,
            height: 1.18,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          _linkedTarget != null
              ? 'Linked from ${_linkedTarget!.subject} — auto-runs Post-Study Test & syncs completion.'
              : 'Lock distractions with a fresh passcode, auto-silence alerts, and test retention right after.',
          style: TextStyle(
            color: Colors.white.withAlpha(232),
            fontSize: 13,
            height: 1.38,
          ),
        ),
        const SizedBox(height: 14),
        // Quick Duration Pills inside Hero
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [15, 25, 45, 60, 90].map((m) {
            final bool sel = _config.focusMinutes == m;
            return SpringTapScale(
              onTap: () {
                HapticFeedback.selectionClick();
                _updateConfig(_config.copyWith(focusMinutes: m));
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: sel ? Colors.white : Colors.white.withAlpha(32),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: sel ? Colors.white : Colors.white.withAlpha(90),
                  ),
                ),
                child: Text(
                  '${m}m',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: sel ? primary : Colors.white,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SpringTapScale(
              child: ElevatedButton.icon(
                onPressed: () => _startStudySession(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: primary,
                  elevation: 5,
                  shadowColor: Colors.black.withAlpha(70),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: const Icon(Icons.lock_rounded, size: 19),
                label: Text(
                  'Lock & Start (${_config.focusMinutes}m)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ),
            SpringTapScale(
              child: OutlinedButton.icon(
                onPressed: () => PostStudyTestScreen.openHistory(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withAlpha(28),
                  side: BorderSide(color: Colors.white.withAlpha(140)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: const Icon(Icons.quiz_outlined, size: 17),
                label: const Text(
                  '1–10 Ratings',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            SpringTapScale(
              child: OutlinedButton.icon(
                onPressed: () =>
                    PostStudyTestScreen.openMistakeNotebook(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withAlpha(28),
                  side: BorderSide(color: Colors.white.withAlpha(140)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: const Icon(Icons.bookmark_remove_outlined, size: 17),
                label: Text(
                  'Mistakes (${AssessmentStore.instance.activeMistakeCount})',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            if (_linkedTarget != null)
              SpringTapScale(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _linkedTarget = null),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withAlpha(120)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  icon: const Icon(Icons.link_off_rounded, size: 17),
                  label: const Text('Unlink'),
                ),
              ),
          ],
        ),
      ],
    );

    return NeonCometBorder(
      primaryColor: Colors.white.withAlpha(215),
      secondaryColor: Colors.amberAccent,
      borderRadius: 26,
      strokeWidth: 2.2,
      child: ShimmerSweep(
        borderRadius: BorderRadius.circular(26),
        duration: const Duration(milliseconds: 4500),
        child: Container(
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primary, mid, endCol],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: primary.withAlpha(88),
                blurRadius: 26,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                top: -45,
                right: -35,
                child: Container(
                  width: 185,
                  height: 185,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withAlpha(24),
                  ),
                ),
              ),
              Positioned(
                bottom: -55,
                left: -30,
                child: Container(
                  width: 155,
                  height: 155,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.amberAccent.withAlpha(30),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(isWide ? 22 : 16),
                child: isWide
                    ? Row(
                        children: [
                          Expanded(child: heroDetails),
                          const SizedBox(width: 24),
                          GentleFloat(distance: 4.5, child: dialPreview),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              GentleFloat(distance: 3.5, child: dialPreview),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _heroGlassTag(
                                      Icons.lock_rounded,
                                      'Passcode Lock',
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _linkedTarget != null
                                          ? _linkedTarget!.displayTitle
                                          : _activeTag,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      missingPerms == 0
                                          ? 'Focus Shield Ready'
                                          : '$missingPerms permission(s) to grant',
                                      style: TextStyle(
                                        color: Colors.amberAccent.withAlpha(240),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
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
                            children: [15, 25, 45, 60, 90].map((m) {
                              final bool sel = _config.focusMinutes == m;
                              return SpringTapScale(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  _updateConfig(
                                      _config.copyWith(focusMinutes: m));
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: sel
                                        ? Colors.white
                                        : Colors.white.withAlpha(32),
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: sel
                                          ? Colors.white
                                          : Colors.white.withAlpha(90),
                                    ),
                                  ),
                                  child: Text(
                                    '${m}m',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: sel ? primary : Colors.white,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: SpringTapScale(
                              child: ElevatedButton.icon(
                                onPressed: () => _startStudySession(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: primary,
                                  elevation: 4,
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 14, horizontal: 18),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                ),
                                icon: const Icon(Icons.lock_rounded, size: 19),
                                label: Text(
                                  'Lock & Enter Study Mode (${_config.focusMinutes}m)',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      PostStudyTestScreen.openHistory(context),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: Colors.white.withAlpha(24),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 11,
                                    ),
                                    side: BorderSide(
                                        color: Colors.white.withAlpha(130)),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                  ),
                                  icon:
                                      const Icon(Icons.quiz_outlined, size: 15),
                                  label: const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '1–10 Ratings',
                                      maxLines: 1,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      PostStudyTestScreen.openMistakeNotebook(
                                          context),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: Colors.white.withAlpha(24),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 11,
                                    ),
                                    side: BorderSide(
                                        color: Colors.white.withAlpha(130)),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                  ),
                                  icon: const Icon(
                                      Icons.bookmark_remove_outlined,
                                      size: 15),
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'Mistakes (${AssessmentStore.instance.activeMistakeCount})',
                                      maxLines: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroGlassTag(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(38),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withAlpha(75)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.amberAccent, size: 14),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // ---- COMPACT, EXPANDABLE FOCUS SHIELD & PERMISSIONS CARD ----

  Widget _buildCompactFocusShieldCard(BuildContext context) {
    final bool allCoreGranted = (!_config.autoDnd || _status.dndGranted) &&
        _status.overlayGranted &&
        _status.usageStatsGranted;
    final Color shieldColor =
        allCoreGranted ? AppStatusColors.success : AppStatusColors.warning;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _glassPanel(context, accent: shieldColor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _gradientIconBadge(
                Icons.shield_rounded,
                shieldColor,
                allCoreGranted ? AppStatusColors.info : AppStatusColors.danger,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Focus Guard Shield',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      allCoreGranted
                          ? 'All shields armed • DND + App Blocker ready'
                          : 'Tap any amber pill below to grant permission',
                      style: TextStyle(
                        fontSize: 12,
                        color: allCoreGranted
                            ? AppStatusColors.success
                            : AppStatusColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh Permissions',
                onPressed: _syncNativeStatus,
                icon: const Icon(Icons.refresh_rounded, size: 20),
              ),
              IconButton(
                tooltip: _showGuardDetails ? 'Collapse' : 'Configure DND',
                onPressed: () =>
                    setState(() => _showGuardDetails = !_showGuardDetails),
                icon: Icon(
                  _showGuardDetails
                      ? Icons.expand_less_rounded
                      : Icons.tune_rounded,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Compact 1-tap Shield Status Pills
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _shieldStatusChip(
                context: context,
                label: 'Auto-DND',
                granted: !_config.autoDnd || _status.dndGranted,
                onTap: () {
                  if (!_status.dndGranted) {
                    FocusGuardService.openDndSettings();
                  } else {
                    setState(() => _showGuardDetails = !_showGuardDetails);
                  }
                },
              ),
              _shieldStatusChip(
                context: context,
                label: 'Lock Shield',
                granted: _status.overlayGranted,
                onTap: FocusGuardService.openOverlaySettings,
              ),
              _shieldStatusChip(
                context: context,
                label: 'App Monitor',
                granted: _status.usageStatsGranted,
                onTap: FocusGuardService.openUsageAccessSettings,
              ),
              _shieldStatusChip(
                context: context,
                label: 'Split-Screen Guard',
                granted: _status.accessibilityConnected,
                optional: true,
                onTap: FocusGuardService.openAccessibilitySettings,
              ),
            ],
          ),

          if (_showGuardDetails || !allCoreGranted) ...[
            const Divider(height: 22),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'Automatic Do Not Disturb (DND)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              subtitle: Text(
                _status.dndGranted
                    ? 'Silences notifications during study'
                    : 'Tap Grant to allow Auto-DND',
                style: TextStyle(
                  fontSize: 11.5,
                  color: _status.dndGranted
                      ? AppStatusColors.success
                      : AppStatusColors.warning,
                ),
              ),
              value: _config.autoDnd,
              onChanged: (v) => _updateConfig(_config.copyWith(autoDnd: v)),
            ),
            if (_config.autoDnd) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _focusPill(
                    context: context,
                    label: 'Alarms Only',
                    selected: _config.dndLevel == 0,
                    color: Theme.of(context).colorScheme.primary,
                    onTap: () => _updateConfig(_config.copyWith(dndLevel: 0)),
                  ),
                  _focusPill(
                    context: context,
                    label: 'Priority',
                    selected: _config.dndLevel == 1,
                    color: Theme.of(context).colorScheme.primary,
                    onTap: () => _updateConfig(_config.copyWith(dndLevel: 1)),
                  ),
                  _focusPill(
                    context: context,
                    label: 'Total Silence',
                    selected: _config.dndLevel == 2,
                    color: Theme.of(context).colorScheme.primary,
                    onTap: () => _updateConfig(_config.copyWith(dndLevel: 2)),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _shieldStatusChip({
    required BuildContext context,
    required String label,
    required bool granted,
    bool optional = false,
    required VoidCallback onTap,
  }) {
    final Color c = granted
        ? AppStatusColors.success
        : (optional ? AppStatusColors.info : AppStatusColors.warning);

    return SpringTapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: c.withAlpha(26),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.withAlpha(95)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              granted
                  ? Icons.check_circle_rounded
                  : Icons.warning_amber_rounded,
              size: 15,
              color: c,
            ),
            const SizedBox(width: 6),
            Text(
              granted ? label : '$label • Grant',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: c,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimerConfigCard(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final presets = [1, 5, 15, 25, 45, 60, 90, 120];
    final List<PlannedTask> pendingToday = (widget.planner?.todayTasks ?? [])
        .where((t) => !t.isCompleted)
        .toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _glassPanel(context, accent: primary),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _gradientIconBadge(
                Icons.timer_rounded,
                primary,
                AppStatusColors.violet,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Session Customization',
                      style:
                          TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Tune timer, study tag, and focus soundscape',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _glassModeToggle(
            context: context,
            isPomodoro: _config.pomodoroMode,
            onChanged: (v) => _updateConfig(_config.copyWith(pomodoroMode: v)),
          ),
          if (pendingToday.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Link a Planned Task From Today',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: pendingToday.take(5).map((task) {
                final bool isLinked = _linkedTarget?.plannerTaskId == task.id;
                return _focusPill(
                  context: context,
                  label:
                      '${task.subjectName}: ${task.title} (${task.durationMinutes}m)',
                  icon: Icons.event_note_rounded,
                  selected: isLinked,
                  color: task.color,
                  onTap: () {
                    if (!isLinked) {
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
                      setState(() {
                        _linkedTarget = target;
                        _activeTag = task.subjectName;
                      });
                      _updateConfig(
                        _config.copyWith(
                          focusMinutes: task.durationMinutes.clamp(1, 240),
                          lastTag: task.subjectName,
                        ),
                      );
                    } else {
                      setState(() => _linkedTarget = null);
                    }
                  },
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'Study Tag',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickTags.map((tag) {
              return _focusPill(
                context: context,
                label: tag,
                selected: _activeTag == tag,
                color: primary,
                onTap: () {
                  setState(() => _activeTag = tag);
                  _updateConfig(_config.copyWith(lastTag: tag));
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Custom Focus Duration',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primary, AppStatusColors.violet],
                  ),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '${_config.focusMinutes} min',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          Slider(
            value: _config.focusMinutes.toDouble().clamp(1, 240),
            min: 1,
            max: 240,
            divisions: 239,
            label: '${_config.focusMinutes} min',
            onChanged: (v) =>
                _updateConfig(_config.copyWith(focusMinutes: v.round())),
          ),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: presets.map((m) {
              return _focusPill(
                context: context,
                label: '${m}m',
                selected: _config.focusMinutes == m,
                color: primary,
                onTap: () => _updateConfig(_config.copyWith(focusMinutes: m)),
              );
            }).toList(),
          ),
          const Divider(height: 24),
          const Text(
            'Offline Ambient Focus Sound',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 10),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: 62,
            ),
            children: _ambientOptions.map((opt) {
              final bool sel = _config.ambientSoundMode == opt.mode;
              return SpringTapScale(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _updateConfig(_config.copyWith(ambientSoundMode: opt.mode));
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    gradient: sel
                        ? LinearGradient(
                            colors: [
                              opt.tint,
                              Color.lerp(opt.tint, primary, 0.45) ?? opt.tint,
                            ],
                          )
                        : null,
                    color: sel
                        ? null
                        : (isDark
                            ? Colors.white.withAlpha(14)
                            : Colors.white.withAlpha(200)),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: sel ? opt.tint : opt.tint.withAlpha(55),
                      width: sel ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        opt.icon,
                        size: 19,
                        color: sel ? Colors.white : opt.tint,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              opt.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w800,
                                color: sel ? Colors.white : null,
                              ),
                            ),
                            Text(
                              opt.sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                color: sel
                                    ? Colors.white.withAlpha(215)
                                    : theme.hintColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Keep Screen Awake During Study',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
            subtitle: const Text(
              'Prevents tablet display from sleeping while timer runs',
              style: TextStyle(fontSize: 12),
            ),
            value: _config.keepScreenOn,
            onChanged: (v) => _updateConfig(_config.copyWith(keepScreenOn: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Completion Chime & Vibration',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
            subtitle: const Text(
              'Plays a gentle 3-note chime when study or break ends',
              style: TextStyle(fontSize: 12),
            ),
            value: _config.playCompletionChime,
            onChanged: (v) =>
                _updateConfig(_config.copyWith(playCompletionChime: v)),
          ),
          if (_config.pomodoroMode) ...[
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Break: ${_config.breakMinutes} min',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Slider(
                        value: _config.breakMinutes.toDouble().clamp(3, 30),
                        min: 3,
                        max: 30,
                        divisions: 27,
                        onChanged: (v) => _updateConfig(
                          _config.copyWith(breakMinutes: v.round()),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cycles: ${_config.pomodoroCycles}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Slider(
                        value: _config.pomodoroCycles.toDouble().clamp(1, 8),
                        min: 1,
                        max: 8,
                        divisions: 7,
                        onChanged: (v) => _updateConfig(
                          _config.copyWith(pomodoroCycles: v.round()),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Unlock DND & Apps During Breaks',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              value: _config.unlockDuringBreak,
              onChanged: (v) =>
                  _updateConfig(_config.copyWith(unlockDuringBreak: v)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAllowedAppsCard(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _glassPanel(context, accent: AppStatusColors.success),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _gradientIconBadge(
                Icons.apps_rounded,
                AppStatusColors.success,
                AppStatusColors.info,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Allowed Apps Whitelist',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'ONLY these selected apps can open during Study Mode',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              SpringTapScale(
                child: FilledButton.tonalIcon(
                  onPressed: _loadingApps ? null : _openAllowedAppsPicker,
                  icon: _loadingApps
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('Select'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_config.allowedPackages.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withAlpha(12)
                    : AppStatusColors.success.withAlpha(20),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppStatusColors.success.withAlpha(65),
                ),
              ),
              child: const Text(
                'Strict Zero-Apps Mode: Only StudyPrep will be allowed. Tap "Select" to allow Calculator, Notes, PDF Reader, etc.',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _config.allowedPackages.map((pkg) {
                final name = _config.allowedAppNames[pkg] ?? pkg;
                return InputChip(
                  label: Text(name),
                  onDeleted: () {
                    final nextPkgs = List<String>.from(_config.allowedPackages)
                      ..remove(pkg);
                    final nextNames =
                        Map<String, String>.from(_config.allowedAppNames)
                          ..remove(pkg);
                    _updateConfig(
                      _config.copyWith(
                        allowedPackages: nextPkgs,
                        allowedAppNames: nextNames,
                      ),
                    );
                  },
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildFocusAnalyticsCard(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final now = DateTime.now();
    final List<StudySessionRecord> history = _sessionStore.history;

    int todayMinutes = 0;
    int totalMinutes = 0;
    int completedCount = 0;
    int totalBlocked = 0;
    final Map<String, int> topDistractions = {};

    for (final s in history) {
      totalMinutes += s.actualMinutes;
      if (s.completed) completedCount += 1;
      totalBlocked += s.blockedCount;

      final dt = DateTime.fromMillisecondsSinceEpoch(s.endedAtMillis);
      if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
        todayMinutes += s.actualMinutes;
      }

      s.blockedApps.forEach((app, count) {
        topDistractions[app] = (topDistractions[app] ?? 0) + count;
      });
    }

    final completionRate = history.isEmpty
        ? 0
        : ((completedCount / history.length) * 100).round();

    final sortedDistractions = topDistractions.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _glassPanel(context, accent: AppStatusColors.info),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _gradientIconBadge(
                Icons.insights_rounded,
                AppStatusColors.info,
                AppStatusColors.violet,
              ),
              const SizedBox(width: 12),
              const Text(
                'Focus & Distraction Analytics',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _metricTile(
                context,
                'Today',
                '${todayMinutes}m',
                Icons.today_rounded,
                primary,
                AppStatusColors.violet,
              ),
              const SizedBox(width: 10),
              _metricTile(
                context,
                'Total Focus',
                '${(totalMinutes / 60).toStringAsFixed(1)}h',
                Icons.timer_rounded,
                AppStatusColors.info,
                const Color(0xFF06B6D4),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _metricTile(
                context,
                'Completion',
                '$completionRate%',
                Icons.verified_rounded,
                AppStatusColors.success,
                AppStatusColors.info,
              ),
              const SizedBox(width: 10),
              _metricTile(
                context,
                'Blocked',
                '$totalBlocked',
                Icons.gpp_good_rounded,
                AppStatusColors.warning,
                AppStatusColors.danger,
              ),
            ],
          ),
          if (sortedDistractions.isNotEmpty) ...[
            const Divider(height: 24),
            const Text(
              'Top Distracting Apps Caught',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 10),
            ...sortedDistractions.take(4).map((e) {
              final maxVal = sortedDistractions.first.value;
              final ratio = maxVal > 0 ? e.value / maxVal : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          e.key,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${e.value}x blocked',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppStatusColors.warning,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 6,
                        color: AppStatusColors.warning,
                        backgroundColor:
                            AppStatusColors.warning.withValues(alpha: 0.16),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          if (history.isNotEmpty) ...[
            const Divider(height: 24),
            const Text(
              'Recent Focus Sessions',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 8),
            ...history.take(4).map((s) {
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  s.completed ? Icons.check_circle : Icons.pause_circle,
                  color: s.completed
                      ? AppStatusColors.success
                      : AppStatusColors.warning,
                  size: 20,
                ),
                title: Text(
                  '${s.tag} • ${s.actualMinutes}/${s.plannedMinutes}m',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${s.blockedCount} distractions blocked',
                  style: const TextStyle(fontSize: 11.5),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildDoubtScratchpadHistoryCard(BuildContext context) {
    final theme = Theme.of(context);
    final List<StudyDoubtNote> doubts = _sessionStore.doubts;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _glassPanel(context, accent: AppStatusColors.pink),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _gradientIconBadge(
                Icons.edit_note_rounded,
                AppStatusColors.pink,
                AppStatusColors.violet,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Doubt Scratchpad (${_sessionStore.unresolvedDoubtsCount} open)',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...doubts.take(6).map((d) {
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Checkbox(
                value: d.isResolved,
                onChanged: (_) => _sessionStore.toggleDoubtResolved(d.id),
              ),
              title: Text(
                d.text,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  decoration:
                      d.isResolved ? TextDecoration.lineThrough : null,
                  color: d.isResolved ? theme.hintColor : null,
                ),
              ),
              subtitle: d.contextTag.isEmpty
                  ? null
                  : Text(d.contextTag, style: const TextStyle(fontSize: 11)),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                onPressed: () => _sessionStore.deleteDoubt(d.id),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _metricTile(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
    Color gradientEnd,
  ) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    return Expanded(
      child: TiltPressCard(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [color.withAlpha(56), const Color(0xCC121A34)]
                  : [Colors.white.withAlpha(242), color.withAlpha(28)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: color.withAlpha(isDark ? 95 : 72),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, gradientEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: theme.hintColor),
                    ),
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
