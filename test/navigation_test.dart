import 'dart:math';

import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/logic/quiz.dart';
import 'package:poonthottam/ui/learn_screen.dart';
import 'package:poonthottam/ui/letters_screen.dart';
import 'package:poonthottam/ui/motion.dart';
import 'package:poonthottam/ui/play_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// Swipes across the middle of the screen: left goes on, right goes back.
Future<void> swipe(WidgetTester t, {required bool left}) async {
  final centre = t.getCenter(find.byType(SwipeNav));
  await t.flingFrom(centre, Offset(left ? -300 : 300, 0), 1200);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('quiz questions are big enough to read', (t) async {
    phoneSize(t);
    final state = makeState();
    await t.pumpWidget(wrap(state, PlayScreen(random: Random(7))));
    await t.pumpAndSettle();
    final q = t.widget<Text>(
      find.descendant(
        of: find.byType(QuestionText),
        matching: find.byType(Text),
      ),
    );
    expect(q.data, startsWith('Which letter'));
    expect(q.style!.fontSize, greaterThanOrEqualTo(26));
  });

  testWidgets('swiping moves between quiz questions, and a question '
      'answered twice earns one flower', (t) async {
    phoneSize(t);
    final speaker = RecordingSpeaker();
    final state = makeState(speaker: speaker);
    await t.pumpWidget(wrap(state, PlayScreen(random: Random(7))));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Question 1 of $questionsPerRound'), findsOne);

    await swipe(t, left: true);
    expect(find.bySemanticsLabel('Question 2 of $questionsPerRound'), findsOne);
    await swipe(t, left: false);
    expect(find.bySemanticsLabel('Question 1 of $questionsPerRound'), findsOne);
    // No going back before the first question.
    await swipe(t, left: false);
    expect(find.bySemanticsLabel('Question 1 of $questionsPerRound'), findsOne);

    final first = speaker.lastLetter!;
    await t.tap(find.byKey(Key('choice-${first.id}')));
    await t.pump(const Duration(milliseconds: 1500));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Question 2 of $questionsPerRound'), findsOne);
    final flowers = state.progress.totalFlowers;

    await swipe(t, left: false);
    await t.tap(find.byKey(Key('choice-${speaker.lastLetter!.id}')));
    await t.pump(const Duration(milliseconds: 1500));
    await t.pumpAndSettle();
    expect(state.progress.totalFlowers, flowers);
  });

  testWidgets('swiping on a letter goes to the next and previous letter', (
    t,
  ) async {
    phoneSize(t);
    final state = makeState();
    await t.pumpWidget(wrap(state, LearnScreen(letter: Alphabet.uyir[0])));
    await t.pumpAndSettle();
    await swipe(t, left: true);
    expect(find.text('Says "${Alphabet.uyir[1].roman}"'), findsOneWidget);
    await swipe(t, left: false);
    expect(find.text('Says "${Alphabet.uyir[0].roman}"'), findsOneWidget);
  });

  testWidgets('Go to jumps from vowels to any consonant', (t) async {
    phoneSize(t);
    final state = makeState();
    await t.pumpWidget(wrap(state, LearnScreen(letter: Alphabet.uyir[0])));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('learn-jump')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('jump-bed-mei')));
    await t.pumpAndSettle();
    final target = Alphabet.mei[4];
    await t.tap(find.byKey(Key('jump-${target.id}')));
    await t.pumpAndSettle();

    expect(find.byKey(const Key('jump-grid')), findsNothing);
    expect(find.text('Says "${target.roman}"'), findsOneWidget);
    expect(find.text('மெய்'), findsOneWidget); // the screen's title
  });

  testWidgets('Go to shows the combined-letter families too', (t) async {
    phoneSize(t);
    final state = makeState();
    await t.pumpWidget(wrap(state, LearnScreen(letter: Alphabet.mei[0])));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('learn-jump')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('jump-family-0')));
    await t.pumpAndSettle();
    final ki = Alphabet.uyirmeiFamilies[0][2];
    await t.tap(find.byKey(Key('jump-${ki.id}')));
    await t.pumpAndSettle();
    expect(find.text('Says "${ki.roman}"'), findsOneWidget);
  });

  testWidgets('letter groups are named in Tamil and English', (t) async {
    phoneSize(t);
    await t.pumpWidget(wrap(makeState(), const LettersScreen()));
    await t.pumpAndSettle();
    expect(find.text('உயிர் · Vowels'), findsOneWidget);
    expect(find.text('மெய் · Consonants'), findsOneWidget);
  });
}
