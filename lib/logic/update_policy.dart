/// Decides how hard to push a new version from Google Play.
///
/// Play tells the app two things about a waiting update: its priority (0 to
/// 5, set only when a release is uploaded through the Play Developer API) and
/// how many days the phone has known about it. A release uploaded by hand in
/// Play Console always has priority 0, so the days are what usually force the
/// update: a gentle offer first, then a required update after
/// [forceAfterDays].
library;

/// Days after Play first sees an update before the app requires it.
const int forceAfterDays = 3;

/// Play update priority (from the Play Developer API) that is required at
/// once. 4 and 5 mean "must update now".
const int forcePriority = 4;

/// What Google Play said about updates, in plain terms.
class UpdateFacts {
  const UpdateFacts({
    this.available = false,
    this.inProgress = false,
    this.downloading = false,
    this.downloaded = false,
    this.immediateAllowed = false,
    this.flexibleAllowed = false,
    this.priority = 0,
    this.stalenessDays,
  });

  /// Nothing to update, or Play could not be asked.
  static const UpdateFacts none = UpdateFacts();

  /// A newer version is in Google Play.
  final bool available;

  /// An update this app started earlier is still under way.
  final bool inProgress;

  /// A background download is still running.
  final bool downloading;

  /// A background download finished and only needs installing.
  final bool downloaded;
  final bool immediateAllowed;
  final bool flexibleAllowed;
  final int priority;

  /// Days since Play on this phone learned of the update, if known.
  final int? stalenessDays;

  /// True when this update has to be installed before the child plays on.
  bool get required =>
      priority >= forcePriority || (stalenessDays ?? 0) >= forceAfterDays;
}

enum UpdatePlan {
  /// Nothing to do.
  none,

  /// Offer the update; it downloads while the child keeps playing.
  offer,

  /// Play's full-screen update, which must finish before the app goes on.
  require,

  /// A downloaded update is waiting: install it (the app restarts).
  install,
}

UpdatePlan planUpdate(UpdateFacts f) {
  if (f.downloaded) return UpdatePlan.install;
  if (f.inProgress) {
    // Play asks apps to resume a required update that was interrupted. An
    // offered update that is still downloading is left to finish.
    return f.required && f.immediateAllowed
        ? UpdatePlan.require
        : UpdatePlan.none;
  }
  if (f.downloading) return UpdatePlan.none;
  if (!f.available) return UpdatePlan.none;
  if (f.required && f.immediateAllowed) return UpdatePlan.require;
  if (f.flexibleAllowed) return UpdatePlan.offer;
  return UpdatePlan.none;
}
