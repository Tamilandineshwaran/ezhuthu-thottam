import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/game_words.dart';
import '../data/letters.dart';
import '../logic/word_games.dart';
import '../services/speech.dart';
import 'play_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Fill in the blank: a picture word with one letter missing, and three
/// letters to choose from.
class BlankScreen extends StatefulWidget {
  const BlankScreen({super.key, this.random});

  /// Fixed in tests so rounds are repeatable.
  final Random? random;

  @override
  State<BlankScreen> createState() => _BlankScreenState();
}

class _BlankScreenState extends State<BlankScreen> {
  late final Random rng = widget.random ?? Random();
  late int round;
  List<BlankPuzzle> puzzles = const [];
  int index = 0;
  final Set<String> wrong = {};
  bool right = false;
  String message = '';
  int solved = 0;
  int blooms = 0;
  Timer? _advance;

  BlankPuzzle? get puzzle => index < puzzles.length ? puzzles[index] : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _newRound());
  }

  @override
  void dispose() {
    _advance?.cancel();
    super.dispose();
  }

  void _newRound() {
    if (!mounted) return;
    final app = AppScope.read(context);
    round = app.startPlayRound();
    final out = <BlankPuzzle>[];
    for (final w in pickWords(rng, count: gameWords.length, max: 6)) {
      final p = makeBlank(w, rng, canOpen: app.canOpen);
      if (p != null) out.add(p);
      if (out.length == wordsPerRound) break;
    }
    setState(() {
      puzzles = out;
      index = 0;
      solved = 0;
      blooms = 0;
    });
    _fresh();
  }

  void _fresh() {
    setState(() {
      wrong.clear();
      right = false;
      message = '';
    });
    _sayWord();
  }

  void _sayWord() {
    final p = puzzle;
    if (p == null) return;
    AppScope.read(context).speaker.phrase(p.word.tamil);
  }

  void _pick(Letter choice) {
    final p = puzzle;
    if (p == null || right || wrong.contains(choice.id)) return;
    final app = AppScope.read(context);
    if (choice.id != p.answer.id) {
      app.quizMiss(p.answer);
      setState(() {
        wrong.add(choice.id);
        message = 'Not that one. Try again.';
      });
      return;
    }
    final bloomed = app.quizWin(p.answer, round);
    app.wordWin();
    app.speaker.phrase(p.word.tamil);
    app.speaker.effect(bloomed ? Sfx.bloom : Sfx.chime);
    setState(() {
      right = true;
      solved++;
      if (bloomed) blooms++;
      message = bloomed ? 'ஆஹா! A flower bloomed!' : 'சரி! A flower for Kutti!';
    });
    _advance = Timer(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      setState(() => index++);
      _fresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = puzzle;
    Widget body;
    if (puzzles.isEmpty) {
      body = const SizedBox.shrink();
    } else if (p == null) {
      body = RoundDone(
        headline: 'You got $solved of ${puzzles.length} words!',
        detail: blooms > 0
            ? '$blooms new ${blooms == 1 ? 'letter' : 'letters'} bloomed.'
            : '$solved ${solved == 1 ? 'flower' : 'flowers'} for Kutti.',
        onAgain: _newRound,
      );
    } else {
      body = SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                ProgressDots(total: puzzles.length, done: index),
                const SizedBox(height: 8),
                PictureWord(
                  key: const Key('blank-picture'),
                  picture: p.word.picture,
                  english: p.word.english,
                  onTap: _sayWord,
                ),
                Text(
                  '${p.word.roman} · ${p.word.english}',
                  style: text.titleMedium,
                ),
                const SizedBox(height: 12),
                Semantics(
                  label: right
                      ? p.word.tamil
                      : 'A word with letter ${p.blank + 1} missing',
                  excludeSemantics: true,
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < p.letters.length; i++)
                        i == p.blank
                            ? _Gap(
                                key: const Key('blank-gap'),
                                glyph: right ? p.letters[i] : null,
                              )
                            : Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Text(
                                  p.letters[i],
                                  style: glyphStyle(52),
                                ),
                              ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text('Which letter is missing?', style: text.bodyMedium),
                const SizedBox(height: 16),
                Row(
                  children: [
                    for (final c in p.choices) ...[
                      Expanded(
                        child: LetterChoice(
                          key: Key('choice-${c.id}'),
                          letter: c,
                          state: right && c.id == p.answer.id
                              ? ChoiceState.right
                              : wrong.contains(c.id)
                              ? ChoiceState.wrong
                              : ChoiceState.open,
                          onTap: () => _pick(c),
                        ),
                      ),
                      if (c != p.choices.last) const SizedBox(width: 12),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Cheer(message, color: right ? Palette.leaf : Palette.kolam),
              ],
            ),
          ),
        ),
      );
    }
    return KidScaffold(title: 'விடுபட்ட எழுத்து', body: body);
  }
}

class _Gap extends StatelessWidget {
  const _Gap({super.key, required this.glyph});

  final String? glyph;

  @override
  Widget build(BuildContext context) => Container(
    width: 72,
    height: 80,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: glyph == null ? Colors.white : Palette.rightBg,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: glyph == null ? Palette.kolam : Palette.leaf,
        width: 3,
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: FittedBox(
        child: Text(
          glyph ?? '?',
          style: glyphStyle(
            44,
            color: glyph == null ? Palette.kolam : Palette.ink,
          ),
        ),
      ),
    ),
  );
}
