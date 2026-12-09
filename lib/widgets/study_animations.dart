import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Transition styles supported by [SmoothPageRoute].
enum SmoothRouteStyle {
  depth,
  bloom,
  sharedAxisHorizontal,
}

/// 1. Flagship custom page route with incoming + outgoing depth motion.
class SmoothPageRoute<T> extends PageRouteBuilder<T> {
  final WidgetBuilder builder;
  final SmoothRouteStyle style;

  SmoothPageRoute({
    required this.builder,
    this.style = SmoothRouteStyle.depth,
  }) : super(
          transitionDuration: const Duration(milliseconds: 380),
          reverseTransitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return _buildStudyPrepTransition(
              animation: animation,
              secondaryAnimation: secondaryAnimation,
              style: style,
              child: child,
            );
          },
        );
}

/// Global PageTransitionsBuilder so every MaterialPageRoute in the app
/// automatically gets silky depth + parallax motion.
class StudyPrepPageTransitionsBuilder extends PageTransitionsBuilder {
  final SmoothRouteStyle style;

  const StudyPrepPageTransitionsBuilder({
    this.style = SmoothRouteStyle.depth,
  });

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (route.isFirst) return child;
    return _buildStudyPrepTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      style: style,
      child: child,
    );
  }
}

Widget _buildStudyPrepTransition({
  required Animation<double> animation,
  required Animation<double> secondaryAnimation,
  required SmoothRouteStyle style,
  required Widget child,
}) {
  final CurvedAnimation enterCurve = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutExpo,
    reverseCurve: Curves.easeInCubic,
  );
  final CurvedAnimation exitCurve = CurvedAnimation(
    parent: secondaryAnimation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  // Outgoing page subtly recedes backward when another route pushes above it.
  final Animation<double> outgoingScale = Tween<double>(
    begin: 1.0,
    end: 0.945,
  ).animate(exitCurve);
  final Animation<double> outgoingFade = Tween<double>(
    begin: 1.0,
    end: 0.86,
  ).animate(exitCurve);

  Widget wrappedChild = FadeTransition(
    opacity: outgoingFade,
    child: ScaleTransition(
      scale: outgoingScale,
      child: child,
    ),
  );

  switch (style) {
    case SmoothRouteStyle.bloom:
      final Animation<double> scale = Tween<double>(
        begin: 0.90,
        end: 1.0,
      ).animate(enterCurve);
      return FadeTransition(
        opacity: enterCurve,
        child: ScaleTransition(
          scale: scale,
          child: wrappedChild,
        ),
      );

    case SmoothRouteStyle.sharedAxisHorizontal:
      final Animation<Offset> slide = Tween<Offset>(
        begin: const Offset(0.14, 0.0),
        end: Offset.zero,
      ).animate(enterCurve);
      return FadeTransition(
        opacity: enterCurve,
        child: SlideTransition(
          position: slide,
          child: wrappedChild,
        ),
      );

    case SmoothRouteStyle.depth:
      final Animation<Offset> slide = Tween<Offset>(
        begin: const Offset(0.0, 0.065),
        end: Offset.zero,
      ).animate(enterCurve);
      final Animation<double> scale = Tween<double>(
        begin: 0.96,
        end: 1.0,
      ).animate(enterCurve);
      return FadeTransition(
        opacity: enterCurve,
        child: SlideTransition(
          position: slide,
          child: ScaleTransition(
            scale: scale,
            child: wrappedChild,
          ),
        ),
      );
  }
}

/// 2. Market-Level Vibrant Living Aurora Mesh Backdrop.
/// Renders a colourful multi-stop gradient base + 4 slow-drifting colour orbs
/// tailored to Light, Cosmic Dark, and Neon AMOLED modes.
class AmbientAuraBackdrop extends StatefulWidget {
  final Color primary;
  final Color secondary;
  final bool isDark;
  final bool isAmoled;
  final Widget child;

  const AmbientAuraBackdrop({
    super.key,
    required this.primary,
    required this.secondary,
    required this.isDark,
    this.isAmoled = false,
    required this.child,
  });

  @override
  State<AmbientAuraBackdrop> createState() => _AmbientAuraBackdropState();
}

