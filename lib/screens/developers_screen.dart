import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_settings.dart';
import '../theme/app_theme.dart';

class DevelopersScreen extends StatefulWidget {
  final AppSettingsController settings;

  const DevelopersScreen({
    super.key,
    required this.settings,
  });

  @override
  State<DevelopersScreen> createState() => _DevelopersScreenState();
}

class _DevelopersScreenState extends State<DevelopersScreen> {
  static const String _kCheersKey = 'sp_dev_cheers_count';
  int _cheersCount = 0;
  bool _justCheered = false;

  @override
  void initState() {
    super.initState();
    _loadCheers();
  }

  Future<void> _loadCheers() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _cheersCount = prefs.getInt(_kCheersKey) ?? 0;
      });
    } catch (_) {}
  }

  Future<void> _sendCheer() async {
    setState(() {
      _cheersCount += 1;
      _justCheered = true;
    });
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kCheersKey, _cheersCount);
    } catch (_) {}

    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Thank you for cheering Harsh & Saket! Keep studying strong ✨',
        ),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) {
        final AppSettingsController s = widget.settings;
        final AppPalette palette = AppPalette.forMode(s.themeModeIndex);
        final Color primary = s.accentColor;
        final Color secondary = s.secondaryColor;
        final bool isDark = s.isDarkOrAmoled;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Developers Space',
              style: TextStyle(
                fontFamily: 'serif',
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, color: palette.border),
            ),
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 780;
              final double pad = isWide ? 28 : 16;

              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: pad, vertical: 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. AESTHETIC HERO HEADER
                        _buildHeroBanner(
                          primary: primary,
                          secondary: secondary,
                          isWide: isWide,
                        ),
                        const SizedBox(height: 22),

                        // 2. SECTION LABEL
                        Row(
                          children: [
                            Container(
                              width: 4,
                              height: 20,
                              decoration: BoxDecoration(
                                color: primary,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'THE MINDS BEHIND STUDYPREP',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.5,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // 3. DEVELOPER PROFILE CARDS
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _DeveloperProfileCard(
                                  initials: 'HP',
                                  name: 'Harsh Vardhan Patel',
                                  roleTitle: 'Co-Creator & Developer',
                                  institution: 'Jawahar Navodaya Vidyalaya',
                                  classLabel: 'Class 12th',
                                  batchLabel: 'Batch 2020–2027',
                                  bio:
                                      'Passionate student innovator focused on building distraction-free study tools, smart learning workflows, and clean digital experiences for fellow learners.',
                                  tags: const [
                                    'App Architecture',
                                    'Focus Systems',
                                    'Product Vision',
                                  ],
                                  accent: primary,
                                  palette: palette,
                                  isDark: isDark,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _DeveloperProfileCard(
                                  initials: 'SM',
                                  name: 'Saket Mishra',
                                  roleTitle: 'Co-Creator & Developer',
                                  institution: 'Jawahar Navodaya Vidyalaya',
                                  classLabel: 'Class 12th',
                                  batchLabel: 'Batch 2020–2027',
                                  bio:
                                      'Dedicated student creator shaping thoughtful study experiences, practical academic features, and an inspiring environment that helps students stay consistent.',
                                  tags: const [
                                    'Student Experience',
                                    'Creative Design',
                                    'Feature Ideation',
                                  ],
                                  accent: secondary,
                                  palette: palette,
                                  isDark: isDark,
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _DeveloperProfileCard(
                            initials: 'HP',
                            name: 'Harsh Vardhan Patel',
                            roleTitle: 'Co-Creator & Developer',
                            institution: 'Jawahar Navodaya Vidyalaya',
                            classLabel: 'Class 12th',
                            batchLabel: 'Batch 2020–2027',
                            bio:
                                'Passionate student innovator focused on building distraction-free study tools, smart learning workflows, and clean digital experiences for fellow learners.',
                            tags: const [
                              'App Architecture',
                              'Focus Systems',
                              'Product Vision',
                            ],
                            accent: primary,
                            palette: palette,
                            isDark: isDark,
                          ),
                          const SizedBox(height: 16),
                          _DeveloperProfileCard(
                            initials: 'SM',
                            name: 'Saket Mishra',
                            roleTitle: 'Co-Creator & Developer',
                            institution: 'Jawahar Navodaya Vidyalaya',
                            classLabel: 'Class 12th',
                            batchLabel: 'Batch 2020–2027',
                            bio:
                                'Dedicated student creator shaping thoughtful study experiences, practical academic features, and an inspiring environment that helps students stay consistent.',
                            tags: const [
                              'Student Experience',
                              'Creative Design',
                              'Feature Ideation',
                            ],
                            accent: secondary,
                            palette: palette,
                            isDark: isDark,
                          ),
                        ],
                        const SizedBox(height: 20),

                        // 4. INSTITUTION & BATCH HERITAGE CARD
                        _buildHeritageCard(
                          palette: palette,
                          primary: primary,
                          secondary: secondary,
                          isWide: isWide,
                        ),
                        const SizedBox(height: 20),

                        // 5. STORY & APPRECIATION FOOTER CARD
                        _buildMissionAndCheerCard(
                          palette: palette,
                          primary: primary,
                          isWide: isWide,
                        ),
                        const SizedBox(height: 28),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildHeroBanner({
    required Color primary,
    required Color secondary,
    required bool isWide,
  }) {
    final Color deepTone = Color.lerp(primary, Colors.black, 0.42) ?? primary;
    final Color midTone = Color.lerp(primary, secondary, 0.35) ?? primary;

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [deepTone, primary, midTone],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: primary.withAlpha(55),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Soft ambient geometric circles
          Positioned(
            top: -55,
            right: -35,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withAlpha(22),
              ),
            ),
          ),
          Positioned(
            bottom: -65,
            left: -30,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.amberAccent.withAlpha(24),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(isWide ? 32 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(32),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: Colors.white.withAlpha(65)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.amberAccent,
                        size: 15,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'BUILT BY STUDENTS, FOR STUDENTS',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Meet the Developers',
                  style: TextStyle(
                    fontFamily: 'serif',
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'StudyPrep is crafted with dedication by Harsh Vardhan Patel & Saket Mishra — proud students of Jawahar Navodaya Vidyalaya, currently in Class 12th (Batch 2020–2027).',
                  style: TextStyle(
                    color: Colors.white.withAlpha(232),
                    fontSize: 14.5,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _heroChip(
                      Icons.account_balance_rounded,
                      'Jawahar Navodaya Vidyalaya',
                    ),
                    _heroChip(Icons.school_rounded, 'Class 12th'),
                    _heroChip(Icons.calendar_today_rounded, 'Batch 2020–2027'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(48),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withAlpha(45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.amberAccent, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeritageCard({
    required AppPalette palette,
    required Color primary,
    required Color secondary,
    required bool isWide,
  }) {
    final List<Widget> items = [
      _infoTile(
        icon: Icons.account_balance_rounded,
        label: 'Institution',
        value: 'Jawahar Navodaya Vidyalaya',
        color: primary,
        palette: palette,
      ),
      _infoTile(
        icon: Icons.school_rounded,
        label: 'Academic Level',
        value: 'Currently in Class 12th',
        color: secondary,
        palette: palette,
      ),
      _infoTile(
        icon: Icons.workspace_premium_rounded,
        label: 'Navodaya Batch',
        value: 'Batch 2020–2027',
        color: AppStatusColors.warning,
        palette: palette,
      ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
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
                  color: primary.withAlpha(28),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.school_rounded, color: primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Shared Academic Roots',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Both developers are classmates at Jawahar Navodaya Vidyalaya',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (isWide)
            Row(
              children: [
                Expanded(child: items[0]),
                const SizedBox(width: 12),
                Expanded(child: items[1]),
                const SizedBox(width: 12),
                Expanded(child: items[2]),
              ],
            )
          else
            Column(
              children: [
                items[0],
                const SizedBox(height: 10),
                items[1],
                const SizedBox(height: 10),
                items[2],
              ],
            ),
        ],
      ),
    );
  }

  Widget _infoTile({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    required AppPalette palette,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withAlpha(28),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMissionAndCheerCard({
    required AppPalette palette,
    required Color primary,
    required bool isWide,
  }) {
    final Widget quoteSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.format_quote_rounded, color: primary, size: 26),
            const SizedBox(width: 6),
            Text(
              'OUR NOTE TO FELLOW STUDENTS',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          '"We built StudyPrep during our own Class 12th journey at Jawahar Navodaya Vidyalaya so every student has one calm, powerful companion to plan smartly, block distractions, and test real understanding."',
          style: TextStyle(
            fontFamily: 'serif',
            fontSize: 15.5,
            fontStyle: FontStyle.italic,
            height: 1.55,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '— Harsh Vardhan Patel & Saket Mishra  •  JNV Batch 2020–2027',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: palette.textSecondary,
          ),
        ),
      ],
    );

    final Widget cheerButton = FilledButton.icon(
      onPressed: _sendCheer,
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      icon: Icon(
        _justCheered ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        size: 19,
      ),
      label: Text(
        _cheersCount == 0
            ? 'Appreciate Developers'
            : 'Appreciated ($_cheersCount)',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: primary.withAlpha(16),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: primary.withAlpha(65)),
      ),
      child: isWide
          ? Row(
              children: [
                Expanded(child: quoteSection),
                const SizedBox(width: 24),
                cheerButton,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                quoteSection,
                const SizedBox(height: 16),
                SizedBox(width: double.infinity, child: cheerButton),
              ],
            ),
    );
  }
}

class _DeveloperProfileCard extends StatelessWidget {
  final String initials;
  final String name;
  final String roleTitle;
  final String institution;
  final String classLabel;
  final String batchLabel;
  final String bio;
  final List<String> tags;
  final Color accent;
  final AppPalette palette;
  final bool isDark;

  const _DeveloperProfileCard({
    required this.initials,
    required this.name,
    required this.roleTitle,
    required this.institution,
    required this.classLabel,
    required this.batchLabel,
    required this.bio,
    required this.tags,
    required this.accent,
    required this.palette,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accent.withAlpha(isDark ? 95 : 70)),
        boxShadow: [
          BoxShadow(
            color: accent.withAlpha(isDark ? 26 : 18),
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
              // Aesthetic Gradient Monogram Avatar
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      accent,
                      Color.lerp(accent, Colors.black, 0.28) ?? accent,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withAlpha(64),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Text(
                  initials,
                  style: const TextStyle(
                    fontFamily: 'serif',
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontFamily: 'serif',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withAlpha(28),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        roleTitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Academic Info Strip
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.account_balance_rounded,
                      size: 15,
                      color: accent,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        institution,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$classLabel  •  $batchLabel',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          Text(
            bio,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.5,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 16),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tags.map((tag) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: accent.withAlpha(18),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withAlpha(55)),
                ),
                child: Text(
                  tag,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
