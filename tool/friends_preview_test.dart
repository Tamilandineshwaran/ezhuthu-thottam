// Draws every pet corner friend in each mood to PNG files, to look at them.
// Run: flutter test tool/friends_preview_test.dart  (writes /tmp/friends/)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/data/friends.dart';
import 'package:poonthottam/ui/friend_painters.dart';
import 'package:poonthottam/ui/pet_screen.dart';

void main() {
  test('draw friends', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const side = 300.0;
    final moods = [
      KuttiMood.idle,
      KuttiMood.happy,
      KuttiMood.eating,
      KuttiMood.singing,
    ];
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, side * 4, side * 4),
      Paint()..color = const Color(0xFFDDF3FF),
    );
    for (final (r, f) in friends.indexed) {
      for (final (c, m) in moods.indexed) {
        canvas.save();
        canvas.translate(c * side, r * side);
        friendPainter(
          f.id,
          idle: 0.1,
          act: 0.3,
          mood: m,
          asleep: false,
        ).paint(canvas, const Size(side, side));
        canvas.restore();
      }
    }
    final img = await recorder.endRecording().toImage(
      (side * 4).toInt(),
      (side * 4).toInt(),
    );
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('/tmp/friends').createSync(recursive: true);
    File('/tmp/friends/all.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}
