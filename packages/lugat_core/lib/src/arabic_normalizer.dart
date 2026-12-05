import 'presentation_forms.g.dart';

const Set<int> _deleted = {
  0x200B,
  0x200C,
  0x200D,
  0x200E,
  0x200F,
  0x202A,
  0x202B,
  0x202C,
  0x202D,
  0x202E,
  0x2066,
  0x2067,
  0x2068,
  0x2069,
  0x00AD,
  0xFEFF,
  0x0640,
  0x064B,
  0x064C,
  0x064D,
  0x064E,
  0x064F,
  0x0650,
  0x0651,
  0x0652,
  0x0653,
  0x0654,
  0x0655,
  0x0656,
  0x0657,
  0x0658,
  0x0659,
  0x065A,
  0x065B,
  0x065C,
  0x065D,
  0x065E,
  0x065F,
  0x0670,
  0x06D6,
  0x06D7,
  0x06D8,
  0x06D9,
  0x06DA,
  0x06DB,
  0x06DC,
  0x06DD,
  0x06DE,
  0x06DF,
  0x06E0,
  0x06E1,
  0x06E2,
  0x06E3,
  0x06E4,
  0x06E5,
  0x06E6,
  0x06E7,
  0x06E8,
  0x06E9,
  0x06EA,
  0x06EB,
  0x06EC,
  0x06ED,
};

const Set<int> _whitespace = {
  0x09,
  0x0A,
  0x0B,
  0x0C,
  0x0D,
  0x20,
  0x85,
  0xA0,
  0x1680,
  0x2000,
  0x2001,
  0x2002,
  0x2003,
  0x2004,
  0x2005,
  0x2006,
  0x2007,
  0x2008,
  0x2009,
  0x200A,
  0x2028,
  0x2029,
  0x202F,
  0x205F,
  0x3000,
};

/// Normalizes Arabic-script text into a loose comparison key.
String normalizeArabicLoose(String s) => _normalize(s, loose: true);

/// Loose key with spaces removed, used to look up Arabic-script roots.
///
/// Ottoman texts often write suffixes and the copula as separate words
/// (ويرمه دن, قلم ایدی), so lookups ignore spaces.
String arabicRootKey(String s) => normalizeArabicLoose(s).replaceAll(' ', '');

/// Normalizes Arabic-script text into a strict comparison key.
String normalizeArabicStrict(String s) => _normalize(s, loose: false);

String _normalize(String s, {required bool loose}) {
  final buffer = StringBuffer();
  var pendingSpace = false;
  for (final rune in _expand(s)) {
    if (_deleted.contains(rune)) continue;
    if (_whitespace.contains(rune)) {
      pendingSpace = buffer.isNotEmpty;
      continue;
    }
    final mapped = _unify(rune, loose: loose);
    if (mapped == null) continue;
    if (pendingSpace) {
      buffer.write(' ');
      pendingSpace = false;
    }
    buffer.write(mapped);
  }
  return buffer.toString();
}

List<int> _expand(String s) {
  final out = <int>[];
  for (final rune in s.runes) {
    final mapped = presentationForms[rune];
    if (mapped == null) {
      out.add(rune);
    } else {
      out.addAll(mapped.runes);
    }
  }
  return out;
}

String? _unify(int rune, {required bool loose}) {
  if (rune >= 0x0660 && rune <= 0x0669) {
    return String.fromCharCode(0x30 + rune - 0x0660);
  }
  if (rune >= 0x06F0 && rune <= 0x06F9) {
    return String.fromCharCode(0x30 + rune - 0x06F0);
  }
  switch (rune) {
    case 0x064A:
    case 0x0649:
    case 0x06CC:
    case 0x06D2:
    case 0x06D3:
      return '\u06CC';
    case 0x0629:
    case 0x06C0:
    case 0x06C1:
    case 0x06BE:
    case 0x06D5:
      return '\u0647';
    case 0x0671:
      return '\u0627';
    case 0x0643:
    case 0x06AA:
      return '\u06A9';
  }
  if (loose) {
    if (rune == 0x06AF ||
        rune == 0x06AD ||
        rune == 0x0763 ||
        (rune >= 0x06B0 && rune <= 0x06B4)) {
      return '\u06A9';
    }
    if (rune == 0x0622 || rune == 0x0623 || rune == 0x0625) {
      return '\u0627';
    }
    if (rune == 0x0621 ||
        rune == 0x0626 ||
        rune == 0x0624 ||
        rune == 0x0678 ||
        rune == 0x0674) {
      return null;
    }
  }
  return String.fromCharCode(rune);
}
