import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/friends.dart';
import '../data/kutti_lines.dart';
import '../data/pet_items.dart';
import '../logic/pet.dart';
import '../services/speech.dart';
import 'friend_painters.dart';
import 'theme.dart';
import 'widgets.dart';

/// What Kutti is busy with.
enum KuttiMood { idle, happy, eating, playing, singing }

/// Kutti's corner: a baby elephant the child looks after with the flowers
/// they grow. Tapping Kutti makes it laugh; treats, toys and outfits are got
/// with flowers and unlocked by blooming letters.
class PetScreen extends StatefulWidget {
  const PetScreen({super.key});

  /// Seconds without a touch before Kutti dozes off.
  static const int sleepAfterSeconds = 25;

  @override
  State<PetScreen> createState() => _PetScreenState();
}

class _PetScreenState extends State<PetScreen> with TickerProviderStateMixin {
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();
  late final AnimationController _act = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  final Stopwatch _sinceTouch = Stopwatch()..start();

  KuttiMood mood = KuttiMood.idle;
  PetItem? using;
  String bubble = KuttiSays.hello;

  /// A second, smaller line under what Kutti says: a saying's meaning.
  String? bubbleNote;
  PetItemKind tab = PetItemKind.treat;

  /// Sayings in a shuffled order, so Kutti doesn't repeat one too soon.
  late final List<Saying> _sayings = [...sayings]..shuffle(math.Random());
  int _nextSaying = 0;

  /// The rhyme Kutti is singing, and which line.
  Rhyme? song;
  int songLine = 0;
  int _songToken = 0;
  Speaker? _speaker;

  @override
  void initState() {
    super.initState();
    _act.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(() {
          mood = KuttiMood.idle;
          using = null;
        });
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final app = AppScope.read(context);
      setState(() => bubble = app.friend.hello);
      app.speaker.phrase(app.friend.hello, kutti: true);
      app.prepareBonus();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speaker = AppScope.read(context).speaker;
  }

  @override
  void dispose() {
    if (song != null) {
      _songToken++;
      _speaker?.stop();
    }
    _idle.dispose();
    _act.dispose();
    super.dispose();
  }

  bool get _asleep =>
      mood == KuttiMood.idle &&
      _sinceTouch.elapsed.inSeconds >= PetScreen.sleepAfterSeconds;

  void _start(
    KuttiMood m,
    String say, {
    PetItem? item,
    Duration? length,
    String? note,
  }) {
    final app = AppScope.read(context);
    if (song != null) _stopSong();
    final wasAsleep = _asleep;
    _sinceTouch
      ..reset()
      ..start();
    setState(() {
      mood = m;
      using = item;
      bubble = wasAsleep ? KuttiSays.wake : say;
      bubbleNote = wasAsleep ? null : note;
    });
    _act.duration = length ?? const Duration(milliseconds: 1400);
    _act.forward(from: 0);
    app.speaker.phrase(wasAsleep ? KuttiSays.wake : say, kutti: true);
  }

  /// Kutti recites the next classic line and shows what it means.
  void _talk() {
    final saying = _sayings[_nextSaying % _sayings.length];
    _nextSaying++;
    _start(
      KuttiMood.happy,
      saying.tamil,
      note: '${saying.english}\n${saying.source}',
      length: const Duration(milliseconds: 4200),
    );
  }

