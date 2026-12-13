import 'latin_normalizer.dart';
import 'search_keys.dart';
import 'suffix_types.dart';

/// Case endings after `o`, `bu` and `şu`, which take them with a pronominal
/// n and no possessive before it (`o` + `nu`), with their rule ids. The
/// dative is left out: the dictionary has it as words of their own with
/// kâf-ı nûnî (`buña` `بوكا`).
const Map<String, String> _pronominalNEndings = {
  'nu': 'acc-n',
  'nun': 'gen',
  'nda': 'loc-n',
  'ndan': 'abl-n',
};

/// Regular case endings after the personal pronouns, with their rule ids.
/// The dative and genitive are words of their own (`saña`, `seniñ`).
const Map<String, String> _regularEndings = {
  'i': 'acc',
  'de': 'loc',
  'den': 'abl',
};

const Map<String, Map<String, String>> _endings = {
  'o': _pronominalNEndings,
  'bu': _pronominalNEndings,
  'şu': _pronominalNEndings,
  'ben': _regularEndings,
  'sen': _regularEndings,
  'biz': _regularEndings,
  'siz': _regularEndings,
};

/// The dictionary spellings of the pronouns, with the key of [_endings].
/// Words that only read alike are not pronouns: `Bû'`, `Bîz`, `beñ`, `-siz`.
const Map<String, String> _pronouns = {
  'o': 'o',
  'bu': 'bu',
  'bû': 'bu',
  'şu': 'şu',
  'ben': 'ben',
  'sen': 'sen',
  'biz': 'biz',
  'siz': 'siz',
};

/// The analysis of [key], a word in `latinAccentKey` space, as a case form
/// of a pronoun (`onu` is `o` + `nu`, `sizi` is `siz` + `i`), or null when
/// it is not one. The root is not checked against the dictionary.
StripCandidate? latinPronounForm(String key) {
  for (final MapEntry(key: pronoun, value: endings) in _endings.entries) {
    if (!key.startsWith(pronoun)) continue;
    final ending = key.substring(pronoun.length);
    final rule = endings[ending];
    if (rule == null) continue;
    return StripCandidate(root: pronoun, suffixes: [ending], rules: [rule]);
  }
  return null;
}

/// Whether the root spelled [rootLatin] with the suffixes of [candidate] is
/// a case form of a pronoun, in either script: `اونی` read with `o`, but
/// not with `ev`.
bool isPronounForm(String? rootLatin, StripCandidate? candidate) {
  final endings = _endings[_pronouns[rootLatin]];
  if (endings == null || candidate == null) return false;
  if (candidate.rules.length != 1 || candidate.suffixes.length != 1) {
    return false;
  }
  if (!endings.containsValue(candidate.rules.single)) return false;
  final suffix = candidate.suffixes.single;
  return endings != _pronominalNEndings ||
      suffix.startsWith('n') ||
      suffix.startsWith('ن');
}

/// Whether [latin] is the dictionary spelling of a pronoun that takes a
/// pronominal n: `o`, `bû`, `şu`.
bool isPronominalNPronoun(String latin) =>
    _endings[_pronouns[latin]] == _pronominalNEndings;

/// Pronoun forms the dictionary lists as words of their own that read like
/// other entries, from their `latinAccentKey` to their dictionary spelling.
/// They come first (user rule): `sana` is `saña` `سكا`, then `san'a`.
const Map<String, String> listedPronounForms = {
  'seni': 'seni',
  'sana': 'saña',
  'bana': 'baña',
};

final RegExp _circumflex = RegExp('[âêîôûÂÊÎÔÛ]');

/// Whether the entry spelled [latin] is the pronoun form of
/// [listedPronounForms] that [query] means. An Arabic-script query means
/// any of them (`سنی` is `seni` before `Sünnî`); a Latin one only when it is
/// written plainly, so `Sanâ` and `san'a` keep their own entries.
bool isListedPronoun(String? latin, String query) {
  if (latin == null || !listedPronounForms.containsValue(latin)) return false;
  if (containsArabicScript(query)) return true;
  return !latinApostrophe.hasMatch(query) &&
      !_circumflex.hasMatch(query) &&
      listedPronounForms[latinAccentKey(query)] == latin;
}
