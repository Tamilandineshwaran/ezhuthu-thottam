import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/letters.dart';
import '../logic/progress.dart';
import '../logic/quiz.dart';
import '../services/speech.dart';
import 'motion.dart';
import 'theme.dart';
import 'picture_view.dart';
import 'widgets.dart';

class PlayScreen extends StatefulWidget {
  const PlayScreen({super.key, this.random});

  /// Fixed in tests so rounds are repeatable.
  final Random? random;

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  late final Random rng = widget.random ?? Random();
  late int round;
  List<Letter> targets = const [];
  int index = 0;
  QuizQuestion? question;
  final Set<String> wrong = {};
  String? rightId;
  String message = '';
  String voiceNote = '';
  int bloomsThisRound = 0;
  int correctThisRound = 0;
  int burst = 0;

  /// Questions already answered this round, so going back to one with a
  /// swipe never earns a second flower.
  final Set<int> answered = {};
  Timer? _advance;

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
    setState(() {
      targets = pickRoundTargets(app.progress, rng, canOpen: app.canOpen);
      index = 0;
      bloomsThisRound = 0;
      correctThisRound = 0;
      answered.clear();
    });
    _ask();
  }

  void _ask() {
    final app = AppScope.read(context);
    setState(() {
      question = index < targets.length
          ? makeQuestion(targets[index], rng, canOpen: app.canOpen)
          : null;
      wrong.clear();
      rightId = null;
      message = '';
    });
    _prompt();
  }

  Future<void> _prompt() async {
    final q = question;
    if (q == null) return;
    final app = AppScope.read(context);
    final outcome = q.kind == QuizKind.listen
        ? await app.speaker.letter(q.answer)
        : await app.speaker.word(q.answer);
    if (!mounted) return;
    setState(() {
      voiceNote = outcome == SpeakOutcome.noVoice
          ? (q.kind == QuizKind.listen
                ? 'No Tamil voice on this phone. Grown-up, please say "${q.answer.roman}".'
                : 'No Tamil voice on this phone. Say the word together.')
          : '';
    });
  }

  /// Swipe to the next question (dir 1) or back to the one before (dir -1).
  void _move(int dir) {
    final to = index + dir;
    if (targets.isEmpty || to < 0 || to > targets.length || question == null) {
      return;
    }
    _advance?.cancel();
    index = to;
    _ask();
  }

  void _pick(Letter choice) {
    final q = question;
    if (q == null || rightId != null || wrong.contains(choice.id)) return;
    final app = AppScope.read(context);
    if (choice.id == q.answer.id) {
      final fresh = answered.add(index);
      final bloomed = fresh && app.quizWin(q.answer, round);
      setState(() {
        rightId = choice.id;
        burst++;
        if (fresh) correctThisRound++;
        if (bloomed) bloomsThisRound++;
        message = bloomed ? 'ஆஹா! A flower bloomed!' : 'சரி! Well done!';
      });
      app.speaker.effect(bloomed ? Sfx.bloom : Sfx.chime);
      _advance = Timer(const Duration(milliseconds: 1400), () {
        if (!mounted) return;
        index++;
        _ask();
      });
    } else {
      app.quizMiss(q.answer);
      setState(() {
        wrong.add(choice.id);
        message = 'Not that one. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final q = question;

    Widget body;
    if (targets.isEmpty) {
      body = const SizedBox.shrink();
    } else if (q == null) {
      body = Center(
        child: Panel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FlowerIcon(stage: Stage.bloom, size: 96),
              const SizedBox(height: 8),
              Text(
                'You got $correctThisRound of ${targets.length} right!',
                style: text.headlineMedium,
                textAlign: TextAlign.center,
              ),
              if (bloomsThisRound > 0)
                Text(
                  '$bloomsThisRound new ${bloomsThisRound == 1 ? 'flower' : 'flowers'} bloomed.',
                  style: text.titleMedium,
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('play-again'),
                onPressed: _newRound,
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Play again'),
              ),
            ],
          ),
        ),
      );
    } else {
      final prompt = q.kind == QuizKind.listen
          ? Column(
              children: [
                RoundIconButton(
                  key: const Key('play-listen'),
                  icon: Icons.volume_up_rounded,
                  label: 'Hear the letter again',
                  size: 112,
                  background: Palette.leaf,
                  foreground: Colors.white,
                  onPressed: _prompt,
                ),
                const SizedBox(height: 8),
                const QuestionText('Which letter did you hear?'),
              ],
            )
          : Column(
              children: [
                Semantics(
                  button: true,
                  label:
                      'Picture of ${q.answer.word!.meaning}. Tap to hear the word.',
                  excludeSemantics: true,
                  child: InkWell(
                    key: const Key('play-picture'),
                    onTap: _prompt,
                    borderRadius: BorderRadius.circular(24),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: PictureView(
                        q.answer.word!.picture,
                        word: q.answer.word!.tamil,
                        size: 110,
                      ),
                    ),
                  ),
                ),
                Text(
                  rightId == null
                      ? '${q.answer.word!.roman} · ${q.answer.word!.meaning}'
                      : q.answer.word!.tamil,
                  style: rightId == null ? text.titleMedium : glyphStyle(32),
                ),
                QuestionText(
                  q.answer.bed == Bed.uyir
                      ? 'Which letter does it start with?'
                      : 'Which letter is in this word?',
                ),
              ],
            );
      body = SwipeNav(
        onNext: () => _move(1),
        onPrevious: () => _move(-1),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  ProgressDots(total: targets.length, done: index),
                  const SizedBox(height: 12),
                  prompt,
                  const SizedBox(height: 16),
                  Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      Row(
                        children: [
                          for (final (i, c) in q.choices.indexed) ...[
                            Expanded(
                              child: PopIn(
                                key: ValueKey('pop-$index-${c.id}'),
                                delay: i * 90,
                                child: LetterChoice(
                                  key: Key('choice-${c.id}'),
                                  letter: c,
                                  state: c.id == rightId
                                      ? ChoiceState.right
                                      : wrong.contains(c.id)
                                      ? ChoiceState.wrong
                                      : ChoiceState.open,
                                  onTap: () => _pick(c),
                                ),
                              ),
                            ),
                            if (c != q.choices.last) const SizedBox(width: 12),
                          ],
                        ],
                      ),
                      PetalBurst(play: burst == 0 ? null : burst),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Cheer(
                    message,
                    color: rightId != null ? Palette.leaf : Palette.kolam,
                  ),
                  if (voiceNote.isNotEmpty)
                    Text(
                      voiceNote,
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return KidScaffold(title: 'விளையாடுவோம்', body: body);
  }
}

enum ChoiceState { open, right, wrong }

class LetterChoice extends StatelessWidget {
  const LetterChoice({
    super.key,
    required this.letter,
    required this.state,
    required this.onTap,
  });

  final Letter letter;
  final ChoiceState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final border = switch (state) {
      ChoiceState.right => Palette.leaf,
      ChoiceState.wrong => Palette.kolam,
      ChoiceState.open => Colors.transparent,
    };
    return Semantics(
      button: true,
      label: 'Letter ${letter.roman}',
      excludeSemantics: true,
      child: Wiggle(
        shake: state == ChoiceState.wrong,
        bounce: state == ChoiceState.right,
        child: Opacity(
          opacity: state == ChoiceState.wrong ? 0.45 : 1,
          child: Material(
            color: state == ChoiceState.right ? Palette.rightBg : Colors.white,
            elevation: 6,
            shadowColor: Palette.soft.withValues(alpha: 0.4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: border, width: 4),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: onTap,
              child: SizedBox(
                height: 120,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: FittedBox(
                    child: Text(letter.glyph, style: glyphStyle(72)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
