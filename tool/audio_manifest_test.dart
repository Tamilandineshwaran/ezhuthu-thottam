// Writes tool/audio_manifest.csv: every clip a voice artist should record.
// Run: flutter test tool/audio_manifest_test.dart
import 'dart:io';

import 'package:ezhuthu_thottam/data/letters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('write audio manifest', () {
    final rows = <String>['file,say_this_tamil,roman,kind'];
    for (final l in Alphabet.all) {
      rows.add('assets/${l.letterAudioAsset},${l.spoken},${l.roman},letter');
      final w = l.word;
      if (w != null) rows.add('assets/${l.wordAudioAsset},${w.tamil},${l.roman},word');
    }
    File('tool/audio_manifest.csv').writeAsStringSync('${rows.join('\n')}\n');
    expect(rows.length, greaterThan(247));
  });
}
