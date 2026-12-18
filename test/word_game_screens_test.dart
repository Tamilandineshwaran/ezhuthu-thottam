import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/ui/blank_screen.dart';
import 'package:poonthottam/ui/games_screen.dart';
import 'package:poonthottam/ui/home_screen.dart';
import 'package:poonthottam/ui/play_screen.dart';
import 'package:poonthottam/ui/scramble_screen.dart';
import 'package:poonthottam/ui/widgets.dart';

import 'helpers.dart';

import 'package:poonthottam/ui/picture_view.dart';

import 'pet_test.dart' show settle;

void main() {
  testWidgets('Play opens the games, and each game opens', (t) async {
    phoneSize(t);
    await t.pumpWidget(wrap(makeState(), const HomeScreen()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('home-play')));
    await settle(t);
    expect(find.byType(GamesScreen), findsOneWidget);
    for (final (key, type) in [
      ('game-letters', PlayScreen),
      ('game-scramble', ScrambleScreen),
      ('game-blank', BlankScreen),
    ]) {
      await t.tap(find.byKey(Key(key)));
      await settle(t);
      expect(find.byType(type), findsOneWidget);
      await t.pageBack();
      await settle(t);
    }
  });

  testWidgets('word scramble: a wrong tile is marked, right order solves', (
    t,
  ) async {
    phoneSize(t);
    final state = makeState();
    await t.pumpWidget(wrap(state, ScrambleScreen(random: Random(4))));
    await settle(t);
    final screen = t.state(find.byType(ScrambleScreen)) as dynamic;
    for (var word = 0; word < 5; word++) {
      final p = screen.puzzle;
      final letters = p.letters as List<String>;
      final order = p.order as List<int>;
      // A tile that is not the first letter does not move.
      final wrong = order.indexWhere((i) => letters[i] != letters[0]);
      if (word == 0 && wrong >= 0) {
        await t.tap(find.byKey(Key('tile-$wrong')));
        await t.pump();
        expect(find.textContaining('Not that one'), findsOneWidget);
      }
      final used = <int>{};
      for (var placed = 0; placed < letters.length; placed++) {
        final tile = [
          for (var k = 0; k < order.length; k++)
            if (!used.contains(k) && letters[order[k]] == letters[placed]) k,
        ].first;
        used.add(tile);
        await t.tap(find.byKey(Key('tile-$tile')));
        await t.pump();
      }
      expect(find.textContaining('A flower for Kutti'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1700));
    }
    await settle(t);
    expect(find.text('You made 5 words!'), findsOneWidget);
    expect(state.progress.wordWins, 5);
    expect(state.flowersToSpend, 5);
  });

  testWidgets('fill in the blank: the missing letter completes the word', (
    t,
  ) async {
    phoneSize(t);
    final speaker = RecordingSpeaker();
    final state = makeState(speaker: speaker);
    await t.pumpWidget(wrap(state, BlankScreen(random: Random(6))));
    await settle(t);
    final screen = t.state(find.byType(BlankScreen)) as dynamic;
    final total = (screen.puzzles as List).length;
    expect(total, 5);
    for (var i = 0; i < total; i++) {
      final p = screen.puzzle;
      expect(find.text('?'), findsOneWidget);
      final wrongChoice = (p.choices as List).firstWhere(
        (c) => c.id != p.answer.id,
      );
      await t.tap(find.byKey(Key('choice-${wrongChoice.id}')));
      await t.pump();
      expect(find.textContaining('Not that one'), findsOneWidget);
      await t.tap(find.byKey(Key('choice-${p.answer.id}')));
      await t.pump();
      expect(find.text('?'), findsNothing);
      expect(speaker.said.last, startsWith('sfx:'));
      await t.pump(const Duration(milliseconds: 1700));
    }
    await settle(t);
    expect(find.text('You got 5 of 5 words!'), findsOneWidget);
    expect(state.progress.wordWins, 5);
  });

  testWidgets('a word with no picture shows its meaning on a card', (t) async {
    phoneSize(t);
    var taps = 0;
    await t.pumpWidget(
      wrap(
        makeState(),
        Scaffold(
          body: Column(
            children: [
              PictureWord(
                picture: '',
                english: 'tomorrow',
                onTap: () => taps++,
              ),
              PictureWord(picture: '🐘', english: 'elephant', onTap: () {}),
            ],
          ),
        ),
      ),
    );
    await t.pump();
    expect(find.byKey(const Key('word-card')), findsOneWidget);
    expect(find.text('tomorrow'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is PictureView && w.emoji == '🐘'),
      findsOneWidget,
    );
    await t.tap(find.text('tomorrow'));
    expect(taps, 1);
  });
}