  Future<void> _chooseSong() async {
    final app = AppScope.read(context);
    final picked = await showModalBottomSheet<Rhyme>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Palette.panel,
      showDragHandle: true,
      builder: (_) => _SongSheet(bloomed: app.progress.bloomedLetters),
    );
    if (picked != null && mounted) _sing(picked);
  }

  /// Kutti sings [r] line by line, lighting up the line being sung.
  Future<void> _sing(Rhyme r) async {
    final speaker = AppScope.read(context).speaker;
    if (song != null) _stopSong();
    final token = ++_songToken;
    _act.stop();
    setState(() {
      song = r;
      songLine = 0;
      mood = KuttiMood.singing;
      using = null;
    });
    speaker.music(true);
    for (var i = 0; i < r.lines.length; i++) {
      if (!mounted || token != _songToken) return;
      _sinceTouch
        ..reset()
        ..start();
      setState(() => songLine = i);
      await Future.wait([
        speaker.line(r.lines[i], asset: r.lineAsset(i), sing: true),
        Future<void>.delayed(const Duration(milliseconds: 1500)),
      ]);
    }
    if (!mounted || token != _songToken) return;
    speaker.music(false);
    setState(() {
      song = null;
      mood = KuttiMood.idle;
      bubble = KuttiSays.thanks;
      bubbleNote = null;
    });
    _sinceTouch
      ..reset()
      ..start();
  }

  void _stopSong() {
    _songToken++;
    _speaker?.stop();
    setState(() {
      song = null;
      mood = KuttiMood.idle;
    });
  }

  void _tapKutti(Offset local, Size box) {
    final p = Offset(local.dx / box.width, local.dy / box.height);
    final onHead = (p - const Offset(0.5, 0.4)).distance < 0.24;
    _start(KuttiMood.happy, onHead ? KuttiSays.laugh : KuttiSays.tickle);
  }

  void _use(PetItem item) {
    final app = AppScope.read(context);
    switch (item.kind) {
      case PetItemKind.treat:
        _start(
          KuttiMood.eating,
          '${item.tamil}! ${KuttiSays.yummy}',
          item: item,
          length: const Duration(milliseconds: 2200),
        );
      case PetItemKind.toy:
        if (item.id == 'drum') app.speaker.effect(Sfx.chime);
        _start(
          KuttiMood.playing,
          '${item.tamil}!',
          item: item,
          length: const Duration(milliseconds: 3200),
        );
      case PetItemKind.outfit:
        app.toggleWear(item);
        _start(
          KuttiMood.happy,
          app.pet.wearing == item.id
              ? '${item.tamil}! ${KuttiSays.thanks}'
              : KuttiSays.laugh,
        );
    }
  }

  Future<void> _tapItem(PetItem item) async {
    final app = AppScope.read(context);
    if (app.pet.has(item)) {
      _use(item);
      return;
    }
    app.speaker.phrase(item.tamil, kutti: true);
    final got = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Palette.panel,
      showDragHandle: true,
      builder: (_) => AppScope(
        state: app,
        child: _ItemSheet(item: item),
      ),
    );
    if (got == true && mounted) {
      _start(KuttiMood.happy, '${item.tamil}! ${KuttiSays.thanks}');
      app.speaker.effect(Sfx.bloom);
    }
  }

  /// A bonus flower. With ads, a second screen marked as an ad asks first,
  /// so a video never starts from one tap.
  Future<void> _tapBonus() async {
    final app = AppScope.read(context);
    if (app.bonusNeedsVideo) {
      final watch = await showModalBottomSheet<bool>(
        context: context,
        backgroundColor: Palette.panel,
        showDragHandle: true,
        builder: (_) => const _BonusSheet(),
      );
      if (watch != true || !mounted) return;
      if (song != null) _stopSong();
      await app.speaker.stop();
    }
    final got = await app.takeBonus();
    if (got && mounted) {
      _start(KuttiMood.happy, 'நன்றி! A bonus flower!');
      app.speaker.effect(Sfx.bloom);
    }
  }

  /// Plays with [f] if it has come, or says how many letters must bloom.
  Future<void> _tapFriend(Friend f) async {
    final app = AppScope.read(context);
    if (f.id == app.friend.id) return;
    if (app.chooseFriend(f)) {
      if (song != null) _stopSong();
      _start(KuttiMood.happy, f.hello);
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Palette.panel,
      showDragHandle: true,
      builder: (_) =>
          _FriendSheet(friend: f, bloomed: app.progress.bloomedLetters),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final friend = app.friend;
    final look = friendLayouts[friend.id] ?? friendLayouts['kutti']!;
    final wearing = app.pet.wearing == null
        ? null
        : petItemsById[app.pet.wearing!];

    final scene = LayoutBuilder(
      builder: (context, c) {
        final side = math.min(c.maxWidth, c.maxHeight * 0.92);
        final box = Size(side, side);
        return AnimatedBuilder(
          animation: Listenable.merge([_idle, _act]),
          builder: (context, _) {
            final asleep = _asleep;
            final act = _act.isAnimating ? _act.value : 0.0;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Palette.sky, Color(0xFFDDF3FF), Palette.grass],
                        stops: [0, 0.62, 0.63],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: (c.maxWidth - side) / 2,
                  bottom: 0,
                  width: side,
                  height: side,
                  child: Semantics(
                    button: true,
                    label: '${friend.roman} the ${friend.animal}. Tap to play.',
                    child: GestureDetector(
                      key: const Key('kutti'),
                      onTapUp: (d) => _tapKutti(d.localPosition, box),
                      child: CustomPaint(
                        painter: friendPainter(
                          friend.id,
                          idle: _idle.value,
                          act: act,
                          mood: mood,
                          asleep: asleep,
                        ),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            if (wearing != null)
                              _Worn(
                                item: wearing,
                                side: side,
                                bob: _bob(act),
                                look: look,
                              ),
                            if (using != null)
                              _InUse(
                                item: using!,
                                side: side,
                                t: act,
                                look: look,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (song != null)
                  Positioned(
                    top: 10,
                    left: 12,
                    right: 12,
                    child: Center(
                      child: _Lyrics(
                        rhyme: song!,
                        line: songLine,
                        onStop: _stopSong,
                      ),
                    ),
                  )
                else if (!asleep &&
                    (mood != KuttiMood.idle ||
                        _sinceTouch.elapsed.inSeconds < 4))
                  Positioned(
                    top: 10,
                    left: 12,
                    right: 12,
                    child: Center(
                      child: _Bubble(text: bubble, note: bubbleNote),
                    ),
                  ),
                if (song != null)
                  for (final (n, x) in const [(0, 0.08), (1, 0.8)])
                    Positioned(
                      left: (c.maxWidth - side) / 2 + side * x,
                      bottom:
                          side * (0.45 + 0.3 * ((_idle.value * 2 + n / 2) % 1)),
                      child: Opacity(
                        opacity: 1 - ((_idle.value * 2 + n / 2) % 1),
                        child: Text(
                          n.isEven ? '🎵' : '🎶',
                          style: TextStyle(fontSize: side * 0.09),
                        ),
                      ),
                    ),
                Positioned(
                  left: 10,
                  bottom: 10,
                  child: _StageButton(
                    key: const Key('kutti-talk'),
                    emoji: '💬',
                    label: 'Kutti says a Tamil saying',
                    onTap: _talk,
                  ),
                ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: _StageButton(
                    key: const Key('kutti-sing'),
                    emoji: '🎵',
                    label: song == null
                        ? 'Kutti sings a rhyme'
                        : 'Stop the song',
                    onTap: song == null ? _chooseSong : _stopSong,
                  ),
                ),
                if (asleep)
                  Positioned(
                    left: (c.maxWidth - side) / 2 + side * 0.66,
                    bottom:
                        side *
                        (0.72 + 0.04 * math.sin(_idle.value * 2 * math.pi)),
                    child: Text(
                      'Z z z',
                      style: glyphStyle(side * 0.07, color: Palette.soft),
                    ),
                  ),
                if (mood == KuttiMood.happy)
                  for (var h = 0; h < 3; h++)
                    Positioned(
                      left: (c.maxWidth - side) / 2 + side * (0.25 + 0.25 * h),
                      bottom: side * (0.6 + 0.35 * act) + h * 8,
                      child: Opacity(
                        opacity: (1 - act).clamp(0.0, 1.0),
                        child: Icon(
                          Icons.favorite_rounded,
                          color: Palette.kolam,
                          size: side * 0.07,
                        ),
                      ),
                    ),
              ],
            );
          },
        );
      },
    );

    final tabs = Row(
      children: [
        for (final (kind, tamil, english, emoji) in const [
          (PetItemKind.treat, 'உணவு', 'Treats', '🍌'),
          (PetItemKind.toy, 'விளையாட்டு', 'Toys', '⚽'),
          (PetItemKind.outfit, 'அலங்காரம்', 'Dress up', '👑'),
        ])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _TabPill(
                key: Key('pet-tab-${kind.name}'),
                label: english,
                tamil: tamil,
                emoji: emoji,
                selected: tab == kind,
                onTap: () => setState(() => tab = kind),
              ),
            ),
          ),
      ],
    );

    final tray = Row(
      children: [
        for (final item in petItemsOf(tab))
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _ItemTile(
                item: item,
                state: app.checkPetItem(item),
                worn: app.pet.wearing == item.id,
                onTap: () => _tapItem(item),
              ),
            ),
          ),
      ],
    );

    final pals = SizedBox(
      height: 64,
      child: Row(
        children: [
          for (final f in friends)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _FriendTile(
                  friend: f,
                  here: f.id == friend.id,
                  open: app.canMeet(f),
                  onTap: () => _tapFriend(f),
                ),
              ),
            ),
        ],
      ),
    );

    return KidScaffold(
      title: friend.name,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (app.bonusOffered) ...[
            RoundIconButton(
              key: const Key('bonus-flower'),
              icon: Icons.add_rounded,
              label: 'Bonus flower',
              size: 48,
              background: Palette.marigold,
              onPressed: _tapBonus,
            ),
            const SizedBox(width: 8),
          ],
          FlowerCount(key: const Key('pet-flowers'), count: app.flowersToSpend),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: scene),
            const SizedBox(height: 10),
            pals,
            const SizedBox(height: 10),
            tabs,
            const SizedBox(height: 10),
            SizedBox(height: 132, child: tray),
          ],
        ),
      ),
    );
  }

  double _bob(double act) =>
      mood == KuttiMood.happy ? -math.sin(act * math.pi * 3).abs() * 0.04 : 0;
}

