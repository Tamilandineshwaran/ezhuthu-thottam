import 'dart:math' as math;
import 'dart:typed_data';

/// How well a child's finger strokes follow a letter.
///
/// Both masks are square grids of alpha values (0 to 255), [size] by [size].
///
/// - [coverage] is the share of the letter's centre line that has ink on or
///   right beside it, so the child has to go along every part of the letter.
/// - [stray] is the share of ink that falls outside a band of tolerance cells
///   around the letter.
/// - [fill] is the share of the empty space inside the letter's outline box
///   (the holes and gaps between its strokes) that has ink. Tracing leaves
///   that space empty, while swiping back and forth over the letter fills it.
/// - [alignment] says how well the strokes run along the letter's lines
///   rather than across them (see [strokeAlignment]).
/// - [inkRatio] is how much ink there is compared with one careful trace.
///
/// The limits were tuned on all 247 letters with tool/trace_eval: traced
/// strokes, even wobbly or slightly off, pass, while back-and-forth swiping
/// over the pad or over the letter, random swipes and half a letter fail.
class TraceScore {
  const TraceScore(
    this.coverage,
    this.stray, [
    this.fill = 0,
    this.alignment = 1,
    this.inkRatio = 0,
  ]);

  final double coverage;

  /// Ink laid down, as a multiple of what one careful trace along the
  /// letter's centre line would lay down. Tracing twice is about 1.5.
  final double inkRatio;
  final double stray;
  final double fill;
  final double alignment;

  static const double minCoverage = 0.85;
  static const double maxStray = 0.25;
  static const double maxFill = 0.25;
  static const double minAlignment = 0.70;
  static const double maxInkRatio = 1.8;

  /// The strokes look like scribbling rather than tracing.
  bool get scribbled =>
      stray >= maxStray ||
      fill >= maxFill ||
      alignment < minAlignment ||
      inkRatio > maxInkRatio;

  bool get passed => coverage >= minCoverage && !scribbled;

  /// The child followed the letter but hasn't gone over all of it yet.
  bool get needsMoreInk => coverage < minCoverage && !scribbled;

  @override
  String toString() =>
      'TraceScore(coverage ${coverage.toStringAsFixed(2)}, '
      'stray ${stray.toStringAsFixed(2)}, fill ${fill.toStringAsFixed(2)}, '
      'alignment ${alignment.toStringAsFixed(2)}, '
      'ink ${inkRatio.toStringAsFixed(2)})';
}

/// Scores [ink] against [guide]. Pass the [strokes] that made the ink, in grid
/// cells, to also check their direction; without them alignment counts as 1.
/// [inkWidthCells] is how wide the drawn ink is, in grid cells.
TraceScore scoreTrace({
  required Uint8List guide,
  required Uint8List ink,
  required int size,
  List<List<(double, double)>>? strokes,
  double inkWidthCells = 6,
  int tolerance = 3,
  int threshold = 40,
}) {
  final n = size * size;
  if (guide.length != n || ink.length != n) {
    throw ArgumentError('Masks must both be $size x $size');
  }
  final band = _dilate(guide, size, tolerance, threshold);
  final inkNear = _dilate(ink, size, 1, threshold);
  final centre = skeletonOf(guide, size, threshold: threshold);

  var minX = size, minY = size, maxX = -1, maxY = -1;
  var centreCells = 0, covered = 0, inkCells = 0, stray = 0;
  for (var i = 0; i < n; i++) {
    if (guide[i] > threshold) {
      final x = i % size, y = i ~/ size;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    if (centre[i]) {
      centreCells++;
      if (inkNear[i]) covered++;
    }
    if (ink[i] > threshold) {
      inkCells++;
      if (!band[i]) stray++;
    }
  }

  // Empty space inside the letter's box, outside the forgiving band.
  var gaps = 0, filled = 0;
  for (var y = minY; y <= maxY; y++) {
    for (var x = minX; x <= maxX; x++) {
      final i = y * size + x;
      if (band[i]) continue;
      gaps++;
      if (ink[i] > threshold) filled++;
    }
  }

  return TraceScore(
    centreCells == 0 ? 0 : covered / centreCells,
    inkCells == 0 ? 1 : stray / inkCells,
    gaps < _minGapCells ? 0 : filled / gaps,
    strokes == null
        ? 1
        : strokeAlignment(
            guide: guide,
            strokes: strokes,
            size: size,
            tolerance: tolerance,
            threshold: threshold,
          ),
    centreCells == 0 ? 0 : inkCells / (centreCells * inkWidthCells),
  );
}

/// Below this many empty cells the letter has no real gaps to measure.
const int _minGapCells = 24;

List<bool> _dilate(Uint8List mask, int size, int r, int threshold) {
  final src = List<bool>.generate(mask.length, (i) => mask[i] > threshold);
  // Separable square dilation: rows, then columns.
  final rows = List<bool>.filled(mask.length, false);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      for (var dx = -r; dx <= r; dx++) {
        final xx = x + dx;
        if (xx >= 0 && xx < size && src[y * size + xx]) {
          rows[y * size + x] = true;
          break;
        }
      }
    }
  }
  final out = List<bool>.filled(mask.length, false);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      for (var dy = -r; dy <= r; dy++) {
        final yy = y + dy;
        if (yy >= 0 && yy < size && rows[yy * size + x]) {
          out[y * size + x] = true;
          break;
        }
      }
    }
  }
  return out;
}

