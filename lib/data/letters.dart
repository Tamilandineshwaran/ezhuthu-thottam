/// The 247 letters of the Tamil alphabet, in the order Tamil schools teach them.
///
/// Every uyirmei letter is built from its consonant base plus a vowel sign, so
/// the 216 combined letters can never drift out of step with the 12 vowels and
/// 18 consonants.
library;

enum Bed { uyir, mei, aytham, uyirmei }

class ExampleWord {
  const ExampleWord(this.tamil, this.roman, this.meaning, this.picture);

  final String tamil;
  final String roman;
  final String meaning;

  /// A picture for the word. Version 1.0 uses the phone's emoji.
  final String picture;
}

class Letter {
  const Letter({
    required this.id,
    required this.glyph,
    required this.roman,
    required this.bed,
    required this.spoken,
    this.family = -1,
    this.vowel = -1,
    this.word,
  });

  /// Stable id, also the audio file name, e.g. `uyir_01`, `uyirmei_01_02`.
  final String id;
  final String glyph;
  final String roman;
  final Bed bed;

  /// Consonant index (0 to 17) for mei and uyirmei letters, otherwise -1.
  final int family;

  /// Vowel index (0 to 11) for uyir and uyirmei letters, otherwise -1.
  final int vowel;

  /// Text handed to the phone's Tamil voice when no recording exists.
  final String spoken;
  final ExampleWord? word;

  /// Letters a child can open without the subscription: every vowel and
  /// consonant, the aytham, and the first uyirmei family (க).
  bool get isFree => bed != Bed.uyirmei || family == 0;

  String get letterAudioAsset => 'audio/letters/$id.ogg';
  String get wordAudioAsset => 'audio/words/$id.ogg';

  @override
  String toString() => 'Letter($id $glyph)';
}

const String pulli = '்';

const List<String> _uyirGlyphs = [
  'அ', 'ஆ', 'இ', 'ஈ', 'உ', 'ஊ', 'எ', 'ஏ', 'ஐ', 'ஒ', 'ஓ', 'ஔ', //
];

const List<String> _uyirRoman = [
  'a', 'aa', 'i', 'ee', 'u', 'oo', 'e', 'ae', 'ai', 'o', 'oa', 'au', //
];

/// Vowel signs that join a consonant base, in the same order as the vowels.
/// Index 0 (அ) adds no sign. ொ ோ ௌ use their single precomposed code points.
const List<String> vowelSigns = [
  '', 'ா', 'ி', 'ீ', 'ு', 'ூ', //
  'ெ', 'ே', 'ை', 'ொ', 'ோ', 'ௌ',
];

/// Consonant bases without the pulli.
const List<String> consonantBases = [
  'க', 'ங', 'ச', 'ஞ', 'ட', 'ண', 'த', 'ந', 'ப', //
  'ம', 'ய', 'ர', 'ல', 'வ', 'ழ', 'ள', 'ற', 'ன',
];

const List<String> _consonantRoman = [
  'k', 'ng', 'ch', 'nj', 't', 'N', 'th', 'n', 'p', //
  'm', 'y', 'r', 'l', 'v', 'zh', 'L', 'R', 'n',
];

/// How children say each mei letter aloud ("ik", "ing" ...).
const List<String> _meiSaid = [
  'ik', 'ing', 'ich', 'inj', 'it', 'iN', 'ith', 'inth', 'ip', //
  'im', 'iy', 'ir', 'il', 'iv', 'izh', 'iL', 'iR', 'in',
];

/// Uyir words start with their vowel.
const List<ExampleWord> _uyirWords = [
  ExampleWord('அணில்', 'aNil', 'squirrel', '🐿️'),
  ExampleWord('ஆடு', 'aadu', 'goat', '🐐'),
  ExampleWord('இலை', 'ilai', 'leaf', '🍃'),
  ExampleWord('ஈ', 'ee', 'fly', '🪰'),
  ExampleWord('உப்பு', 'uppu', 'salt', '🧂'),
  ExampleWord('ஊசி', 'oosi', 'needle', '🪡'),
  ExampleWord('எலி', 'eli', 'rat', '🐀'),
  ExampleWord('ஏணி', 'aeNi', 'ladder', '🪜'),
  ExampleWord('ஐந்து', 'ainthu', 'five', '🖐️'),
  ExampleWord('ஒட்டகம்', 'ottagam', 'camel', '🐫'),
  ExampleWord('ஓநாய்', 'oanaai', 'wolf', '🐺'),
  ExampleWord('ஔவையார்', 'auvaiyaar', 'the poet Avvaiyar', '👵'),
];

