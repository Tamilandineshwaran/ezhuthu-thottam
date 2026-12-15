import '../data/letters.dart';

// Tamil vowel signs and the pulli (0x0BBE to 0x0BCD) and the length mark
// (0x0BD7) join the letter before them.
bool _isCombining(int r) => (r >= 0x0BBE && r <= 0x0BCD) || r == 0x0BD7;

/// Splits a Tamil word into the letters a child sees: பூனை becomes [பூ, னை].
/// A consonant with its pulli (க்) or a vowel sign (கா) stays one letter.
List<String> splitLetters(String word) {
  final out = <String>[];
  final buf = StringBuffer();
  for (final r in word.runes) {
    if (buf.isNotEmpty && !_isCombining(r)) {
      out.add(buf.toString());
      buf.clear();
    }
    buf.writeCharCode(r);
  }
  if (buf.isNotEmpty) out.add(buf.toString());
  return out;
}

final Map<String, Letter> _byGlyph = {for (final l in Alphabet.all) l.glyph: l};

/// The alphabet letter drawn as [glyph], or null for anything else.
Letter? letterOfGlyph(String glyph) => _byGlyph[glyph];
