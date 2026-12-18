/// Picture word sections: fruits, animals, vehicles and the rest, built from
/// the word pool's themes plus the app's older picture words. Everything here
/// is bundled in the app, so the sections work offline.
library;

import 'package:material_ui/material_ui.dart';

import 'game_words.dart';
import 'letters.dart';
import 'pet_items.dart';
import 'word_pool.dart';

/// How a picture moves in a section. Each one loops gently, the way the real
/// thing moves: animals walk, rabbits hop, birds flap and glide, fish swim,
/// snakes slither, fruit hangs and swings, vegetables drop and bounce.
enum PictureMotion {
  walk,
  hop,
  fly,
  swim,
  crawl,
  slither,
  drive,
  hang,
  bounce,
  sway,
  float,
  pulse,
}

class WordSection {
  const WordSection({
    required this.id,
    required this.tamil,
    required this.english,
    required this.color,
    required this.motion,
    required this.themes,
    this.extra = const [],
    this.tileIcon,
  });

  /// Stable id, also the theme name used in word_pool.txt.
  final String id;
  final String tamil;
  final String english;

  /// The section's own bright colour, for its tile and word cards.
  final Color color;

  /// How most pictures in this section move. Some words move their own way
  /// (a fish swims even among the animals), see [motionFor].
  final PictureMotion motion;

  /// Word pool themes that fill this section.
  final List<String> themes;

  /// Older picture words (letter words, Kutti's treats and friends) that
  /// belong here too, by their Tamil spelling.
  final List<String> extra;

  /// A picture for the section's tile, when its first word's is not the best.
  final String? tileIcon;

  /// The section's words, the ones with a picture first, each word once.
  List<GameWord> get words => sectionWords(this);

  /// A picture for the section's tile: its first word with a picture.
  String get icon => tileIcon ?? words.firstWhere((w) => w.hasPicture).picture;

  @override
  String toString() => 'WordSection($id)';
}

