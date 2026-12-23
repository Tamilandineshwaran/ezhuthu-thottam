import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/logic/stroke_guide.dart';
import 'package:poonthottam/logic/stroke_order.dart';
import 'package:poonthottam/ui/trace_screen.dart';

// The written stroke order is checked against the app's own Tamil font,
// since the plain test font has no Tamil letter shapes.
Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('assets/fonts/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  await load('Baloo', [
    'BalooThambi2Latin-700.ttf',
    'BalooThambi2Latin-800.ttf',
  ]);
  await load('BalooTamil', [
    'BalooThambi2Tamil-700.ttf',
    'BalooThambi2Tamil-800.ttf',
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  test('the written stroke order fits every base letter', () async {
    for (final glyph in baseStrokes.keys) {
      final alpha = await glyphMask(glyph, guideGrid);
      final routed = routeStrokes(
        baseStrokes[glyph]!,
        centreLineOf(alpha, guideGrid),
        guideGrid,
      );
      expect(routed, isNotNull, reason: glyph);
      expect(routed, hasLength(baseStrokes[glyph]!.length), reason: glyph);
    }
  });

  test('every base letter is in the written stroke order', () {
    for (final l in [...Alphabet.uyir, ...Alphabet.mei]) {
      final base = l.glyph.length == 2 && l.glyph.endsWith('\u0BCD')
          ? l.glyph[0]
          : l.glyph;
      expect(baseStrokes, contains(base), reason: l.roman);
    }
  });

  test('vowel signs are one stroke, before or after the letter', () async {
    final ka = await guideFor('க');
    final kaa = await guideFor('கா');
    final kai = await guideFor('கை');
    final ke = await guideFor('கெ');
    expect(kaa, hasLength(ka.length + 1));
    expect(kai, hasLength(ka.length + 1));
    expect(ke, hasLength(ka.length + 1));
    // ெ is written first, on the left; ா last, on the right.
    expect(ke.first.first.x, lessThan(ke[1].first.x));
    expect(kaa.last.first.x, greaterThan(0.5));
  });
}
