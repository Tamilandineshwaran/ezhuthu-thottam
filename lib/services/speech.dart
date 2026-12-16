import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../data/letters.dart';
import '../data/voice_lines.dart';

enum SpeakOutcome {
  /// A recording or the phone's Tamil voice played.
  played,

  /// Sound is switched off in the grown-up area.
  muted,

  /// No recording and no Tamil voice on this phone.
  noVoice,
}

enum Sfx { chime, bloom }

/// Plays letter, word and Kutti sounds from clips bundled in the app. The
/// phone's Tamil text-to-speech voice is only a backup for a missing clip.
abstract class Speaker {
  bool soundOn = true;
  bool slow = false;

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
    try {
      final available = await _tts.isLanguageAvailable('ta-IN');
      if (available == true) {
        await _tts.setLanguage('ta-IN');
        await _tts.awaitSpeakCompletion(false);
        _ttsReady = true;
      }
    } catch (e) {
      debugPrint('Tamil voice unavailable: $e');
    }
  }

  Future<SpeakOutcome> _say(String asset, String text) async {
    if (!soundOn) return SpeakOutcome.muted;
    await _voice.stop();
    if (_ttsReady) await _tts.stop();
    if (_assets.contains('assets/$asset')) {
      await _voice.setPlaybackRate(slow ? 0.8 : 1.0);
      await _voice.play(AssetSource(asset));
      return SpeakOutcome.played;
    }
    if (_ttsReady) {
      // flutter_tts on Android: 0.5 is normal speed.
      await _tts.setSpeechRate(slow ? 0.3 : 0.42);
      await _tts.speak(text);
      return SpeakOutcome.played;
    }
    return SpeakOutcome.noVoice;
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
      _say(phraseAsset(tamil, kutti: kutti), tamil);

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
    if (asset != null && _assets.contains('assets/$asset')) {
      await _playToEnd(asset, longest);
      return SpeakOutcome.played;
    }
    if (!_ttsReady) return SpeakOutcome.noVoice;
    try {
      // A slower, higher voice sounds more like Kutti singing.
      await _tts.setSpeechRate(sing ? 0.36 : (slow ? 0.3 : 0.4));
      await _tts.setPitch(sing ? 1.35 : 1.2);
      await _tts.awaitSpeakCompletion(true);
      await _tts.speak(tamil).timeout(longest);
    } on TimeoutException {
      await _tts.stop();
    } finally {
      await _tts.awaitSpeakCompletion(false);
      await _tts.setPitch(1.0);
    }
    return SpeakOutcome.played;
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
