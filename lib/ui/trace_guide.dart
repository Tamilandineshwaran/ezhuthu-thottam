/// The live tracing guide: one stroke at a time, with an arrow that runs
/// ahead of the child's finger along the letter.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/stroke_guide.dart';
import 'theme.dart';

/// Follows the child's finger along the guide strokes of a letter, one
/// stroke at a time. Points are in 0 to 1 pad coordinates.
class GuideTracker {
  GuideTracker(List<List<GuidePoint>> guide)
    : strokes = [
        for (final s in guide)
          if (s.length >= 2) [for (final p in s) Offset(p.x, p.y)],
      ] {
    for (final s in strokes) {
      final c = <double>[0];
      for (var i = 1; i < s.length; i++) {
        c.add(c.last + (s[i] - s[i - 1]).distance);
      }
      _cum.add(c);
    }
  }

  final List<List<Offset>> strokes;
  final List<List<double>> _cum = [];

  /// The stroke the child is on now; equals the stroke count when all are
  /// done.
  int stroke = 0;

  /// How far along the current stroke the child has traced, in pad units.
  double along = 0;

  bool get done => stroke >= strokes.length;

  /// Length of stroke [i] in pad units.
  double lengthOf(int i) => _cum[i].last;

  /// Share of the current stroke traced, 0 to 1.
  double get fraction => done ? 1 : (along / lengthOf(stroke)).clamp(0, 1);

  void reset() {
    stroke = 0;
    along = 0;
  }

  /// How near the finger must stay to the line to count, in pad units.
  static const double reach = 0.1;

  /// How far ahead of the traced part a finger may jump and still count,
  /// so a child can't skip the stroke by tapping its end.
  static const double leap = 0.22;

