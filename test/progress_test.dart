import 'dart:convert';

import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/logic/progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day1 = DateTime(2026, 12, 15, 9);
  final a = Alphabet.uyir[0];
  final aa = Alphabet.uyir[1];

  test('AC-4: seeing a letter plants a seed once', () {
    final p = Progress();
    expect(p.markSeen(a, day1), isTrue);
    expect(p.markSeen(a, day1), isFalse);
    expect(p.stageOf(a), Stage.seed);
    expect(p.totalFlowers, 1);
  });

  test('tracing grows a sprout once and also counts as seen', () {
    final p = Progress();
    expect(p.markTraced(a, day1), isTrue);
    expect(p.markTraced(a, day1), isFalse);
    expect(p.stageOf(a), Stage.sprout);
    expect(p.totalFlowers, 3);
  });

  test(
    'AC-7: two wins in separate rounds make a bloom; same round counts once',
    () {
      final p = Progress()..markSeen(a, day1);
      final r1 = p.startPlayRound(day1);
      expect(p.recordQuizWin(a, r1), isFalse);
      expect(p.recordQuizWin(a, r1), isFalse);
      expect(p.of(a).quizWins, 1);
      final r2 = p.startPlayRound(day1);
      expect(
        p.recordQuizWin(a, r2),
        isTrue,
        reason: 'blooms on the second round',
      );
      expect(p.stageOf(a), Stage.bloom);
      final r3 = p.startPlayRound(day1);
      expect(p.recordQuizWin(a, r3), isFalse, reason: 'already bloomed');
    },
  );

  test('AC-7: misses never remove flowers', () {
    final p = Progress()..markTraced(a, day1);
    final before = p.totalFlowers;
    for (var i = 0; i < 5; i++) {
      p.recordQuizMiss(a);
    }
    expect(p.totalFlowers, before);
    expect(p.needsPractice(), [a]);
  });

  test('AC-8: next letter is the first open letter that has not bloomed', () {
    final p = Progress();
    expect(p.nextLetter(canOpen: (l) => l.isFree), a);
    p.letters[a.id] = LetterProgress(seen: true, quizWins: 2);
    expect(p.nextLetter(canOpen: (l) => l.isFree), aa);
    for (final l in Alphabet.all.where((l) => l.isFree)) {
      p.letters[l.id] = LetterProgress(seen: true, quizWins: 2);
    }
    expect(p.nextLetter(canOpen: (l) => l.isFree), isNull);
    expect(p.nextLetter(canOpen: (_) => true), Alphabet.uyirmeiFamilies[1][0]);
  });

  test('AC-9: progress round-trips through JSON', () {
    final p = Progress()
      ..markSeen(a, day1)
      ..markTraced(aa, day1.add(const Duration(days: 1)));
    final r = p.startPlayRound(day1);
    p.recordQuizWin(a, r);
    p.recordQuizMiss(aa);
    p.settings
      ..soundOn = false
      ..leftHanded = true;
    final copy = Progress.fromJson(
      jsonDecode(jsonEncode(p.toJson())) as Map<String, Object?>,
    );
    expect(copy.stageOf(a), Stage.seed);
    expect(copy.of(a).quizWins, 1);
    expect(copy.of(a).lastWinRound, r);
    expect(copy.stageOf(aa), Stage.sprout);
    expect(copy.of(aa).misses, 1);
    expect(copy.playRounds, 1);
    expect(copy.practiceDays, {'2026-12-15', '2026-12-16'});
    expect(copy.settings.soundOn, isFalse);
    expect(copy.settings.leftHanded, isTrue);
    expect(copy.totalFlowers, p.totalFlowers);
  });

  test('damaged or unknown saved data is dropped, not fatal', () {
    final p = Progress.fromJson({
      'letters': {
        'nope': {'s': 1},
        'uyir_01': {'s': 1, 'w': 'x'},
        'uyir_02': 7,
      },
      'days': [3, '2026-01-01'],
      'rounds': 'x',
      'settings': 'x',
    });
    expect(p.letters.keys, ['uyir_01']);
    expect(p.of(a).quizWins, 0);
    expect(p.practiceDays, {'2026-01-01'});
    expect(p.playRounds, 0);
    expect(p.settings.soundOn, isTrue);
  });

  test('practice days are counted for the last 14 days and capped', () {
    final p = Progress();
    for (var i = 0; i < 80; i++) {
      p.markSeen(a, day1.subtract(Duration(days: i)));
    }
    expect(p.practiceDays, hasLength(Progress.keepDays));
    expect(p.daysPractised(day1), 14);
    expect(p.practiceDays.contains('2026-12-15'), isTrue);
  });

  test('AC-11: reset empties the garden but keeps settings', () {
    final p = Progress()..markTraced(a, day1);
    p.settings.slowVoice = true;
    p.reset();
    expect(p.totalFlowers, 0);
    expect(p.practiceDays, isEmpty);
    expect(p.settings.slowVoice, isTrue);
  });

  test('counts per bed', () {
    final p = Progress()
      ..markSeen(a, day1)
      ..markTraced(aa, day1);
    final c = p.countsFor(Bed.uyir);
    expect(c.seen, 2);
    expect(c.traced, 1);
    expect(c.bloomed, 0);
    expect(c.total, 12);
    expect(p.countsFor(Bed.uyirmei).total, 216);
  });
}
