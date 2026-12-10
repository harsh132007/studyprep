import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_settings.dart';
import '../services/focus_guard_service.dart';
import '../services/reminder_service.dart';
import '../services/student_sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/study_animations.dart';
import 'developers_screen.dart';

class CustomizationScreen extends StatefulWidget {
  final AppSettingsController settings;

  const CustomizationScreen({
    super.key,
    required this.settings,
  });

  @override
  State<CustomizationScreen> createState() => _CustomizationScreenState();
}

class _CustomizationScreenState extends State<CustomizationScreen>
    with WidgetsBindingObserver {
  late final TextEditingController _nameController;
  late final TextEditingController _classController;
  late final TextEditingController _ambitionController;
  late final TextEditingController _examController;
  late final TextEditingController _secondaryExamController;
  late final TextEditingController _taglineController;
  bool _syncing = false;
  bool _notifPermissionGranted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _nameController = TextEditingController(text: widget.settings.studentName);
    _classController =
        TextEditingController(text: widget.settings.studentClass);
    _ambitionController =
        TextEditingController(text: widget.settings.studentAmbition);
    _examController = TextEditingController(text: widget.settings.examName);
    _secondaryExamController =
        TextEditingController(text: widget.settings.secondaryExamName);
    _taglineController = TextEditingController(text: widget.settings.tagline);
    _refreshNotificationPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nameController.dispose();
    _classController.dispose();
    _ambitionController.dispose();
    _examController.dispose();
    _secondaryExamController.dispose();
    _taglineController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshNotificationPermission();
    }
  }

  Future<void> _refreshNotificationPermission() async {
    final bool ok = await ReminderService.isPermissionGranted();
    if (!mounted) return;
    setState(() => _notifPermissionGranted = ok);
  }

  Future<void> _requestNotificationPermission() async {
    final bool ok = await ReminderService.requestPermission();
    if (!mounted) return;
    setState(() => _notifPermissionGranted = ok);
    if (!ok) {
      await ReminderService.openNotificationSettings();
    } else {
      await widget.settings.syncRemindersToNative();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notifications enabled! Daily & 24h reminders are armed.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _pickDailyReminderTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: widget.settings.dailyReminderHour,
        minute: widget.settings.dailyReminderMinute,
      ),
    );
    if (picked != null) {
      await widget.settings.setDailyReminder(
        enabled: true,
        hour: picked.hour,
        minute: picked.minute,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Daily Study Reminder set for ${widget.settings.dailyReminderTimeLabel}!',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _sendTestNotification() async {
    if (!_notifPermissionGranted) {
      final bool granted = await ReminderService.requestPermission();
      if (!mounted) return;
      setState(() => _notifPermissionGranted = granted);
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Please allow notifications first so reminders can show.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        await ReminderService.openNotificationSettings();
        return;
      }
    }
    await widget.settings.syncRemindersToNative();
    final bool sent = await ReminderService.sendTestNotification();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'Test notification sent! Check your notification shade.'
              : 'Notifications are blocked in Android settings — tap Grant to enable.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatMinutes(int mins) {
    final int h = mins ~/ 60;
    final int m = mins % 60;
    if (m == 0) return '${h}h 00m';
    return '${h}h ${m}m';
  }

  String _formatDate(DateTime date) {
    const List<String> months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Future<void> _pickExamDate({bool isSecondary = false}) async {
    final DateTime now = DateTime.now();
    final DateTime current = isSecondary
        ? widget.settings.secondaryExamDate
        : widget.settings.examDate;
    final DateTime initial =
        current.isBefore(now) ? now.add(const Duration(days: 1)) : current;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: DateTime(now.year + 5),
    );

    if (picked != null) {
      if (isSecondary) {
        widget.settings.setSecondaryExam(date: picked);
      } else {
        widget.settings.setExamDate(picked);
      }
    }
  }

  Future<void> _saveProfileDetails() async {
    widget.settings.updateProfile(
      newName: _nameController.text,
      newExamName: _examController.text,
      newTagline: _taglineController.text,
      newSecondaryExamName: _secondaryExamController.text,
      newStudentClass: _classController.text,
      newStudentAmbition: _ambitionController.text,
      autoSync: false,
    );

    if (!StudentSyncService.isConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Profile saved! (Google Sheet URL not configured in student_sync_service.dart)',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _syncing = true);
    final StudentSyncResult result = await widget.settings.syncProfileNow();
    if (!mounted) return;
    setState(() => _syncing = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Profile saved & synced to Google Sheet!'
              : 'Saved locally. Sheet sync issue: ${result.message}',
        ),
        backgroundColor: result.ok ? Colors.green.shade700 : Colors.red.shade700,
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static const MethodChannel _nativeChannel =
      MethodChannel('com.example.studyprep/focus_guard');

  Future<String> _buildBackupJsonString() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> dataMap = {};
    for (final String key in prefs.getKeys()) {
      if (key.startsWith('sp_') || key.startsWith('studyprep_')) {
        if (key == 'studyprep_gemini_api_key') continue;
        dataMap[key] = prefs.get(key);
      }
    }
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'StudyPrep',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'data': dataMap,
    });
  }

  Future<bool> _applyBackupJsonString(String rawJson) async {
    final dynamic decoded = jsonDecode(rawJson.trim());
    if (decoded is! Map ||
        decoded['app'] != 'StudyPrep' ||
        decoded['data'] is! Map) {
      return false;
    }

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> dataMap =
        Map<String, dynamic>.from(decoded['data'] as Map);

    for (final MapEntry<String, dynamic> entry in dataMap.entries) {
      final String k = entry.key;
      final dynamic v = entry.value;
      if (v is String) {
        await prefs.setString(k, v);
      } else if (v is int) {
        await prefs.setInt(k, v);
      } else if (v is bool) {
        await prefs.setBool(k, v);
      } else if (v is double) {
        await prefs.setDouble(k, v);
      } else if (v is List) {
        await prefs.setStringList(k, v.map((e) => e.toString()).toList());
      }
    }

    await widget.settings.load();
    await FocusSessionController.instance.ensureLoaded(forceReload: true);
    if (mounted) {
      _nameController.text = widget.settings.studentName;
      _classController.text = widget.settings.studentClass;
      _ambitionController.text = widget.settings.studentAmbition;
      _examController.text = widget.settings.examName;
      _secondaryExamController.text = widget.settings.secondaryExamName;
      _taglineController.text = widget.settings.tagline;
    }
    return true;
  }

  Future<void> _saveBackupToJsonFile() async {
    final String jsonStr = await _buildBackupJsonString();
    final DateTime now = DateTime.now();
    final String stamp =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final String fileName = 'StudyPrep_Backup_$stamp.json';

    try {
      final bool? saved = await _nativeChannel.invokeMethod<bool>(
        'exportBackupFile',
        {'json': jsonStr, 'fileName': fileName},
      );
      if (!mounted) return;
      if (saved == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved backup file "$fileName" cleanly!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      await _exportBackupJson();
    }
  }

  Future<void> _loadBackupFromJsonFile() async {
    try {
      final String? content =
          await _nativeChannel.invokeMethod<String>('importBackupFile');
      if (!mounted || content == null || content.trim().isEmpty) return;
      final bool ok = await _applyBackupJsonString(content);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Backup file restored! Restart app once if Syllabus/Planner need a fresh reload.'
                : 'Invalid file — please pick a StudyPrep .json backup file.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not read backup file. Try Paste Backup JSON instead.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _pinHomeScreenWidget() async {
    HapticFeedback.selectionClick();
    final AppSettingsController s = widget.settings;
    try {
      await _nativeChannel.invokeMethod<bool>('syncHomeWidget', {
        'examName': s.examName,
        'daysLeft': s.daysUntilExam,
        'streakDays': 0,
        'todayDone': 0,
        'todayTotal': 0,
        'studiedLabel': '0m',
        'buddyEmoji': s.currentBuddy.emoji,
        'dailyPct': 0,
      });
      final bool? pinned =
          await _nativeChannel.invokeMethod<bool>('requestPinHomeWidget');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pinned == true
                ? 'Confirm "Add" in the popup to pin StudyPrep Countdown on your Home Screen!'
                : 'Long-press your tablet/phone Home Screen → Widgets → StudyPrep Exam Countdown.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Long-press your Home Screen → Widgets → StudyPrep Exam Countdown.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _exportBackupJson() async {
    final String jsonStr = await _buildBackupJsonString();

    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.backup_rounded),
            SizedBox(width: 8),
            Expanded(child: Text('Backup Copied to Clipboard!')),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your entire StudyPrep backup (Syllabus, Planner, Focus History, Mistake Notebook, and Settings) has been copied to your clipboard. Paste it into Notes, Google Keep, or Drive to keep it safe forever!',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              Container(
                height: 160,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    jsonStr,
                    style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreBackupJson() async {
    final TextEditingController jsonCtrl = TextEditingController();
    String? errMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.restore_page_rounded),
                SizedBox(width: 8),
                Expanded(child: Text('Restore From Backup JSON')),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Paste your saved StudyPrep backup JSON below to restore your data:',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: jsonCtrl,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      hintText: '{ "app": "StudyPrep", "data": { ... } }',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ClipboardData? clip =
                          await Clipboard.getData(Clipboard.kTextPlain);
                      if (clip?.text != null) {
                        setDialogState(() {
                          jsonCtrl.text = clip!.text!;
                        });
                      }
                    },
                    icon: const Icon(Icons.content_paste_rounded, size: 17),
                    label: const Text('Paste From Clipboard'),
                  ),
                  if (errMsg != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errMsg!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppStatusColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  try {
                    final dynamic decoded = jsonDecode(jsonCtrl.text.trim());
                    if (decoded is! Map ||
                        decoded['app'] != 'StudyPrep' ||
                        decoded['data'] is! Map) {
                      setDialogState(() {
                        errMsg =
                            'Invalid backup format. Make sure you pasted a valid StudyPrep JSON backup.';
                      });
                      return;
                    }

                    final SharedPreferences prefs =
                        await SharedPreferences.getInstance();
                    final Map<String, dynamic> dataMap =
                        Map<String, dynamic>.from(decoded['data'] as Map);

                    for (final MapEntry<String, dynamic> entry
                        in dataMap.entries) {
                      final String k = entry.key;
                      final dynamic v = entry.value;
                      if (v is String) {
                        await prefs.setString(k, v);
                      } else if (v is int) {
                        await prefs.setInt(k, v);
                      } else if (v is bool) {
                        await prefs.setBool(k, v);
                      } else if (v is double) {
                        await prefs.setDouble(k, v);
                      } else if (v is List) {
                        await prefs.setStringList(
                            k, v.map((e) => e.toString()).toList());
                      }
                    }

                    await widget.settings.load();
                    await FocusSessionController.instance
                        .ensureLoaded(forceReload: true);

                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) {
                      _nameController.text = widget.settings.studentName;
                      _classController.text = widget.settings.studentClass;
                      _ambitionController.text =
                          widget.settings.studentAmbition;
                      _examController.text = widget.settings.examName;
                      _secondaryExamController.text =
                          widget.settings.secondaryExamName;
                      _taglineController.text = widget.settings.tagline;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Backup restored! Restart the app once if Syllabus/Planner items need a fresh reload.',
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  } catch (_) {
                    setDialogState(() {
                      errMsg =
                          'Could not parse JSON. Check that the entire backup text was copied.';
                    });
                  }
                },
                child: const Text('Restore Now'),
              ),
            ],
          );
        },
      ),
    );
    jsonCtrl.dispose();
  }

  Future<void> _resetFocusAndTestHistoryOnly() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Focus & Test History?'),
        content: const Text(
          'This resets your Focus Guard session logs, 1–10 test reports, Mistake Notebook, and Revision logs back to zero—while keeping your Syllabus, Planner, and Gemini API key untouched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppStatusColors.danger,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear History'),
          ),
        ],
      ),
    );

    if (ok != true) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove('studyprep_focus_sessions_v1');
    await prefs.remove('studyprep_assessments_v1');
    await prefs.remove('studyprep_mistake_notebook_v1');
    await prefs.remove('studyprep_revision_log_v1');
    await prefs.remove('studyprep_doubt_notes_v1');
    await FocusSessionController.instance.ensureLoaded(forceReload: true);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Focus & test history cleared cleanly!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmReset() async {
    final bool? shouldReset = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Appearance & Goals?'),
        content: const Text(
          'This restores the default theme, accent color, targets, and dashboard layout (your Syllabus & tests stay safe).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (shouldReset == true) {
      widget.settings.resetToDefaults();
      _nameController.text = widget.settings.studentName;
      _classController.text = widget.settings.studentClass;
      _ambitionController.text = widget.settings.studentAmbition;
      _examController.text = widget.settings.examName;
      _secondaryExamController.text = widget.settings.secondaryExamName;
      _taglineController.text = widget.settings.tagline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) {
        final AppSettingsController s = widget.settings;
        final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
        final bool isDark = s.isDarkOrAmoled;
        final bool isAmoled = s.themeModeIndex == 2;
        final Color primary = s.accentColor;
        final Color secondary = s.secondaryColor;

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primary, AppStatusColors.pink],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Customization Studio',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(2.5),
              child: AnimatedGradientBar(
                height: 2.5,
                colors: [
                  primary.withAlpha(190),
                  AppStatusColors.pink.withAlpha(145),
                  secondary.withAlpha(175),
                ],
              ),
            ),
            actions: [
              TextButton.icon(
                onPressed: _confirmReset,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Reset Style'),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: AmbientAuraBackdrop(
            primary: primary,
            secondary: secondary,
            isDark: isDark,
            isAmoled: isAmoled,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // LIVE SCHOLAR PASS PREVIEW HERO
                      StaggeredEntrance(
                        delayMs: 0,
                        child: _buildLiveScholarPass(s, primary, secondary),
                      ),
                      const SizedBox(height: 18),

                      // SECTION 1: SMART NOTIFICATIONS & 24-HOUR INACTIVITY REMINDER
                      StaggeredEntrance(
                        delayMs: 60,
                        child: _SectionCard(
                          title: 'Smart Notifications & 24h Reminders',
                          subtitle:
                              'Stay consistent with daily nudges and an automatic reminder if you skip opening StudyPrep for 24 hours.',
                          icon: Icons.notifications_active_rounded,
                          accentColor: AppStatusColors.warning,
                          gradientEnd: AppStatusColors.pink,
                          palette: palette,
                          isDark: isDark,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: (_notifPermissionGranted
                                          ? AppStatusColors.success
                                          : AppStatusColors.warning)
                                      .withAlpha(24),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: (_notifPermissionGranted
                                            ? AppStatusColors.success
                                            : AppStatusColors.warning)
                                        .withAlpha(85),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _notifPermissionGranted
                                          ? Icons.check_circle_rounded
                                          : Icons.notifications_off_rounded,
                                      color: _notifPermissionGranted
                                          ? AppStatusColors.success
                                          : AppStatusColors.warning,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _notifPermissionGranted
                                            ? 'Notification Permission Active'
                                            : 'Allow notifications so StudyPrep can remind you!',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (!_notifPermissionGranted)
                                      SpringTapScale(
                                        child: FilledButton.tonal(
                                          onPressed:
                                              _requestNotificationPermission,
                                          child: const Text('Grant'),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  'Daily Study Reminder',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  s.dailyReminderEnabled
                                      ? 'Reminds you every day at ${s.dailyReminderTimeLabel}'
                                      : 'Turned off',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                value: s.dailyReminderEnabled,
                                onChanged: (v) =>
                                    s.setDailyReminder(enabled: v),
                              ),
                              if (s.dailyReminderEnabled)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: SpringTapScale(
                                    child: OutlinedButton.icon(
                                      onPressed: _pickDailyReminderTime,
                                      icon: const Icon(
                                          Icons.access_time_rounded,
                                          size: 18),
                                      label: Text(
                                        'Reminder Time: ${s.dailyReminderTimeLabel}',
                                      ),
                                    ),
                                  ),
                                ),
                              const Divider(height: 22),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  '24-Hour Inactivity Reminder',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  s.inactivityReminderEnabled
                                      ? 'Sends a comeback reminder if you don\'t enter StudyPrep for ${s.inactivityHours} hours'
                                      : 'Turned off',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                value: s.inactivityReminderEnabled,
                                onChanged: (v) =>
                                    s.setInactivityReminder(enabled: v),
                              ),
                              if (s.inactivityReminderEnabled) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  children: [12, 24, 48].map((hrs) {
                                    return ChoiceChip(
                                      label: Text(
                                        hrs == 24
                                            ? '24 Hours (Recommended)'
                                            : '$hrs Hours',
                                      ),
                                      selected: s.inactivityHours == hrs,
                                      onSelected: (_) =>
                                          s.setInactivityReminder(hours: hrs),
                                    );
                                  }).toList(),
                                ),
                              ],
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                  SpringTapScale(
                                    child: FilledButton.tonalIcon(
                                      onPressed: _sendTestNotification,
                                      icon: const Icon(
                                        Icons.send_time_extension_rounded,
                                        size: 18,
                                      ),
                                      label:
                                          const Text('Send Test Notification'),
                                    ),
                                  ),
                                  SpringTapScale(
                                    child: OutlinedButton.icon(
                                      onPressed: ReminderService
                                          .openNotificationSettings,
                                      icon: const Icon(Icons.settings_outlined,
                                          size: 18),
                                      label:
                                          const Text('Android Sound Settings'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // SECTION 2: APPEARANCE & THEME
                      StaggeredEntrance(
                        delayMs: 120,
                        child: _SectionCard(
                          title: 'Appearance & Theme',
                          subtitle:
                              'Changes apply immediately and save automatically.',
                          icon: Icons.palette_rounded,
                          accentColor: primary,
                          gradientEnd: AppStatusColors.violet,
                          palette: palette,
                          isDark: isDark,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Theme Mode',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _ThemeModeOption(
                                      label: 'Light',
                                      icon: Icons.light_mode_rounded,
                                      isSelected: s.themeModeIndex == 0,
                                      accentColor: primary,
                                      palette: palette,
                                      onTap: () => s.setThemeMode(0),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _ThemeModeOption(
                                      label: 'Cosmic Dark',
                                      icon: Icons.dark_mode_rounded,
                                      isSelected: s.themeModeIndex == 1,
                                      accentColor: primary,
                                      palette: palette,
                                      onTap: () => s.setThemeMode(1),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _ThemeModeOption(
                                      label: 'AMOLED',
                                      icon: Icons.contrast_rounded,
                                      isSelected: s.themeModeIndex == 2,
                                      accentColor: primary,
                                      palette: palette,
                                      onTap: () => s.setThemeMode(2),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              Text(
                                'Brand Accent Color (${s.currentAccent.name})',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children:
                                    List.generate(kAccentPresets.length, (i) {
                                  final AccentPreset preset = kAccentPresets[i];
                                  final bool selected = i == s.accentColorIndex;
                                  return SpringTapScale(
                                    onTap: () => s.setAccentColor(i),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? preset.color.withAlpha(36)
                                            : palette.surfaceAlt,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: selected
                                              ? preset.color
                                              : palette.border,
                                          width: selected ? 2 : 1,
                                        ),
                                        boxShadow: selected
                                            ? [
                                                BoxShadow(
                                                  color: preset.color
                                                      .withAlpha(65),
                                                  blurRadius: 12,
                                                ),
                                              ]
                                            : null,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 18,
                                            height: 18,
                                            decoration: BoxDecoration(
                                              color: preset.color,
                                              shape: BoxShape.circle,
                                            ),
                                            child: selected
                                                ? const Icon(
                                                    Icons.check_rounded,
                                                    color: Colors.white,
                                                    size: 13,
                                                  )
                                                : null,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            preset.name,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: selected
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ),
                              const SizedBox(height: 16),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  'Compact Dashboard Density',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  'Tighter spacing so more stats fit on your tablet screen.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                value: s.isCompactDensity,
                                onChanged: s.setCompactDensity,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // SECTION 3: STUDENT PROFILE, BUDDY & DUAL COUNTDOWNS
                      StaggeredEntrance(
                        delayMs: 180,
                        child: _SectionCard(
                          title: 'Student Profile, Ambition & Countdowns',
                          subtitle:
                              'Personalize your Study Buddy, class, dream ambition, and exam goals.',
                          icon: Icons.flag_rounded,
                          accentColor: AppStatusColors.info,
                          gradientEnd: primary,
                          palette: palette,
                          isDark: isDark,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Study Buddy Avatar',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children:
                                    List.generate(kStudyBuddies.length, (i) {
                                  final StudyBuddyPreset b = kStudyBuddies[i];
                                  final bool sel = i == s.avatarIndex;
                                  return ChoiceChip(
                                    label: Text('${b.emoji} ${b.name}'),
                                    selected: sel,
                                    onSelected: (_) => s.setAvatarIndex(i),
                                  );
                                }),
                              ),
                              const SizedBox(height: 14),
                              TextField(
                                controller: _nameController,
                                decoration: const InputDecoration(
                                  labelText: 'Your Name',
                                  prefixIcon:
                                      Icon(Icons.person_outline_rounded),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _classController,
                                decoration: const InputDecoration(
                                  labelText: 'Class / Grade / Course',
                                  hintText: 'e.g., Class 12, B.Tech 2nd Year',
                                  prefixIcon: Icon(Icons.class_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _ambitionController,
                                decoration: const InputDecoration(
                                  labelText: 'Your Big Ambition / Dream',
                                  hintText:
                                      'e.g., Become a Doctor, IIT Engineer, IAS Officer',
                                  prefixIcon: Icon(Icons.stars_rounded),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _examController,
                                decoration: const InputDecoration(
                                  labelText:
                                      'Primary Target Exam (e.g., JEE, NEET, UPSC, Boards)',
                                  prefixIcon: Icon(Icons.school_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _taglineController,
                                decoration: const InputDecoration(
                                  labelText: 'Personal Motivational Tagline',
                                  prefixIcon: Icon(Icons.auto_awesome_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: primary.withAlpha(28),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.event_rounded,
                                    color: primary,
                                  ),
                                ),
                                title: const Text(
                                  'Primary Exam Date',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  '${_formatDate(s.examDate)} • ${s.daysUntilExam} days remaining',
                                  style:
                                      TextStyle(color: palette.textSecondary),
                                ),
                                trailing: OutlinedButton(
                                  onPressed: () =>
                                      _pickExamDate(isSecondary: false),
                                  child: const Text('Change'),
                                ),
                              ),
                              const Divider(height: 22),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  'Secondary Exam / Milestone Countdown',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  'Show a second countdown badge on Home (e.g., Pre-Boards or Mock Test)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                value: s.hasSecondaryExam,
                                onChanged: (v) =>
                                    s.setSecondaryExam(enabled: v),
                              ),
                              if (s.hasSecondaryExam) ...[
                                const SizedBox(height: 8),
                                TextField(
                                  controller: _secondaryExamController,
                                  decoration: const InputDecoration(
                                    labelText: 'Secondary Milestone Name',
                                    prefixIcon: Icon(Icons.flag_outlined),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: secondary.withAlpha(28),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.event_available_rounded,
                                      color: secondary,
                                    ),
                                  ),
                                  title: const Text(
                                    'Secondary Milestone Date',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  subtitle: Text(
                                    '${_formatDate(s.secondaryExamDate)} • ${s.daysUntilSecondaryExam} days remaining',
                                    style:
                                        TextStyle(color: palette.textSecondary),
                                  ),
                                  trailing: OutlinedButton(
                                    onPressed: () =>
                                        _pickExamDate(isSecondary: true),
                                    child: const Text('Change'),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                alignment: WrapAlignment.end,
                                children: [
                                  SpringTapScale(
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.of(context).pop();
                                        s.replayOnboarding();
                                      },
                                      icon: const Icon(
                                          Icons.waving_hand_rounded,
                                          size: 18),
                                      label:
                                          const Text('Replay Welcome Screen'),
                                    ),
                                  ),
                                  SpringTapScale(
                                    child: FilledButton.icon(
                                      onPressed:
                                          _syncing ? null : _saveProfileDetails,
                                      icon: _syncing
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Icon(Icons.save_rounded,
                                              size: 18),
                                      label: Text(
                                        _syncing
                                            ? 'Syncing...'
                                            : 'Save & Sync to Sheet',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 28),
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Daily Study Target',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [primary, secondary],
                                      ),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      _formatMinutes(s.dailyTargetMinutes),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                value: s.dailyTargetMinutes.toDouble(),
                                min: 60,
                                max: 720,
                                divisions: 22,
                                label: _formatMinutes(s.dailyTargetMinutes),
                                onChanged: (val) =>
                                    s.setDailyTargetMinutes(val.round()),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // SECTION 4: DASHBOARD WIDGETS
                      StaggeredEntrance(
                        delayMs: 240,
                        child: _SectionCard(
                          title: 'Dashboard Widgets',
                          subtitle:
                              'Show only the sections you want on your Home screen.',
                          icon: Icons.dashboard_customize_rounded,
                          accentColor: AppStatusColors.violet,
                          gradientEnd: AppStatusColors.pink,
                          palette: palette,
                          isDark: isDark,
                          child: Column(
                            children: [
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Exam Countdown Banner'),
                                subtitle: Text(
                                  'Welcome header with exam days left & Study Mode launch',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                value: s.showHeroCountdown,
                                onChanged: (v) =>
                                    s.setWidgetVisibility(hero: v),
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title:
                                    const Text('7-Day Focus Analytics Chart'),
                                subtitle: Text(
                                  'Interactive daily focus bar chart with tap inspector',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                value: s.showWeeklyChart,
                                onChanged: (v) =>
                                    s.setWidgetVisibility(weeklyChart: v),
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Smart Study Insight Banner'),
                                subtitle: Text(
                                  'Actionable daily study pace and subject focus advice',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                value: s.showInsightsBanner,
                                onChanged: (v) =>
                                    s.setWidgetVisibility(insights: v),
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Syllabus Snapshot Card'),
                                subtitle: Text(
                                  'Quick progress bars for each subject',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                value: s.showSubjectBreakdown,
                                onChanged: (v) =>
                                    s.setWidgetVisibility(subjects: v),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // SECTION 4B: ANDROID HOME SCREEN WIDGET
                      StaggeredEntrance(
                        delayMs: 280,
                        child: _SectionCard(
                          title: 'Android Home Screen Widget',
                          subtitle:
                              'Pin your live Exam Countdown, Streak & Today\'s Progress right onto your Home Screen.',
                          icon: Icons.widgets_rounded,
                          accentColor: AppStatusColors.violet,
                          gradientEnd: AppStatusColors.pink,
                          palette: palette,
                          isDark: isDark,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF111834),
                                      Color(0xFF1E1B4B),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: primary.withAlpha(110),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'STUDYPREP • LIVE WIDGET PREVIEW',
                                            style: TextStyle(
                                              color: Color(0xFFA5B4FC),
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.8,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${s.currentBuddy.emoji} ${s.examName}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          const Text(
                                            '🔥 Live Streak • Today\'s Progress',
                                            style: TextStyle(
                                              color: Color(0xFFFCD34D),
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            primary,
                                            AppStatusColors.pink,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Column(
                                        children: [
                                          Text(
                                            '${s.daysUntilExam}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 20,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          const Text(
                                            'DAYS LEFT',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              SpringTapScale(
                                child: SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: _pinHomeScreenWidget,
                                    icon: const Icon(
                                      Icons.add_to_home_screen_rounded,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Add Widget to Home Screen',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // SECTION 5: DATA, BACKUP & SELECTIVE RESET
                      StaggeredEntrance(
                        delayMs: 320,
                        child: _SectionCard(
                          title: 'Data, .json File Backup & Reset',
                          subtitle:
                              'Save or restore a real .json backup file directly to Downloads or Google Drive.',
                          icon: Icons.cloud_done_rounded,
                          accentColor: AppStatusColors.success,
                          gradientEnd: AppStatusColors.info,
                          palette: palette,
                          isDark: isDark,
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              SpringTapScale(
                                child: FilledButton.icon(
                                  onPressed: _saveBackupToJsonFile,
                                  icon: const Icon(Icons.save_alt_rounded,
                                      size: 18),
                                  label: const Text('Save .json File'),
                                ),
                              ),
                              SpringTapScale(
                                child: FilledButton.tonalIcon(
                                  onPressed: _loadBackupFromJsonFile,
                                  icon: const Icon(Icons.folder_open_rounded,
                                      size: 18),
                                  label: const Text('Load .json File'),
                                ),
                              ),
                              SpringTapScale(
                                child: OutlinedButton.icon(
                                  onPressed: _exportBackupJson,
                                  icon: const Icon(Icons.copy_rounded, size: 17),
                                  label: const Text('Copy Text'),
                                ),
                              ),
                              SpringTapScale(
                                child: OutlinedButton.icon(
                                  onPressed: _restoreBackupJson,
                                  icon: const Icon(Icons.content_paste_rounded,
                                      size: 17),
                                  label: const Text('Paste Text'),
                                ),
                              ),
                              SpringTapScale(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppStatusColors.danger,
                                  ),
                                  onPressed: _resetFocusAndTestHistoryOnly,
                                  icon: const Icon(Icons.delete_sweep_rounded,
                                      size: 18),
                                  label:
                                      const Text('Clear Focus & Test History'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // SECTION 6: DEVELOPERS SPACE
                      StaggeredEntrance(
                        delayMs: 360,
                        child: _SectionCard(
                          title: 'Developers Space',
                          subtitle:
                              'Crafted by Harsh Vardhan Patel & Saket Mishra • JNV Class 12th (Batch 2020–2027).',
                          icon: Icons.code_rounded,
                          accentColor: AppStatusColors.pink,
                          gradientEnd: AppStatusColors.violet,
                          palette: palette,
                          isDark: isDark,
                          child: SpringTapScale(
                            child: SizedBox(
                              width: double.infinity,
                              child: FilledButton.tonalIcon(
                                onPressed: () {
                                  Navigator.of(context).push(
                                    SmoothPageRoute(
                                      style: SmoothRouteStyle.bloom,
                                      builder: (_) =>
                                          DevelopersScreen(settings: s),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.auto_awesome_rounded,
                                    size: 18),
                                label: const Text('Meet the Developers'),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLiveScholarPass(
    AppSettingsController s,
    Color primary,
    Color secondary,
  ) {
    final Color mid =
        Color.lerp(primary, AppStatusColors.violet, 0.5) ?? primary;
    return NeonCometBorder(
      primaryColor: Colors.white.withAlpha(210),
      secondaryColor: Colors.amberAccent,
      borderRadius: 24,
      strokeWidth: 2.0,
      child: ShimmerSweep(
        borderRadius: BorderRadius.circular(24),
        duration: const Duration(milliseconds: 4400),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primary, mid, secondary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: primary.withAlpha(80),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              GentleFloat(
                distance: 4.0,
                child: Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(46),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withAlpha(140),
                      width: 2,
                    ),
                  ),
                  child: Text(
                    s.currentBuddy.emoji,
                    style: const TextStyle(fontSize: 28),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LIVE THEME & PROFILE PREVIEW',
                      style: TextStyle(
                        color: Colors.white.withAlpha(200),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '${s.examName} (${s.daysUntilExam}d left) • ${s.themeModeLabel} • ${s.currentAccent.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withAlpha(228),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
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

class _SectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final Color gradientEnd;
  final AppPalette palette;
  final bool isDark;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.gradientEnd,
    required this.palette,
    required this.isDark,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? accentColor.withAlpha(72) : accentColor.withAlpha(50),
          width: 1.15,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withAlpha(isDark ? 24 : 20),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [accentColor, gradientEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: accentColor.withAlpha(72),
                      blurRadius: 9,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _ThemeModeOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final Color accentColor;
  final AppPalette palette;
  final VoidCallback onTap;

  const _ThemeModeOption({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.accentColor,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SpringTapScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withAlpha(32) : palette.surfaceAlt,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isSelected ? accentColor : palette.border,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: accentColor.withAlpha(65),
                    blurRadius: 12,
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? accentColor : palette.textSecondary,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? accentColor : palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