const List<WordSection> wordSections = [
  WordSection(
    id: 'animals',
    tamil: 'விலங்குகள்',
    english: 'Animals',
    color: Color(0xFFFB8500),
    motion: PictureMotion.walk,
    themes: ['animals'],
    extra: [
      'யானை', 'சிங்கம்', 'புலி', 'பூனை', 'நாய்', 'குதிரை', 'முயல்', //
      'கரடி', 'ஆமை', 'தவளை', 'அணில்', 'ஆடு', 'எலி', 'ஒட்டகம்', 'ஓநாய்',
      'மீன்',
    ],
  ),
  WordSection(
    id: 'birds',
    tamil: 'பறவைகள்',
    english: 'Birds',
    color: Color(0xFF3A86FF),
    motion: PictureMotion.fly,
    themes: ['birds'],
    extra: ['மயில்', 'கிளி', 'பறவை'],
  ),
  WordSection(
    id: 'fruits',
    tamil: 'பழங்கள்',
    english: 'Fruits',
    color: Color(0xFFE63946),
    motion: PictureMotion.hang,
    themes: ['fruits'],
  ),
  WordSection(
    id: 'vegetables',
    tamil: 'காய்கறிகள்',
    english: 'Vegetables',
    color: Color(0xFF2A9D8F),
    motion: PictureMotion.bounce,
    themes: ['vegetables'],
    extra: ['தக்காளி'],
  ),
  WordSection(
    id: 'small creatures',
    tamil: 'பூச்சிகள்',
    english: 'Bugs',
    color: Color(0xFF6A994E),
    motion: PictureMotion.crawl,
    themes: ['small creatures'],
    extra: ['பூச்சி', 'தேள்'],
  ),
  WordSection(
    id: 'vehicles',
    tamil: 'வாகனங்கள்',
    english: 'Vehicles',
    color: Color(0xFF8338EC),
    motion: PictureMotion.drive,
    themes: ['vehicles'],
    extra: ['கார்', 'கப்பல்', 'சக்கரம்'],
  ),
  WordSection(
    id: 'food',
    tamil: 'உணவுகள்',
    english: 'Food',
    color: Color(0xFFF4A261),
    motion: PictureMotion.pulse,
    themes: ['food'],
    extra: ['பால்', 'உப்பு', 'கூழ்', 'கற்கண்டு'],
    tileIcon: '🍚',
  ),
  WordSection(
    id: 'nature',
    tamil: 'இயற்கை',
    english: 'Nature',
    color: Color(0xFF40916C),
    motion: PictureMotion.sway,
    themes: ['nature'],
    extra: [
      'சூரியன்', 'நிலா', 'மேகம்', 'மழை', 'கடல்', 'மரம்', 'இலை', 'பூ', //
      'செவ்வானம்', 'சங்கு',
    ],
  ),
  WordSection(
    id: 'body',
    tamil: 'உடல்',
    english: 'My body',
    color: Color(0xFFFF8FAB),
    motion: PictureMotion.pulse,
    themes: ['body'],
    extra: ['கண்', 'பல்'],
  ),
  WordSection(
    id: 'family and people',
    tamil: 'குடும்பம்',
    english: 'Family',
    color: Color(0xFFEF476F),
    motion: PictureMotion.pulse,
    themes: ['family and people'],
    extra: ['ஔவையார்'],
    tileIcon: '👩',
  ),
  WordSection(
    id: 'home',
    tamil: 'வீடு',
    english: 'At home',
    color: Color(0xFFB5838D),
    motion: PictureMotion.pulse,
    themes: ['home'],
    extra: ['வீடு', 'ஏணி', 'ஊசி', 'கண்ணாடி'],
  ),
  WordSection(
    id: 'clothes and jewels',
    tamil: 'உடைகள்',
    english: 'Clothes',
    color: Color(0xFFC77DFF),
    motion: PictureMotion.sway,
    themes: ['clothes and jewels'],
    extra: ['தொப்பி', 'கிரீடம்'],
  ),
  WordSection(
    id: 'school and play',
    tamil: 'விளையாட்டு',
    english: 'School and play',
    color: Color(0xFF00B4D8),
    motion: PictureMotion.bounce,
    themes: ['school and play'],
    extra: ['புத்தகம்', 'பந்து', 'பட்டம்', 'பலூன்', 'மேளம்'],
  ),
  WordSection(
    id: 'places',
    tamil: 'இடங்கள்',
    english: 'Places',
    color: Color(0xFF577590),
    motion: PictureMotion.float,
    themes: ['places'],
  ),
  WordSection(
    id: 'colours shapes numbers time',
    tamil: 'நிறங்கள், எண்கள்',
    english: 'Colours and numbers',
    color: Color(0xFFFFB703),
    motion: PictureMotion.pulse,
    themes: ['colours shapes numbers time'],
    extra: ['ஐந்து', 'மஞ்சள்'],
  ),
  WordSection(
    id: 'festivals and culture',
    tamil: 'விழாக்கள்',
    english: 'Festivals',
    color: Color(0xFFD62828),
    motion: PictureMotion.sway,
    themes: ['festivals and culture'],
  ),
  WordSection(
    id: 'everyday things',
    tamil: 'பொருள்கள்',
    english: 'Things',
    color: Color(0xFF6D597A),
    motion: PictureMotion.float,
    themes: ['everyday things'],
  ),
  WordSection(
    id: 'doing words',
    tamil: 'செயல்கள்',
    english: 'Doing words',
    color: Color(0xFF06D6A0),
    motion: PictureMotion.bounce,
    themes: ['doing words'],
  ),
  WordSection(
    id: 'feelings and manners',
    tamil: 'உணர்வுகள்',
    english: 'Feelings',
    color: Color(0xFFFF6B6B),
    motion: PictureMotion.pulse,
    themes: ['feelings and manners'],
  ),
  WordSection(
    id: 'describing words',
    tamil: 'எப்படி?',
    english: 'Describing words',
    color: Color(0xFF118AB2),
    motion: PictureMotion.float,
    themes: ['describing words'],
  ),
];

