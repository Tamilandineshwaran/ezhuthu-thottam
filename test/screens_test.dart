import 'dart:math';
import 'dart:ui' as ui;

import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/logic/trace_scorer.dart';
import 'package:poonthottam/logic/parent_gate.dart';
import 'package:poonthottam/logic/progress.dart';
import 'package:poonthottam/logic/quiz.dart';
import 'package:poonthottam/services/speech.dart';
import 'package:poonthottam/ui/grownups_screen.dart';
import 'package:poonthottam/ui/home_screen.dart';
import 'package:poonthottam/ui/learn_screen.dart';
import 'package:poonthottam/ui/letters_screen.dart';
import 'package:poonthottam/ui/play_screen.dart';
import 'package:poonthottam/ui/trace_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';
import 'trace_helpers.dart';

void main() {
  testWidgets(
    'AC-4 AC-8: Learn from home opens the next letter and plants a seed',
    (tester) async {
      phoneSize(tester);
      final speaker = RecordingSpeaker();
      final state = makeState(speaker: speaker);
      await tester.pumpWidget(wrap(state, const HomeScreen()));
      expect(find.text(HomeScreen.appTitle), findsOneWidget);

      await tester.tap(find.byKey(const Key('home-learn')));
      await tester.pumpAndSettle();
      expect(find.byType(LearnScreen), findsOneWidget);
      expect(state.progress.stageOf(Alphabet.uyir[0]), Stage.seed);
      expect(speaker.said, contains('letter:uyir_01'));
      expect(find.text('A seed is planted!'), findsOneWidget);

      await tester.tap(find.byKey(const Key('learn-word')));
      await tester.pump();
      expect(speaker.said.last, 'word:uyir_01');

      await tester.tap(find.byKey(const Key('learn-next')));
      await tester.pumpAndSettle();
      expect(state.progress.stageOf(Alphabet.uyir[1]), Stage.seed);
      expect(state.progress.totalFlowers, 2);
    },
  );

  testWidgets('no Tamil voice shows a note for the grown-up', (tester) async {
    phoneSize(tester);
    final state = makeState(
      speaker: RecordingSpeaker(outcome: SpeakOutcome.noVoice),
    );
    await tester.pumpWidget(wrap(state, LearnScreen(letter: Alphabet.mei[0])));
    await tester.pumpAndSettle();
    expect(find.textContaining('no Tamil voice'), findsOneWidget);
  });

  testWidgets('uyirmei learn card shows how the letter is built', (
    tester,
  ) async {
    phoneSize(tester);
    final state = makeState();
    await tester.pumpWidget(
      wrap(state, LearnScreen(letter: Alphabet.uyirmeiFamilies[0][1])),
    );
    await tester.pumpAndSettle();
    expect(find.text('க் + ஆ = கா'), findsOneWidget);
  });

  testWidgets(
    'AC-12: locked letters show a lock to the child and never a price',
    (tester) async {
      phoneSize(tester);
      final state = makeState();
      await tester.pumpWidget(
        wrap(state, const LettersScreen(initialBed: Bed.uyirmei)),
      );
      await tester.pumpAndSettle();

      // The க family is free.
      await tester.tap(find.byKey(const Key('tile-uyirmei_01_02')));
      await tester.pumpAndSettle();
      expect(find.byType(LearnScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('family-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tile-uyirmei_02_01')));
      await tester.pumpAndSettle();
      expect(find.text('Ask a grown-up to open it.'), findsOneWidget);
      expect(find.textContaining(RegExp(r'[\$₹]')), findsNothing);
      expect(
        state.progress.stageOf(Alphabet.uyirmeiFamilies[1][0]),
        Stage.none,
      );
    },
  );

  testWidgets('AC-13: an unlocked garden opens every family', (tester) async {
    phoneSize(tester);
    final state = makeState(unlocked: true);
    await tester.pumpWidget(
      wrap(state, const LettersScreen(initialBed: Bed.uyirmei)),
    );
    await tester.pumpAndSettle();
    final chips = find.descendant(
      of: find.byKey(const Key('family-chips')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('family-17')),
      200,
      scrollable: chips,
    );
    await tester.tap(find.byKey(const Key('family-17')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('tile-uyirmei_18_12')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tile-uyirmei_18_12')));
    await tester.pumpAndSettle();
    expect(find.byType(LearnScreen), findsOneWidget);
    expect(
      state.progress.stageOf(Alphabet.uyirmeiFamilies[17][11]),
      Stage.seed,
    );
  });

  testWidgets(
    'AC-6 AC-7: a play round asks 5 questions and two rounds make blooms',
    (tester) async {
      phoneSize(tester);
      final speaker = RecordingSpeaker();
      final state = makeState(speaker: speaker);

      Future<void> playRound() async {
        for (var i = 0; i < questionsPerRound; i++) {
          final answer = speaker.lastLetter!;
          // One wrong tap first, which must not cost anything.
          final wrongChoice = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('choice-') &&
                (w.key! as ValueKey<String>).value != 'choice-${answer.id}',
          );
          expect(wrongChoice, findsNWidgets(choicesPerQuestion - 1));
          await tester.tap(wrongChoice.first);
          await tester.pump();
          expect(find.text('Not that one. Try again.'), findsOneWidget);
          await tester.tap(find.byKey(Key('choice-${answer.id}')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 1500));
          await tester.pumpAndSettle();
        }
        expect(find.text('You got 5 of 5 right!'), findsOneWidget);
      }

      await tester.pumpWidget(wrap(state, PlayScreen(random: Random(7))));
      await tester.pumpAndSettle();
      await playRound();
      expect(
        state.progress.letters.values.where((p) => p.stage == Stage.bloom),
        isEmpty,
      );

      await tester.tap(find.byKey(const Key('play-again')));
      await tester.pumpAndSettle();
      await playRound();
      // Round 2 asks the same five vowels again, so all five bloom.
      final bloomed = Alphabet.uyir
          .take(5)
          .where((l) => state.progress.stageOf(l) == Stage.bloom);
      expect(bloomed, hasLength(5));
      expect(find.textContaining('5 new flowers bloomed'), findsOneWidget);
      expect(state.progress.needsPractice(), hasLength(5));
    },
  );

  testWidgets(
    'AC-10 AC-11: grown-up gate locks after 3 misses, then opens; reset empties garden',
    (tester) async {
      phoneSize(tester);
      var now = DateTime(2026, 12, 15, 18);
      final state = makeState(now: () => now);
      state.markTraced(Alphabet.uyir[0]);
      final gate = ParentGate(rng: Random(9), now: () => now);
      await tester.pumpWidget(wrap(state, GrownUpsScreen(gate: gate)));

      for (var i = 0; i < 3; i++) {
        await tester.enterText(find.byKey(const Key('gate-answer')), '1');
        await tester.tap(find.byKey(const Key('gate-open')));
        await tester.pump();
      }
      expect(find.textContaining('Please wait'), findsOneWidget);
      expect(find.byKey(const Key('grownup-area')), findsNothing);

      now = now.add(const Duration(seconds: 31));
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(
        find.byKey(const Key('gate-answer')),
        '${gate.a * gate.b}',
      );
      await tester.tap(find.byKey(const Key('gate-open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('grownup-area')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('ads-summary')),
        300,
      );
      expect(find.textContaining('every letter is open'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('no account, no sign-in'),
        300,
      );
      expect(find.textContaining('not use'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('privacy-policy-link')),
        300,
      );
      expect(find.text('Read the full privacy policy'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('reset-progress')),
        300,
      );
      await tester.tap(find.byKey(const Key('reset-progress')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reset-confirm')));
      await tester.pumpAndSettle();
      expect(state.progress.totalFlowers, 0);
    },
  );

  testWidgets('sound setting mutes the speaker', (tester) async {
    phoneSize(tester);
    final speaker = RecordingSpeaker();
    final state = makeState(speaker: speaker);
    final gate = ParentGate(rng: Random(1));
    await tester.pumpWidget(wrap(state, GrownUpsScreen(gate: gate)));
    await tester.enterText(
      find.byKey(const Key('gate-answer')),
      '${gate.a * gate.b}',
    );
    await tester.tap(find.byKey(const Key('gate-open')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('setting-sound')),
      300,
    );
    await tester.tap(find.byKey(const Key('setting-sound')));
    await tester.pump();
    expect(state.settings.soundOn, isFalse);
    expect(speaker.soundOn, isFalse);
  });

  testWidgets(
    'trace screen: Done is off until the child draws; scribbles fail',
    (tester) async {
      phoneSize(tester);
      final state = makeState();
      await tester.pumpWidget(
        wrap(state, TraceScreen(letter: Alphabet.uyir[0])),
      );
      await tester.pumpAndSettle();
      final done = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Done'),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
      );
      expect(done.onPressed, isNull);

      final pad = tester.getRect(find.byKey(const Key('trace-pad')));
      final gesture = await tester.startGesture(
        pad.topLeft + const Offset(5, 5),
      );
      for (var y = 5.0; y < pad.height; y += 12) {
        await gesture.moveTo(pad.topLeft + Offset(pad.width - 5, y));
        await gesture.moveTo(pad.topLeft + Offset(5, y + 6));
      }
      await gesture.up();
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.text('Done'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(
        find.text('Follow the lines of the letter with your finger.'),
        findsOneWidget,
      );
      expect(state.progress.stageOf(Alphabet.uyir[0]), Stage.none);
    },
  );

  testWidgets(
    'trace screen is always full screen and restores the bars on leaving',
    (tester) async {
      phoneSize(tester);
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
            calls.add('${call.arguments}');
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final state = makeState();
      await tester.pumpWidget(
        wrap(state, TraceScreen(letter: Alphabet.uyir[0])),
      );
      await tester.pumpAndSettle();
      expect(find.text('எழுதுவோம்'), findsNothing);
      expect(find.byKey(const Key('trace-back')), findsOneWidget);
      expect(calls.last, contains('immersiveSticky'));
      final pad = tester.getRect(find.byKey(const Key('trace-pad')));
      // The pad fills most of the phone's height.
      expect(
        pad.height,
        greaterThan(
          tester.view.physicalSize.height / tester.view.devicePixelRatio * 0.6,
        ),
      );
      expect(find.byKey(const Key('trace-fullscreen')), findsNothing);

      // Leaving tracing brings the phone's bars back.
      await tester.pumpWidget(const SizedBox());
      expect(calls.last, contains('edgeToEdge'));
    },
  );

  testWidgets('tracing shows arrows that a grown-up can hide', (tester) async {
    phoneSize(tester);
    final state = makeState();
    await tester.pumpWidget(wrap(state, TraceScreen(letter: Alphabet.mei[0])));
    await tester.pumpAndSettle();
    final arrows = find.byKey(const Key('trace-arrows'));
    expect(arrows, findsOneWidget);
    expect(find.bySemanticsLabel('Hide the arrows'), findsOneWidget);
    await tester.tap(arrows);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Show the arrows'), findsOneWidget);
  });

  test(
    'every letter gets a tracing guide that starts on its left half',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (final l in Alphabet.all) {
        final g = await guideFor(l.glyph);
        expect(g, isNotEmpty, reason: l.roman);
        expect(g.first.first.x, lessThan(0.55), reason: l.roman);
      }
    },
  );

  test('AC-5: strokes that follow the letter pass the real renderer', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final l in [
      Alphabet.uyir[0],
      Alphabet.mei[0],
      Alphabet.uyirmeiFamilies[0][4],
    ]) {
      // Build finger strokes that run along the letter's centre line.
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final g = layoutGlyph(l.glyph, traceGrid.toDouble());
      g.painter.paint(canvas, g.offset);
      final img = await recorder.endRecording().toImage(traceGrid, traceGrid);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      final alpha = Uint8List.fromList([
        for (var i = 0; i < traceGrid * traceGrid; i++) bytes[i * 4 + 3],
      ]);
      final chains = chainsOf(skeletonOf(alpha, traceGrid), traceGrid);
      final strokes = strokesAlong(chains, traceGrid, wobble: 1.5);
      expect(strokes, isNotEmpty, reason: 'the letter must render');
      final score = await scoreStrokes(l.glyph, strokes);
      expect(score.passed, isTrue, reason: '${l.glyph}: $score');
      final none = await scoreStrokes(l.glyph, const []);
      expect(none.passed, isFalse);
      final half = await scoreStrokes(
        l.glyph,
        strokesAlong(chains, traceGrid, share: 0.4),
      );
      expect(half.passed, isFalse, reason: 'half of ${l.glyph}: $half');
      final swipes = await scoreStrokes(
        l.glyph,
        zigzagOver(const Rect.fromLTRB(0.05, 0.05, 0.95, 0.95), 0.07),
      );
      expect(swipes.passed, isFalse, reason: 'swipes over ${l.glyph}: $swipes');
    }
  });
}
