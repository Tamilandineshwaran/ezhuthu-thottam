import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/data/friends.dart';
import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/data/pet_items.dart';
import 'package:poonthottam/logic/pet.dart';
import 'package:poonthottam/logic/progress.dart';
import 'package:poonthottam/ui/home_screen.dart';
import 'package:poonthottam/ui/pet_screen.dart';

import 'helpers.dart';

PetItem item(String id) => petItemsById[id]!;

/// Progress with [traced] letters traced (3 flowers each) and [bloomed]
/// letters bloomed (6 flowers each).
Progress grown({int traced = 0, int bloomed = 0}) {
  final p = Progress();
  final now = DateTime(2026, 12, 15);
  final letters = Alphabet.all.where((l) => l.isFree).toList();
  for (final l in letters.take(traced + bloomed)) {
    p.markTraced(l, now);
  }
  for (final (i, l) in letters.take(bloomed).indexed) {
    p.recordQuizWin(l, 1000 + i * 2);
    p.recordQuizWin(l, 1001 + i * 2);
  }
  return p;
}

/// Lets Kutti's animations run without waiting for them to end.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group('items', () {
    test('every item together costs less than the free letters can grow', () {
      final free = Alphabet.all.where((l) => l.isFree).length;
      final total = petItems.fold<int>(0, (s, i) => s + i.price);
      expect(total, lessThanOrEqualTo(free * 6));
      for (final i in petItems) {
        expect(i.bloomsNeeded, lessThanOrEqualTo(free), reason: i.id);
      }
    });

    test('ids are unique and every kind has four items', () {
      expect(petItemsById.length, petItems.length);
      for (final k in PetItemKind.values) {
        expect(petItemsOf(k), hasLength(4));
      }
    });

    test('the first letter keeps its vowel sign', () {
      expect(item('banana').firstLetter, 'வா');
      expect(item('flower').firstLetter, 'பூ');
      expect(item('cap').firstLetter, 'தொ');
      expect(item('crown').firstLetter, 'கி');
      expect(item('drum').firstLetter, 'மே');
      expect(item('ball').firstLetter, 'ப');
    });
  });

  group('getting items', () {
    test('needs enough flowers, then the flowers are spent', () {
      final pet = PetState();
      expect(
        pet.get(item('banana'), toSpend: 4, bloomed: 0),
        GetResult.needsFlowers,
      );
      expect(pet.spent, 0);
      expect(pet.get(item('banana'), toSpend: 5, bloomed: 0), GetResult.got);
      expect(pet.spent, 5);
      expect(pet.has(item('banana')), isTrue);
      expect(
        pet.get(item('banana'), toSpend: 50, bloomed: 0),
        GetResult.alreadyHave,
      );
      expect(pet.spent, 5);
    });

    test('some items wait for bloomed letters, whatever the flowers', () {
      final pet = PetState();
      expect(
        pet.get(item('crown'), toSpend: 500, bloomed: 11),
        GetResult.needsBlooms,
      );
      expect(pet.get(item('crown'), toSpend: 500, bloomed: 12), GetResult.got);
    });

    test('an outfit goes on when got and toggles after', () {
      final pet = PetState();
      pet.get(item('cap'), toSpend: 20, bloomed: 4);
      expect(pet.wearing, 'cap');
      pet.toggleWear(item('cap'));
      expect(pet.wearing, isNull);
      pet.toggleWear(item('crown'));
      expect(pet.wearing, isNull, reason: 'not owned');
      pet.toggleWear(item('cap'));
      expect(pet.wearing, 'cap');
    });

    test('spending never takes flowers out of the garden', () {
      final p = grown(traced: 4);
      expect(p.totalFlowers, 12);
      p.pet.get(
        item('banana'),
        toSpend: p.flowersToSpend,
        bloomed: p.bloomedLetters,
      );
      expect(p.totalFlowers, 12);
      expect(p.flowersToSpend, 7);
    });
  });

  group('friends', () {
    test('Kutti is there from the start; the others come as letters bloom', () {
      expect(friends.first.id, 'kutti');
      expect(friends.length, greaterThanOrEqualTo(4));
      final free = Alphabet.all.where((l) => l.isFree).length;
      for (final f in friends) {
        expect(f.bloomsNeeded, lessThanOrEqualTo(free), reason: f.id);
      }
      final pet = PetState();
      expect(pet.choose(friendsById['chinnu']!, bloomed: 2), isFalse);
      expect(pet.friend, 'kutti');
      expect(pet.choose(friendsById['chinnu']!, bloomed: 3), isTrue);
      expect(pet.friend, 'chinnu');
    });

    test('the friend playing is saved, and unknown friends fall back', () {
      final p = grown(bloomed: 3);
      p.pet.choose(friendsById['chinnu']!, bloomed: p.bloomedLetters);
      final back = Progress.fromJson(
        jsonDecode(jsonEncode(p.toJson())) as Map<String, Object?>,
      );
      expect(back.pet.friend, 'chinnu');
      expect(
        Progress.fromJson({
          'pet': {'with': 'dragon'},
        }).pet.friend,
        'kutti',
      );
      p.reset();
      expect(p.pet.friend, 'kutti');
    });

    testWidgets('a locked friend says how many letters must bloom', (t) async {
      phoneSize(t);
      final state = makeState(progress: grown(traced: 2));
      await t.pumpWidget(wrap(state, const PetScreen()));
      await settle(t);
      await t.tap(find.byKey(const Key('friend-mayilu')));
      await settle(t);
      expect(find.byKey(const Key('friend-needs-blooms')), findsOneWidget);
      expect(find.textContaining('Bloom 15 letters'), findsOneWidget);
      expect(state.pet.friend, 'kutti');
    });

    testWidgets('an open friend comes to play and says hello', (t) async {
      phoneSize(t);
      final speaker = RecordingSpeaker();
      final state = makeState(progress: grown(bloomed: 8), speaker: speaker);
      await t.pumpWidget(wrap(state, const PetScreen()));
      await settle(t);
      await t.tap(find.byKey(const Key('friend-pachai')));
      await settle(t);
      expect(state.pet.friend, 'pachai');
      expect(find.text('பச்சை'), findsWidgets);
      expect(speaker.said, contains('phrase:${friendsById['pachai']!.hello}'));
      await t.tap(find.byKey(const Key('kutti')));
      await settle(t);
      expect(t.takeException(), isNull);
    });
  });

  group('saving', () {
    test('pet survives a save and load', () {
      final p = grown(traced: 10);
      p.pet.get(item('flower'), toSpend: p.flowersToSpend, bloomed: 0);
      p.pet.get(item('ball'), toSpend: p.flowersToSpend, bloomed: 0);
      final back = Progress.fromJson(
        jsonDecode(jsonEncode(p.toJson())) as Map<String, Object?>,
      );
      expect(back.pet.owned, {'flower', 'ball'});
      expect(back.pet.wearing, 'flower');
      expect(back.flowersToSpend, p.flowersToSpend);
    });

    test('old saves with no pet load, and bad pet data is dropped', () {
      expect(Progress.fromJson({'v': 1}).pet.isEmpty, isTrue);
      final p = Progress.fromJson({
        'pet': {
          'spent': -3,
          'owned': ['ball', 'rocket', 7],
          'wear': 'crown',
        },
      });
      expect(p.pet.spent, 0);
      expect(p.pet.owned, {'ball'});
      expect(p.pet.wearing, isNull);
    });

    test('resetting the garden resets Kutti too', () {
      final p = grown(traced: 5);
      p.pet.get(item('banana'), toSpend: p.flowersToSpend, bloomed: 0);
      p.reset();
      expect(p.pet.isEmpty, isTrue);
      expect(p.flowersToSpend, 0);
    });
  });

  group('screens', () {
    testWidgets('home opens Kutti', (t) async {
      phoneSize(t);
      await t.pumpWidget(wrap(makeState(), const HomeScreen()));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const Key('home-pet')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.byKey(const Key('home-pet')));
      await settle(t);
      expect(find.byType(PetScreen), findsOneWidget);
    });

    testWidgets('Kutti says hello and laughs when tapped', (t) async {
      phoneSize(t);
      final speaker = RecordingSpeaker();
      await t.pumpWidget(wrap(makeState(speaker: speaker), const PetScreen()));
      await settle(t);
      expect(speaker.said, contains('phrase:${KuttiSays.hello}'));
      await t.tap(find.byKey(const Key('kutti')));
      await settle(t);
      expect(
        speaker.said.where(
          (s) =>
              s == 'phrase:${KuttiSays.laugh}' ||
              s == 'phrase:${KuttiSays.tickle}',
        ),
        isNotEmpty,
      );
    });

    testWidgets('with too few flowers a treat says how many more to grow', (
      t,
    ) async {
      phoneSize(t);
      final state = makeState(progress: grown(traced: 1));
      await t.pumpWidget(wrap(state, const PetScreen()));
      await settle(t);
      await t.tap(find.byKey(const Key('pet-item-banana')));
      await settle(t);
      expect(find.byKey(const Key('pet-needs-flowers')), findsOneWidget);
      expect(find.textContaining('Grow 2 more flowers'), findsOneWidget);
      expect(find.byKey(const Key('pet-get')), findsNothing);
    });

    testWidgets('getting a banana spends flowers, then Kutti eats it', (
      t,
    ) async {
      phoneSize(t);
      final speaker = RecordingSpeaker();
      final state = makeState(progress: grown(traced: 3), speaker: speaker);
      await t.pumpWidget(wrap(state, const PetScreen()));
      await settle(t);
      await t.tap(find.byKey(const Key('pet-item-banana')));
      await settle(t);
      await t.tap(find.byKey(const Key('pet-get')));
      await settle(t);
      expect(state.pet.has(item('banana')), isTrue);
      expect(state.flowersToSpend, 4);
      expect(state.progress.totalFlowers, 9);

      speaker.said.clear();
      await t.tap(find.byKey(const Key('pet-item-banana')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('using-banana')), findsOneWidget);
      expect(speaker.said.first, startsWith('phrase:வாழைப்பழம்'));
      await t.pump(const Duration(seconds: 3));
      expect(find.byKey(const Key('using-banana')), findsNothing);
    });

    testWidgets('a locked outfit shows how many letters must bloom', (t) async {
      phoneSize(t);
      final state = makeState(progress: grown(traced: 30));
      await t.pumpWidget(wrap(state, const PetScreen()));
      await settle(t);
      await t.tap(find.byKey(const Key('pet-tab-outfit')));
      await settle(t);
      await t.tap(find.byKey(const Key('pet-item-crown')));
      await settle(t);
      expect(find.byKey(const Key('pet-needs-blooms')), findsOneWidget);
      expect(find.textContaining('Bloom 12 letters'), findsOneWidget);
    });

    testWidgets('an outfit got goes on Kutti and comes off with a tap', (
      t,
    ) async {
      phoneSize(t);
      final state = makeState(progress: grown(traced: 4));
      await t.pumpWidget(wrap(state, const PetScreen()));
      await settle(t);
      await t.tap(find.byKey(const Key('pet-tab-outfit')));
      await settle(t);
      await t.tap(find.byKey(const Key('pet-item-flower')));
      await settle(t);
      await t.tap(find.byKey(const Key('pet-get')));
      await settle(t);
      expect(find.byKey(const Key('worn-flower')), findsOneWidget);
      await t.tap(find.byKey(const Key('pet-item-flower')));
      await settle(t);
      expect(find.byKey(const Key('worn-flower')), findsNothing);
    });
  });
}
