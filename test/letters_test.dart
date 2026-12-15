import 'package:poonthottam/data/letters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AC-1: 247 letters in the right groups', () {
    expect(Alphabet.uyir, hasLength(12));
    expect(Alphabet.mei, hasLength(18));
    expect(Alphabet.uyirmei, hasLength(216));
    expect(Alphabet.uyirmeiFamilies, hasLength(18));
    expect(Alphabet.all, hasLength(247));
    expect(Alphabet.byId, hasLength(247), reason: 'ids must be unique');
    expect(
      {for (final l in Alphabet.all) l.glyph},
      hasLength(247),
      reason: 'glyphs must be unique',
    );
  });

  test('AC-1: each uyirmei letter is consonant base plus vowel sign', () {
    for (var c = 0; c < 18; c++) {
      final meiGlyph = Alphabet.mei[c].glyph;
      expect(meiGlyph.endsWith(pulli), isTrue);
      final base = meiGlyph.substring(0, meiGlyph.length - 1);
      for (var v = 0; v < 12; v++) {
        final l = Alphabet.uyirmeiFamilies[c][v];
        expect(l.glyph, base + vowelSigns[v]);
        expect(l.family, c);
        expect(l.vowel, v);
      }
    }
  });

  test('spot-check well-known uyirmei letters', () {
    expect(Alphabet.uyirmeiFamilies[0][0].glyph, 'க');
    expect(Alphabet.uyirmeiFamilies[0][1].glyph, 'கா');
    expect(Alphabet.uyirmeiFamilies[0][4].glyph, 'கு');
    expect(Alphabet.uyirmeiFamilies[9][9].glyph, 'மொ');
    expect(Alphabet.uyirmeiFamilies[17][11].glyph, 'னௌ');
    expect(Alphabet.uyirmeiFamilies[14][2].glyph, 'ழி');
  });

  test('every letter has Tamil characters only in its glyph', () {
    for (final l in Alphabet.all) {
      for (final r in l.glyph.runes) {
        expect(
          r >= 0x0B80 && r <= 0x0BFF,
          isTrue,
          reason: '${l.id} has U+${r.toRadixString(16)}',
        );
      }
    }
  });

  test('AC-2: uyir words start with their vowel and mei words contain their consonant', () {
    for (final l in Alphabet.uyir) {
      expect(l.word, isNotNull);
      expect(l.word!.tamil.startsWith(l.glyph), isTrue, reason: l.word!.tamil);
    }
    for (final l in Alphabet.mei) {
      expect(l.word, isNotNull);
      expect(
        l.word!.tamil.contains(l.glyph),
        isTrue,
        reason: '${l.glyph} in ${l.word!.tamil}',
      );
    }
    for (final l in Alphabet.all) {
      if (l.word != null) {
        expect(l.word!.meaning, isNotEmpty);
        expect(l.word!.picture, isNotEmpty);
      }
    }
  });

  test('AC-12: 43 free letters', () {
    final free = Alphabet.all.where((l) => l.isFree).toList();
    expect(free, hasLength(43));
    expect(
      free.where((l) => l.bed == Bed.uyirmei).every((l) => l.family == 0),
      isTrue,
    );
  });

  test('teaching order is uyir, mei, aytham, then uyirmei by family', () {
    expect(Alphabet.all.first.glyph, 'அ');
    expect(Alphabet.all[12].glyph, 'க்');
    expect(Alphabet.all[30], same(Alphabet.aytham));
    expect(Alphabet.all[31].glyph, 'க');
    expect(Alphabet.all.last.glyph, 'னௌ');
  });
}