/// Mei words contain their consonant with the pulli.
const List<ExampleWord> _meiWords = [
  ExampleWord('சக்கரம்', 'chakkaram', 'wheel', '🛞'),
  ExampleWord('சங்கு', 'sangu', 'conch shell', '🐚'),
  ExampleWord('பூச்சி', 'poochi', 'insect', '🐞'),
  ExampleWord('மஞ்சள்', 'manjaL', 'turmeric', '🟡'),
  ExampleWord('பட்டம்', 'pattam', 'kite', '🪁'),
  ExampleWord('கண்', 'kaN', 'eye', '👁️'),
  ExampleWord('புத்தகம்', 'puththagam', 'book', '📖'),
  ExampleWord('பந்து', 'panthu', 'ball', '⚽'),
  ExampleWord('கப்பல்', 'kappal', 'ship', '🚢'),
  ExampleWord('மரம்', 'maram', 'tree', '🌳'),
  ExampleWord('நாய்', 'naai', 'dog', '🐕'),
  ExampleWord('தேர்', 'thaer', 'temple chariot', '🛕'),
  ExampleWord('பல்', 'pal', 'tooth', '🦷'),
  ExampleWord('செவ்வானம்', 'sevvaanam', 'red evening sky', '🌅'),
  ExampleWord('கூழ்', 'koozh', 'porridge', '🥣'),
  ExampleWord('தேள்', 'thaeL', 'scorpion', '🦂'),
  ExampleWord('கற்கண்டு', 'kaRkaNdu', 'rock sugar', '🍬'),
  ExampleWord('மீன்', 'meen', 'fish', '🐟'),
];

String _two(int n) => (n + 1).toString().padLeft(2, '0');

class Alphabet {
  Alphabet._();

  static final List<Letter> uyir = List.unmodifiable([
    for (var i = 0; i < 12; i++)
      Letter(
        id: 'uyir_${_two(i)}',
        glyph: _uyirGlyphs[i],
        roman: _uyirRoman[i],
        bed: Bed.uyir,
        vowel: i,
        spoken: _uyirGlyphs[i],
        word: _uyirWords[i],
      ),
  ]);

  static final List<Letter> mei = List.unmodifiable([
    for (var c = 0; c < 18; c++)
      Letter(
        id: 'mei_${_two(c)}',
        glyph: consonantBases[c] + pulli,
        roman: _meiSaid[c],
        bed: Bed.mei,
        family: c,
        // Children say mei letters with a leading இ, e.g. "இக்".
        spoken: 'இ${consonantBases[c]}$pulli',
        word: _meiWords[c],
      ),
  ]);

  static const Letter aytham = Letter(
    id: 'aytham',
    glyph: 'ஃ',
    roman: 'akh',
    bed: Bed.aytham,
    spoken: 'ஆய்த எழுத்து',
  );

  /// 18 families of 12 letters each.
  static final List<List<Letter>> uyirmeiFamilies = List.unmodifiable([
    for (var c = 0; c < 18; c++)
      List<Letter>.unmodifiable([
        for (var v = 0; v < 12; v++)
          Letter(
            id: 'uyirmei_${_two(c)}_${_two(v)}',
            glyph: consonantBases[c] + vowelSigns[v],
            roman: _consonantRoman[c] + _uyirRoman[v],
            bed: Bed.uyirmei,
            family: c,
            vowel: v,
            spoken: consonantBases[c] + vowelSigns[v],
          ),
      ]),
  ]);

  static final List<Letter> uyirmei = List.unmodifiable(
    uyirmeiFamilies.expand((f) => f),
  );

  /// Every letter in teaching order: uyir, mei, aytham, uyirmei by family.
  static final List<Letter> all = List.unmodifiable([
    ...uyir,
    ...mei,
    aytham,
    ...uyirmei,
  ]);

  static final Map<String, Letter> byId = {for (final l in all) l.id: l};

  static List<Letter> ofBed(Bed bed) => switch (bed) {
    Bed.uyir => uyir,
    Bed.mei => mei,
    Bed.aytham => const [aytham],
    Bed.uyirmei => uyirmei,
  };

  /// The mei letter (with pulli) for a family, used in "க் + அ = க".
  static Letter meiOf(int family) => mei[family];
  static Letter uyirOf(int vowel) => uyir[vowel];
}

String bedTamilName(Bed bed) => switch (bed) {
  Bed.uyir => 'உயிர்',
  Bed.mei => 'மெய்',
  Bed.aytham => 'ஆய்தம்',
  Bed.uyirmei => 'உயிர்மெய்',
};

String bedEnglishName(Bed bed) => switch (bed) {
  Bed.uyir => 'Vowels',
  Bed.mei => 'Consonants',
  Bed.aytham => 'Aytham',
  Bed.uyirmei => 'Combined letters',
};
