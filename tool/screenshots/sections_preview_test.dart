// Renders the picture word sections with the bundled fonts and saves PNGs,
// pictures caught mid-move. Run:
// flutter test tool/screenshots/sections_preview_test.dart --update-goldens
// Output lands in tool/screenshots/out/. Not part of the normal test run.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/data/word_sections.dart';
import 'package:poonthottam/ui/home_screen.dart';
import 'package:poonthottam/ui/word_sections_screen.dart';

import '../../test/helpers.dart';

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('assets/fonts/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
  final icons = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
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
  await load('KidEmoji', ['KidEmoji.ttf']);
}

void main() {
  setUpAll(_loadFonts);

  Future<void> shot(WidgetTester t, Widget screen, String name) async {
    phoneSize(t, size: const Size(1080 / 2.625, 1920 / 2.625));
    await t.pumpWidget(wrap(makeState(), screen));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 130));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/$name.png'),
    );
  }

  WordSection s(String id) => wordSections.firstWhere((x) => x.id == id);

  testWidgets('home', (t) => shot(t, const HomeScreen(), 'w0_home'));
  testWidgets(
    'sections',
    (t) => shot(t, const WordSectionsScreen(), 'w1_sections'),
  );
  for (final (id, start) in [
    ('animals', 0),
    ('birds', 3),
    ('fruits', 2),
    ('vehicles', 4),
    ('fruits', 20),
  ]) {
    testWidgets(
      '$id $start',
      (t) => shot(
        t,
        WordSectionScreen(section: s(id), start: start),
        'w2_${id}_$start',
      ),
    );
  }

  // Frames of a few moving pictures, for a short preview clip.
  for (final (id, start) in [
    ('animals', 0),
    ('birds', 3),
    ('animals', 15),
    ('vehicles', 4),
    ('fruits', 2),
  ]) {
    testWidgets('frames $id $start', (t) async {
      phoneSize(t, size: const Size(1080 / 2.625, 1920 / 2.625));
      await t.pumpWidget(
        wrap(makeState(), WordSectionScreen(section: s(id), start: start)),
      );
      await t.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 24; i++) {
        await t.pump(const Duration(milliseconds: 125));
        await expectLater(
          find.byKey(const Key('section-word')),
          matchesGoldenFile(
            'out/frames/${id}_${start}_${i.toString().padLeft(2, '0')}.png',
          ),
        );
      }
    });
  }
}
