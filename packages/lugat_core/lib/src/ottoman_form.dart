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
/// غ and ğ count as k: vowel harmony chooses between ق, غ and ک.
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
  'غ': 'k',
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

/// Rules written with د whatever consonant comes before, so `başta` is
/// `باشده` and `tuttu` is `طوتدی` (UD BOUN: about 160 to 3).
const Set<String> _dRules = {
  'loc',
  'abl',
  'past',
  'cop-past',
  'cop3',
  'part-dik',
};

/// Rules that take a pronominal n after a third-person possessive.
const Set<String> _pronominalCases = {'acc', 'dat', 'loc', 'abl', 'eq'};

/// Rules of the short personal endings that follow the past and the
/// conditional.
const Set<String> _personRules = {'pers1sg', 'pers2sg', 'pers1pl', 'pers2pl'};

/// Returns the Ottoman spelling of the suffix [rule] written as
/// [latinSurface], or null when the rule has no Ottoman counterpart.
///
/// The variants come from [arabicSuffixes]; the one whose consonants best
/// match the Latin surface wins, so `dan` gives `دن`. The suffixes in
/// [_dRules] are written with د also after a voiceless consonant, so `ten`
/// gives `دن`. The letter for k and ğ follows vowel harmony: after a back
/// vowel ق and غ, after a front one ک, so `tık` gives `دق` and `erek` gives
/// `هرک`. An a is written with elif, never with he, except as the last
/// letter (user rule): `arak` gives `ارق`, `acak` gives `اجق`, but `da`
/// gives `ده`. The aorist is written by its vowel, so `ir` gives `یر`.
/// [back] tells the harmony when [latinSurface] has no vowel.
/// When [beforeProg] is set, only the variants marked for the position
/// before the progressive are considered, so `mı` gives `می`. When [outer]
/// is set, the variants written before another suffix are preferred, so the
/// past `dı` before `m` gives `د`. When [shortPerson] is set, only the short
/// personal endings are considered.
String? ottomanSuffix(
  String rule,
  String latinSurface, {
  bool beforeProg = false,
  bool outer = false,
  bool shortPerson = false,
  bool? back,
}) {
  final all = _byRule[rule];
  if (all == null) return null;
  if (rule == 'inf') return _infinitiveSurface(latinSurface);
  var surface = latinSurface;
  if (_dRules.contains(rule) && surface.startsWith('t')) {
    surface = 'd${surface.substring(1)}';
  }
  final isBack = latinLastVowelBack(surface) ?? back;
  if (rule == 'part-an') return _participleAn(surface, isBack);
  if (rule == 'prog') return _progressive(surface);
  if (rule == 'aor') return _aorist(surface);
  var variants = all;
  final marked = [
    for (final v in variants)
      if (v.beforeProg) v,
  ];
  if (beforeProg && marked.isNotEmpty) variants = marked;
  if (shortPerson) {
    final short = [
      for (final v in variants)
        if (v.person == PersonKind.short) v,
    ];
    if (short.isNotEmpty) variants = short;
  }
  if (outer) {
    final inner = [
      for (final v in variants)
        if (v.needsOuter) v,
    ];
    if (inner.isNotEmpty) variants = inner;
  }
  String? best;
  var bestScore = -1;
  for (final v in variants) {
    for (final written in v.surfaces) {
      final score =
          _score(surface, written) * 4 + _harmony(surface, written, isBack);
      if (score > bestScore) {
        bestScore = score;
        best = written;
      }
    }
  }
  return best == null
      ? null
      : _elifForA(best, rule, latinSurface, wordFinal: true);
}

