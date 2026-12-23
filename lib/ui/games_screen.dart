import 'package:material_ui/material_ui.dart';

import '../services/ads.dart';
import 'ad_strip.dart';

import 'blank_screen.dart';
import 'play_screen.dart';
import 'scramble_screen.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

/// Picks one of the three games.
class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void go(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    final games = [
      (
        const Key('game-letters'),
        'எழுத்து விளையாட்டு',
        'Find the letter',
        Icons.hearing_rounded,
        const Color(0xFF3A86FF),
        () => go(const PlayScreen()),
      ),
      (
        const Key('game-scramble'),
        'சொல் அடுக்கு',
        'Put the word back together',
        Icons.shuffle_rounded,
        const Color(0xFFFB8500),
        () => go(const ScrambleScreen()),
      ),
      (
        const Key('game-blank'),
        'விடுபட்ட எழுத்து',
        'Fill in the missing letter',
        Icons.edit_rounded,
        Palette.leaf,
        () => go(const BlankScreen()),
      ),
    ];
    return KidScaffold(
      title: 'விளையாடுவோம்',
      bottom: const AdStrip(place: AdPlace.games),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (final (key, tamil, english, icon, color, onTap) in games)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Semantics(
                button: true,
                label: english,
                excludeSemantics: true,
                child: PopIn(
                  delay: 80 * games.indexWhere((g) => g.$1 == key),
                  child: CandyCard(
                    key: key,
                    color: color,
                    onTap: onTap,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                          child: Icon(icon, color: Colors.white, size: 46),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tamil,
                                style: glyphStyle(26, color: Colors.white),
                              ),
                              const SizedBox(height: 4),
                              Tag(english),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.play_circle_fill_rounded,
                          color: Colors.white,
                          size: 40,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Text(
            'Every word you make is a flower for Kutti.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}
