import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_state.dart';
import 'data/word_photos.dart';
import 'services/progress_store.dart';
import 'services/ad_free.dart';
import 'services/app_updates.dart';
import 'services/ads.dart';
import 'services/entitlement.dart';
import 'services/speech.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';
import 'ui/update_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Each bundled photo's author and licence, shown with the app's licences.
  LicenseRegistry.addLicense(() async* {
    if (wordPhotos.isEmpty) return;
    yield LicenseEntryWithLineBreaks(const [
      'Photos from Wikimedia Commons',
    ], photoCredits());
  });
  final store = ProgressStore(SharedPreferencesAsync());
  final progress = await store.load();
  final speaker = DeviceSpeaker();
  await speaker.init();
  // The app is free and paid for by family-safe ads, so every letter is open.
  final bannerId = bannerIdFor(release: kReleaseMode);
  final ads = bannerId == null ? const NoAds() : AdMobAds(bannerId);
  final rewardedId = rewardedIdFor(release: kReleaseMode);
  final BonusVideos bonusVideos = ads is AdMobAds && rewardedId != null
      ? AdMobBonusVideos(rewardedId, ads)
      : NoBonusVideos();
  // A grown-up can buy a version with no ads. The purchase is remembered on
  // the phone and checked with Google Play in the background.
  final adFree = PlayAdFree(store);
  unawaited(adFree.init());
  // New versions come from Google Play: offered first, then required after a
  // few days (see logic/update_policy.dart). Offline nothing changes.
  final updates = UpdateKeeper(playUpdatesForPlatform(), store: store);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(
    PoonthottamApp(
      state: AppState(
        progress: progress,
        speaker: speaker,
        entitlement: EverythingOpen(),
        ads: ads,
        bonusVideos: bonusVideos,
        adFree: adFree,
        store: store,
      ),
      // Ads start the first time the child opens something, so no ad shows
      // at launch.
      navigatorObservers: [if (ads is AdMobAds) StartAdsOnFirstVisit(ads)],
      updates: updates,
    ),
  );
  // Asked after the first screen is up, so opening the app never waits on
  // the network.
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(updates.start()),
  );
}

class PoonthottamApp extends StatelessWidget {
  const PoonthottamApp({
    super.key,
    required this.state,
    this.navigatorObservers = const [],
    this.updates,
  });

  final AppState state;
  final List<NavigatorObserver> navigatorObservers;

  /// Google Play updates. Null in tests.
  final UpdateKeeper? updates;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'Tamil Alphabets with Kutti',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        navigatorObservers: navigatorObservers,
        builder: (context, child) {
          final keeper = updates;
          final app = child ?? const SizedBox.shrink();
          return keeper == null ? app : UpdateGate(keeper: keeper, child: app);
        },
        home: const HomeScreen(),
      ),
    );
  }
}
