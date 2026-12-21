import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:in_app_update/in_app_update.dart';

import '../logic/update_policy.dart';
import 'progress_store.dart';

enum UpdateOutcome { done, declined, failed }

/// Google Play's in-app updates, behind a small interface so tests and
/// phones without Play can stand in.
abstract class PlayUpdates {
  /// What Play knows about a newer version. Throws when Play can't be asked:
  /// offline, no Play Store, or the app wasn't installed from Play.
  Future<UpdateFacts> check();

  /// Play's full-screen update. Returns when the grown-up backs out or it
  /// fails; on success Play restarts the app.
  Future<UpdateOutcome> require();

  /// Play's "update available" offer. On yes it downloads in the background.
  Future<UpdateOutcome> offer();

  /// Installs a finished background download. The app restarts.
  Future<void> install();

  /// Fires when a background download has finished.
  Stream<void> get downloaded;
}

/// No Google Play: every check says there is nothing to do.
class NoPlayUpdates implements PlayUpdates {
  const NoPlayUpdates();
  @override
  Future<UpdateFacts> check() async => UpdateFacts.none;
  @override
  Future<UpdateOutcome> require() async => UpdateOutcome.failed;
  @override
  Future<UpdateOutcome> offer() async => UpdateOutcome.failed;
  @override
  Future<void> install() async {}
  @override
  Stream<void> get downloaded => const Stream.empty();
}

/// The real thing, through the in_app_update plugin (Android only).
class GooglePlayUpdates implements PlayUpdates {
  @override
  Future<UpdateFacts> check() async {
    final i = await InAppUpdate.checkForUpdate();
    final status = i.installStatus;
    return UpdateFacts(
      available: i.updateAvailability == UpdateAvailability.updateAvailable,
      inProgress:
          i.updateAvailability ==
          UpdateAvailability.developerTriggeredUpdateInProgress,
      downloading:
          status == InstallStatus.pending ||
          status == InstallStatus.downloading ||
          status == InstallStatus.installing,
      downloaded: status == InstallStatus.downloaded,
      immediateAllowed: i.immediateUpdateAllowed,
      flexibleAllowed: i.flexibleUpdateAllowed,
      priority: i.updatePriority,
      stalenessDays: i.clientVersionStalenessDays,
    );
  }

  @override
  Future<UpdateOutcome> require() async =>
      _outcome(await InAppUpdate.performImmediateUpdate());

  @override
  Future<UpdateOutcome> offer() async =>
      _outcome(await InAppUpdate.startFlexibleUpdate());

  @override
  Future<void> install() => InAppUpdate.completeFlexibleUpdate();

  @override
  Stream<void> get downloaded => InAppUpdate.installUpdateListener
      .where((s) => s == InstallStatus.downloaded)
      .handleError((Object _) {});

  static UpdateOutcome _outcome(AppUpdateResult r) => switch (r) {
    AppUpdateResult.success => UpdateOutcome.done,
    AppUpdateResult.userDeniedUpdate => UpdateOutcome.declined,
    AppUpdateResult.inAppUpdateFailed => UpdateOutcome.failed,
  };
}

/// Keeps the app up to date from Google Play.
///
/// Checks when the app opens and when it comes back to the front. A new
/// version is first offered (at most once a day) and downloads while the
/// child plays; it installs when the app goes to the background or next
/// opens. Once an update is required (see [planUpdate]) Play's full-screen
/// update shows, and if a grown-up backs out of it, [mustUpdate] turns on so
/// the app shows an "update to keep playing" page.
///
/// Offline, or when the app didn't come from Google Play, Play can't be
/// asked, so nothing is shown and the app works as usual.
class UpdateKeeper extends ChangeNotifier with WidgetsBindingObserver {
  UpdateKeeper(
    this._play, {
    ProgressStore? store,
    DateTime Function()? now,
    this.checkTimeout = const Duration(seconds: 15),
  }) : _store = store, // ignore: prefer_initializing_formals
       _now = now ?? DateTime.now;

  final PlayUpdates _play;
  final ProgressStore? _store;
  final DateTime Function() _now;
  final Duration checkTimeout;

  /// How long to wait before offering the same update again.
  static const Duration offerEvery = Duration(hours: 24);

  /// How often coming back to the app checks again.
  static const Duration recheckEvery = Duration(minutes: 10);

  bool _mustUpdate = false;
  bool _busy = false;
  bool _readyToInstall = false;
  bool _started = false;
  DateTime? _lastCheck;
  DateTime? _offeredAt;
  StreamSubscription<void>? _sub;

  /// True when a required update was turned down: the app asks for it.
  bool get mustUpdate => _mustUpdate;

  /// True while Play is being asked or its update screen is open.
  bool get busy => _busy;

  /// Starts watching: checks now and whenever the app comes back.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    try {
      _sub = _play.downloaded.listen(
        (_) => _readyToInstall = true,
        onError: (Object _) {},
      );
    } catch (_) {
      // No Play: nothing will be downloaded.
    }
    _offeredAt = await _loadOfferedAt();
    await check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        final last = _lastCheck;
        if (_mustUpdate ||
            last == null ||
            _now().difference(last) >= recheckEvery) {
          unawaited(check());
        }
      case AppLifecycleState.paused:
        // Installing while the app is in the background doesn't interrupt
        // the child.
        if (_readyToInstall) unawaited(_install());
      default:
    }
  }

  /// Asks Play and acts on the answer. Also what the "Update" button does.
  Future<void> check() async {
    if (_busy) return;
    _busy = true;
    notifyListeners();
    try {
      UpdateFacts facts;
      try {
        facts = await _play.check().timeout(checkTimeout);
      } catch (_) {
        // Offline or not from Google Play: let the child play.
        facts = UpdateFacts.none;
      }
      _lastCheck = _now();
      switch (planUpdate(facts)) {
        case UpdatePlan.none:
          _mustUpdate = false;
        case UpdatePlan.install:
          _mustUpdate = false;
          await _install();
        case UpdatePlan.require:
          final outcome = await _guard(_play.require);
          // Only a "no" from the grown-up keeps the app waiting. If Play
          // itself fails (say the phone just went offline), let them play.
          _mustUpdate = outcome == UpdateOutcome.declined;
        case UpdatePlan.offer:
          _mustUpdate = false;
          await _offer();
      }
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _offer() async {
    final last = _offeredAt;
    final now = _now();
    if (last != null && now.difference(last) < offerEvery) return;
    _offeredAt = now;
    await _saveOfferedAt(now);
    await _guard(_play.offer);
  }

  Future<void> _install() async {
    _readyToInstall = false;
    try {
      await _play.install();
    } catch (_) {
      // Tried again at the next check.
    }
  }

  static Future<UpdateOutcome> _guard(
    Future<UpdateOutcome> Function() run,
  ) async {
    try {
      return await run();
    } catch (_) {
      return UpdateOutcome.failed;
    }
  }

  Future<DateTime?> _loadOfferedAt() async {
    try {
      return await _store?.loadUpdateOfferedAt();
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveOfferedAt(DateTime t) async {
    try {
      await _store?.saveUpdateOfferedAt(t);
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    super.dispose();
  }
}

/// The Play updater on Android, nothing elsewhere.
PlayUpdates playUpdatesForPlatform() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android
    ? GooglePlayUpdates()
    : const NoPlayUpdates();
