import 'dart:typed_data';

/// How well a child's finger strokes cover a letter.
///
/// Both masks are square grids of alpha values (0 to 255), [size] by [size].
/// Coverage is the share of the letter's cells that have ink. Stray is the
/// share of ink that falls outside a band of [tolerance] cells around the
/// letter, so a thick finger stroke along the letter doesn't count as stray
/// but scribbling over the whole pad does.
class TraceScore {
  const TraceScore(this.coverage, this.stray);

  final double coverage;
  final double stray;

  static const double minCoverage = 0.55;
  static const double maxStray = 0.35;

  bool get passed => coverage >= minCoverage && stray < maxStray;
  bool get needsMoreInk => coverage < minCoverage;

  @override
  String toString() =>
      'TraceScore(coverage ${coverage.toStringAsFixed(2)}, '
      'stray ${stray.toStringAsFixed(2)})';
}

TraceScore scoreTrace({
  required Uint8List guide,
  required Uint8List ink,
  required int size,
  int tolerance = 3,
  int threshold = 40,
}) {
  final n = size * size;
  if (guide.length != n || ink.length != n) {
    throw ArgumentError('Masks must both be $size x $size');
  }
  final band = _dilate(guide, size, tolerance, threshold);
  var letterCells = 0, covered = 0, inkCells = 0, stray = 0;
  for (var i = 0; i < n; i++) {
    final g = guide[i] > threshold;
    final k = ink[i] > threshold;
    if (g) {
      letterCells++;
      if (k) covered++;
    }
    if (k) {
      inkCells++;
      if (!band[i]) stray++;
    }
  }
  return TraceScore(
    letterCells == 0 ? 0 : covered / letterCells,
    inkCells == 0 ? 1 : stray / inkCells,
  );
}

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
