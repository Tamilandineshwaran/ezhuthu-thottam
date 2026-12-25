import 'package:material_ui/material_ui.dart';

import 'data/letters.dart';
import 'data/pet_items.dart';
import 'data/friends.dart';
import 'logic/pet.dart';
import 'logic/progress.dart';
import 'services/progress_store.dart';
import 'services/ad_free.dart';
import 'services/ads.dart';
import 'services/entitlement.dart';
import 'services/speech.dart';

/// The one place screens read and change the child's progress.
class AppState extends ChangeNotifier {
  AppState({
    required this.progress,
    required this.speaker,
    required this.entitlement,
    this.ads = const NoAds(),
    BonusVideos? bonusVideos,
    AdFree? adFree,
    this.store,
    DateTime Function()? now,
  }) : bonusVideos = bonusVideos ?? NoBonusVideos(),
       adFree = adFree ?? AdFreeNotOnSale(),
       _now = now ?? DateTime.now {
    entitlement.addListener(notifyListeners);
    this.bonusVideos.addListener(notifyListeners);
    this.adFree.addListener(notifyListeners);
    _applySettings();
  }

  final Progress progress;
  final Speaker speaker;
  final Entitlement entitlement;

  /// The banner shown at the bottom of a few menu screens.
  final Ads ads;

  /// Short videos the child may choose to watch for a bonus flower.
  final BonusVideos bonusVideos;

  /// The one-time purchase that turns every ad off.
  final AdFree adFree;

  /// Null in tests that don't need saving.
  final ProgressStore? store;
  final DateTime Function() _now;

  DateTime get now => _now();
  Settings get settings => progress.settings;
  bool get unlocked => entitlement.unlocked;

  bool canOpen(Letter l) => l.isFree || unlocked;

  /// Returns true when a seed was planted.
  bool markSeen(Letter l) => _changed(progress.markSeen(l, now));

  /// Returns true when a sprout grew.
  bool markTraced(Letter l) => _changed(progress.markTraced(l, now));

  int startPlayRound() {
    final r = progress.startPlayRound(now);
    _changed(true);
    return r;
  }

  /// Returns true when the letter just bloomed.
  bool quizWin(Letter l, int round) =>
      _changed(progress.recordQuizWin(l, round), always: true);

  void wordWin() {
    progress.recordWordWin(now);
    _changed(true);
  }

  void quizMiss(Letter l) {
    progress.recordQuizMiss(l);
    _changed(true);
  }

  PetState get pet => progress.pet;
  int get flowersToSpend => progress.flowersToSpend;

  GetResult checkPetItem(PetItem item) => pet.check(
    item,
    toSpend: progress.flowersToSpend,
    bloomed: progress.bloomedLetters,
  );

  GetResult getPetItem(PetItem item) {
    final r = pet.get(
      item,
      toSpend: progress.flowersToSpend,
      bloomed: progress.bloomedLetters,
    );
    _changed(r == GetResult.got);
    return r;
  }

  /// True once the grown-up bought the ad-free version.
  bool get adsOff => adFree.owned;

  /// Bonus flowers left to pick up today.
  int get bonusLeft => progress.bonusLeft(now);

  /// Whether Kutti's corner offers a bonus flower now. With ads it needs a
  /// video ready to play; ad-free, the flower is simply given.
  bool get bonusOffered =>
      settings.bonusFlowers && bonusLeft > 0 && (adsOff || bonusVideos.ready);

  /// True when taking the bonus means watching a video ad first.
  bool get bonusNeedsVideo => !adsOff;

  /// Gets a video ready in the background, if one could be offered.
  void prepareBonus() {
    if (!adsOff && settings.bonusFlowers && bonusLeft > 0) {
      bonusVideos.prepare();
    }
  }

  /// Gives a bonus flower: after the video plays to the end, or straight
  /// away in the ad-free version. Returns true when a flower was added.
  Future<bool> takeBonus() async {
    if (!settings.bonusFlowers || bonusLeft == 0) return false;
    if (!adsOff && !await bonusVideos.play()) return false;
    return _changed(progress.recordBonus(now));
  }

  Friend get friend => friendsById[pet.friend] ?? friends.first;

  bool canMeet(Friend f) =>
      PetState.canMeet(f, bloomed: progress.bloomedLetters);

  /// Plays with [f] if enough letters have bloomed for it to come.
  bool chooseFriend(Friend f) {
    final ok = pet.choose(f, bloomed: progress.bloomedLetters);
    _changed(ok);
    return ok;
  }

  void toggleWear(PetItem item) {
    pet.toggleWear(item);
    _changed(true);
  }

  Letter? get nextLetter => progress.nextLetter(canOpen: canOpen);

  void updateSettings(void Function(Settings s) edit) {
    edit(progress.settings);
    _applySettings();
    _changed(true);
  }

  void resetProgress() {
    progress.reset();
    _changed(true);
  }

  /// Replaces this phone's progress with a backup's.
  void restoreProgress(Progress backup) {
    progress.restoreFrom(backup);
    _changed(true);
  }

  void _applySettings() {
    speaker.soundOn = settings.soundOn;
    speaker.slow = settings.slowVoice;
    speaker.preferPhoneVoice = !settings.appVoice;
  }

  /// Looks again for a Tamil voice on the phone, in case a grown-up has just
  /// installed or removed one, and redraws what shows it.
  Future<void> checkPhoneVoice() async {
    await speaker.checkPhoneVoice();
    notifyListeners();
  }

  bool _changed(bool result, {bool always = false}) {
    if (result || always) {
      store?.save(progress);
      notifyListeners();
    }
    return result;
  }

  @override
  void dispose() {
    entitlement.removeListener(notifyListeners);
    bonusVideos.removeListener(notifyListeners);
    adFree.removeListener(notifyListeners);
    super.dispose();
  }
}

/// Makes [AppState] available to every screen below it.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Reads the state without rebuilding when it changes.
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
