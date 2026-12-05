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

/// Back vowels of Turkish; the others are front vowels.
const Set<String> _backVowels = {'a', 'ı', 'o', 'u'};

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
/// When [beforeProg] is set, only the variants marked for the position
/// before the progressive are considered, so `mı` gives `می`.
String? ottomanSuffix(
  String rule,
  String latinSurface, {
  bool beforeProg = false,
}) {
  final all = _byRule[rule];
  if (all == null) return null;
  if (rule == 'inf') return _infinitiveSurface(latinSurface);
  final marked = [
    for (final v in all)
      if (v.beforeProg) v,
  ];
  final variants = beforeProg && marked.isNotEmpty ? marked : all;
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
/// as they are. A verb candidate is written from its stem, without the
/// infinitive ending, so `bırakıyor` gives `براقیور`. Nothing is invented:
/// an unmapped suffix or a verb root without an infinitive yields null.
String? ottomanInflectedForm(String rootArabic, StripCandidate candidate) {
  if (rootArabic.isEmpty) return null;
  final rules = [
    for (final r in candidate.rules)
      if (_ruleIds.contains(r)) r,
  ];
  if (rules.length != candidate.suffixes.length) return null;
  final verb = candidate.rules.contains('verb-infinitive');
  final base = verb ? _verbStem(rootArabic) : rootArabic;
  if (base == null || base.isEmpty) return null;
  final buffer = StringBuffer(base);
  for (final (i, surface) in candidate.suffixes.indexed) {
    if (containsArabicScript(surface)) {
      buffer.write(surface);
      continue;
    }
    final last = i == candidate.suffixes.length - 1;
    final beforeProg = i + 1 < rules.length && rules[i + 1] == 'prog';
    final written = last && _finalNunRules.contains(rules[i])
        ? _finalNunSuffix(rules[i], surface, buffer.toString())
        : rules[i] == 'pot'
            ? _potSurface(surface, candidate.rules.contains('buffer-y'))
            : ottomanSuffix(rules[i], surface, beforeProg: beforeProg);
    if (written == null) return null;
    buffer.write(_join(buffer.toString(), written));
  }
  return buffer.toString();
}

/// Appends [suffix] to [stem], dropping a letter the two share at the join so
/// `می` + `یور` is written `میور`.
String _join(String stem, String suffix) {
  if (stem.isEmpty || suffix.isEmpty) return suffix;
  if (stem.runes.last == suffix.runes.first) {
    return String.fromCharCodes(suffix.runes.skip(1));
  }
  return suffix;
}

/// The Ottoman spelling of the potential `-(y)A`: `یه` when the buffer y is
/// written, otherwise `ا` after a back vowel and `ه` after a front one.
String _potSurface(String latinSurface, bool bufferY) {
  if (bufferY) return '\u06CC\u0647';
  return latinSurface.startsWith('a') ? '\u0627' : '\u0647';
}

/// The Ottoman spelling of the infinitive: `مق` with kalın k after a back
/// vowel, `مك` with ince k after a front one, so `mak` gives `مق` and `mek`
/// gives `مك`.
String _infinitiveSurface(String latinSurface) {
  final key = latinAccentKey(latinSurface);
  for (var i = key.length - 1; i >= 0; i--) {
    final ch = key[i];
    if (_latinVowels.contains(ch)) {
      return _backVowels.contains(ch) ? '\u0645\u0642' : '\u0645\u0643';
    }
  }
  return '\u0645\u0642';
}

/// The stem of a verb written as an infinitive: [rootArabic] without its
/// `مق` or `مك` ending, or null when it has neither.
String? _verbStem(String rootArabic) {
  for (final ending in const ['\u0645\u0642', '\u0645\u0643']) {
    if (rootArabic.endsWith(ending)) {
      return rootArabic.substring(0, rootArabic.length - ending.length);
    }
  }
  return null;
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
