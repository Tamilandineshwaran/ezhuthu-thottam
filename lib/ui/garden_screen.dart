import 'package:material_ui/material_ui.dart';

import '../services/ads.dart';
import 'ad_strip.dart';

import '../app_state.dart';
import '../data/letters.dart';
import '../logic/progress.dart';
import 'learn_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// A sky, two hills and one flower spot for every letter the child has met.
class GardenView extends StatelessWidget {
  const GardenView({super.key, required this.progress, this.compact = false});

  final Progress progress;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final stages = [for (final l in Alphabet.all) progress.stageOf(l)];
    final grown = stages.where((s) => s != Stage.none).length;
    return Semantics(
      label: grown == 0
          ? 'Your garden is waiting for its first flower'
          : 'Your garden has $grown plants',
      child: AspectRatio(
        aspectRatio: compact ? 2.2 : 1.9,
        child: CustomPaint(painter: _GardenPainter(stages)),
      ),
    );
  }
}

class _GardenPainter extends CustomPainter {
  _GardenPainter(this.stages);

  final List<Stage> stages;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Palette.sky, Color(0xFFE3F6FF)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);
    canvas.drawCircle(
      Offset(w * 0.86, h * 0.19),
      h * 0.11,
      Paint()..color = Palette.marigold,
    );
    final back = Path()
      ..moveTo(0, h * 0.62)
      ..cubicTo(w * 0.2, h * 0.5, w * 0.4, h * 0.66, w * 0.55, h * 0.6)
      ..cubicTo(w * 0.7, h * 0.55, w * 0.85, h * 0.62, w, h * 0.58)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(back, Paint()..color = Palette.grass);
    final front = Path()
      ..moveTo(0, h * 0.74)
      ..cubicTo(w * 0.3, h * 0.68, w * 0.6, h * 0.8, w, h * 0.72)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(front, Paint()..color = const Color(0xFF2F8F4E));

    // Spots are spread across the ground in a fixed pattern so each letter
    // keeps its own place as the garden grows.
    final n = stages.length;
    for (var i = 0; i < n; i++) {
      final s = stages[i];
      if (s == Stage.none) continue;
      final x = w * (0.03 + ((i * 97) % 940) / 1000);
      final y = h * (0.66 + ((i * 53) % 300) / 1000);
      final fh = h * (0.1 + ((i * 31) % 60) / 1000);
      paintFlower(canvas, Offset(x, y), fh, s, i);
    }
  }

  @override
  bool shouldRepaint(_GardenPainter old) {
    if (old.stages.length != stages.length) return true;
    for (var i = 0; i < stages.length; i++) {
      if (old.stages[i] != stages[i]) return true;
    }
    return false;
  }
}

class GardenScreen extends StatelessWidget {
  const GardenScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.progress;
    final text = Theme.of(context).textTheme;
    final total = p.totalFlowers;
    return KidScaffold(
      title: 'என் தோட்டம்',
      bottom: const AdStrip(place: AdPlace.garden),
      trailing: FlowerCount(count: total),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: GardenView(progress: p),
          ),
          const SizedBox(height: 12),
          Text(
            total == 0
                ? 'Your garden is waiting. Open a letter to plant your first seed.'
                : 'Learn, trace and play to grow more flowers.',
            style: text.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          for (final bed in Bed.values) ...[
            _BedRow(bed: bed),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _BedRow extends StatelessWidget {
  const _BedRow({required this.bed});

  final Bed bed;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final letters = Alphabet.ofBed(bed);
    final c = app.progress.countsFor(bed);
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(bedTamilName(bed), style: glyphStyle(24)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  bedEnglishName(bed),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Text(
                '${c.bloomed} / ${c.total}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(width: 4),
              const FlowerIcon(stage: Stage.bloom, size: 24),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 2,
            runSpacing: 2,
            children: [
              for (final l in letters)
                Semantics(
                  button: true,
                  label:
                      'Letter ${l.roman}, ${stageWord(app.progress.stageOf(l))}',
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: () {
                      if (!app.canOpen(l)) {
                        showLockedSheet(context);
                        return;
                      }
                      app.speaker.letter(l);
                    },
                    child: SizedBox(
                      width: bed == Bed.uyirmei ? 22 : 30,
                      height: bed == Bed.uyirmei ? 26 : 34,
                      child: FlowerIcon(
                        stage: app.progress.stageOf(l),
                        size: bed == Bed.uyirmei ? 22 : 30,
                        seed: l.id.hashCode,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
