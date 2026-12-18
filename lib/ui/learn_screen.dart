import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/letters.dart';
import '../logic/progress.dart';
import '../services/speech.dart';
import 'jump_sheet.dart';
import 'motion.dart';
import 'theme.dart';
import 'trace_screen.dart';
import 'picture_view.dart';
import 'widgets.dart';

/// Neighbouring letter in teaching order that the child may open.
Letter? stepLetter(AppState app, Letter from, int dir) {
  final all = Alphabet.all;
  var i = all.indexOf(from);
  for (var n = 0; n < all.length; n++) {
    i = (i + dir + all.length) % all.length;
    if (app.canOpen(all[i])) return all[i];
  }
  return null;
}

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key, required this.letter});

  final Letter letter;

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  late Letter letter = widget.letter;
  String cheer = '';
  String voiceNote = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _arrive());
  }

  void _arrive() {
    if (!mounted) return;
    final app = AppScope.read(context);
    final planted = app.markSeen(letter);
    setState(() => cheer = planted ? 'A seed is planted!' : '');
    _hear();
  }

  Future<void> _hear({bool word = false}) async {
    final app = AppScope.read(context);
    final outcome = word
        ? await app.speaker.word(letter)
        : await app.speaker.letter(letter);
    if (!mounted) return;
    setState(() {
      voiceNote = outcome == SpeakOutcome.noVoice
          ? 'This phone has no Tamil voice yet. Say it together: "${letter.roman}".'
          : '';
    });
  }

  void _go(int dir) {
    final app = AppScope.read(context);
    final next = stepLetter(app, letter, dir);
    if (next == null) return;
    setState(() => letter = next);
    _arrive();
  }

  Future<void> _jump() async {
    final to = await showJumpSheet(context, letter);
    if (to == null || !mounted || to == letter) return;
    setState(() => letter = to);
    _arrive();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final word = letter.word;
    final text = Theme.of(context).textTheme;

    final big = Semantics(
      button: true,
      label: 'Letter ${letter.roman}. Tap to hear it.',
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('learn-glyph'),
        onTap: _hear,
        child: Panel(
          child: AspectRatio(
            aspectRatio: 1,
            child: PopIn(
              key: ValueKey('big-${letter.id}'),
              child: FittedBox(
                child: Text(letter.glyph, style: glyphStyle(200)),
              ),
            ),
          ),
        ),
      ),
    );

    final details = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Says "${letter.roman}"', style: text.titleMedium),
            const SizedBox(width: 8),
            FlowerIcon(
              stage: app.progress.stageOf(letter),
              size: 32,
              seed: letter.id.hashCode,
            ),
          ],
        ),
        if (letter.bed == Bed.uyirmei) ...[
          const SizedBox(height: 8),
          FittedBox(
            child: Text(
              '${Alphabet.meiOf(letter.family).glyph} + ${Alphabet.uyirOf(letter.vowel).glyph} = ${letter.glyph}',
              style: glyphStyle(40),
            ),
          ),
        ],
        if (word != null) ...[
          const SizedBox(height: 8),
          Semantics(
            button: true,
            label: 'Word ${word.roman}, ${word.meaning}. Tap to hear it.',
            excludeSemantics: true,
            child: InkWell(
              key: const Key('learn-word'),
              borderRadius: BorderRadius.circular(20),
              onTap: () => _hear(word: true),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    PictureView(word.picture, word: word.tamil, size: 74),
                    FittedBox(child: Text(word.tamil, style: glyphStyle(40))),
                    Text(
                      '${word.roman} · ${word.meaning}',
                      style: text.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              key: const Key('learn-hear'),
              onPressed: _hear,
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('Hear it'),
            ),
            OutlinedButton.icon(
              key: const Key('learn-trace'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TraceScreen(letter: letter),
                ),
              ),
              icon: const Icon(Icons.gesture_rounded),
              label: const Text('Trace it'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Cheer(cheer),
        if (voiceNote.isNotEmpty)
          Text(voiceNote, textAlign: TextAlign.center, style: text.bodySmall),
      ],
    );

    final arrows = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        RoundIconButton(
          key: const Key('learn-prev'),
          icon: Icons.chevron_left_rounded,
          label: 'Previous letter',
          onPressed: () => _go(-1),
        ),
        OutlinedButton.icon(
          key: const Key('learn-jump'),
          onPressed: _jump,
          icon: const Icon(Icons.apps_rounded),
          label: const Text('Go to'),
        ),
        RoundIconButton(
          key: const Key('learn-next'),
          icon: Icons.chevron_right_rounded,
          label: 'Next letter',
          onPressed: () => _go(1),
        ),
      ],
    );

    return KidScaffold(
      title: bedTamilName(letter.bed),
      body: SwipeNav(
        onNext: () => _go(1),
        onPrevious: () => _go(-1),
        child: LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth > 640;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: wide
                      ? Column(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(child: big),
                                const SizedBox(width: 24),
                                Expanded(child: details),
                              ],
                            ),
                            const SizedBox(height: 12),
                            arrows,
                          ],
                        )
                      : Column(
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: big,
                            ),
                            const SizedBox(height: 12),
                            details,
                            const SizedBox(height: 12),
                            arrows,
                          ],
                        ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Stage helper shared by screens.
String stageWord(Stage s) => switch (s) {
  Stage.none => 'not started',
  Stage.seed => 'seed',
  Stage.sprout => 'sprout',
  Stage.bloom => 'bloom',
};
