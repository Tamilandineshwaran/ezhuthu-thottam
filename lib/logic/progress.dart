import '../data/letters.dart';
import 'pet.dart';

enum Stage { none, seed, sprout, bloom }

/// Quiz wins in this many separate play rounds make a letter bloom.
const int winsToBloom = 2;

class LetterProgress {
  LetterProgress({
    this.seen = false,
    this.traced = false,
    this.quizWins = 0,
    this.lastWinRound,
    this.misses = 0,
  });

  bool seen;
  bool traced;
  int quizWins;
  int? lastWinRound;
  int misses;

  Stage get stage {
    if (quizWins >= winsToBloom) return Stage.bloom;
    if (traced) return Stage.sprout;
    if (seen) return Stage.seed;
    return Stage.none;
  }

  /// Seed 1, sprout 2, bloom 3, earned once each.
  int get flowers =>
      (seen ? 1 : 0) + (traced ? 2 : 0) + (quizWins >= winsToBloom ? 3 : 0);

  bool get isEmpty =>
      !seen && !traced && quizWins == 0 && misses == 0 && lastWinRound == null;

  Map<String, Object?> toJson() => {
    if (seen) 's': 1,
    if (traced) 't': 1,
    if (quizWins > 0) 'w': quizWins,
    'r': ?lastWinRound,
    if (misses > 0) 'm': misses,
  };

  static LetterProgress fromJson(Map<String, Object?> j) => LetterProgress(
    seen: j['s'] == 1,
    traced: j['t'] == 1,
    quizWins: _int(j['w']),
    lastWinRound: j['r'] is int ? j['r'] as int : null,
    misses: _int(j['m']),
  );
}

int _int(Object? v) => v is int && v > 0 ? v : 0;

class Settings {
  Settings({
    this.soundOn = true,
    this.slowVoice = false,
    this.leftHanded = false,
    this.appVoice = false,
    this.bonusFlowers = true,
  });

  bool soundOn;
  bool slowVoice;
  bool leftHanded;

  /// True when a grown-up chose the app's own voice over the phone's Tamil
  /// voice. Off by default: the phone's voice speaks when it has one.
  bool appVoice;

  /// Lets the child pick up a few bonus flowers a day in Kutti's corner. A
  /// grown-up can turn this off.
  bool bonusFlowers;

  Map<String, Object?> toJson() => {
    'sound': soundOn,
    'slow': slowVoice,
    'left': leftHanded,
    'appvoice': appVoice,
    if (!bonusFlowers) 'bonus': false,
  };

  static Settings fromJson(Map<String, Object?>? j) => Settings(
    soundOn: j?['sound'] != false,
    slowVoice: j?['slow'] == true,
    leftHanded: j?['left'] == true,
    appVoice: j?['appvoice'] == true,
    bonusFlowers: j?['bonus'] != false,
  );
}

/// Everything the app remembers about one child. Kept only on the phone.
class Progress {
  Progress({
    Map<String, LetterProgress>? letters,
    Set<String>? practiceDays,
    this.playRounds = 0,
    this.wordWins = 0,
    this.bonusTotal = 0,
    this.bonusDay,
    this.bonusToday = 0,
    Settings? settings,
    PetState? pet,
  }) : letters = letters ?? {},
       practiceDays = practiceDays ?? {},
       settings = settings ?? Settings(),
       pet = pet ?? PetState();

  static const int schemaVersion = 1;
  static const int keepDays = 60;

  /// Bonus flowers a child can pick up in one day.
  static const int bonusPerDay = 3;

  final Map<String, LetterProgress> letters;
  final Set<String> practiceDays;
  int playRounds;

  /// Words solved in the word games. Each one is a bonus flower for Kutti.
  int wordWins;

  /// Bonus flowers picked up in Kutti's corner, all time.
  int bonusTotal;

  /// The day [bonusToday] counts, as [dayKey].
  String? bonusDay;
  int bonusToday;

  final Settings settings;
  final PetState pet;

  LetterProgress of(Letter l) => letters[l.id] ?? LetterProgress();
  LetterProgress _edit(Letter l) =>
      letters.putIfAbsent(l.id, LetterProgress.new);

  Stage stageOf(Letter l) => of(l).stage;

  int get totalFlowers => letters.values.fold(0, (sum, p) => sum + p.flowers);

  /// Flowers grown, plus bonus flowers from word games, not yet spent on
  /// Kutti.
  int get flowersToSpend {
    final left = totalFlowers + wordWins + bonusTotal - pet.spent;
    return left < 0 ? 0 : left;
  }

  int get bloomedLetters =>
      letters.values.where((p) => p.stage == Stage.bloom).length;

  /// Returns true when this was the first time (a seed was planted).
  bool markSeen(Letter l, DateTime now) {
    _touch(now);
    final p = _edit(l);
    if (p.seen) return false;
    p.seen = true;
    return true;
  }

  /// Returns true when this was the first pass (a sprout grew).
  bool markTraced(Letter l, DateTime now) {
    _touch(now);
    final p = _edit(l);
    p.seen = true;
    if (p.traced) return false;
    p.traced = true;
    return true;
  }

  /// Starts a new play round and returns its number.
  int startPlayRound(DateTime now) {
    _touch(now);
    return ++playRounds;
  }

  /// Counts at most one win per letter per round. Returns true when the
  /// letter just bloomed.
  bool recordQuizWin(Letter l, int round) {
    final p = _edit(l);
    if (p.lastWinRound == round) return false;
    final before = p.stage;
    p.lastWinRound = round;
    p.quizWins++;
    return before != Stage.bloom && p.stage == Stage.bloom;
  }

