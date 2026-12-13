import 'arabic_suffixes.dart';
import 'latin_normalizer.dart';
import 'latin_suffix_stripper.dart';
import 'latin_suffixes.dart';
import 'pronoun.dart';
import 'search_keys.dart';
import 'suffix_types.dart';

const Set<String> _latinVowels = {'a', 'e', 'ı', 'i', 'o', 'ö', 'u', 'ü'};

const Set<String> _wideVowels = {'a', 'e'};

const Set<String> _closeVowels = {'ı', 'i', 'u', 'ü'};

/// Ottoman letters written for a wide vowel (a/e).
const Set<String> _wideLetters = {'ا', 'ه'};

/// Ottoman letters written for a close vowel (ı/i/u/ü).
const Set<String> _closeLetters = {'و', 'ی', 'ي', 'ى'};

/// Ottoman letter to the Latin consonants it can stand for.
const Map<String, Set<String>> _consonants = {
  'ب': {'b', 'p'},
  'پ': {'p'},
  'ت': {'t', 'd'},
  'ث': {'s'},
  'ج': {'c', 'ç'},
  'چ': {'ç', 'c'},
  'ح': {'h'},
  'خ': {'h'},
  'د': {'d', 't'},
  'ذ': {'z'},
  'ر': {'r'},
  'ز': {'z'},
  'ژ': {'j'},
  'س': {'s'},
  'ش': {'ş'},
  'ص': {'s'},
  'ض': {'d', 'z'},
  'ط': {'t'},
  'ظ': {'z'},
  'غ': {'ğ', 'g'},
  'ف': {'f'},
  'ق': {'k'},
  'ك': {'k', 'n', 'ğ', 'g'},
  'ک': {'k', 'n', 'ğ', 'g'},
  'گ': {'g'},
  'ل': {'l'},
  'م': {'m'},
  'ن': {'n'},
  'ه': {'h'},
  'و': {'v'},
  'ی': {'y'},
  'ي': {'y'},
  'ى': {'y'},
};

/// Latin consonant of a written root's final letter to the letter written
/// before a vowel, for the `softening-reversal` repair.
const Map<String, String> _softened = {'t': 'd', 'k': 'ğ', 'ç': 'c', 'p': 'b'};

/// Rules whose plain-letter templates are separate words (`idi`, `ile`).
const Set<String> _separateWordRules = {
  'cop-past',
  'cop-evid',
  'cop-cond',
  'cop-ken',
  'ins',
};

final Set<String> _shortBaseRules = {
  for (final s in latinSuffixes)
    if (s.shortBase) s.rule,
};

final Set<String> _poss3Rules = {
  for (final s in latinSuffixes)
    if (s.poss3) s.rule,
};

/// Template of the third-person possessive that a pronominal-n case
/// follows when the Ottoman spelling leaves it unwritten.
const String _poss3Template = '(s)I';

final RegExp _archiphoneme = RegExp(r'[AIDC(]');

/// Returns [rootLatin] followed by the Latin spelling of every suffix of
/// [candidate], or null when the candidate's suffixes are not in Arabic
/// script, a suffix has no Latin counterpart, or a repair cannot be
/// mirrored in Latin.
///
/// This is the reverse of `ottomanInflectedForm`: an Ottoman query such as
/// `كتابلرمدن` gives `kitâblarımdan` from the root `kitâb`. The root keeps its
/// source spelling and each suffix follows the root's written final letter,
/// so `كتابدن` gives `kitâbdan`. Where a rule has several Latin templates,
/// the Ottoman surface chooses: `ار` gives the aorist `ar`, `یر` gives `ır`.
/// A pronominal-n case written without its possessive (`لرندن`) gets the
/// unwritten third-person possessive vowel: `kitâblarından`, except on a
/// pronoun, which takes the n itself: `اونی` gives `onu`. Nothing is
/// invented: an unmapped suffix yields null.
String? latinInflectedForm(String rootLatin, StripCandidate candidate) {
  if (rootLatin.trim().isEmpty) return null;
  if (!candidate.suffixes.any(containsArabicScript)) return null;
  final rules = [
    for (final r in candidate.rules)
      if (_isSuffixRule(r)) r,
  ];
  if (rules.length != candidate.suffixes.length) return null;
  if (candidate.rules.contains('singular-restore')) return null;
  var text = rootLatin.trim();
  if (candidate.rules.contains('verb-infinitive')) {
    final stem = _verbStem(text);
    if (stem == null) return null;
    text = stem;
  }
  if (candidate.rules.contains('softening-reversal')) text = _soften(text);
  for (final (i, surface) in candidate.suffixes.indexed) {
    final rule = rules[i];
    if (rule == 'prog') text = _dropFinalVowel(text);
    final previous = i == 0 ? null : rules[i - 1];
    if (rule.endsWith('-n') &&
        !(i == 0 && isPronominalNPronoun(rootLatin)) &&
        (previous == null || !_poss3Rules.contains(previous))) {
      text += realizeLatinSuffix(_poss3Template, text);
    }
    final written = _latinSuffix(
      rule,
      surface,
      text,
      previous: previous,
      next: i + 1 < rules.length ? rules[i + 1] : null,
    );
    if (written == null) return null;
    text += written;
  }
  return text;
}

