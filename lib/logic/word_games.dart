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

/// Words that can be mixed up: not ones like மாமா, whose letters are all
/// the same.
bool canScramble(GameWord w) => w.letters.toSet().length > 1;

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

  BlankPlace get place => placeOf(blank, letters.length);
}

/// Where a blank sits in a word.
enum BlankPlace { start, middle, end }

BlankPlace placeOf(int spot, int length) => spot == 0
    ? BlankPlace.start
    : spot == length - 1
    ? BlankPlace.end
    : BlankPlace.middle;

/// Returns null when no letter of [word] can be asked about (or none in
/// [only], when it is given). Without [only], a letter inside the word is
/// asked before the last letter, which is often just a pulli letter.
BlankPuzzle? makeBlank(
  GameWord word,
  Random rng, {
  required bool Function(Letter) canOpen,
  BlankPlace? only,
}) {
  final letters = word.letters;
  final spots = [
    for (var i = 0; i < letters.length; i++)
      if (letterOfGlyph(letters[i]) case final l? when canOpen(l))
        if (only == null || placeOf(i, letters.length) == only) i,
  ]..shuffle(rng);
  // Inside letters first, the last letter only when nothing else works.
  final last = letters.length - 1;
  spots.sort((a, b) => (a == last ? 1 : 0) - (b == last ? 1 : 0));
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

/// Where the blanks of one round sit: spread over the word, and at most one
/// at the end of a word.
const List<BlankPlace> _roundPlaces = [
  BlankPlace.start,
  BlankPlace.middle,
  BlankPlace.end,
  BlankPlace.start,
  BlankPlace.middle,
];

/// One round of fill-in-the-blank puzzles, each a different word, with the
/// missing letters at the start, in the middle and at the end of words.
List<BlankPuzzle> makeBlankRound(
  Random rng, {
  required bool Function(Letter) canOpen,
  int count = wordsPerRound,
}) {
  final words = pickWords(rng, count: gameWords.length, max: 6);
  final places = [
    for (var i = 0; i < count; i++) _roundPlaces[i % _roundPlaces.length],
  ]..shuffle(rng);
  final out = <BlankPuzzle>[];
  final used = <String>{};
  BlankPuzzle? find(BlankPlace? place) {
    for (final w in words) {
      if (used.contains(w.tamil)) continue;
      final p = makeBlank(w, rng, canOpen: canOpen, only: place);
      if (p == null) continue;
      if (place == null && p.place == BlankPlace.end) continue;
      return p;
    }
    return null;
  }

  for (final place in places) {
    final p = find(place) ?? find(null);
    if (p == null) continue;
    used.add(p.word.tamil);
    out.add(p);
  }
  return out;
}

final Set<String> _allWords = {for (final w in gameWords) w.tamil};

bool _isWord(List<String> letters, int spot, String glyph) =>
    _allWords.contains(
      [for (var i = 0; i < letters.length; i++) i == spot ? glyph : letters[i]]
          .join(),
    );
