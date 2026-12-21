// Renders the picture word sections with the bundled fonts and saves PNGs,
// pictures caught mid-move. Run:
// flutter test tool/screenshots/sections_preview_test.dart --update-goldens
// Output lands in tool/screenshots/out/. Not part of the normal test run.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/data/word_sections.dart';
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

/// Bundled pictures load in the background; wait for them so shots show them.
Future<void> _loadPictures(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
}

void main() {
  setUpAll(_loadFonts);
  final tag = const String.fromEnvironment('TAG', defaultValue: 'now');

  WordSection s(String id) => wordSections.firstWhere((x) => x.id == id);

  for (final (id, english) in [
    ('vegetables', 'drumstick'),
    ('food', 'idli'),
    ('festivals and culture', 'kolam'),
    ('nature', 'banyan tree'),
    ('family and people', 'potter'),
    ('animals', 'elephant'),
  ]) {
    testWidgets('$tag $id $english', (t) async {
      phoneSize(t, size: const Size(1080 / 2.625, 2340 / 2.625));
      final start = s(id).words.indexWhere((w) => w.english == english);
      await t.pumpWidget(
        wrap(makeState(), WordSectionScreen(section: s(id), start: start)),
      );
      await _loadPictures(t);
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 130));
      }
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('out/big_${tag}_${english.replaceAll(' ', '_')}.png'),
      );
    });
  }
}
