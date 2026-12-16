/// Drawings of the pet corner's friends other than Kutti. Each is an
/// original character drawn in code, and every part moves a little so the
/// friend feels alive: breathing, blinking, and a dance for each mood.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'pet_screen.dart' show KuttiMood, KuttiPainter;
import 'theme.dart';

/// Where a friend's head and mouth are, as shares of the stage's side, so
/// outfits and treats sit in the right place on every friend.
class FriendLayout {
  const FriendLayout({
    required this.head,
    required this.headRadius,
    required this.treat,
  });

  final Offset head;
  final double headRadius;

  /// Where a treat is held while it is eaten.
  final Offset treat;
}

const Map<String, FriendLayout> friendLayouts = {
  'kutti': FriendLayout(
    head: Offset(0.5, 0.4),
    headRadius: 0.2,
    treat: Offset(0.61, 0.51),
  ),
  'chinnu': FriendLayout(
    head: Offset(0.47, 0.42),
    headRadius: 0.16,
    treat: Offset(0.47, 0.6),
  ),
  'pachai': FriendLayout(
    head: Offset(0.5, 0.36),
    headRadius: 0.16,
    treat: Offset(0.6, 0.47),
  ),
  'mayilu': FriendLayout(
    head: Offset(0.5, 0.44),
    headRadius: 0.15,
    treat: Offset(0.59, 0.53),
  ),
};

/// The painter for friend [id].
CustomPainter friendPainter(
  String id, {
  required double idle,
  required double act,
  required KuttiMood mood,
  required bool asleep,
}) => switch (id) {
  'chinnu' => ChinnuPainter(idle: idle, act: act, mood: mood, asleep: asleep),
  'pachai' => PachaiPainter(idle: idle, act: act, mood: mood, asleep: asleep),
  'mayilu' => MayiluPainter(idle: idle, act: act, mood: mood, asleep: asleep),
  _ => KuttiPainter(idle: idle, act: act, mood: mood, asleep: asleep),
};

const double _tau = 2 * math.pi;

/// What every friend shares: the hop, the shadow, eyes and cheeks.
abstract class _FriendPainter extends CustomPainter {
  _FriendPainter({
    required this.idle,
    required this.act,
    required this.mood,
    required this.asleep,
  });

  final double idle;
  final double act;
  final KuttiMood mood;
  final bool asleep;

  double get hop => switch (mood) {
    KuttiMood.happy => -math.sin(act * math.pi * 3).abs() * 0.04,
    KuttiMood.playing => -math.sin(act * math.pi * 6).abs() * 0.025,
    KuttiMood.singing => -math.sin(idle * _tau * 4).abs() * 0.015,
    _ => 0.0,
  };

  double get breathe => 1 + (asleep ? 0.02 : 0.012) * math.sin(idle * _tau * 2);

  /// How open the mouth or beak is.
  double get open => switch (mood) {
    KuttiMood.eating => 0.5 + 0.5 * math.sin(act * math.pi * 10),
    KuttiMood.singing => 0.6 + 0.4 * math.sin(idle * _tau * 6),
    KuttiMood.happy => 0.5,
    _ => 0.0,
  };

  void shadow(Canvas canvas, double s, {double width = 0.5}) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0.5 * s, 0.93 * s),
        width: s * (width - hop),
        height: s * 0.07,
      ),
      Paint()..color = const Color(0x33000000),
    );
  }

  Paint outline(Color c, double s, [double w = 0.012]) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = s * w;

  /// Two eyes at [centre] ± [apart]: closed when asleep, smiling arcs when
  /// happy, eating or singing, and round with a shine otherwise.
  void eyes(Canvas canvas, double s, Offset centre, double apart, double r) {
    final blink = asleep || (idle % 0.5) < 0.03;
    final happyEyes =
        mood == KuttiMood.happy ||
        mood == KuttiMood.eating ||
        mood == KuttiMood.singing;
    for (final side in [-1.0, 1.0]) {
      final e = centre + Offset(side * apart * s, 0);
      if (blink || happyEyes) {
        final arc = Path()
          ..addArc(
            Rect.fromCenter(center: e, width: s * r * 2, height: s * r * 1.6),
            happyEyes && !blink ? math.pi : 0,
            math.pi,
          );
        canvas.drawPath(arc, outline(Palette.ink, s, r * 0.45));
      } else {
        canvas.drawCircle(e, s * r, Paint()..color = Palette.ink);
        canvas.drawCircle(
          e + Offset(s * r * 0.35, -s * r * 0.35),
          s * r * 0.33,
          Paint()..color = Colors.white,
        );
      }
    }
  }

  void cheeks(Canvas canvas, double s, Offset centre, double apart) {
    for (final side in [-1.0, 1.0]) {
      canvas.drawCircle(
        centre + Offset(side * apart * s, 0),
        s * 0.026,
        Paint()..color = const Color(0x99FF8FAB),
      );
    }
  }

  @override
  bool shouldRepaint(_FriendPainter old) =>
      old.idle != idle ||
      old.act != act ||
      old.mood != mood ||
      old.asleep != asleep;
}