  void recordQuizMiss(Letter l) => _edit(l).misses++;

  /// A word solved in a word game: one bonus flower.
  void recordWordWin(DateTime now) {
    _touch(now);
    wordWins++;
  }

  /// Bonus flowers the child may still pick up on [now]'s day.
  int bonusLeft(DateTime now) {
    final used = bonusDay == dayKey(now) ? bonusToday : 0;
    final left = bonusPerDay - used;
    return left < 0 ? 0 : left;
  }

  /// Adds one bonus flower. Returns false when today's are used up.
  bool recordBonus(DateTime now) {
    if (bonusLeft(now) == 0) return false;
    final today = dayKey(now);
    if (bonusDay != today) {
      bonusDay = today;
      bonusToday = 0;
    }
    bonusToday++;
    bonusTotal++;
    return true;
  }

  /// The first letter in teaching order that the child may open and has not
  /// bloomed yet, or null when everything open has bloomed.
  Letter? nextLetter({required bool Function(Letter) canOpen}) {
    for (final l in Alphabet.all) {
      if (canOpen(l) && stageOf(l) != Stage.bloom) return l;
    }
    return null;
  }

  /// Letters missed most in quizzes, most missed first.
  List<Letter> needsPractice({int max = 6}) {
    final missed =
        letters.entries
            .where((e) => e.value.misses > 0 && Alphabet.byId[e.key] != null)
            .toList()
          ..sort((a, b) => b.value.misses.compareTo(a.value.misses));
    return [for (final e in missed.take(max)) Alphabet.byId[e.key]!];
  }

  ({int seen, int traced, int bloomed, int total}) countsFor(Bed bed) {
    final ls = Alphabet.ofBed(bed);
    var seen = 0, traced = 0, bloomed = 0;
    for (final l in ls) {
      final p = of(l);
      if (p.seen) seen++;
      if (p.traced) traced++;
      if (p.stage == Stage.bloom) bloomed++;
    }
    return (seen: seen, traced: traced, bloomed: bloomed, total: ls.length);
  }

  /// Days practised in the [days] days ending on [today].
  int daysPractised(DateTime today, {int days = 14}) {
    var n = 0;
    for (var i = 0; i < days; i++) {
      if (practiceDays.contains(dayKey(today.subtract(Duration(days: i))))) {
        n++;
      }
    }
    return n;
  }

  void reset() {
    letters.clear();
    practiceDays.clear();
    playRounds = 0;
    wordWins = 0;
    bonusTotal = 0;
    bonusDay = null;
    bonusToday = 0;
    pet.reset();
  }

  /// Takes over everything the child did in [other]. This phone's settings
  /// stay as they are.
  void restoreFrom(Progress other) {
    reset();
    letters.addAll(other.letters);
    practiceDays.addAll(other.practiceDays);
    playRounds = other.playRounds;
    wordWins = other.wordWins;
    bonusTotal = other.bonusTotal;
    bonusDay = other.bonusDay;
    bonusToday = other.bonusToday;
    pet.restoreFrom(other.pet);
  }

  void _touch(DateTime now) {
    practiceDays.add(dayKey(now));
    if (practiceDays.length > keepDays) {
      final sorted = practiceDays.toList()..sort();
      practiceDays.removeAll(sorted.take(practiceDays.length - keepDays));
    }
  }

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Map<String, Object?> toJson() => {
    'v': schemaVersion,
    'letters': {
      for (final e in letters.entries)
        if (!e.value.isEmpty) e.key: e.value.toJson(),
    },
    'days': practiceDays.toList()..sort(),
    'rounds': playRounds,
    if (wordWins > 0) 'words': wordWins,
    if (bonusTotal > 0) 'bonus': bonusTotal,
    if (bonusDay != null && bonusToday > 0)
      'bonusDay': {'d': bonusDay, 'n': bonusToday},
    'settings': settings.toJson(),
    if (!pet.isEmpty) 'pet': pet.toJson(),
  };

  /// Reads saved progress. Unknown letter ids and bad values are dropped
  /// rather than crashing, so an old or damaged file never blocks the child.
  static Progress fromJson(Map<String, Object?> j) {
    final rawLetters = j['letters'];
    final letters = <String, LetterProgress>{};
    if (rawLetters is Map) {
      for (final e in rawLetters.entries) {
        if (e.key is String &&
            Alphabet.byId.containsKey(e.key) &&
            e.value is Map) {
          letters[e.key as String] = LetterProgress.fromJson(
            Map<String, Object?>.from(e.value as Map),
          );
        }
      }
    }
    final rawDays = j['days'];
    final rawSettings = j['settings'];
    final rawPet = j['pet'];
    final rawBonusDay = j['bonusDay'];
    final bonusDay = rawBonusDay is Map && rawBonusDay['d'] is String
        ? rawBonusDay['d'] as String
        : null;
    return Progress(
      letters: letters,
      practiceDays: {
        if (rawDays is List)
          for (final d in rawDays)
            if (d is String) d,
      },
      playRounds: j['rounds'] is int ? j['rounds'] as int : 0,
      wordWins: _int(j['words']),
      bonusTotal: _int(j['bonus']),
      bonusDay: bonusDay,
      bonusToday: bonusDay == null || rawBonusDay is! Map
          ? 0
          : _int(rawBonusDay['n']),
      settings: Settings.fromJson(
        rawSettings is Map ? Map<String, Object?>.from(rawSettings) : null,
      ),
      pet: PetState.fromJson(
        rawPet is Map ? Map<String, Object?>.from(rawPet) : null,
      ),
    );
  }
}
