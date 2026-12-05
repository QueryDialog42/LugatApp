import 'arabic_normalizer.dart';
import 'suffix_types.dart';

/// An Arabic-script suffix with its written surface variants.
///
/// Ottoman orthography does not mark vowel harmony or voicing, so each
/// suffix is a list of literal spellings (plene and defective) observed in
/// the UD Ottoman Turkish BOUN treebank, normalized with [arabicRootKey].
class ArabicSuffix {
  /// Rule id reported in candidates.
  final String rule;

  /// Slot this suffix occupies.
  final SuffixSlot slot;

  /// Written surface variants.
  final List<String> surfaces;

  /// Pronominal-n case variant that must follow a third-person possessive.
  final bool needsPoss3;

  /// Third-person possessive, or -ki, which licenses pronominal n.
  final bool poss3;

  /// Shortened spelling that only occurs before another suffix.
  final bool needsOuter;

  /// Past or conditional, which take the short personal endings.
  final bool shortBase;

  /// Personal ending type.
  final PersonKind person;

  /// Negation spelling that only occurs before the progressive.
  final bool beforeProg;

  /// Tense that already contains negation.
  final bool negIncluded;

  /// Persian or Arabic morphology, ranked after Turkish analyses.
  final bool foreign;

  /// Letters appended to the stem to restore the singular root.
  final List<String> restore;

  /// Potential -(y)A that only occurs before a negation.
  final bool needsOuterNeg;

  /// Creates a suffix entry.
  const ArabicSuffix(
    this.rule,
    this.slot,
    this.surfaces, {
    this.needsPoss3 = false,
    this.poss3 = false,
    this.needsOuter = false,
    this.shortBase = false,
    this.person = PersonKind.none,
    this.beforeProg = false,
    this.negIncluded = false,
    this.foreign = false,
    this.restore = const [],
    this.needsOuterNeg = false,
  });
}

const List<String> _future = ['هجق', 'هجک', 'یهجق', 'یهجک', 'اجق', 'اجک'];
const List<String> _futureBeforeVowel = ['هجغ', 'یهجغ', 'اجغ', 'هجک', 'یهجک'];

