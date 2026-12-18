import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/word_sections.dart';
import 'theme.dart';

/// A picture that keeps moving the way its thing moves: animals hop, birds
/// fly, fish swim, vehicles drive, fruits bounce. It sits on a bright round
/// stage with twinkling dots. Everything is drawn in the app (the pictures
/// are the bundled emoji font), so it works offline.
///
/// When the phone asks for reduced motion, the picture stands still.
class AnimatedPicture extends StatefulWidget {
  const AnimatedPicture({
    super.key,
    required this.picture,
    required this.motion,
    required this.color,
    this.size = 150,
    this.fallbackText = '',
  });

  /// An emoji, or empty to show [fallbackText] in a bubble instead.
  final String picture;
  final PictureMotion motion;
  final Color color;
  final double size;

  /// Shown in a coloured bubble when there is no picture (the word's first
  /// letter, for example).
  final String fallbackText;

  /// How long one loop of each motion takes.
  static Duration periodOf(PictureMotion m) => Duration(
    milliseconds: switch (m) {
      PictureMotion.hop => 1100,
      PictureMotion.fly => 2600,
      PictureMotion.swim => 3200,
      PictureMotion.crawl => 4200,
      PictureMotion.drive => 3000,
      PictureMotion.bounce => 1000,
      PictureMotion.sway => 2400,
      PictureMotion.float => 3000,
      PictureMotion.pulse => 1600,
    },
  );

  @override
  State<AnimatedPicture> createState() => _AnimatedPictureState();
}

class _AnimatedPictureState extends State<AnimatedPicture>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: AnimatedPicture.periodOf(widget.motion),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AnimatedPicture old) {
    super.didUpdateWidget(old);
    if (old.motion != widget.motion) {
      _c.duration = AnimatedPicture.periodOf(widget.motion);
    }
    _sync();
  }

  void _sync() {
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _c
        ..stop()
        ..value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final face = widget.picture.isNotEmpty
        ? Text(
            widget.picture,
            style: TextStyle(
              fontSize: size * 0.56,
              fontFamily: fontEmoji,
              height: 1.15,
            ),
          )
        : _Bubble(
            text: widget.fallbackText,
            color: widget.color,
            size: size * 0.6,
          );
    return SizedBox(
      key: const Key('animated-picture'),
      width: size * 1.5,
      height: size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = _c.value;
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _StagePainter(color: widget.color, t: t),
                ),
              ),
              _move(widget.motion, t, size, child!),
            ],
          );
        },
        child: face,
      ),
    );
  }
}

/// Places [child] for moment [t] (0 to 1, looping) of [m].
Widget _move(PictureMotion m, double t, double size, Widget child) {
  final a = t * 2 * pi;
  double dx = 0, dy = 0, turn = 0, sx = 1, sy = 1;
  var flip = false;
  switch (m) {
    case PictureMotion.hop:
      final up = sin(t * pi); // one hop a loop
      dy = -up * size * 0.16;
      dx = sin(a) * size * 0.05;
      // Squash a little when landing, stretch in the air.
      sy = 1 + 0.08 * (up - 0.4);
      sx = 1 - 0.05 * (up - 0.4);
    case PictureMotion.fly:
      dx = sin(a) * size * 0.28;
      dy = sin(a * 2) * size * 0.08 - size * 0.04;
      turn = cos(a) * 0.12;
      sy = 1 + 0.06 * sin(a * 6); // flap
      flip = cos(a) > 0; // the emoji face left; turn round to go right
    case PictureMotion.swim:
      dx = sin(a) * size * 0.3;
      dy = sin(a * 3) * size * 0.04;
      turn = sin(a * 3) * 0.08;
      flip = cos(a) > 0;
    case PictureMotion.crawl:
      dx = sin(a) * size * 0.26;
      dy = (sin(a * 8).abs()) * -size * 0.015;
      turn = sin(a * 8) * 0.04;
      flip = cos(a) > 0;
    case PictureMotion.drive:
      dx = sin(a) * size * 0.3;
      dy = -(sin(a * 10).abs()) * size * 0.02; // bumps on the road
      turn = sin(a * 10) * 0.02;
      flip = cos(a) > 0;
    case PictureMotion.bounce:
      final up = sin(t * pi);
      dy = -up * size * 0.12;
      turn = sin(a) * 0.15;
      sy = 1 + 0.1 * (up - 0.3);
      sx = 1 - 0.06 * (up - 0.3);
    case PictureMotion.sway:
      turn = sin(a) * 0.14;
      dy = -sin(a * 2).abs() * size * 0.02;
    case PictureMotion.float:
      dy = sin(a) * size * 0.07;
      dx = sin(a * 0.5 + 1) * size * 0.06;
      turn = sin(a) * 0.05;
    case PictureMotion.pulse:
      final s = 1 + 0.08 * sin(a);
      sx = s;
      sy = s;
      turn = sin(a) * 0.06;
  }
  return Transform.translate(
    offset: Offset(dx, dy),
    child: Transform.rotate(
      angle: turn,
      child: Transform.scale(
        scaleX: (flip ? -1 : 1) * sx,
        scaleY: sy,
        alignment: Alignment.bottomCenter,
        child: child,
      ),
    ),
  );
}

/// The first letter of a word in a coloured bubble, for words with no picture.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.color, required this.size});

  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        center: const Alignment(-0.3, -0.4),
        colors: [Color.lerp(color, Colors.white, 0.45)!, color],
      ),
      border: Border.all(color: Colors.white, width: 4),
    ),
    child: Padding(
      padding: EdgeInsets.all(size * 0.12),
      child: FittedBox(
        child: Text(text, style: glyphStyle(size, color: Colors.white)),
      ),
    ),
  );
}

/// A soft round glow in the section's colour, a shadow on the ground, and
/// little dots that twinkle in turn.
class _StagePainter extends CustomPainter {
  _StagePainter({required this.color, required this.t});

  final Color color;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.5);
    final r = size.height * 0.48;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(color, Colors.white, 0.75)!,
            Color.lerp(color, Colors.white, 0.35)!.withValues(alpha: 0.6),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.7, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(c.dx, size.height * 0.9),
        width: size.height * 0.55,
        height: size.height * 0.08,
      ),
      Paint()..color = Palette.ink.withValues(alpha: 0.12),
    );
    for (var i = 0; i < 6; i++) {
      final angle = i * pi / 3 + 0.4;
      final glow = (sin((t + i / 6) * 2 * pi) + 1) / 2;
      final p = c + Offset(cos(angle) * r * 1.05, sin(angle) * r * 0.9);
      canvas.drawCircle(
        p,
        3 + 4 * glow,
        Paint()
          ..color = Palette.petals[i % Palette.petals.length].withValues(
            alpha: 0.35 + 0.6 * glow,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_StagePainter old) => old.t != t || old.color != color;
}
