import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/letters.dart';
import '../logic/stroke_guide.dart';
import '../logic/trace_scorer.dart';
import '../services/speech.dart';
import 'learn_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Size of the grid the trace is scored on.
const int traceGrid = 96;

/// Ink width as a share of the pad's side.
const double inkWidth = 0.065;

/// Lays the letter out so it fills about 80% of a square of [side].
({TextPainter painter, Offset offset}) layoutGlyph(String glyph, double side) {
  var painter = TextPainter(
    text: TextSpan(text: glyph, style: glyphStyle(side * 0.6)),
    textDirection: TextDirection.ltr,
  )..layout();
  final scale =
      (side * 0.8) /
      [painter.width, painter.height].reduce((a, b) => a > b ? a : b);
  painter = TextPainter(
    text: TextSpan(text: glyph, style: glyphStyle(side * 0.6 * scale)),
    textDirection: TextDirection.ltr,
  )..layout();
  final offset = Offset(
    (side - painter.width) / 2,
    (side - painter.height) / 2,
  );
  return (painter: painter, offset: offset);
}

void paintInk(Canvas canvas, List<List<Offset>> strokes, double side) {
  final paint = Paint()
    ..color = Palette.kolam
    ..strokeWidth = side * inkWidth
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;
  for (final s in strokes) {
    if (s.isEmpty) continue;
    if (s.length == 1) {
      canvas.drawCircle(
        s.first * side,
        side * inkWidth / 2,
        paint..style = PaintingStyle.fill,
      );
      paint.style = PaintingStyle.stroke;
      continue;
    }
    final path = Path()..moveTo(s.first.dx * side, s.first.dy * side);
    for (final p in s.skip(1)) {
      path.lineTo(p.dx * side, p.dy * side);
    }
    canvas.drawPath(path, paint);
  }
}

