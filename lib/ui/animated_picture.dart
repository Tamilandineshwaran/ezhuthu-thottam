import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/word_sections.dart';
import 'picture_view.dart';
import 'theme.dart';

/// A picture that keeps moving the way its real thing moves: animals walk
/// and turn round, rabbits hop, birds flap and glide, fish swim, snakes
/// slither, cars speed up and brake, fruit swings on its stalk. It sits on a
/// bright round stage with a shadow that follows it. The pictures are bundled
/// 3D pictures (or the bundled emoji font), so it works offline.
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
    this.word = '',
  });

  /// The Tamil word. When the app has its real photo, the photo is shown
  /// with a slow camera move instead of the moving emoji.
  final String word;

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
      PictureMotion.walk => 7000,
      PictureMotion.hop => 5200,
      PictureMotion.fly => 5200,
      PictureMotion.swim => 6400,
      PictureMotion.crawl => 9000,
      PictureMotion.slither => 4200,
      PictureMotion.drive => 6000,
      PictureMotion.hang => 2800,
      PictureMotion.bounce => 2600,
      PictureMotion.sway => 3600,
      PictureMotion.float => 5000,
      PictureMotion.pulse => 2800,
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
      if (_c.isAnimating) _c.repeat();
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

  /// A real photo with a slow, steady camera move that suits the word: it
  /// follows animals that walk or swim, drifts up with birds, bobs with
  /// hoppers and swings gently with hanging fruit. The photo always fills
  /// its frame, and the move loops without a jump.
  Widget _movingPhoto(BuildContext context, String photo) {
    final size = widget.size;
    final still = MediaQuery.disableAnimationsOf(context);
    final image = Image.asset(
      photo,
      fit: BoxFit.cover,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );
    // The camera moves inside the frame, so the photo needs no room beside it.
    return SizedBox(
      key: const Key('animated-picture'),
      width: size,
      height: size,
      child: Center(
        child: PhotoFrame(
          size: size,
          child: AnimatedBuilder(
            animation: _c,
            child: image,
            builder: (context, child) {
              final m = still
                  ? const PhotoMove()
                  : photoMoveFor(widget.motion, _c.value);
              return Transform.rotate(
                angle: m.angle,
                child: Transform.translate(
                  offset: Offset(m.dx * size, m.dy * size),
                  child: Transform.scale(scale: m.scale, child: child),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photo = photoAsset(widget.word);
    if (photo != null) return _movingPhoto(context, photo);
    final size = widget.size;
    final hasPicture = widget.picture.isNotEmpty;
    final motion = widget.motion;
    final facing = hasPicture ? pictureFacing(widget.picture) : Facing.front;
    final still = MediaQuery.disableAnimationsOf(context);
    Widget face = hasPicture
        ? PictureView(widget.picture, size: size * 0.62)
        : _Bubble(
            text: widget.fallbackText,
            color: widget.color,
            size: size * 0.6,
          );
    if (motion == PictureMotion.hang) {
      // A short stalk to hang from, so the swing has somewhere to swing from.
      face = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size * 0.025,
            height: size * 0.14,
            decoration: BoxDecoration(
              color: const Color(0xFF6B8E23),
              borderRadius: BorderRadius.circular(size),
            ),
          ),
          // The picture has a little empty space above the fruit; tuck it
          // under the stalk.
          Transform.translate(offset: Offset(0, -size * 0.07), child: face),
        ],
      );
    }
    return SizedBox(
      key: const Key('animated-picture'),
      width: size * 1.5,
      height: size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final pose = still ? const Pose() : poseFor(motion, _c.value, facing);
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _StagePainter(
                    color: widget.color,
                    t: _c.value,
                    pose: pose,
                    bubbles: motion == PictureMotion.swim && !still,
                  ),
                ),
              ),
              _place(pose, motion, facing, size, child!),
            ],
          );
        },
        child: face,
      ),
    );
  }
}

/// Where a moving picture is at one moment. Distances are fractions of the
/// picture's size; [facing] is +1 looking right, -1 looking left, and passes
/// through 0 while it turns round.
@immutable
class Pose {
  const Pose({
    this.dx = 0,
    this.dy = 0,
    this.turn = 0,
    this.sx = 1,
    this.sy = 1,
    this.facing = -1,
    this.lift = 0,
  });

  final double dx, dy, turn, sx, sy, facing;

  /// How far off the ground it is, 0 to 1, for the shadow.
  final double lift;

  @override
  String toString() =>
      'Pose(dx ${dx.toStringAsFixed(3)}, dy ${dy.toStringAsFixed(3)}, '
      'turn ${turn.toStringAsFixed(3)}, facing ${facing.toStringAsFixed(2)})';
}