/// Chinnu, a round little orange squirrel with a big curly tail that swishes,
/// pointy ears and a cream tummy.
class ChinnuPainter extends _FriendPainter {
  ChinnuPainter({
    required super.idle,
    required super.act,
    required super.mood,
    required super.asleep,
  });

  static const Color fur = Color(0xFFE39A55);
  static const Color furDark = Color(0xFFA8642C);
  static const Color cream = Color(0xFFFFE6C4);
  static const Color stripe = Color(0xFF8A4F22);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final h = hop;
    Offset at(double x, double y) => Offset(x * s, (y + h) * s);
    final fill = Paint()..color = fur;
    final line = outline(furDark, s);
    shadow(canvas, s, width: 0.46);

    // Tail: a big curl behind, swishing side to side, faster when happy.
    final swishSpeed = mood == KuttiMood.happy || mood == KuttiMood.playing
        ? 6.0
        : 1.5;
    final swish = 0.04 * math.sin(idle * _tau * swishSpeed + act * 10);
    final tail = Path()
      ..moveTo(at(0.6, 0.86).dx, at(0.6, 0.86).dy)
      ..cubicTo(
        at(0.95 + swish, 0.85).dx,
        at(0.95 + swish, 0.85).dy,
        at(0.92 + swish, 0.32).dx,
        at(0.92 + swish, 0.32).dy,
        at(0.74 + swish, 0.26).dx,
        at(0.74 + swish, 0.26).dy,
      )
      ..cubicTo(
        at(0.6 + swish, 0.22).dx,
        at(0.6 + swish, 0.22).dy,
        at(0.58 + swish, 0.38).dx,
        at(0.58 + swish, 0.38).dy,
        at(0.68 + swish, 0.4).dx,
        at(0.68 + swish, 0.4).dy,
      );
    canvas.drawPath(tail, outline(furDark, s, 0.2));
    canvas.drawPath(tail, outline(fur, s, 0.17));
    canvas.drawPath(tail, outline(cream.withValues(alpha: 0.7), s, 0.05));

    // Feet.
    for (final x in [0.36, 0.52]) {
      final r = Rect.fromLTWH(x * s, (0.85 + h) * s, s * 0.12, s * 0.07);
      canvas.drawOval(r, fill);
      canvas.drawOval(r, line);
    }

    // Body and tummy.
    final body = Rect.fromCenter(
      center: at(0.47, 0.7),
      width: s * 0.36 * breathe,
      height: s * 0.34 * breathe,
    );
    canvas.drawOval(body, fill);
    canvas.drawOval(body, line);
    canvas.drawOval(
      Rect.fromCenter(
        center: at(0.47, 0.73),
        width: s * 0.22,
        height: s * 0.24,
      ),
      Paint()..color = cream,
    );

    // Paws: held together at the chest, up at the mouth when eating, and
    // waving when happy or singing.
    final pawUp = switch (mood) {
      KuttiMood.eating => 1.0,
      KuttiMood.happy => 0.5 + 0.5 * math.sin(act * math.pi * 6),
      KuttiMood.singing => 0.4 + 0.3 * math.sin(idle * _tau * 4),
      _ => 0.0,
    };
    for (final side in [-1.0, 1.0]) {
      final p = Offset.lerp(
        at(0.47 + side * 0.07, 0.64),
        at(0.47 + side * 0.06, 0.57),
        pawUp,
      )!;
      canvas.drawCircle(p, s * 0.04, fill);
      canvas.drawCircle(p, s * 0.04, line);
    }

