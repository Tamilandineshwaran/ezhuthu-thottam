// Writes tool/audio_manifest.csv: every clip the app plays, with the Tamil
// it says. tool/voice/make_clips.py makes the bundled clips from this list.
// Run: flutter test tool/audio_manifest_test.dart
import 'dart:io';

import 'package:poonthottam/data/kutti_lines.dart';
import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/data/voice_lines.dart';
import 'package:flutter_test/flutter_test.dart';

String _csv(String s) {
  final flat = s.replaceAll('\n', ', ');
  return flat.contains(RegExp('[",]'))
      ? '"${flat.replaceAll('"', '""')}"'
      : flat;
}

void main() {
  test('write audio manifest', () {
    final rows = <String>['file,say_this_tamil,roman,kind'];
    void add(String asset, String tamil, String note, String kind) =>
        rows.add('assets/$asset,${_csv(tamil)},${_csv(note)},$kind');
    for (final l in Alphabet.all) {
      add(l.letterAudioAsset, l.spoken, l.roman, 'letter');
      final w = l.word;
      if (w != null) add(l.wordAudioAsset, w.tamil, l.roman, 'word');
    }
    for (final r in rhymes) {
      for (var i = 0; i < r.lines.length; i++) {
        add(r.lineAsset(i), r.lines[i], '${r.id} line ${i + 1}', 'sung');
      }
    }
    for (final t in kuttiLines()) {
      add(phraseAsset(t, kutti: true), t, 'Kutti', 'kutti');
    }
    for (final t in gameLines()) {
      add(phraseAsset(t), t, 'word game', 'game');
    }
    for (final t in sectionOnlyLines()) {
      add(phraseAsset(t), t, 'picture words', 'game');
    }
    final files = rows.skip(1).map((r) => r.split(',').first).toSet();
    expect(
      files.length,
      rows.length - 1,
      reason: 'two lines share a clip name',
    );
    File('tool/audio_manifest.csv').writeAsStringSync('${rows.join('\n')}\n');
    expect(rows.length, greaterThan(247));
  });
}
