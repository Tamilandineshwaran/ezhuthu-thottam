import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Splits a one-cell-wide centre line into connected runs of cells, the way a
/// finger would follow it, starting from line ends where there are any.
List<List<(int, int)>> chainsOf(List<bool> line, int size) {
  final seen = List<bool>.filled(size * size, false);
  bool on(int x, int y) =>
      x >= 0 && y >= 0 && x < size && y < size && line[y * size + x];
  int degree(int x, int y) {
    var d = 0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if ((dx != 0 || dy != 0) && on(x + dx, y + dy)) d++;
      }
    }
    return d;
  }

  const steps = [
    (1, 0),
    (-1, 0),
    (0, 1),
    (0, -1),
    (1, 1),
    (1, -1),
    (-1, 1),
    (-1, -1),
  ];
  final chains = <List<(int, int)>>[];
  while (true) {
    int? start;
    for (var i = 0; i < size * size && start == null; i++) {
      if (line[i] && !seen[i] && degree(i % size, i ~/ size) == 1) start = i;
    }
    for (var i = 0; i < size * size && start == null; i++) {
      if (line[i] && !seen[i]) start = i;
    }
    if (start == null) break;
    var x = start % size, y = start ~/ size;
    final chain = <(int, int)>[(x, y)];
    seen[start] = true;
    while (true) {
      (int, int)? next;
      for (final (dx, dy) in steps) {
        if (on(x + dx, y + dy) && !seen[(y + dy) * size + x + dx]) {
          next = (x + dx, y + dy);
          break;
        }
      }
      if (next == null) break;
      (x, y) = next;
      seen[y * size + x] = true;
      chain.add((x, y));
    }
    if (chain.length >= 4) chains.add(chain);
  }
  return chains;
}

/// Finger strokes (0 to 1 pad coordinates) along [chains], with an optional
/// side-to-side wobble of [wobble] cells, an [offset] in cells, [times]
/// passes over the letter, and only the first [share] of it on the first pass.
List<List<Offset>> strokesAlong(
  List<List<(int, int)>> chains,
  int size, {
  double wobble = 0,
  double offset = 0,
  int times = 1,
  double share = 1,
}) {
  final n = size.toDouble();
  final total = chains.fold<int>(0, (a, c) => a + c.length);
  final out = <List<Offset>>[];
  var used = 0;
  for (var r = 0; r < times; r++) {
    for (final (ci, c) in chains.indexed) {
      final pts = <Offset>[];
      for (var k = 0; k < c.length; k += 2) {
        if (r == 0 && used + k > total * share) break;
        final (x, y) = c[k];
        final w = wobble * sin(k * 0.25 + ci + r * 1.7);
        pts.add(
          Offset((x + 0.5 + w + offset) / n, (y + 0.5 - w * 0.6 + offset) / n),
        );
      }
      used += c.length;
      if (pts.length > 1) out.add(pts);
    }
  }
  return out;
}

/// Back-and-forth swipes over [area] (0 to 1 pad coordinates), [gap] apart.
List<List<Offset>> zigzagOver(Rect area, double gap, {bool vertical = false}) {
  final pts = <Offset>[];
  final steps = ((vertical ? area.width : area.height) / gap).ceil();
  for (var k = 0; k <= steps; k++) {
    final t = k * gap;
    final a = vertical
        ? Offset(area.left + t, area.top)
        : Offset(area.left, area.top + t);
    final b = vertical
        ? Offset(area.left + t, area.bottom)
        : Offset(area.right, area.top + t);
    pts.addAll(k.isEven ? [a, b] : [b, a]);
  }
  return [pts];
}
