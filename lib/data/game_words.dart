/// Words for the word games: the letters' example words, Kutti's treats and
/// toys, a few more picture words, and the big word pool (word_pool.dart).
library;

import '../logic/tamil_text.dart';
import 'letters.dart';
import 'pet_items.dart';
import 'word_pool.dart';

class GameWord {
  const GameWord(this.tamil, this.roman, this.english, this.picture);

  final String tamil;
  final String roman;
  final String english;

  /// An emoji, or empty when the word has no fitting picture.
  final String picture;

  bool get hasPicture => picture.isNotEmpty;

  /// The letters of the word, as a child sees them.
  List<String> get letters => splitLetters(tamil);

  @override
  String toString() => 'GameWord($tamil)';
}

const List<GameWord> _extraWords = [
  GameWord('பூனை', 'poonai', 'cat', '🐈'),
  GameWord('யானை', 'yaanai', 'elephant', '🐘'),
  GameWord('மயில்', 'mayil', 'peacock', '🦚'),
  GameWord('கிளி', 'kiLi', 'parrot', '🦜'),
  GameWord('தவளை', 'thavaLai', 'frog', '🐸'),
  GameWord('பசு', 'pasu', 'cow', '🐄'),
  GameWord('குதிரை', 'kuthirai', 'horse', '🐎'),
  GameWord('முயல்', 'muyal', 'rabbit', '🐇'),
  GameWord('ஆமை', 'aamai', 'tortoise', '🐢'),
  GameWord('கரடி', 'karadi', 'bear', '🐻'),
  GameWord('புலி', 'puli', 'tiger', '🐅'),
  GameWord('சிங்கம்', 'singam', 'lion', '🦁'),
  GameWord('பறவை', 'paRavai', 'bird', '🐦'),
  GameWord('சூரியன்', 'sooriyan', 'sun', '☀️'),
  GameWord('நிலா', 'nilaa', 'moon', '🌙'),
  GameWord('மேகம்', 'maegam', 'cloud', '☁️'),
  GameWord('மழை', 'mazhai', 'rain', '🌧️'),
  GameWord('கடல்', 'kadal', 'sea', '🌊'),
  GameWord('வீடு', 'veedu', 'house', '🏠'),
  GameWord('பால்', 'paal', 'milk', '🥛'),
  GameWord('தக்காளி', 'thakkaaLi', 'tomato', '🍅'),
];

/// Every word with two to six letters, each word once.
final List<GameWord> gameWords = List.unmodifiable(() {
  final seen = <String>{};
  final out = <GameWord>[];
  void add(GameWord w) {
    final n = w.letters.length;
    if (n >= 2 && n <= 6 && seen.add(w.tamil)) out.add(w);
  }

  for (final l in [...Alphabet.uyir, ...Alphabet.mei]) {
    final w = l.word;
    if (w != null) add(GameWord(w.tamil, w.roman, w.meaning, w.picture));
  }
  for (final i in petItems) {
    add(GameWord(i.tamil, i.roman, i.english, i.emoji));
  }
  _extraWords.forEach(add);
  for (final (tamil, roman, english, picture) in wordPool) {
    add(GameWord(tamil, roman, english, picture));
  }
  return out;
}());