/// Draws Kutti, a round grey-blue baby elephant with pink ears, facing the
/// child. Every part moves a little so Kutti feels alive.
class KuttiPainter extends CustomPainter {
  KuttiPainter({
    required this.idle,
    required this.act,
    required this.mood,
    required this.asleep,
  });

  /// 0 to 1, looping every few seconds.
  final double idle;

  /// 0 to 1 through the current action.
  final double act;
  final KuttiMood mood;
  final bool asleep;

  static const Color skin = Color(0xFF9DB4C8);
  static const Color skinDark = Color(0xFF6E8599);
  static const Color earPink = Color(0xFFF7B6C8);
  static const Color cheek = Color(0xFFFF8FAB);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final tau = 2 * math.pi;
    final breathe = asleep ? 0.02 : 0.012;
    final b = 1 + breathe * math.sin(idle * tau * 2);
    final hop = switch (mood) {
      KuttiMood.happy => -math.sin(act * math.pi * 3).abs() * 0.04,
      KuttiMood.playing => -math.sin(act * math.pi * 6).abs() * 0.025,
      KuttiMood.singing => -math.sin(idle * tau * 4).abs() * 0.015,
      _ => 0.0,
    };
    Offset at(double x, double y) => Offset(x * s, (y + hop) * s);
    final fill = Paint()..color = skin;
    final line = Paint()
      ..color = skinDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.012;

