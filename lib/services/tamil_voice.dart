/// Finds a Tamil text-to-speech voice on the phone that can speak without
/// the internet.
///
/// Android lists every voice of the phone's speech engine. Some Tamil voices
/// only work online (their name often ends in "-network"), and some are
/// listed but not downloaded yet. Neither may be used first, because the app
/// has to work offline.
library;

/// One voice as flutter_tts reports it on Android.
class TtsVoice {
  const TtsVoice({
    required this.name,
    required this.locale,
    this.networkRequired = false,
    this.notInstalled = false,
    this.quality = '',
  });

  final String name;
  final String locale;
  final bool networkRequired;
  final bool notInstalled;
  final String quality;

  /// Reads one entry of `FlutterTts.getVoices`. Returns null for an entry
  /// without a name or locale.
  static TtsVoice? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'];
    final locale = raw['locale'];
    if (name is! String || name.isEmpty) return null;
    if (locale is! String || locale.isEmpty) return null;
    final features = raw['features'];
    final featureList = features is String
        ? features.split('\t')
        : features is List
        ? features.map((f) => '$f').toList()
        : const <String>[];
    final network = raw['network_required'];
    return TtsVoice(
      name: name,
      locale: locale,
      networkRequired:
          network == '1' ||
          network == true ||
          // Some engines report no flag but name the voice this way.
          (network == null && name.toLowerCase().endsWith('-network')),
      notInstalled: featureList.contains(notInstalledFeature),
      quality: raw['quality'] is String ? raw['quality'] as String : '',
    );
  }

  /// Android's TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED.
  static const String notInstalledFeature = 'notInstalled';

  bool get isTamil {
    final l = locale.toLowerCase().replaceAll('_', '-');
    return l == 'ta' || l.startsWith('ta-');
  }

  bool get worksOffline => !networkRequired && !notInstalled;

  /// The map flutter_tts takes in `setVoice`.
  Map<String, String> toSetVoice() => {'name': name, 'locale': locale};

  @override
  String toString() => 'TtsVoice($name, $locale)';
}

const List<String> _qualityOrder = [
  'very high',
  'high',
  'normal',
  'low',
  'very low',
];

int _qualityRank(String q) {
  final i = _qualityOrder.indexOf(q.toLowerCase());
  return i < 0 ? _qualityOrder.length : i;
}

/// The best Tamil voice that works offline, or null when the phone has none.
/// India's Tamil comes before Sri Lanka's or Singapore's, then the better
/// sounding voice.
TtsVoice? pickOfflineTamilVoice(Iterable<Object?>? voices) {
  if (voices == null) return null;
  final usable = [
    for (final raw in voices)
      if (TtsVoice.fromMap(raw) case final v?)
        if (v.isTamil && v.worksOffline) v,
  ];
  if (usable.isEmpty) return null;
  int indiaFirst(TtsVoice v) =>
      v.locale.toLowerCase().replaceAll('_', '-') == 'ta-in' ? 0 : 1;
  usable.sort((a, b) {
    final byPlace = indiaFirst(a).compareTo(indiaFirst(b));
    if (byPlace != 0) return byPlace;
    final byQuality = _qualityRank(a.quality)
        .compareTo(_qualityRank(b.quality));
    if (byQuality != 0) return byQuality;
    return a.name.compareTo(b.name);
  });
  return usable.first;
}

/// Where one line is said from.
enum VoiceSource { phone, clip }

/// The order to try for one line.
///
/// With [preferPhone] and an offline Tamil voice on the phone, the phone
/// speaks first and the app's clip is the backup. Otherwise the app's clip
/// comes first, and any Tamil voice on the phone ([phoneCanSpeak]) is only a
/// backup for a line that has no clip.
List<VoiceSource> voiceOrder({
  required bool preferPhone,
  required bool phoneOffline,
  required bool phoneCanSpeak,
  required bool hasClip,
}) {
  final phoneFirst = preferPhone && phoneOffline;
  return [
    if (phoneFirst) VoiceSource.phone,
    if (hasClip) VoiceSource.clip,
    if (!phoneFirst && phoneCanSpeak) VoiceSource.phone,
  ];
}
