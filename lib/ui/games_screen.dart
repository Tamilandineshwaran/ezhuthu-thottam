import 'package:material_ui/material_ui.dart';

import '../services/ads.dart';
import 'ad_strip.dart';

import 'blank_screen.dart';
import 'play_screen.dart';
import 'scramble_screen.dart';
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
                child: Material(
                  key: key,
                  color: color,
                  borderRadius: BorderRadius.circular(28),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(28),
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Icon(icon, color: Colors.white, size: 56),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tamil,
                                  style: glyphStyle(26, color: Colors.white),
                                ),
                                Text(
                                  english,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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
