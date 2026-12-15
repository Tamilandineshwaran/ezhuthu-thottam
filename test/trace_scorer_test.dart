import 'dart:typed_data';

import 'package:ezhuthu_thottam/logic/trace_scorer.dart';
import 'package:flutter_test/flutter_test.dart';

const n = 60;

Uint8List rect(int x0, int y0, int x1, int y1) {
  final m = Uint8List(n * n);
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      m[y * n + x] = 255;
    }
  }
  return m;
}

void main() {
  // A thick vertical bar stands in for a letter stroke.
  final guide = rect(25, 10, 35, 50);

  test('tracing over the letter passes', () {
    final s = scoreTrace(guide: guide, ink: rect(24, 9, 36, 51), size: n);
    expect(s.coverage, 1.0);
    expect(s.stray, 0.0);
    expect(s.passed, isTrue);
  });

  test('AC-5: scribbling the whole pad does not pass', () {
    final s = scoreTrace(guide: guide, ink: rect(0, 0, n, n), size: n);
    expect(s.coverage, 1.0);
    expect(s.passed, isFalse);
    expect(s.needsMoreInk, isFalse);
  });

  test('half a letter needs more ink', () {
    final s = scoreTrace(guide: guide, ink: rect(25, 10, 35, 28), size: n);
    expect(s.coverage, lessThan(TraceScore.minCoverage));
    expect(s.needsMoreInk, isTrue);
    expect(s.passed, isFalse);
  });

  test('no ink at all fails', () {
    final s = scoreTrace(guide: guide, ink: Uint8List(n * n), size: n);
    expect(s.coverage, 0);
    expect(s.passed, isFalse);
  });

  test('ink just beside the letter is forgiven within the tolerance band', () {
    final s = scoreTrace(guide: guide, ink: rect(22, 10, 38, 50), size: n, tolerance: 3);
    expect(s.stray, 0);
    expect(s.passed, isTrue);
  });

  test('mismatched masks are rejected', () {
    expect(
      () => scoreTrace(guide: guide, ink: Uint8List(10), size: n),
      throwsArgumentError,
    );
  });
}
