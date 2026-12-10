import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 0. Flagship Global Scroll Behavior: silky elastic bounce physics across the
/// entire app with zero harsh Android glow artifacts.
class StudyPrepScrollBehavior extends MaterialScrollBehavior {
  const StudyPrepScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics();
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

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
          transitionDuration: const Duration(milliseconds: 340),
          reverseTransitionDuration: const Duration(milliseconds: 240),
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

/// 1B. Circular Iris Bloom Route: expands the new screen in a glowing circle
/// radiating directly from the button you tapped (and folds back on pop).
class CircularRevealRoute<T> extends PageRouteBuilder<T> {
  final WidgetBuilder builder;
  final Offset? origin;
  final Color? ringColor;

  CircularRevealRoute({
    required this.builder,
    this.origin,
    this.ringColor,
  }) : super(
          transitionDuration: const Duration(milliseconds: 420),
          reverseTransitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final CurvedAnimation curve = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutQuart,
              reverseCurve: Curves.easeInCubic,
            );

            return AnimatedBuilder(
              animation: curve,
              builder: (context, routedChild) {
                final double f = curve.value;
                final bool active = f < 0.999;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipPath(
                      clipBehavior: active ? Clip.antiAlias : Clip.none,
                      clipper: _CircularRevealClipper(
                        fraction: f,
                        origin: origin,
                      ),
                      child: routedChild,
                    ),
                    if (active && f > 0.01)
                      IgnorePointer(
                        child: CustomPaint(
                          painter: _CircularRevealEdgePainter(
                            fraction: f,
                            origin: origin,
                            color: ringColor ??
                                Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                  ],
                );
              },
              child: child,
            );
          },
        );
}

class _CircularRevealClipper extends CustomClipper<Path> {
  final double fraction;
  final Offset? origin;

  const _CircularRevealClipper({
    required this.fraction,
    this.origin,
  });

  @override
  Path getClip(Size size) {
    if (fraction >= 0.999) {
      return Path()..addRect(Offset.zero & size);
    }
    final Offset center = origin ?? Offset(size.width / 2, size.height / 2);
    final double dx = max(center.dx, size.width - center.dx);
    final double dy = max(center.dy, size.height - center.dy);
    final double maxRadius = sqrt(dx * dx + dy * dy);
    final double radius = maxRadius * fraction.clamp(0.0, 1.0);
    return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  @override
  bool shouldReclip(covariant _CircularRevealClipper oldClipper) =>
      oldClipper.fraction != fraction || oldClipper.origin != origin;
}

class _CircularRevealEdgePainter extends CustomPainter {
  final double fraction;
  final Offset? origin;
  final Color color;

  const _CircularRevealEdgePainter({
    required this.fraction,
    required this.origin,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = origin ?? Offset(size.width / 2, size.height / 2);
    final double dx = max(center.dx, size.width - center.dx);
    final double dy = max(center.dy, size.height - center.dy);
    final double maxRadius = sqrt(dx * dx + dy * dy);
    final double radius = maxRadius * fraction;
    final double fade = (1.0 - fraction).clamp(0.0, 1.0);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withAlpha((fade * 145).round())
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0 + (fade * 5.0),
    );
  }

  @override
  bool shouldRepaint(covariant _CircularRevealEdgePainter old) =>
      old.fraction != fraction || old.origin != origin || old.color != color;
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

  final Widget wrappedChild = FadeTransition(
    opacity: Tween<double>(begin: 1.0, end: 0.88).animate(exitCurve),
    child: ScaleTransition(
      scale: Tween<double>(begin: 1.0, end: 0.95).animate(exitCurve),
      child: child,
    ),
  );

  switch (style) {
    case SmoothRouteStyle.bloom:
      return FadeTransition(
        opacity: enterCurve,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(enterCurve),
          child: wrappedChild,
        ),
      );

    case SmoothRouteStyle.sharedAxisHorizontal:
      return FadeTransition(
        opacity: enterCurve,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.12, 0.0),
            end: Offset.zero,
          ).animate(enterCurve),
          child: wrappedChild,
        ),
      );

    case SmoothRouteStyle.depth:
      return FadeTransition(
        opacity: enterCurve,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.0, 0.05),
            end: Offset.zero,
          ).animate(enterCurve),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.965, end: 1.0).animate(enterCurve),
            child: wrappedChild,
          ),
        ),
      );
  }
}

