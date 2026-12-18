import 'package:poonthottam/app_state.dart';
import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/logic/progress.dart';
import 'package:poonthottam/services/ad_free.dart';
import 'package:poonthottam/services/ads.dart';
import 'package:poonthottam/services/entitlement.dart';
import 'package:poonthottam/services/speech.dart';
import 'package:poonthottam/services/tamil_voice.dart';
import 'package:poonthottam/ui/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Records what the app asked to say, so tests can find the right answer.
class RecordingSpeaker extends Speaker {
  final List<String> said = [];
  Letter? lastLetter;
  final SpeakOutcome outcome;

  RecordingSpeaker({this.outcome = SpeakOutcome.played, this.phone});

  /// The phone's offline Tamil voice in this test, or null for none.
  TtsVoice? phone;
  int voiceChecks = 0;

  @override
  TtsVoice? get phoneVoice => phone;

  @override
  Future<void> checkPhoneVoice() async => voiceChecks++;

  @override
  Future<SpeakOutcome> letter(Letter l) async {
    lastLetter = l;
    said.add('letter:${l.id}');
    return soundOn ? outcome : SpeakOutcome.muted;
  }

  @override
  Future<SpeakOutcome> word(Letter l) async {
    lastLetter = l;
    said.add('word:${l.id}');
    return soundOn ? outcome : SpeakOutcome.muted;
  }

  @override
  Future<SpeakOutcome> phrase(String tamil, {bool kutti = false}) async {
    said.add('phrase:$tamil');
    return soundOn ? outcome : SpeakOutcome.muted;
  }

  @override
  Future<SpeakOutcome> line(
    String tamil, {
    String? asset,
    bool sing = false,
  }) async {
    said.add('${sing ? 'sing' : 'line'}:$tamil');
    return soundOn ? outcome : SpeakOutcome.muted;
  }

  @override
  Future<void> music(bool on) async => said.add('music:${on ? 'on' : 'off'}');

  @override
  Future<void> stop() async => said.add('stop');

  @override
  Future<void> effect(Sfx s) async => said.add('sfx:${s.name}');
}

class FixedEntitlement extends ChangeNotifier implements Entitlement {
  FixedEntitlement(this._unlocked);

  bool _unlocked;

  @override
  bool get unlocked => _unlocked;

  set unlocked(bool v) {
    _unlocked = v;
    notifyListeners();
  }
}

/// Bonus videos that play at once and finish or not as the test says.
class FakeBonusVideos extends ChangeNotifier implements BonusVideos {
  FakeBonusVideos({this.isReady = true, this.finish = true});

  bool isReady;
  bool finish;
  int prepared = 0;
  int plays = 0;

  @override
  bool get ready => isReady;

  @override
  void prepare() => prepared++;

  @override
  Future<bool> play() async {
    plays++;
    return finish;
  }
}

/// An ad-free purchase the test controls.
class FakeAdFree extends ChangeNotifier implements AdFree {
  FakeAdFree({
    bool owned = false,
    this.state = StoreState.ready,
    this.price = '₹149',
  }) : _owned = owned; // ignore: prefer_initializing_formals

  bool _owned;
  @override
  StoreState state;
  @override
  String? price;
  @override
  bool busy = false;
  @override
  String? note;
  int buys = 0;
  int restores = 0;

  @override
  bool get owned => _owned;

  set owned(bool v) {
    _owned = v;
    notifyListeners();
  }

  @override
  Future<void> buy() async => buys++;

  @override
  Future<void> restore() async => restores++;
}

AppState makeState({
  Progress? progress,
  bool unlocked = false,
  RecordingSpeaker? speaker,
  DateTime Function()? now,
  Ads ads = const NoAds(),
  BonusVideos? bonusVideos,
  AdFree? adFree,
}) => AppState(
  progress: progress ?? Progress(),
  speaker: speaker ?? RecordingSpeaker(),
  entitlement: FixedEntitlement(unlocked),
  ads: ads,
  bonusVideos: bonusVideos,
  adFree: adFree,
  now: now ?? () => DateTime(2026, 12, 15, 18),
);

Widget wrap(AppState state, Widget home) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: home,
  ),
);

/// A phone-sized screen.
void phoneSize(WidgetTester tester, {Size size = const Size(412, 915)}) {
  tester.view.physicalSize = size * 2.625;
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}