    // Ears, with a tuft, twitching now and then.
    final twitch = (idle % 0.25) < 0.02 ? 0.02 : 0.0;
    for (final side in [-1.0, 1.0]) {
      final ear = Path()
        ..moveTo(at(0.47 + side * 0.07, 0.31).dx, at(0.47, 0.31).dy)
        ..lineTo(
          at(0.47 + side * (0.13 + twitch), 0.19).dx,
          at(0.47, 0.19 - twitch).dy,
        )
        ..lineTo(at(0.47 + side * 0.15, 0.34).dx, at(0.47, 0.34).dy)
        ..close();
      canvas.drawPath(ear, fill);
      canvas.drawPath(ear, line);
      canvas.drawCircle(
        at(0.47 + side * 0.125, 0.26),
        s * 0.02,
        Paint()..color = const Color(0xFFF7B6C8),
      );
    }

    // Head with a cream face.
    final head = at(0.47, 0.42);
    canvas.drawCircle(head, s * 0.16, fill);
    canvas.drawCircle(head, s * 0.16, line);
    canvas.drawOval(
      Rect.fromCenter(center: at(0.47, 0.47), width: s * 0.2, height: s * 0.13),
      Paint()..color = cream,
    );
    // Stripe on the forehead.
    canvas.drawLine(at(0.47, 0.29), at(0.47, 0.35), outline(stripe, s, 0.018));

    eyes(canvas, s, at(0.47, 0.4), 0.065, 0.026);
    cheeks(canvas, s, at(0.47, 0.46), 0.1);

    // Nose, mouth and two little teeth when the mouth is open.
    canvas.drawCircle(at(0.47, 0.45), s * 0.015, Paint()..color = Palette.ink);
    final o = open;
    canvas.drawArc(
      Rect.fromCenter(
        center: at(0.47, 0.48),
        width: s * 0.07,
        height: s * (0.025 + 0.035 * o),
      ),
      0,
      math.pi,
      false,
      outline(Palette.ink, s, 0.011),
    );
    if (o > 0.2) {
      canvas.drawRect(
        Rect.fromLTWH(
          at(0.462, 0.49).dx,
          at(0.462, 0.49).dy,
          s * 0.016,
          s * 0.02,
        ),
        Paint()..color = Colors.white,
      );
    }
  }
}

/// Pachai, a round green parrot with a red hooked beak, a yellow face and
/// wings that flap when it is happy.
class PachaiPainter extends _FriendPainter {
  PachaiPainter({
    required super.idle,
    required super.act,
    required super.mood,
    required super.asleep,
  });

  static const Color green = Color(0xFF5CC56B);
  static const Color greenDark = Color(0xFF2F8A43);
  static const Color yellow = Color(0xFFFFE27A);
  static const Color beak = Color(0xFFE8504A);
  static const Color feet = Color(0xFFF2A65A);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final h = hop;
    Offset at(double x, double y) => Offset(x * s, (y + h) * s);
    final fill = Paint()..color = green;
    final line = outline(greenDark, s);
    shadow(canvas, s, width: 0.4);

    // A branch to sit on.
    canvas.drawLine(
      Offset(0.18 * s, 0.86 * s),
      Offset(0.82 * s, 0.86 * s),
      outline(const Color(0xFF8B5A2B), s, 0.035),
    );

    // Tail feathers, hanging down behind and swaying.
    final sway = 0.02 * math.sin(idle * _tau);
    for (final (dx, c) in [
      (-0.03, const Color(0xFF3B7DD8)),
      (0.0, green),
      (0.03, const Color(0xFF3B7DD8)),
    ]) {
      final t = Path()
        ..moveTo(at(0.5 + dx, 0.75).dx, at(0.5, 0.75).dy)
        ..quadraticBezierTo(
          at(0.5 + dx * 2 + sway, 0.88).dx,
          at(0.5, 0.88).dy,
          at(0.5 + dx * 3 + sway * 2, 0.97).dx,
          at(0.5, 0.97).dy,
        );
      canvas.drawPath(t, outline(greenDark, s, 0.06));
      canvas.drawPath(t, outline(c, s, 0.042));
    }

    // Body.
    final body = Rect.fromCenter(
      center: at(0.5, 0.64),
      width: s * 0.32 * breathe,
      height: s * 0.36 * breathe,
    );
    canvas.drawOval(body, fill);
    canvas.drawOval(body, line);
    canvas.drawOval(
      Rect.fromCenter(center: at(0.5, 0.68), width: s * 0.18, height: s * 0.22),
      Paint()..color = const Color(0xFF9BE3A5),
    );

    // Feet on the branch.
    for (final x in [0.45, 0.55]) {
      canvas.drawLine(
        Offset(x * s, (0.8 + h) * s),
        Offset(x * s, 0.86 * s),
        outline(feet, s, 0.022),
      );
    }