/// 2. GPU-Cached Living Aurora Mesh + Micro-Particles Backdrop.
/// Pre-caches radial shaders so 60/120Hz frames perform zero shader allocations,
/// and pauses automatically when the app is in background.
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
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  final _AuroraShaderCache _shaderCache = _AuroraShaderCache();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
                Color(0xFF0B1026),
                Color(0xFF131336),
                Color(0xFF091B2C),
              ]
            : const [
                Color(0xFFECEBFF),
                Color(0xFFFFF0F6),
                Color(0xFFE7F7FF),
                Color(0xFFECFDF5),
              ]);

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: baseGradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: AnimatedBuilder(
                  animation: _ctrl,
                  builder: (context, _) {
                    return CustomPaint(
                      isComplex: true,
                      willChange: true,
                      painter: _AuroraPainter(
                        rawT: _ctrl.value,
                        t: _ctrl.value * 2 * pi,
                        primary: widget.primary,
                        secondary: widget.secondary,
                        isDark: widget.isDark,
                        isAmoled: widget.isAmoled,
                        cache: _shaderCache,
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

class _AuroraShaderCache {
  double cachedDim = -1;
  Color? cachedPrimary;
  Color? cachedSecondary;
  bool? cachedIsDark;
  bool? cachedIsAmoled;

  Paint? p1;
  Paint? p2;
  Paint? p3;
  Paint? p4;
  double r1 = 0;
  double r2 = 0;
  double r3 = 0;
  double r4 = 0;

  void ensureShaders({
    required double baseDim,
    required Color primary,
    required Color secondary,
    required bool isDark,
    required bool isAmoled,
  }) {
    if (p1 != null &&
        (cachedDim - baseDim).abs() < 1.0 &&
        cachedPrimary == primary &&
        cachedSecondary == secondary &&
        cachedIsDark == isDark &&
        cachedIsAmoled == isAmoled) {
      return;
    }

    cachedDim = baseDim;
    cachedPrimary = primary;
    cachedSecondary = secondary;
    cachedIsDark = isDark;
    cachedIsAmoled = isAmoled;

    const Color warmPop = Color(0xFFF472B6);
    const Color goldPop = Color(0xFFFBBF24);

    final int aPrimary = isAmoled ? 44 : (isDark ? 72 : 68);
    final int aSecondary = isAmoled ? 36 : (isDark ? 60 : 62);
    final int aWarm = isAmoled ? 30 : (isDark ? 48 : 58);
    final int aGold = isAmoled ? 22 : (isDark ? 34 : 52);

    r1 = baseDim * 0.44;
    r2 = baseDim * 0.38;
    r3 = baseDim * 0.46;
    r4 = baseDim * 0.36;

    Paint makeUnitOrb(double radius, Color color, int alpha) {
      return Paint()
        ..shader = RadialGradient(
          colors: [
            color.withAlpha(alpha),
            color.withAlpha((alpha * 0.42).round()),
            color.withAlpha(0),
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius));
    }

    p1 = makeUnitOrb(r1, primary, aPrimary);
    p2 = makeUnitOrb(r2, warmPop, aWarm);
    p3 = makeUnitOrb(r3, secondary, aSecondary);
    p4 = makeUnitOrb(r4, goldPop, aGold);
  }
}

class _AuroraPainter extends CustomPainter {
  final double rawT;
  final double t;
  final Color primary;
  final Color secondary;
  final bool isDark;
  final bool isAmoled;
  final _AuroraShaderCache cache;

  const _AuroraPainter({
    required this.rawT,
    required this.t,
    required this.primary,
    required this.secondary,
    required this.isDark,
    required this.isAmoled,
    required this.cache,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double baseDim = max(size.width, size.height);
    if (baseDim <= 0) return;

    cache.ensureShaders(
      baseDim: baseDim,
      primary: primary,
      secondary: secondary,
      isDark: isDark,
      isAmoled: isAmoled,
    );

    void drawTranslatedOrb(Offset center, double radius, Paint paint) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.drawCircle(Offset.zero, radius, paint);
      canvas.restore();
    }

    drawTranslatedOrb(
      Offset(
        size.width * (0.14 + 0.08 * sin(t)),
        size.height * (0.12 + 0.06 * cos(t * 0.9)),
      ),
      cache.r1,
      cache.p1!,
    );

    drawTranslatedOrb(
      Offset(
        size.width * (0.88 + 0.06 * cos(t * 0.8)),
        size.height * (0.20 + 0.08 * sin(t * 1.1)),
      ),
      cache.r2,
      cache.p2!,
    );

    drawTranslatedOrb(
      Offset(
        size.width * (0.80 + 0.08 * sin(t * 0.7 + 1.2)),
        size.height * (0.82 + 0.07 * cos(t)),
      ),
      cache.r3,
      cache.p3!,
    );

    drawTranslatedOrb(
      Offset(
        size.width * (0.16 + 0.07 * cos(t * 1.1 + 2.0)),
        size.height * (0.76 + 0.06 * sin(t * 0.85)),
      ),
      cache.r4,
      cache.p4!,
    );

    const Color warmPop = Color(0xFFF472B6);
    const int moteCount = 12;
    final Paint motePaint = Paint();
    for (int i = 0; i < moteCount; i++) {
      final double seedX = ((i * 37) % 100) / 100.0;
      final double seedY = ((i * 53) % 100) / 100.0;
      final double progress = (seedY - rawT + 1.0) % 1.0;
      final double x =
          size.width * seedX + sin((rawT * 2 * pi) + i * 1.4) * 12.0;
      final double y = size.height * progress;
      final double edgeFade = sin(progress * pi).clamp(0.0, 1.0);
      final double twinkle = (0.55 + 0.45 * sin(t * 2.0 + i * 1.9));
      final Color moteColor = i.isEven
          ? (isDark ? Colors.white : primary)
          : (i % 3 == 0 ? secondary : warmPop);
      final int alpha = ((isDark ? 92 : 68) * edgeFade * twinkle).round();
      if (alpha > 6) {
        final double radius = 1.6 + (i % 3) * 0.75;
        motePaint.color = moteColor.withAlpha(alpha);
        canvas.drawCircle(Offset(x, y), radius, motePaint);
      }
    }

  }

  @override
  bool shouldRepaint(covariant _AuroraPainter old) =>
      old.rawT != rawT ||
      old.primary != primary ||
      old.secondary != secondary ||
      old.isDark != isDark ||
      old.isAmoled != isAmoled;
}

/// 3. State-preserving dual-layer 3D perspective animated tab stack.
/// Zero extra Transform/Opacity layers when idle + RepaintBoundary isolation per tab!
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
      curve: Curves.easeOutCubic,
    );
    _exitCurve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutQuad,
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
            double scale = 1.0;
            double opacity = 1.0;

            if (isLeaving) {
              dx = -16.0 * _direction * exitV;
              scale = 1.0 - (0.02 * exitV);
              opacity = (1.0 - exitV).clamp(0.0, 1.0);
            } else if (isCurrent && isTransitioning) {
              dx = 18.0 * _direction * (1.0 - enterV);
              scale = 0.985 + (0.015 * enterV);
              opacity = (0.25 + 0.75 * enterV).clamp(0.0, 1.0);
            }

            final Matrix4 transform = (dx == 0.0 && scale == 1.0)
                ? Matrix4.identity()
                : (Matrix4.identity()
                  ..translate(dx, 0.0)
                  ..scale(scale, scale, 1.0));

            // Keep the EXACT same widget tree shape at every index forever so
            // Flutter NEVER unmounts or resets tab state, scroll position, or animations!
            return Offstage(
              offstage: !isVisible,
              child: IgnorePointer(
                ignoring: !isCurrent,
                child: TickerMode(
                  enabled: isCurrent,
                  child: Opacity(
                    opacity: opacity,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: transform,
                      child: RepaintBoundary(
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
    this.durationMs = 360,
    this.slideOffsetY = 14,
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
        final double v = _curve.value.clamp(0.0, 1.0);
        final bool done = v >= 0.999;
        final double dy = done ? 0.0 : widget.slideOffsetY * (1.0 - v);
        final double sc = done ? 1.0 : (0.98 + 0.02 * v);
        final Matrix4 mat = done
            ? Matrix4.identity()
            : (Matrix4.identity()
              ..translate(0.0, dy)
              ..scale(sc, sc, 1.0));
        return Opacity(
          opacity: done ? 1.0 : v,
          child: Transform(
            alignment: Alignment.center,
            transform: mat,
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// 5. Gentle continuous floating motion (GPU-isolated with RepaintBoundary).
class GentleFloat extends StatefulWidget {
  final Widget child;
  final double distance;
  final Duration duration;

  const GentleFloat({
    super.key,
    required this.child,
    this.distance = 4.5,
    this.duration = const Duration(milliseconds: 2600),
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
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final double dy = sin(_controller.value * pi) * -widget.distance;
          return Transform.translate(
            offset: Offset(0, dy),
            child: child,
          );
        },
        child: widget.child,
      ),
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
    this.pressedScale = 0.95,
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

/// 7. Dual-Beam Diagonal Prism Shimmer Light-Sweep (zero-work during rest interval).
class ShimmerSweep extends StatefulWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final Duration duration;
  final Color sheenColor;

  const ShimmerSweep({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.duration = const Duration(milliseconds: 3800),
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
    final Widget dualPrismBeam = Transform.rotate(
      angle: 0.28,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  widget.sheenColor.withAlpha(0),
                  widget.sheenColor.withAlpha(64),
                  widget.sheenColor.withAlpha(0),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 14,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  widget.sheenColor.withAlpha(0),
                  widget.sheenColor.withAlpha(42),
                  widget.sheenColor.withAlpha(0),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return ClipRRect(
      borderRadius: widget.borderRadius,
      clipBehavior: Clip.hardEdge,
      child: Stack(
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _ctrl,
                  builder: (context, cachedBar) {
                    if (_ctrl.value > 0.34) return const SizedBox.shrink();
                    final double v = (_ctrl.value / 0.34).clamp(0.0, 1.0);
                    final double slide = -1.45 + (v * 2.9);
                    return FractionalTranslation(
                      translation: Offset(slide, 0),
                      child: cachedBar,
                    );
                  },
                  child: dualPrismBeam,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 8. GPU-Composited Breathing Neon Glow Wrapper.
/// Uses FadeTransition on a static cached shadow layer (zero per-frame blur rasterization!).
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
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _opacity = Tween<double>(begin: 0.42, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: FadeTransition(
                opacity: _opacity,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: widget.borderRadius,
                    boxShadow: [
                      BoxShadow(
                        color: widget.glowColor.withAlpha(90),
                        blurRadius: 20,
                        spreadRadius: 1.5,
                      ),
                    ],
                  ),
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

/// 8B. Live Sonar Pulse Status Dot (great for AppBar & active focus indicators).
class LiveSonarDot extends StatefulWidget {
  final Color color;
  final double size;

  const LiveSonarDot({
    super.key,
    required this.color,
    this.size = 7.5,
  });

  @override
  State<LiveSonarDot> createState() => _LiveSonarDotState();
}

class _LiveSonarDotState extends State<LiveSonarDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2100),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size * 2.4,
        height: widget.size * 2.4,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final double v = Curves.easeOut.transform(_ctrl.value);
                final double scale = 0.8 + (v * 1.55);
                final int alpha = ((1.0 - v) * 145).round().clamp(0, 255);
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withAlpha(alpha),
                    ),
                  ),
                );
              },
            ),
            Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
              ),
            ),
          ],
        ),
      ),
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
    return RepaintBoundary(
      child: AnimatedBuilder(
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
      ),
    );
  }
}

/// 10. Animated Dancing Streak Flame Badge.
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
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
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
        builder: (context, child) {
          final double v = Curves.easeInOutSine.transform(_ctrl.value);
          final int glowAlpha = (28 + (v * 42)).round().clamp(0, 255);
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: widget.size * 1.15,
                height: widget.size * 1.15,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      widget.color.withAlpha(glowAlpha),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              Transform.scale(
                scale: 0.96 + (v * 0.08),
                child: child,
              ),
            ],
          );
        },
        child: Icon(
          Icons.local_fire_department_rounded,
          color: widget.color,
          size: widget.size,
        ),
      ),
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
    this.duration = const Duration(milliseconds: 550),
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

/// 12. Flagship Chronograph Dial + Breathing Aura + Dual Orbital Sparks (Study Mode 2.0).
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

    // Expanding sonar wave
    final double waveRadius = baseRadius + (rippleValue * 24);
    final int waveAlpha = ((1.0 - rippleValue) * 68).round().clamp(0, 255);
    canvas.drawCircle(
      center,
      waveRadius,
      Paint()
        ..color = color.withAlpha(waveAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Soft breathing radial aura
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

    // Watch-grade 48-tick chronograph ring inside dial
    const int tickCount = 48;
    final Paint tickPaint = Paint()..strokeCap = StrokeCap.round;
    final double innerTickOuter = baseRadius - 12;
    for (int i = 0; i < tickCount; i++) {
      final double frac = i / tickCount;
      final double a = -pi / 2 + (frac * 2 * pi);
      final bool isMajor = i % 4 == 0;
      final bool isLit = frac <= progress;
      final double len = isMajor ? 7.0 : 3.5;
      tickPaint
        ..color = isLit
            ? color.withAlpha(isMajor ? 205 : 135)
            : color.withAlpha(isMajor ? 55 : 28)
        ..strokeWidth = isMajor ? 1.8 : 1.1;
      canvas.drawLine(
        Offset(
          center.dx + cos(a) * (innerTickOuter - len),
          center.dy + sin(a) * (innerTickOuter - len),
        ),
        Offset(
          center.dx + cos(a) * innerTickOuter,
          center.dy + sin(a) * innerTickOuter,
        ),
        tickPaint,
      );
    }

    // Outer orbital track
    final double outerTrackR = baseRadius + 11;
    canvas.drawCircle(
      center,
      outerTrackR,
      Paint()
        ..color = color.withAlpha((24 + (breathValue * 24)).round())
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Main track
    canvas.drawCircle(
      center,
      baseRadius,
      Paint()
        ..color = color.withAlpha(38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12.5
        ..strokeCap = StrokeCap.round,
    );

    // Progress arc with luminous head spark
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
          ..strokeWidth = 12.5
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
        Paint()..color = color.withAlpha(95),
      );
      canvas.drawCircle(tip, 5.5, Paint()..color = Colors.white);
    }

    // Outer orbiting energy spark
    final Offset spark1 = Offset(
      center.dx + cos(orbitAngle) * outerTrackR,
      center.dy + sin(orbitAngle) * outerTrackR,
    );
    canvas.drawCircle(spark1, 7.0, Paint()..color = color.withAlpha(95));
    canvas.drawCircle(spark1, 3.2, Paint()..color = Colors.white.withAlpha(240));

    // Inner counter-orbiting golden spark
    final double innerTrackR = baseRadius - 22;
    final Offset spark2 = Offset(
      center.dx + cos(-orbitAngle * 1.4 + pi) * innerTrackR,
      center.dy + sin(-orbitAngle * 1.4 + pi) * innerTrackR,
    );
    canvas.drawCircle(
      spark2,
      4.8,
      Paint()..color = Colors.amberAccent.withAlpha(88),
    );
    canvas.drawCircle(
      spark2,
      2.3,
      Paint()..color = Colors.white.withAlpha(225),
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

/// 13. Upgraded Shockwave Halo + 3D Tumbling Star & Ribbon Confetti Overlay.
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
      final double angle = -pi / 2 + (_rng.nextDouble() - 0.5) * 2.25;
      final double speed = 260 + _rng.nextDouble() * 390;
      return _ConfettiParticle(
        vx: cos(angle) * speed,
        vy: sin(angle) * speed - 110,
        size: 5 + _rng.nextDouble() * 6.5,
        color: _palette[i % _palette.length],
        rotationSpeed: (_rng.nextDouble() - 0.5) * 14,
        tumblePhase: _rng.nextDouble() * pi * 2,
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
            child: RepaintBoundary(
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
  final double tumblePhase;
  final int shapeType;

  const _ConfettiParticle({
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.rotationSpeed,
    required this.tumblePhase,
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

    // Expanding golden-violet shockwave ring in the first 45% of burst
    if (t < 0.48) {
      final double ringT = Curves.easeOutCubic.transform(t / 0.48);
      final double ringR = 16 + ringT * (min(size.width, size.height) * 0.36);
      final int ringAlpha = ((1.0 - ringT) * 140).round().clamp(0, 255);
      canvas.drawCircle(
        Offset(originX, originY),
        ringR,
        Paint()
          ..color = const Color(0xFFFBBF24).withAlpha(ringAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5 * (1.0 - ringT) + 1.0,
      );
    }

    final double opacity = (1.0 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
    const double gravity = 780.0;
    // Smooth air drag eases horizontal spread organically
    final double dragT = t - (0.18 * t * t);
    final Paint paint = Paint();

    for (final _ConfettiParticle p in particles) {
      final double x = originX + p.vx * dragT;
      final double y = originY + p.vy * t + 0.5 * gravity * t * t;
      paint.color = p.color.withAlpha((opacity * 255).round());

      // Simulated 3D paper tumble via vertical cos scaling
      final double tumbleY =
          (0.35 + 0.65 * cos((t * 10.0) + p.tumblePhase).abs());

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotationSpeed * t);
      canvas.scale(1.0, tumbleY);
      if (p.shapeType == 0) {
        _drawStar(canvas, p.size * 0.88, paint);
      } else if (p.shapeType == 2) {
        canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size * 1.55,
              height: p.size * 0.68,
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

/// 14. Flagship Kinetic Wordmark + Dual Orbital Arc Splash Intro (1.35s, tap to skip).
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
  bool _hapticFired = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1380),
    );

    _logoScale = Tween<double>(begin: 0.62, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.0, 0.50, curve: Curves.easeOutBack),
      ),
    );
    _logoFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.0, 0.30, curve: Curves.easeOut),
    );
    _textFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.24, 0.72, curve: Curves.easeOutExpo),
    );
    _ringPulse = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.08, 0.96, curve: Curves.easeOutQuart),
    );

    _ctrl.addListener(() {
      if (!_hapticFired && _ctrl.value >= 0.42) {
        _hapticFired = true;
        HapticFeedback.lightImpact();
      }
    });

    _ctrl.forward().whenComplete(() {
      Future<void>.delayed(const Duration(milliseconds: 160), _finish);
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
                widget.primaryColor.withAlpha(128),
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
              final double kineticSpacing = 7.2 * (1.0 - _textFade.value) - 0.6;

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
                                size: const Size(176, 176),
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
                                        .withAlpha((ringOp * 95).round()),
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
                                        const Duration(milliseconds: 1250),
                                    child: Container(
                                      width: 108,
                                      height: 108,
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
                                        border: Border.all(
                                          color: Colors.white.withAlpha(110),
                                          width: 1.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: widget.primaryColor
                                                .withAlpha(165),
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
                                Text(
                                  'StudyPrep',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 33,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: kineticSpacing,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  widget.tagline,
                                  style: TextStyle(
                                    color: Colors.white.withAlpha(210),
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                                const SizedBox(height: 22),
                                Container(
                                  width: 126,
                                  height: 3.5,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withAlpha(32),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: Curves.easeOutCubic
                                        .transform(_ctrl.value),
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
    final double sweep = (0.42 + 0.88 * sin(t * pi)) * pi;
    final int alpha = ((1.0 - (t * 0.25)) * 190).round().clamp(0, 255);

    // Primary orbital comet arc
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
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round,
    );

    // Counter-rotating golden inner arc
    final double innerR = radius - 14;
    final double innerStart = pi / 2 - (t * 2.6 * pi);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: innerR),
      innerStart,
      pi * 0.55,
      false,
      Paint()
        ..color = Colors.amberAccent.withAlpha((alpha * 0.65).round())
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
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
    final Paint paint = Paint();
    for (int i = 0; i < _starCoords.length; i++) {
      final Offset frac = _starCoords[i];
      final double twinkle = (sin((t * 2 * pi * 1.5) + i * 1.3) + 1) / 2;
      final Offset pos = Offset(
        size.width * frac.dx,
        size.height * frac.dy - (t * 10),
      );
      paint.color = Colors.white.withAlpha((45 + twinkle * 175).round());
      canvas.drawCircle(pos, 1.5 + (twinkle * 2.2), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SplashStarsPainter old) => old.t != t;
}

/// 15. Flowing Neon Aurora Ribbon (GPU-isolated with RepaintBoundary).
class AnimatedGradientBar extends StatefulWidget {
  final List<Color> colors;
  final double height;
  final Duration duration;

  const AnimatedGradientBar({
    super.key,
    required this.colors,
    this.height = 2.5,
    this.duration = const Duration(seconds: 5),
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
      duration: const Duration(milliseconds: 340),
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
          child: child,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withAlpha(64),
              blurRadius: 11,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Icon(widget.icon, color: widget.color, size: widget.size),
      ),
    );
  }
}

/// 17. Interactive 3D Physical Tilt Card + Specular Finger-Follow Glass Glint!
/// Zero overhead at rest (no saveLayer / no shader during scroll), lights up
/// with a frosted radial specular sheen right under the user's finger on touch.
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
    this.maxTilt = 0.065,
  });

  @override
  State<TiltPressCard> createState() => _TiltPressCardState();
}

class _TiltPressCardState extends State<TiltPressCard> {
  double _tiltX = 0.0;
  double _tiltY = 0.0;
  Alignment _glintAlign = Alignment.center;
  bool _pressed = false;

  void _updateTilt(Offset localPosition, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final double nx = ((localPosition.dx / size.width) - 0.5) * 2.0;
    final double ny = ((localPosition.dy / size.height) - 0.5) * 2.0;
    setState(() {
      _pressed = true;
      _tiltY = -nx * widget.maxTilt;
      _tiltX = ny * widget.maxTilt;
      _glintAlign = Alignment(nx.clamp(-1.0, 1.0), ny.clamp(-1.0, 1.0));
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
    final bool isNeutral = !_pressed && _tiltX == 0.0 && _tiltY == 0.0;
    final Matrix4 matrix = isNeutral
        ? Matrix4.identity()
        : (Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateX(_tiltX)
          ..rotateY(_tiltY));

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
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          transformAlignment: Alignment.center,
          transform: matrix,
          child: Stack(
            children: [
              widget.child,
              if (_pressed)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: widget.borderRadius,
                        gradient: RadialGradient(
                          center: _glintAlign,
                          radius: 0.92,
                          colors: [
                            Colors.white.withAlpha(42),
                            Colors.white.withAlpha(10),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 18. Telegram-Style Expanding Theme Switch Shockwave Ripple Overlay.
class ThemeRippleController extends ChangeNotifier {
  Offset? _origin;
  Color _color = const Color(0xFFF97316);
  int _pulseId = 0;

  Offset? get origin => _origin;
  Color get color => _color;
  int get pulseId => _pulseId;

  void trigger({Offset? origin, required Color color}) {
    _origin = origin;
    _color = color;
    _pulseId++;
    HapticFeedback.lightImpact();
    notifyListeners();
  }
}

class ThemeRippleOverlay extends StatefulWidget {
  final ThemeRippleController controller;
  final Widget child;

  const ThemeRippleOverlay({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  State<ThemeRippleOverlay> createState() => _ThemeRippleOverlayState();
}

class _ThemeRippleOverlayState extends State<ThemeRippleOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<double> _curve;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _curve = CurvedAnimation(parent: _anim, curve: Curves.easeOutQuart);
    widget.controller.addListener(_onTrigger);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTrigger);
    _anim.dispose();
    super.dispose();
  }

  void _onTrigger() {
    if (!mounted) return;
    _anim.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _curve,
                builder: (context, _) {
                  if (!_anim.isAnimating || _anim.isCompleted) {
                    return const SizedBox.shrink();
                  }
                  return CustomPaint(
                    painter: _ThemeRipplePainter(
                      t: _curve.value,
                      origin: widget.controller.origin,
                      color: widget.controller.color,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ThemeRipplePainter extends CustomPainter {
  final double t;
  final Offset? origin;
  final Color color;

  const _ThemeRipplePainter({
    required this.t,
    required this.origin,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = origin ?? Offset(size.width - 70, 48);
    final double dx = max(center.dx, size.width - center.dx);
    final double dy = max(center.dy, size.height - center.dy);
    final double maxR = sqrt(dx * dx + dy * dy) * 1.05;
    final double r = maxR * t;
    final double fade = (1.0 - t).clamp(0.0, 1.0);

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withAlpha(0),
            color.withAlpha((fade * 48).round()),
            color.withAlpha((fade * 95).round()),
          ],
          stops: const [0.55, 0.88, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: max(r, 1.0))),
    );

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = color.withAlpha((fade * 175).round())
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 + (fade * 6.0),
    );
  }

  @override
  bool shouldRepaint(covariant _ThemeRipplePainter old) =>
      old.t != t || old.origin != origin || old.color != color;
}

/// 19. Dual-Comet Rotating Neon Border for Hero Cards & Featured Panels.
class NeonCometBorder extends StatefulWidget {
  final Widget child;
  final Color primaryColor;
  final Color secondaryColor;
  final double borderRadius;
  final double strokeWidth;
  final Duration duration;

  const NeonCometBorder({
    super.key,
    required this.child,
    required this.primaryColor,
    this.secondaryColor = const Color(0xFFEC4899),
    this.borderRadius = 22,
    this.strokeWidth = 2.0,
    this.duration = const Duration(seconds: 4),
  });

  @override
  State<NeonCometBorder> createState() => _NeonCometBorderState();
}

class _NeonCometBorderState extends State<NeonCometBorder>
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
        builder: (context, child) {
          return CustomPaint(
            foregroundPainter: _NeonCometPainter(
              angle: _ctrl.value * 2 * pi,
              primary: widget.primaryColor,
              secondary: widget.secondaryColor,
              radius: widget.borderRadius,
              strokeWidth: widget.strokeWidth,
            ),
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _NeonCometPainter extends CustomPainter {
  final double angle;
  final Color primary;
  final Color secondary;
  final double radius;
  final double strokeWidth;

  const _NeonCometPainter({
    required this.angle,
    required this.primary,
    required this.secondary,
    required this.radius,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final RRect rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth / 2),
      Radius.circular(radius),
    );
    // Dual opposing energy comets (primary head + subtle opposite accent tail)
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = SweepGradient(
        transform: GradientRotation(angle),
        colors: [
          primary.withAlpha(22),
          secondary.withAlpha(140),
          Colors.white.withAlpha(155),
          primary.withAlpha(22),
          primary.withAlpha(34),
          primary,
          secondary,
          Colors.white.withAlpha(235),
          primary.withAlpha(22),
        ],
        stops: const [0.0, 0.22, 0.28, 0.36, 0.62, 0.78, 0.89, 0.96, 1.0],
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _NeonCometPainter old) =>
      old.angle != angle ||
      old.primary != primary ||
      old.secondary != secondary;
}

/// 20. Smooth 3D Y-Axis Flip Card.
class FlipRevealCard extends StatefulWidget {
  final Widget front;
  final Widget back;
  final bool? isFlipped;
  final VoidCallback? onFlip;
  final Duration duration;

  const FlipRevealCard({
    super.key,
    required this.front,
    required this.back,
    this.isFlipped,
    this.onFlip,
    this.duration = const Duration(milliseconds: 480),
  });

  @override
  State<FlipRevealCard> createState() => _FlipRevealCardState();
}

class _FlipRevealCardState extends State<FlipRevealCard> {
  bool _internalFlipped = false;

  bool get _flipped => widget.isFlipped ?? _internalFlipped;

  void _handleTap() {
    HapticFeedback.selectionClick();
    if (widget.onFlip != null) {
      widget.onFlip!();
    }
    if (widget.isFlipped == null) {
      setState(() => _internalFlipped = !_internalFlipped);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: _flipped ? pi : 0.0),
        duration: widget.duration,
        curve: Curves.easeOutBack,
        builder: (context, angle, _) {
          final bool showBack = angle > (pi / 2);
          final Matrix4 transform = Matrix4.identity()
            ..setEntry(3, 2, 0.0014)
            ..rotateY(angle);
          return Transform(
            alignment: Alignment.center,
            transform: transform,
            child: showBack
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(pi),
                    child: widget.back,
                  )
                : widget.front,
          );
        },
      ),
    );
  }
}

/// 21. 3D Liquid Crystal Progress Orb (Dual Waves + Rising Micro-Bubbles + Glass Crescent).
class LiquidWaveProgress extends StatefulWidget {
  final double progress;
  final Color color;
  final double size;
  final Widget? child;

  const LiquidWaveProgress({
    super.key,
    required this.progress,
    required this.color,
    this.size = 110,
    this.child,
  });

  @override
  State<LiquidWaveProgress> createState() => _LiquidWaveProgressState();
}

class _LiquidWaveProgressState extends State<LiquidWaveProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: ClipOval(
        clipBehavior: Clip.hardEdge,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, child) {
              return CustomPaint(
                painter: _LiquidWavePainter(
                  rawT: _ctrl.value,
                  phase: _ctrl.value * 2 * pi,
                  progress: widget.progress.clamp(0.0, 1.0),
                  color: widget.color,
                ),
                child: Center(child: child),
              );
            },
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _LiquidWavePainter extends CustomPainter {
  final double rawT;
  final double phase;
  final double progress;
  final Color color;

  const _LiquidWavePainter({
    required this.rawT,
    required this.phase,
    required this.progress,
    required this.color,
  });

  void _drawWave(
    Canvas canvas,
    Size size,
    double wavePhase,
    double amplitude,
    Color fillColor,
  ) {
    final double baseHeight = size.height * (1.0 - progress);
    final Path path = Path()..moveTo(0, size.height);
    for (double x = 0; x <= size.width + 4; x += 4) {
      final double clampedX = x > size.width ? size.width : x;
      final double y = baseHeight +
          sin((clampedX / size.width * 2 * pi) + wavePhase) * amplitude;
      path.lineTo(clampedX, y);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = fillColor);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width / 2;

    canvas.drawCircle(center, radius, Paint()..color = color.withAlpha(24));

    if (progress > 0.01) {
      _drawWave(canvas, size, -phase + pi, 4.5, color.withAlpha(110));
      _drawWave(canvas, size, phase, 5.5, color.withAlpha(195));

      // Gentle rising micro-bubbles inside the liquid fill
      if (progress > 0.14) {
        final double liquidTop = size.height * (1.0 - progress) + 6;
        final double liquidSpan = (size.height - liquidTop).clamp(1.0, size.height);
        final Paint bubblePaint = Paint();
        for (int i = 0; i < 4; i++) {
          final double bT = (rawT + i * 0.27) % 1.0;
          final double bx = size.width * (0.24 + (i * 0.17)) +
              sin(phase + i * 1.8) * 3.0;
          final double by = size.height - (bT * liquidSpan);
          final double fade = sin(bT * pi).clamp(0.0, 1.0);
          bubblePaint.color = Colors.white.withAlpha((fade * 125).round());
          canvas.drawCircle(Offset(bx, by), 1.6 + (i % 2) * 0.9, bubblePaint);
        }
      }
    }

    // 3D Glass sphere specular crescent highlight at top-left
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 5),
      -pi * 0.84,
      pi * 0.42,
      false,
      Paint()
        ..color = Colors.white.withAlpha(88)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Crisp glass outer rim
    canvas.drawCircle(
      center,
      radius - 1.5,
      Paint()
        ..color = color.withAlpha(140)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
  }

  @override
  bool shouldRepaint(covariant _LiquidWavePainter old) =>
      old.rawT != rawT || old.progress != progress || old.color != color;
}


/// 22. Apple-Grade Smooth Rolling Digits (Slot-Machine / Odometer Text).
/// Only animates digits that actually change; keeps colons/punctuation rock-steady
/// and enforces tabular figures so adjacent digits never shift horizontally.
class RollingDigitText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final Duration duration;
  final bool rollDown;
  final bool autoDirection;

  const RollingDigitText({
    super.key,
    required this.text,
    this.style,
    this.duration = const Duration(milliseconds: 260),
    this.rollDown = true,
    this.autoDirection = false,
  });

  @override
  State<RollingDigitText> createState() => _RollingDigitTextState();
}

class _RollingDigitTextState extends State<RollingDigitText> {
  late bool _currentRollDown;

  @override
  void initState() {
    super.initState();
    _currentRollDown = widget.rollDown;
  }

  @override
  void didUpdateWidget(covariant RollingDigitText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.autoDirection && oldWidget.text != widget.text) {
      final int? oldVal = _extractNum(oldWidget.text);
      final int? newVal = _extractNum(widget.text);
      if (oldVal != null && newVal != null && oldVal != newVal) {
        _currentRollDown = newVal < oldVal;
      }
    } else if (!widget.autoDirection) {
      _currentRollDown = widget.rollDown;
    }
  }

  int? _extractNum(String s) {
    final String digits = s.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    return int.tryParse(digits);
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle baseStyle = (widget.style ?? const TextStyle()).copyWith(
      fontFeatures: const [ui.FontFeature.tabularFigures()],
    );
    final String value = widget.text;
    final int len = value.length;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: List<Widget>.generate(len, (int i) {
        final String ch = value[i];
        final bool isDigit = ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;
        if (!isDigit) {
          return Text(ch, style: baseStyle);
        }
        final int rightPos = len - 1 - i;
        return _RollingDigitSlot(
          key: ValueKey<int>(rightPos),
          digit: ch,
          style: baseStyle,
          duration: widget.duration,
          rollDown: _currentRollDown,
        );
      }),
    );
  }
}

class _RollingDigitSlot extends StatelessWidget {
  final String digit;
  final TextStyle style;
  final Duration duration;
  final bool rollDown;

  const _RollingDigitSlot({
    super.key,
    required this.digit,
    required this.style,
    required this.duration,
    required this.rollDown,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
          return Stack(
            alignment: Alignment.center,
            children: <Widget>[
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          );
        },
        transitionBuilder: (Widget child, Animation<double> animation) {
          final bool isIncoming = child.key == ValueKey<String>(digit);
          final double dir = rollDown ? 1.0 : -1.0;
          final Offset beginOffset = isIncoming
              ? Offset(0, -0.68 * dir)
              : Offset(0, 0.68 * dir);
          return SlideTransition(
            position: Tween<Offset>(
              begin: beginOffset,
              end: Offset.zero,
            ).animate(animation),
            child: FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: const Interval(0.15, 1.0, curve: Curves.easeOut),
              ),
              child: child,
            ),
          );
        },
        child: Text(
          digit,
          key: ValueKey<String>(digit),
          style: style,
        ),
      ),
    );
  }
}

/// 23. Apple-Grade Vector Checkmark Draw Badge.
/// Smoothly blooms the circular fill and draws the checkmark path stroke
/// when toggled; supports an optional In-Progress half-ring state for Syllabus.
class AnimatedCheckBadge extends StatefulWidget {
  final bool isChecked;
  final bool isInProgress;
  final Color checkedColor;
  final Color uncheckedColor;
  final Color? inProgressColor;
  final double size;
  final VoidCallback? onTap;

  const AnimatedCheckBadge({
    super.key,
    required this.isChecked,
    this.isInProgress = false,
    this.checkedColor = const Color(0xFF10B981),
    required this.uncheckedColor,
    this.inProgressColor,
    this.size = 24.0,
    this.onTap,
  });

  @override
  State<AnimatedCheckBadge> createState() => _AnimatedCheckBadgeState();
}

class _AnimatedCheckBadgeState extends State<AnimatedCheckBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _popScale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      value: widget.isChecked ? 1.0 : 0.0,
    );
    _popScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.86)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 22,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.86, end: 1.14)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.14, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 36,
      ),
    ]).animate(_ctrl);
  }

  @override
  void didUpdateWidget(covariant AnimatedCheckBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isChecked != widget.isChecked) {
      if (widget.isChecked) {
        _ctrl.forward(from: 0.0);
      } else {
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget badge = RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final double scale = _ctrl.status == AnimationStatus.forward
              ? _popScale.value
              : 1.0;
          return Transform.scale(
            scale: scale,
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: CustomPaint(
                painter: _AnimatedCheckPainter(
                  progress: _ctrl.value,
                  isInProgress: widget.isInProgress && !widget.isChecked,
                  checkedColor: widget.checkedColor,
                  uncheckedColor: widget.uncheckedColor,
                  inProgressColor: widget.inProgressColor ?? widget.uncheckedColor,
                ),
              ),
            ),
          );
        },
      ),
    );

    if (widget.onTap == null) return badge;
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(99),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: badge,
      ),
    );
  }
}

