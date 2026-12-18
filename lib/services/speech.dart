import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../data/letters.dart';
import '../data/voice_lines.dart';
import 'tamil_voice.dart';

enum SpeakOutcome {
  /// A recording or the phone's Tamil voice played.
  played,

  /// Sound is switched off in the grown-up area.
  muted,

  /// No recording and no Tamil voice on this phone.
  noVoice,
}

enum Sfx { chime, bloom }

/// Says letters, words and Kutti's lines. When the phone has its own Tamil
/// text-to-speech voice that works offline, that voice speaks first and the
/// clips bundled in the app are the backup. On a phone without one, the
/// bundled clips speak, and any other Tamil voice on the phone only fills in
/// a line that has no clip.
abstract class Speaker {
  bool soundOn = true;
  bool slow = false;

  /// Use the phone's Tamil voice first when it has one that works offline.
  /// A grown-up can turn this off to hear the app's own voice instead.
  bool preferPhoneVoice = true;

  /// The phone's Tamil voice that works offline, or null when it has none.
  TtsVoice? get phoneVoice => null;

  /// Whether the phone's voice is the one speaking first right now.
  bool get usingPhoneVoice => preferPhoneVoice && phoneVoice != null;

  /// Looks again for a Tamil voice on the phone, for example after a grown-up
  /// has installed one.
  Future<void> checkPhoneVoice() async {}

  Future<SpeakOutcome> letter(Letter l);
  Future<SpeakOutcome> word(Letter l);

  /// Says a short Tamil line from the app's own lists (see voice_lines.dart),
  /// using its bundled clip.
  Future<SpeakOutcome> phrase(String tamil, {bool kutti = false});

  /// Says or sings one line and finishes when the line has been heard. A
  /// recording at [asset] is played when the app has one.
  Future<SpeakOutcome> line(String tamil, {String? asset, bool sing = false});

  /// Starts or stops the soft tune that plays while Kutti sings.
  Future<void> music(bool on);

  /// Stops every voice and the tune.
  Future<void> stop();

  Future<void> effect(Sfx s);
}

class DeviceSpeaker extends Speaker {
  DeviceSpeaker({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final AudioPlayer _voice = AudioPlayer(playerId: 'voice');
  final AudioPlayer _sfx = AudioPlayer(playerId: 'sfx');
  final AudioPlayer _music = AudioPlayer(playerId: 'music');
  final FlutterTts _tts = FlutterTts();
  Set<String> _assets = const {};
  bool _ttsReady = false;
  TtsVoice? _phoneVoice;

  Future<void> init() async {
    try {
      // On Android each player asks for audio focus by default, and a player
      // that loses focus is paused. The tune, the effects and the voice play
      // together, so none of them may take focus from the others.
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
      );
    } catch (e) {
      debugPrint('Audio context unavailable: $e');
    }
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
      _assets = manifest.listAssets().toSet();
    } catch (e) {
      debugPrint('Asset list unavailable: $e');
    }
    await checkPhoneVoice();
  }

  @override
  TtsVoice? get phoneVoice => _phoneVoice;

  @override
  Future<void> checkPhoneVoice() async {
    try {
      final found = await findTamilVoice(_tts);
      _phoneVoice = found.offline;
      _ttsReady = found.canSpeak;
      if (_ttsReady) await _tts.awaitSpeakCompletion(false);
    } catch (e) {
      debugPrint('Tamil voice unavailable: $e');
      _phoneVoice = null;
      _ttsReady = false;
    }
  }

  List<VoiceSource> _order(String? asset) => voiceOrder(
    preferPhone: preferPhoneVoice,
    phoneOffline: _phoneVoice != null,
    phoneCanSpeak: _ttsReady,
    hasClip: asset != null && _assets.contains('assets/$asset'),
  );

  Future<SpeakOutcome> _say(
    String asset,
    String text, {
    bool kutti = false,
  }) async {
    if (!soundOn) return SpeakOutcome.muted;
    await _voice.stop();
    if (_ttsReady) await _tts.stop();
    for (final source in _order(asset)) {
      switch (source) {
        case VoiceSource.clip:
          await _voice.setPlaybackRate(slow ? 0.8 : 1.0);
          await _voice.play(AssetSource(asset));
          return SpeakOutcome.played;
        case VoiceSource.phone:
          if (await _speakOnPhone(text, kutti: kutti)) {
            return SpeakOutcome.played;
          }
      }
    }
    return SpeakOutcome.noVoice;
  }

  /// Says [text] with the phone's voice without waiting for it to finish.
  /// Returns false when the phone would not speak, so a clip can play.
  Future<bool> _speakOnPhone(String text, {bool kutti = false}) async {
    try {
      // flutter_tts on Android: 0.5 is normal speed.
      await _tts.setSpeechRate(slow ? 0.3 : 0.42);
      // Kutti's clips are a little higher than the other lines.
      await _tts.setPitch(kutti ? 1.2 : 1.0);
      final result = await _tts.speak(text);
      return result == 1 || result == true;
    } catch (e) {
      debugPrint('Phone voice failed: $e');
      return false;
    }
  }

