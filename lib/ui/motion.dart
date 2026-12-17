import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Short, one-shot animations that make the games feel alive. Every one of
/// them finishes by itself (nothing loops), and all of them switch off when
/// the phone asks for reduced motion.

bool _still(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// A question for the child, big enough to read from arm's length.
class QuestionText extends StatelessWidget {
  const QuestionText(this.text, {super.key});

  final String text;

  static const double size = 26;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontFamily: fontLatin,
        fontFamilyFallback: fontFallback,
        fontWeight: FontWeight.w800,
        fontSize: size,
        height: 1.2,
        color: Palette.ink,
      ),
    ),
  );
}

/// Grows and fades a child in, with a little overshoot. Give it a new key to
/// play again (for example the question number).
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child, this.delay = 0});

  final Widget child;

  /// Milliseconds to wait before growing, so a row of choices pops in turn.
  final int delay;

  @override
  Widget build(BuildContext context) {
    if (_still(context)) return child;
    const grow = 420;
    final total = grow + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      builder: (context, t, child) {
        final local = ((t * total - delay) / grow).clamp(0.0, 1.0);
        final scale = 0.6 + 0.4 * Curves.easeOutBack.transform(local);
        return Opacity(
          opacity: Curves.easeOut.transform(local),
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: child,
    );
  }
}

/// Shakes its child side to side once when [shake] becomes true, and gives
/// it a happy bounce when [bounce] becomes true.
class Wiggle extends StatelessWidget {
  const Wiggle({
    super.key,
    required this.child,
    this.shake = false,
    this.bounce = false,
  });

  final Widget child;
  final bool shake;
  final bool bounce;

  @override
  Widget build(BuildContext context) {
    if (_still(context) || (!shake && !bounce)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey('${shake}_$bounce'),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: shake ? 420 : 520),
      builder: (context, t, child) {
        if (shake) {
          final dx = sin(t * pi * 6) * 10 * (1 - t);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        }
        final s = 1 + 0.18 * sin(t * pi) * (1 - t * 0.3);
        return Transform.scale(scale: s, child: child);
      },
      child: child,
    );
  }
}

/// Coloured petals that burst out from the middle once, for a right answer.
/// Plays each time [play] changes to a new non-null value.
class PetalBurst extends StatefulWidget {
  const PetalBurst({super.key, required this.play, this.size = 220});

  final Object? play;
  final double size;

  @override
  State<PetalBurst> createState() => _PetalBurstState();
}

class _PetalBurstState extends State<PetalBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didUpdateWidget(PetalBurst old) {
    super.didUpdateWidget(old);
    if (widget.play != null && widget.play != old.play && !_still(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) => _c.isAnimating
          ? CustomPaint(
              size: Size.square(widget.size),
              painter: _BurstPainter(_c.value),
            )
          : SizedBox.square(dimension: widget.size),
    ),
  );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final reach = size.shortestSide / 2;
    final ease = Curves.easeOutCubic.transform(t);
    final fade = (1 - t).clamp(0.0, 1.0);
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * pi / n + (i.isEven ? 0.12 : -0.08);
      final d = reach * (0.25 + 0.75 * ease) * (i.isEven ? 1 : 0.8);
      final p = centre + Offset(cos(a), sin(a)) * d + Offset(0, 30 * t * t);
      final paint = Paint()
        ..color = Palette.petals[i % Palette.petals.length].withValues(
          alpha: fade,
        );
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(a + t * 3);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 16, height: 9),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}

/// Swipe left for the next item and right for the one before, like turning
/// pages. Taps still reach the child.
class SwipeNav extends StatelessWidget {
  const SwipeNav({
    super.key,
    required this.child,
    this.onNext,
    this.onPrevious,
  });

  final Widget child;
  final VoidCallback? onNext;
  final VoidCallback? onPrevious;

  /// How fast a finger must move (pixels a second) to count as a swipe.
  static const double minSpeed = 250;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onHorizontalDragEnd: (d) {
      final v = d.primaryVelocity ?? 0;
      if (v <= -minSpeed) {
        onNext?.call();
      } else if (v >= minSpeed) {
        onPrevious?.call();
      }
    },
    child: child,
  );
}