    // Wings: flap fast when happy or playing, gently when singing.
    final flapSpeed = switch (mood) {
      KuttiMood.happy || KuttiMood.playing => 10.0,
      KuttiMood.singing => 4.0,
      _ => 0.0,
    };
    final flap = flapSpeed == 0
        ? 0.0
        : 0.5 + 0.5 * math.sin(idle * _tau * flapSpeed + act * 20);
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      final pivot = at(0.5 + side * 0.13, 0.56);
      canvas.translate(pivot.dx, pivot.dy);
      canvas.rotate(side * (0.15 - 0.9 * flap));
      final wing = Rect.fromLTWH(side < 0 ? -s * 0.1 : 0, 0, s * 0.1, s * 0.24);
      canvas.drawOval(wing, Paint()..color = greenDark);
      canvas.drawOval(
        wing.deflate(s * 0.012),
        Paint()..color = const Color(0xFF3B7DD8),
      );
      canvas.restore();
    }

    // Head with yellow cheeks.
    final head = at(0.5, 0.36);
    canvas.drawCircle(head, s * 0.16, fill);
    canvas.drawCircle(head, s * 0.16, line);
    // A little crest that bobs.
    final crest = Path()
      ..moveTo(at(0.47, 0.21).dx, at(0.47, 0.21).dy)
      ..quadraticBezierTo(
        at(0.5, 0.12 - 0.02 * math.sin(idle * _tau * 2)).dx,
        at(0.5, 0.12 - 0.02 * math.sin(idle * _tau * 2)).dy,
        at(0.54, 0.21).dx,
        at(0.54, 0.21).dy,
      );
    canvas.drawPath(crest, outline(greenDark, s, 0.03));
    for (final side in [-1.0, 1.0]) {
      canvas.drawCircle(
        at(0.5 + side * 0.09, 0.41),
        s * 0.05,
        Paint()..color = yellow,
      );
    }
    eyes(canvas, s, at(0.5, 0.33), 0.07, 0.026);

    // Beak: a hooked top, and a lower part that opens to talk, eat or sing.
    final o = open;
    final lower = Path()
      ..moveTo(at(0.47, 0.41).dx, at(0.47, 0.41).dy)
      ..quadraticBezierTo(
        at(0.5, 0.46 + 0.035 * o).dx,
        at(0.5, 0.46 + 0.035 * o).dy,
        at(0.53, 0.41).dx,
        at(0.53, 0.41).dy,
      )
      ..close();
    canvas.drawPath(lower, Paint()..color = const Color(0xFFB8322E));
    final top = Path()
      ..moveTo(at(0.455, 0.38).dx, at(0.455, 0.38).dy)
      ..quadraticBezierTo(
        at(0.5, 0.35).dx,
        at(0.5, 0.35).dy,
        at(0.545, 0.38).dx,
        at(0.545, 0.38).dy,
      )
      ..quadraticBezierTo(
        at(0.53, 0.44).dx,
        at(0.53, 0.44).dy,
        at(0.5, 0.45).dx,
        at(0.5, 0.45).dy,
      )
      ..quadraticBezierTo(
        at(0.47, 0.44).dx,
        at(0.47, 0.44).dy,
        at(0.455, 0.38).dx,
        at(0.455, 0.38).dy,
      )
      ..close();
    canvas.drawPath(top, Paint()..color = beak);
    canvas.drawPath(top, outline(const Color(0xFF9E2B27), s, 0.008));
  }
}

/// Mayilu, a fluffy blue peacock chick with a crest of three feathers and a
/// little tail fan that opens wide when it is happy or singing.
class MayiluPainter extends _FriendPainter {
  MayiluPainter({
    required super.idle,
    required super.act,
    required super.mood,
    required super.asleep,
  });

  static const Color blue = Color(0xFF3D7FD9);
  static const Color blueDark = Color(0xFF24559E);
  static const Color teal = Color(0xFF2BB3A3);
  static const Color gold = Color(0xFFF5C451);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final h = hop;
    Offset at(double x, double y) => Offset(x * s, (y + h) * s);
    final fill = Paint()..color = blue;
    final line = outline(blueDark, s);
    shadow(canvas, s, width: 0.44);

