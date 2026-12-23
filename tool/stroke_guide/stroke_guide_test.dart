// Draws the tracing arrows for letters into one picture, to check by eye.
// Run: flutter test tool/stroke_guide/stroke_guide_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/ui/theme.dart';
import 'package:poonthottam/ui/trace_screen.dart';

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('assets/fonts/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  await load('Baloo', [
    'BalooThambi2Latin-700.ttf',
    'BalooThambi2Latin-800.ttf',
  ]);
  await load('BalooTamil', [
    'BalooThambi2Tamil-700.ttf',
    'BalooThambi2Tamil-800.ttf',
  ]);
}

void main() {
  setUpAll(_loadFonts);

  test('draw guides', () async {
    final which = Platform.environment['GUIDE_SET'] ?? 'base';
    final letters = switch (which) {
      'uyirmei' => Alphabet.uyirmei.take(36).toList(),
      'all' => Alphabet.all,
      _ => [...Alphabet.uyir, ...Alphabet.mei],
    };
    const cell = 200.0;
    const cols = 6;
    final rows = (letters.length / cols).ceil();
    late ui.Image image;
    await TestAsyncUtils.guard(() async {
      final guides = [for (final l in letters) await guideFor(l.glyph)];
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, cols * cell, rows * cell),
        Paint()..color = const Color(0xFFFFF8E1),
      );
      for (var i = 0; i < letters.length; i++) {
        canvas.save();
        canvas.translate((i % cols) * cell, (i ~/ cols) * cell);
        final g = layoutGlyph(letters[i].glyph, cell);
        canvas.saveLayer(
          const Offset(0, 0) & const Size(cell, cell),
          Paint()..color = const Color(0x33000000),
        );
        g.painter.paint(canvas, g.offset);
        canvas.restore();
        paintGuide(canvas, guides[i], cell);
        canvas.restore();
      }
      image = await recorder.endRecording().toImage(
        (cols * cell).round(),
        (rows * cell).round(),
      );
    });
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final out = File('tool/stroke_guide/out/$which.png')
      ..createSync(recursive: true);
    out.writeAsBytesSync(png!.buffer.asUint8List());
    expect(Palette.leaf, isNotNull);
  });
}