double _ease(double x) => x * x * (3 - 2 * x);
double _frac(double x) => x - x.floorToDouble();

/// Back and forth across the stage with a rest at each end, where it turns
/// round. Returns its place (-1 to 1), which way it looks, how far along the
/// current walk it is (0 to 1, or -1 while resting) and the rest's progress.
({double x, double facing, double along, double rest}) _travel(
  double t,
  double restShare,
) {
  final half = 0.5;
  final r = restShare * half;
  final leg = t < half ? t : t - half;
  final goingRight = t < half;
  if (leg < r) {
    // Resting at the end it reached, turning round to go back.
    final u = leg / r;
    final from = goingRight ? -1.0 : 1.0;
    return (x: from, facing: -from * -cos(pi * u), along: -1, rest: u);
  }
  final u = (leg - r) / (half - r);
  final x = goingRight ? -1 + 2 * _ease(u) : 1 - 2 * _ease(u);
  return (x: x, facing: goingRight ? 1 : -1, along: u, rest: -1);
}

/// The pose of [m] at moment [t] (0 to 1, looping smoothly).
Pose poseFor(PictureMotion m, double t, Facing look) {
  final a = t * 2 * pi;
  final front = look == Facing.front;
  switch (m) {
    case PictureMotion.walk:
      if (front) {
        // Looks at us: shifts its weight from foot to foot and breathes.
        return Pose(
          dx: sin(a * 2) * 0.03,
          dy: -sin(a * 4).abs() * 0.015,
          turn: sin(a * 2) * 0.05,
          sy: 1 + 0.015 * sin(a * 4),
        );
      }
      final w = _travel(t, 0.25);
      if (w.along < 0) {
        return Pose(
          dx: w.x * 0.26,
          facing: w.facing,
          sy: 1 + 0.015 * sin(w.rest * 2 * pi),
        );
      }
      const steps = 6.0;
      final p = w.along * steps;
      return Pose(
        dx: w.x * 0.26,
        dy: -sin(p * pi).abs() * 0.025,
        turn: sin(p * pi) * 0.025,
        sy: 1 - 0.02 * sin(p * pi).abs(),
        facing: w.facing,
      );
    case PictureMotion.hop:
      if (front) {
        final h = _frac(t * 3);
        final air = h < 0.45 ? sin(h / 0.45 * pi) : 0.0;
        final land = h >= 0.45 && h < 0.6 ? sin((h - 0.45) / 0.15 * pi) : 0.0;
        return Pose(
          dy: -air * 0.2,
          sx: 1 + 0.1 * land - 0.04 * air,
          sy: 1 - 0.12 * land + 0.06 * air,
          lift: air,
        );
      }
      final w = _travel(t, 0.2);
      if (w.along < 0) {
        return Pose(dx: w.x * 0.26, facing: w.facing);
      }
      const hops = 3.0;
      final k = (w.along * hops).floorToDouble().clamp(0, hops - 1);
      final h = w.along * hops - k;
      // Crouch, leap in an arc, land and squash.
      final air = h < 0.15 || h > 0.85 ? 0.0 : sin((h - 0.15) / 0.7 * pi);
      final squash = h < 0.15
          ? sin(h / 0.15 * pi)
          : h > 0.85
          ? sin((h - 0.85) / 0.15 * pi)
          : 0.0;
      final progress = (k + _ease(((h - 0.15) / 0.7).clamp(0, 1))) / hops;
      final x = w.facing > 0 ? -1 + 2 * progress : 1 - 2 * progress;
      final tilt = h < 0.15 || h > 0.85 ? 0.0 : cos((h - 0.15) / 0.7 * pi);
      return Pose(
        dx: x * 0.26,
        dy: -air * 0.2,
        turn: -w.facing * tilt * 0.14,
        sx: 1 + 0.1 * squash - 0.03 * air,
        sy: 1 - 0.13 * squash + 0.07 * air,
        facing: w.facing,
        lift: air,
      );
    case PictureMotion.fly:
      // Glides across and back on a wavy path, flapping in bursts.
      final vx = cos(a);
      final facing = (vx * 4).clamp(-1.0, 1.0);
      final flapping = sin(a * 2) > -0.2;
      final beat = flapping ? sin(a * 18) : 0.0;
      final climb = cos(a * 2);
      return Pose(
        dx: sin(a) * 0.3,
        dy: -0.1 + sin(a * 2) * 0.08 - beat * 0.02,
        turn: -climb * 0.1 * facing.sign + (front ? sin(a) * 0.06 : 0),
        sy: 1 + 0.07 * beat,
        sx: 1 - 0.02 * beat,
        facing: front ? -1 : facing,
        lift: 0.8 + 0.1 * sin(a * 2),
      );
    case PictureMotion.swim:
      final vx = cos(a);
      final facing = (vx * 3).clamp(-1.0, 1.0);
      final wag = sin(a * 7);
      return Pose(
        dx: sin(a) * 0.3,
        dy: sin(a * 2) * 0.05,
        turn: wag * 0.05 - sin(a * 2) * 0.04 * facing.sign,
        sx: 1 + 0.03 * wag,
        sy: 1 - 0.02 * wag,
        facing: front ? -1 : facing,
        lift: 0.5,
      );
    case PictureMotion.crawl:
      // Creeps along in little spurts, resting between them.
      final w = _travel(t, 0.15);
      if (w.along < 0) {
        return Pose(dx: w.x * 0.22, facing: front ? -1 : w.facing);
      }
      const spurts = 5.0;
      final k = (w.along * spurts).floorToDouble().clamp(0, spurts - 1);
      final h = w.along * spurts - k;
      final moving = h < 0.6;
      final progress = (k + _ease((h / 0.6).clamp(0, 1))) / spurts;
      final x = w.facing > 0 ? -1 + 2 * progress : 1 - 2 * progress;
      final legs = moving ? sin(h * 60) : 0.0;
      return Pose(
        dx: x * 0.22,
        dy: -legs.abs() * 0.008,
        turn: legs * 0.015,
        sx: moving ? 1 + 0.04 * sin(h / 0.6 * pi) : 1,
        facing: front ? -1 : w.facing,
      );
    case PictureMotion.slither:
      return Pose(
        dx: sin(a) * 0.1,
        sx: 1 + 0.08 * sin(a * 2),
        sy: 1 - 0.05 * sin(a * 2),
        turn: sin(a * 2 + 0.6) * 0.06,
        facing: front ? -1 : (cos(a) * 4).clamp(-1.0, 1.0),
      );
    case PictureMotion.drive:
      if (front) {
        // Comes towards us and backs away, rumbling.
        final near = _ease((sin(a) + 1) / 2);
        final s = 0.86 + 0.18 * near;
        return Pose(sx: s, sy: s, dy: sin(t * 160) * 0.004);
      }
      final w = _travel(t, 0.25);
      if (w.along < 0) {
        // Stopped with the engine running.
        return Pose(dx: w.x * 0.28, dy: sin(t * 300) * 0.003, facing: w.facing);
      }
      return Pose(
        dx: w.x * 0.28,
        dy: -sin(w.along * 9 * pi).abs() * 0.01,
        // Leans back as it speeds up, dips its nose as it brakes.
        turn: -w.facing * sin(w.along * 2 * pi) * 0.035,
        facing: w.facing,
      );
    case PictureMotion.hang:
      return Pose(
        turn: sin(a) * 0.16,
        dy: -0.08 - cos(a * 2) * 0.006,
        lift: 0.4,
      );
    case PictureMotion.bounce:
      // Rests, crouches and jumps up, then falls and bounces lower each time
      // until it rests again.
      if (t < 0.12) return const Pose();
      if (t < 0.3) {
        final u = (t - 0.12) / 0.18;
        final crouch = u < 0.3 ? sin(u / 0.3 * pi) : 0.0;
        final up = u < 0.3 ? 0.0 : 1 - pow(1 - (u - 0.3) / 0.7, 2).toDouble();
        return Pose(
          dy: -up * 0.22,
          sx: 1 + 0.1 * crouch - 0.03 * up,
          sy: 1 - 0.14 * crouch + 0.05 * up,
          lift: up,
        );
      }
      final u = (t - 0.3) / 0.7;
      final energy = exp(-3.2 * u);
      final height = energy * cos(u * 3.5 * pi).abs();
      final contact = energy * max(0.0, 1 - height / (0.12 * energy + 1e-6));
      return Pose(
        dy: -height * 0.22,
        sx: 1 + 0.14 * contact,
        sy: 1 - 0.18 * contact,
        lift: height,
      );
    case PictureMotion.sway:
      // Bends in a gusty breeze.
      return Pose(turn: sin(a) * 0.09 + sin(a * 3 + 1) * 0.035);
    case PictureMotion.float:
      return Pose(
        dx: sin(a * 2 + 1) * 0.04,
        dy: -0.04 + sin(a) * 0.06,
        turn: sin(a + 0.5) * 0.05,
        lift: 0.5,
      );
    case PictureMotion.pulse:
      final s = 1 + 0.04 * sin(a);
      return Pose(sx: s, sy: s, turn: sin(a) * 0.03, dy: -sin(a) * 0.01);
  }
}

