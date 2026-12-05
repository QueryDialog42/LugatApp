import 'arabic_suffixes.dart';
import 'latin_normalizer.dart';
import 'latin_suffixes.dart';
import 'search_keys.dart';
import 'suffix_types.dart';

/// Latin consonant to the Ottoman letter that writes it.
///
/// Only used to choose between the written variants of a suffix, never to
/// spell a word. needs human verification.
const Set<String> _latinVowels = {'a', 'e', 'ı', 'i', 'o', 'ö', 'u', 'ü'};

/// Ottoman letter to the Latin consonant it stands for; vowels are omitted.
const Map<String, String> _arabicConsonant = {
  'ب': 'b',
  'پ': 'p',
  'ت': 't',
  'ث': 's',
  'ج': 'c',
  'چ': 'ç',
  'ح': 'h',
  'خ': 'h',
  'د': 'd',
  'ذ': 'z',
  'ر': 'r',
  'ز': 'z',
  'ژ': 'j',
  'س': 's',
  'ش': 'ş',
  'ص': 's',
  'ض': 'd',
  'ط': 't',
  'ظ': 'z',
  'غ': 'ğ',
  'ف': 'f',
  'ق': 'k',
  'ك': 'k',
  'ک': 'k',
  'گ': 'g',
  'ل': 'l',
  'م': 'm',
  'ن': 'n',
  'ه': 'h',
  'و': 'v',
  'ی': 'y',
  'ي': 'y',
  'ى': 'y',
};

final Map<String, List<ArabicSuffix>> _byRule = () {
  final map = <String, List<ArabicSuffix>>{};
  for (final s in arabicSuffixes) {
    map.putIfAbsent(s.rule, () => []).add(s);
  }
  return map;
}();

final Set<String> _ruleIds = {
  for (final s in latinSuffixes) s.rule,
  for (final s in arabicSuffixes) s.rule,
};

/// Rules whose word-final n is written with kaf-ı nuni (ڭ), without dots.
const Set<String> _finalNunRules = {'gen', 'poss2sg', 'pers2sg'};

/// The Ottoman letter kaf-ı nuni (sağır kef).
const String kafINuni = '\u06AD';

/// Returns the Ottoman spelling of the suffix [rule] written as
/// [latinSurface], or null when the rule has no Ottoman counterpart.
///
/// The variants come from [arabicSuffixes]; the one whose consonants best
/// match the Latin surface wins, so `dan` gives `دن` and `ten` gives `تن`.
String? ottomanSuffix(String rule, String latinSurface) {
  final variants = _byRule[rule];
  if (variants == null) return null;
  String? best;
  var bestScore = -1;
  for (final v in variants) {
    for (final surface in v.surfaces) {
      final score = _score(latinSurface, surface);
      if (score > bestScore) {
        bestScore = score;
        best = surface;
      }
    }
  }
  return best;
}

/// Returns [rootArabic] followed by the Ottoman spelling of every suffix of
/// [candidate], or null when the root is empty or a suffix has no Ottoman
/// counterpart.
///
/// Arabic-script candidates already carry written suffixes and are joined
/// as they are. Nothing is invented: an unmapped suffix yields null.
String? ottomanInflectedForm(String rootArabic, StripCandidate candidate) {
  if (rootArabic.isEmpty) return null;
  final rules = [
    for (final r in candidate.rules)
      if (_ruleIds.contains(r)) r,
  ];
  if (rules.length != candidate.suffixes.length) return null;
  final buffer = StringBuffer(rootArabic);
  for (final (i, surface) in candidate.suffixes.indexed) {
    if (containsArabicScript(surface)) {
      buffer.write(surface);
      continue;
    }
    final last = i == candidate.suffixes.length - 1;
    final written = last && _finalNunRules.contains(rules[i])
        ? _finalNunSuffix(rules[i], surface, buffer.toString())
        : ottomanSuffix(rules[i], surface);
    if (written == null) return null;
    buffer.write(written);
  }
  return buffer.toString();
}

/// The Ottoman spelling of a word-final n suffix: kaf-ı nuni (ڭ) instead of
/// the dotted nun or kaf, with the pronominal n kept after a vowel.
String? _finalNunSuffix(String rule, String latinSurface, String preceding) {
  final written = ottomanSuffix(rule, latinSurface);
  if (written == null) return null;
  var stem = written;
  while (stem.isNotEmpty &&
      (stem.endsWith('\u0646') ||
          stem.endsWith('\u06A9') ||
          stem.endsWith('\u0643'))) {
    stem = stem.substring(0, stem.length - 1);
  }
  return '$stem${_endsWithVowel(preceding) ? '\u0646' : ''}$kafINuni';
}

const Set<int> _vowelLetters = {0x0627, 0x0647, 0x0648, 0x06CC, 0x0649};

bool _endsWithVowel(String s) =>
    s.isNotEmpty && _vowelLetters.contains(s.runes.last);

int _score(String latinSurface, String arabicSurface) {
  final a = _latinConsonants(latinSurface);
  final b = _arabicConsonants(arabicSurface);
  if (a.isEmpty || b.isEmpty) return 0;
  var best = 0;
  final row = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    var diagonal = 0;
    for (var j = 1; j <= b.length; j++) {
      final above = row[j];
      row[j] = a[i - 1] == b[j - 1]
          ? diagonal + 1
          : (row[j - 1] > above ? row[j - 1] : above);
      diagonal = above;
      if (row[j] > best) best = row[j];
    }
  }
  return best;
}

String _latinConsonants(String surface) {
  final buffer = StringBuffer();
  for (final rune in latinAccentKey(surface).runes) {
    final ch = String.fromCharCode(rune);
    if (!_latinVowels.contains(ch)) buffer.write(ch);
  }
  return buffer.toString();
}

String _arabicConsonants(String surface) {
  final buffer = StringBuffer();
  for (final rune in surface.runes) {
    final mapped = _arabicConsonant[String.fromCharCode(rune)];
    if (mapped != null) buffer.write(mapped);
  }
  return buffer.toString();
}
