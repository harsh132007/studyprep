import 'post_study_test_screen.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:studyprep/services/focus_guard_service.dart';

class StudyModeScreen extends StatefulWidget {
  const StudyModeScreen({super.key});

  @override
  State<StudyModeScreen> createState() => _StudyModeScreenState();
}

class _StudyModeScreenState extends State<StudyModeScreen>
    with WidgetsBindingObserver {
  FocusGuardStatus _status = FocusGuardStatus.empty();
  StudyModeConfig _config = const StudyModeConfig();
  List<StudySessionRecord> _history = [];
  List<InstalledAppItem> _installedApps = [];
  bool _loading = true;
  bool _loadingApps = false;

  // Active session tracking
  Timer? _tickTimer;
  int _sessionStartMillis = 0;
  int _plannedMinutes = 45;
  int _currentCycle = 1;
  bool _isBreakPhase = false;
  int _breakEndMillis = 0;
  String _activeTag = 'Deep Focus';

  // Hold-to-stop progress for Strict Lock
  Timer? _holdTimer;
  double _holdProgress = 0.0;

  final List<String> _quickTags = const [
    'Deep Focus',
    'Mathematics',
    'Physics',
    'Chemistry',
    'Revision',
    'Mock Test',
    'Coding',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tickTimer?.cancel();
    _holdTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncNativeStatus();
    }
  }

  Future<void> _initialize() async {
    final config = await FocusGuardService.loadConfig();
    final history = await FocusGuardService.loadHistory();
    final status = await FocusGuardService.getStatus();
    final activeMeta = await FocusGuardService.loadActiveSessionMeta();

    if (!mounted) return;
    setState(() {
      _config = config;
      _history = history;
      _status = status;
      _activeTag = config.lastTag;
      _loading = false;
    });

    if (activeMeta != null) {
      _sessionStartMillis = (activeMeta['startMillis'] as num?)?.toInt() ?? 0;
      _plannedMinutes =
          (activeMeta['plannedMinutes'] as num?)?.toInt() ?? config.focusMinutes;
      _currentCycle = (activeMeta['currentCycle'] as num?)?.toInt() ?? 1;
      _activeTag = (activeMeta['tag'] ?? config.lastTag).toString();

      if (status.isActive) {
        _startTickLoop();
      } else {
        // Session auto-finished in the background via Android AlarmManager!
        await _finalizeAutoCompletedSession(activeMeta, status);
      }
    } else if (status.isActive) {
      _sessionStartMillis = DateTime.now().millisecondsSinceEpoch;
      _plannedMinutes = config.focusMinutes;
      _startTickLoop();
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
    await FocusGuardService.saveActiveSessionMeta(null);

    final startMs = (meta['startMillis'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    final plannedMins =
        (meta['plannedMinutes'] as num?)?.toInt() ?? _config.focusMinutes;
    final tag = (meta['tag'] ?? 'Deep Focus').toString();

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
    final updatedHistory = await FocusGuardService.loadHistory();

    if (!mounted) return;
    setState(() {
      _history = updatedHistory;
      _isBreakPhase = false;
    });

    _showCompletionDialog(record);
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
  }

  void _startTickLoop() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted) return;

      if (_isBreakPhase) {
        final remaining = _breakEndMillis - DateTime.now().millisecondsSinceEpoch;
        if (remaining <= 0) {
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
          // Refresh native blocked count every 5 seconds while open
          if ((now ~/ 1000) % 5 == 0) {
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

  Future<void> _startStudySession({bool isNextCycle = false}) async {
    // Refresh permissions first
    final freshStatus = await FocusGuardService.getStatus();
    if (!mounted) return;
    setState(() => _status = freshStatus);

    if (!isNextCycle) {
      final missingDnd = _config.autoDnd && !freshStatus.dndGranted;
      final missingBlocker =
          _config.enableAppBlocker && !freshStatus.accessibilityEnabled;

      if (missingDnd || missingBlocker) {
        final proceed = await _showPermissionsRequiredDialog(
          missingDnd: missingDnd,
          missingBlocker: missingBlocker,
        );
        if (!proceed) return;
      }
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final durationMs = _config.focusMinutes * 60 * 1000;
    final endTimeMillis = now + durationMs;

    await FocusGuardService.startFocusGuard(
      endTimeMillis: endTimeMillis,
      enableDnd: _config.autoDnd,
      dndLevel: _config.dndLevel,
      enableBlocker: _config.enableAppBlocker,
      allowedPackages: _config.allowedPackages,
    );

    final cycle = isNextCycle ? _currentCycle : 1;
    await FocusGuardService.saveActiveSessionMeta({
      'startMillis': now,
      'plannedMinutes': _config.focusMinutes,
      'currentCycle': cycle,
      'tag': _activeTag,
    });

    final updatedStatus = await FocusGuardService.getStatus();
    if (!mounted) return;

    setState(() {
      _status = updatedStatus;
      _sessionStartMillis = now;
      _plannedMinutes = _config.focusMinutes;
      _currentCycle = cycle;
      _isBreakPhase = false;
    });

    _startTickLoop();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Study Mode Active! Auto-DND & App Blocker armed until ${_formatClockTime(endTimeMillis)}.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleTimerNaturallyEnded() async {
    _tickTimer?.cancel();
    final stopData = await FocusGuardService.stopFocusGuard();
    if (mounted) {
  PostStudyTestScreen.launch(
    context,
    triggeredFromStudyEnd: true,
  );
    }
    
    await FocusGuardService.saveActiveSessionMeta(null);

    final blockedCount = (stopData['sessionBlockedCount'] as int?) ?? 0;
    final blockedLog =
        (stopData['sessionBlockedLog'] as List<BlockedAttempt>?) ?? [];

    final record = StudySessionRecord(
      id: 'sess_${DateTime.now().millisecondsSinceEpoch}',
      tag: _activeTag,
      plannedMinutes: _plannedMinutes,
      actualMinutes: _plannedMinutes,
      completed: true,
      blockedCount: blockedCount,
      blockedApps: _aggregateBlockedApps(blockedLog),
      startedAtMillis: _sessionStartMillis,
      endedAtMillis: DateTime.now().millisecondsSinceEpoch,
    );

    await FocusGuardService.saveSessionRecord(record);
    final updatedHistory = await FocusGuardService.loadHistory();
    final freshStatus = await FocusGuardService.getStatus();

    if (!mounted) return;
    setState(() {
      _history = updatedHistory;
      _status = freshStatus;
    });

    // If Pomodoro has more cycles, start break phase (with DND & Blocker unlocked if enabled)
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
          enableBlocker: _config.enableAppBlocker,
          allowedPackages: _config.allowedPackages,
        );
      }
      _startTickLoop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cycle $_currentCycle complete! Enjoy a ${_config.breakMinutes}m break — DND & Blocker turned OFF.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      _showCompletionDialog(record);
    }
  }

  Future<void> _stopSessionEarly() async {
    _tickTimer?.cancel();
    final stopData = await FocusGuardService.stopFocusGuard();
    await FocusGuardService.saveActiveSessionMeta(null);

    final now = DateTime.now().millisecondsSinceEpoch;
    final elapsedMins =
        ((now - _sessionStartMillis) / 60000).floor().clamp(0, _plannedMinutes);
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

    final updatedHistory = await FocusGuardService.loadHistory();
    final freshStatus = await FocusGuardService.getStatus();

    if (!mounted) return;
    setState(() {
      _history = updatedHistory;
      _status = freshStatus;
      _isBreakPhase = false;
      _holdProgress = 0.0;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Study Mode stopped. DND & App Blocker turned OFF automatically.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<bool> _showPermissionsRequiredDialog({
    required bool missingDnd,
    required bool missingBlocker,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.shield_outlined),
              SizedBox(width: 10),
              Expanded(child: Text('Enable Focus Guard Permissions')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'To apply Do Not Disturb and block non-selected apps automatically, grant these one-time Android permissions:',
                ),
                const SizedBox(height: 14),
                if (missingDnd) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.do_not_disturb_on_rounded),
                    title: const Text('1. Do Not Disturb Access'),
                    subtitle: const Text('Allows StudyPrep to toggle DND on & off automatically.'),
                    trailing: FilledButton.tonal(
                      onPressed: () => FocusGuardService.openDndSettings(),
                      child: const Text('Grant'),
                    ),
                  ),
                ],
                if (missingBlocker) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.app_blocking_rounded),
                    title: const Text('2. StudyPrep Focus Guard (Accessibility)'),
                    subtitle: const Text(
                      'Instantly blocks opening any app not in your Allowed Apps list.',
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: () =>
                          FocusGuardService.openAccessibilitySettings(),
                      child: const Text('Enable'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(ctx)
                          .colorScheme
                          .secondaryContainer
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Android 13–15 Tip ("Restricted Setting"):',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'If Android greys out the Accessibility switch, tap "App Info" below → tap the 3 dots (⋮) top-right → tap "Allow restricted settings" → then turn Accessibility ON.',
                          style: TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 6),
                        TextButton.icon(
                          onPressed: () =>
                              FocusGuardService.openAppInfoSettings(),
                          icon: const Icon(Icons.settings_applications, size: 18),
                          label: const Text('Open StudyPrep App Info'),
                        ),
                      ],
                    ),
                  ),
                ],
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
              child: const Text('Start Anyway'),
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
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search installed apps (Calculator, Notes, PDF...)',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      ),
                      onChanged: (val) => setSheetState(() => searchQuery = val),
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
                              final isChecked = selected.contains(app.packageName);
                              return CheckboxListTile(
                                value: isChecked,
                                title: Text(
                                  app.name,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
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

  void _showCompletionDialog(StudySessionRecord record) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.emoji_events_rounded, color: Colors.amber),
            SizedBox(width: 10),
            Text('Session Complete!'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Awesome discipline! You finished ${record.actualMinutes} minutes of "${record.tag}".',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Text('• Distractions Blocked: ${record.blockedCount}'),
            const Text('• Auto-DND: Turned OFF automatically'),
            const Text('• Strict App Blocker: Turned OFF automatically'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Back to StudyPrep'),
          ),
        ],
      ),
    );
  }

  void _startHoldToExit() {
    _holdTimer?.cancel();
    setState(() => _holdProgress = 0.0);
    _holdTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      setState(() {
        _holdProgress += 0.025; // ~2 seconds hold
      });
      if (_holdProgress >= 1.0) {
        timer.cancel();
        _stopSessionEarly();
      }
    });
  }

  void _cancelHoldToExit() {
    _holdTimer?.cancel();
    if (_holdProgress > 0) {
      setState(() => _holdProgress = 0.0);
    }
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
    final primary = theme.colorScheme.primary;
    final targetEnd = _isBreakPhase ? _breakEndMillis : _status.endTimeMillis;
    final totalMs =
        (_isBreakPhase ? _config.breakMinutes : _plannedMinutes) * 60 * 1000;
    final remainingMs =
        (targetEnd - DateTime.now().millisecondsSinceEpoch).clamp(0, totalMs);
    final progress = totalMs > 0 ? 1.0 - (remainingMs / totalMs) : 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            children: [
              // Top Guard Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: (_isBreakPhase ? Colors.teal : primary)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: (_isBreakPhase ? Colors.teal : primary)
                        .withValues(alpha: 0.35),
                  ),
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
                        Icon(
                          _isBreakPhase
                              ? Icons.coffee_rounded
                              : Icons.verified_user_rounded,
                          color: _isBreakPhase ? Colors.teal : primary,
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isBreakPhase
                                  ? 'Pomodoro Break (Cycle $_currentCycle/${_config.pomodoroCycles})'
                                  : 'Study Mode Guard Active • $_activeTag',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              'Auto-turns OFF at ${_formatClockTime(targetEnd)}',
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
                      children: [
                        Chip(
                          avatar: Icon(
                            Icons.do_not_disturb_on,
                            size: 16,
                            color: _status.enableDnd && !_isBreakPhase
                                ? Colors.green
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
                            color: _status.enableBlocker && !_isBreakPhase
                                ? Colors.green
                                : Colors.grey,
                          ),
                          label: Text(
                            _status.enableBlocker && !_isBreakPhase
                                ? '${_config.allowedPackages.length} Apps Allowed'
                                : 'Blocker Off',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // Big Circular Timer Ring
              SizedBox(
                width: 260,
                height: 260,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 250,
                      height: 250,
                      child: CircularProgressIndicator(
                        value: progress.clamp(0.0, 1.0),
                        strokeWidth: 14,
                        backgroundColor: primary.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _isBreakPhase ? Colors.teal : primary,
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _isBreakPhase ? 'RECHARGE BREAK' : 'FOCUS LOCKED',
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w700,
                            color: theme.hintColor,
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
                            fontWeight: FontWeight.w600,
                            color: _status.sessionBlockedCount > 0
                                ? Colors.orange
                                : Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // Allowed Apps Quick Dock
              if (_config.allowedPackages.isNotEmpty && !_isBreakPhase)
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: theme.dividerColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.apps_rounded, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'Allowed Apps Quick Dock (1-Tap Launch)',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: _config.allowedPackages.map((pkg) {
                            final name = _config.allowedAppNames[pkg] ?? pkg;
                            return ActionChip(
                              avatar: const Icon(Icons.open_in_new, size: 16),
                              label: Text(name),
                              onPressed: () => FocusGuardService.launchApp(pkg),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),

              const SizedBox(height: 20),

              // Stop / Hold-to-Exit Control
              if (_config.strictHoldToExit && !_isBreakPhase)
                GestureDetector(
                  onTapDown: (_) => _startHoldToExit(),
                  onTapUp: (_) => _cancelHoldToExit(),
                  onTapCancel: _cancelHoldToExit,
                  child: Container(
                    width: 280,
                    padding: const EdgeInsets.symmetric(
                      vertical: 16,
                      horizontal: 20,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.red.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      children: [
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.lock_open_rounded, color: Colors.red),
                            SizedBox(width: 8),
                            Text(
                              'Hold 2s to End Early',
                              style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        if (_holdProgress > 0) ...[
                          const SizedBox(height: 10),
                          LinearProgressIndicator(
                            value: _holdProgress.clamp(0.0, 1.0),
                            color: Colors.red,
                            backgroundColor: Colors.red.withValues(alpha: 0.2),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              else
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                  ),
                  onPressed: _stopSessionEarly,
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: Text(
                    _isBreakPhase ? 'End Break & Stop' : 'End Study Mode Now',
                  ),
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
            _buildFocusGuardStatusCard(context),
            const SizedBox(height: 16),
            _buildTimerConfigCard(context),
            const SizedBox(height: 16),
            _buildStartButton(context),
          ],
        );

        final rightColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAllowedAppsCard(context),
            const SizedBox(height: 16),
            _buildFocusAnalyticsCard(context),
          ],
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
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
        );
      },
    );
  }

  Widget _buildFocusGuardStatusCard(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: primary.withValues(alpha: 0.14),
                  child: Icon(Icons.shield_rounded, color: primary),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'System Focus Guard',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Auto-activates on Start & auto-disables when timer ends',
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
            const Divider(height: 24),

            // Auto-DND Toggle + Permission Badge
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Automatic Do Not Disturb (DND)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Row(
                children: [
                  Icon(
                    _status.dndGranted
                        ? Icons.check_circle
                        : Icons.warning_amber_rounded,
                    size: 15,
                    color: _status.dndGranted ? Colors.green : Colors.orange,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _status.dndGranted
                        ? 'Permission Ready'
                        : 'Tap Grant to allow Auto-DND',
                    style: TextStyle(
                      fontSize: 12,
                      color: _status.dndGranted ? Colors.green : Colors.orange,
                    ),
                  ),
                ],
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
            const SizedBox(height: 12),

            // Strict App Blocker Toggle + Permission Badge
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Strict App Blocker (Selected Apps Only)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Row(
                children: [
                  Icon(
                    _status.accessibilityEnabled
                        ? Icons.check_circle
                        : Icons.warning_amber_rounded,
                    size: 15,
                    color: _status.accessibilityEnabled
                        ? Colors.green
                        : Colors.orange,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _status.accessibilityEnabled
                          ? 'Focus Guard Service Active'
                          : 'Enable "StudyPrep Focus Guard" in Accessibility',
                      style: TextStyle(
                        fontSize: 12,
                        color: _status.accessibilityEnabled
                            ? Colors.green
                            : Colors.orange,
                      ),
                    ),
                  ),
                ],
              ),
              value: _config.enableAppBlocker,
              onChanged: (v) =>
                  _updateConfig(_config.copyWith(enableAppBlocker: v)),
            ),
            if (_config.enableAppBlocker && !_status.accessibilityEnabled)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: FocusGuardService.openAccessibilitySettings,
                    icon: const Icon(Icons.accessibility_new, size: 18),
                    label: const Text('Enable Focus Guard'),
                  ),
                  OutlinedButton.icon(
                    onPressed: FocusGuardService.openAppInfoSettings,
                    icon: const Icon(Icons.info_outline, size: 18),
                    label: const Text('Unlock Restricted Setting'),
                  ),
                ],
              ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Strict Lock (Hold 2s to Exit Early)',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              subtitle: const Text(
                'Prevents accidental or impulsive quitting mid-session',
                style: TextStyle(fontSize: 12),
              ),
              value: _config.strictHoldToExit,
              onChanged: (v) =>
                  _updateConfig(_config.copyWith(strictHoldToExit: v)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimerConfigCard(BuildContext context) {
    final theme = Theme.of(context);
    final presets = [15, 25, 45, 60, 90, 120];

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Session Customization',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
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
            const SizedBox(height: 16),

            // Focus Tag Chips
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

            // Duration Slider & Quick Chips
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Focus Duration',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                Text(
                  '${_config.focusMinutes} min',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            Slider(
              value: _config.focusMinutes.toDouble().clamp(5, 240),
              min: 5,
              max: 240,
              divisions: 47,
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
      ),
    );
  }

  Widget _buildStartButton(BuildContext context) {
    final endPreview = DateTime.now().millisecondsSinceEpoch +
        (_config.focusMinutes * 60 * 1000);
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        onPressed: () => _startStudySession(),
        icon: const Icon(Icons.play_arrow_rounded, size: 28),
        label: Text(
          'Enter Study Mode (${_config.focusMinutes}m • Ends ${_formatClockTime(endPreview)})',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Widget _buildAllowedAppsCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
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
                        'Allowed Apps Whitelist',
                        style: TextStyle(
                          fontSize: 17,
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
                FilledButton.tonalIcon(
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
      ),
    );
  }

  Widget _buildFocusAnalyticsCard(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();

    int todayMinutes = 0;
    int totalMinutes = 0;
    int completedCount = 0;
    int totalBlocked = 0;
    final Map<String, int> topDistractions = {};

    for (final s in _history) {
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

    final completionRate = _history.isEmpty
        ? 100
        : ((completedCount / _history.length) * 100).round();

    final sortedDistractions = topDistractions.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Focus & Distraction Analytics',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _metricTile(context, 'Today', '${todayMinutes}m', Icons.today),
                const SizedBox(width: 10),
                _metricTile(
                  context,
                  'Total Focus',
                  '${(totalMinutes / 60).toStringAsFixed(1)}h',
                  Icons.timer_outlined,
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
                  Icons.verified_outlined,
                ),
                const SizedBox(width: 10),
                _metricTile(
                  context,
                  'Blocked',
                  '$totalBlocked',
                  Icons.gpp_good_outlined,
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
                              color: Colors.orange,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 6,
                          color: Colors.orange,
                          backgroundColor: Colors.orange.withValues(alpha: 0.15),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            if (_history.isNotEmpty) ...[
              const Divider(height: 24),
              const Text(
                'Recent Focus Sessions',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              ..._history.take(4).map((s) {
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    s.completed ? Icons.check_circle : Icons.pause_circle,
                    color: s.completed ? Colors.green : Colors.orange,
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
      ),
    );
  }

  Widget _metricTile(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(fontSize: 11.5, color: theme.hintColor),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