    // Tail fan: half open at rest, wide open when happy, singing or playing.
    final wide = switch (mood) {
      KuttiMood.happy => 0.8 + 0.2 * math.sin(act * math.pi * 4),
      KuttiMood.singing => 0.85 + 0.15 * math.sin(idle * _tau * 2),
      KuttiMood.playing => 0.7 + 0.3 * math.sin(act * math.pi * 6),
      _ => 0.35 + 0.05 * math.sin(idle * _tau),
    };
    final base = at(0.5, 0.72);
    final spread = math.pi * (0.45 + 0.55 * wide);
    final len = s * (0.4 + 0.06 * wide);
    final fan = Path()
      ..moveTo(base.dx, base.dy)
      ..arcTo(
        Rect.fromCircle(center: base, radius: len * 0.85),
        -math.pi / 2 - spread / 2,
        spread,
        false,
      )
      ..close();
    canvas.drawPath(fan, Paint()..color = teal.withValues(alpha: 0.35));
    const feathers = 9;
    for (var i = 0; i < feathers; i++) {
      final t = i / (feathers - 1) - 0.5; // -0.5 to 0.5
      final angle = -math.pi / 2 + t * spread;
      final dir = Offset(math.cos(angle), math.sin(angle));
      final tip = base + dir * len;
      canvas.drawLine(base, tip, outline(teal, s, 0.035));
      final eye = base + dir * len * 0.92;
      canvas.drawCircle(eye, s * 0.04, Paint()..color = teal);
      canvas.drawCircle(eye, s * 0.028, Paint()..color = gold);
      canvas.drawCircle(eye, s * 0.015, Paint()..color = blueDark);
    }

    // Feet.
    for (final x in [0.44, 0.56]) {
      final foot = Offset(x * s, 0.9 * s);
      canvas.drawLine(
        Offset(x * s, (0.82 + h) * s),
        foot,
        outline(const Color(0xFFE59B4E), s, 0.02),
      );
      for (final dx in [-0.025, 0.0, 0.025]) {
        canvas.drawLine(
          foot,
          foot + Offset(dx * s, 0.02 * s),
          outline(const Color(0xFFE59B4E), s, 0.012),
        );
      }
    }

    // Fluffy round body.
    final body = Rect.fromCenter(
      center: at(0.5, 0.7),
      width: s * 0.34 * breathe,
      height: s * 0.3 * breathe,
    );
    canvas.drawOval(body, fill);
    canvas.drawOval(body, line);
    // Little wings, waving when singing.
    final wave = mood == KuttiMood.singing
        ? 0.15 * math.sin(idle * _tau * 4)
        : 0.0;
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      final pivot = at(0.5 + side * 0.15, 0.66);
      canvas.translate(pivot.dx, pivot.dy);
      canvas.rotate(side * (0.3 + wave));
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, s * 0.06),
          width: s * 0.07,
          height: s * 0.14,
        ),
        Paint()..color = blueDark,
      );
      canvas.restore();
    }

    // Head with a crest of three feathers that sway.
    final head = at(0.5, 0.44);
    final sway = 0.015 * math.sin(idle * _tau * 1.5);
    for (final dx in [-0.04, 0.0, 0.04]) {
      final top = at(0.5 + dx * 1.6 + sway, 0.22);
      canvas.drawLine(
        at(0.5 + dx * 0.5, 0.31),
        top,
        outline(blueDark, s, 0.01),
      );
      canvas.drawCircle(top, s * 0.02, Paint()..color = teal);
      canvas.drawCircle(top, s * 0.01, Paint()..color = gold);
    }
    canvas.drawCircle(head, s * 0.15, fill);
    canvas.drawCircle(head, s * 0.15, line);
    // White eye patches, as a peacock has.
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: at(0.5 + side * 0.06, 0.42),
          width: s * 0.08,
          height: s * 0.06,
        ),
        Paint()..color = Colors.white,
      );
    }
    eyes(canvas, s, at(0.5, 0.42), 0.06, 0.022);
    cheeks(canvas, s, at(0.5, 0.48), 0.09);

    // Small beak that opens.
    final o = open;
    final beak = Path()
      ..moveTo(at(0.475, 0.47).dx, at(0.475, 0.47).dy)
      ..lineTo(at(0.525, 0.47).dx, at(0.525, 0.47).dy)
      ..lineTo(at(0.5, 0.505).dx, at(0.5, 0.505).dy)
      ..close();
    canvas.drawPath(beak, Paint()..color = const Color(0xFFF2A65A));
    if (o > 0.1) {
      canvas.drawOval(
        Rect.fromCenter(
          center: at(0.5, 0.51),
          width: s * 0.03,
          height: s * 0.02 * o,
        ),
        Paint()..color = const Color(0xFFB8322E),
      );
    }
  }
}
