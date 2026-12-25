import '../data/friends.dart';
import '../data/pet_items.dart';

enum GetResult { got, alreadyHave, needsBlooms, needsFlowers }

/// What the child has got for Kutti. Kept with the rest of their progress.
class PetState {
  PetState({
    this.spent = 0,
    Set<String>? owned,
    this.wearing,
    this.friend = 'kutti',
  }) : owned = owned ?? {};

  /// Flowers spent so far. The garden keeps every flower it grew; this only
  /// counts down what is left to spend.
  int spent;
  final Set<String> owned;

  /// Id of the outfit Kutti has on, if any.
  String? wearing;

  /// Id of the friend the child is playing with.
  String friend;

  bool has(PetItem i) => owned.contains(i.id);

  /// Whether [f] has come to play: it needs [bloomed] letters in full flower.
  static bool canMeet(Friend f, {required int bloomed}) =>
      bloomed >= f.bloomsNeeded;

  /// Plays with [f] if it has come; returns whether it switched.
  bool choose(Friend f, {required int bloomed}) {
    if (!canMeet(f, bloomed: bloomed)) return false;
    friend = f.id;
    return true;
  }

  /// Why [item] can or can't be got right now.
  GetResult check(PetItem item, {required int toSpend, required int bloomed}) {
    if (has(item)) return GetResult.alreadyHave;
    if (bloomed < item.bloomsNeeded) return GetResult.needsBlooms;
    if (toSpend < item.price) return GetResult.needsFlowers;
    return GetResult.got;
  }

  /// Gets [item] if the child can. An outfit goes straight on.
  GetResult get(PetItem item, {required int toSpend, required int bloomed}) {
    final r = check(item, toSpend: toSpend, bloomed: bloomed);
    if (r != GetResult.got) return r;
    spent += item.price;
    owned.add(item.id);
    if (item.kind == PetItemKind.outfit) wearing = item.id;
    return r;
  }

  /// Puts an owned outfit on, or takes it off if Kutti already has it on.
  void toggleWear(PetItem item) {
    if (item.kind != PetItemKind.outfit || !has(item)) return;
    wearing = wearing == item.id ? null : item.id;
  }

  void reset() {
    spent = 0;
    owned.clear();
    wearing = null;
    friend = 'kutti';
  }

  void restoreFrom(PetState other) {
    reset();
    spent = other.spent;
    owned.addAll(other.owned);
    wearing = other.wearing;
    friend = other.friend;
  }

  bool get isEmpty =>
      spent == 0 && owned.isEmpty && wearing == null && friend == 'kutti';

  Map<String, Object?> toJson() => {
    'spent': spent,
    'owned': owned.toList()..sort(),
    'wear': ?wearing,
    if (friend != 'kutti') 'with': friend,
  };

  /// Unknown items and bad values are dropped, never a crash.
  static PetState fromJson(Map<String, Object?>? j) {
    if (j == null) return PetState();
    final rawOwned = j['owned'];
    final owned = <String>{
      if (rawOwned is List)
        for (final o in rawOwned)
          if (o is String && petItemsById.containsKey(o)) o,
    };
    final wear = j['wear'];
    final withId = j['with'];
    return PetState(
      friend: withId is String && friendsById.containsKey(withId)
          ? withId
          : 'kutti',
      spent: j['spent'] is int && (j['spent'] as int) > 0
          ? j['spent'] as int
          : 0,
      owned: owned,
      wearing: wear is String && owned.contains(wear) ? wear : null,
    );
  }
}
