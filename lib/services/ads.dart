import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

/// The only screens that may show an ad. Each is a menu, never a place where
/// the child learns, traces, plays a game or looks after Kutti, so an ad can't
/// get in the way of a lesson. Google Play's Families policy allows one ad per
/// screen, so each of these shows a single banner at the bottom.
enum AdPlace { home, games, garden }

/// Google's sample ids. They show "Test Ad" banners and earn nothing.
/// https://developers.google.com/admob/android/test-ads
const String testAppId = 'ca-app-pub-3940256099942544~3347511713';
const String testBannerId = 'ca-app-pub-3940256099942544/6300978111';
const String testRewardedId = 'ca-app-pub-3940256099942544/5224354917';

/// The real banner id from AdMob, passed in when the release bundle is built:
/// flutter build appbundle --dart-define=ADMOB_BANNER_ID=ca-app-pub-.../...
const String _bannerIdFromBuild = String.fromEnvironment('ADMOB_BANNER_ID');

/// The real rewarded video id from AdMob, passed in the same way:
/// --dart-define=ADMOB_REWARDED_ID=ca-app-pub-.../...
const String _rewardedIdFromBuild = String.fromEnvironment('ADMOB_REWARDED_ID');

/// Picks the rewarded video id, by the same rule as [bannerIdFor].
String? rewardedIdFor({
  required bool release,
  String fromBuild = _rewardedIdFromBuild,
}) {
  if (!release) return testRewardedId;
  if (fromBuild.isEmpty || fromBuild == testRewardedId) return null;
  return fromBuild;
}

/// Picks the banner id. Debug and test builds always use Google's test id.
/// A release build with no real id shows no ads at all, so test ads never
/// reach the store.
String? bannerIdFor({
  required bool release,
  String fromBuild = _bannerIdFromBuild,
}) {
  if (!release) return testBannerId;
  if (fromBuild.isEmpty || fromBuild == testBannerId) return null;
  return fromBuild;
}

/// Settings sent with every ad request. The app is for young children, so
/// every request asks for child treatment (no personalised ads, no
/// remarketing) and only ads rated G, suitable for all ages.
RequestConfiguration childSafeRequestConfiguration() => RequestConfiguration(
  ageRestrictedTreatment: AgeRestrictedTreatment.child,
  maxAdContentRating: MaxAdContentRating.g,
);

/// The ad request for one banner. Never personalised.
const AdRequest childSafeAdRequest = AdRequest(nonPersonalizedAds: true);

/// Gives each allowed screen its banner, or nothing.
abstract class Ads {
  /// The banner for [place], or null when no ad should show.
  Widget? banner(AdPlace place);
}

/// Shows no ads. Used in tests and when no ad id is set.
class NoAds implements Ads {
  const NoAds();

  @override
  Widget? banner(AdPlace place) => null;
}

/// Google AdMob banners, set up for a children's app.
class AdMobAds implements Ads {
  AdMobAds(this.bannerId);

  final String bannerId;
  final Completer<void> _ready = Completer<void>();
  bool _starting = false;

  /// Completes once the child settings are applied and the SDK is running.
  /// No banner asks for an ad before then.
  Future<void> get ready => _ready.future;

  /// Applies the child settings, then starts the ads SDK. The app calls this
  /// the first time the child opens something from the home screen, so no
  /// ad shows at launch.
  Future<void> start() async {
    if (_starting) return;
    _starting = true;
    try {
      await MobileAds.instance.updateRequestConfiguration(
        childSafeRequestConfiguration(),
      );
      await MobileAds.instance.initialize();
      _ready.complete();
    } catch (e) {
      debugPrint('Ads could not start: $e');
    }
  }

  @override
  Widget? banner(AdPlace place) => _AdMobBanner(
    key: ValueKey('ad-${place.name}'),
    adUnitId: bannerId,
    ready: ready,
  );
}

