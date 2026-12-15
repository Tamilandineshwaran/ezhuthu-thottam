/// Things a child can get for Kutti, the garden's baby elephant, with the
/// flowers they grow by practising letters.
enum PetItemKind { treat, toy, outfit }

class PetItem {
  const PetItem({
    required this.id,
    required this.kind,
    required this.tamil,
    required this.roman,
    required this.english,
    required this.emoji,
    required this.price,
    this.bloomsNeeded = 0,
  });

  final String id;
  final PetItemKind kind;

  /// The item's Tamil word, said aloud whenever Kutti gets or uses it.
  final String tamil;
  final String roman;
  final String english;
  final String emoji;

  /// Flowers it costs, once.
  final int price;

  /// Letters that must have bloomed before it can be got.
  final int bloomsNeeded;

  /// The first letter of the Tamil word, so the child links it to a letter.
  String get firstLetter => _firstCluster(tamil);
}

/// Every item, cheapest first in each kind. All of them together cost less
/// than the flowers the free letters can grow, so nothing needs a purchase.
const List<PetItem> petItems = [
  PetItem(
    id: 'banana',
    kind: PetItemKind.treat,
    tamil: 'வாழைப்பழம்',
    roman: 'vaazhaippazham',
    english: 'banana',
    emoji: '🍌',
    price: 5,
  ),
  PetItem(
    id: 'mango',
    kind: PetItemKind.treat,
    tamil: 'மாம்பழம்',
    roman: 'maampazham',
    english: 'mango',
    emoji: '🥭',
    price: 10,
  ),
  PetItem(
    id: 'coconut',
    kind: PetItemKind.treat,
    tamil: 'தேங்காய்',
    roman: 'thaengaai',
    english: 'coconut',
    emoji: '🥥',
    price: 15,
    bloomsNeeded: 3,
  ),
  PetItem(
    id: 'watermelon',
    kind: PetItemKind.treat,
    tamil: 'தர்பூசணி',
    roman: 'tharpoosaNi',
    english: 'watermelon',
    emoji: '🍉',
    price: 20,
    bloomsNeeded: 6,
  ),
  PetItem(
    id: 'ball',
    kind: PetItemKind.toy,
    tamil: 'பந்து',
    roman: 'pandhu',
    english: 'ball',
    emoji: '⚽',
    price: 10,
  ),
  PetItem(
    id: 'balloon',
    kind: PetItemKind.toy,
    tamil: 'பலூன்',
    roman: 'baloon',
    english: 'balloon',
    emoji: '🎈',
    price: 15,
    bloomsNeeded: 2,
  ),
  PetItem(
    id: 'kite',
    kind: PetItemKind.toy,
    tamil: 'பட்டம்',
    roman: 'pattam',
    english: 'kite',
    emoji: '🪁',
    price: 20,
    bloomsNeeded: 5,
  ),
  PetItem(
    id: 'drum',
    kind: PetItemKind.toy,
    tamil: 'மேளம்',
    roman: 'maeLam',
    english: 'drum',
    emoji: '🥁',
    price: 25,
    bloomsNeeded: 8,
  ),
  PetItem(
    id: 'flower',
    kind: PetItemKind.outfit,
    tamil: 'பூ',
    roman: 'poo',
    english: 'flower',
    emoji: '🌼',
    price: 10,
  ),
  PetItem(
    id: 'cap',
    kind: PetItemKind.outfit,
    tamil: 'தொப்பி',
    roman: 'thoppi',
    english: 'cap',
    emoji: '🧢',
    price: 20,
    bloomsNeeded: 4,
  ),
  PetItem(
    id: 'glasses',
    kind: PetItemKind.outfit,
    tamil: 'கண்ணாடி',
    roman: 'kaNNaadi',
    english: 'glasses',
    emoji: '🕶️',
    price: 25,
    bloomsNeeded: 7,
  ),
  PetItem(
    id: 'crown',
    kind: PetItemKind.outfit,
    tamil: 'கிரீடம்',
    roman: 'kireedam',
    english: 'crown',
    emoji: '👑',
    price: 40,
    bloomsNeeded: 12,
  ),
];

final Map<String, PetItem> petItemsById = {for (final i in petItems) i.id: i};

List<PetItem> petItemsOf(PetItemKind kind) => [
  for (final i in petItems)
    if (i.kind == kind) i,
];

/// What Kutti says. Short Tamil a young child can repeat.
abstract final class KuttiSays {
  static const String hello = 'வணக்கம்! நான் குட்டி.';
  static const String thanks = 'நன்றி!';
  static const String yummy = 'சூப்பர்!';
  static const String tickle = 'கிச்சு கிச்சு!';
  static const String laugh = 'ஹா ஹா!';
  static const String wake = 'வணக்கம்!';
}

/// The first letter of [word]: a base letter with any vowel sign or pulli
/// that belongs to it.
String _firstCluster(String word) {
  final runes = word.runes.toList();
  if (runes.isEmpty) return '';
  var end = 1;
  while (end < runes.length && _isCombining(runes[end])) {
    end++;
  }
  return String.fromCharCodes(runes.take(end));
}

// Tamil vowel signs (0x0BBE to 0x0BCD) and the length mark (0x0BD7).
bool _isCombining(int r) => (r >= 0x0BBE && r <= 0x0BCD) || r == 0x0BD7;
