import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../theme/app_theme.dart';

class CustomizationScreen extends StatefulWidget {
  final AppSettingsController settings;

  const CustomizationScreen({
    super.key,
    required this.settings,
  });

  @override
  State<CustomizationScreen> createState() => _CustomizationScreenState();
}

class _CustomizationScreenState extends State<CustomizationScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _examController;
  late final TextEditingController _taglineController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.settings.studentName);
    _examController = TextEditingController(text: widget.settings.examName);
    _taglineController = TextEditingController(text: widget.settings.tagline);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _examController.dispose();
    _taglineController.dispose();
    super.dispose();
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

  Future<void> _pickExamDate() async {
    final DateTime now = DateTime.now();
    final DateTime initial = widget.settings.examDate.isBefore(now)
        ? now.add(const Duration(days: 1))
        : widget.settings.examDate;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: DateTime(now.year + 5),
    );

    if (picked != null) {
      widget.settings.setExamDate(picked);
    }
  }

  void _saveProfileDetails() {
    widget.settings.updateProfile(
      newName: _nameController.text,
      newExamName: _examController.text,
      newTagline: _taglineController.text,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profile & exam details saved!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmReset() async {
    final bool? shouldReset = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Customizations?'),
        content: const Text(
          'This will restore the default theme, accent color, targets, and dashboard layout.',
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
      _examController.text = widget.settings.examName;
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
                label: const Text('Reset'),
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
                    // SECTION 1: THEME & APPEARANCE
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

                    // SECTION 2: PROFILE & EXAM TARGET
                    _SectionCard(
                      title: 'Student Profile & Exam Goal',
                      subtitle:
                          'Personalize your greeting, exam countdown, and daily target.',
                      icon: Icons.flag_rounded,
                      accentColor: s.accentColor,
                      palette: palette,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Your Name',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _examController,
                            decoration: const InputDecoration(
                              labelText:
                                  'Target Exam (e.g., JEE, NEET, UPSC, Boards)',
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
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: _saveProfileDetails,
                              icon: const Icon(Icons.save_rounded, size: 18),
                              label: const Text('Save Profile Text'),
                            ),
                          ),
                          const Divider(height: 28),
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
                              'Target Exam Date',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${_formatDate(s.examDate)} • ${s.daysUntilExam} days remaining',
                              style: TextStyle(color: palette.textSecondary),
                            ),
                            trailing: OutlinedButton(
                              onPressed: _pickExamDate,
                              child: const Text('Change'),
                            ),
                          ),
                          const SizedBox(height: 14),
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
                            divisions: 22, // 30-minute steps
                            label: _formatMinutes(s.dailyTargetMinutes),
                            onChanged: (val) =>
                                s.setDailyTargetMinutes(val.round()),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // SECTION 3: DASHBOARD WIDGET CUSTOMIZER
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
                              'Interactive Planned vs. Actual bar chart with daily tap details',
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
