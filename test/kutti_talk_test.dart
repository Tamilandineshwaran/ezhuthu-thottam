import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/data/kutti_lines.dart';
import 'package:poonthottam/logic/tamil_text.dart';
import 'package:poonthottam/ui/pet_screen.dart';

import 'helpers.dart';
import 'pet_test.dart' show grown, settle;

void main() {
  group('lines', () {
    test('every saying has a meaning and a source', () {
      expect(sayings.length, greaterThanOrEqualTo(20));
      expect(sayings.map((s) => s.tamil).toSet(), hasLength(sayings.length));
      for (final s in sayings) {
        expect(s.english, isNotEmpty);
        expect(s.source, contains('·'));
      }
    });

    test('Aathichoodi sayings start with the vowels in order', () {
      final firsts = [
        for (final s in sayings.where((s) => s.source.contains('Avvaiyar')))
          splitLetters(s.tamil).first,
      ];
      expect(firsts, ['அ', 'ஆ', 'இ', 'ஈ', 'உ', 'ஊ', 'எ', 'ஐ', 'ஒ', 'ஓ', 'ஔ']);
    });

    test('rhymes have unique ids and recording names', () {
      expect(rhymes.map((r) => r.id).toSet(), hasLength(rhymes.length));
      expect(rhymes.first.lineAsset(0), 'audio/rhymes/nila_01.ogg');
      expect(rhymes.where((r) => r.bloomsNeeded == 0).length, 2);
    });
  });

  group('screen', () {
    testWidgets('Kutti says a saying and shows what it means', (t) async {
      phoneSize(t);
      final speaker = RecordingSpeaker();
      await t.pumpWidget(wrap(makeState(speaker: speaker), const PetScreen()));
      await settle(t);
      await t.tap(find.byKey(const Key('kutti-talk')));
      await settle(t);
      final said = speaker.said.last;
      expect(said, startsWith('phrase:'));
      final saying = sayings.firstWhere((s) => said == 'phrase:${s.tamil}');
      expect(find.text(saying.tamil), findsOneWidget);
      expect(find.text('${saying.english}\n${saying.source}'), findsOneWidget);
      // The next tap says a different line.
      await t.pump(const Duration(seconds: 5));
      await t.tap(find.byKey(const Key('kutti-talk')));
      await settle(t);
      expect(speaker.said.last, isNot(said));
    });

    testWidgets('Kutti sings a rhyme line by line, then stops the tune', (
      t,
    ) async {
      phoneSize(t);
      final speaker = RecordingSpeaker();
      await t.pumpWidget(wrap(makeState(speaker: speaker), const PetScreen()));
      await settle(t);
      await t.tap(find.byKey(const Key('kutti-sing')));
      await settle(t);
      // Songs that need more blooms are locked.
      expect(find.byKey(const Key('rhyme-lock-dosai')), findsOneWidget);
      await t.tap(find.byKey(const Key('rhyme-dosai')));
      await settle(t);
      expect(find.byKey(const Key('kutti-lyrics')), findsNothing);

      await t.tap(find.byKey(const Key('rhyme-nila')));
      await settle(t);
      final nila = rhymes.first;
      expect(speaker.said, contains('music:on'));
      expect(find.text(nila.lines[0]), findsWidgets);
      for (var i = 1; i < nila.lines.length; i++) {
        await t.pump(const Duration(milliseconds: 1500));
        await t.pump();
        expect(
          (t.widget(find.byKey(const Key('song-line'))) as Text).data,
          nila.lines[i],
        );
      }
      await t.pump(const Duration(milliseconds: 1600));
      await settle(t);
      expect(speaker.said.where((s) => s.startsWith('sing:')), [
        for (final l in nila.lines) 'sing:$l',
      ]);
      expect(speaker.said, contains('music:off'));
      expect(find.byKey(const Key('kutti-lyrics')), findsNothing);
    });

    testWidgets('a song can be stopped, and more blooms unlock songs', (
      t,
    ) async {
      phoneSize(t);
      final speaker = RecordingSpeaker();
      final state = makeState(speaker: speaker, progress: grown(bloomed: 10));
      await t.pumpWidget(wrap(state, const PetScreen()));
      await settle(t);
      await t.tap(find.byKey(const Key('kutti-sing')));
      await settle(t);
      expect(find.byKey(const Key('rhyme-lock-odi_vilayadu')), findsNothing);
      await t.tap(find.byKey(const Key('rhyme-odi_vilayadu')));
      await settle(t);
      expect(find.byKey(const Key('kutti-lyrics')), findsOneWidget);
      await t.tap(find.byKey(const Key('kutti-sing')));
      await settle(t);
      expect(speaker.said, contains('stop'));
      expect(find.byKey(const Key('kutti-lyrics')), findsNothing);
      // Let the line that was playing finish; nothing more is sung.
      final sung = speaker.said.where((s) => s.startsWith('sing:')).length;
      await t.pump(const Duration(seconds: 3));
      expect(speaker.said.where((s) => s.startsWith('sing:')).length, sung);
    });
  });
}
