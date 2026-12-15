import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/letters.dart';
import '../logic/progress.dart';
import '../logic/quiz.dart';
import '../services/speech.dart';
import 'theme.dart';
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

  void _pick(Letter choice) {
    final q = question;
    if (q == null || rightId != null || wrong.contains(choice.id)) return;
    final app = AppScope.read(context);
    if (choice.id == q.answer.id) {
      final bloomed = app.quizWin(q.answer, round);
      setState(() {
        rightId = choice.id;
        correctThisRound++;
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
                Text('Which letter did you hear?', style: text.titleMedium),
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
                      child: Text(
                        q.answer.word!.picture,
                        style: const TextStyle(fontSize: 96),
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
                Text(
                  q.answer.bed == Bed.uyir
                      ? 'Which letter does it start with?'
                      : 'Which letter is in this word?',
                  style: text.bodyMedium,
                ),
              ],
            );
      body = SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                _Dots(total: targets.length, done: index),
                const SizedBox(height: 12),
                prompt,
                const SizedBox(height: 16),
                Row(
                  children: [
                    for (final c in q.choices) ...[
                      Expanded(
                        child: _Choice(
                          key: Key('choice-${c.id}'),
                          letter: c,
                          state: c.id == rightId
                              ? _ChoiceState.right
                              : wrong.contains(c.id)
                              ? _ChoiceState.wrong
                              : _ChoiceState.open,
                          onTap: () => _pick(c),
                        ),
                      ),
                      if (c != q.choices.last) const SizedBox(width: 12),
                    ],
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
      );
    }

    return KidScaffold(title: 'விளையாடுவோம்', body: body);
  }
}

enum _ChoiceState { open, right, wrong }

class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.letter,
    required this.state,
    required this.onTap,
  });

  final Letter letter;
  final _ChoiceState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final border = switch (state) {
      _ChoiceState.right => Palette.leaf,
      _ChoiceState.wrong => Palette.kolam,
      _ChoiceState.open => Colors.transparent,
    };
    return Semantics(
      button: true,
      label: 'Letter ${letter.roman}',
      excludeSemantics: true,
      child: Opacity(
        opacity: state == _ChoiceState.wrong ? 0.45 : 1,
        child: Material(
          color: state == _ChoiceState.right ? Palette.rightBg : Palette.panel,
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
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.total, required this.done});

  final int total;
  final int done;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Question ${done + 1} of $total',
    excludeSemantics: true,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < total; i++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < done ? Palette.leaf : Palette.panel,
              border: Border.all(color: Palette.ink, width: 2),
            ),
          ),
      ],
    ),
  );
}
