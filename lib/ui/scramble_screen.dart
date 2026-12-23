import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/game_words.dart';
import '../logic/word_games.dart';
import '../services/speech.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

/// Word scramble: the letters of a picture word are mixed up and the child
/// taps them back into reading order.
class ScrambleScreen extends StatefulWidget {
  const ScrambleScreen({super.key, this.random});

  /// Fixed in tests so rounds are repeatable.
  final Random? random;

  @override
  State<ScrambleScreen> createState() => _ScrambleScreenState();
}

class _ScrambleScreenState extends State<ScrambleScreen> {
  late final Random rng = widget.random ?? Random();
  List<GameWord> words = const [];
  int index = 0;
  ScramblePuzzle? puzzle;

  /// Tiles already moved into place, in the order they were placed.
  final List<int> placed = [];
  int? wrongTile;
  String message = '';
  int solved = 0;
  int burst = 0;

  /// Words already made this round, so going back to one with a swipe never
  /// earns a second flower.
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
    setState(() {
      words = pickWords(rng, where: canScramble);
      index = 0;
      solved = 0;
      answered.clear();
    });
    _ask();
  }

  void _ask() {
    setState(() {
      puzzle = index < words.length ? makeScramble(words[index], rng) : null;
      placed.clear();
      wrongTile = null;
      message = '';
    });
    _sayWord();
  }

  void _sayWord() {
    final p = puzzle;
    if (p == null) return;
    AppScope.read(context).speaker.phrase(p.word.tamil);
  }

  /// Swipe to the next word (dir 1) or back to the one before (dir -1).
  void _move(int dir) {
    final to = index + dir;
    if (words.isEmpty || puzzle == null || to < 0 || to > words.length) return;
    _advance?.cancel();
    index = to;
    _ask();
  }

  void _tap(int tile) {
    final p = puzzle;
    if (p == null ||
        placed.contains(tile) ||
        placed.length == p.letters.length) {
      return;
    }
    final app = AppScope.read(context);
    if (!p.fits(tile, placed.length)) {
      setState(() {
        wrongTile = tile;
        message = 'Not that one. Which letter comes next?';
      });
      return;
    }
    setState(() {
      placed.add(tile);
      wrongTile = null;
      message = '';
    });
    if (placed.length < p.letters.length) return;
    final fresh = answered.add(index);
    if (fresh) app.wordWin();
    app.speaker.phrase(p.word.tamil);
    app.speaker.effect(Sfx.chime);
    setState(() {
      burst++;
      if (fresh) solved++;
      message = 'சூப்பர்! A flower for Kutti!';
    });
    _advance = Timer(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      index++;
      _ask();
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = puzzle;
    Widget body;
    if (words.isEmpty) {
      body = const SizedBox.shrink();
    } else if (p == null) {
      body = RoundDone(
        headline: 'You made $solved ${solved == 1 ? 'word' : 'words'}!',
        detail: '$solved ${solved == 1 ? 'flower' : 'flowers'} for Kutti.',
        onAgain: _newRound,
      );
    } else {
      final done = placed.length == p.letters.length;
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
                  ProgressDots(total: words.length, done: index),
                  const SizedBox(height: 8),
                  PictureWord(
                    key: const Key('scramble-picture'),
                    picture: p.word.picture,
                    word: p.word.tamil,
                    english: p.word.english,
                    onTap: _sayWord,
                  ),
                  Text(
                    p.word.hasPicture
                        ? '${p.word.roman} · ${p.word.english}'
                        : p.word.roman,
                    style: text.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  // The word being built, one box per letter.
                  Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      Wiggle(
                        bounce: done,
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < p.letters.length; i++)
                              _Box(
                                key: Key('slot-$i'),
                                glyph: i < placed.length ? p.letters[i] : null,
                                done: done,
                              ),
                          ],
                        ),
                      ),
                      PetalBurst(play: burst == 0 ? null : burst),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const QuestionText('Tap the letters in order'),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (var t = 0; t < p.order.length; t++)
                        PopIn(
                          key: ValueKey('pop-$index-$t'),
                          delay: t * 70,
                          child: Wiggle(
                            shake: wrongTile == t,
                            child: _Tile(
                              key: Key('tile-$t'),
                              glyph: p.letters[p.order[t]],
                              used: placed.contains(t),
                              wrong: wrongTile == t,
                              onTap: () => _tap(t),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Cheer(message, color: done ? Palette.leaf : Palette.kolam),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return KidScaffold(title: 'சொல் அடுக்கு', body: body);
  }
}

class _Box extends StatelessWidget {
  const _Box({super.key, required this.glyph, required this.done});

  final String? glyph;
  final bool done;

  @override
  Widget build(BuildContext context) => Container(
    width: 68,
    height: 76,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: done ? Palette.rightBg : Colors.white.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: done ? Palette.leaf : Colors.white, width: 3),
      boxShadow: done ? softShadow(Palette.leaf) : null,
    ),
    child: glyph == null
        ? null
        : Padding(
            padding: const EdgeInsets.all(6),
            child: FittedBox(child: Text(glyph!, style: glyphStyle(40))),
          ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.glyph,
    required this.used,
    required this.wrong,
    required this.onTap,
  });

  final String glyph;
  final bool used;
  final bool wrong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Letter $glyph',
    child: Opacity(
      opacity: used ? 0.25 : 1,
      child: Material(
        color: wrong ? const Color(0xFFFFD6D9) : Colors.white,
        elevation: used ? 0 : 6,
        shadowColor: Palette.soft.withValues(alpha: 0.4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: wrong ? Palette.kolam : Colors.transparent,
            width: 3,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: used ? null : onTap,
          child: SizedBox(
            width: 80,
            height: 88,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: FittedBox(child: Text(glyph, style: glyphStyle(48))),
            ),
          ),
        ),
      ),
    ),
  );
}