    // Shadow on the grass.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0.5 * s, 0.93 * s),
        width: s * (0.56 - hop),
        height: s * 0.07,
      ),
      Paint()..color = const Color(0x33000000),
    );

    // Legs.
    for (final x in [0.36, 0.56]) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(x * s, (0.76 + hop) * s, s * 0.09, s * 0.16 - hop * s),
        Radius.circular(s * 0.04),
      );
      canvas.drawRRect(r, fill);
      canvas.drawRRect(r, line);
    }

    // Body.
    final body = Rect.fromCenter(
      center: at(0.5, 0.68),
      width: s * 0.5 * b,
      height: s * 0.34 * b,
    );
    canvas.drawOval(body, fill);
    canvas.drawOval(body, line);

    // Ears flap gently, and fast when Kutti is happy.
    final flapSpeed = switch (mood) {
      KuttiMood.happy => 8.0,
      KuttiMood.singing => 4.0,
      _ => 2.0,
    };
    final flap =
        1 +
        0.08 *
            math.sin(
              idle * tau * flapSpeed + (mood == KuttiMood.happy ? act * 20 : 0),
            );
    for (final side in [-1.0, 1.0]) {
      final c = at(0.5 + side * 0.22, 0.4);
      final outer = Rect.fromCenter(
        center: c,
        width: s * 0.26 * flap,
        height: s * 0.3,
      );
      canvas.drawOval(outer, fill);
      canvas.drawOval(outer, line);
      canvas.drawOval(
        Rect.fromCenter(
          center: c + Offset(side * s * 0.015, 0),
          width: s * 0.17 * flap,
          height: s * 0.21,
        ),
        Paint()..color = earPink,
      );
    }

    // Head.
    final head = at(0.5, 0.4);
    canvas.drawCircle(head, s * 0.2, fill);
    canvas.drawCircle(head, s * 0.2, line);

    // Eyes: closed when asleep, blinking now and then otherwise.
    final blink = asleep || (idle % 0.5) < 0.03;
    final happyEyes =
        mood == KuttiMood.happy ||
        mood == KuttiMood.eating ||
        mood == KuttiMood.singing;
    for (final side in [-1.0, 1.0]) {
      final e = at(0.5 + side * 0.075, 0.38);
      if (blink || happyEyes) {
        // A closed or smiling eye is a small arc.
        final arc = Path()
          ..addArc(
            Rect.fromCenter(center: e, width: s * 0.06, height: s * 0.05),
            happyEyes && !blink ? math.pi : 0,
            math.pi,
          );
        canvas.drawPath(
          arc,
          Paint()
            ..color = Palette.ink
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = s * 0.014,
        );
      } else {
        canvas.drawCircle(e, s * 0.03, Paint()..color = Palette.ink);
        canvas.drawCircle(
          e + Offset(s * 0.01, -s * 0.01),
          s * 0.01,
          Paint()..color = Colors.white,
        );
      }
      canvas.drawCircle(
        at(0.5 + side * 0.12, 0.45),
        s * 0.028,
        Paint()..color = cheek.withValues(alpha: 0.6),
      );
    }

    // Trunk: sways when idle, curls up to the mouth when eating, and swings
    // high when playing.
    final sway = 0.03 * math.sin(idle * tau);
    final double lift = switch (mood) {
      KuttiMood.eating => 0.85 + 0.15 * math.sin(act * math.pi * 8),
      KuttiMood.playing => 0.6 + 0.4 * math.sin(act * math.pi * 6),
      KuttiMood.happy => 0.5,
      KuttiMood.singing => 0.35 + 0.15 * math.sin(idle * tau * 2),
      _ => 0.0,
    };
    final base = at(0.5, 0.47);
    final tip = Offset.lerp(at(0.5 + sway, 0.7), at(0.62, 0.5), lift)!;
    final ctrl = Offset.lerp(at(0.47 + sway, 0.6), at(0.6, 0.62), lift)!;
    final trunk = Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, tip.dx, tip.dy);
    canvas.drawPath(
      trunk,
      Paint()
        ..color = skinDark
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * 0.085,
    );
    canvas.drawPath(
      trunk,
      Paint()
        ..color = skin
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * 0.065,
    );

    // Mouth, beside the trunk: chews when eating.
    final open = switch (mood) {
      KuttiMood.eating => 0.5 + 0.5 * math.sin(act * math.pi * 10),
      KuttiMood.singing => 0.6 + 0.4 * math.sin(idle * tau * 6),
      _ => 0.0,
    };
    canvas.drawArc(
      Rect.fromCenter(
        center: at(0.43, 0.5),
        width: s * 0.06,
        height: s * (0.03 + 0.03 * open),
      ),
      0,
      math.pi,
      false,
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * 0.012,
    );
  }

  @override
  bool shouldRepaint(KuttiPainter old) =>
      old.idle != idle ||
      old.act != act ||
      old.mood != mood ||
      old.asleep != asleep;
}

