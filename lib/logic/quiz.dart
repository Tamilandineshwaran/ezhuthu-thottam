import 'dart:math';

import '../data/letters.dart';
import 'progress.dart';

enum QuizKind {
  /// The app says a letter; the child picks it.
  listen,

  /// The app shows a picture and says its word; the child picks the letter
  /// the word starts with (uyir) or contains (mei).
  picture,
}

class QuizQuestion {
  const QuizQuestion(this.kind, this.answer, this.choices);

  final QuizKind kind;
  final Letter answer;
  final List<Letter> choices;
}

const int choicesPerQuestion = 3;
const int questionsPerRound = 5;

/// Letters a question about [target] may use as wrong answers.
List<Letter> distractorPool(Letter target, bool Function(Letter) canOpen) {
  final List<Letter> pool = switch (target.bed) {
    Bed.uyir => Alphabet.uyir,
    Bed.mei => Alphabet.mei,
    // The aytham bed has one letter, so it borrows the vowels.
    Bed.aytham => Alphabet.uyir,
    // Same consonant family, so the child tells vowel signs apart.
    Bed.uyirmei => Alphabet.uyirmeiFamilies[target.family],
  };
  return [
    for (final l in pool)
      if (l.id != target.id && canOpen(l)) l,
  ];
}

QuizQuestion makeQuestion(
  Letter target,
  Random rng, {
  required bool Function(Letter) canOpen,
  QuizKind? kind,
}) {
  final chosenKind =
      kind ??
      (target.word != null && rng.nextBool()
          ? QuizKind.picture
          : QuizKind.listen);
  final effectiveKind = target.word == null ? QuizKind.listen : chosenKind;
  var pool = distractorPool(target, canOpen);
  if (effectiveKind == QuizKind.picture) {
    final w = target.word!.tamil;
    // A wrong choice must not also be a right answer for this word.
    pool = [
      for (final l in pool)
        if (!(target.bed == Bed.uyir
            ? w.startsWith(l.glyph)
            : w.contains(l.glyph)))
          l,
    ];
  }
  pool.shuffle(rng);
  final wrong = pool.take(choicesPerQuestion - 1);
  final choices = [target, ...wrong]..shuffle(rng);
  return QuizQuestion(effectiveKind, target, List.unmodifiable(choices));
}

/// Picks letters for one round: letters the child has met but not grown to a
/// bloom first, then earlier blooms for review, then the next new letters.
List<Letter> pickRoundTargets(
  Progress progress,
  Random rng, {
  required bool Function(Letter) canOpen,
  int count = questionsPerRound,
}) {
  final open = [
    for (final l in Alphabet.all)
      if (canOpen(l)) l,
  ];
  final growing = [
    for (final l in open)
      if (progress.stageOf(l) case Stage.seed || Stage.sprout) l,
  ]..shuffle(rng);
  final bloomed = [
    for (final l in open)
      if (progress.stageOf(l) == Stage.bloom) l,
  ]..shuffle(rng);
  final fresh = [
    for (final l in open)
      if (progress.stageOf(l) == Stage.none) l,
  ];
  final out = <Letter>[];
  for (final group in [growing, bloomed, fresh]) {
    for (final l in group) {
      if (out.length == count) return out;
      out.add(l);
    }
  }
  return out;
}