class _AmbientAuraBackdropState extends State<AmbientAuraBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Color> baseGradient = widget.isAmoled
        ? const [
            Color(0xFF000000),
            Color(0xFF050712),
            Color(0xFF000000),
          ]
        : (widget.isDark
            ? const [
                Color(0xFF0B1026), // Deep sapphire
                Color(0xFF131336), // Cosmic violet
                Color(0xFF091B2C), // Deep ocean teal
              ]
            : const [
                Color(0xFFECEBFF), // Soft iris lavender
                Color(0xFFFFF0F6), // Blush rose cream
                Color(0xFFE7F7FF), // Fresh sky pastel
                Color(0xFFECFDF5), // Gentle mint whisper
              ]);

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: baseGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _ctrl,
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _AuroraPainter(
                        t: _ctrl.value * 2 * pi,
                        primary: widget.primary,
                        secondary: widget.secondary,
                        isDark: widget.isDark,
                        isAmoled: widget.isAmoled,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _AuroraPainter extends CustomPainter {
  final double t;
  final Color primary;
  final Color secondary;
  final bool isDark;
  final bool isAmoled;

  const _AuroraPainter({
    required this.t,
    required this.primary,
    required this.secondary,
    required this.isDark,
    required this.isAmoled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double baseDim = max(size.width, size.height);
    const Color warmPop = Color(0xFFF472B6); // Vibrant pink-coral
    const Color goldPop = Color(0xFFFBBF24); // Warm sunlit amber

    final int aPrimary = isAmoled ? 44 : (isDark ? 72 : 68);
    final int aSecondary = isAmoled ? 36 : (isDark ? 60 : 62);
    final int aWarm = isAmoled ? 30 : (isDark ? 48 : 58);
    final int aGold = isAmoled ? 22 : (isDark ? 34 : 52);

    void drawOrb(Offset center, double radius, Color color, int alpha) {
      final Paint paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withAlpha(alpha),
            color.withAlpha((alpha * 0.42).round()),
            color.withAlpha(0),
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    // Orb 1: Brand Primary (Top-Left drift)
    drawOrb(
      Offset(
        size.width * (0.14 + 0.08 * sin(t)),
        size.height * (0.12 + 0.06 * cos(t * 0.9)),
      ),
      baseDim * 0.44,
      primary,
      aPrimary,
    );

    // Orb 2: Warm Rose/Coral (Top-Right drift)
    drawOrb(
      Offset(
        size.width * (0.88 + 0.06 * cos(t * 0.8)),
        size.height * (0.20 + 0.08 * sin(t * 1.1)),
      ),
      baseDim * 0.38,
      warmPop,
      aWarm,
    );

    // Orb 3: Brand Secondary Teal/Cyan (Bottom-Right drift)
    drawOrb(
      Offset(
        size.width * (0.80 + 0.08 * sin(t * 0.7 + 1.2)),
        size.height * (0.82 + 0.07 * cos(t)),
      ),
      baseDim * 0.46,
      secondary,
      aSecondary,
    );

    // Orb 4: Soft Sunlit Amber (Bottom-Left drift)
    drawOrb(
      Offset(
        size.width * (0.16 + 0.07 * cos(t * 1.1 + 2.0)),
        size.height * (0.76 + 0.06 * sin(t * 0.85)),
      ),
      baseDim * 0.36,
      goldPop,
      aGold,
    );
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter old) =>
      old.t != t ||
      old.primary != primary ||
      old.secondary != secondary ||
      old.isDark != isDark ||
      old.isAmoled != isAmoled;
}

/// 3. State-preserving dual-layer animated tab container with directional
/// parallax glide + depth zoom (zero state loss across all tabs).
class AnimatedTabStack extends StatefulWidget {
  final int index;
  final List<Widget> children;
  final Duration duration;

  const AnimatedTabStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = const Duration(milliseconds: 320),
  });

  @override
  State<AnimatedTabStack> createState() => _AnimatedTabStackState();
}

class _AnimatedTabStackState extends State<AnimatedTabStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _enterCurve;
  late final Animation<double> _exitCurve;
  late int _previousIndex;
  double _direction = 1.0;

  @override
  void initState() {
    super.initState();
    _previousIndex = widget.index;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    );
    _enterCurve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutExpo,
    );
    _exitCurve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedTabStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _previousIndex = oldWidget.index;
      _direction = widget.index > oldWidget.index ? 1.0 : -1.0;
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
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final double enterV = _enterCurve.value;
        final double exitV = _exitCurve.value;
        final bool isTransitioning =
            _controller.isAnimating && _previousIndex != widget.index;

        return Stack(
          fit: StackFit.expand,
          children: List<Widget>.generate(widget.children.length, (int i) {
            final bool isCurrent = i == widget.index;
            final bool isLeaving = isTransitioning && i == _previousIndex;
            final bool isVisible = isCurrent || isLeaving;

            double dx = 0.0;
            double dy = 0.0;
            double scale = 1.0;
            double opacity = 1.0;

            if (isLeaving) {
              dx = -24.0 * _direction * exitV;
              scale = 1.0 - (0.038 * exitV);
              opacity = (1.0 - exitV).clamp(0.0, 1.0);
            } else if (isCurrent && isTransitioning) {
              dx = 28.0 * _direction * (1.0 - enterV);
              dy = 6.0 * (1.0 - enterV);
              scale = 0.968 + (0.032 * enterV);
              opacity = (0.12 + 0.88 * enterV).clamp(0.0, 1.0);
            }

            // Identical ancestor chain keeps every tab's State 100% preserved.
            return Offstage(
              offstage: !isVisible,
              child: IgnorePointer(
                ignoring: !isCurrent,
                child: TickerMode(
                  enabled: isCurrent,
                  child: Opacity(
                    opacity: opacity,
                    child: Transform.translate(
                      offset: Offset(dx, dy),
                      child: Transform.scale(
                        scale: scale,
                        child: widget.children[i],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// 4. Staggered fade + gentle rise entrance for cards, bubbles, and sections.
class StaggeredEntrance extends StatefulWidget {
  final Widget child;
  final int delayMs;
  final int durationMs;
  final double slideOffsetY;

  const StaggeredEntrance({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.durationMs = 440,
    this.slideOffsetY = 18,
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
            child: Transform.scale(
              scale: 0.975 + 0.025 * v,
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// 5. Gentle continuous floating motion (great for Study Buddy avatars & emblems).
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

/// 6. Tactile spring press micro-interaction wrapper for buttons and cards.
class SpringTapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final bool enableHaptic;

  const SpringTapScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.945,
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
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// 7. Metallic Shimmer Light-Sweep across Hero Cards, AI Badges & Featured Icons.
class ShimmerSweep extends StatefulWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final Duration duration;
  final Color sheenColor;

  const ShimmerSweep({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.duration = const Duration(milliseconds: 3400),
    this.sheenColor = Colors.white,
  });

  @override
  State<ShimmerSweep> createState() => _ShimmerSweepState();
}

class _ShimmerSweepState extends State<ShimmerSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Stack(
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (context, _) {
                  final double v = (_ctrl.value / 0.38).clamp(0.0, 1.0);
                  if (_ctrl.value > 0.38) return const SizedBox.shrink();
                  final double slide = -1.4 + (v * 2.8);
                  return FractionalTranslation(
                    translation: Offset(slide, 0),
                    child: Transform.rotate(
                      angle: 0.28,
                      child: Container(
                        width: 68,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              widget.sheenColor.withAlpha(0),
                              widget.sheenColor.withAlpha(58),
                              widget.sheenColor.withAlpha(0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 8. Soft breathing neon glow wrapper for primary CTA buttons & active badges.
class PulseGlowWrapper extends StatefulWidget {
  final Widget child;
  final Color glowColor;
  final BorderRadius borderRadius;

  const PulseGlowWrapper({
    super.key,
    required this.child,
    required this.glowColor,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
  });

  @override
  State<PulseGlowWrapper> createState() => _PulseGlowWrapperState();
}

class _PulseGlowWrapperState extends State<PulseGlowWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final double v = Curves.easeInOutSine.transform(_ctrl.value);
        return Container(
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            boxShadow: [
              BoxShadow(
                color: widget.glowColor.withAlpha((34 + v * 60).round()),
                blurRadius: 12 + v * 12,
                spreadRadius: v * 2.5,
              ),
            ],
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// 9. Smooth Bouncing 3-Dot Wave for Doubt AI Thinking Indicator.
class TypingDotsWave extends StatefulWidget {
  final Color color;
  final double dotSize;

  const TypingDotsWave({
    super.key,
    required this.color,
    this.dotSize = 7.0,
  });

  @override
  State<TypingDotsWave> createState() => _TypingDotsWaveState();
}

class _TypingDotsWaveState extends State<TypingDotsWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final double phase = (_ctrl.value * 2 * pi) - (i * 0.9);
            final double bounce = (sin(phase) + 1) / 2;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              child: Transform.translate(
                offset: Offset(0, -5.5 * bounce),
                child: Container(
                  width: widget.dotSize,
                  height: widget.dotSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color
                        .withAlpha((110 + (bounce * 145)).round()),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// 10. Animated Dancing Streak Flame Badge (Duolingo-style micro-motion).
class AnimatedFlameBadge extends StatefulWidget {
  final Color color;
  final double size;

  const AnimatedFlameBadge({
    super.key,
    this.color = const Color(0xFFF97316),
    this.size = 20,
  });

  @override
  State<AnimatedFlameBadge> createState() => _AnimatedFlameBadgeState();
}

class _AnimatedFlameBadgeState extends State<AnimatedFlameBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final double v = Curves.easeInOut.transform(_ctrl.value);
        return Transform.scale(
          scale: 0.94 + v * 0.14,
          child: Transform.rotate(
            angle: (v - 0.5) * 0.14,
            child: Icon(
              Icons.local_fire_department_rounded,
              color: widget.color,
              size: widget.size,
            ),
          ),
        );
      },
    );
  }
}

/// 11. Smooth Count-Up Odometer Number Text for Stats & Percentages.
class AnimatedCounterText extends StatelessWidget {
  final num value;
  final String Function(num animatedVal) formatter;
  final TextStyle? style;
  final Duration duration;

  const AnimatedCounterText({
    super.key,
    required this.value,
    required this.formatter,
    this.style,
    this.duration = const Duration(milliseconds: 650),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, val, _) {
        return Text(formatter(val), style: style);
      },
    );
  }
}

/// 12. Flagship Breathing Aura + Dual Counter-Rotating Orbital Sparks Ring (Study Mode 2.0).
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
    this.size = 282,
  });

  @override
  State<BreathingFocusRing> createState() => _BreathingFocusRingState();
}

class _BreathingFocusRingState extends State<BreathingFocusRing>
    with TickerProviderStateMixin {
  late final AnimationController _breathCtrl;
  late final AnimationController _orbitCtrl;
  late final AnimationController _rippleCtrl;

  @override
  void initState() {
    super.initState();
    _breathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);

    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat();

    _rippleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat();
  }

  @override
  void dispose() {
    _breathCtrl.dispose();
    _orbitCtrl.dispose();
    _rippleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_breathCtrl, _orbitCtrl, _rippleCtrl]),
          builder: (context, child) {
            return CustomPaint(
              painter: _BreathingRingPainter(
                progress: widget.progress.clamp(0.0, 1.0),
                breathValue: Curves.easeInOutSine.transform(_breathCtrl.value),
                orbitAngle: _orbitCtrl.value * 2 * pi,
                rippleValue: Curves.easeOut.transform(_rippleCtrl.value),
                color: widget.color,
              ),
              child: Center(child: child),
            );
          },
          child: widget.child,
        ),
      ),
    );
  }
}

class _BreathingRingPainter extends CustomPainter {
  final double progress;
  final double breathValue;
  final double orbitAngle;
  final double rippleValue;
  final Color color;

  const _BreathingRingPainter({
    required this.progress,
    required this.breathValue,
    required this.orbitAngle,
    required this.rippleValue,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double baseRadius = (min(size.width, size.height) / 2) - 24;

    final double waveRadius = baseRadius + (rippleValue * 24);
    final int waveAlpha = ((1.0 - rippleValue) * 65).round().clamp(0, 255);
    canvas.drawCircle(
      center,
      waveRadius,
      Paint()
        ..color = color.withAlpha(waveAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    final double outerAuraRadius = baseRadius + 9 + (breathValue * 10);
    canvas.drawCircle(
      center,
      outerAuraRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withAlpha((24 + (breathValue * 28)).round()),
            color.withAlpha(0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: outerAuraRadius)),
    );

    final double outerTrackR = baseRadius + 11;
    canvas.drawCircle(
      center,
      outerTrackR,
      Paint()
        ..color = color.withAlpha((24 + (breathValue * 24)).round())
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    canvas.drawCircle(
      center,
      baseRadius,
      Paint()
        ..color = color.withAlpha(38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13
        ..strokeCap = StrokeCap.round,
    );

    if (progress > 0.002) {
      final Rect arcRect = Rect.fromCircle(center: center, radius: baseRadius);
      canvas.drawArc(
        arcRect,
        -pi / 2,
        2 * pi * progress,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 13
          ..strokeCap = StrokeCap.round,
      );

      final double tipAngle = -pi / 2 + (2 * pi * progress);
      final Offset tip = Offset(
        center.dx + cos(tipAngle) * baseRadius,
        center.dy + sin(tipAngle) * baseRadius,
      );
      canvas.drawCircle(
        tip,
        11 + (breathValue * 2.5),
        Paint()..color = color.withAlpha(90),
      );
      canvas.drawCircle(tip, 5.5, Paint()..color = Colors.white);
    }

    final Offset spark1 = Offset(
      center.dx + cos(orbitAngle) * outerTrackR,
      center.dy + sin(orbitAngle) * outerTrackR,
    );
    canvas.drawCircle(spark1, 7.0, Paint()..color = color.withAlpha(95));
    canvas.drawCircle(spark1, 3.2, Paint()..color = Colors.white.withAlpha(240));

    final double innerTrackR = baseRadius - 13;
    final Offset spark2 = Offset(
      center.dx + cos(-orbitAngle * 1.4 + pi) * innerTrackR,
      center.dy + sin(-orbitAngle * 1.4 + pi) * innerTrackR,
    );
    canvas.drawCircle(
      spark2,
      5.0,
      Paint()..color = Colors.amberAccent.withAlpha(85),
    );
    canvas.drawCircle(
      spark2,
      2.4,
      Paint()..color = Colors.white.withAlpha(220),
    );
  }

  @override
  bool shouldRepaint(covariant _BreathingRingPainter old) =>
      old.progress != progress ||
      old.breathValue != breathValue ||
      old.orbitAngle != orbitAngle ||
      old.rippleValue != rippleValue ||
      old.color != color;
}

/// 13. Upgraded Star & Ribbon Confetti Celebration Overlay.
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
    Color(0xFFFBBF24),
  ];

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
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
    _particles = List.generate(46, (i) {
      final double angle = -pi / 2 + (_rng.nextDouble() - 0.5) * 2.15;
      final double speed = 250 + _rng.nextDouble() * 380;
      return _ConfettiParticle(
        vx: cos(angle) * speed,
        vy: sin(angle) * speed - 105,
        size: 5 + _rng.nextDouble() * 6.5,
        color: _palette[i % _palette.length],
        rotationSpeed: (_rng.nextDouble() - 0.5) * 13,
        shapeType: i % 3,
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
                if (!_anim.isAnimating || _anim.isCompleted) {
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
  final int shapeType;

  const _ConfettiParticle({
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.rotationSpeed,
    required this.shapeType,
  });
}

class _ConfettiPainter extends CustomPainter {
  final List<_ConfettiParticle> particles;
  final double t;

  const _ConfettiPainter({required this.particles, required this.t});

  void _drawStar(Canvas canvas, double radius, Paint paint) {
    final Path path = Path();
    for (int i = 0; i < 10; i++) {
      final double r = i.isEven ? radius : radius * 0.45;
      final double a = (i * pi / 5) - (pi / 2);
      final double x = cos(a) * r;
      final double y = sin(a) * r;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double originX = size.width / 2;
    final double originY = size.height * 0.42;
    final double opacity = (1.0 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
    const double gravity = 800.0;

    for (final _ConfettiParticle p in particles) {
      final double x = originX + p.vx * t;
      final double y = originY + p.vy * t + 0.5 * gravity * t * t;
      final Paint paint = Paint()
        ..color = p.color.withAlpha((opacity * 255).round());

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotationSpeed * t);
      if (p.shapeType == 0) {
        _drawStar(canvas, p.size * 0.85, paint);
      } else if (p.shapeType == 2) {
        canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size * 1.5,
              height: p.size * 0.65,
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

/// 14. Flagship Twinkling Starfield + Orbital Arc Splash Intro (1.55s, tap to skip).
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
      duration: const Duration(milliseconds: 1550),
    );

    _logoScale = Tween<double>(begin: 0.62, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.0, 0.52, curve: Curves.easeOutBack),
      ),
    );
    _logoFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.0, 0.32, curve: Curves.easeOut),
    );
    _textFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.28, 0.72, curve: Curves.easeOutExpo),
    );
    _ringPulse = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.10, 0.96, curve: Curves.easeOutQuart),
    );

    _ctrl.forward().whenComplete(() {
      Future<void>.delayed(const Duration(milliseconds: 200), _finish);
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
        Color.lerp(widget.primaryColor, const Color(0xFF060913), 0.84) ??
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
                widget.primaryColor.withAlpha(122),
                deepBg,
              ],
              radius: 0.95,
            ),
          ),
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final double ring1 = 108 + (_ringPulse.value * 145);
              final double ring2 = 88 + (_ringPulse.value * 95);
              final double ringOp = (1.0 - _ringPulse.value).clamp(0.0, 1.0);

              return Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _SplashStarsPainter(t: _ctrl.value),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 260,
                          height: 260,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CustomPaint(
                                size: const Size(164, 164),
                                painter: _SplashOrbitPainter(
                                  t: _ctrl.value,
                                  primary: widget.primaryColor,
                                  secondary: widget.secondaryColor,
                                ),
                              ),
                              Container(
                                width: ring1,
                                height: ring1,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white
                                        .withAlpha((ringOp * 115).round()),
                                    width: 2,
                                  ),
                                ),
                              ),
                              Container(
                                width: ring2,
                                height: ring2,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.amberAccent
                                        .withAlpha((ringOp * 90).round()),
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              Opacity(
                                opacity: _logoFade.value,
                                child: Transform.scale(
                                  scale: _logoScale.value,
                                  child: ShimmerSweep(
                                    borderRadius: BorderRadius.circular(30),
                                    duration:
                                        const Duration(milliseconds: 1400),
                                    child: Container(
                                      width: 106,
                                      height: 106,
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
                                            color: widget.primaryColor
                                                .withAlpha(155),
                                            blurRadius: 36,
                                            offset: const Offset(0, 14),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.auto_stories_rounded,
                                        color: Colors.white,
                                        size: 54,
                                      ),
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
                                    fontSize: 33,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  widget.tagline,
                                  style: TextStyle(
                                    color: Colors.white.withAlpha(205),
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                                const SizedBox(height: 22),
                                Container(
                                  width: 120,
                                  height: 3.5,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withAlpha(32),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor:
                                        Curves.easeOutCubic.transform(_ctrl.value),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            widget.primaryColor,
                                            widget.secondaryColor,
                                            Colors.white,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SplashOrbitPainter extends CustomPainter {
  final double t;
  final Color primary;
  final Color secondary;

  const _SplashOrbitPainter({
    required this.t,
    required this.primary,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width / 2 - 4;
    final double startAngle = -pi / 2 + (t * 2.2 * pi);
    final double sweep = (0.4 + 0.9 * sin(t * pi)) * pi;
    final int alpha = ((1.0 - (t * 0.25)) * 180).round().clamp(0, 255);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweep,
      false,
      Paint()
        ..shader = SweepGradient(
          startAngle: startAngle,
          endAngle: startAngle + sweep,
          colors: [
            primary.withAlpha(0),
            secondary.withAlpha(alpha),
            Colors.white.withAlpha(alpha),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SplashOrbitPainter old) => old.t != t;
}

class _SplashStarsPainter extends CustomPainter {
  final double t;
  const _SplashStarsPainter({required this.t});

  static const List<Offset> _starCoords = [
    Offset(0.14, 0.18),
    Offset(0.84, 0.15),
    Offset(0.24, 0.72),
    Offset(0.78, 0.68),
    Offset(0.12, 0.48),
    Offset(0.89, 0.42),
    Offset(0.38, 0.22),
    Offset(0.66, 0.82),
    Offset(0.52, 0.12),
    Offset(0.30, 0.86),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < _starCoords.length; i++) {
      final Offset frac = _starCoords[i];
      final double twinkle = (sin((t * 2 * pi * 1.5) + i * 1.3) + 1) / 2;
      final Offset pos = Offset(
        size.width * frac.dx,
        size.height * frac.dy - (t * 10),
      );
      canvas.drawCircle(
        pos,
        1.5 + (twinkle * 2.2),
        Paint()..color = Colors.white.withAlpha((45 + twinkle * 175).round()),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SplashStarsPainter old) => old.t != t;
}

/// 15. Flowing Neon Aurora Ribbon (great for AppBar bottom border).
class AnimatedGradientBar extends StatefulWidget {
  final List<Color> colors;
  final double height;
  final Duration duration;

  const AnimatedGradientBar({
    super.key,
    required this.colors,
    this.height = 2.5,
    this.duration = const Duration(seconds: 4),
  });

  @override
  State<AnimatedGradientBar> createState() => _AnimatedGradientBarState();
}

class _AnimatedGradientBarState extends State<AnimatedGradientBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final double shift = (_ctrl.value * 2.0) - 1.0;
          return Container(
            height: widget.height,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-1.4 + shift, 0),
                end: Alignment(1.4 + shift, 0),
                colors: [
                  ...widget.colors,
                  widget.colors.first,
                ],
                tileMode: TileMode.mirror,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 16. Elastic Pop + Soft Halo Icon for Navigation Bar & Tablet Rail.
class BouncyNavIcon extends StatefulWidget {
  final IconData icon;
  final Color color;
  final double size;

  const BouncyNavIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 24,
  });

  @override
  State<BouncyNavIcon> createState() => _BouncyNavIconState();
}

class _BouncyNavIconState extends State<BouncyNavIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.76, end: 1.18)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.18, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 45,
      ),
    ]).animate(_ctrl);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scale,
      builder: (context, child) {
        return Transform.scale(
          scale: _scale.value,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: widget.color.withAlpha(62),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: child,
          ),
        );
      },
      child: Icon(widget.icon, color: widget.color, size: widget.size),
    );
  }
}

/// 17. Interactive 3D Physical Tilt Card (scroll-safe, tilts toward finger on press).
class TiltPressCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final double maxTilt;

  const TiltPressCard({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    this.maxTilt = 0.08,
  });

  @override
  State<TiltPressCard> createState() => _TiltPressCardState();
}

class _TiltPressCardState extends State<TiltPressCard> {
  double _tiltX = 0.0;
  double _tiltY = 0.0;
  bool _pressed = false;

  void _updateTilt(Offset localPosition, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final double nx = ((localPosition.dx / size.width) - 0.5) * 2.0;
    final double ny = ((localPosition.dy / size.height) - 0.5) * 2.0;
    setState(() {
      _pressed = true;
      _tiltY = -nx * widget.maxTilt;
      _tiltX = ny * widget.maxTilt;
    });
  }

  void _resetTilt() {
    if (!_pressed && _tiltX == 0 && _tiltY == 0) return;
    setState(() {
      _pressed = false;
      _tiltX = 0.0;
      _tiltY = 0.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Matrix4 matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0014)
      ..rotateX(_tiltX)
      ..rotateY(_tiltY)
      ..scale(_pressed ? 0.975 : 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (TapDownDetails details) {
        final RenderBox? box = context.findRenderObject() as RenderBox?;
        if (box != null) {
          _updateTilt(details.localPosition, box.size);
        } else {
          setState(() => _pressed = true);
        }
      },
      onTapUp: (_) => _resetTilt(),
      onTapCancel: _resetTilt,
      onTap: widget.onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              widget.onTap!();
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        transformAlignment: Alignment.center,
        transform: matrix,
        child: ClipRRect(
          borderRadius: widget.borderRadius,
          child: widget.child,
        ),
      ),
    );
  }
}
