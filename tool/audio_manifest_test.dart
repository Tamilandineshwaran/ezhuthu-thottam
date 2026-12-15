// Writes tool/audio_manifest.csv: every clip a voice artist should record.
// Run: flutter test tool/audio_manifest_test.dart
import 'dart:io';

import 'package:poonthottam/data/kutti_lines.dart';
import 'package:poonthottam/data/letters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('write audio manifest', () {
    final rows = <String>['file,say_this_tamil,roman,kind'];
    for (final l in Alphabet.all) {
      rows.add('assets/${l.letterAudioAsset},${l.spoken},${l.roman},letter');
      final w = l.word;
      if (w != null) rows.add('assets/${l.wordAudioAsset},${w.tamil},${l.roman},word');
    }
    for (final r in rhymes) {
      for (var i = 0; i < r.lines.length; i++) {
        rows.add('assets/${r.lineAsset(i)},${r.lines[i]},${r.id} line ${i + 1},sung');
      }
    }
    File('tool/audio_manifest.csv').writeAsStringSync('${rows.join('\n')}\n');
    expect(rows.length, greaterThan(247));
  });
}