/// Returns how the Latin word analysed as [candidate] reads with the root
/// spelled [rootLatin] as the source writes it, or null when it cannot be
/// rebuilt.
///
/// The suffixes are appended as typed, after the stripper's root repairs are
/// undone: a verb is read from its stem, a reinserted vowel is dropped again
/// (`ağız` + `ı` gives `ağzı`), a reduced double consonant is doubled
/// (`hak` + `ı` gives `hakkı`), a softened final consonant is softened (`git`
/// + `iyor` gives `gidiyor`), and the progressive narrows a final vowel
/// (`bekle` + `iyor` gives `bekliyor`). So `kitabı` read with the root
/// `kitâb` gives `kitâbı`. When [typed], the word as written, softens the
/// root's final consonant where the source spelling cannot show it, the
/// typed letter is kept: `gidiyor` read with `gitmek` gives `gidiyor`,
/// `ağacı` with `ağaç` gives `ağacı`. Only softening is taken from [typed],
/// never hardening. A candidate with Arabic-script suffixes or a restored
/// singular yields null.
String? latinReading(String rootLatin, StripCandidate candidate,
    {String? typed}) {
  var text = rootLatin.trim();
  if (text.isEmpty) return null;
  final rules = candidate.rules;
  if (rules.contains('singular-restore')) return null;
  if (candidate.suffixes.any(containsArabicScript)) return null;
  if (rules.contains('verb-infinitive')) {
    final stem = _verbStem(text);
    if (stem == null) return null;
    text = stem;
  }
  if (rules.contains('vowel-drop-reinsert')) {
    final dropped = _dropLastVowel(text);
    if (dropped == null) return null;
    text = dropped;
  }
  if (rules.contains('geminate-reduction')) text += text[text.length - 1];
  if (rules.contains('softening-reversal')) text = _soften(text);
  if (typed != null) text = _typedSoftening(text, typed, candidate.suffixes);
  if (rules.contains('buffer-y-root')) text += 'y';
  if (candidate.apostrophe) text += "'";
  for (final surface in candidate.suffixes) {
    if (_progressive.hasMatch(surface)) text = _dropFinalVowel(text);
    text += surface;
  }
  return text;
}

final RegExp _progressive = RegExp('^[ıiuü]?yor');

/// [text] with its final consonant softened when [typed] softens it before
/// [suffixes].
String _typedSoftening(String text, String typed, List<String> suffixes) {
  final key = latinAccentKey(typed);
  final tail = suffixes.join();
  if (text.isEmpty || !key.endsWith(tail) || key.length == tail.length) {
    return text;
  }
  final typedLast = key[key.length - tail.length - 1];
  final last = text[text.length - 1];
  return _softened[last] == typedLast
      ? '${text.substring(0, text.length - 1)}$typedLast'
      : text;
}

/// [text] without its last vowel, or null when it has none.
String? _dropLastVowel(String text) {
  final runes = text.runes.toList();
  for (var i = runes.length - 1; i >= 0; i--) {
    final key = latinAccentKey(String.fromCharCode(runes[i]));
    if (key.isNotEmpty && _latinVowels.contains(key)) {
      return String.fromCharCodes([...runes.take(i), ...runes.skip(i + 1)]);
    }
  }
  return null;
}

final Set<String> _arabicRuleIds = {for (final s in arabicSuffixes) s.rule};

bool _isSuffixRule(String rule) => _arabicRuleIds.contains(rule);

List<LatinSuffix> _templates(String rule) {
  final base = rule.endsWith('-n') ? rule.substring(0, rule.length - 2) : rule;
  final poss3 = base != rule;
  return [
    for (final s in latinSuffixes)
      if (s.rule == base && s.needsPoss3 == poss3 && !s.hyphenOnly) s,
  ];
}

