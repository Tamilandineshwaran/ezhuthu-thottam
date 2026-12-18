import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:poonthottam/data/game_words.dart';
import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/logic/progress.dart';
import 'package:poonthottam/logic/tamil_text.dart';
import 'package:poonthottam/logic/word_games.dart';

bool free(Letter l) => l.isFree;
bool all(Letter l) => true;

void main() {
  group('splitLetters', () {
    test('keeps vowel signs and the pulli with their letter', () {
      expect(splitLetters('பூனை'), ['பூ', 'னை']);
      expect(splitLetters('அணில்'), ['அ', 'ணி', 'ல்']);
      expect(splitLetters('சக்கரம்'), ['ச', 'க்', 'க', 'ர', 'ம்']);
      expect(splitLetters(''), isEmpty);
    });

    test('every game word is made of alphabet letters', () {
      for (final w in gameWords) {
        for (final g in w.letters) {
          expect(letterOfGlyph(g), isNotNull, reason: '$g in ${w.tamil}');
        }
      }
    });
  });

  test('there are enough game words, each once', () {
    expect(gameWords.length, greaterThanOrEqualTo(1000));
    expect(gameWords.map((w) => w.tamil).toSet().length, gameWords.length);
    for (final w in gameWords) {
      expect(w.letters.length, inInclusiveRange(2, 6));
    }
  });

  group('word scramble', () {
    test('tiles never spell the word, and tapping in order solves it', () {
      final rng = Random(3);
      for (final w in gameWords.where(canScramble)) {
        final p = makeScramble(w, rng);
        expect(p.order.toSet().length, w.letters.length);
        expect(
          [for (final i in p.order) p.letters[i]].join(),
          isNot(w.tamil),
          reason: w.tamil,
        );
        // Tapping the tile that holds each next letter always fits.
        var placed = 0;
        final used = <int>{};
        while (placed < p.letters.length) {
          final t = [
            for (var t = 0; t < p.order.length; t++)
              if (!used.contains(t) && p.fits(t, placed)) t,
          ].first;
          used.add(t);
          placed++;
        }
      }
    });

    test('words made of one repeated letter are left out', () {
      final w = gameWords.firstWhere((w) => w.tamil == 'மாமா');
      expect(canScramble(w), isFalse);
      expect(gameWords.where(canScramble).length, greaterThan(1000));
    });

    test('a wrong letter does not fit', () {
      final w = gameWords.firstWhere((w) => w.tamil == 'சக்கரம்');
      final p = makeScramble(w, Random(1));
      final wrongTile = p.order.indexWhere((i) => p.letters[i] != 'ச');
      expect(p.fits(wrongTile, 0), isFalse);
    });

    test('a round has five different words', () {
      final ws = pickWords(Random(9));
      expect(ws, hasLength(wordsPerRound));
      expect(ws.toSet(), hasLength(wordsPerRound));
    });
  });

  group('fill in the blank', () {
    for (final (name, canOpen) in [('free', free), ('full', all)]) {
      test(
        '$name: rounds hide letters all over the word, not just the end',
        () {
          final rng = Random(11);
          final places = <BlankPlace, int>{};
          var lastPulli = 0;
          for (var r = 0; r < 200; r++) {
            final round = makeBlankRound(rng, canOpen: canOpen);
            expect(round, hasLength(wordsPerRound));
            expect(round.map((p) => p.word.tamil).toSet(), hasLength(5));
            final ends = round.where((p) => p.place == BlankPlace.end).length;
            expect(ends, lessThanOrEqualTo(1));
            for (final p in round) {
              places.update(p.place, (n) => n + 1, ifAbsent: () => 1);
              if (p.place == BlankPlace.end && p.answer.bed == Bed.mei) {
                lastPulli++;
              }
            }
          }
          // 1000 blanks: about 2 in 5 at the start, 2 in 5 inside, 1 in 5 at
          // the end.
          expect(places[BlankPlace.start]!, greaterThan(300));
          expect(places[BlankPlace.middle]!, greaterThan(300));
          expect(places[BlankPlace.end]!, lessThanOrEqualTo(200));
          expect(lastPulli, lessThanOrEqualTo(200));
        },
      );
    }

    test('a single word asks inside letters before the last one', () {
      final w = gameWords.firstWhere((w) => w.tamil == 'மரம்');
      for (var seed = 0; seed < 20; seed++) {
        final p = makeBlank(w, Random(seed), canOpen: all)!;
        expect(p.place, isNot(BlankPlace.end));
      }
    });

    test('the answer is the missing letter and choices differ', () {
      final rng = Random(5);
      var made = 0;
      for (final w in gameWords) {
        final p = makeBlank(w, rng, canOpen: all);
        if (p == null) continue;
        made++;
        expect(p.answer.glyph, p.letters[p.blank]);
        expect(p.choices, contains(p.answer));
        expect(p.choices.map((c) => c.id).toSet(), hasLength(3));
      }
      expect(made, gameWords.length);
    });

    test('with only free letters, blanks use free letters and are plenty', () {
      final rng = Random(2);
      final made = [
        for (final w in gameWords) ?makeBlank(w, rng, canOpen: free),
      ];
      expect(made.length, greaterThanOrEqualTo(wordsPerRound * 3));
      for (final p in made) {
        expect(p.answer.isFree, isTrue);
        expect(p.choices.every((c) => c.isFree), isTrue);
      }
    });
  });

  test('solved words are bonus flowers that are saved and reset', () {
    final p = Progress();
    p.recordWordWin(DateTime(2026, 12, 15));
    p.recordWordWin(DateTime(2026, 12, 15));
    expect(p.flowersToSpend, 2);
    final back = Progress.fromJson(p.toJson());
    expect(back.wordWins, 2);
    expect(back.daysPractised(DateTime(2026, 12, 15)), 1);
    back.reset();
    expect(back.flowersToSpend, 0);
  });
}
