import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/letters.dart';
import '../logic/progress.dart';
import 'picture_view.dart';
import 'theme.dart';

/// A rounded cream panel with the soft marigold shadow from the prototype.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    // The shadow sits under a Material so list tiles and ink splashes inside
    // the panel stay visible.
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      boxShadow: const [BoxShadow(color: Palette.line, offset: Offset(0, 6))],
    ),
    child: Material(
      color: Palette.panel,
      borderRadius: BorderRadius.circular(28),
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// Screen frame with a big round back button and an optional title.
class KidScaffold extends StatelessWidget {
  const KidScaffold({
    super.key,
    required this.body,
    this.title,
    this.trailing,
    this.showBack = true,
    this.bottom,
  });

  final Widget body;
  final String? title;
  final Widget? trailing;
  final bool showBack;

  /// Pinned below the body, such as the ad strip on menu screens.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: bottom,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                children: [
                  if (showBack)
                    RoundIconButton(
                      icon: Icons.arrow_back_rounded,
                      label: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  const SizedBox(width: 12),
                  if (title != null)
                    Expanded(
                      child: Text(
                        title!,
                        style: Theme.of(context).textTheme.headlineMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    )
                  else
                    const Spacer(),
                  ?trailing,
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 64,
    this.background = Palette.panel,
    this.foreground = Palette.ink,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: Material(
          color: background,
          shape: const CircleBorder(
            side: BorderSide(color: Palette.ink, width: 3),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(icon, size: size * 0.5, color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}

/// A letter on a square tile with its flower stage and an optional lock.
class LetterTile extends StatelessWidget {
  const LetterTile({
    super.key,
    required this.letter,
    required this.stage,
    required this.locked,
    required this.onTap,
  });

  final Letter letter;
  final Stage stage;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Letter ${letter.roman}${locked ? ', locked' : ''}',
      excludeSemantics: true,
      child: Material(
        color: Palette.panel,
        borderRadius: BorderRadius.circular(24),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(color: Palette.line, offset: Offset(0, 5)),
              ],
              color: Palette.panel,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Opacity(
                    opacity: locked ? 0.35 : 1,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 6, 6, 18),
                      child: FittedBox(
                        child: Text(letter.glyph, style: glyphStyle(56)),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 4,
                  child: Text(
                    letter.roman,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                if (stage != Stage.none)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: FlowerIcon(
                      stage: stage,
                      size: 22,
                      seed: letter.id.hashCode,
                    ),
                  ),
                if (locked)
                  const Positioned(
                    top: 6,
                    right: 6,
                    child: Icon(
                      Icons.lock_rounded,
                      color: Palette.soft,
                      size: 22,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A seed, sprout or bloom.
class FlowerIcon extends StatelessWidget {
  const FlowerIcon({
    super.key,
    required this.stage,
    this.size = 32,
    this.seed = 0,
  });

  final Stage stage;
  final double size;
  final int seed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: FlowerPainter(stage, seed)),
  );
}

class FlowerPainter extends CustomPainter {
  FlowerPainter(this.stage, this.seed);

  final Stage stage;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    paintFlower(
      canvas,
      Offset(size.width / 2, size.height),
      size.height,
      stage,
      seed,
    );
  }

  @override
  bool shouldRepaint(FlowerPainter old) =>
      old.stage != stage || old.seed != seed;
}

/// Draws a flower whose stem stands on [base], [height] tall.
void paintFlower(
  Canvas canvas,
  Offset base,
  double height,
  Stage stage,
  int seed,
) {
  final stem = Paint()
    ..color = Palette.leaf
    ..strokeWidth = math.max(1.5, height * 0.08)
    ..strokeCap = StrokeCap.round;
  final leaf = Paint()..color = Palette.leaf;
  switch (stage) {
    case Stage.none:
      canvas.drawCircle(
        base.translate(0, -height * 0.08),
        height * 0.06,
        Paint()..color = Palette.soft.withValues(alpha: 0.35),
      );
    case Stage.seed:
      canvas.drawOval(
        Rect.fromCenter(
          center: base.translate(0, -height * 0.14),
          width: height * 0.32,
          height: height * 0.22,
        ),
        Paint()..color = const Color(0xFF8B5A2B),
      );
    case Stage.sprout:
      final top = base.translate(0, -height * 0.6);
      canvas.drawLine(base, top, stem);
      canvas.drawOval(
        Rect.fromCenter(
          center: top.translate(-height * 0.14, 0),
          width: height * 0.3,
          height: height * 0.16,
        ),
        leaf,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: top.translate(height * 0.14, -height * 0.05),
          width: height * 0.3,
          height: height * 0.16,
        ),
        leaf,
      );
    case Stage.bloom:
      final head = base.translate(0, -height * 0.66);
      canvas.drawLine(base, head, stem);
      canvas.drawOval(
        Rect.fromCenter(
          center: base.translate(height * 0.12, -height * 0.3),
          width: height * 0.26,
          height: height * 0.12,
        ),
        leaf,
      );
      final petal = Paint()
        ..color = Palette.petals[seed.abs() % Palette.petals.length];
      final r = height * 0.15;
      for (var i = 0; i < 5; i++) {
        final a = i * 2 * math.pi / 5 - math.pi / 2;
        canvas.drawCircle(
          head + Offset(math.cos(a), math.sin(a)) * r * 1.2,
          r,
          petal,
        );
      }
      canvas.drawCircle(head, r * 0.8, Paint()..color = Palette.marigold);
  }
}

/// The flower count shown at the top of the home screen.
class FlowerCount extends StatelessWidget {
  const FlowerCount({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$count flowers',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
        decoration: BoxDecoration(
          color: Palette.panel,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FlowerIcon(stage: Stage.bloom, size: 34),
            const SizedBox(width: 6),
            Text('$count', style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}

/// A big "ask a grown-up" card for locked letters. It never shows a price.
Future<void> showLockedSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Palette.panel,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_rounded, size: 64, color: Palette.soft),
            const SizedBox(height: 8),
            Text(
              'This flower bed is still closed.',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'Ask a grown-up to open it.',
              style: Theme.of(context).textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A short line shown under activities, e.g. "Lovely!".
class Cheer extends StatelessWidget {
  const Cheer(this.text, {super.key, this.color = Palette.leaf});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250),
    child: Text(
      text,
      key: ValueKey(text),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(color: color),
    ),
  );
}

String bedLabel(Bed bed) => '${bedTamilName(bed)} · ${bedEnglishName(bed)}';

/// One dot per question in a round, filled for the ones done.
class ProgressDots extends StatelessWidget {
  const ProgressDots({super.key, required this.total, required this.done});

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

/// A big picture that says its word when tapped.
class PictureWord extends StatelessWidget {
  const PictureWord({
    super.key,
    required this.picture,
    required this.english,
    required this.onTap,
    this.size = 96,
    this.word = '',
  });

  final String picture;

  /// The Tamil word, to show its real photo when the app has one.
  final String word;
  final String english;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Picture of $english. Tap to hear the word.',
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: picture.isEmpty
            ? _WordCard(english: english, height: size * 1.2)
            : PictureView(picture, word: word, size: size * 1.15),
      ),
    ),
  );
}

/// Stands in for a picture when a word has none: its English meaning on a
/// card, with a speaker to show that a tap says the word.
class _WordCard extends StatelessWidget {
  const _WordCard({required this.english, required this.height});

  final String english;
  final double height;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      key: const Key('word-card'),
      constraints: BoxConstraints(minHeight: height, minWidth: 180),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Palette.line, width: 3),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.volume_up_rounded, color: Palette.leaf, size: 32),
          const SizedBox(height: 4),
          Text(english, style: text.headlineSmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// The end of a round: a flower, the score and a button to play again.
class RoundDone extends StatelessWidget {
  const RoundDone({
    super.key,
    required this.headline,
    this.detail,
    required this.onAgain,
  });

  final String headline;
  final String? detail;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Panel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FlowerIcon(stage: Stage.bloom, size: 96),
              const SizedBox(height: 8),
              Text(
                headline,
                style: text.headlineMedium,
                textAlign: TextAlign.center,
              ),
              if (detail != null)
                Text(
                  detail!,
                  style: text.titleMedium,
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('play-again'),
                onPressed: onAgain,
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Play again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