class _AnimatedCheckPainter extends CustomPainter {
  final double progress;
  final bool isInProgress;
  final Color checkedColor;
  final Color uncheckedColor;
  final Color inProgressColor;

  const _AnimatedCheckPainter({
    required this.progress,
    required this.isInProgress,
    required this.checkedColor,
    required this.uncheckedColor,
    required this.inProgressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (size.width / 2) - 1.5;
    final double fillT = Curves.easeOutCubic.transform(
      (progress / 0.58).clamp(0.0, 1.0),
    );
    final double checkT = Curves.easeOutCubic.transform(
      ((progress - 0.28) / 0.72).clamp(0.0, 1.0),
    );

    // Outer ring (interpolates seamlessly to checkedColor)
    final Color ringColor = isInProgress
        ? inProgressColor
        : (Color.lerp(uncheckedColor, checkedColor, fillT) ?? checkedColor);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Optional In-Progress semi-filled arc for 3-state Syllabus topics
    if (isInProgress && progress < 0.05) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - 3.0),
        -pi / 2,
        pi,
        true,
        Paint()..color = inProgressColor.withAlpha(215),
      );
    }

    // Blooming solid circle fill
    if (fillT > 0.005) {
      canvas.drawCircle(
        center,
        radius * fillT,
        Paint()..color = checkedColor.withAlpha((fillT * 255).round()),
      );
    }

    // Progressive vector checkmark stroke draw
    if (checkT > 0.005) {
      final Path checkPath = Path()
        ..moveTo(size.width * 0.27, size.height * 0.52)
        ..lineTo(size.width * 0.44, size.height * 0.69)
        ..lineTo(size.width * 0.75, size.height * 0.34);

      final Paint strokePaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size.width * 0.115).clamp(1.9, 3.0)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      for (final ui.PathMetric metric in checkPath.computeMetrics()) {
        final Path extract = metric.extractPath(0.0, metric.length * checkT);
        canvas.drawPath(extract, strokePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AnimatedCheckPainter old) =>
      old.progress != progress ||
      old.isInProgress != isInProgress ||
      old.checkedColor != checkedColor ||
      old.uncheckedColor != uncheckedColor;
}

