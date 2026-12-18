import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/app_state.dart';
import 'package:poonthottam/logic/parent_gate.dart';
import 'package:poonthottam/logic/progress.dart';
import 'package:poonthottam/services/ad_free.dart';
import 'package:poonthottam/services/ads.dart';
import 'package:poonthottam/ui/ad_strip.dart';
import 'package:poonthottam/ui/grownups_screen.dart';
import 'package:poonthottam/ui/pet_screen.dart';

import 'helpers.dart';

/// Shows a labelled ad frame for any place, so tests can see where ads go.
class FakeAds implements Ads {
  const FakeAds();

  @override
  Widget? banner(AdPlace place) =>
      AdFrame(key: Key('fake-ad-${place.name}'), child: const SizedBox());
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> openGrownUps(WidgetTester t, AppState state) async {
  final gate = ParentGate(rng: Random(1));
  await t.pumpWidget(wrap(state, GrownUpsScreen(gate: gate)));
  await t.enterText(find.byKey(const Key('gate-answer')), '${gate.a * gate.b}');
  await t.tap(find.byKey(const Key('gate-open')));
  await t.pumpAndSettle();
}

void main() {
  group('bonus flowers in progress', () {
    final day = DateTime(2026, 12, 18, 10);

    test('three a day, then none until the next day', () {
      final p = Progress();
      expect(p.bonusLeft(day), 3);
      expect(p.recordBonus(day), isTrue);
      expect(p.recordBonus(day), isTrue);
      expect(p.recordBonus(day), isTrue);
      expect(p.recordBonus(day), isFalse);
      expect(p.bonusLeft(day), 0);
      expect(p.flowersToSpend, 3);
      final tomorrow = day.add(const Duration(days: 1));
      expect(p.bonusLeft(tomorrow), 3);
      expect(p.recordBonus(tomorrow), isTrue);
      expect(p.flowersToSpend, 4);
    });

    test('are saved and read back, and cleared by a reset', () {
      final p = Progress()
        ..recordBonus(day)
        ..recordBonus(day);
      p.settings.bonusFlowers = false;
      final back = Progress.fromJson(p.toJson());
      expect(back.bonusTotal, 2);
      expect(back.bonusLeft(day), 1);
      expect(back.settings.bonusFlowers, isFalse);
      back.reset();
      expect(back.flowersToSpend, 0);
      expect(back.bonusLeft(day), 3);
    });

    test('old saves without bonus data still load', () {
      final p = Progress.fromJson({'v': 1, 'letters': {}, 'rounds': 2});
      expect(p.bonusTotal, 0);
      expect(p.settings.bonusFlowers, isTrue);
    });
  });

  group('rewarded video id', () {
    test('debug builds use Google\'s test id', () {
      expect(rewardedIdFor(release: false), testRewardedId);
    });
    test('a release build with no real id offers no videos', () {
      expect(rewardedIdFor(release: true, fromBuild: ''), isNull);
      expect(rewardedIdFor(release: true, fromBuild: testRewardedId), isNull);
    });
    test('a release build uses the real id', () {
      const real = 'ca-app-pub-1111111111111111/2222222222';
      expect(rewardedIdFor(release: true, fromBuild: real), real);
    });
  });

  group('taking a bonus', () {
    test('needs the video to play to the end', () async {
      final videos = FakeBonusVideos(finish: false);
      final state = makeState(bonusVideos: videos);
      expect(await state.takeBonus(), isFalse);
      expect(state.flowersToSpend, 0);
      videos.finish = true;
      expect(await state.takeBonus(), isTrue);
      expect(state.flowersToSpend, 1);
      expect(videos.plays, 2);
    });

    test('ad-free gives the flower with no video', () async {
      final videos = FakeBonusVideos();
      final state = makeState(
        bonusVideos: videos,
        adFree: FakeAdFree(owned: true),
      );
      expect(state.bonusNeedsVideo, isFalse);
      expect(await state.takeBonus(), isTrue);
      expect(videos.plays, 0);
      expect(state.flowersToSpend, 1);
    });

    test('stops after three a day and when a grown-up turns it off', () async {
      final state = makeState(bonusVideos: FakeBonusVideos());
      for (var i = 0; i < 3; i++) {
        expect(await state.takeBonus(), isTrue);
      }
      expect(await state.takeBonus(), isFalse);
      expect(state.bonusOffered, isFalse);

      final off = makeState(bonusVideos: FakeBonusVideos());
      off.updateSettings((s) => s.bonusFlowers = false);
      expect(off.bonusOffered, isFalse);
      expect(await off.takeBonus(), isFalse);
    });

    test('is offered only when a video is ready, unless ad-free', () {
      expect(
        makeState(bonusVideos: FakeBonusVideos(isReady: false)).bonusOffered,
        isFalse,
      );
      expect(makeState(bonusVideos: FakeBonusVideos()).bonusOffered, isTrue);
      expect(
        makeState(
          bonusVideos: FakeBonusVideos(isReady: false),
          adFree: FakeAdFree(owned: true),
        ).bonusOffered,
        isTrue,
      );
    });
  });

  group('Kutti\'s corner', () {
    testWidgets('asks on a screen marked as an ad before the video', (t) async {
      phoneSize(t);
      final videos = FakeBonusVideos();
      final state = makeState(bonusVideos: videos);
      await t.pumpWidget(wrap(state, const PetScreen()));
      await settle(t);
      expect(videos.prepared, greaterThan(0));

      await t.tap(find.byKey(const Key('bonus-flower')));
      await settle(t);
      expect(find.byKey(const Key('bonus-ad-label')), findsOneWidget);
      expect(videos.plays, 0);

      await t.tap(find.byKey(const Key('bonus-no')));
      await settle(t);
      expect(videos.plays, 0);
      expect(state.flowersToSpend, 0);

      await t.tap(find.byKey(const Key('bonus-flower')));
      await settle(t);
      await t.tap(find.byKey(const Key('bonus-watch')));
      await settle(t);
      expect(videos.plays, 1);
      expect(state.flowersToSpend, 1);
    });

    testWidgets('shows no bonus button when no video is ready', (t) async {
      phoneSize(t);
      final state = makeState(bonusVideos: FakeBonusVideos(isReady: false));
      await t.pumpWidget(wrap(state, const PetScreen()));
      await settle(t);
      expect(find.byKey(const Key('bonus-flower')), findsNothing);
    });

    testWidgets('ad-free: the bonus comes with no ad screen', (t) async {
      phoneSize(t);
      final videos = FakeBonusVideos(isReady: false);
      final state = makeState(
        bonusVideos: videos,
        adFree: FakeAdFree(owned: true),
      );
      await t.pumpWidget(wrap(state, const PetScreen()));
      await settle(t);
      await t.tap(find.byKey(const Key('bonus-flower')));
      await settle(t);
      expect(find.byKey(const Key('bonus-ad-label')), findsNothing);
      expect(videos.plays, 0);
      expect(state.flowersToSpend, 1);
    });
  });

  group('ad-free purchase', () {
    testWidgets('banners go away once bought', (t) async {
      final adFree = FakeAdFree();
      final state = makeState(ads: const FakeAds(), adFree: adFree);
      await t.pumpWidget(
        wrap(state, const Scaffold(body: AdStrip(place: AdPlace.home))),
      );
      expect(find.byKey(const Key('fake-ad-home')), findsOneWidget);
      adFree.owned = true;
      await t.pump();
      expect(find.byKey(const Key('fake-ad-home')), findsNothing);
    });

    testWidgets('grown-ups can buy it at the Play price', (t) async {
      phoneSize(t);
      final adFree = FakeAdFree();
      final state = makeState(adFree: adFree);
      await openGrownUps(t, state);
      await t.scrollUntilVisible(find.byKey(const Key('ad-free-buy')), 300);
      expect(find.text('Remove ads for ₹149, one time'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('ad-free-buy')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ad-free-buy')));
      await t.pump();
      expect(adFree.buys, 1);
      await t.ensureVisible(find.byKey(const Key('ad-free-restore')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ad-free-restore')));
      await t.pump();
      expect(adFree.restores, 1);
    });

    testWidgets('says when Google Play is not reachable', (t) async {
      phoneSize(t);
      final state = makeState(
        adFree: FakeAdFree(state: StoreState.unavailable, price: null),
      );
      await openGrownUps(t, state);
      await t.scrollUntilVisible(
        find.byKey(const Key('ad-free-unavailable')),
        300,
      );
      expect(find.byKey(const Key('ad-free-buy')), findsNothing);
    });

    testWidgets('once bought, the grown-up sees ads are off', (t) async {
      phoneSize(t);
      final state = makeState(adFree: FakeAdFree(owned: true));
      await openGrownUps(t, state);
      await t.scrollUntilVisible(find.byKey(const Key('ad-free-owned')), 300);
      expect(find.byKey(const Key('ad-free-buy')), findsNothing);
      expect(find.byKey(const Key('ads-summary')), findsNothing);
    });

    testWidgets('a grown-up can turn bonus flowers off', (t) async {
      phoneSize(t);
      final state = makeState();
      await openGrownUps(t, state);
      await t.scrollUntilVisible(find.byKey(const Key('setting-bonus')), 300);
      await t.ensureVisible(find.byKey(const Key('setting-bonus')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('setting-bonus')));
      await t.pump();
      expect(state.settings.bonusFlowers, isFalse);
    });
  });
}