String? _latinSuffix(
  String rule,
  String surface,
  String preceding, {
  required String? previous,
  required String? next,
}) {
  var options = _templates(rule);
  if (options.isEmpty) return null;
  final separate = _separateWordRules.contains(rule);
  bool plainWord(LatinSuffix s) => !_archiphoneme.hasMatch(s.template);
  if (separate) {
    final wantsWord = surface.startsWith('ای');
    options = [
      for (final s in options)
        if (plainWord(s) == wantsWord) s,
    ];
    if (wantsWord && options.isNotEmpty) return ' ${options.first.template}';
  }
  if (options.any((s) => s.person != PersonKind.none) &&
      options.any((s) => s.person == PersonKind.short)) {
    final short = previous != null && _shortBaseRules.contains(previous);
    options = [
      for (final s in options)
        if ((s.person == PersonKind.short) == short) s,
    ];
  }
  if (surface.contains('غ')) {
    final soft = [
      for (final s in options)
        if (s.template.contains('ğ')) s,
    ];
    if (soft.isNotEmpty) options = soft;
  } else {
    options = [
      for (final s in options)
        if (!s.vowelFollows && !s.template.contains('ğ')) s,
    ];
  }
  options = [
    for (final s in options)
      if (!s.direct && s.beforeProg == (next == 'prog')) s,
  ];
  if (options.isEmpty) return null;
  String? best;
  var bestScore = -1;
  for (final s in options) {
    final realized = realizeLatinSuffix(s.template, preceding);
    final score = _score(realized, surface);
    if (score > bestScore) {
      bestScore = score;
      best = realized;
    }
  }
  return best;
}

/// How well [latin] matches the Ottoman [surface]: shared consonants in
/// order, plus one when the written vowel letters agree with the vowel
/// height of [latin].
int _score(String latin, String surface) {
  final letters = [for (final r in surface.runes) String.fromCharCode(r)];
  final latinConsonants = [
    for (final ch in latin.split(''))
      if (!_latinVowels.contains(ch)) ch,
  ];
  final row = List<int>.filled(letters.length + 1, 0);
  var shared = 0;
  for (final c in latinConsonants) {
    var diagonal = 0;
    for (var j = 1; j <= letters.length; j++) {
      final above = row[j];
      row[j] = (_consonants[letters[j - 1]]?.contains(c) ?? false)
          ? diagonal + 1
          : (row[j - 1] > above ? row[j - 1] : above);
      diagonal = above;
      if (row[j] > shared) shared = row[j];
    }
  }
  final wide = letters.any(_wideLetters.contains);
  final close = letters.any(_closeLetters.contains);
  final latinWide = latin.split('').any(_wideVowels.contains);
  final latinClose = latin.split('').any(_closeVowels.contains);
  final vowelMatch =
      (wide && latinWide && !latinClose) || (close && latinClose && !latinWide);
  return shared * 2 + (vowelMatch ? 1 : 0);
}

/// [rootLatin] without its infinitive ending `mak`/`mek`, or null.
String? _verbStem(String rootLatin) {
  final key = latinAccentKey(rootLatin);
  if (!key.endsWith('mak') && !key.endsWith('mek')) return null;
  final runes = rootLatin.runes.toList();
  var removed = 0;
  var end = runes.length;
  while (end > 0 && removed < 3) {
    end--;
    if (latinAccentKey(String.fromCharCode(runes[end])).isNotEmpty) removed++;
  }
  final stem = String.fromCharCodes(runes, 0, end);
  return latinAccentKey(stem).isEmpty ? null : stem;
}

String _soften(String text) {
  if (text.isEmpty) return text;
  final last = text[text.length - 1];
  final soft = _softened[last];
  return soft == null ? text : '${text.substring(0, text.length - 1)}$soft';
}

/// [text] without a final vowel, as the progressive narrows it: `bekle`
/// + `iyor` is written `bekliyor`.
String _dropFinalVowel(String text) {
  final key = latinAccentKey(text);
  if (key.length < 2 || !_latinVowels.contains(key[key.length - 1])) {
    return text;
  }
  final runes = text.runes.toList();
  var end = runes.length;
  while (
      end > 0 && latinAccentKey(String.fromCharCode(runes[end - 1])).isEmpty) {
    end--;
  }
  return String.fromCharCodes(runes, 0, end - 1);
}
