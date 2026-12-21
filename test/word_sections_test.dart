import 'dart:io';
import 'dart:math';

import 'package:poonthottam/data/game_words.dart';
import 'package:poonthottam/data/word_photos.dart';
import 'package:poonthottam/data/word_sections.dart';
import 'package:poonthottam/ui/animated_picture.dart';
import 'package:poonthottam/ui/home_screen.dart';
import 'package:poonthottam/ui/letters_screen.dart';
import 'package:poonthottam/ui/motion.dart';
import 'package:poonthottam/ui/picture_view.dart';
import 'package:poonthottam/ui/word_sections_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

WordSection section(String id) => wordSections.firstWhere((s) => s.id == id);

/// The pictures loop for ever, so screens with them never settle. Tests
/// switch motion off, as a phone does when the child's grown-up asks for
/// reduced motion, unless a test is about the motion itself.
void stillPictures(WidgetTester t) {
  t.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void main() {
  group('pictures', () {
    test('every bundled photo is on disk, for a real word, with a credit', () {
      final words = {
        for (final s in wordSections)
          for (final w in s.words) w.tamil,
      };
      for (final e in wordPhotos.entries) {
        expect(words, contains(e.key), reason: 'photo for unknown word');
        final asset = photoAsset(e.key)!;
        expect(File(asset).existsSync(), isTrue, reason: asset);
        expect(e.value.artist.trim(), isNotEmpty, reason: e.key);
        expect(
          e.value.license,
          matches(RegExp(r'^(CC0|Public domain|PD.*|CC BY(-SA)? [0-9.]+.*)$')),
          reason: '${e.key}: ${e.value.license}',
        );
        expect(e.value.license, isNot(contains('NC')));
        expect(e.value.license, isNot(contains('ND')));
        expect(e.value.source, startsWith('https://commons.wikimedia.org/'));
      }
      // Every photo file is used, so the app carries no extra weight.
      final files = Directory('assets/photos')
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .where((n) => n.endsWith('.webp'))
          .toSet();
      expect(files, {for (final p in wordPhotos.values) '${p.file}.webp'});
    });

    test('a photo\'s camera move loops smoothly and never shows its edge', () {
      for (final m in PictureMotion.values) {
        final a = photoMoveFor(m, 0), b = photoMoveFor(m, 0.99999);
        expect((a.dx - b.dx).abs(), lessThan(0.002), reason: '$m');
        expect((a.dy - b.dy).abs(), lessThan(0.002), reason: '$m');
        expect((a.scale - b.scale).abs(), lessThan(0.002), reason: '$m');
        for (var i = 0; i <= 200; i++) {
          final p = photoMoveFor(m, i / 200);
          // Zoomed in by s, the photo has (s - 1) / 2 to spare on each side,
          // less what a small turn takes from the corners.
          final spare = (p.scale - 1) / 2 - p.angle.abs() * 0.75;
          expect(p.dx.abs(), lessThan(spare), reason: '$m at $i');
          expect(p.dy.abs(), lessThan(spare), reason: '$m at $i');
        }
      }
    });

    test('a walking animal crosses, rests and turns round smoothly', () {
      final xs = <double>[], faces = <double>[];
      for (var i = 0; i <= 400; i++) {
        final p = poseFor(PictureMotion.walk, i / 400, Facing.left);
        xs.add(p.dx);
        faces.add(p.facing);
      }
      expect(xs.reduce(min), lessThan(-0.2));
      expect(xs.reduce(max), greaterThan(0.2));
      expect(faces.any((f) => f > 0.99), isTrue);
      expect(faces.any((f) => f < -0.99), isTrue);
      expect(faces.any((f) => f.abs() < 0.2), isTrue); // mid-turn
      for (var i = 1; i < xs.length; i++) {
        expect((xs[i] - xs[i - 1]).abs(), lessThan(0.02), reason: 'jump at $i');
        expect((faces[i] - faces[i - 1]).abs(), lessThan(0.1), reason: '$i');
      }
    });

    test('every motion loops without a jump', () {
      for (final m in PictureMotion.values) {
        for (final look in Facing.values) {
          final a = poseFor(m, 0, look), b = poseFor(m, 0.99999, look);
          expect((a.dx - b.dx).abs(), lessThan(0.01), reason: '$m $look dx');
          expect((a.dy - b.dy).abs(), lessThan(0.01), reason: '$m $look dy');
          expect((a.turn - b.turn).abs(), lessThan(0.01), reason: '$m $look');
          expect((a.facing - b.facing).abs(), lessThan(0.05), reason: '$m');
        }
      }
    });

    test('animals that look at us move in place', () {
      for (var i = 0; i <= 50; i++) {
        final p = poseFor(PictureMotion.walk, i / 50, Facing.front);
        expect(p.dx.abs(), lessThan(0.05));
        expect(p.facing, -1);
      }
      expect(pictureFacing('🦁'), Facing.front);
      expect(pictureFacing('🐘'), Facing.left);
    });
  });

  group('sections data', () {
    test('there are fruits, vegetables, animals, birds and vehicles', () {
      final ids = wordSections.map((s) => s.id).toSet();
      expect(
        ids,
        containsAll(['animals', 'birds', 'fruits', 'vegetables', 'vehicles']),
      );
      expect(ids.length, wordSections.length, reason: 'ids are unique');
    });

    test('every section has words, a picture for its tile, and no repeats', () {
      for (final s in wordSections) {
        final ws = s.words;
        expect(ws.length, greaterThanOrEqualTo(10), reason: s.id);
        expect(ws.map((w) => w.tamil).toSet().length, ws.length, reason: s.id);
        expect(s.icon, isNotEmpty, reason: s.id);
        if (s.tileIcon != null) {
          expect(
            ws.map((w) => w.picture),
            contains(s.tileIcon),
            reason: '${s.id} tile shows one of its own words',
          );
        }
      }
    });

    test('words with a picture or photo come before plain ones', () {
      bool shown(GameWord w) => w.hasPicture || wordPhotos.containsKey(w.tamil);
      for (final s in wordSections) {
        final ws = s.words;
        final firstPlain = ws.indexWhere((w) => !shown(w));
        if (firstPlain >= 0) {
          expect(ws.skip(firstPlain).every((w) => !shown(w)), isTrue);
        }
      }
    });

    test('words a photo cannot show stay out of the sections', () {
      for (final s in wordSections) {
        for (final w in s.words) {
          expect(
            hiddenFromSections.contains(w.tamil),
            isFalse,
            reason: w.tamil,
          );
        }
      }
      // ... but murungai, which now has a photo, is in.
      expect(
        section('vegetables').words.map((w) => w.tamil),
        contains('முருங்கை'),
      );
      expect(wordPhotos.containsKey('முருங்கை'), isTrue);
    });

    test('the best known words are in their sections', () {
      List<String> t(String id) =>
          section(id).words.map((w) => w.tamil).toList();
      expect(t('animals'), containsAll(['யானை', 'சிங்கம்', 'பூனை', 'பசு']));
      expect(t('fruits'), containsAll(['மாம்பழம்', 'வாழைப்பழம்', 'குமளி']));
      expect(t('vegetables'), contains('தக்காளி'));
      expect(t('birds'), containsAll(['மயில்', 'கிளி', 'காகம்']));
      expect(t('vehicles'), containsAll(['பேருந்து', 'மகிழுந்து']));
    });

    test('every extra word is one the app knows', () {
      for (final s in wordSections) {
        final have = s.words.map((w) => w.tamil).toSet();
        for (final e in s.extra) {
          expect(have, contains(e), reason: '${s.id}: $e');
        }
      }
    });

    test('pictures move the way their things move', () {
      final animals = section('animals');
      final fish = animals.words.firstWhere((w) => w.english == 'fish');
      expect(motionFor(fish, animals), PictureMotion.swim);
      final lion = animals.words.firstWhere((w) => w.english == 'lion');
      expect(motionFor(lion, animals), PictureMotion.walk);
      final rabbit = animals.words.firstWhere((w) => w.english == 'rabbit');
      expect(motionFor(rabbit, animals), PictureMotion.hop);
      final snake = animals.words.firstWhere((w) => w.english == 'snake');
      expect(motionFor(snake, animals), PictureMotion.slither);
      final mango = section('fruits').words
          .firstWhere((w) => w.english == 'mango');
      expect(motionFor(mango, section('fruits')), PictureMotion.hang);
      final birds = section('birds');
      final crow = birds.words.firstWhere((w) => w.english == 'crow');
      expect(motionFor(crow, birds), PictureMotion.fly);
      final bus = section('vehicles').words
          .firstWhere((w) => w.english == 'bus');
      expect(motionFor(bus, section('vehicles')), PictureMotion.drive);
    });
  });

  testWidgets('home opens the sections, and the alphabet tile opens the '
      'letters', (t) async {
    phoneSize(t);
    stillPictures(t);
    await t.pumpWidget(wrap(makeState(), const HomeScreen()));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('home-words')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.byKey(const Key('home-words')));
    await t.pumpAndSettle();
    expect(find.byType(WordSectionsScreen), findsOneWidget);
    expect(find.byKey(const Key('section-alphabet')), findsOneWidget);
    expect(find.byKey(const Key('section-fruits')), findsOneWidget);

    await t.tap(find.byKey(const Key('section-alphabet')));
    await t.pumpAndSettle();
    expect(find.byType(LettersScreen), findsOneWidget);
  });

  testWidgets('a section says its words, and arrows and swipes move through '
      'them', (t) async {
    phoneSize(t);
    stillPictures(t);
    final speaker = RecordingSpeaker();
    final s = section('fruits');
    await t.pumpWidget(
      wrap(makeState(speaker: speaker), WordSectionScreen(section: s)),
    );
    await t.pumpAndSettle();
    final ws = s.words;
    expect(speaker.said.last, 'phrase:${ws[0].tamil}');
    expect(find.text('1 / ${ws.length}'), findsOneWidget);
    expect(find.byType(AnimatedPicture), findsOneWidget);

    await t.tap(find.byKey(const Key('section-next')));
    await t.pumpAndSettle();
    expect(speaker.said.last, 'phrase:${ws[1].tamil}');
    expect(find.text(ws[1].tamil), findsOneWidget);

    final centre = t.getCenter(find.byType(SwipeNav));
    await t.flingFrom(centre, const Offset(-300, 0), 1200);
    await t.pumpAndSettle();
    expect(speaker.said.last, 'phrase:${ws[2].tamil}');

    await t.flingFrom(centre, const Offset(300, 0), 1200);
    await t.pumpAndSettle();
    expect(speaker.said.last, 'phrase:${ws[1].tamil}');

    await t.tap(find.byKey(const Key('section-word')));
    await t.pumpAndSettle();
    expect(speaker.said.last, 'phrase:${ws[1].tamil}');

    // Back from the first word goes round to the last.
    await t.tap(find.byKey(const Key('section-prev')));
    await t.tap(find.byKey(const Key('section-prev')));
    await t.pumpAndSettle();
    expect(find.text('${ws.length} / ${ws.length}'), findsOneWidget);
  });

  testWidgets('a word with no picture shows its first letter in a bubble', (
    t,
  ) async {
    phoneSize(t);
    stillPictures(t);
    final s = section('fruits');
    final plain = s.words.indexWhere((w) => !w.hasPicture);
    expect(plain, greaterThanOrEqualTo(0));
    await t.pumpWidget(
      wrap(makeState(), WordSectionScreen(section: s, start: plain)),
    );
    await t.pumpAndSettle();
    final w = s.words[plain];
    expect(find.text(w.letters.first), findsWidgets);
    expect(find.text('${w.roman} · ${w.english}'), findsOneWidget);
  });

  testWidgets('the pictures keep moving, and stand still for reduced motion', (
    t,
  ) async {
    phoneSize(t);
    final s = section('animals');
    await t.pumpWidget(wrap(makeState(), WordSectionScreen(section: s)));
    await t.pump();
    // A photo moves inside its frame; an emoji moves as a whole.
    Rect spot() => t.getRect(
      find
          .descendant(
            of: find.byType(AnimatedPicture),
            matching: find.byWidgetPredicate(
              (w) => w is Image || w is PictureView,
            ),
          )
          .first,
    );
    await t.pump(const Duration(milliseconds: 600)); // pop-in done
    final a = spot();
    await t.pump(const Duration(milliseconds: 300));
    final b = spot();
    expect(a, isNot(b));
    // Still moving long after it opened.
    await t.pump(const Duration(seconds: 20));
    final c = spot();
    await t.pump(const Duration(milliseconds: 300));
    expect(spot(), isNot(c));

    stillPictures(t);
    await t.pump();
    final d = spot();
    await t.pump(const Duration(milliseconds: 400));
    expect(spot(), d);
  });

  testWidgets('the sections screen fits a small phone and a tablet', (t) async {
    for (final size in const [Size(360, 640), Size(1280, 800)]) {
      phoneSize(t, size: size);
      stillPictures(t);
      await t.pumpWidget(wrap(makeState(), const WordSectionsScreen()));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.pumpWidget(
        wrap(makeState(), WordSectionScreen(section: section('vehicles'))),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
  });
}