/// 24. Smooth Left-to-Right Strike-Through Sweep Text for Tasks & Topics.
/// Measures exact line metrics so wrapped multi-line titles sweep cleanly line by line.
class AnimatedStrikeText extends StatefulWidget {
  final String text;
  final bool isCompleted;
  final TextStyle? style;
  final Color? completedColor;
  final Color? strikeColor;
  final int? maxLines;
  final TextOverflow? overflow;
  final Duration duration;

  const AnimatedStrikeText({
    super.key,
    required this.text,
    required this.isCompleted,
    this.style,
    this.completedColor,
    this.strikeColor,
    this.maxLines,
    this.overflow,
    this.duration = const Duration(milliseconds: 300),
  });

  @override
  State<AnimatedStrikeText> createState() => _AnimatedStrikeTextState();
}

class _AnimatedStrikeTextState extends State<AnimatedStrikeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _curve;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.isCompleted ? 1.0 : 0.0,
    );
    _curve = CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedStrikeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isCompleted != widget.isCompleted) {
      if (widget.isCompleted) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle defaultStyle = DefaultTextStyle.of(context).style;
    final TextStyle merged = defaultStyle.merge(widget.style).copyWith(
      decoration: TextDecoration.none,
    );
    final Color activeColor = merged.color ?? defaultStyle.color ?? Colors.black;
    final Color mutedColor =
        widget.completedColor ?? activeColor.withAlpha(145);
    final Color lineColor = widget.strikeColor ?? mutedColor;
    final TextDirection textDir = Directionality.of(context);
    final TextScaler scaler = MediaQuery.textScalerOf(context);

    return AnimatedBuilder(
      animation: _curve,
      builder: (context, _) {
        final double t = _curve.value;
        final TextStyle animatedStyle = merged.copyWith(
          color: Color.lerp(activeColor, mutedColor, t),
        );
        return CustomPaint(
          foregroundPainter: _StrikeSweepPainter(
            text: widget.text,
            style: animatedStyle,
            progress: t,
            lineColor: lineColor,
            textDirection: textDir,
            textScaler: scaler,
            maxLines: widget.maxLines,
          ),
          child: Text(
            widget.text,
            style: animatedStyle,
            maxLines: widget.maxLines,
            overflow: widget.overflow,
          ),
        );
      },
    );
  }
}

