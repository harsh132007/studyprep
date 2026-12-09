import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 1. State-preserving animated tab container.
/// Keeps all tab pages alive in an IndexedStack while playing a smooth
/// fade + subtle upward glide whenever the active tab changes.
class AnimatedTabStack extends StatefulWidget {
  final int index;
  final List<Widget> children;
  final Duration duration;

  const AnimatedTabStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = const Duration(milliseconds: 240),
  });

  @override
  State<AnimatedTabStack> createState() => _AnimatedTabStackState();
}

class _AnimatedTabStackState extends State<AnimatedTabStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    );
    _fade = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.018),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedTabStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: IndexedStack(
          index: widget.index,
          children: widget.children,
        ),
      ),
    );
  }
}

/// 2. Staggered fade + gentle rise entrance for dashboard cards and sections.
class StaggeredEntrance extends StatefulWidget {
  final Widget child;
  final int delayMs;
  final int durationMs;
  final double slideOffsetY;

  const StaggeredEntrance({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.durationMs = 460,
    this.slideOffsetY = 20,
  });

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curve;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.durationMs),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    if (widget.delayMs <= 0) {
      _controller.forward();
    } else {
      Future<void>.delayed(Duration(milliseconds: widget.delayMs), () {
        if (!_disposed && mounted) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) {
        final double v = _curve.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, widget.slideOffsetY * (1.0 - v)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// 3. Gentle continuous floating motion (great for Study Buddy avatars & badges).
class GentleFloat extends StatefulWidget {
  final Widget child;
  final double distance;
  final Duration duration;

  const GentleFloat({
    super.key,
    required this.child,
    this.distance = 5.0,
    this.duration = const Duration(milliseconds: 2400),
  });

  @override
  State<GentleFloat> createState() => _GentleFloatState();
}

class _GentleFloatState extends State<GentleFloat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final double dy = sin(_controller.value * pi) * -widget.distance;
        return Transform.translate(
          offset: Offset(0, dy),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// 4. Tactile spring press micro-interaction wrapper for buttons and cards.
class SpringTapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final bool enableHaptic;

  const SpringTapScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.96,
    this.enableHaptic = true,
  });

  @override
  State<SpringTapScale> createState() => _SpringTapScaleState();
}

class _SpringTapScaleState extends State<SpringTapScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.enableHaptic) {
                HapticFeedback.selectionClick();
              }
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// 5. Calming Breathing Aura & Orbiting Spark Ring for Active Study Mode.
class BreathingFocusRing extends StatefulWidget {
  final double progress;
  final Color color;
  final double size;
  final Widget child;

  const BreathingFocusRing({
    super.key,
    required this.progress,
    required this.color,
    required this.child,
    this.size = 278,
  });

  @override
  State<BreathingFocusRing> createState() => _BreathingFocusRingState();
}