/// The outfit Kutti has on, drawn over the head.
class _Worn extends StatelessWidget {
  const _Worn({
    required this.item,
    required this.side,
    required this.bob,
    required this.look,
  });

  final PetItem item;
  final double side;
  final double bob;
  final FriendLayout look;

  @override
  Widget build(BuildContext context) {
    // Placed for Kutti's head, then moved and scaled to this friend's head.
    final (kx, ky, ksize) = switch (item.id) {
      'glasses' => (0.5, 0.38, 0.2),
      'flower' => (0.62, 0.22, 0.12),
      _ => (0.5, 0.2, 0.18),
    };
    final k = look.headRadius / 0.2;
    final x = look.head.dx + (kx - 0.5) * k;
    final y = look.head.dy + (ky - 0.4) * k;
    final size = ksize * k;
    return Positioned(
      left: side * x - side * size * 0.6,
      top: side * (y + bob) - side * size * 0.6,
      width: side * size * 1.2,
      height: side * size * 1.2,
      child: IgnorePointer(
        child: FittedBox(child: Text(item.emoji, key: Key('worn-${item.id}'))),
      ),
    );
  }
}

/// A treat being eaten or a toy being played with.
class _InUse extends StatelessWidget {
  const _InUse({
    required this.item,
    required this.side,
    required this.t,
    required this.look,
  });

