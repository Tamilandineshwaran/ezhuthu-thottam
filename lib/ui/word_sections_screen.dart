import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/game_words.dart';
import '../data/word_sections.dart';
import '../services/speech.dart';
import 'animated_picture.dart';
import 'picture_view.dart';
import 'letters_screen.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

/// Picks a section: the alphabet first, then fruits, animals, vehicles and
/// the other picture word groups.
class WordSectionsScreen extends StatelessWidget {
  const WordSectionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void go(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));

    final tiles = <Widget>[
      _SectionTile(
        key: const Key('section-alphabet'),
        tamil: 'எழுத்துகள்',
        english: 'Alphabet',
        color: Palette.leaf,
        count: null,
        face: Text('அ ஆ', style: glyphStyle(40, color: Colors.white)),
        onTap: () => go(const LettersScreen()),
      ),
      for (final s in wordSections)
        _SectionTile(
          key: Key('section-${s.id}'),
          tamil: s.tamil,
          english: s.english,
          color: s.color,
          count: s.words.length,
          face: PictureView(s.icon, size: 54),
          onTap: () => go(WordSectionScreen(section: s)),
        ),
    ];

    return KidScaffold(
      title: 'சொல் தோட்டம்',
      body: LayoutBuilder(
        builder: (context, c) {
          final across = c.maxWidth > 900
              ? 5
              : c.maxWidth > 640
              ? 4
              : c.maxWidth > 380
              ? 3
              : 2;
          return GridView.count(
            key: const Key('sections-grid'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            crossAxisCount: across,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.82,
            children: [
              for (var i = 0; i < tiles.length; i++)
                PopIn(delay: 40 * (i % 9), child: tiles[i]),
            ],
          );
        },
      ),
    );
  }
}

class _SectionTile extends StatelessWidget {
  const _SectionTile({
    super.key,
    required this.tamil,
    required this.english,
    required this.color,
    required this.count,
    required this.face,
    required this.onTap,
  });

  final String tamil;
  final String english;
  final Color color;
  final int? count;
  final Widget face;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: count == null ? english : '$english, $count words',
    excludeSemantics: true,
    child: Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(color, Colors.white, 0.25)!, color],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Expanded(child: FittedBox(child: face)),
                FittedBox(
                  child: Text(
                    tamil,
                    style: glyphStyle(20, color: Colors.white),
                  ),
                ),
                FittedBox(
                  child: Text(
                    count == null ? english : '$english · $count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// One section's words, one at a time: a moving picture, the Tamil word and
/// its sound. Swipe or use the arrows to go through them.
class WordSectionScreen extends StatefulWidget {
  const WordSectionScreen({super.key, required this.section, this.start = 0});

  final WordSection section;
  final int start;

  @override
  State<WordSectionScreen> createState() => _WordSectionScreenState();
}

class _WordSectionScreenState extends State<WordSectionScreen> {
  late final List<GameWord> words = widget.section.words;
  late int index = widget.start.clamp(0, words.length - 1);
  String voiceNote = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _say());
  }

  GameWord get word => words[index];

  Future<void> _say() async {
    if (!mounted) return;
    final app = AppScope.read(context);
    final outcome = await app.speaker.phrase(word.tamil);
    if (!mounted) return;
    setState(() {
      voiceNote = outcome == SpeakOutcome.noVoice
          ? 'This phone has no Tamil voice yet. Say it together: "${word.roman}".'
          : '';
    });
  }

  void _go(int dir) {
    final next = (index + dir) % words.length;
    setState(() => index = next < 0 ? next + words.length : next);
    _say();
  }

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, box) => _build(context, box.biggest));

  /// The picture fills the room the screen has: as wide as the card allows
  /// (a moving cartoon needs room to walk, so it gets two thirds of that) and
  /// as tall as is left once the word, its letters and the buttons fit.
  double _pictureSize(Size screen, GameWord w) {
    final width = min(screen.width, 520.0) - 32 - 8 - 24;
    final room = photoAsset(w.tamil) != null ? width : width / 1.5;
    // App bar, the word, its letters, the buttons, padding and the ad strip.
    final height = screen.height - 470;
    return min(room, height).clamp(150.0, 560.0);
  }

  Widget _build(BuildContext context, Size screen) {
    final s = widget.section;
    final w = word;
    final pictureSize = _pictureSize(screen, w);
    final text = Theme.of(context).textTheme;
    final letters = w.letters;

    final card = Semantics(
      button: true,
      label: '${w.roman}, ${w.english}. Tap to hear it.',
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('section-word'),
        onTap: _say,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(s.color, Colors.white, 0.85)!,
                Color.lerp(s.color, Colors.white, 0.6)!,
              ],
            ),
            border: Border.all(color: s.color, width: 4),
            boxShadow: [
              BoxShadow(
                color: s.color.withValues(alpha: 0.5),
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
            child: PopIn(
              key: ValueKey('word-${s.id}-$index'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedPicture(
                    picture: w.picture,
                    word: w.tamil,
                    motion: motionFor(w, s),
                    color: s.color,
                    size: pictureSize,
                    fallbackText: letters.isEmpty ? '' : letters.first,
                  ),
                  const SizedBox(height: 8),
                  FittedBox(child: Text(w.tamil, style: glyphStyle(56))),
                  const SizedBox(height: 4),
                  Text(
                    '${w.roman} · ${w.english}',
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < letters.length; i++)
                        _LetterChip(
                          letter: letters[i],
                          color: Palette.petals[i % Palette.petals.length],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final arrows = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        RoundIconButton(
          key: const Key('section-prev'),
          icon: Icons.chevron_left_rounded,
          label: 'Previous word',
          onPressed: () => _go(-1),
        ),
        FilledButton.icon(
          key: const Key('section-hear'),
          style: FilledButton.styleFrom(backgroundColor: s.color),
          onPressed: _say,
          icon: const Icon(Icons.volume_up_rounded),
          label: const Text('Hear it'),
        ),
        RoundIconButton(
          key: const Key('section-next'),
          icon: Icons.chevron_right_rounded,
          label: 'Next word',
          onPressed: () => _go(1),
        ),
      ],
    );

    return KidScaffold(
      title: s.tamil,
      trailing: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Text(
          '${index + 1} / ${words.length}',
          key: const Key('section-count'),
          style: text.titleMedium,
        ),
      ),
      body: SwipeNav(
        onNext: () => _go(1),
        onPrevious: () => _go(-1),
        // The buttons sit at the bottom of the screen and the card in the
        // middle, so a tall phone shows no empty space under them.
        child: LayoutBuilder(
          builder: (context, body) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: max(0, body.maxHeight - 32),
                  maxWidth: 520,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox.shrink(),
                    card,
                    Column(
                      children: [
                        const SizedBox(height: 16),
                        arrows,
                        if (voiceNote.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            voiceNote,
                            textAlign: TextAlign.center,
                            style: text.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One letter of the word on a small coloured chip, so the child sees the
/// letters that make it.
class _LetterChip extends StatelessWidget {
  const _LetterChip({required this.letter, required this.color});

  final String letter;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(letter, style: glyphStyle(26, color: Colors.white)),
  );
}
