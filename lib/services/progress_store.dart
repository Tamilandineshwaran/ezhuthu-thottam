import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../logic/progress.dart';

/// Saves progress on the phone only. Nothing is sent anywhere.
class ProgressStore {
  ProgressStore(this._prefs);

  static const String key = 'progress_v1';
  static const String unlockedKey = 'full_garden_unlocked';
  static const String adFreeKey = 'ad_free_owned';

  final SharedPreferencesAsync _prefs;

  Future<Progress> load() async {
    try {
      final raw = await _prefs.getString(key);
      if (raw == null) return Progress();
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Progress.fromJson(Map<String, Object?>.from(decoded));
      }
    } on FormatException {
      // A damaged file starts a fresh garden rather than stopping the app.
    }
    return Progress();
  }

  Future<void> save(Progress p) =>
      _prefs.setString(key, jsonEncode(p.toJson()));

  Future<bool> loadUnlocked() async =>
      await _prefs.getBool(unlockedKey) ?? false;

  Future<void> saveUnlocked(bool v) => _prefs.setBool(unlockedKey, v);

  /// Whether the grown-up bought the ad-free version. Kept on the phone so
  /// ads stay off when the phone is offline.
  Future<bool> loadAdFree() async => await _prefs.getBool(adFreeKey) ?? false;

  Future<void> saveAdFree(bool v) => _prefs.setBool(adFreeKey, v);
}
