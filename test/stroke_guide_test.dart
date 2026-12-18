import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:poonthottam/logic/stroke_guide.dart';

Uint8List _draw(int n, bool Function(int x, int y) inside) {
  final a = Uint8List(n * n);
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (inside(x, y)) a[y * n + x] = 255;
    }
  }
  return a;
}

void main() {
  const n = 80;

  test('a bar is one stroke traced from left to right', () {
    final g = strokeGuide(
      _draw(n, (x, y) => x >= 10 && x < 70 && y >= 36 && y < 44),
      n,
    );
    expect(g, hasLength(1));
    expect(g.first.first.x, lessThan(g.first.last.x));
    expect(g.first.first.x, lessThan(0.25));
  });

  test('a down stroke then a bar keeps going as one stroke', () {
    // An L: down the left side, then along the bottom.
    final g = strokeGuide(
      _draw(
        n,
        (x, y) =>
            (x >= 10 && x < 18 && y >= 10 && y < 70) ||
            (x >= 10 && x < 70 && y >= 62 && y < 70),
      ),
      n,
    );
    expect(g, hasLength(1));
    final s = g.first;
    expect(s.first.y, lessThan(0.3), reason: 'starts at the top left');
    expect(s.last.x, greaterThan(0.7), reason: 'ends at the bottom right');
  });

  test('a ring starts at its leftmost point and goes up first', () {
    final g = strokeGuide(
      _draw(n, (x, y) {
        final d = (x - 40) * (x - 40) + (y - 40) * (y - 40);
        return d <= 28 * 28 && d >= 20 * 20;
      }),
      n,
    );
    expect(g, hasLength(1));
    final s = g.first;
    expect(s.first.x, lessThan(0.3));
    expect(s[6].y, lessThan(s.first.y), reason: 'goes up from the start');
  });

  test('nothing drawn gives no guide', () {
    expect(strokeGuide(Uint8List(n * n), n), isEmpty);
  });
}
