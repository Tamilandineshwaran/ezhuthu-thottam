import 'dart:math';

import '../data/game_words.dart';
import '../data/letters.dart';
import 'quiz.dart';
import 'tamil_text.dart';

const int wordsPerRound = 5;

/// Words with [min] to [max] letters, shuffled, [count] of them.
List<GameWord> pickWords(
  Random rng, {
  int count = wordsPerRound,
  int min = 2,
  int max = 5,
  bool Function(GameWord)? where,
}) {
  final pool = [
    for (final w in gameWords)
      if (w.letters.length >= min &&
          w.letters.length <= max &&
          (where?.call(w) ?? true))
        w,
  ]..shuffle(rng);
  return pool.take(count).toList();
}

/// A word whose letters are shuffled; the child taps them back in order.
class ScramblePuzzle {
  ScramblePuzzle(this.word, this.letters, this.order);

  final GameWord word;

  /// The word's letters in reading order.
  final List<String> letters;

  /// The tiles as shown: indexes into [letters], never in reading order.
  final List<int> order;

  /// Whether tapping tile [tile] is right when [placed] letters are in place.
  /// A letter that appears twice can go in either place.
  bool fits(int tile, int placed) =>
      placed < letters.length && letters[order[tile]] == letters[placed];
}

ScramblePuzzle makeScramble(GameWord word, Random rng) {
  final letters = word.letters;
  final order = List<int>.generate(letters.length, (i) => i);
  final straight = letters.join();
  // Shuffle until the tiles no longer spell the word, when that is possible.
  for (var tries = 0; tries < 20; tries++) {
    order.shuffle(rng);
    if ([for (final i in order) letters[i]].join() != straight) break;
  }
  return ScramblePuzzle(word, letters, List.unmodifiable(order));
}

/// A word with one letter missing and three letters to choose from.
class BlankPuzzle {
  BlankPuzzle(this.word, this.letters, this.blank, this.answer, this.choices);

  final GameWord word;
  final List<String> letters;

  /// Which letter is missing.
  final int blank;
  final Letter answer;
  final List<Letter> choices;
}

/// Returns null when no letter of [word] can be asked about.
BlankPuzzle? makeBlank(
  GameWord word,
  Random rng, {
  required bool Function(Letter) canOpen,
}) {
  final letters = word.letters;
  final spots = [
    for (var i = 0; i < letters.length; i++)
      if (letterOfGlyph(letters[i]) case final l? when canOpen(l)) i,
  ]..shuffle(rng);
  for (final spot in spots) {
    final answer = letterOfGlyph(letters[spot])!;
    // A wrong choice must not spell another game word.
    final pool = [
      for (final l in distractorPool(answer, canOpen))
        if (!_isWord(letters, spot, l.glyph)) l,
    ]..shuffle(rng);
    if (pool.length < choicesPerQuestion - 1) continue;
    final choices = [answer, ...pool.take(choicesPerQuestion - 1)]
      ..shuffle(rng);
    return BlankPuzzle(word, letters, spot, answer, List.unmodifiable(choices));
  }
  return null;
}

final Set<String> _allWords = {for (final w in gameWords) w.tamil};

bool _isWord(List<String> letters, int spot, String glyph) =>
    _allWords.contains(
      [for (var i = 0; i < letters.length; i++) i == spot ? glyph : letters[i]]
          .join(),
    );