/// A short video the child can choose to watch for a bonus flower in
/// Kutti's corner. It is never started by the app, only by the child tapping
/// it and then saying yes on a second screen marked as an ad.
abstract class BonusVideos implements Listenable {
  /// True when a video is loaded and can play now.
  bool get ready;

  /// Loads a video if none is waiting. Safe to call often.
  void prepare();

  /// Plays the video. Completes with true when it played to the end and the
  /// child earned the flower.
  Future<bool> play();
}

/// No bonus videos. Used in tests and when no rewarded id is set.
class NoBonusVideos extends ChangeNotifier implements BonusVideos {
  @override
  bool get ready => false;

  @override
  void prepare() {}

  @override
  Future<bool> play() async => false;
}

/// AdMob rewarded videos with the same child settings as the banners.
class AdMobBonusVideos extends ChangeNotifier implements BonusVideos {
  AdMobBonusVideos(this.adUnitId, this.ads);

  final String adUnitId;
  final AdMobAds ads;
  RewardedAd? _ad;
  bool _loading = false;

  @override
  bool get ready => _ad != null;

  @override
  void prepare() {
    if (_ad != null || _loading) return;
    _loading = true;
    // Asks only once the ads SDK has started with the child settings.
    ads.ready.then((_) {
      RewardedAd.load(
        adUnitId: adUnitId,
        request: childSafeAdRequest,
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _loading = false;
            _ad = ad;
            notifyListeners();
          },
          onAdFailedToLoad: (error) {
            _loading = false;
            debugPrint('Bonus video did not load: $error');
          },
        ),
      );
    });
  }

  @override
  Future<bool> play() async {
    final ad = _ad;
    if (ad == null) return false;
    _ad = null;
    notifyListeners();
    final done = Completer<bool>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!done.isCompleted) done.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (!done.isCompleted) done.complete(false);
      },
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    final result = await done.future;
    prepare();
    return result;
  }
}

/// Starts ads the first time a screen is opened on top of the home screen.
class StartAdsOnFirstVisit extends NavigatorObserver {
  StartAdsOnFirstVisit(this.ads);

  final AdMobAds ads;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) ads.start();
  }
}

class _AdMobBanner extends StatefulWidget {
  const _AdMobBanner({super.key, required this.adUnitId, required this.ready});

  final String adUnitId;
  final Future<void> ready;

  @override
  State<_AdMobBanner> createState() => _AdMobBannerState();
}

class _AdMobBannerState extends State<_AdMobBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    widget.ready.then((_) {
      if (mounted) _load();
    });
  }

  void _load() {
    final ad = BannerAd(
      adUnitId: widget.adUnitId,
      size: AdSize.banner,
      request: childSafeAdRequest,
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (mounted) setState(() => _ad = null);
        },
      ),
    );
    _ad = ad;
    ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    final showing = ad != null && _loaded;
    // The space is kept even before an ad arrives, so nothing on the screen
    // jumps under the child's finger when it does.
    return AdFrame(
      labelled: showing,
      child: SizedBox(
        width: AdSize.banner.width.toDouble(),
        height: AdSize.banner.height.toDouble(),
        child: showing ? AdWidget(ad: ad) : null,
      ),
    );
  }
}

/// Sets a banner apart from the app: a line above it, a gap the child's
/// buttons can't reach into, and an "Ad" label, so it is never mistaken for
/// part of the game.
class AdFrame extends StatelessWidget {
  const AdFrame({super.key, required this.child, this.labelled = true});

  final Widget child;

  /// Shows the "Ad" label. Off while the space waits for an ad.
  final bool labelled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: const Key('ad-frame'),
      margin: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        border: Border(top: BorderSide(color: theme.dividerColor, width: 2)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Opacity(
                opacity: labelled ? 1 : 0,
                child: Text(
                  'Ad · விளம்பரம்',
                  style: theme.textTheme.labelSmall,
                ),
              ),
              const SizedBox(height: 4),
              Center(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
