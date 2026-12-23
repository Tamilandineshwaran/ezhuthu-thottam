import 'dart:async';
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
import 'trace_guide.dart';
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

class _TraceScreenState extends State<TraceScreen>
    with TickerProviderStateMixin {
  late Letter letter = widget.letter;
  final List<List<Offset>> strokes = [];
  String message = '';
  Color messageColor = Palette.leaf;
  bool checking = false;

  /// The guide for the stroke the child is on; on unless a grown-up turns
  /// it off with the arrows button.
  bool showArrows = true;
  GuideTracker tracker = GuideTracker(const []);

  /// True while a finger is on the pad, so the helper dot waits.
  bool touching = false;

  /// Runs the helper dot along the stroke a few times, then rests.
  late final AnimationController ghost = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..addStatusListener(_ghostDone);
  int ghostRuns = 0;
  Timer? _again;

  /// Makes the start dot breathe.
  late final AnimationController pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    // Tracing always opens full screen: the phone's status and navigation
    // bars hide so the pad is as big as it can be.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _loadGuide();
  }

  @override
  void dispose() {
    _again?.cancel();
    ghost.dispose();
    pulse.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  bool get _still => MediaQuery.disableAnimationsOf(context);

  void _ghostDone(AnimationStatus s) {
    if (s != AnimationStatus.completed || !mounted) return;
    ghostRuns++;
    if (ghostRuns < 3 && !touching) {
      _again?.cancel();
      _again = Timer(const Duration(milliseconds: 500), () {
        if (mounted && !touching && !ghost.isAnimating) ghost.forward(from: 0);
      });
    }
  }

  /// Shows the way along the current stroke again.
  void _showTheWay() {
    if (!showArrows || tracker.done || _still) return;
    ghostRuns = 0;
    ghost.forward(from: 0);
    pulse
      ..reset()
      ..forward().then((_) {
        if (mounted) pulse.reverse();
      });
  }

  Future<void> _loadGuide() async {
    final glyph = letter.glyph;
    final g = await guideFor(glyph);
    if (!mounted || letter.glyph != glyph) return;
    setState(() => tracker = GuideTracker(g));
    _showTheWay();
  }

  void _clear() {
    setState(() {
      strokes.clear();
      message = '';
      tracker.reset();
    });
    _showTheWay();
  }

  void _go(int dir) {
    final next = stepLetter(AppScope.read(context), letter, dir);
    if (next == null) return;
    setState(() {
      letter = next;
      strokes.clear();
      message = '';
      tracker = GuideTracker(const []);
    });
    ghost.reset();
    _loadGuide();
  }

  void _start(Offset p) {
    touching = true;
    ghost.stop();
    setState(() => strokes.add([p]));
    _follow(p);
  }

  void _move(Offset p) {
    setState(() => strokes.last.add(p));
    _follow(p);
  }

  void _end() {
    touching = false;
    if (!tracker.done && tracker.along == 0) _showTheWay();
  }

  void _follow(Offset p) {
    if (!showArrows) return;
    if (tracker.follow(p)) {
      HapticFeedback.lightImpact();
      if (tracker.done) {
        setState(() {
          message = 'Now tap Done!';
          messageColor = Palette.leaf;
        });
      }
    }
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
        final inset = Offset((c.maxWidth - side) / 2, (c.maxHeight - side) / 2);
        Offset norm(Offset p) => Offset(
          ((p.dx - inset.dx) / side).clamp(0.0, 1.0),
          ((p.dy - inset.dy) / side).clamp(0.0, 1.0),
        );
        return Semantics(
          label:
              'Tracing pad for letter ${letter.roman}. Draw over the faint letter.',
          child: GestureDetector(
            key: const Key('trace-pad'),
            onPanStart: (d) => _start(norm(d.localPosition)),
            onPanUpdate: (d) => _move(norm(d.localPosition)),
            onPanEnd: (_) => _end(),
            onPanCancel: _end,
            child: Container(
              decoration: BoxDecoration(
                color: Palette.panel,
                borderRadius: BorderRadius.circular(32),
                boxShadow: softShadow(),
              ),
              child: AnimatedBuilder(
                animation: Listenable.merge([ghost, pulse]),
                builder: (context, _) => CustomPaint(
                  size: Size.infinite,
                  painter: _PadPainter(
                    glyph: letter.glyph,
                    strokes: strokes,
                    points: strokes.fold(0, (n, s) => n + s.length),
                    tracker: showArrows ? tracker : null,
                    step: tracker.stroke,
                    ghost: ghost.isAnimating ? ghost.value : -1,
                    pulse: pulse.value,
                    inset: inset,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    final strokeDots = tracker.strokes.length < 2 || !showArrows
        ? const SizedBox.shrink()
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < tracker.strokes.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == tracker.stroke ? 22 : 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: i < tracker.stroke
                        ? Palette.leaf
                        : i == tracker.stroke
                        ? Palette.marigold
                        : Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: softShadow(),
                  ),
                ),
            ],
          );

    final topBar = Row(
      children: [
        RoundIconButton(
          size: 48,
          key: const Key('trace-back'),
          icon: Icons.arrow_back_rounded,
          label: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const Spacer(),
        _LetterSwitch(
          letter: letter,
          onPrev: () => _go(-1),
          onNext: () => _go(1),
        ),
        const Spacer(),
        RoundIconButton(
          size: 48,
          key: const Key('trace-hear'),
          icon: Icons.volume_up_rounded,
          label: 'Hear the letter',
          onPressed: () => app.speaker.letter(letter),
        ),
        const SizedBox(width: 8),
        RoundIconButton(
          size: 48,
          key: const Key('trace-arrows'),
          icon: showArrows
              ? Icons.near_me_rounded
              : Icons.near_me_disabled_rounded,
          label: showArrows ? 'Hide the arrows' : 'Show the arrows',
          onPressed: () {
            setState(() => showArrows = !showArrows);
            if (showArrows) _showTheWay();
          },
        ),
      ],
    );

    final bottomBar = Row(
      children: [
        RoundIconButton(
          size: 56,
          key: const Key('trace-clear'),
          icon: Icons.refresh_rounded,
          label: 'Clear',
          onPressed: _clear,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              strokeDots,
              if (message.isNotEmpty) ...[
                const SizedBox(height: 4),
                FittedBox(child: Cheer(message, color: messageColor)),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        FilledButton.icon(
          key: const Key('trace-done'),
          onPressed: strokes.isEmpty || checking ? null : _done,
          icon: const Icon(Icons.check_rounded),
          label: const Text('Done'),
        ),
      ],
    );

    final layout = LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth > c.maxHeight) {
          final side = SizedBox(
            width: 240,
            child: Column(
              children: [
                topBar,
                const Spacer(),
                strokeDots,
                const SizedBox(height: 8),
                Cheer(message, color: messageColor),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    RoundIconButton(
                      size: 56,
                      key: const Key('trace-clear'),
                      icon: Icons.refresh_rounded,
                      label: 'Clear',
                      onPressed: _clear,
                    ),
                    FilledButton.icon(
                      key: const Key('trace-done'),
                      onPressed: strokes.isEmpty || checking ? null : _done,
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Done'),
                    ),
                  ],
                ),
              ],
            ),
          );
          final children = [
            Expanded(child: pad),
            const SizedBox(width: 12),
            side,
          ];
          return Row(
            children: leftHanded ? children.reversed.toList() : children,
          );
        }
        return Column(
          children: [
            topBar,
            const SizedBox(height: 10),
            Expanded(child: pad),
            const SizedBox(height: 10),
            bottomBar,
          ],
        );
      },
    );

    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Padding(padding: const EdgeInsets.all(10), child: layout),
        ),
      ),
    );
  }
}