  final PetItem item;
  final double side;
  final double t;
  final FriendLayout look;

  @override
  Widget build(BuildContext context) {
    double x, y, size = 0.14, opacity = 1;
    switch (item.kind) {
      case PetItemKind.treat:
        // Held at the trunk's tip, shrinking bite by bite.
        x = look.treat.dx;
        y = look.treat.dy;
        size = 0.14 * (1 - t * 0.85);
        opacity = t > 0.9 ? (1 - t) * 10 : 1;
      case PetItemKind.toy:
        switch (item.id) {
          case 'ball':
            x = 0.2 + 0.6 * (0.5 - 0.5 * math.cos(t * math.pi * 2));
            y = 0.86 - 0.25 * math.sin(t * math.pi * 6).abs();
          case 'balloon':
            x = 0.66 + 0.04 * math.sin(t * math.pi * 4);
            y = 0.3 - 0.15 * t;
          case 'kite':
            x = 0.5 + 0.3 * math.sin(t * math.pi * 2);
            y = 0.14 + 0.06 * math.sin(t * math.pi * 4);
          default:
            x = 0.5;
            y = 0.86;
            size = 0.16 * (1 + 0.1 * math.sin(t * math.pi * 12).abs());
        }
      case PetItemKind.outfit:
        return const SizedBox.shrink();
    }
    return Positioned(
      left: side * (x - size / 2),
      top: side * (y - size / 2),
      width: side * size,
      height: side * size,
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: FittedBox(
            child: Text(item.emoji, key: Key('using-${item.id}')),
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, this.note});

  final String text;
  final String? note;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('kutti-says'),
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [
        BoxShadow(
          color: Color(0x22000000),
          offset: Offset(0, 3),
          blurRadius: 4,
        ),
      ],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text, style: glyphStyle(22), textAlign: TextAlign.center),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              note!,
              key: const Key('kutti-says-note'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: Palette.soft),
            ),
          ),
      ],
    ),
  );
}

/// The words of the song, with the line being sung lit up.
class _Lyrics extends StatelessWidget {
  const _Lyrics({
    required this.rhyme,
    required this.line,
    required this.onStop,
  });

