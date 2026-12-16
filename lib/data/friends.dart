/// The animal friends a child can play with in the pet corner. Kutti is
/// there from the start; the others come as more letters bloom, so practice
/// is what brings new friends. All are original designs drawn in code.
library;

class Friend {
  const Friend({
    required this.id,
    required this.name,
    required this.roman,
    required this.animal,
    required this.animalTamil,
    required this.emoji,
    this.bloomsNeeded = 0,
  });

  final String id;

  /// The friend's own name, in Tamil.
  final String name;
  final String roman;

  /// What kind of animal it is, in English and Tamil.
  final String animal;
  final String animalTamil;
  final String emoji;

  /// Letters that must have bloomed before this friend comes to play.
  final int bloomsNeeded;

  /// What the friend says when the child arrives.
  String get hello => 'வணக்கம்! நான் $name.';
}

const List<Friend> friends = [
  Friend(
    id: 'kutti',
    name: 'குட்டி',
    roman: 'Kutti',
    animal: 'baby elephant',
    animalTamil: 'யானைக் குட்டி',
    emoji: '🐘',
  ),
  Friend(
    id: 'chinnu',
    name: 'சின்னு',
    roman: 'Chinnu',
    animal: 'squirrel',
    animalTamil: 'அணில்',
    emoji: '🐿️',
    bloomsNeeded: 3,
  ),
  Friend(
    id: 'pachai',
    name: 'பச்சை',
    roman: 'Pachai',
    animal: 'parrot',
    animalTamil: 'கிளி',
    emoji: '🦜',
    bloomsNeeded: 8,
  ),
  Friend(
    id: 'mayilu',
    name: 'மயிலு',
    roman: 'Mayilu',
    animal: 'peacock chick',
    animalTamil: 'மயில் குஞ்சு',
    emoji: '🦚',
    bloomsNeeded: 15,
  ),
];

final Map<String, Friend> friendsById = {for (final f in friends) f.id: f};