/// [written] with every he that writes the a of the Turkish suffix [rule]
/// turned into elif, except the last letter of the word when [wordFinal]
/// is set (user rule): `yazacak` is `یازاجق`, `yazsam` is `یازسام`, but
/// `yazsa` is `یازسه`. A suffix with an e, or a Persian or Arabic one
/// (`خانه`), is left as it is.
String _elifForA(String written, String rule, String latinSurface,
    {required bool wordFinal}) {
  if (arabicForeignRules.contains(rule)) return written;
  final key = latinAccentKey(latinSurface);
  if (!key.contains('a') || key.contains('e')) return written;
  const he = '\u0647';
  const elif = '\u0627';
  final keepLast = wordFinal && written.endsWith(he);
  final body = keepLast ? written.substring(0, written.length - 1) : written;
  return '${body.replaceAll(he, elif)}${keepLast ? he : ''}';
}

/// Whether the last vowel of [latin] is a back vowel, or null when it has
/// no vowel.
bool? latinLastVowelBack(String latin) {
  final key = latinAccentKey(latin);
  for (var i = key.length - 1; i >= 0; i--) {
    if (_latinVowels.contains(key[i])) return _backVowels.contains(key[i]);
  }
  return null;
}

/// One point when the k-letters of [arabic] follow the vowel harmony of
/// [latin]: ق for a back k, غ for a back ğ, ک for a front k or ğ.
int _harmony(String latin, String arabic, bool? back) {
  if (back == null) return 0;
  final hasK = latin.contains('k');
  final hasG = latin.contains('ğ');
  if (!hasK && !hasG) return 0;
  const kafs = {'\u06A9', '\u0643'};
  final letters = arabic.split('');
  final want = !back
      ? letters.any(kafs.contains)
      : (hasG ? letters.contains('\u063A') : letters.contains('\u0642'));
  return want ? 1 : 0;
}

/// The Ottoman spelling of the participle `-(y)An`: `ان` after a back vowel
/// and `ن` after a front one, with `ی` for the buffer y (UD BOUN: 292 to 5).
String _participleAn(String latinSurface, bool? back) {
  final y = latinSurface.startsWith('y') ? '\u06CC' : '';
  return back == false ? '${y}\u0646' : '$y\u0627\u0646';
}

/// The Ottoman spelling of the aorist by its vowel: `یر` for ı and i, `ور`
/// for u and ü, `ار` for a, and `ر` for e and after a vowel, so `kalır` is
/// `قالیر`, `olur` `اولور`, `çıkar` `چیقار` and `güler` `کولر` (UD BOUN).
String _aorist(String latinSurface) {
  final key = latinAccentKey(latinSurface);
  final vowel = key.length > 1 ? key[0] : '';
  return switch (vowel) {
    'ı' || 'i' => '\u06CC\u0631',
    'u' || 'ü' => '\u0648\u0631',
    'a' => '\u0627\u0631',
    _ => '\u0631',
  };
}

/// The Ottoman spelling of the progressive: `ویور` when its vowel is u or ü,
/// `یور` otherwise.
String _progressive(String latinSurface) {
  final key = latinAccentKey(latinSurface);
  return key.startsWith('u') || key.startsWith('ü')
      ? '\u0648\u06CC\u0648\u0631'
      : '\u06CC\u0648\u0631';
}