  final Rhyme rhyme;
  final int line;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('kutti-lyrics'),
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [
        BoxShadow(
          color: Color(0x22000000),
          offset: Offset(0, 3),
          blurRadius: 4,
        ),
      ],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${rhyme.emoji} ${rhyme.title}',
          style: glyphStyle(15, color: Palette.soft),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          rhyme.lines[line],
          key: const Key('song-line'),
          style: glyphStyle(24, color: Palette.leaf),
          textAlign: TextAlign.center,
        ),
        if (line + 1 < rhyme.lines.length)
          Text(
            rhyme.lines[line + 1],
            style: glyphStyle(17, color: Palette.soft.withValues(alpha: 0.6)),
            textAlign: TextAlign.center,
          ),
      ],
    ),
  );
}

/// A round button on Kutti's stage.
class _StageButton extends StatelessWidget {
  const _StageButton({
    super.key,
    required this.emoji,
    required this.label,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: Colors.white,
      elevation: 6,
      shadowColor: Palette.soft.withValues(alpha: 0.5),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 64,
          height: 64,
          child: Center(
            child: Text(emoji, style: const TextStyle(fontSize: 30)),
          ),
        ),
      ),
    ),
  );
}

/// Kutti's songs: the ones learnt so far, and what unlocks the rest.
class _SongSheet extends StatelessWidget {
  const _SongSheet({required this.bloomed});

  final int bloomed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'பாட்டு பாடுவோம்',
              style: glyphStyle(24),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            for (final r in rhymes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  key: Key('rhyme-${r.id}'),
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: bloomed >= r.bloomsNeeded
                        ? () => Navigator.of(context).pop(r)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Text(r.emoji, style: const TextStyle(fontSize: 34)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.title, style: glyphStyle(20)),
                                Text(r.english, style: text.bodyMedium),
                              ],
                            ),
                          ),
                          if (bloomed < r.bloomsNeeded) ...[
                            const Icon(Icons.lock_rounded, color: Palette.soft),
                            const SizedBox(width: 4),
                            Text(
                              '${r.bloomsNeeded}',
                              key: Key('rhyme-lock-${r.id}'),
                              style: text.titleMedium,
                            ),
                          ] else
                            const Icon(
                              Icons.play_circle_fill_rounded,
                              color: Palette.leaf,
                              size: 36,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Text(
              'Grow more letters to a full flower to teach Kutti new songs.',
              style: text.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    super.key,
    required this.label,
    required this.tamil,
    required this.emoji,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String tamil;
  final String emoji;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: selected ? Palette.leaf : Palette.panel,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          child: FittedBox(
            child: Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 6),
                Text(
                  tamil,
                  style: glyphStyle(
                    18,
                    color: selected ? Colors.white : Palette.ink,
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

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.item,
    required this.state,
    required this.worn,
    required this.onTap,
  });

  final PetItem item;
  final GetResult state;
  final bool worn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final owned = state == GetResult.alreadyHave;
    final locked = state == GetResult.needsBlooms;
    final label = owned
        ? item.english
        : locked
        ? '${item.english}, locked'
        : '${item.english}, ${item.price} flowers';
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        key: Key('pet-item-${item.id}'),
        color: worn ? Palette.rightBg : Palette.panel,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                Expanded(
                  child: Opacity(
                    opacity: locked ? 0.35 : 1,
                    child: FittedBox(child: Text(item.emoji)),
                  ),
                ),
                FittedBox(child: Text(item.tamil, style: glyphStyle(16))),
                const SizedBox(height: 2),
                SizedBox(
                  height: 26,
                  child: owned
                      ? Icon(
                          worn
                              ? Icons.check_circle_rounded
                              : Icons.touch_app_rounded,
                          color: Palette.leaf,
                        )
                      : FittedBox(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                locked
                                    ? Icons.lock_rounded
                                    : Icons.local_florist_rounded,
                                color: locked ? Palette.soft : Palette.kolam,
                                size: 20,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                locked
                                    ? '${item.bloomsNeeded}'
                                    : '${item.price}',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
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

/// Shows an item the child doesn't have yet: its word, its first letter, and
/// what it takes to get it.
class _ItemSheet extends StatelessWidget {
  const _ItemSheet({required this.item});

  final PetItem item;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final state = app.checkPetItem(item);
    final text = Theme.of(context).textTheme;
    final first = item.firstLetter;
    final rest = item.tamil.substring(first.length);

    final Widget action = switch (state) {
      GetResult.got => FilledButton.icon(
        key: const Key('pet-get'),
        onPressed: () {
          final r = app.getPetItem(item);
          Navigator.of(context).pop(r == GetResult.got);
        },
        icon: const Icon(Icons.local_florist_rounded),
        label: Text('Get it for ${item.price}'),
      ),
      GetResult.needsBlooms => Text(
        'Bloom ${item.bloomsNeeded} letters to unlock. '
        'You have ${app.progress.bloomedLetters}. Play the letter games to make them bloom.',
        key: const Key('pet-needs-blooms'),
        style: text.bodyLarge,
        textAlign: TextAlign.center,
      ),
      GetResult.needsFlowers => Text(
        'Grow ${item.price - app.flowersToSpend} more flowers. Learn and trace letters to grow them.',
        key: const Key('pet-needs-flowers'),
        style: text.bodyLarge,
        textAlign: TextAlign.center,
      ),
      GetResult.alreadyHave => const SizedBox.shrink(),
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(item.emoji, style: const TextStyle(fontSize: 72)),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: first,
                    style: glyphStyle(40, color: Palette.kolam),
                  ),
                  TextSpan(text: rest, style: glyphStyle(40)),
                ],
              ),
            ),
            Text('${item.roman} · ${item.english}', style: text.bodySmall),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                style: text.bodyMedium,
                children: [
                  const TextSpan(text: 'Starts with '),
                  TextSpan(
                    text: first,
                    style: glyphStyle(20, color: Palette.kolam),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            action,
          ],
        ),
      ),
    );
  }
}