  /// Moves the guide on as the finger passes [p]. Returns true when this
  /// point finished a stroke.
  bool follow(Offset p) {
    if (done) return false;
    final s = strokes[stroke];
    final c = _cum[stroke];
    var best = double.infinity;
    var bestAt = along;
    for (var i = 1; i < s.length; i++) {
      if (c[i] < along - 0.05) continue;
      if (c[i - 1] > along + leap) break;
      final a = s[i - 1], b = s[i];
      final ab = b - a;
      final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
      final t = len2 == 0
          ? 0.0
          : (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
      final q = a + ab * t;
      final d = (p - q).distance;
      if (d < best) {
        best = d;
        bestAt = c[i - 1] + (c[i] - c[i - 1]) * t;
      }
    }
    if (best > reach || bestAt <= along) return false;
    along = math.min(bestAt, along + leap);
    final length = lengthOf(stroke);
    if (along >= length - math.max(0.03, length * 0.08)) {
      stroke++;
      along = 0;
      return true;
    }
    return false;
  }

  /// The point [at] pad units along stroke [i], and the way the line runs
  /// there.
  ({Offset point, Offset dir}) pointOn(int i, double at) {
    final s = strokes[i];
    final c = _cum[i];
    final x = at.clamp(0.0, c.last);
    for (var j = 1; j < s.length; j++) {
      if (c[j] < x && j < s.length - 1) continue;
      final seg = c[j] - c[j - 1];
      final t = seg == 0 ? 0.0 : ((x - c[j - 1]) / seg).clamp(0.0, 1.0);
      // Look a little either side for a steady direction.
      final from = s[math.max(0, j - 3)];
      final to = s[math.min(s.length - 1, j + 2)];
      return (point: Offset.lerp(s[j - 1], s[j], t)!, dir: to - from);
    }
    return (point: s.last, dir: s.last - s[s.length - 2]);
  }

  /// The points of stroke [i] from [from] to [to] pad units along it.
  List<Offset> slice(int i, double from, double to) {
    final s = strokes[i];
    final c = _cum[i];
    final out = <Offset>[pointOn(i, from).point];
    for (var j = 0; j < s.length; j++) {
      if (c[j] > from && c[j] < to) out.add(s[j]);
    }
    out.add(pointOn(i, to).point);
    return out;
  }
}

/// Paints the guide for the current stroke only: a dotted path still to
/// trace, a numbered start dot, a star at the end and one big arrow.
///
/// [ghost] runs 0 to 1 while a helper dot shows the way along the stroke;
/// [pulse] makes the start dot breathe.
void paintLiveGuide(
  Canvas canvas,
  GuideTracker tracker,
  double side, {
  double ghost = -1,
  double pulse = 0,
}) {
  if (tracker.done) return;
  final i = tracker.stroke;
  final length = tracker.lengthOf(i);
  Offset px(Offset p) => p * side;

  // The part still to trace, as round dots.
  final rest = tracker.slice(i, tracker.along, length);
  final dot = Paint()..color = Palette.leaf.withValues(alpha: 0.55);
  final gap = side * 0.04;
  var carry = 0.0;
  for (var j = 1; j < rest.length; j++) {
    final a = px(rest[j - 1]), b = px(rest[j]);
    final seg = (b - a).distance;
    var at = carry;
    while (at <= seg) {
      canvas.drawCircle(Offset.lerp(a, b, at / seg)!, side * 0.009, dot);
      at += gap;
    }
    carry = at - seg;
  }

  // A star where the stroke ends.
  final end = px(tracker.pointOn(i, length).point);
  _star(canvas, end, side * 0.035, Palette.marigold);

  // The numbered start dot, until the child sets off.
  if (tracker.along == 0) {
    final start = px(tracker.strokes[i].first);
    final r = side * 0.045;
    canvas.drawCircle(
      start,
      r * (1.5 + 0.3 * pulse),
      Paint()..color = Palette.leaf.withValues(alpha: 0.18 * (1 - pulse)),
    );
    canvas.drawCircle(start, r, Paint()..color = Palette.leaf);
    final number = TextPainter(
      text: TextSpan(
        text: '${i + 1}',
        style: TextStyle(
          fontFamily: fontLatin,
          fontWeight: FontWeight.w800,
          fontSize: r * 1.2,
          height: 1,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    number.paint(canvas, start - Offset(number.width / 2, number.height / 2));
  }

  // The helper dot that shows the way, with a fading tail.
  if (ghost >= 0 && ghost <= 1) {
    final at = tracker.along + (length - tracker.along) * ghost;
    for (var k = 6; k >= 0; k--) {
      final p = px(tracker.pointOn(i, math.max(0, at - k * 0.018)).point);
      canvas.drawCircle(
        p,
        side * (0.03 - k * 0.003),
        Paint()..color = Palette.kolam.withValues(alpha: k == 0 ? 0.9 : 0.12),
      );
    }
  }

  // One big arrow just ahead of where the child has got to.
  final ahead = math.min(length, tracker.along + 0.07);
  final head = tracker.pointOn(i, ahead);
  if (head.dir.distance > 0) {
    _arrow(
      canvas,
      px(head.point),
      math.atan2(head.dir.dy, head.dir.dx),
      side * 0.075,
    );
  }
}

void _arrow(Canvas canvas, Offset at, double angle, double size) {
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(angle);
  final path = Path()
    ..moveTo(size * 0.55, 0)
    ..lineTo(-size * 0.45, -size * 0.5)
    ..quadraticBezierTo(-size * 0.2, 0, -size * 0.45, size * 0.5)
    ..close();
  canvas.drawPath(
    path.shift(const Offset(0, 3)),
    Paint()..color = Colors.black.withValues(alpha: 0.15),
  );
  canvas.drawPath(path, Paint()..color = Palette.leaf);
  canvas.drawPath(
    path,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.08
      ..strokeJoin = StrokeJoin.round,
  );
  canvas.restore();
}

void _star(Canvas canvas, Offset c, double r, Color color) {
  final path = Path();
  for (var k = 0; k < 10; k++) {
    final a = -math.pi / 2 + k * math.pi / 5;
    final rr = k.isEven ? r : r * 0.45;
    final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
    k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  path.close();
  canvas.drawPath(path, Paint()..color = color);
  canvas.drawPath(
    path,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.18
      ..strokeJoin = StrokeJoin.round,
  );
}
