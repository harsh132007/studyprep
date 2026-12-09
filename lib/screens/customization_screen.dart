import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_settings.dart';
import '../services/focus_guard_service.dart';
import '../services/reminder_service.dart';
import '../services/student_sync_service.dart';
import '../theme/app_theme.dart';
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
            content: Text('Please allow notifications first so reminders can show.'),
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

  Future<void> _exportBackupJson() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> dataMap = {};
    for (final String key in prefs.getKeys()) {
      if (key.startsWith('sp_') || key.startsWith('studyprep_')) {
        if (key == 'studyprep_gemini_api_key') continue;
        dataMap[key] = prefs.get(key);
      }
    }

    final String jsonStr = const JsonEncoder.withIndent('  ').convert({
      'app': 'StudyPrep',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'data': dataMap,
    });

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

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Customization Studio',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, color: palette.border),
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
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // SECTION 1: SMART NOTIFICATIONS & 24-HOUR INACTIVITY REMINDER
                    _SectionCard(
                      title: 'Smart Notifications & 24h Reminders',
                      subtitle:
                          'Stay consistent with daily nudges and an automatic reminder if you skip opening StudyPrep for 24 hours.',
                      icon: Icons.notifications_active_rounded,
                      accentColor: s.accentColor,
                      palette: palette,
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
                                  FilledButton.tonal(
                                    onPressed: _requestNotificationPermission,
                                    child: const Text('Grant'),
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
                            onChanged: (v) => s.setDailyReminder(enabled: v),
                          ),
                          if (s.dailyReminderEnabled)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                onPressed: _pickDailyReminderTime,
                                icon: const Icon(Icons.access_time_rounded,
                                    size: 18),
                                label: Text(
                                  'Reminder Time: ${s.dailyReminderTimeLabel}',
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
                              FilledButton.tonalIcon(
                                onPressed: _sendTestNotification,
                                icon: const Icon(
                                    Icons.send_time_extension_rounded,
                                    size: 18),
                                label: const Text('Send Test Notification'),
                              ),
                              OutlinedButton.icon(
                                onPressed:
                                    ReminderService.openNotificationSettings,
                                icon: const Icon(Icons.settings_outlined,
                                    size: 18),
                                label: const Text('Android Sound Settings'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // SECTION 2: APPEARANCE & THEME
                    _SectionCard(
                      title: 'Appearance & Theme',
                      subtitle:
                          'Changes apply immediately and save automatically.',
                      icon: Icons.palette_rounded,
                      accentColor: s.accentColor,
                      palette: palette,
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
                                  accentColor: s.accentColor,
                                  palette: palette,
                                  onTap: () => s.setThemeMode(0),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _ThemeModeOption(
                                  label: 'Dark',
                                  icon: Icons.dark_mode_rounded,
                                  isSelected: s.themeModeIndex == 1,
                                  accentColor: s.accentColor,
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
                                  accentColor: s.accentColor,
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
                            spacing: 12,
                            runSpacing: 12,
                            children: List.generate(kAccentPresets.length, (i) {
                              final AccentPreset preset = kAccentPresets[i];
                              final bool selected = i == s.accentColorIndex;
                              return InkWell(
                                onTap: () => s.setAccentColor(i),
                                borderRadius: BorderRadius.circular(14),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? preset.color.withAlpha(32)
                                        : palette.surfaceAlt,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: selected
                                          ? preset.color
                                          : palette.border,
                                      width: selected ? 2 : 1,
                                    ),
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
                                              ? FontWeight.w700
                                              : FontWeight.w500,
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
                    const SizedBox(height: 18),

                    // SECTION 3: STUDENT PROFILE, BUDDY & DUAL COUNTDOWNS
                    _SectionCard(
                      title: 'Student Profile, Ambition & Countdowns',
                      subtitle:
                          'Personalize your Study Buddy, class, dream ambition, and exam goals.',
                      icon: Icons.flag_rounded,
                      accentColor: s.accentColor,
                      palette: palette,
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
                            children: List.generate(kStudyBuddies.length, (i) {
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
                              prefixIcon: Icon(Icons.person_outline_rounded),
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
                                color: s.accentColor.withAlpha(28),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.event_rounded,
                                color: s.accentColor,
                              ),
                            ),
                            title: const Text(
                              'Primary Exam Date',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${_formatDate(s.examDate)} • ${s.daysUntilExam} days remaining',
                              style: TextStyle(color: palette.textSecondary),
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
                            onChanged: (v) => s.setSecondaryExam(enabled: v),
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
                                  color: s.secondaryColor.withAlpha(28),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.event_available_rounded,
                                  color: s.secondaryColor,
                                ),
                              ),
                              title: const Text(
                                'Secondary Milestone Date',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                '${_formatDate(s.secondaryExamDate)} • ${s.daysUntilSecondaryExam} days remaining',
                                style: TextStyle(color: palette.textSecondary),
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
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  s.replayOnboarding();
                                },
                                icon: const Icon(Icons.waving_hand_rounded,
                                    size: 18),
                                label: const Text('Replay Welcome Screen'),
                              ),
                              FilledButton.icon(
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
                                    : const Icon(Icons.save_rounded, size: 18),
                                label: Text(
                                  _syncing
                                      ? 'Syncing...'
                                      : 'Save & Sync to Sheet',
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
                                  color: s.accentColor.withAlpha(28),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  _formatMinutes(s.dailyTargetMinutes),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: s.accentColor,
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
                    const SizedBox(height: 18),

                    // SECTION 4: DASHBOARD WIDGETS
                    _SectionCard(
                      title: 'Dashboard Widgets',
                      subtitle:
                          'Show only the sections you want on your Home screen.',
                      icon: Icons.dashboard_customize_rounded,
                      accentColor: s.accentColor,
                      palette: palette,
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
                            onChanged: (v) => s.setWidgetVisibility(hero: v),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('7-Day Focus Analytics Chart'),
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
                    const SizedBox(height: 18),

                    // SECTION 5: DATA, BACKUP & SELECTIVE RESET
                    _SectionCard(
                      title: 'Data, Backup & Selective Reset',
                      subtitle:
                          'Keep your study progress safe across reinstalls or tablets.',
                      icon: Icons.cloud_done_rounded,
                      accentColor: s.accentColor,
                      palette: palette,
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: _exportBackupJson,
                            icon: const Icon(Icons.backup_rounded, size: 18),
                            label: const Text('Export Backup JSON'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _restoreBackupJson,
                            icon: const Icon(Icons.restore_page_rounded,
                                size: 18),
                            label: const Text('Restore From Backup'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppStatusColors.danger,
                            ),
                            onPressed: _resetFocusAndTestHistoryOnly,
                            icon: const Icon(Icons.delete_sweep_rounded,
                                size: 18),
                            label: const Text('Clear Focus & Test History'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // SECTION 6: DEVELOPERS SPACE
                    _SectionCard(
                      title: 'Developers Space',
                      subtitle:
                          'Crafted by Harsh Vardhan Patel & Saket Mishra • JNV Class 12th (Batch 2020–2027).',
                      icon: Icons.code_rounded,
                      accentColor: s.accentColor,
                      palette: palette,
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => DevelopersScreen(settings: s),
                              ),
                            );
                          },
                          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                          label: const Text('Meet the Developers'),
                        ),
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
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final AppPalette palette;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.palette,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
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
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accentColor.withAlpha(28),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accentColor, size: 22),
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
                        fontWeight: FontWeight.w700,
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withAlpha(28) : palette.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? accentColor : palette.border,
            width: isSelected ? 2 : 1,
          ),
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
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? accentColor : palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
