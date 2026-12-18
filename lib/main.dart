import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_state.dart';
import 'services/progress_store.dart';
import 'services/ads.dart';
import 'services/entitlement.dart';
import 'services/speech.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = ProgressStore(SharedPreferencesAsync());
  final progress = await store.load();
  final speaker = DeviceSpeaker();
  await speaker.init();
  // The app is free and paid for by family-safe ads, so every letter is open.
  final bannerId = bannerIdFor(release: kReleaseMode);
  final ads = bannerId == null ? const NoAds() : AdMobAds(bannerId);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(
    PoonthottamApp(
      state: AppState(
        progress: progress,
        speaker: speaker,
        entitlement: EverythingOpen(),
        ads: ads,
        store: store,
      ),
      // Ads start the first time the child opens something, so no ad shows
      // at launch.
      navigatorObservers: [if (ads is AdMobAds) StartAdsOnFirstVisit(ads)],
    ),
  );
}

class PoonthottamApp extends StatelessWidget {
  const PoonthottamApp({
    super.key,
    required this.state,
    this.navigatorObservers = const [],
  });

  final AppState state;
  final List<NavigatorObserver> navigatorObservers;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'Tamil Alphabets with Kutti',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        navigatorObservers: navigatorObservers,
        home: const HomeScreen(),
      ),
    );
  }
}
