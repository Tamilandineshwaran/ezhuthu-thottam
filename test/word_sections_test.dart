import 'package:poonthottam/data/word_sections.dart';
import 'package:poonthottam/ui/animated_picture.dart';
import 'package:poonthottam/ui/home_screen.dart';
import 'package:poonthottam/ui/letters_screen.dart';
import 'package:poonthottam/ui/motion.dart';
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

    test('words with a picture come before plain ones', () {
      for (final s in wordSections) {
        final ws = s.words;
        final firstPlain = ws.indexWhere((w) => !w.hasPicture);
        if (firstPlain >= 0) {
          expect(ws.skip(firstPlain).every((w) => !w.hasPicture), isTrue);
        }
      }
    });

    test('the best known words are in their sections', () {
      List<String> t(String id) =>
          section(id).words.map((w) => w.tamil).toList();
      expect(t('animals'), containsAll(['யானை', 'சிங்கம்', 'பூனை', 'பசு']));
      expect(t('fruits'), containsAll(['மாம்பழம்', 'வாழைப்பழம்', 'ஆப்பிள்']));
      expect(t('vegetables'), contains('தக்காளி'));
      expect(t('birds'), containsAll(['மயில்', 'கிளி', 'காகம்']));
      expect(t('vehicles'), containsAll(['பேருந்து', 'கார்']));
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
      expect(motionFor(lion, animals), PictureMotion.hop);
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
    Offset spot() => t.getTopLeft(
      find.descendant(
        of: find.byType(AnimatedPicture),
        matching: find.text(s.words.first.picture),
      ),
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