class _StrikeSweepPainter extends CustomPainter {
  final String text;
  final TextStyle style;
  final double progress;
  final Color lineColor;
  final TextDirection textDirection;
  final TextScaler textScaler;
  final int? maxLines;

  const _StrikeSweepPainter({
    required this.text,
    required this.style,
    required this.progress,
    required this.lineColor,
    required this.textDirection,
    required this.textScaler,
    this.maxLines,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.005 || text.isEmpty || size.width <= 0) return;

    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: maxLines,
    )..layout(maxWidth: size.width);

    final List<ui.LineMetrics> lines = tp.computeLineMetrics();
    if (lines.isEmpty) return;

    double totalWidth = 0.0;
    for (final ui.LineMetrics lm in lines) {
      totalWidth += lm.width;
    }
    if (totalWidth <= 0) return;

    double remainingDraw = totalWidth * progress;
    final double fontSize = style.fontSize ?? 14.0;
    final Paint paint = Paint()
      ..color = lineColor.withAlpha((progress.clamp(0.25, 1.0) * 235).round())
      ..strokeWidth = (fontSize * 0.11).clamp(1.3, 2.2)
      ..strokeCap = StrokeCap.round;

    for (final ui.LineMetrics lm in lines) {
      if (remainingDraw <= 0) break;
      final double drawLen = min(lm.width, remainingDraw);
      final double y = lm.baseline - (lm.ascent * 0.34);
      canvas.drawLine(
        Offset(lm.left, y),
        Offset(lm.left + drawLen, y),
        paint,
      );
      remainingDraw -= lm.width;
    }
  }

  @override
  bool shouldRepaint(covariant _StrikeSweepPainter old) =>
      old.progress != progress ||
      old.text != text ||
      old.lineColor != lineColor ||
      old.style != style;
}
