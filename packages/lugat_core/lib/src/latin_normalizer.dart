const Map<String, String> _precomposed = {
  'c\u0327': 'ç',
  'C\u0327': 'Ç',
  's\u0327': 'ş',
  'S\u0327': 'Ş',
  'o\u0308': 'ö',
  'O\u0308': 'Ö',
  'u\u0308': 'ü',
  'U\u0308': 'Ü',
  'g\u0306': 'ğ',
  'G\u0306': 'Ğ',
};

const Map<String, String> _transliteration = {
  'â': 'a',
  'ê': 'e',
  'î': 'i',
  'ô': 'o',
  'û': 'u',
  'ā': 'a',
  'ī': 'i',
  'ū': 'u',
  'ē': 'e',
  'ō': 'o',
  'é': 'e',
  'è': 'e',
  'ṣ': 's',
  'ṭ': 't',
  'ḥ': 'h',
  'ẓ': 'z',
  'ż': 'z',
  'ẕ': 'z',
  'ḏ': 'z',
  'ṯ': 's',
  'ḳ': 'k',
  'ḱ': 'k',
  'ġ': 'ğ',
  'ŋ': 'ng',
  'ñ': 'n',
  'ṅ': 'n',
};

final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{Nd}]', unicode: true);

/// The marks that write an ayn, a hemze or an apostrophe in Latin
/// transcriptions (`Senî'`, `su’âl`, `ʿayb`).
final RegExp latinApostrophe = RegExp("['’‘ʿʾ`´]");

/// Builds the accent-preserving comparison key for Latin transcription text.
String latinAccentKey(String s) {
  final buffer = StringBuffer();
  for (final rune in _mapTransliteration(_turkishLower(_precompose(s))).runes) {
    if (_isArabicScript(rune)) continue;
    final ch = String.fromCharCode(rune);
    if (!_letterOrDigit.hasMatch(ch)) continue;
    buffer.write(ch);
  }
  return buffer.toString();
}

/// Builds the ASCII-only comparison key for Latin transcription text.
String latinAsciiKey(String s) {
  final buffer = StringBuffer();
  for (final rune in latinAccentKey(s).runes) {
    switch (rune) {
      case 0x00E7:
        buffer.write('c');
      case 0x015F:
        buffer.write('s');
      case 0x011F:
        buffer.write('g');
      case 0x00F6:
        buffer.write('o');
      case 0x00FC:
        buffer.write('u');
      case 0x0131:
        buffer.write('i');
      default:
        buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

const Map<String, String> _devoiced = {'b': 'p', 'c': 'ç', 'd': 't', 'g': 'k'};
const Set<String> _keyVowels = {'a', 'e', 'ı', 'i', 'o', 'ö', 'u', 'ü'};

/// Builds the accent key with syllable-final b, c, d, g devoiced to p, ç, t, k.
///
/// Ottoman transcriptions and modern spellings differ only in these
/// positions (kitâb/kitap, reng/renk, kütübhâne/kütüphane), so both sides
/// of a lookup that should treat them as equal use this key.
String latinVoicingKey(String s) {
  final key = latinAccentKey(s);
  final buffer = StringBuffer();
  for (var i = 0; i < key.length; i++) {
    final ch = key[i];
    final coda = i + 1 == key.length || !_keyVowels.contains(key[i + 1]);
    buffer.write(coda ? (_devoiced[ch] ?? ch) : ch);
  }
  return buffer.toString();
}

String _precompose(String s) {
  var out = s;
  for (final entry in _precomposed.entries) {
    out = out.replaceAll(entry.key, entry.value);
  }
  return out;
}

String _turkishLower(String s) {
  final buffer = StringBuffer();
  for (final rune in s.runes) {
    if (rune == 0x0130) {
      buffer.write('i');
    } else if (rune == 0x0049) {
      buffer.write('\u0131');
    } else {
      buffer.write(String.fromCharCode(rune).toLowerCase());
    }
  }
  return buffer.toString();
}

String _mapTransliteration(String s) {
  final buffer = StringBuffer();
  for (final rune in s.runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(_transliteration[ch] ?? ch);
  }
  return buffer.toString();
}

bool _isArabicScript(int rune) =>
    (rune >= 0x0600 && rune <= 0x06FF) ||
    (rune >= 0x0750 && rune <= 0x077F) ||
    (rune >= 0xFB50 && rune <= 0xFDFF) ||
    (rune >= 0xFE70 && rune <= 0xFEFF);
