import 'dart:io';

import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/data/kutti_lines.dart';
import 'package:poonthottam/data/voice_lines.dart';
import 'package:poonthottam/data/word_pool.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every line the app can say has a clip bundled in the app, so it never
/// needs the phone's own Tamil voice.
void main() {
  final wanted = <String>{
    for (final l in Alphabet.all) l.letterAudioAsset,
    for (final l in Alphabet.all)
      if (l.word != null) l.wordAudioAsset,
    for (final r in rhymes)
      for (var i = 0; i < r.lines.length; i++) r.lineAsset(i),
    for (final t in kuttiLines()) phraseAsset(t, kutti: true),
    for (final t in gameLines()) phraseAsset(t),
  };

  // Words added from the word pool on Dec 18 2026 wait for the new Tamil
  // voice; until their clips are made, the phone's own voice reads them.
  final waitingForVoice = {for (final w in wordPool) phraseAsset(w.$1)};

  test('every spoken line has a bundled clip', () {
    final missing = wanted.where(
      (a) => !File('assets/$a').existsSync() && !waitingForVoice.contains(a),
    );
    expect(missing, isEmpty);
  });

  test('only new word-pool words still wait for their clips', () {
    final waiting = wanted
        .where((a) => !File('assets/$a').existsSync())
        .toSet();
    expect(waiting.difference(waitingForVoice), isEmpty);
  });

  test('the clip list matches what the app says', () {
    final listed = File('tool/audio_manifest.csv')
        .readAsLinesSync()
        .skip(1)
        .map((r) => r.split(',').first.replaceFirst('assets/', ''))
        .toSet();
    expect(listed, wanted);
  });

  test('the clips stay small', () {
    var bytes = 0;
    for (final a in wanted) {
      final f = File('assets/$a');
      if (f.existsSync()) bytes += f.lengthSync();
    }
    expect(bytes, lessThan(12 * 1024 * 1024));
  });

  test('Kutti and the word games use different voices for one word', () {
    expect(phraseAsset('யானை'), isNot(phraseAsset('யானை', kutti: true)));
    expect(phraseKey('அ'), hasLength(8));
  });
}
