import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart'
    show AdWidget, AgeRestrictedTreatment, MaxAdContentRating;
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/app_state.dart';
import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/logic/progress.dart';
import 'package:poonthottam/services/ads.dart';
import 'package:poonthottam/services/entitlement.dart';
import 'package:poonthottam/ui/blank_screen.dart';
import 'package:poonthottam/ui/games_screen.dart';
import 'package:poonthottam/ui/garden_screen.dart';
import 'package:poonthottam/ui/grownups_screen.dart';
import 'package:poonthottam/ui/home_screen.dart';
import 'package:poonthottam/ui/learn_screen.dart';
import 'package:poonthottam/ui/letters_screen.dart';
import 'package:poonthottam/ui/pet_screen.dart';
import 'package:poonthottam/ui/play_screen.dart';
import 'package:poonthottam/ui/scramble_screen.dart';
import 'package:poonthottam/ui/trace_screen.dart';

import 'helpers.dart';

/// Stands in for AdMob and records which screens asked for a banner.
class FakeAds implements Ads {
  final List<AdPlace> asked = [];

  @override
  Widget? banner(AdPlace place) {
    asked.add(place);
    return AdFrame(
      child: SizedBox(
        key: Key('fake-ad-${place.name}'),
        width: 320,
        height: 50,
      ),
    );
  }
}

AppState adState(FakeAds ads) => AppState(
  progress: Progress(),
  speaker: RecordingSpeaker(),
  entitlement: EverythingOpen(),
  ads: ads,
  now: () => DateTime(2026, 12, 18, 18),
);

void main() {
  group('ad ids', () {
    test('debug and test builds always use Google test ads', () {
      expect(bannerIdFor(release: false), testBannerId);
      expect(
        bannerIdFor(release: false, fromBuild: 'ca-app-pub-1/2'),
        testBannerId,
      );
    });

    test('a release build without a real id shows no ads', () {
      expect(bannerIdFor(release: true, fromBuild: ''), isNull);
      expect(bannerIdFor(release: true, fromBuild: testBannerId), isNull);
    });

    test('a release build uses the real id it was given', () {
      expect(
        bannerIdFor(release: true, fromBuild: 'ca-app-pub-123/456'),
        'ca-app-pub-123/456',
      );
    });
  });

  group('child-safe requests', () {
    test('every request asks for child treatment and G-rated ads', () {
      final c = childSafeRequestConfiguration();
      expect(c.ageRestrictedTreatment, AgeRestrictedTreatment.child);
      expect(c.maxAdContentRating, MaxAdContentRating.g);
      expect(c.testDeviceIds, isNull);
    });

    test('banner requests are never personalised', () {
      expect(childSafeAdRequest.nonPersonalizedAds, isTrue);
    });

    test('the app removes the advertising ID permissions', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      for (final p in [
        'com.google.android.gms.permission.AD_ID',
        'android.permission.ACCESS_ADSERVICES_AD_ID',
      ]) {
        expect(
          manifest,
          contains('<uses-permission android:name="$p" tools:node="remove"/>'),
        );
      }
      expect(manifest, contains('com.google.android.gms.ads.APPLICATION_ID'));
    });
  });

  test('with ads paying for the app, every letter is open', () {
    final state = adState(FakeAds());
    expect(Alphabet.all.every(state.canOpen), isTrue);
  });

  group('where ads may show', () {
    // The test font draws every Tamil code point as a wide box, so the
    // garden's bed titles need a wider screen here than on a real phone.
    Future<FakeAds> open(
      WidgetTester t,
      Widget screen, {
      Size size = const Size(412, 915),
    }) async {
      phoneSize(t, size: size);
      final ads = FakeAds();
      await t.pumpWidget(wrap(adState(ads), screen));
      await t.pump(const Duration(milliseconds: 300));
      return ads;
    }

    for (final (name, place, screen) in [
      ('home', AdPlace.home, const HomeScreen()),
      ('games list', AdPlace.games, const GamesScreen()),
      ('garden', AdPlace.garden, const GardenScreen()),
    ]) {
      testWidgets('the $name screen shows exactly one labelled ad', (t) async {
        final ads = await open(
          t,
          screen,
          size: place == AdPlace.garden
              ? const Size(600, 915)
              : const Size(412, 915),
        );
        expect(ads.asked, [place]);
        expect(find.byKey(Key('fake-ad-${place.name}')), findsOneWidget);
        expect(find.text('Ad · விளம்பரம்'), findsOneWidget);
      });
    }

    final noAdScreens = <(String, Widget Function())>[
      ('learning a letter', () => LearnScreen(letter: Alphabet.uyir[0])),
      ('tracing', () => TraceScreen(letter: Alphabet.uyir[0])),
      ('the letter quiz', () => PlayScreen(random: Random(1))),
      ('word scramble', () => const ScrambleScreen()),
      ('fill in the blank', () => const BlankScreen()),
      ("Kutti's corner", () => const PetScreen()),
      ('all letters', () => const LettersScreen()),
      ('the grown-up area', () => const GrownUpsScreen()),
    ];
    for (final (name, build) in noAdScreens) {
      testWidgets('no ad while $name', (t) async {
        final ads = await open(t, build());
        expect(ads.asked, isEmpty);
        expect(find.byType(AdFrame), findsNothing);
      });
    }

    testWidgets('a game opened from the games list hides its ad', (t) async {
      final ads = await open(t, const GamesScreen());
      await t.tap(find.byKey(const Key('game-scramble')));
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.byType(ScrambleScreen), findsOneWidget);
      expect(find.byType(AdFrame), findsNothing);
      expect(ads.asked, [AdPlace.games]);
    });
  });

  testWidgets('before ads start, the space is kept and nothing is shown', (
    t,
  ) async {
    phoneSize(t);
    final ads = AdMobAds(testBannerId);
    await t.pumpWidget(wrap(adState(FakeAds()), ads.banner(AdPlace.home)!));
    expect(find.byType(AdFrame), findsOneWidget);
    expect(find.byType(AdWidget), findsNothing);
    final label = t.widget<Opacity>(
      find.ancestor(
        of: find.text('Ad · விளம்பரம்'),
        matching: find.byType(Opacity),
      ),
    );
    expect(label.opacity, 0);
    expect(t.getSize(find.byType(AdFrame)).height, greaterThanOrEqualTo(50));
  });

  testWidgets('ads start only when something is opened from home', (t) async {
    final started = <String>[];
    final observer = _RecordingStarter(started);
    final route = MaterialPageRoute<void>(builder: (_) => const SizedBox());
    observer.didPush(route, null);
    expect(started, isEmpty, reason: 'the first screen at launch');
    observer.didPush(route, route);
    expect(started, ['start']);
  });
}

class _RecordingAds extends AdMobAds {
  _RecordingAds(this.started) : super(testBannerId);

  final List<String> started;

  @override
  Future<void> start() async => started.add('start');
}

class _RecordingStarter extends StartAdsOnFirstVisit {
  _RecordingStarter(List<String> started) : super(_RecordingAds(started));
}
