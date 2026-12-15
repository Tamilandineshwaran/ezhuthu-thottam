import 'dart:math';

import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/logic/progress.dart';
import 'package:poonthottam/logic/quiz.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  bool free(Letter l) => l.isFree;
  bool all(Letter l) => true;

  test('AC-6: every question has 3 different choices and one right answer', () {
    final rng = Random(1);
    for (final target in Alphabet.all) {
      for (final canOpen in [free, all]) {
        if (!canOpen(target)) continue;
        for (final kind in QuizKind.values) {
          final q = makeQuestion(target, rng, canOpen: canOpen, kind: kind);
          expect(q.choices, hasLength(choicesPerQuestion), reason: target.id);
          expect({
            for (final c in q.choices) c.id,
          }, hasLength(choicesPerQuestion));
          expect(q.choices.where((c) => c.id == target.id), hasLength(1));
          expect(q.choices.every(canOpen), isTrue, reason: 'only open letters');
        }
      }
    }
  });

  test('picture questions never offer a second right answer', () {
    final rng = Random(2);
    for (final target in [...Alphabet.uyir, ...Alphabet.mei]) {
      for (var i = 0; i < 20; i++) {
        final q = makeQuestion(
          target,
          rng,
          canOpen: all,
          kind: QuizKind.picture,
        );
        expect(q.kind, QuizKind.picture);
        final w = target.word!.tamil;
        for (final c in q.choices.where((c) => c.id != target.id)) {
          if (target.bed == Bed.uyir) {
            expect(w.startsWith(c.glyph), isFalse, reason: '${c.glyph} / $w');
          } else {
            expect(w.contains(c.glyph), isFalse, reason: '${c.glyph} / $w');
          }
        }
      }
    }
  });

  test('letters without a word are asked by sound', () {
    final q = makeQuestion(
      Alphabet.aytham,
      Random(3),
      canOpen: free,
      kind: QuizKind.picture,
    );
    expect(q.kind, QuizKind.listen);
  });

  test('uyirmei choices come from the same family', () {
    final target = Alphabet.uyirmeiFamilies[5][3];
    final q = makeQuestion(target, Random(4), canOpen: all);
    expect(
      q.choices.every((c) => c.family == 5 && c.bed == Bed.uyirmei),
      isTrue,
    );
  });

  test(
    'round targets favour growing letters, then blooms, then new letters',
    () {
      final p = Progress();
      final day = DateTime(2026, 12, 15);
      p.markSeen(Alphabet.mei[3], day);
      p.markTraced(Alphabet.uyir[5], day);
      p.letters[Alphabet.uyir[0].id] = LetterProgress(seen: true, quizWins: 2);
      final t = pickRoundTargets(p, Random(5), canOpen: free);
      expect(t, hasLength(questionsPerRound));
      expect(t.take(2).toSet(), {Alphabet.mei[3], Alphabet.uyir[5]});
      expect(t[2], Alphabet.uyir[0]);
      expect(t.skip(3), [Alphabet.uyir[1], Alphabet.uyir[2]]);
    },
  );

  test('a brand new child gets the first vowels', () {
    final t = pickRoundTargets(Progress(), Random(6), canOpen: free);
    expect(t, Alphabet.uyir.take(5).toList());
  });
}