/// Suffix table.
const List<ArabicSuffix> arabicSuffixes = [
  ArabicSuffix('conj-ki', SuffixSlot.conj, ['که']),
  ArabicSuffix('pers1sg', SuffixSlot.person, ['م', 'یم'],
      person: PersonKind.long),
  ArabicSuffix('pers2sg', SuffixSlot.person, ['سک', 'سین'],
      person: PersonKind.long),
  ArabicSuffix('pers1pl', SuffixSlot.person, ['ز', 'یز'],
      person: PersonKind.long),
  ArabicSuffix('pers2pl', SuffixSlot.person, ['سکز', 'سیکز'],
      person: PersonKind.long),
  ArabicSuffix('pers1sg', SuffixSlot.person, ['م'], person: PersonKind.short),
  ArabicSuffix('pers2sg', SuffixSlot.person, ['ک'], person: PersonKind.short),
  ArabicSuffix('pers1pl', SuffixSlot.person, ['ک', 'ق'],
      person: PersonKind.short),
  ArabicSuffix('pers2pl', SuffixSlot.person, ['کز'], person: PersonKind.short),
  ArabicSuffix('pers3pl', SuffixSlot.innerPerson, ['لر'],
      person: PersonKind.verbBase),
  ArabicSuffix('pers3pl', SuffixSlot.person, ['لر'],
      person: PersonKind.verbBase),
  ArabicSuffix('cop3', SuffixSlot.copTense, ['در', 'دیر', 'دور', 'تر']),
  ArabicSuffix('cop-past', SuffixSlot.copTense, ['دی', 'ایدی', 'یدی'],
      shortBase: true),
  ArabicSuffix('cop-past', SuffixSlot.copTense, ['د', 'اید', 'ید'],
      shortBase: true, needsOuter: true),
  ArabicSuffix('cop-evid', SuffixSlot.copTense, ['مش', 'ایمش', 'یمش']),
  ArabicSuffix('cop-cond', SuffixSlot.copTense, ['سه', 'ایسه', 'یسه'],
      shortBase: true),
  ArabicSuffix('cop-ken', SuffixSlot.copTense, ['کن', 'ایکن', 'یکن']),
  ArabicSuffix('abl', SuffixSlot.caseMarker, ['دن', 'تن']),
  ArabicSuffix('abl-n', SuffixSlot.caseMarker, ['ندن']),
  ArabicSuffix('loc', SuffixSlot.caseMarker, ['ده', 'ته']),
  ArabicSuffix('loc-n', SuffixSlot.caseMarker, ['نده']),
  ArabicSuffix('dat', SuffixSlot.caseMarker, ['ه', 'یه', 'ا', 'یا']),
  ArabicSuffix('dat-n', SuffixSlot.caseMarker, ['نه']),
  ArabicSuffix('acc', SuffixSlot.caseMarker, ['ی', 'یی']),
  ArabicSuffix('acc-n', SuffixSlot.caseMarker, ['نی']),
  ArabicSuffix('gen', SuffixSlot.caseMarker, ['ک', 'نک', 'ینک']),
  ArabicSuffix('ins', SuffixSlot.caseMarker, ['له', 'یله', 'ایله']),
  ArabicSuffix('eq', SuffixSlot.caseMarker, ['جه', 'چه']),
  ArabicSuffix('eq-n', SuffixSlot.caseMarker, ['نجه']),
  ArabicSuffix('poss1sg', SuffixSlot.possessive, ['م', 'یم']),
  ArabicSuffix('poss2sg', SuffixSlot.possessive, ['ک', 'یک']),
  ArabicSuffix('poss3sg', SuffixSlot.possessive, ['ی', 'سی'], poss3: true),
  ArabicSuffix('poss3sg', SuffixSlot.possessive, ['س'],
      poss3: true, needsOuter: true),
  ArabicSuffix('poss1pl', SuffixSlot.possessive, ['مز', 'یمز']),
  ArabicSuffix('poss2pl', SuffixSlot.possessive, ['کز', 'یکز']),
  ArabicSuffix('poss3pl', SuffixSlot.possessive, ['لری'], poss3: true),
  ArabicSuffix('plural', SuffixSlot.plural, ['لر']),
  ArabicSuffix('persian-plural-an', SuffixSlot.plural, ['ان', 'یان'],
      foreign: true),
  ArabicSuffix('persian-plural-gan', SuffixSlot.plural, ['کان'], foreign: true),
  ArabicSuffix('arabic-plural-at', SuffixSlot.plural, ['ات'],
      foreign: true, restore: ['ه', 'ت']),
  ArabicSuffix('arabic-plural-un', SuffixSlot.plural, ['ون'], foreign: true),
  ArabicSuffix('arabic-plural-in', SuffixSlot.plural, ['ین'], foreign: true),
  ArabicSuffix('rel-ki', SuffixSlot.ki, ['کی'], poss3: true),
  ArabicSuffix('der-li', SuffixSlot.derivational, ['لی', 'لو']),
  ArabicSuffix('der-siz', SuffixSlot.derivational, ['سز', 'سیز']),
  ArabicSuffix('der-lik', SuffixSlot.derivational, ['لک', 'لق', 'لیک', 'لیق']),
  ArabicSuffix('der-lik', SuffixSlot.derivational, ['لغ', 'لیغ'],
      needsOuter: true),
  ArabicSuffix('der-ci', SuffixSlot.derivational, ['جی', 'چی']),
  ArabicSuffix('nisbe-iyye', SuffixSlot.derivational, ['یه'], foreign: true),
  ArabicSuffix('nisbe-iyet', SuffixSlot.derivational, ['یت'], foreign: true),
  ArabicSuffix('persian-ane', SuffixSlot.derivational, ['انه', 'یانه'],
      foreign: true),
  ArabicSuffix('persian-dar', SuffixSlot.derivational, ['دار'], foreign: true),
  ArabicSuffix('persian-hane', SuffixSlot.derivational, ['خانه'],
      foreign: true),
  ArabicSuffix('persian-gah', SuffixSlot.derivational, ['کاه'], foreign: true),
  ArabicSuffix('persian-istan', SuffixSlot.derivational, ['ستان'],
      foreign: true),
  ArabicSuffix('persian-kar', SuffixSlot.derivational, ['کار'], foreign: true),
  ArabicSuffix('persian-nak', SuffixSlot.derivational, ['ناک'], foreign: true),
  ArabicSuffix('persian-zade', SuffixSlot.derivational, ['زاده'],
      foreign: true),
  ArabicSuffix('persian-zar', SuffixSlot.derivational, ['زار'], foreign: true),
  ArabicSuffix('persian-var', SuffixSlot.derivational, ['وار'], foreign: true),
  ArabicSuffix('persian-baz', SuffixSlot.derivational, ['باز'], foreign: true),
  ArabicSuffix('persian-kes', SuffixSlot.derivational, ['کش'], foreign: true),
  ArabicSuffix('persian-perest', SuffixSlot.derivational, ['پرست'],
      foreign: true),
  ArabicSuffix('persian-sinas', SuffixSlot.derivational, ['شناس'],
      foreign: true),
  ArabicSuffix('part-an', SuffixSlot.nominalizer, ['ان', 'یان', 'ین', 'ن']),
  ArabicSuffix('part-dik', SuffixSlot.nominalizer,
      ['دک', 'دق', 'دیک', 'دیق', 'تک', 'تق']),
  ArabicSuffix('part-dik', SuffixSlot.nominalizer, ['دیغ', 'دغ', 'تیغ'],
      needsOuter: true),
  ArabicSuffix('part-acak', SuffixSlot.nominalizer, _future),
  ArabicSuffix('part-acak', SuffixSlot.nominalizer, _futureBeforeVowel,
      needsOuter: true),
  ArabicSuffix('part-mis', SuffixSlot.nominalizer, ['مش']),
  ArabicSuffix('vn-ma', SuffixSlot.nominalizer, ['مه', 'ما']),
  ArabicSuffix('vn-ma', SuffixSlot.nominalizer, ['م'], needsOuter: true),
  ArabicSuffix('vn-is', SuffixSlot.nominalizer, ['یش', 'یوش']),
  ArabicSuffix('inf', SuffixSlot.nominalizer, ['مک', 'مق']),
  ArabicSuffix('inf', SuffixSlot.nominalizer, ['مغ'], needsOuter: true),
  ArabicSuffix('conv-ip', SuffixSlot.nominalizer, ['وب', 'یب', 'یوب']),
  ArabicSuffix('conv-ince', SuffixSlot.nominalizer, ['نجه', 'ینجه', 'یجه']),
  ArabicSuffix('conv-arak', SuffixSlot.nominalizer,
      ['هرق', 'هرک', 'یهرق', 'یهرک', 'ارق', 'ارک']),
  ArabicSuffix('conv-dikce', SuffixSlot.nominalizer, ['دکجه', 'دقجه']),
  ArabicSuffix('der-ici', SuffixSlot.nominalizer, ['یجی']),
  ArabicSuffix('der-lAs', SuffixSlot.derivational, ['لش']),
  ArabicSuffix('prog', SuffixSlot.tense, ['یور', 'ویور', 'ییور']),
  ArabicSuffix('past', SuffixSlot.tense, ['دی', 'تی'], shortBase: true),
  ArabicSuffix('past', SuffixSlot.tense, ['د', 'ت'],
      shortBase: true, needsOuter: true),
  ArabicSuffix('evid', SuffixSlot.tense, ['مش']),
  ArabicSuffix('fut', SuffixSlot.tense, _future),
  ArabicSuffix('fut', SuffixSlot.tense, _futureBeforeVowel, needsOuter: true),
  ArabicSuffix('aor', SuffixSlot.tense, ['ور', 'ار', 'یر', 'ر']),
  ArabicSuffix('neg-aor', SuffixSlot.tense, ['مز', 'ماز'], negIncluded: true),
  ArabicSuffix('cond', SuffixSlot.tense, ['سه'], shortBase: true),
  ArabicSuffix('necess', SuffixSlot.tense, ['ملی', 'مهلی']),
  ArabicSuffix('imp3sg', SuffixSlot.tense, ['سین', 'سون']),
  ArabicSuffix('imp2pl', SuffixSlot.tense, ['یک', 'یکز']),
  ArabicSuffix('opt1pl', SuffixSlot.tense, ['لم', 'هلم', 'یهلم']),
  ArabicSuffix('neg', SuffixSlot.negation, ['مه', 'ما', 'می']),
  ArabicSuffix('neg', SuffixSlot.negation, ['می'], beforeProg: true),
  ArabicSuffix('neg', SuffixSlot.negation, ['م'], needsOuter: true),
  ArabicSuffix('voice-pass', SuffixSlot.voice, ['یل', 'ول', 'ین', 'ون']),
  ArabicSuffix('voice-caus', SuffixSlot.voice, ['در', 'دیر', 'دور', 'تیر']),
  ArabicSuffix('voice-recip', SuffixSlot.voice, ['یش', 'وش']),
  ArabicSuffix('abil', SuffixSlot.voice, ['هبیل', 'یهبیل', 'ابیل']),
  ArabicSuffix('pot', SuffixSlot.voice, ['ه', 'یه', 'ا'], needsOuterNeg: true),
  ArabicSuffix('iver', SuffixSlot.voice, ['یویر', 'ییویر']),
];

/// Rule ids of Persian and Arabic morphology.
final Set<String> arabicForeignRules = {
  for (final s in arabicSuffixes)
    if (s.foreign) s.rule,
};