/// Every picture word the app knows, by its Tamil spelling, including one
/// letter words such as ஈ that the word games leave out.
final Map<String, GameWord> _known = () {
  final out = <String, GameWord>{};
  void add(GameWord w) => out.putIfAbsent(w.tamil, () => w);
  gameWords.forEach(add);
  for (final l in Alphabet.all) {
    final w = l.word;
    if (w != null) add(GameWord(w.tamil, w.roman, w.meaning, w.picture));
  }
  for (final i in petItems) {
    add(GameWord(i.tamil, i.roman, i.english, i.emoji));
  }
  for (final (tamil, roman, english, picture) in wordPool) {
    add(GameWord(tamil, roman, english, picture));
  }
  return out;
}();

final Map<String, List<GameWord>> _cache = {};

/// The words of [s]: older picture words first (they are the best known),
/// then the pool words, pictures before plain cards, each word once.
List<GameWord> sectionWords(WordSection s) => _cache.putIfAbsent(s.id, () {
  final seen = <String>{};
  final all = <GameWord>[];
  for (final t in [
    ...s.extra,
    for (final th in s.themes) ...?wordPoolThemes[th],
  ]) {
    final w = _known[t];
    if (w != null && seen.add(t)) all.add(w);
  }
  return List.unmodifiable([
    ...all.where((w) => w.hasPicture),
    ...all.where((w) => !w.hasPicture),
  ]);
});

/// Every Tamil line the sections say: each section's name and its words.
List<String> sectionLines() => {
  for (final s in wordSections) ...[s.tamil, for (final w in s.words) w.tamil],
}.toList();

const Set<String> _swimmers = {
  'fish', 'whale', 'shark', 'dolphin', 'crab', 'prawn', 'squid', //
  'seahorse', 'otter', 'crocodile', 'oyster shell', 'conch shell',
  'hippopotamus', 'duck', 'swan',
};
const Set<String> _crawlers = {
  'snail', 'lizard', 'garden lizard', 'ant', //
  'spider', 'beetle', 'scorpion', 'tortoise', 'insect', 'caterpillar',
};
const Set<String> _fliers = {
  'bee', 'mosquito', 'fly', 'butterfly', 'dragonfly', 'firefly', //
  'bat (animal)', 'bird', 'kite', 'balloon', 'aeroplane', 'helicopter',
  'feather', 'wing',
};
const Set<String> _walkers = {
  'hen', 'rooster', 'chick', 'baby chick', 'penguin', 'ostrich', 'turkey', //
  'peacock', 'quail', 'goose',
};
const Set<String> _hoppers = {
  'rabbit', 'frog', 'kangaroo', 'grasshopper', 'sparrow', 'squirrel', //
  'toad',
};
const Set<String> _slitherers = {'snake', 'worm', 'earthworm', 'eel'};
const Set<String> _still = {'egg', 'nest', 'beehive', 'spider web', 'honey'};
const Set<String> _floaters = {
  'boat', 'small boat', 'catamaran', 'ship', 'cloud', 'moon', 'star', //
};

/// How [w]'s picture moves inside [s].
PictureMotion motionFor(GameWord w, WordSection s) {
  final e = w.english;
  if (_swimmers.contains(e)) return PictureMotion.swim;
  if (_crawlers.contains(e)) return PictureMotion.crawl;
  if (_fliers.contains(e)) return PictureMotion.fly;
  if (_floaters.contains(e)) return PictureMotion.float;
  if (_slitherers.contains(e)) return PictureMotion.slither;
  if (_hoppers.contains(e)) return PictureMotion.hop;
  if (_walkers.contains(e)) return PictureMotion.walk;
  if (_still.contains(e)) return PictureMotion.pulse;
  return s.motion;
}
