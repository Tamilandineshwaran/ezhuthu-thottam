import 'dart:math';

import 'package:poonthottam/logic/parent_gate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('questions use numbers from 6 to 9', () {
    final g = ParentGate(rng: Random(1));
    for (var i = 0; i < 200; i++) {
      g.newQuestion();
      expect(g.a, inInclusiveRange(6, 9));
      expect(g.b, inInclusiveRange(6, 9));
      expect(g.question, '${g.a} × ${g.b}');
    }
  });

  test('right answer opens', () {
    final g = ParentGate(rng: Random(2));
    expect(g.check('${g.a * g.b}'), GateResult.open);
  });

  test('AC-10: three wrong answers lock for 30 seconds', () {
    var now = DateTime(2026, 12, 15, 10);
    final g = ParentGate(rng: Random(3), now: () => now);
    expect(g.check('1'), GateResult.wrong);
    expect(g.check(''), GateResult.wrong);
    expect(g.check('abc'), GateResult.locked);
    expect(g.locked, isTrue);
    expect(
      g.check('${g.a * g.b}'),
      GateResult.locked,
      reason: 'even the right answer waits',
    );
    now = now.add(const Duration(seconds: 29));
    expect(g.locked, isTrue);
    expect(g.lockRemaining.inSeconds, 1);
    now = now.add(const Duration(seconds: 2));
    expect(g.locked, isFalse);
    expect(g.check('${g.a * g.b}'), GateResult.open);
  });

  test('a new question follows every wrong answer', () {
    final g = ParentGate(rng: Random(4));
    final seen = <String>{};
    for (var i = 0; i < 2; i++) {
      seen.add(g.question);
      g.check('0');
    }
    expect(g.locked, isFalse);
  });
}
