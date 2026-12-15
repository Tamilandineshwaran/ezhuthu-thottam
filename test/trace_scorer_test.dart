import 'dart:typed_data';

import 'package:poonthottam/logic/trace_scorer.dart';
import 'package:flutter_test/flutter_test.dart';

const n = 60;

Uint8List rect(int x0, int y0, int x1, int y1, [Uint8List? into]) {
  final m = into ?? Uint8List(n * n);
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      m[y * n + x] = 255;
    }
  }
  return m;
}

/// A vertical finger stroke down the middle of column [x].
List<(double, double)> down(double x, double y0, double y1) => [
  if (y0 <= y1)
    for (var y = y0; y <= y1; y += 2) (x, y)
  else
    for (var y = y0; y >= y1; y -= 2) (x, y),
];

void main() {
  // A thick vertical bar stands in for a letter stroke.
  final guide = rect(25, 10, 35, 50);

  test('tracing down the letter passes', () {
    final s = scoreTrace(
      guide: guide,
      ink: rect(27, 9, 33, 51),
      size: n,
      strokes: [down(30, 9, 51)],
    );
    expect(s.coverage, greaterThan(0.95));
    expect(s.stray, 0.0);
    expect(s.alignment, greaterThan(0.95));
    expect(s.passed, isTrue, reason: '$s');
  });

  test('tracing slightly to one side is forgiven', () {
    final s = scoreTrace(
      guide: guide,
      ink: rect(24, 10, 30, 50),
      size: n,
      strokes: [down(27, 10, 50)],
    );
    expect(s.passed, isTrue, reason: '$s');
  });

  test('tracing twice over the letter still passes', () {
    final s = scoreTrace(
      guide: guide,
      ink: rect(26, 10, 33, 50),
      size: n,
      strokes: [down(29, 10, 50), down(30, 50, 10)],
    );
    expect(s.passed, isTrue, reason: '$s');
  });

  test('AC-5: scribbling the whole pad does not pass', () {
    final s = scoreTrace(
      guide: guide,
      ink: rect(0, 0, n, n),
      size: n,
      strokes: [
        for (var y = 0.0; y < n; y += 4) [(0.0, y), (n.toDouble(), y + 2)],
      ],
    );
    expect(s.coverage, 1.0);
    expect(s.scribbled, isTrue);
    expect(s.passed, isFalse);
    expect(s.needsMoreInk, isFalse);
  });

  test('AC-5: swiping across the letter does not pass, even staying close', () {
    // Side-to-side swipes over the bar and just past its edges.
    final s = scoreTrace(
      guide: guide,
      ink: rect(23, 10, 37, 50),
      size: n,
      strokes: [
        for (var y = 10.0; y < 50; y += 3) [(23.0, y), (37.0, y + 1)],
      ],
    );
    expect(s.coverage, 1.0);
    expect(s.stray, lessThan(TraceScore.maxStray));
    expect(s.alignment, lessThan(TraceScore.minAlignment));
    expect(s.passed, isFalse);
    expect(s.needsMoreInk, isFalse);
  });

  test('AC-5: filling in the space inside a letter does not pass', () {
    // A square ring with a big empty middle, like a loop in a letter.
    final ring = rect(10, 10, 50, 16);
    rect(10, 44, 50, 50, ring);
    rect(10, 10, 16, 50, ring);
    rect(44, 10, 50, 50, ring);
    final s = scoreTrace(guide: ring, ink: rect(10, 10, 50, 50), size: n);
    expect(s.fill, greaterThan(0.9));
    expect(s.passed, isFalse);
  });

  test('too much ink for one trace does not pass', () {
    // A thin letter line scrubbed over and over with a wide band of ink.
    final line = rect(29, 10, 31, 50);
    final s = scoreTrace(
      guide: line,
      ink: rect(26, 10, 34, 50),
      size: n,
      strokes: [down(30, 10, 50)],
      inkWidthCells: 2,
    );
    expect(s.inkRatio, greaterThan(TraceScore.maxInkRatio));
    expect(s.passed, isFalse);
  });

  test('half a letter needs more ink', () {
    final s = scoreTrace(
      guide: guide,
      ink: rect(27, 10, 33, 30),
      size: n,
      strokes: [down(30, 10, 30)],
    );
    expect(s.coverage, lessThan(TraceScore.minCoverage));
    expect(s.needsMoreInk, isTrue);
    expect(s.passed, isFalse);
  });

  test('no ink at all fails', () {
    final s = scoreTrace(guide: guide, ink: Uint8List(n * n), size: n);
    expect(s.coverage, 0);
    expect(s.passed, isFalse);
  });

  test('mismatched masks are rejected', () {
    expect(
      () => scoreTrace(guide: guide, ink: Uint8List(10), size: n),
      throwsArgumentError,
    );
  });

  test('the centre line of a bar is one cell wide and runs its length', () {
    final line = skeletonOf(guide, n);
    final cells = [
      for (var i = 0; i < n * n; i++)
        if (line[i]) i,
    ];
    final xs = cells.map((i) => i % n).toSet();
    final ys = cells.map((i) => i ~/ n).toSet();
    expect(xs.length, lessThanOrEqualTo(3));
    expect(ys.length, greaterThan(25));
  });

  test('stroke direction: along the bar scores high, across scores low', () {
    final along = strokeAlignment(
      guide: guide,
      strokes: [down(30, 10, 50)],
      size: n,
    );
    final across = strokeAlignment(
      guide: guide,
      strokes: [
        for (var y = 12.0; y < 48; y += 4) [(24.0, y), (36.0, y)],
      ],
      size: n,
    );
    expect(along, greaterThan(0.95));
    expect(across, lessThan(0.2));
  });
}
