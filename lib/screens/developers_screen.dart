import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/study_animations.dart';

class DevelopersScreen extends StatefulWidget {
  final AppSettingsController settings;

  const DevelopersScreen({
    super.key,
    required this.settings,
  });

  @override
  State<DevelopersScreen> createState() => _DevelopersScreenState();
}

class _DevelopersScreenState extends State<DevelopersScreen>
    with TickerProviderStateMixin {
  static const String _kAppreciateCountKey = 'sp_dev_appreciate_count_v1';

  final CelebrationController _celebration = CelebrationController();
  late final AnimationController _auroraCtrl;
  late final AnimationController _heartBeatCtrl;

  bool _appreciated = false;
  int _appreciateCount = 0;

  @override
  void initState() {
    super.initState();
    _auroraCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    _heartBeatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );

    _loadAppreciation();
  }

  Future<void> _loadAppreciation() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final int saved = prefs.getInt(_kAppreciateCountKey) ?? 0;
      if (!mounted) return;
      setState(() {
        _appreciateCount = saved;
        _appreciated = saved > 0;
      });
    } catch (_) {}
  }

  Future<void> _onAppreciateTap() async {
    HapticFeedback.mediumImpact();
    _celebration.burst();
    _heartBeatCtrl.forward(from: 0.0);

    final int next = _appreciateCount + 1;
    setState(() {
      _appreciated = true;
      _appreciateCount = next;
    });

    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kAppreciateCountKey, next);
    } catch (_) {}

    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          next == 1
              ? 'Thank you for appreciating Harsh & Saket! Keep crushing your goals.'
              : 'Appreciate #$next sent! Your support motivates us to keep improving StudyPrep.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _celebration.dispose();
    _auroraCtrl.dispose();
    _heartBeatCtrl.dispose();
    super.dispose();
  }

  BoxDecoration _glassPanel({
    required AppPalette palette,
    required Color accent,
    required bool isDark,
    double radius = 24,
  }) {
    return BoxDecoration(
      gradient: LinearGradient(
        colors: isDark
            ? [
                accent.withAlpha(34),
                const Color(0xDB111933),
              ]
            : [
                Colors.white.withAlpha(238),
                accent.withAlpha(20),
              ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isDark ? accent.withAlpha(92) : accent.withAlpha(62),
        width: 1.25,
      ),
      boxShadow: [
        BoxShadow(
          color: accent.withAlpha(isDark ? 34 : 24),
          blurRadius: 22,
          offset: const Offset(0, 9),
        ),
      ],
    );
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

        return CelebrationOverlay(
          controller: _celebration,
          child: Scaffold(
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
                      boxShadow: [
                        BoxShadow(
                          color: primary.withAlpha(80),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.code_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Developers Space',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(2.5),
                child: AnimatedGradientBar(
                  height: 2.5,
                  colors: [
                    primary.withAlpha(210),
                    AppStatusColors.pink.withAlpha(175),
                    secondary.withAlpha(190),
                  ],
                ),
              ),
            ),
            body: AmbientAuraBackdrop(
              primary: primary,
              secondary: secondary,
              isDark: isDark,
              isAmoled: isAmoled,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final bool isWide = constraints.maxWidth >= 760;
                  final double pad = isWide ? 26 : 16;

                  return SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: pad, vertical: 18),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1060),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. CINEMATIC AURORA HERO BANNER
                            StaggeredEntrance(
                              delayMs: 0,
                              child: _buildHeroBanner(
                                primary: primary,
                                secondary: secondary,
                                isWide: isWide,
                              ),
                            ),
                            const SizedBox(height: 22),

                            // 2. SECTION TITLE
                            StaggeredEntrance(
                              delayMs: 90,
                              child: Row(
                                children: [
                                  Container(
                                    width: 4,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [primary, AppStatusColors.pink],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      ),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'THE MINDS BEHIND STUDYPREP',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.5,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // 3. DEVELOPER CARDS (3D TILT + NEON COMET SPOTLIGHT)
                            StaggeredEntrance(
                              delayMs: 150,
                              child: isWide
                                  ? IntrinsicHeight(
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Expanded(
                                            child: _buildDeveloperCard(
                                              initials: 'HP',
                                              name: 'Harsh Vardhan Patel',
                                              role: 'Creator & Main Developer',
                                              isLeadCreator: true,
                                              bio:
                                                  'Passionate student innovator focused on building distraction-free study tools, smart learning workflows, and clean digital experiences for fellow learners.',
                                              skills: const [
                                                'App Architecture',
                                                'Focus Systems',
                                                'Product Vision',
                                              ],
                                              accent: primary,
                                              gradientEnd:
                                                  AppStatusColors.violet,
                                              palette: palette,
                                              isDark: isDark,
                                            ),
                                          ),
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: _buildDeveloperCard(
                                              initials: 'SM',
                                              name: 'Saket Mishra',
                                              role: 'Co-Creator & Developer',
                                              isLeadCreator: false,
                                              bio:
                                                  'Dedicated student creator shaping thoughtful study experiences, practical academic features, and an inspiring environment that helps students stay consistent.',
                                              skills: const [
                                                'Student Experience',
                                                'Creative Design',
                                                'Feature Ideation',
                                              ],
                                              accent: secondary,
                                              gradientEnd: AppStatusColors.info,
                                              palette: palette,
                                              isDark: isDark,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : Column(
                                      children: [
                                        _buildDeveloperCard(
                                          initials: 'HP',
                                          name: 'Harsh Vardhan Patel',
                                          role: 'Creator & Main Developer',
                                          isLeadCreator: true,
                                          bio:
                                              'Passionate student innovator focused on building distraction-free study tools, smart learning workflows, and clean digital experiences for fellow learners.',
                                          skills: const [
                                            'App Architecture',
                                            'Focus Systems',
                                            'Product Vision',
                                          ],
                                          accent: primary,
                                          gradientEnd: AppStatusColors.violet,
                                          palette: palette,
                                          isDark: isDark,
                                        ),
                                        const SizedBox(height: 16),
                                        _buildDeveloperCard(
                                          initials: 'SM',
                                          name: 'Saket Mishra',
                                          role: 'Co-Creator & Developer',
                                          isLeadCreator: false,
                                          bio:
                                              'Dedicated student creator shaping thoughtful study experiences, practical academic features, and an inspiring environment that helps students stay consistent.',
                                          skills: const [
                                            'Student Experience',
                                            'Creative Design',
                                            'Feature Ideation',
                                          ],
                                          accent: secondary,
                                          gradientEnd: AppStatusColors.info,
                                          palette: palette,
                                          isDark: isDark,
                                        ),
                                      ],
                                    ),
                            ),
                            const SizedBox(height: 18),

                            // 4. SHARED ACADEMIC ROOTS CARD
                            StaggeredEntrance(
                              delayMs: 240,
                              child: _buildAcademicRootsCard(
                                palette: palette,
                                primary: primary,
                                secondary: secondary,
                                isDark: isDark,
                                isWide: isWide,
                              ),
                            ),
                            const SizedBox(height: 18),

                            // 5. OUR NOTE TO FELLOW STUDENTS + INTERACTIVE APPRECIATE CTA
                            StaggeredEntrance(
                              delayMs: 320,
                              child: _buildNoteCard(
                                palette: palette,
                                primary: primary,
                                secondary: secondary,
                                isDark: isDark,
                                isWide: isWide,
                              ),
                            ),
                            const SizedBox(height: 28),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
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
    final Color mid =
        Color.lerp(primary, AppStatusColors.violet, 0.55) ?? primary;
    final Color endCol =
        Color.lerp(AppStatusColors.pink, secondary, 0.45) ?? secondary;

    Widget heroChip(IconData icon, String text) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(34),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white.withAlpha(78)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.amberAccent),
            const SizedBox(width: 6),
            Text(
              text,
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

    return NeonCometBorder(
      primaryColor: Colors.white.withAlpha(220),
      secondaryColor: Colors.amberAccent,
      borderRadius: 28,
      strokeWidth: 2.2,
      child: ShimmerSweep(
        borderRadius: BorderRadius.circular(28),
        duration: const Duration(milliseconds: 4400),
        child: Container(
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primary, mid, endCol],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: primary.withAlpha(95),
                blurRadius: 26,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Animated floating orbital starfield inside Hero Banner
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _auroraCtrl,
                    builder: (context, _) {
                      return CustomPaint(
                        painter: _DevHeroOrbitPainter(t: _auroraCtrl.value),
                      );
                    },
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(isWide ? 28 : 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(42),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: Colors.white.withAlpha(90)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 14,
                            color: Colors.amberAccent,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'BUILT BY STUDENTS, FOR STUDENTS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Meet the Developers',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isWide ? 32 : 27,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.6,
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'StudyPrep is crafted with dedication by Harsh Vardhan Patel & Saket Mishra — proud students of Jawahar Navodaya Vidyalaya, currently in Class 12th (Batch 2020–2027).',
                      style: TextStyle(
                        color: Colors.white.withAlpha(238),
                        fontSize: 14.2,
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        heroChip(
                          Icons.account_balance_rounded,
                          'Jawahar Navodaya Vidyalaya',
                        ),
                        heroChip(Icons.school_rounded, 'Class 12th'),
                        heroChip(
                          Icons.calendar_today_rounded,
                          'Batch 2020–2027',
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

  Widget _buildDeveloperCard({
    required String initials,
    required String name,
    required String role,
    required bool isLeadCreator,
    required String bio,
    required List<String> skills,
    required Color accent,
    required Color gradientEnd,
    required AppPalette palette,
    required bool isDark,
  }) {
    final Widget innerCard = Container(
      padding: const EdgeInsets.all(20),
      decoration: _glassPanel(
        palette: palette,
        accent: accent,
        isDark: isDark,
        radius: 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GentleFloat(
                distance: isLeadCreator ? 4.5 : 3.5,
                child: Container(
                  width: 60,
                  height: 60,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [accent, gradientEnd],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withAlpha(140),
                      width: 1.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withAlpha(110),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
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
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        gradient: isLeadCreator
                            ? LinearGradient(
                                colors: [accent, AppStatusColors.pink],
                              )
                            : null,
                        color: isLeadCreator ? null : accent.withAlpha(30),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: isLeadCreator
                              ? Colors.white.withAlpha(110)
                              : accent.withAlpha(90),
                        ),
                        boxShadow: isLeadCreator
                            ? [
                                BoxShadow(
                                  color: accent.withAlpha(85),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isLeadCreator) ...[
                            const Icon(
                              Icons.workspace_premium_rounded,
                              size: 13.5,
                              color: Colors.amberAccent,
                            ),
                            const SizedBox(width: 5),
                          ],
                          Flexible(
                            child: Text(
                              role,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: isLeadCreator ? Colors.white : accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Academic Info Pill Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withAlpha(10)
                  : Colors.white.withAlpha(200),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withAlpha(55)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.account_balance_rounded,
                      size: 16,
                      color: accent,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Jawahar Navodaya Vidyalaya',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Class 12th • Batch 2020–2027',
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
            children: skills.map((skill) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withAlpha(isDark ? 34 : 22),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withAlpha(78)),
                ),
                child: Text(
                  skill,
                  style: TextStyle(
                    fontSize: 11.8,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white.withAlpha(235) : accent,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );

    return TiltPressCard(
      borderRadius: BorderRadius.circular(24),
      child: isLeadCreator
          ? NeonCometBorder(
              primaryColor: accent,
              secondaryColor: AppStatusColors.pink,
              borderRadius: 24,
              strokeWidth: 2.0,
              child: innerCard,
            )
          : innerCard,
    );
  }

  Widget _buildAcademicRootsCard({
    required AppPalette palette,
    required Color primary,
    required Color secondary,
    required bool isDark,
    required bool isWide,
  }) {
    Widget rootTile({
      required IconData icon,
      required String label,
      required String value,
      required Color c1,
      required Color c2,
    }) {
      return TiltPressCard(
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [c1.withAlpha(36), const Color(0xCC121A34)]
                  : [Colors.white.withAlpha(235), c1.withAlpha(18)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c1.withAlpha(72)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [c1, c2]),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: c1.withAlpha(75),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 10.2,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final List<Widget> tiles = [
      rootTile(
        icon: Icons.account_balance_rounded,
        label: 'INSTITUTION',
        value: 'Jawahar Navodaya Vidyalaya',
        c1: primary,
        c2: AppStatusColors.violet,
      ),
      rootTile(
        icon: Icons.school_rounded,
        label: 'ACADEMIC LEVEL',
        value: 'Currently in Class 12th',
        c1: secondary,
        c2: AppStatusColors.info,
      ),
      rootTile(
        icon: Icons.workspace_premium_rounded,
        label: 'NAVODAYA BATCH',
        value: 'Batch 2020–2027',
        c1: AppStatusColors.warning,
        c2: AppStatusColors.danger,
      ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: _glassPanel(
        palette: palette,
        accent: AppStatusColors.violet,
        isDark: isDark,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primary, AppStatusColors.violet],
                  ),
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withAlpha(80),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.school_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Shared Academic Roots',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Both developers are classmates at Jawahar Navodaya Vidyalaya',
                      style: TextStyle(
                        fontSize: 12.2,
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
                Expanded(child: tiles[0]),
                const SizedBox(width: 12),
                Expanded(child: tiles[1]),
                const SizedBox(width: 12),
                Expanded(child: tiles[2]),
              ],
            )
          else ...[
            tiles[0],
            const SizedBox(height: 10),
            tiles[1],
            const SizedBox(height: 10),
            tiles[2],
          ],
        ],
      ),
    );
  }

  Widget _buildNoteCard({
    required AppPalette palette,
    required Color primary,
    required Color secondary,
    required bool isDark,
    required bool isWide,
  }) {
    final Widget quoteBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.format_quote_rounded, color: primary, size: 22),
            const SizedBox(width: 6),
            Text(
              'OUR NOTE TO FELLOW STUDENTS',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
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
            fontSize: 15,
            fontStyle: FontStyle.italic,
            height: 1.55,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '— Harsh Vardhan Patel & Saket Mishra • JNV Batch 2020–2027',
          style: TextStyle(
            fontSize: 12.2,
            fontWeight: FontWeight.w700,
            color: palette.textSecondary,
          ),
        ),
      ],
    );

    final Widget appreciateBtn = PulseGlowWrapper(
      glowColor: _appreciated ? AppStatusColors.pink : primary,
      borderRadius: BorderRadius.circular(18),
      child: SpringTapScale(
        onTap: _onAppreciateTap,
        child: ShimmerSweep(
          borderRadius: BorderRadius.circular(18),
          duration: const Duration(milliseconds: 3600),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _appreciated
                    ? [AppStatusColors.pink, AppStatusColors.violet]
                    : [primary, AppStatusColors.violet],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedBuilder(
                  animation: _heartBeatCtrl,
                  builder: (context, child) {
                    final double v = _heartBeatCtrl.value;
                    final double scale = 1.0 + sin(v * pi) * 0.42;
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: Icon(
                    _appreciated
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  _appreciateCount > 0
                      ? 'Appreciated ($_appreciateCount)'
                      : 'Appreciate Developers',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: _glassPanel(
        palette: palette,
        accent: AppStatusColors.pink,
        isDark: isDark,
      ),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: quoteBlock),
                const SizedBox(width: 22),
                appreciateBtn,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                quoteBlock,
                const SizedBox(height: 18),
                SizedBox(width: double.infinity, child: appreciateBtn),
              ],
            ),
    );
  }
}

class _DevHeroOrbitPainter extends CustomPainter {
  final double t;

  const _DevHeroOrbitPainter({required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final double angle = t * 2 * pi;

    // Soft floating orbital rings on top-right
    final Offset orbCenter = Offset(size.width * 0.88, size.height * 0.22);
    final double r1 = 88 + sin(angle) * 6;
    final double r2 = 128 + cos(angle) * 8;

    canvas.drawCircle(
      orbCenter,
      r1,
      Paint()..color = Colors.white.withAlpha(20),
    );
    canvas.drawCircle(
      orbCenter,
      r2,
      Paint()
        ..color = Colors.white.withAlpha(26)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Sweeping highlight arc
    canvas.drawArc(
      Rect.fromCircle(center: orbCenter, radius: r2),
      angle,
      pi * 0.55,
      false,
      Paint()
        ..color = Colors.amberAccent.withAlpha(135)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // Subtle floating starlight motes
    for (int i = 0; i < 10; i++) {
      final double sx = ((i * 37) % 100) / 100.0;
      final double sy = ((i * 61) % 100) / 100.0;
      final double yProg = (sy - t + 1.0) % 1.0;
      final double x = size.width * sx + sin(angle + i) * 10;
      final double y = size.height * yProg;
      final double fade = sin(yProg * pi).clamp(0.0, 1.0);
      final int alpha = (95 * fade).round();
      if (alpha > 4) {
        canvas.drawCircle(
          Offset(x, y),
          1.4 + (i % 3) * 0.55,
          Paint()..color = Colors.white.withAlpha(alpha),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DevHeroOrbitPainter old) => old.t != t;
}
