/// Every short line the app says aloud outside the letter lessons, and the
/// bundled clip for each. The clips are made from this list (see
/// tool/voice/make_clips.py), so a line added here needs a new clip.
library;

import 'dart:convert';

import 'friends.dart';
import 'game_words.dart';
import 'kutti_lines.dart';
import 'pet_items.dart';
import 'word_sections.dart';

/// The bundled clip for [tamil], named by a stable hash of the text. Kutti's
/// lines are in Kutti's own higher voice, so they have their own folder.
String phraseAsset(String tamil, {bool kutti = false}) =>
    'audio/${kutti ? 'kutti' : 'phrases'}/${phraseKey(tamil)}.ogg';

/// FNV-1a (32-bit) over the UTF-8 bytes, as 8 hex digits. The clip maker
/// takes the file names from tool/audio_manifest.csv, which Dart writes.
String phraseKey(String tamil) {
  var h = 0x811c9dc5;
  for (final b in utf8.encode(tamil)) {
    h ^= b;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

/// Lines Kutti says (spoken in Kutti's higher voice).
List<String> kuttiLines() {
  final out = <String>{
    KuttiSays.hello,
    KuttiSays.thanks,
    KuttiSays.yummy,
    KuttiSays.tickle,
    KuttiSays.laugh,
    KuttiSays.wake,
  };
  for (final i in petItems) {
    out
      ..add(i.tamil)
      ..add('${i.tamil}!')
      ..add('${i.tamil}! ${KuttiSays.yummy}')
      ..add('${i.tamil}! ${KuttiSays.thanks}');
  }
  for (final s in sayings) {
    out.add(s.tamil);
  }
  for (final f in friends) {
    out.add(f.hello);
  }
  return out.toList();
}

/// Words the word games read out (spoken in the plain reading voice).
List<String> gameLines() => {for (final w in gameWords) w.tamil}.toList();

/// Section names and words the picture word sections read out (plain reading
/// voice), apart from the ones the word games already say.
List<String> sectionOnlyLines() {
  final games = gameLines().toSet();
  return [
    for (final t in sectionLines())
      if (!games.contains(t)) t,
  ];
}
