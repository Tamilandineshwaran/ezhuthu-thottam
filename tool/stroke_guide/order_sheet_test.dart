// Draws each letter with its tracing strokes in order: stroke 1 green,
// 2 orange, 3 blue, 4 purple, 5 pink, each with its number at the start
// and arrows showing the way. For checking stroke order by eye.
// Run: SET=base flutter test tool/stroke_guide/order_sheet_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/data/letters.dart';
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

const colors = [
  Color(0xFF1F9D55),
  Color(0xFFF08A00),
  Color(0xFF2F6BFF),
  Color(0xFF8E44D9),
  Color(0xFFE0457B),
];

void main() {
  setUpAll(_loadFonts);

  test('order sheet', () async {
    final set = Platform.environment['SET'] ?? 'base';
    final List<String> glyphs = switch (set) {
      'uyir' => [for (final l in Alphabet.uyir) l.glyph, Alphabet.aytham.glyph],
      'mei' => [for (final l in Alphabet.mei) l.glyph],
      'ka' => [for (final l in Alphabet.uyirmeiFamilies[0]) l.glyph],
      'sample' => [
          for (final f in Alphabet.uyirmeiFamilies)
            for (final v in [1, 2, 6, 10]) f[v].glyph,
        ],
      _ => [
          for (final l in Alphabet.uyir) l.glyph,
          Alphabet.aytham.glyph,
          for (final l in Alphabet.mei) l.glyph,
        ],
    };
    const cell = 260.0;
    final cols = set == 'sample' ? 8 : 6;
    final rows = (glyphs.length / cols).ceil();
    late ui.Image image;
    await TestAsyncUtils.guard(() async {
      final guides = [for (final g in glyphs) await guideFor(g)];
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(Rect.fromLTWH(0, 0, cols * cell, rows * cell),
          Paint()..color = Colors.white);
      for (var i = 0; i < glyphs.length; i++) {
        canvas.save();
        canvas.translate((i % cols) * cell, (i ~/ cols) * cell);
        canvas.drawRect(Rect.fromLTWH(4, 4, cell - 8, cell - 8),
            Paint()..color = const Color(0xFFFFFBF0));
        final g = layoutGlyph(glyphs[i], cell);
        canvas.saveLayer(Offset.zero & const Size(cell, cell),
            Paint()..color = const Color(0x30000000));
        g.painter.paint(canvas, g.offset);
        canvas.restore();
        final guide = guides[i];
        for (var s = 0; s < guide.length; s++) {
          final color = colors[s % colors.length];
          final pts = [for (final p in guide[s]) Offset(p.x * cell, p.y * cell)];
          if (pts.length < 2) continue;
          final path = Path()..moveTo(pts.first.dx, pts.first.dy);
          for (final p in pts.skip(1)) {
            path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(path, Paint()
            ..color = color
            ..strokeWidth = 3.5
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
          // Arrowheads along the way and at the end.
          var travelled = 0.0;
          var next = 34.0;
          for (var j = 1; j < pts.length; j++) {
            travelled += (pts[j] - pts[j - 1]).distance;
            final atEnd = j == pts.length - 1;
            if (travelled < next && !atEnd) continue;
            next += 46;
            final back = pts[math.max(0, j - 3)];
            final d = pts[j] - back;
            if (d.distance == 0) continue;
            final a = math.atan2(d.dy, d.dx);
            const h = 11.0;
            final tip = pts[j];
            canvas.drawPath(
              Path()
                ..moveTo(tip.dx + math.cos(a) * 3, tip.dy + math.sin(a) * 3)
                ..lineTo(tip.dx - h * math.cos(a - 0.5), tip.dy - h * math.sin(a - 0.5))
                ..lineTo(tip.dx - h * math.cos(a + 0.5), tip.dy - h * math.sin(a + 0.5))
                ..close(),
              Paint()..color = color,
            );
          }
          canvas.drawCircle(pts.first, 11, Paint()..color = color);
          final tp = TextPainter(
            text: TextSpan(
              text: '${s + 1}',
              style: const TextStyle(fontFamily: 'Baloo', fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white, height: 1),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, pts.first - Offset(tp.width / 2, tp.height / 2));
        }
        canvas.restore();
      }
      image = await recorder.endRecording().toImage((cols * cell).round(), (rows * cell).round());
    });
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('tool/stroke_guide/out/order_$set.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}
