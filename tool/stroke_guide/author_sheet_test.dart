// Draws base letters on a coordinate grid with their centre line, for
// writing stroke-order waypoints by eye.
// Run: SHEET=0 flutter test tool/stroke_guide/author_sheet_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/logic/stroke_guide.dart';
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

  await load('Baloo', ['BalooThambi2Latin-700.ttf', 'BalooThambi2Latin-800.ttf']);
  await load('BalooTamil', ['BalooThambi2Tamil-700.ttf', 'BalooThambi2Tamil-800.ttf']);
}

const List<String> baseGlyphs = [
  'அ', 'ஆ', 'இ', 'ஈ', 'உ', 'ஊ', 'எ', 'ஏ', 'ஐ', 'ஒ', 'ஓ', 'ஔ', 'ஃ',
  ...consonantBases,
];

void main() {
  setUpAll(_loadFonts);

  test('author sheet', () async {
    final sheet = int.parse(Platform.environment['SHEET'] ?? '0');
    final one = Platform.environment['ONE'];
    final text = Platform.environment['TEXT'];
    final glyphs = text != null ? [text] : one != null ? [baseGlyphs[int.parse(one)]] : baseGlyphs.skip(sheet * 6).take(6).toList();
    final cell = one != null || text != null ? 800.0 : 420.0;
    final cols = one != null || text != null ? 1 : 3;
    const n = guideGrid;
    late ui.Image image;
    await TestAsyncUtils.guard(() async {
      final masks = [for (final g in glyphs) await glyphMask(g, n)];
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final rows = (glyphs.length / cols).ceil();
      canvas.drawRect(Rect.fromLTWH(0, 0, cols * cell, rows * cell),
          Paint()..color = Colors.white);
      for (var i = 0; i < glyphs.length; i++) {
        canvas.save();
        canvas.translate((i % cols) * cell, (i ~/ cols) * cell);
        final g = layoutGlyph(glyphs[i], cell);
        canvas.saveLayer(Offset.zero & Size(cell, cell),
            Paint()..color = const Color(0x40000000));
        g.painter.paint(canvas, g.offset);
        canvas.restore();
        for (var k = 0; k <= 20; k++) {
          final major = k % 2 == 0;
          final p = Paint()
            ..color = major ? const Color(0x700000FF) : const Color(0x300000FF)
            ..strokeWidth = major ? 1.2 : 0.6;
          canvas.drawLine(Offset(k * cell / 20, 0), Offset(k * cell / 20, cell), p);
          canvas.drawLine(Offset(0, k * cell / 20), Offset(cell, k * cell / 20), p);
          if (k > 0 && k < 20) {
            final tp = TextPainter(
              text: TextSpan(text: '$k', style: const TextStyle(fontFamily: 'Baloo', fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF0000CC))),
              textDirection: TextDirection.ltr,
            )..layout();
            tp.paint(canvas, Offset(k * cell / 20 + 1, 1));
            tp.paint(canvas, Offset(1, k * cell / 20 + 1));
          }
        }
        final sk = centreLineOf(masks[i], n);
        final red = Paint()..color = const Color(0xFFE00000);
        for (var y = 0; y < n; y++) {
          for (var x = 0; x < n; x++) {
            if (sk[y * n + x]) {
              canvas.drawRect(Rect.fromLTWH(x * cell / n, y * cell / n, cell / n, cell / n), red);
            }
          }
        }
        canvas.drawRect(Rect.fromLTWH(0, 0, cell, cell),
            Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = Colors.black);
        canvas.restore();
      }
      image = await recorder.endRecording().toImage((cols * cell).round(), (rows * cell).round());
    });
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('tool/stroke_guide/out/author_${text != null ? 't${text.codeUnitAt(text.length - 1)}' : one != null ? 'g$one' : sheet}.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}
