import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/letters.dart';
import '../logic/progress.dart';
import '../services/ads.dart';
import 'ad_strip.dart';
import 'garden_screen.dart';
import 'grownups_screen.dart';
import 'learn_screen.dart';
import 'motion.dart';
import 'pet_screen.dart';
import 'letters_screen.dart';
import 'games_screen.dart';
import 'theme.dart';
import 'trace_screen.dart';
import 'picture_view.dart';
import 'word_sections_screen.dart';
import 'widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const String appTitle = 'தமிழ் எழுத்துகள்';

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final next = app.nextLetter ?? Alphabet.uyir.first;
    void go(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));

    final actions = [
      _HomeAction(
        key: const Key('home-learn'),
        tamil: 'கற்போம்',
        english: 'Learn',
        color: Palette.leaf,
        glyph: next.glyph,
        onTap: () => go(LearnScreen(letter: next)),
      ),
      _HomeAction(
        key: const Key('home-trace'),
        tamil: 'எழுதுவோம்',
        english: 'Trace',
        color: Palette.kolam,
        icon: Icons.gesture_rounded,
        onTap: () => go(TraceScreen(letter: next)),
      ),
      _HomeAction(
        key: const Key('home-play'),
        tamil: 'விளையாடுவோம்',
        english: 'Play',
        color: const Color(0xFF3A86FF),
        icon: Icons.extension_rounded,
        onTap: () => go(const GamesScreen()),
      ),
      _HomeAction(
        key: const Key('home-letters'),
        tamil: 'எழுத்துகள்',
        english: 'All letters',
        color: const Color(0xFF8338EC),
        icon: Icons.grid_view_rounded,
        onTap: () => go(const LettersScreen()),
      ),
    ];

    return Scaffold(
      bottomNavigationBar: const AdStrip(place: AdPlace.home),
      body: Backdrop(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) {
              final wide = c.maxWidth > c.maxHeight && c.maxWidth > 600;
              final header = Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: Text(
                          appTitle,
                          style: glyphStyle(34).copyWith(
                            shadows: const [
                              Shadow(color: Colors.white, blurRadius: 14),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FlowerCount(count: app.progress.totalFlowers),
                    const SizedBox(width: 8),
                    RoundIconButton(
                      key: const Key('home-grownups'),
                      icon: Icons.lock_outline_rounded,
                      label: 'For grown-ups',
                      size: 48,
                      onPressed: () => go(const GrownUpsScreen()),
                    ),
                  ],
                ),
              );
              final garden = Bouncy(
                child: GestureDetector(
                  onTap: () => go(const GardenScreen()),
                  child: Semantics(
                    button: true,
                    label: 'My garden',
                    child: _GardenHero(progress: app.progress),
                  ),
                ),
              );
              final pet = _PetCard(
                toSpend: app.flowersToSpend,
                onTap: () => go(const PetScreen()),
              );
              final words = _WordsCard(
                onTap: () => go(const WordSectionsScreen()),
              );
              final grid = GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: wide ? 1.5 : 1.05,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < actions.length; i++)
                    PopIn(delay: 60 * i, child: actions[i]),
                ],
              );
              if (wide) {
                return Column(
                  children: [
                    header,
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                child: Column(
                                  children: [
                                    grid,
                                    const SizedBox(height: 14),
                                    words,
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Column(
                                children: [
                                  Expanded(child: garden),
                                  const SizedBox(height: 14),
                                  pet,
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }
              return ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  header,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    child: garden,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: grid,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: words,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: pet,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HomeAction extends StatelessWidget {
  const _HomeAction({
    super.key,
    required this.tamil,
    required this.english,
    required this.color,
    required this.onTap,
    this.icon,
    this.glyph,
  });

  final String tamil;
  final String english;
  final Color color;
  final IconData? icon;
  final String? glyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: english,
      excludeSemantics: true,
      child: CandyCard(
        color: color,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        child: Column(
          children: [
            Expanded(
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                  padding: const EdgeInsets.all(7),
                  child: FittedBox(
                    child: glyph != null
                        ? Text(
                            glyph!,
                            style: glyphStyle(64, color: Colors.white),
                          )
                        : Icon(icon, color: Colors.white, size: 64),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              child: Text(tamil, style: glyphStyle(22, color: Colors.white)),
            ),
            const SizedBox(height: 2),
            Tag(english),
          ],
        ),
      ),
    );
  }
}

/// Opens the picture word sections: fruits, animals, vehicles and more.
class _WordsCard extends StatelessWidget {
  const _WordsCard({required this.onTap});

  final VoidCallback onTap;

  static const List<String> _faces = ['🐘', '🍎', '🦜'];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Picture words: animals, fruits and more',
      excludeSemantics: true,
      child: CandyCard(
        key: const Key('home-words'),
        color: const Color(0xFFFF006E),
        colors: const [Color(0xFFFF7A3D), Color(0xFFFF2E7E), Color(0xFF9B4DF0)],
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    child: Text(
                      'சொல் தோட்டம்',
                      style: glyphStyle(24, color: Colors.white),
                    ),
                  ),
                  const Tag('Animals, fruits and more'),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 110,
              child: FittedBox(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final f in _faces)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: PictureView(f, size: 40),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens Kutti's corner. Shows the flowers there are to spend on Kutti.
class _PetCard extends StatelessWidget {
  const _PetCard({required this.toSpend, required this.onTap});

  final int toSpend;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Kutti the baby elephant',
      excludeSemantics: true,
      child: CandyCard(
        key: const Key('home-pet'),
        color: const Color(0xFF14A89A),
        colors: const [Color(0xFF3DD6B5), Color(0xFF119C9A)],
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 72,
              child: CustomPaint(
                painter: KuttiPainter(
                  idle: 0,
                  act: 0,
                  mood: KuttiMood.happy,
                  asleep: false,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    child: Text(
                      'குட்டி யானை',
                      style: glyphStyle(24, color: Colors.white),
                    ),
                  ),
                  const Tag('Treats, songs and sayings'),
                ],
              ),
            ),
            FlowerCount(count: toSpend),
          ],
        ),
      ),
    );
  }
}

/// The garden on the home screen, in a white frame, with Kutti peeking in
/// and calling the child to learn.
class _GardenHero extends StatelessWidget {
  const _GardenHero({required this.progress});

  final Progress progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: softShadow(),
      ),
      padding: const EdgeInsets.all(5),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(25),
            child: GardenView(progress: progress, compact: true),
          ),
          Positioned(
            right: 4,
            bottom: 0,
            width: 96,
            height: 96,
            child: CustomPaint(
              painter: KuttiPainter(
                idle: 0,
                act: 0,
                mood: KuttiMood.happy,
                asleep: false,
              ),
            ),
          ),
          Positioned(
            right: 92,
            bottom: 52,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: softShadow(),
              ),
              child: Text(
                'வா, கற்போம்!',
                style: glyphStyle(16, color: Palette.leafDark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