Future<Uint8List> _mask(
  void Function(Canvas canvas, double side) draw, {
  int size = traceGrid,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  draw(canvas, size.toDouble());
  final image = await recorder.endRecording().toImage(size, size);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  final rgba = bytes!.buffer.asUint8List();
  final alpha = Uint8List(size * size);
  for (var i = 0; i < alpha.length; i++) {
    alpha[i] = rgba[i * 4 + 3];
  }
  return alpha;
}

/// Scores [strokes] (in 0 to 1 pad coordinates) against [glyph].
Future<TraceScore> scoreStrokes(
  String glyph,
  List<List<Offset>> strokes,
) async {
  final guide = await _mask((canvas, side) {
    final g = layoutGlyph(glyph, side);
    g.painter.paint(canvas, g.offset);
  });
  final ink = await _mask((canvas, side) => paintInk(canvas, strokes, side));
  return scoreTrace(
    guide: guide,
    ink: ink,
    size: traceGrid,
    inkWidthCells: inkWidth * traceGrid,
    strokes: [
      for (final s in strokes)
        [for (final p in s) (p.dx * traceGrid, p.dy * traceGrid)],
    ],
  );
}

/// Grid the guide arrows are worked out on; finer than the scoring grid
/// so the centre line follows the letter closely.
const int guideGrid = 160;

final Map<String, List<List<GuidePoint>>> _guideCache = {};

/// Arrow paths that show which way to trace [glyph], in 0 to 1 pad
/// coordinates, first stroke first.
Future<List<List<GuidePoint>>> guideFor(String glyph) async {
  final cached = _guideCache[glyph];
  if (cached != null) return cached;
  final alpha = await _mask((canvas, side) {
    final g = layoutGlyph(glyph, side);
    g.painter.paint(canvas, g.offset);
  }, size: guideGrid);
  return _guideCache[glyph] = strokeGuide(alpha, guideGrid);
}

/// Draws a numbered start dot and arrows along each guide stroke.
void paintGuide(Canvas canvas, List<List<GuidePoint>> guide, double side) {
  final line = Paint()
    ..color = Palette.leaf.withValues(alpha: 0.35)
    ..strokeWidth = side * 0.012
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  final arrow = Paint()
    ..color = Palette.leaf
    ..strokeWidth = side * 0.014
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;
  final spacing = side * 0.11;
  final head = side * 0.03;
  final starts = <Offset>[];
  for (var i = 0; i < guide.length; i++) {
    final pts = [for (final p in guide[i]) Offset(p.x * side, p.y * side)];
    if (pts.length < 2) continue;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, line);

    // Arrows every [spacing] along the stroke, past the start dot.
    var travelled = 0.0;
    var nextAt = spacing * 0.9;
    for (var j = 1; j < pts.length; j++) {
      final seg = (pts[j] - pts[j - 1]).distance;
      travelled += seg;
      if (travelled < nextAt) continue;
      nextAt += spacing;
      final back = pts[math.max(0, j - 4)];
      final dir = pts[j] - back;
      if (dir.distance == 0) continue;
      final a = math.atan2(dir.dy, dir.dx);
      final tip = pts[j];
      final chevron = Path()
        ..moveTo(
          tip.dx - head * math.cos(a - 0.6),
          tip.dy - head * math.sin(a - 0.6),
        )
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(
          tip.dx - head * math.cos(a + 0.6),
          tip.dy - head * math.sin(a + 0.6),
        );
      canvas.drawPath(chevron, arrow);
    }

    // Start dot with the stroke's number, left out where an earlier
    // stroke's dot already sits, so the numbers don't pile up.
    final r = side * 0.035;
    if (starts.any((s) => (s - pts.first).distance < r * 2.2)) continue;
    starts.add(pts.first);
    canvas.drawCircle(pts.first, r, Paint()..color = Palette.leaf);
    final number = TextPainter(
      text: TextSpan(
        text: '${i + 1}',
        style: TextStyle(
          fontFamily: fontLatin,
          fontWeight: FontWeight.w800,
          fontSize: r * 1.3,
          height: 1,
          color: Palette.panel,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    number.paint(
      canvas,
      pts.first - Offset(number.width / 2, number.height / 2),
    );
  }
}

class TraceScreen extends StatefulWidget {
  const TraceScreen({super.key, required this.letter});

  final Letter letter;

  @override
  State<TraceScreen> createState() => _TraceScreenState();
}

class _TraceScreenState extends State<TraceScreen> {
  late Letter letter = widget.letter;
  final List<List<Offset>> strokes = [];
  String message = '';
  Color messageColor = Palette.leaf;
  bool checking = false;

  /// Arrows that show which way to trace; on unless a grown-up turns
  /// them off with the arrows button.
  bool showArrows = true;
  List<List<GuidePoint>> guide = const [];

  /// Tracing opens full screen: no title bar, and the phone's status and
  /// navigation bars hidden, so the pad is as big as it can be.
  bool full = true;

  @override
  void initState() {
    super.initState();
    _applyFull();
    _loadGuide();
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _applyFull() => SystemChrome.setEnabledSystemUIMode(
    full ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
  );

  void _toggleFull() {
    setState(() => full = !full);
    _applyFull();
  }

  Future<void> _loadGuide() async {
    final glyph = letter.glyph;
    final g = await guideFor(glyph);
    if (mounted && letter.glyph == glyph) setState(() => guide = g);
  }

  void _clear() => setState(() {
    strokes.clear();
    message = '';
  });

  void _go(int dir) {
    final next = stepLetter(AppScope.read(context), letter, dir);
    if (next == null) return;
    setState(() {
      letter = next;
      strokes.clear();
      message = '';
      guide = const [];
    });
    _loadGuide();
  }

  Future<void> _done() async {
    if (checking) return;
    setState(() => checking = true);
    final app = AppScope.read(context);
    final score = await scoreStrokes(letter.glyph, strokes);
    if (!mounted) return;
    if (score.passed) {
      final grew = app.markTraced(letter);
      setState(() {
        message = grew ? 'அருமை! Two new flowers.' : 'அருமை! Lovely tracing.';
        messageColor = Palette.leaf;
      });
      await app.speaker.effect(Sfx.chime);
      await app.speaker.letter(letter);
    } else {
      setState(() {
        message = score.needsMoreInk
            ? 'Keep going. Cover more of the letter.'
            : 'Follow the lines of the letter with your finger.';
        messageColor = Palette.kolam;
      });
    }
    if (mounted) setState(() => checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final leftHanded = app.settings.leftHanded;

    final pad = LayoutBuilder(
      builder: (context, c) {
        final side = c.biggest.shortestSide;
        Offset norm(Offset p) => Offset(
          (p.dx / side).clamp(0.0, 1.0),
          (p.dy / side).clamp(0.0, 1.0),
        );
        return Center(
          child: SizedBox.square(
            dimension: side,
            child: Semantics(
              label:
                  'Tracing pad for letter ${letter.roman}. Draw over the faint letter.',
              child: GestureDetector(
                key: const Key('trace-pad'),
                onPanStart: (d) =>
                    setState(() => strokes.add([norm(d.localPosition)])),
                onPanUpdate: (d) =>
                    setState(() => strokes.last.add(norm(d.localPosition))),
                child: Container(
                  decoration: BoxDecoration(
                    color: Palette.panel,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: const [
                      BoxShadow(color: Palette.line, offset: Offset(0, 6)),
                    ],
                  ),
                  child: CustomPaint(
                    painter: _PadPainter(
                      letter.glyph,
                      strokes,
                      strokes.fold(0, (n, s) => n + s.length),
                      showArrows ? guide : const [],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            if (full) ...[
              RoundIconButton(
                size: 56,
                key: const Key('trace-back'),
                icon: Icons.arrow_back_rounded,
                label: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
            RoundIconButton(
              size: 56,
              key: const Key('trace-prev'),
              icon: Icons.chevron_left_rounded,
              label: 'Previous letter',
              onPressed: () => _go(-1),
            ),
            RoundIconButton(
              size: 56,
              key: const Key('trace-hear'),
              icon: Icons.volume_up_rounded,
              label: 'Hear the letter',
              onPressed: () => app.speaker.letter(letter),
            ),
            RoundIconButton(
              size: 56,
              key: const Key('trace-next'),
              icon: Icons.chevron_right_rounded,
              label: 'Next letter',
              onPressed: () => _go(1),
            ),
            RoundIconButton(
              size: 56,
              key: const Key('trace-arrows'),
              icon: showArrows
                  ? Icons.timeline_rounded
                  : Icons.trending_flat_rounded,
              label: showArrows ? 'Hide the arrows' : 'Show the arrows',
              onPressed: () => setState(() => showArrows = !showArrows),
            ),
            RoundIconButton(
              size: 56,
              key: const Key('trace-fullscreen'),
              icon: full
                  ? Icons.fullscreen_exit_rounded
                  : Icons.fullscreen_rounded,
              label: full ? 'Leave full screen' : 'Full screen',
              onPressed: _toggleFull,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const Key('trace-clear'),
              onPressed: _clear,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Clear'),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              key: const Key('trace-done'),
              onPressed: strokes.isEmpty || checking ? null : _done,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Done'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Cheer(message, color: messageColor),
      ],
    );

    final layout = LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth > c.maxHeight) {
          final children = [
            Expanded(child: pad),
            const SizedBox(width: 16),
            SizedBox(width: 280, child: Center(child: controls)),
          ];
          return Row(
            children: leftHanded ? children.reversed.toList() : children,
          );
        }
        return Column(
          children: [
            Expanded(child: pad),
            const SizedBox(height: 12),
            controls,
          ],
        );
      },
    );

    if (full) {
      return Scaffold(
        body: SafeArea(
          child: Padding(padding: const EdgeInsets.all(8), child: layout),
        ),
      );
    }
    return KidScaffold(
      title: 'எழுதுவோம்',
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: layout,
      ),
    );
  }
}

class _PadPainter extends CustomPainter {
  _PadPainter(this.glyph, this.strokes, this.points, this.guide);

  final String glyph;
  final List<List<Offset>> strokes;
  final List<List<GuidePoint>> guide;

  /// Point count, so the pad repaints as the child draws.
  final int points;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final g = layoutGlyph(glyph, side);
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = const Color(0x33000000),
    );
    g.painter.paint(canvas, g.offset);
    canvas.restore();
    paintGuide(canvas, guide, side);
    paintInk(canvas, strokes, side);
  }

  @override
  bool shouldRepaint(_PadPainter old) =>
      old.glyph != glyph || old.points != points || old.guide != guide;
}
