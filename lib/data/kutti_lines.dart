/// What Kutti recites and sings. Every line is a classic that is free to use:
/// Avvaiyar's Aathichoodi, Thiruvalluvar's Thirukkural, Bharathiyar's poems,
/// old proverbs and traditional nursery rhymes. Film dialogues are left out
/// because they belong to the studios and actors.
library;

class Saying {
  const Saying(this.tamil, this.english, this.source);

  final String tamil;

  /// What it means, in words a young child and a parent can share.
  final String english;

  /// Where it comes from, in Tamil and English.
  final String source;
}

const String _aathichoodi = 'ஆத்திசூடி · Avvaiyar';
const String _puthiya = 'புதிய ஆத்திசூடி · Bharathiyar';
const String _kural = 'திருக்குறள் · Thiruvalluvar';
const String _proverb = 'பழமொழி · Proverb';

const List<Saying> sayings = [
  Saying('அறம் செய விரும்பு', 'Love to do good things.', _aathichoodi),
  Saying('ஆறுவது சினம்', 'Let your anger cool down.', _aathichoodi),
  Saying('இயல்வது கரவேல்', "Don't hide what you can share.", _aathichoodi),
  Saying('ஈவது விலக்கேல்', "Don't stop anyone from giving.", _aathichoodi),
  Saying('உடையது விளம்பேல்', "Don't show off what you have.", _aathichoodi),
  Saying('ஊக்கமது கைவிடேல்', 'Never stop trying.', _aathichoodi),
  Saying('எண் எழுத்து இகழேல்', 'Respect numbers and letters.', _aathichoodi),
  Saying('ஐயம் இட்டு உண்', 'Share your food, then eat.', _aathichoodi),
  Saying('ஒப்புரவு ஒழுகு', 'Get along well with everyone.', _aathichoodi),
  Saying('ஓதுவது ஒழியேல்', 'Never stop learning.', _aathichoodi),
  Saying('ஔவியம் பேசேல்', "Don't say jealous things.", _aathichoodi),
  Saying('அச்சம் தவிர்', "Don't be afraid.", _puthiya),
  Saying('உடலினை உறுதிசெய்', 'Make your body strong.', _puthiya),
  Saying('ஏறுபோல் நட', 'Walk tall and brave.', _puthiya),
  Saying('ஒற்றுமை வலிமையாம்', 'Together we are strong.', _puthiya),
  Saying(
    'அகர முதல எழுத்தெல்லாம் ஆதி\nபகவன் முதற்றே உலகு',
    'All letters begin with அ, and the world begins with God.',
    _kural,
  ),
  Saying(
    'கற்க கசடறக் கற்பவை கற்றபின்\nநிற்க அதற்குத் தக',
    'Learn well, then live by what you learn.',
    _kural,
  ),
  Saying('சிறு துளி பெரு வெள்ளம்', 'Little drops make a big flood.', _proverb),
  Saying(
    'கற்றது கைமண் அளவு\nகல்லாதது உலகளவு',
    'What we know is a handful of sand. What we can still learn is as big '
        'as the world.',
    _proverb,
  ),
  Saying('காலம் பொன் போன்றது', 'Time is precious, like gold.', _proverb),
  Saying(
    'யாதும் ஊரே யாவரும் கேளிர்',
    'Every place is home, and everyone is family.',
    'புறநானூறு · Kaniyan Poongundranar',
  ),
];

class Rhyme {
  const Rhyme({
    required this.id,
    required this.title,
    required this.english,
    required this.emoji,
    required this.lines,
    this.bloomsNeeded = 0,
  });

  final String id;
  final String title;
  final String english;
  final String emoji;
  final List<String> lines;

  /// Letters that must have bloomed before Kutti learns this song.
  final int bloomsNeeded;

  /// A recording of one sung line, used instead of the phone voice when it
  /// exists.
  String lineAsset(int i) =>
      'audio/rhymes/${id}_${(i + 1).toString().padLeft(2, '0')}.ogg';
}

const List<Rhyme> rhymes = [
  Rhyme(
    id: 'nila',
    title: 'நிலா நிலா ஓடி வா',
    english: 'Moon, moon, come running',
    emoji: '🌙',
    lines: [
      'நிலா நிலா ஓடி வா',
      'நில்லாமல் ஓடி வா',
      'மலை மேலே ஏறி வா',
      'மல்லிகைப் பூ கொண்டு வா',
    ],
  ),
  Rhyme(
    id: 'kai_veesu',
    title: 'கை வீசம்மா கை வீசு',
    english: 'Swing your arms',
    emoji: '👋',
    lines: [
      'கை வீசம்மா கை வீசு',
      'கடைக்குப் போகலாம் கை வீசு',
      'மிட்டாய் வாங்கலாம் கை வீசு',
      'மெதுவாய்த் தின்னலாம் கை வீசு',
      'சொக்காய் வாங்கலாம் கை வீசு',
      'சொகுசாய்ப் போடலாம் கை வீசு',
    ],
  ),
  Rhyme(
    id: 'dosai',
    title: 'தோசை அம்மா தோசை',
    english: 'Dosa, mother, dosa',
    emoji: '🥞',
    bloomsNeeded: 5,
    lines: [
      'தோசை அம்மா தோசை',
      'அம்மா சுட்ட தோசை',
      'அரிசி மாவும் உளுந்து மாவும்',
      'கலந்து சுட்ட தோசை',
      'அப்பாவுக்கு நாலு',
      'அம்மாவுக்கு மூணு',
      'அண்ணனுக்கு ரெண்டு',
      'பாப்பாவுக்கு ஒண்ணு',
    ],
  ),
  Rhyme(
    id: 'odi_vilayadu',
    title: 'ஓடி விளையாடு பாப்பா',
    english: 'Run and play, little one (Bharathiyar)',
    emoji: '🏃',
    bloomsNeeded: 10,
    lines: [
      'ஓடி விளையாடு பாப்பா',
      'நீ ஓய்ந்திருக்கலாகாது பாப்பா',
      'கூடி விளையாடு பாப்பா',
      'ஒரு குழந்தையை வையாதே பாப்பா',
      'சின்னஞ்சிறு குருவி போலே',
      'நீ திரிந்து பறந்துவா பாப்பா',
      'வண்ணப் பறவைகளைக் கண்டு',
      'நீ மனதில் மகிழ்ச்சி கொள்ளு பாப்பா',
    ],
  ),
];
