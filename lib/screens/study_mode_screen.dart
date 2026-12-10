import 'dart:async';
import 'package:flutter/material.dart';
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

  static const List<({int mode, String label, IconData icon})> _ambientOptions =
      [
    (mode: 0, label: 'Silent', icon: Icons.volume_off_rounded),
    (mode: 1, label: 'Soft Rain', icon: Icons.water_drop_rounded),
    (mode: 2, label: 'Brown Noise', icon: Icons.waves_rounded),
    (mode: 3, label: 'Library Hum', icon: Icons.local_library_rounded),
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

  BoxDecoration _glassBox(
    BuildContext context, {
    required Color accent,
    double radius = 22,
  }) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    return BoxDecoration(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isDark ? accent.withAlpha(72) : accent.withAlpha(52),
        width: 1.15,
      ),
      boxShadow: [
        BoxShadow(
          color: accent.withAlpha(isDark ? 26 : 20),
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
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: start.withAlpha(76),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 20),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_status.isActive || _isBreakPhase) {
      return _buildActiveFocusCockpit(context);
    }

    return _buildSetupAndAnalyticsView(context);
  }

  Widget _buildActiveFocusCockpit(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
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
                  primaryColor: activeColor,
                  secondaryColor:
                      _isBreakPhase ? AppStatusColors.info : AppStatusColors.pink,
                  borderRadius: 22,
                  strokeWidth: 2.0,
                  child: ShimmerSweep(
                    borderRadius: BorderRadius.circular(22),
                    duration: const Duration(milliseconds: 4200),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isDark
                              ? [
                                  activeColor.withAlpha(56),
                                  theme.colorScheme.surface,
                                ]
                              : [
                                  Colors.white.withAlpha(244),
                                  activeColor.withAlpha(28),
                                ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _gradientIconBadge(
                                _isBreakPhase
                                    ? Icons.coffee_rounded
                                    : Icons.lock_rounded,
                                activeColor,
                                secondary,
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
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    'Auto-unlocks at ${_formatClockTime(targetEnd)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: theme.hintColor,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              const Chip(
                                avatar: Icon(
                                  Icons.lock_rounded,
                                  size: 16,
                                  color: AppStatusColors.warning,
                                ),
                                label: Text(
                                  'Passcode Lock ON',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                              Chip(
                                avatar: Icon(
                                  Icons.do_not_disturb_on,
                                  size: 16,
                                  color: _status.enableDnd && !_isBreakPhase
                                      ? AppStatusColors.success
                                      : Colors.grey,
                                ),
                                label: Text(
                                  _status.enableDnd && !_isBreakPhase
                                      ? 'DND: ${_dndLevelLabel(_status.dndLevel)}'
                                      : 'DND Off',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              Chip(
                                avatar: Icon(
                                  Icons.app_blocking,
                                  size: 16,
                                  color: !_isBreakPhase
                                      ? AppStatusColors.success
                                      : Colors.grey,
                                ),
                                label: Text(
                                  !_isBreakPhase
                                      ? '${_config.allowedPackages.length} Apps Allowed'
                                      : 'Break',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // Breathing Glowing Aura + Orbiting Spark Focus Ring!
              StaggeredEntrance(
                delayMs: 80,
                child: BreathingFocusRing(
                  progress: progress.clamp(0.0, 1.0),
                  color: activeColor,
                  size: 284,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: activeColor.withAlpha(28),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          _isBreakPhase ? 'RECHARGE BREAK' : 'PASSCODE LOCKED',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w800,
                            color: activeColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _formatRemaining(targetEnd),
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Distractions Blocked: ${_status.sessionBlockedCount}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _status.sessionBlockedCount > 0
                              ? AppStatusColors.warning
                              : AppStatusColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              if (!_isBreakPhase) ...[
                StaggeredEntrance(
                  delayMs: 140,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: _glassBox(context, accent: AppStatusColors.info),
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
                            return ChoiceChip(
                              avatar: Icon(opt.icon, size: 16),
                              label: Text(opt.label),
                              selected: _config.ambientSoundMode == opt.mode,
                              onSelected: (_) => _updateConfig(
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
                    decoration: _glassBox(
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
                            return SpringTapScale(
                              child: ActionChip(
                                avatar: const Icon(Icons.open_in_new, size: 16),
                                label: Text(name),
                                onPressed: () =>
                                    FocusGuardService.launchApp(pkg),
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

              StaggeredEntrance(
                delayMs: 220,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: _glassBox(context, accent: primary),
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
                child: SizedBox(
                  width: 320,
                  height: 54,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppStatusColors.danger,
                      side: BorderSide(
                        color: AppStatusColors.danger.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                      backgroundColor:
                          AppStatusColors.danger.withValues(alpha: 0.1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _requestPasscodeToUnlockAndStop,
                    icon: const Icon(Icons.lock_open_rounded),
                    label: const Text(
                      'Unlock & End Study Mode (Passcode)',
                      style: TextStyle(fontWeight: FontWeight.w800),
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

  Widget _buildSetupAndAnalyticsView(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 820;
        final leftColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_linkedTarget != null) ...[
              StaggeredEntrance(
                delayMs: 0,
                child: _buildLinkedTargetBanner(context, _linkedTarget!),
              ),
              const SizedBox(height: 16),
            ],
            StaggeredEntrance(
              delayMs: 40,
              child: _buildFocusGuardStatusCard(context),
            ),
            const SizedBox(height: 16),
            StaggeredEntrance(
              delayMs: 110,
              child: _buildTimerConfigCard(context),
            ),
            const SizedBox(height: 16),
            StaggeredEntrance(
              delayMs: 170,
              child: _buildStartButton(context),
            ),
          ],
        );

        final rightColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StaggeredEntrance(
              delayMs: 80,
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
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: leftColumn),
                        const SizedBox(width: 20),
                        Expanded(flex: 5, child: rightColumn),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        leftColumn,
                        const SizedBox(height: 16),
                        rightColumn,
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLinkedTargetBanner(
    BuildContext context,
    StudyFocusTarget target,
  ) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    return NeonCometBorder(
      primaryColor: primary,
      secondaryColor: AppStatusColors.pink,
      borderRadius: 20,
      strokeWidth: 2.0,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [primary.withAlpha(56), theme.colorScheme.surface]
                : [Colors.white.withAlpha(244), primary.withAlpha(28)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            _gradientIconBadge(
              Icons.track_changes_rounded,
              primary,
              AppStatusColors.pink,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Linked Session Ready • ${target.subject}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    target.displayTitle,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Auto-prefills your Post-Study Test & syncs completion when done!',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: theme.hintColor,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Unlink task',
              onPressed: () => setState(() => _linkedTarget = null),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }

  Widget _permissionRow({
    required String title,
    required String subtitle,
    required bool granted,
    required String actionLabel,
    required VoidCallback onGrant,
  }) {
    final Color statusCol =
        granted ? AppStatusColors.success : AppStatusColors.warning;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            granted ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            size: 20,
            color: statusCol,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: statusCol,
                  ),
                ),
              ],
            ),
          ),
          if (!granted)
            SpringTapScale(
              child: FilledButton.tonal(
                onPressed: onGrant,
                child: Text(actionLabel),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFocusGuardStatusCard(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _glassBox(context, accent: AppStatusColors.warning),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _gradientIconBadge(
                Icons.shield_rounded,
                AppStatusColors.warning,
                AppStatusColors.danger,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Passcode-Locked Focus Guard',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'New session passcode required every time to lock & unlock',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh Permissions',
                onPressed: _syncNativeStatus,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const Divider(height: 22),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Automatic Do Not Disturb (DND)',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              _status.dndGranted
                  ? 'Permission Ready'
                  : 'Tap Grant to allow Auto-DND',
              style: TextStyle(
                fontSize: 12,
                color: _status.dndGranted
                    ? AppStatusColors.success
                    : AppStatusColors.warning,
              ),
            ),
            value: _config.autoDnd,
            onChanged: (v) => _updateConfig(_config.copyWith(autoDnd: v)),
          ),
          if (_config.autoDnd) ...[
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Alarms Only'),
                        selected: _config.dndLevel == 0,
                        onSelected: (_) =>
                            _updateConfig(_config.copyWith(dndLevel: 0)),
                      ),
                      ChoiceChip(
                        label: const Text('Priority'),
                        selected: _config.dndLevel == 1,
                        onSelected: (_) =>
                            _updateConfig(_config.copyWith(dndLevel: 1)),
                      ),
                      ChoiceChip(
                        label: const Text('Total Silence'),
                        selected: _config.dndLevel == 2,
                        onSelected: (_) =>
                            _updateConfig(_config.copyWith(dndLevel: 2)),
                      ),
                    ],
                  ),
                ),
                if (!_status.dndGranted)
                  FilledButton.tonal(
                    onPressed: FocusGuardService.openDndSettings,
                    child: const Text('Grant'),
                  ),
              ],
            ),
          ],
          const Divider(height: 22),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primary.withAlpha(26),
                  AppStatusColors.warning.withAlpha(18),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: primary.withAlpha(65)),
            ),
            child: Row(
              children: [
                Icon(Icons.lock_rounded, color: primary, size: 20),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Strict Passcode Lock Always Active: You will set a fresh passcode on Start — Study Mode cannot be ended or minimized without it.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _permissionRow(
            title: 'Lock Shield (Display over other apps)',
            subtitle: _status.overlayGranted
                ? 'Granted — Prevents minimizing without passcode'
                : 'Required so StudyPrep blocks Home & other apps',
            granted: _status.overlayGranted,
            actionLabel: 'Grant',
            onGrant: FocusGuardService.openOverlaySettings,
          ),
          _permissionRow(
            title: 'App Monitor (Usage Access)',
            subtitle: _status.usageStatsGranted
                ? 'Granted — Works every session on HyperOS!'
                : 'Required so blocking never stops after Session 1',
            granted: _status.usageStatsGranted,
            actionLabel: 'Grant',
            onGrant: FocusGuardService.openUsageAccessSettings,
          ),
          _permissionRow(
            title: 'Accessibility Booster (Optional)',
            subtitle: _status.accessibilityConnected
                ? 'Live & Connected (split-screen guard active)'
                : 'Not connected — Primary Overlay + Usage Guard handles blocking',
            granted: _status.accessibilityConnected,
            actionLabel: 'Open',
            onGrant: FocusGuardService.openAccessibilitySettings,
          ),
        ],
      ),
    );
  }

  Widget _buildTimerConfigCard(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final presets = [1, 5, 15, 25, 45, 60, 90, 120];
    final List<PlannedTask> pendingToday = (widget.planner?.todayTasks ?? [])
        .where((t) => !t.isCompleted)
        .toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _glassBox(context, accent: primary),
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
                child: Text(
                  'Session Customization',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Deep Focus')),
                  ButtonSegment(value: true, label: Text('Pomodoro')),
                ],
                selected: {_config.pomodoroMode},
                onSelectionChanged: (s) =>
                    _updateConfig(_config.copyWith(pomodoroMode: s.first)),
              ),
            ],
          ),
          if (pendingToday.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              'Link a Planned Task From Today',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: pendingToday.take(5).map((task) {
                final bool isLinked = _linkedTarget?.plannerTaskId == task.id;
                return ChoiceChip(
                  avatar: const Icon(Icons.event_note_rounded, size: 16),
                  label: Text(
                    '${task.subjectName}: ${task.title} (${task.durationMinutes}m)',
                    overflow: TextOverflow.ellipsis,
                  ),
                  selected: isLinked,
                  onSelected: (sel) {
                    if (sel) {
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
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _quickTags.map((tag) {
              return ChoiceChip(
                label: Text(tag),
                selected: _activeTag == tag,
                onSelected: (_) {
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
                'Focus Duration',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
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
                    fontSize: 14,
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
            spacing: 8,
            runSpacing: 6,
            children: presets.map((m) {
              return ChoiceChip(
                label: Text('${m}m'),
                selected: _config.focusMinutes == m,
                onSelected: (_) =>
                    _updateConfig(_config.copyWith(focusMinutes: m)),
              );
            }).toList(),
          ),
          const Divider(height: 24),
          const Text(
            'Offline Ambient Focus Sound',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _ambientOptions.map((opt) {
              return ChoiceChip(
                avatar: Icon(opt.icon, size: 16),
                label: Text(opt.label),
                selected: _config.ambientSoundMode == opt.mode,
                onSelected: (_) => _updateConfig(
                  _config.copyWith(ambientSoundMode: opt.mode),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Keep Screen Awake During Study',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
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
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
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

  Widget _buildStartButton(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    final Color secondary = Theme.of(context).colorScheme.secondary;
    final endPreview = DateTime.now().millisecondsSinceEpoch +
        (_config.focusMinutes * 60 * 1000);
    return Column(
      children: [
        PulseGlowWrapper(
          glowColor: primary,
          borderRadius: BorderRadius.circular(20),
          child: SpringTapScale(
            onTap: () => _startStudySession(),
            child: ShimmerSweep(
              borderRadius: BorderRadius.circular(20),
              duration: const Duration(milliseconds: 3600),
              child: Container(
                width: double.infinity,
                height: 58,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primary, AppStatusColors.violet, secondary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.lock_rounded,
                        color: Colors.white, size: 22),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Enter Study Mode (${_config.focusMinutes}m • Ends ${_formatClockTime(endPreview)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: SpringTapScale(
                child: OutlinedButton.icon(
                  onPressed: () => PostStudyTestScreen.openHistory(context),
                  icon: const Icon(Icons.quiz_outlined, size: 18),
                  label: const Text('1–10 Ratings'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SpringTapScale(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      PostStudyTestScreen.openMistakeNotebook(context),
                  icon: const Icon(Icons.bookmark_remove_outlined, size: 18),
                  label: Text(
                    'Mistakes (${AssessmentStore.instance.activeMistakeCount})',
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAllowedAppsCard(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _glassBox(context, accent: AppStatusColors.success),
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
                  label: const Text('Select Apps'),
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
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Strict Zero-Apps Mode: Only StudyPrep will be allowed. Tap "Select Apps" to allow Calculator, Notes, PDF Reader, etc.',
                style: TextStyle(fontSize: 12.5),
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
      decoration: _glassBox(context, accent: AppStatusColors.info),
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
      decoration: _glassBox(context, accent: AppStatusColors.pink),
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
                  ? [color.withAlpha(48), theme.colorScheme.surface]
                  : [Colors.white.withAlpha(242), color.withAlpha(24)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: color.withAlpha(isDark ? 88 : 65),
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
