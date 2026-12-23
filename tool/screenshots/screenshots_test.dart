// Renders real screens with the bundled fonts and saves PNGs.
// Run: flutter test tool/screenshots/screenshots_test.dart --update-goldens
// Output lands in tool/screenshots/out/. Not part of the normal test run.
import 'dart:io';

import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/ui/garden_screen.dart';
import 'package:poonthottam/ui/home_screen.dart';
import 'package:poonthottam/ui/learn_screen.dart';
import 'package:poonthottam/ui/letters_screen.dart';

import 'dart:math';

import 'package:poonthottam/ui/blank_screen.dart';
import 'package:poonthottam/ui/games_screen.dart';
import 'package:poonthottam/ui/pet_screen.dart';
import 'package:poonthottam/ui/scramble_screen.dart';
import 'package:poonthottam/ui/trace_screen.dart';
import 'package:poonthottam/data/pet_items.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/helpers.dart';

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('assets/fonts/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  final icons = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
    await loader.load();
  }

  await load('Baloo', [
    'BalooThambi2Latin-700.ttf',
    'BalooThambi2Latin-800.ttf',
  ]);
  await load('BalooTamil', [
    'BalooThambi2Tamil-700.ttf',
    'BalooThambi2Tamil-800.ttf',
  ]);
  await load('KidEmoji', ['KidEmoji.ttf']);
}