class _BreathingFocusRingState extends State<BreathingFocusRing>
    with TickerProviderStateMixin {
  late final AnimationController _breathCtrl;
  late final AnimationController _orbitCtrl;

  @override
  void initState() {
    super.initState();
    _breathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat(reverse: true);

    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
  }

  @override
  void dispose() {
    _breathCtrl.dispose();
    _orbitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: Listenable.merge([_breathCtrl, _orbitCtrl]),
        builder: (context, child) {
          return CustomPaint(
            painter: _BreathingRingPainter(
              progress: widget.progress.clamp(0.0, 1.0),
              breathValue: Curves.easeInOutSine.transform(_breathCtrl.value),
              orbitAngle: _orbitCtrl.value * 2 * pi,
              color: widget.color,
            ),
            child: Center(child: child),
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _BreathingRingPainter extends CustomPainter {
  final double progress;
  final double breathValue;
  final double orbitAngle;
  final Color color;

  const _BreathingRingPainter({
    required this.progress,
    required this.breathValue,
    required this.orbitAngle,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double baseRadius = (min(size.width, size.height) / 2) - 22;

    // 1. Soft breathing outer aura rings
    final double outerAuraRadius = baseRadius + 10 + (breathValue * 10);
    final Paint outerAura = Paint()
      ..color = color.withAlpha((18 + (breathValue * 22)).round())
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, outerAuraRadius, outerAura);

    final double innerAuraRadius = baseRadius + 2 + (breathValue * 6);
    final Paint innerAura = Paint()
      ..color = color.withAlpha((28 + (breathValue * 26)).round())
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(center, innerAuraRadius, innerAura);

    // 2. Track circle
    final Paint trackPaint = Paint()
      ..color = color.withAlpha(40)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, baseRadius, trackPaint);

    // 3. Progress arc with gradient sweep
    if (progress > 0.002) {
      final Rect arcRect = Rect.fromCircle(center: center, radius: baseRadius);
      final Paint arcPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        arcRect,
        -pi / 2,
        2 * pi * progress,
        false,
        arcPaint,
      );

      // Glowing tip dot at the leading edge of progress
      final double tipAngle = -pi / 2 + (2 * pi * progress);
      final Offset tip = Offset(
        center.dx + cos(tipAngle) * baseRadius,
        center.dy + sin(tipAngle) * baseRadius,
      );
      canvas.drawCircle(
        tip,
        10 + (breathValue * 2),
        Paint()..color = color.withAlpha(80),
      );
      canvas.drawCircle(
        tip,
        5.5,
        Paint()..color = Colors.white,
      );
    }

    // 4. Calming ambient orbiting spark on outer aura track
    final Offset spark = Offset(
      center.dx + cos(orbitAngle) * innerAuraRadius,
      center.dy + sin(orbitAngle) * innerAuraRadius,
    );
    canvas.drawCircle(
      spark,
      6.5,
      Paint()..color = color.withAlpha(90),
    );
    canvas.drawCircle(
      spark,
      3.0,
      Paint()..color = Colors.white.withAlpha(230),
    );
  }

  @override
  bool shouldRepaint(covariant _BreathingRingPainter old) =>
      old.progress != progress ||
      old.breathValue != breathValue ||
      old.orbitAngle != orbitAngle ||
      old.color != color;
}

/// 6. Lightweight pure-Flutter Confetti Celebration Overlay (Zero extra packages!).
class CelebrationController extends ChangeNotifier {
  int _triggerCount = 0;
  int get triggerCount => _triggerCount;

  void burst() {
    _triggerCount++;
    HapticFeedback.mediumImpact();
    notifyListeners();
  }
}

class CelebrationOverlay extends StatefulWidget {
  final CelebrationController controller;
  final Widget child;

  const CelebrationOverlay({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  State<CelebrationOverlay> createState() => _CelebrationOverlayState();
}

class _CelebrationOverlayState extends State<CelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  List<_ConfettiParticle> _particles = [];
  final Random _rng = Random();

  static const List<Color> _palette = [
    Color(0xFF4F46E5),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
    Color(0xFF06B6D4),
    Color(0xFF8B5CF6),
  ];

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    widget.controller.addListener(_onBurst);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onBurst);
    _anim.dispose();
    super.dispose();
  }

  void _onBurst() {
    if (!mounted) return;
    _particles = List.generate(36, (i) {
      final double angle = -pi / 2 + (_rng.nextDouble() - 0.5) * 1.9;
      final double speed = 260 + _rng.nextDouble() * 340;
      return _ConfettiParticle(
        vx: cos(angle) * speed,
        vy: sin(angle) * speed - 90,
        size: 5 + _rng.nextDouble() * 6,
        color: _palette[i % _palette.length],
        rotationSpeed: (_rng.nextDouble() - 0.5) * 12,
        isCircle: i % 3 == 0,
      );
    });
    _anim.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _anim,
              builder: (context, _) {
                if (!_anim.isAnimating && _anim.value == 0) {
                  return const SizedBox.shrink();
                }
                if (_anim.isCompleted) {
                  return const SizedBox.shrink();
                }
                return CustomPaint(
                  painter: _ConfettiPainter(
                    particles: _particles,
                    t: _anim.value,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ConfettiParticle {
  final double vx;
  final double vy;
  final double size;
  final Color color;
  final double rotationSpeed;
  final bool isCircle;

  const _ConfettiParticle({
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.rotationSpeed,
    required this.isCircle,
  });
}

class _ConfettiPainter extends CustomPainter {
  final List<_ConfettiParticle> particles;
  final double t;

  const _ConfettiPainter({required this.particles, required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final double originX = size.width / 2;
    final double originY = size.height * 0.42;
    final double opacity = (1.0 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
    const double gravity = 780.0;

    for (final _ConfettiParticle p in particles) {
      final double x = originX + p.vx * t;
      final double y = originY + p.vy * t + 0.5 * gravity * t * t;
      final Paint paint = Paint()
        ..color = p.color.withAlpha((opacity * 255).round());

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotationSpeed * t);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size * 0.55, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size * 1.4,
              height: p.size * 0.7,
            ),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}

/// 7. Branded Animated Splash Intro on App Launch (1.5s, tap anywhere to skip).
class StudySplashIntro extends StatefulWidget {
  final Color primaryColor;
  final Color secondaryColor;
  final String tagline;
  final VoidCallback onFinished;

  const StudySplashIntro({
    super.key,
    required this.primaryColor,
    required this.secondaryColor,
    required this.tagline,
    required this.onFinished,
  });

  @override
  State<StudySplashIntro> createState() => _StudySplashIntroState();
}

class _StudySplashIntroState extends State<StudySplashIntro>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _textFade;
  late final Animation<double> _ringPulse;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );

    _logoScale = Tween<double>(begin: 0.65, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack),
      ),
    );
    _logoFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
    );
    _textFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.32, 0.72, curve: Curves.easeOutCubic),
    );
    _ringPulse = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.15, 0.95, curve: Curves.easeOutQuart),
    );

    _ctrl.forward().whenComplete(() {
      Future<void>.delayed(const Duration(milliseconds: 220), _finish);
    });
  }

  void _finish() {
    if (_completed || !mounted) return;
    _completed = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color deepBg =
        Color.lerp(widget.primaryColor, const Color(0xFF070B14), 0.82) ??
            const Color(0xFF0B1120);

    return GestureDetector(
      onTap: _finish,
      child: Scaffold(
        backgroundColor: deepBg,
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [
                widget.primaryColor.withAlpha(95),
                deepBg,
              ],
              radius: 0.95,
            ),
          ),
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final double ringSize = 110 + (_ringPulse.value * 135);
              final double ringOpacity = (1.0 - _ringPulse.value).clamp(0.0, 1.0);

              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 245,
                      height: 245,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Expanding glowing ripple
                          Container(
                            width: ringSize,
                            height: ringSize,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withAlpha(
                                  (ringOpacity * 110).round(),
                                ),
                                width: 2,
                              ),
                            ),
                          ),
                          // Animated StudyPrep emblem
                          Opacity(
                            opacity: _logoFade.value,
                            child: Transform.scale(
                              scale: _logoScale.value,
                              child: Container(
                                width: 102,
                                height: 102,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      widget.primaryColor,
                                      widget.secondaryColor,
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(30),
                                  boxShadow: [
                                    BoxShadow(
                                      color: widget.primaryColor.withAlpha(130),
                                      blurRadius: 30,
                                      offset: const Offset(0, 12),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.auto_stories_rounded,
                                  color: Colors.white,
                                  size: 52,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Opacity(
                      opacity: _textFade.value,
                      child: Transform.translate(
                        offset: Offset(0, 14 * (1.0 - _textFade.value)),
                        child: Column(
                          children: [
                            const Text(
                              'StudyPrep',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.6,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.tagline,
                              style: TextStyle(
                                color: Colors.white.withAlpha(190),
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