/// Places [child] for [pose].
Widget _place(
  Pose pose,
  PictureMotion m,
  Facing look,
  double size,
  Widget child,
) {
  // Pictures look left unless marked otherwise; turn them to look the way
  // they are going. A turn passes through thin, like turning round.
  final mirror = switch (look) {
    Facing.left => -pose.facing,
    Facing.right => pose.facing,
    Facing.front => 1.0,
  };
  final pivot = switch (m) {
    PictureMotion.hang => Alignment.topCenter,
    PictureMotion.sway => Alignment.bottomCenter,
    PictureMotion.fly ||
    PictureMotion.swim ||
    PictureMotion.float => Alignment.center,
    _ => Alignment.bottomCenter,
  };
  return Transform.translate(
    offset: Offset(pose.dx * size, pose.dy * size),
    child: Transform.rotate(
      angle: pose.turn,
      alignment: pivot,
      child: Transform.scale(
        scaleX: mirror * pose.sx,
        scaleY: pose.sy,
        alignment: pivot,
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

/// A soft round glow in the section's colour, a shadow on the ground that
/// follows the picture, little dots that twinkle in turn and, for swimmers,
/// rising bubbles.
class _StagePainter extends CustomPainter {
  _StagePainter({
    required this.color,
    required this.t,
    required this.pose,
    required this.bubbles,
  });

  final Color color;
  final double t;
  final Pose pose;
  final bool bubbles;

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
    final lift = pose.lift.clamp(0.0, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(c.dx + pose.dx * size.height, size.height * 0.8),
        width: size.height * 0.5 * (1 - 0.45 * lift),
        height: size.height * 0.07 * (1 - 0.45 * lift),
      ),
      Paint()..color = Palette.ink.withValues(alpha: 0.14 * (1 - 0.6 * lift)),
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
    if (bubbles) {
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.9);
      for (var i = 0; i < 5; i++) {
        final u = _frac(t * 3 + i / 5);
        final x = c.dx + (i - 2) * size.height * 0.12 + sin(u * 6) * 4;
        final y = size.height * (0.85 - 0.75 * u);
        canvas.drawCircle(Offset(x, y), 2 + 4 * u, ring);
      }
    }
  }

  @override
  bool shouldRepaint(_StagePainter old) =>
      old.t != t || old.color != color || old.bubbles != bubbles;
}

/// Where the camera is on a photo at one moment: how far it has zoomed in,
/// how far it has moved (as a share of the photo's width) and how far it
/// has turned.
class PhotoMove {
  const PhotoMove({
    this.scale = photoBaseZoom,
    this.dx = 0,
    this.dy = 0,
    this.angle = 0,
  });

  final double scale;
  final double dx;
  final double dy;
  final double angle;
}

/// The photo is always zoomed in at least this much, so moving the camera
/// never shows the photo's edge.
const double photoBaseZoom = 1.2;

/// The camera move for a photo of a word that moves like [m], at [t] through
/// the loop (0 to 1). Every move is made of whole sine waves, so the end of
/// the loop meets its start.
PhotoMove photoMoveFor(PictureMotion m, double t) {
  final a = 2 * pi * t;
  final breathe = 0.03 * sin(a);
  switch (m) {
    case PictureMotion.walk:
    case PictureMotion.drive:
    case PictureMotion.swim:
    case PictureMotion.crawl:
    case PictureMotion.slither:
      // Follow it along, side to side, with a slight lift in the middle.
      return PhotoMove(
        scale: photoBaseZoom + 0.02 + breathe * 0.5,
        dx: 0.06 * sin(a),
        dy: 0.012 * sin(2 * a),
      );
    case PictureMotion.fly:
    case PictureMotion.float:
      // Drift up and across, as if looking up at it.
      return PhotoMove(
        scale: photoBaseZoom + 0.03 + breathe,
        dx: 0.05 * sin(a),
        dy: -0.04 * cos(a),
      );
    case PictureMotion.hop:
    case PictureMotion.bounce:
      // A gentle bob, two little lifts per loop.
      return PhotoMove(
        scale: photoBaseZoom + 0.02 + breathe * 0.5,
        dy: 0.015 - 0.03 * (1 - cos(2 * a)) / 2,
        dx: 0.02 * sin(a),
      );
    case PictureMotion.hang:
    case PictureMotion.sway:
      // Swing a little, like a fruit on its stalk.
      return PhotoMove(
        scale: photoBaseZoom + 0.04,
        angle: 0.03 * sin(a),
        dx: 0.02 * sin(a),
      );
    case PictureMotion.pulse:
      // Slowly come closer and back.
      return PhotoMove(scale: photoBaseZoom + 0.05 + 0.05 * sin(a));
  }
}