void main() {
  setUpAll(_loadFonts);

  Future<void> shot(
    WidgetTester tester,
    Widget screen,
    String name, {
    void Function(dynamic state)? prepare,
  }) async {
    // 1080 x 1920: Play phone screenshots must be no longer than 2:1.
    phoneSize(tester, size: const Size(1080 / 2.625, 1920 / 2.625));
    final state = makeState();
    for (final l in Alphabet.uyir.take(5)) {
      state.markSeen(l);
      state.markTraced(l);
    }
    await tester.pumpWidget(wrap(state, screen));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/$name.png'),
    );
  }

  testWidgets('home', (t) => shot(t, const HomeScreen(), '1_home'));
  testWidgets(
    'learn uyir',
    (t) => shot(t, LearnScreen(letter: Alphabet.uyir[0]), '2_learn_uyir'),
  );
  testWidgets(
    'learn uyirmei',
    (t) => shot(
      t,
      LearnScreen(letter: Alphabet.uyirmeiFamilies[0][1]),
      '3_learn_uyirmei',
    ),
  );
  testWidgets(
    'letters',
    (t) => shot(t, const LettersScreen(initialBed: Bed.uyirmei), '4_letters'),
  );
  testWidgets('garden', (t) => shot(t, const GardenScreen(), '5_garden'));

  testWidgets('kutti', (tester) async {
    phoneSize(tester, size: const Size(1080 / 2.625, 1920 / 2.625));
    final state = makeState();
    for (final l in Alphabet.uyir) {
      state.markSeen(l);
      state.markTraced(l);
    }
    state.getPetItem(petItemsById['banana']!);
    state.getPetItem(petItemsById['flower']!);
    await tester.pumpWidget(wrap(state, const PetScreen()));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const Key('pet-item-banana')));
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/6_kutti.png'),
    );
  });

  testWidgets('home with kutti', (t) async {
    phoneSize(t, size: const Size(1080 / 2.625, 1920 / 2.625));
    final state = makeState();
    for (final l in Alphabet.uyir.take(5)) {
      state.markSeen(l);
      state.markTraced(l);
    }
    await t.pumpWidget(wrap(state, const HomeScreen()));
    await t.pumpAndSettle();
    await t.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await t.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/7_home_scrolled.png'),
    );
  });

  testWidgets('games', (t) => shot(t, const GamesScreen(), '8_games'));

  testWidgets('scramble', (t) async {
    phoneSize(t, size: const Size(1080 / 2.625, 1920 / 2.625));
    final state = makeState();
    await t.pumpWidget(wrap(state, ScrambleScreen(random: Random(11))));
    await t.pump();
    final screen = t.state(find.byType(ScrambleScreen)) as dynamic;
    final letters = screen.puzzle.letters as List<String>;
    final order = screen.puzzle.order as List<int>;
    // Place the first letter so the picture shows the game under way.
    await t.tap(find.byKey(Key('tile-${order.indexOf(0)}')));
    final second = order.indexWhere((i) => i != 0 && letters[i] != letters[1]);
    if (second >= 0) await t.tap(find.byKey(Key('tile-$second')));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/9_scramble.png'),
    );
  });

  testWidgets('blank', (t) async {
    phoneSize(t, size: const Size(1080 / 2.625, 1920 / 2.625));
    await t.pumpWidget(wrap(makeState(), BlankScreen(random: Random(6))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/10_blank.png'),
    );
  });

  testWidgets('kutti sings', (t) async {
    phoneSize(t, size: const Size(1080 / 2.625, 1920 / 2.625));
    final state = makeState();
    state.getPetItem(petItemsById['banana']!);
    await t.pumpWidget(wrap(state, const PetScreen()));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byKey(const Key('kutti-sing')));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.byKey(const Key('rhyme-nila')));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(milliseconds: 1500));
    await t.pump(const Duration(milliseconds: 700));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/11_kutti_sings.png'),
    );
    // Let the song finish so no timer is left running.
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('kutti talks', (t) async {
    phoneSize(t, size: const Size(1080 / 2.625, 1920 / 2.625));
    await t.pumpWidget(wrap(makeState(), const PetScreen()));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byKey(const Key('kutti-talk')));
    await t.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/12_kutti_talks.png'),
    );
    await t.pump(const Duration(seconds: 6));
  });

  Future<void> traceShot(
    WidgetTester t,
    String name,
    double frac, {
    bool ghost = false,
  }) async {
    phoneSize(t, size: const Size(1080 / 2.625, 1920 / 2.625));
    await t.pumpWidget(
      wrap(makeState(), TraceScreen(letter: Alphabet.uyir[0])),
    );
    final guide = (await t.runAsync(() => guideFor(Alphabet.uyir[0].glyph)))!;
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    if (ghost) {
      await t.pump(const Duration(milliseconds: 700));
    } else {
      final pad = t.getRect(find.byKey(const Key('trace-pad')));
      final side = pad.shortestSide;
      final origin =
          pad.topLeft + Offset((pad.width - side) / 2, (pad.height - side) / 2);
      final s = guide.first;
      final n = (s.length * frac).round();
      final g = await t.startGesture(
        origin + Offset(s[0].x * side, s[0].y * side),
      );
      for (var i = 1; i < n; i++) {
        await g.moveTo(origin + Offset(s[i].x * side, s[i].y * side));
      }
      await t.pump(const Duration(milliseconds: 50));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('out/$name.png'),
      );
      await g.up();
      await t.pump(const Duration(seconds: 8));
      return;
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/$name.png'),
    );
    await t.pump(const Duration(seconds: 8));
  }

  testWidgets('trace', (t) => traceShot(t, '13_trace', 0, ghost: true));
  testWidgets('trace midway', (t) => traceShot(t, '14_trace_midway', 0.55));

  testWidgets('feature graphic', (tester) async {
    tester.view.physicalSize = const Size(1024, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: FeatureGraphic(),
        ),
      );
      final img = tester.widget<Image>(find.byType(Image));
      await precacheImage(img.image, tester.element(find.byType(Image)));
    });
    await tester.pump();
    await expectLater(
      find.byType(FeatureGraphic),
      matchesGoldenFile('out/feature_graphic.png'),
    );
  });
}

/// The 1024x500 Play Store feature graphic, drawn with the app's own fonts.
class FeatureGraphic extends StatelessWidget {
  const FeatureGraphic({super.key});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2B1D04);
    return Container(
      color: const Color(0xFFFFD640),
      padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 40),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'தமிழ் எழுத்துகள்',
                  style: TextStyle(
                    fontFamily: 'BalooTamil',
                    fontWeight: FontWeight.w800,
                    fontSize: 56,
                    color: ink,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Learn Tamil letters. Grow a garden.',
                  style: TextStyle(
                    fontFamily: 'Baloo',
                    fontWeight: FontWeight.w800,
                    fontSize: 34,
                    color: Color(0xFF207052),
                  ),
                ),
                SizedBox(height: 16),
                Text(
                  'அ  ஆ  க  கா  கி',
                  style: TextStyle(
                    fontFamily: 'BalooTamil',
                    fontWeight: FontWeight.w800,
                    fontSize: 54,
                    color: Color(0xFFE63946),
                  ),
                ),
              ],
            ),
          ),
          Image.file(File('store/play_icon_512.png'), width: 300, height: 300),
        ],
      ),
    );
  }
}