  @override
  Future<SpeakOutcome> letter(Letter l) => _say(l.letterAudioAsset, l.spoken);

  @override
  Future<SpeakOutcome> word(Letter l) {
    final w = l.word;
    if (w == null) return letter(l);
    return _say(l.wordAudioAsset, w.tamil);
  }

  @override
  Future<SpeakOutcome> phrase(String tamil, {bool kutti = false}) =>
      _say(phraseAsset(tamil, kutti: kutti), tamil, kutti: kutti);

  @override
  Future<SpeakOutcome> line(
    String tamil, {
    String? asset,
    bool sing = false,
  }) async {
    if (!soundOn) return SpeakOutcome.muted;
    await _voice.stop();
    if (_ttsReady) await _tts.stop();
    const longest = Duration(seconds: 20);
    for (final source in _order(asset)) {
      switch (source) {
        case VoiceSource.clip:
          await _playToEnd(asset!, longest);
          return SpeakOutcome.played;
        case VoiceSource.phone:
          if (await _speakLineOnPhone(tamil, sing: sing, longest: longest)) {
            return SpeakOutcome.played;
          }
      }
    }
    return SpeakOutcome.noVoice;
  }

  /// Says or sings one line with the phone's voice and returns when it has
  /// been heard. Returns false when the phone would not speak.
  Future<bool> _speakLineOnPhone(
    String tamil, {
    required bool sing,
    required Duration longest,
  }) async {
    try {
      // A slower, higher voice sounds more like Kutti singing.
      await _tts.setSpeechRate(sing ? 0.36 : (slow ? 0.3 : 0.4));
      await _tts.setPitch(sing ? 1.35 : 1.2);
      await _tts.awaitSpeakCompletion(true);
      final result = await _tts.speak(tamil).timeout(longest);
      return result == 1 || result == true;
    } on TimeoutException {
      await _tts.stop();
      return true;
    } catch (e) {
      debugPrint('Phone voice failed: $e');
      return false;
    } finally {
      await _tts.awaitSpeakCompletion(false);
      await _tts.setPitch(1.0);
    }
  }

  /// Plays a clip and returns when it has finished, was stopped, or has run
  /// a moment past its own length, whichever comes first.
  Future<void> _playToEnd(String asset, Duration longest) async {
    final ended = Completer<void>();
    var started = false;
    final subs = [
      _voice.onPlayerComplete.listen((_) {
        if (!ended.isCompleted) ended.complete();
      }),
      _voice.onPlayerStateChanged.listen((s) {
        // A stop from before this clip began can still arrive late.
        if (s == PlayerState.playing) started = true;
        if (started && s == PlayerState.stopped && !ended.isCompleted) {
          ended.complete();
        }
      }),
    ];
    try {
      await _voice.setPlaybackRate(1.0);
      await _voice.play(AssetSource(asset));
      final length = await _voice.getDuration();
      final limit = length == null
          ? longest
          : length + const Duration(milliseconds: 1500);
      await ended.future.timeout(limit, onTimeout: () {});
    } finally {
      for (final s in subs) {
        await s.cancel();
      }
    }
  }

  @override
  Future<void> music(bool on) async {
    if (!on || !soundOn) {
      await _music.stop();
      return;
    }
    await _music.setReleaseMode(ReleaseMode.loop);
    await _music.play(AssetSource('audio/sfx/tune.wav'), volume: 0.2);
  }

  @override
  Future<void> stop() async {
    await _voice.stop();
    await _music.stop();
    if (_ttsReady) await _tts.stop();
  }

  @override
  Future<void> effect(Sfx s) async {
    if (!soundOn) return;
    final file = switch (s) {
      Sfx.chime => 'audio/sfx/chime.wav',
      Sfx.bloom => 'audio/sfx/bloom.wav',
    };
    await _sfx.play(AssetSource(file), volume: 0.6);
  }
}

/// What the phone's speech engine offers for Tamil.
typedef TamilVoiceCheck = ({TtsVoice? offline, bool canSpeak});

/// Asks the phone's speech engine for a Tamil voice. When one works offline
/// it is chosen as the voice to speak with ([TamilVoiceCheck.offline]).
/// [TamilVoiceCheck.canSpeak] is true when the phone can say Tamil at all,
/// even with a voice that needs the internet.
Future<TamilVoiceCheck> findTamilVoice(FlutterTts tts) async {
  final available = await tts.isLanguageAvailable('ta-IN');
  Object? voices;
  try {
    voices = await tts.getVoices;
  } catch (e) {
    debugPrint('Voice list unavailable: $e');
  }
  var offline = pickOfflineTamilVoice(voices is List ? voices : null);
  if (offline != null) {
    final set = await tts.setVoice(offline.toSetVoice());
    if (set != 1 && set != true) offline = null;
  }
  if (offline == null && available == true) await tts.setLanguage('ta-IN');
  return (offline: offline, canSpeak: offline != null || available == true);
}