/// One friend in the row under the stage: the one playing now is marked, and
/// a friend who hasn't come yet is faded with a lock.
class _FriendTile extends StatelessWidget {
  const _FriendTile({
    required this.friend,
    required this.here,
    required this.open,
    required this.onTap,
  });

  final Friend friend;
  final bool here;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: here,
      label: open
          ? '${friend.roman} the ${friend.animal}'
          : '${friend.roman} the ${friend.animal}, locked',
      excludeSemantics: true,
      child: Material(
        key: Key('friend-${friend.id}'),
        color: here ? Palette.rightBg : Palette.panel,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Opacity(
                  opacity: open ? 1 : 0.35,
                  child: Text(
                    friend.emoji,
                    style: const TextStyle(fontSize: 26),
                  ),
                ),
                const SizedBox(width: 2),
                Flexible(
                  child: open
                      ? FittedBox(
                          child: Text(friend.name, style: glyphStyle(15)),
                        )
                      : const Icon(
                          Icons.lock_rounded,
                          color: Palette.soft,
                          size: 18,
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

/// Says who a friend is and how many letters must bloom before it comes.
class _FriendSheet extends StatelessWidget {
  const _FriendSheet({required this.friend, required this.bloomed});

  final Friend friend;
  final int bloomed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(friend.emoji, style: const TextStyle(fontSize: 72)),
            Text(friend.name, style: glyphStyle(36)),
            Text(
              '${friend.roman} · ${friend.animalTamil} · ${friend.animal}',
              style: text.bodySmall,
            ),
            const SizedBox(height: 16),
            Text(
              'Bloom ${friend.bloomsNeeded} letters and ${friend.roman} comes '
              'to play. You have $bloomed. Play the letter games to make them '
              'bloom.',
              key: const Key('friend-needs-blooms'),
              style: text.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks before a bonus video, and says plainly that it is an ad.
class _BonusSheet extends StatelessWidget {
  const _BonusSheet();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Ad · விளம்பரம்',
              key: const Key('bonus-ad-label'),
              style: text.labelLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Watch a short video ad for a bonus flower?',
              style: text.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'The flower comes when the video ends.',
              style: text.bodyMedium,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('bonus-watch'),
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Watch video'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('bonus-no'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('No, thank you'),
            ),
          ],
        ),
      ),
    );
  }
}