/// Returns [rootArabic] followed by the Ottoman spelling of every suffix of
/// [candidate], or null when the root is empty or a suffix has no Ottoman
/// counterpart.
///
/// Arabic-script candidates already carry written suffixes and are joined
/// as they are. A verb candidate is written from its stem, without the
/// infinitive ending, so `bırakıyor` gives `براقیور`. A case with the
/// pronominal n after a third-person possessive is written with ن, and the
/// possessive vowel before it is not written: `tarafında` gives `طرفنده`,
/// `lokmasını` gives `لقمهسنی`. A noun whose k softens to ğ before a vowel
/// is written with غ: `yazmağa` gives `یازمغه`. The a of a suffix is
/// written with elif unless it ends the word: `yazacak` gives `یازاجق`,
/// `tarafındaki` gives `طرفنداکی`, `kitaba` gives `کتابه`. Nothing is invented: an
/// unmapped suffix or a verb root without an infinitive yields null.
String? ottomanInflectedForm(String rootArabic, StripCandidate candidate) {
  if (rootArabic.isEmpty) return null;
  final rules = [
    for (final r in candidate.rules)
      if (_ruleIds.contains(r)) r,
  ];
  if (rules.length != candidate.suffixes.length) return null;
  final verb = candidate.rules.contains('verb-infinitive');
  var base = verb ? _verbStem(rootArabic) : rootArabic;
  if (base == null || base.isEmpty) return null;
  if (!verb &&
      candidate.rules.contains('softening-reversal') &&
      base.endsWith('\u0642')) {
    base = '${base.substring(0, base.length - 1)}\u063A';
  }
  final pronominal = candidate.rules.contains('buffer-n');
  final suffixes = candidate.suffixes;
  final buffer = StringBuffer(base);
  bool? back;
  for (final (i, surface) in suffixes.indexed) {
    if (containsArabicScript(surface)) {
      buffer.write(surface);
      continue;
    }
    final rule = rules[i];
    final previous = i == 0 ? null : rules[i - 1];
    final next = i + 1 < rules.length ? rules[i + 1] : null;
    final nextSurface = i + 1 < suffixes.length ? suffixes[i + 1] : null;
    back = latinLastVowelBack(surface) ?? back;
    final nCase = pronominal && next != null && _pronominalCases.contains(next);
    final String? written;
    if (rule == 'poss3sg' && nCase) {
      written = surface.startsWith('s') ? '\u0633' : '';
    } else if (rule == 'poss3pl' && nCase && (next == 'loc' || next == 'abl')) {
      written = '\u0644\u0631';
    } else if (pronominal &&
        _pronominalCases.contains(rule) &&
        (previous == 'poss3sg' || previous == 'poss3pl')) {
      written = ottomanSuffix('$rule-n', surface);
    } else if (rule == 'inf' &&
        nextSurface != null &&
        _startsWithVowel(nextSurface) &&
        back == true) {
      written = '\u0645\u063A';
    } else if (rule == 'part-dik' && next != null) {
      written = _participleDik(surface, back);
    } else if (rule == 'pot') {
      written = _potSurface(surface, candidate.rules.contains('buffer-y'));
    } else {
      final picked = ottomanSuffix(
        rule,
        surface,
        beforeProg: next == 'prog',
        outer: (rule == 'past' || rule == 'cop-past') &&
            next != null &&
            _personRules.contains(next),
        shortPerson: _personRules.contains(rule) &&
            (previous == 'past' ||
                previous == 'cop-past' ||
                previous == 'cond'),
        back: back,
      );
      written = picked != null && next == null && _finalNunRules.contains(rule)
          ? _finalNun(picked, buffer.toString())
          : picked;
    }
    if (written == null) return null;
    buffer.write(_join(
        buffer.toString(),
        _elifForA(written, rule, surface,
            wordFinal: i == suffixes.length - 1)));
  }
  return buffer.toString();
}

bool _startsWithVowel(String latin) {
  final key = latinAccentKey(latin);
  return key.isNotEmpty && _latinVowels.contains(key[0]);
}

/// The Ottoman spelling of the `-DIk` participle before another suffix:
/// `دیغ` after a back vowel, `دیک` after a front one (UD BOUN: 44 to 0).
String _participleDik(String latinSurface, bool? back) {
  final isBack = latinLastVowelBack(latinSurface) ?? back;
  return isBack == false ? '\u062F\u06CC\u06A9' : '\u062F\u06CC\u063A';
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

/// The Ottoman spelling [written] of a word-final n suffix with kaf-ı nuni
/// (ڭ) instead of the dotted nun or kaf, with the pronominal n kept after a
/// vowel.
String _finalNun(String written, String preceding) {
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
    if (!_latinVowels.contains(ch)) buffer.write(ch == 'ğ' ? 'k' : ch);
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
