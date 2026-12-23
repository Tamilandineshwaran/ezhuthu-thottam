// Measures how the trace check treats scribbles and good traces on every letter.
// Run: flutter test tool/trace_eval/trace_eval_test.dart
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/logic/trace_scorer.dart';
import 'package:poonthottam/ui/trace_screen.dart';

import '../../test/trace_helpers.dart';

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

Future<Uint8List> mask(void Function(Canvas canvas, double side) draw) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  draw(canvas, traceGrid.toDouble());
  final image = await recorder.endRecording().toImage(traceGrid, traceGrid);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  final rgba = bytes!.buffer.asUint8List();
  final alpha = Uint8List(traceGrid * traceGrid);
  for (var i = 0; i < alpha.length; i++) {
    alpha[i] = rgba[i * 4 + 3];
  }
  return alpha;
}

Rect boxOf(Uint8List guide) {
  final n = traceGrid;
  var minX = n, minY = n, maxX = 0, maxY = 0;
  for (var i = 0; i < n * n; i++) {
    if (guide[i] > 40) {
      final x = i % n, y = i ~/ n;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
  }
  return Rect.fromLTRB(minX / n, minY / n, (maxX + 1) / n, (maxY + 1) / n);
}

class Stat {
  int pass = 0;
  final cov = <double>[],
      stray = <double>[],
      fill = <double>[],
      align = <double>[],
      ratio = <double>[];
  void add(TraceScore s) {
    if (s.passed) pass++;
    align.add(s.alignment);
    ratio.add(s.inkRatio);
    cov.add(s.coverage);
    stray.add(s.stray);
    fill.add(s.fill);
  }

  String q(List<double> v) {
    v.sort();
    String f(double p) => v[((v.length - 1) * p).round()].toStringAsFixed(2);
    return '${f(0)}/${f(0.05)}/${f(0.5)}/${f(0.95)}/${f(1)}';
  }

  @override
  String toString() =>
      'pass $pass  cov ${q(cov)}  stray ${q(stray)}  fill ${q(fill)}  align ${q(align)}  ink ${q(ratio)}';
}

TraceScore scoreOf(
  Uint8List guide,
  Uint8List ink,
  List<List<Offset>> strokes,
) => scoreTrace(
  guide: guide,
  ink: ink,
  size: traceGrid,
  inkWidthCells: inkWidth * traceGrid,
  strokes: [
    for (final s in strokes)
      [for (final p in s) (p.dx * traceGrid, p.dy * traceGrid)],
  ],
);

void main() {
  setUpAll(_loadFonts);

  test('evaluate', () async {
    final stats = <String, Stat>{};
    final rnd = Random(7);
    for (final l in Alphabet.all) {
      final guide = await mask((c, side) {
        final g = layoutGlyph(l.glyph, side);
        g.painter.paint(c, g.offset);
      });
      final box = boxOf(guide);
      final sk = skeletonOf(guide, traceGrid);
      final scribbles = <String, List<List<Offset>>>{
        'pad h0.06': zigzagOver(
          const Rect.fromLTRB(0.02, 0.02, 0.98, 0.98),
          0.06,
        ),
        'pad h0.10': zigzagOver(
          const Rect.fromLTRB(0.02, 0.02, 0.98, 0.98),
          0.10,
        ),
        'pad v0.08': zigzagOver(
          const Rect.fromLTRB(0.02, 0.02, 0.98, 0.98),
          0.08,
          vertical: true,
        ),
        'box h0.05': zigzagOver(box, 0.05),
        'box h0.07': zigzagOver(box, 0.07),
        'box h0.09': zigzagOver(box, 0.09),
        'box h0.12': zigzagOver(box, 0.12),
        'box v0.07': zigzagOver(box, 0.07, vertical: true),
        'box v0.10': zigzagOver(box, 0.10, vertical: true),
        'random 12 swipes': [
          [
            for (var k = 0; k < 13; k++)
              Offset(
                box.left + rnd.nextDouble() * box.width,
                box.top + rnd.nextDouble() * box.height,
              ),
          ],
        ],
        'random 25 swipes': [
          [
            for (var k = 0; k < 26; k++)
              Offset(
                box.left + rnd.nextDouble() * box.width,
                box.top + rnd.nextDouble() * box.height,
              ),
          ],
        ],
      };
      for (final e in scribbles.entries) {
        final ink = await mask((c, side) => paintInk(c, e.value, side));
        final sc = scoreOf(guide, ink, e.value);
        stats.putIfAbsent(e.key, Stat.new).add(sc);
        if (sc.passed && Platform.environment['VERBOSE'] != null) {
          // ignore: avoid_print
          print(
            'SCRIBBLE PASSED ${e.key} ${l.id} ${l.glyph} $sc ink ${sc.inkRatio.toStringAsFixed(2)}',
          );
        }
      }
      final chains = chainsOf(sk, traceGrid);
      final goods = <String, List<List<Offset>>>{
        'trace exact': strokesAlong(chains, traceGrid),
        'trace wobble2': strokesAlong(chains, traceGrid, wobble: 2),
        'trace wobble3 off2': strokesAlong(
          chains,
          traceGrid,
          wobble: 3,
          offset: 2,
        ),
        'trace twice wobble2': strokesAlong(
          chains,
          traceGrid,
          wobble: 2,
          times: 2,
        ),
        'trace half': strokesAlong(chains, traceGrid, share: 0.5),
      };
      for (final e in goods.entries) {
        final ink = await mask((c, side) => paintInk(c, e.value, side));
        final s = scoreOf(guide, ink, e.value);
        stats.putIfAbsent(e.key, Stat.new).add(s);
        if (!s.passed &&
            !e.key.contains('half') &&
            Platform.environment['VERBOSE'] != null) {
          // ignore: avoid_print
          print('FAIL ${e.key} ${l.id} ${l.glyph} $s');
        }
      }
    }
    // ignore: avoid_print
    print('247 letters; quantiles min/5%/median/95%/max');
    for (final e in stats.entries) {
      // ignore: avoid_print
      print('${e.key.padRight(18)} ${e.value}');
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