/// The letter being traced, with arrows either side to change it.
class _LetterSwitch extends StatelessWidget {
  const _LetterSwitch({
    required this.letter,
    required this.onPrev,
    required this.onNext,
  });

  final Letter letter;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    Widget arrow(Key key, IconData icon, String label, VoidCallback onTap) =>
        Semantics(
          button: true,
          label: label,
          child: IconButton(
            key: key,
            onPressed: onTap,
            icon: Icon(icon, size: 30, color: Palette.ink),
          ),
        );
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        boxShadow: softShadow(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          arrow(
            const Key('trace-prev'),
            Icons.chevron_left_rounded,
            'Previous letter',
            onPrev,
          ),
          Text(letter.glyph, style: glyphStyle(26, color: Palette.leafDark)),
          arrow(
            const Key('trace-next'),
            Icons.chevron_right_rounded,
            'Next letter',
            onNext,
          ),
        ],
      ),
    );
  }
}

class _PadPainter extends CustomPainter {
  _PadPainter({
    required this.glyph,
    required this.strokes,
    required this.points,
    required this.tracker,
    required this.step,
    required this.ghost,
    required this.pulse,
    required this.inset,
  });

  final String glyph;
  final List<List<Offset>> strokes;
  final GuideTracker? tracker;

  /// Point count and guide position, so the pad repaints as the child
  /// draws.
  final int points;
  final int step;
  final double ghost;
  final double pulse;

  /// Where the letter's square sits inside the pad.
  final Offset inset;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    canvas.save();
    canvas.translate(inset.dx, inset.dy);
    final g = layoutGlyph(glyph, side);
    canvas.saveLayer(
      Offset.zero & Size.square(side),
      Paint()..color = const Color(0x2E000000),
    );
    g.painter.paint(canvas, g.offset);
    canvas.restore();
    final t = tracker;
    if (t != null) {
      paintLiveGuide(canvas, t, side, ghost: ghost, pulse: pulse);
    }
    paintInk(canvas, strokes, side);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PadPainter old) => true;
}