/// Thins [mask] to a one-cell-wide centre line (Zhang-Suen thinning).
List<bool> skeletonOf(Uint8List mask, int size, {int threshold = 40}) {
  final img = List<bool>.generate(mask.length, (i) => mask[i] > threshold);
  bool at(int x, int y) =>
      x >= 0 && y >= 0 && x < size && y < size && img[y * size + x];
  var changed = true;
  while (changed) {
    changed = false;
    for (var pass = 0; pass < 2; pass++) {
      final remove = <int>[];
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          if (!img[y * size + x]) continue;
          // Neighbours clockwise from north.
          final p = [
            at(x, y - 1),
            at(x + 1, y - 1),
            at(x + 1, y),
            at(x + 1, y + 1),
            at(x, y + 1),
            at(x - 1, y + 1),
            at(x - 1, y),
            at(x - 1, y - 1),
          ];
          final b = p.where((v) => v).length;
          if (b < 2 || b > 6) continue;
          var a = 0;
          for (var i = 0; i < 8; i++) {
            if (!p[i] && p[(i + 1) % 8]) a++;
          }
          if (a != 1) continue;
          final ok = pass == 0
              ? !(p[0] && p[2] && p[4]) && !(p[2] && p[4] && p[6])
              : !(p[0] && p[2] && p[6]) && !(p[0] && p[4] && p[6]);
          if (ok) remove.add(y * size + x);
        }
      }
      for (final i in remove) {
        img[i] = false;
      }
      if (remove.isNotEmpty) changed = true;
    }
  }
  return img;
}

/// How closely the direction of the child's strokes follows the direction of
/// the letter's lines, from 0 to 1.
///
/// [strokes] are lists of points in grid cells (0 to [size]). Points are
/// sampled about every cell along each stroke. Every sample that lies within
/// [tolerance] cells of the letter is compared with the direction of the
/// nearest part of the letter's centre line, as the absolute cosine of the
/// angle between them. Moving along a line scores near 1. Swiping across the
/// letter scores near 0, and random swiping about 0.64.
///
/// Returns 1 when there is nothing to compare.
double strokeAlignment({
  required Uint8List guide,
  required List<List<(double, double)>> strokes,
  required int size,
  int tolerance = 3,
  int threshold = 40,
}) {
  final centre = skeletonOf(guide, size, threshold: threshold);
  final dirs = _centreDirections(centre, size);
  final nearest = _nearestCentre(centre, size);
  final band = _dilate(guide, size, tolerance, threshold);

  var total = 0.0;
  var samples = 0;
  for (final s in strokes) {
    for (var k = 1; k < s.length; k++) {
      final (x0, y0) = s[k - 1];
      final (x1, y1) = s[k];
      final dx = x1 - x0, dy = y1 - y0;
      final len = math.sqrt(dx * dx + dy * dy);
      if (len < 1e-6) continue;
      final ux = dx / len, uy = dy / len;
      final steps = len.ceil();
      for (var j = 0; j < steps; j++) {
        final t = (j + 0.5) / steps;
        final cx = (x0 + dx * t).floor(), cy = (y0 + dy * t).floor();
        if (cx < 0 || cy < 0 || cx >= size || cy >= size) continue;
        final i = cy * size + cx;
        if (!band[i]) continue;
        final c = nearest[i];
        if (c < 0) continue;
        final (ax, ay) = dirs[c];
        total += (ux * ax + uy * ay).abs();
        samples++;
      }
    }
  }
  return samples == 0 ? 1 : total / samples;
}

/// Unit direction of the centre line at each of its cells, from the main axis
/// of the centre-line cells within a few cells of it.
List<(double, double)> _centreDirections(List<bool> centre, int size) {
  const r = 3;
  final out = List<(double, double)>.filled(centre.length, (1.0, 0.0));
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      if (!centre[y * size + x]) continue;
      var sxx = 0.0, syy = 0.0, sxy = 0.0;
      for (var dy = -r; dy <= r; dy++) {
        for (var dx = -r; dx <= r; dx++) {
          final xx = x + dx, yy = y + dy;
          if (xx < 0 || yy < 0 || xx >= size || yy >= size) continue;
          if (!centre[yy * size + xx]) continue;
          sxx += dx * dx;
          syy += dy * dy;
          sxy += dx * dy;
        }
      }
      // Angle of the main axis of the 2 x 2 scatter matrix.
      final a = 0.5 * math.atan2(2 * sxy, sxx - syy);
      out[y * size + x] = (math.cos(a), math.sin(a));
    }
  }
  return out;
}

/// For each cell, the index of the closest centre-line cell (8-way steps), or
/// -1 when there is no centre line.
List<int> _nearestCentre(List<bool> centre, int size) {
  final out = List<int>.filled(centre.length, -1);
  final queue = <int>[];
  for (var i = 0; i < centre.length; i++) {
    if (centre[i]) {
      out[i] = i;
      queue.add(i);
    }
  }
  for (var q = 0; q < queue.length; q++) {
    final i = queue[q];
    final x = i % size, y = i ~/ size;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final xx = x + dx, yy = y + dy;
        if (xx < 0 || yy < 0 || xx >= size || yy >= size) continue;
        final j = yy * size + xx;
        if (out[j] != -1) continue;
        out[j] = out[i];
        queue.add(j);
      }
    }
  }
  return out;
}
