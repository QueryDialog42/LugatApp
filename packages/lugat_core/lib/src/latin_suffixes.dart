import 'suffix_types.dart';

/// A Latin suffix template.
///
/// Templates use archiphonemes A (a/e), I (ı/i/u/ü), D (d/t), C (c/ç).
/// A parenthesized consonant is a buffer present only after a vowel;
/// a parenthesized vowel is a connective present only after a consonant.
class LatinSuffix {
  /// Rule id reported in candidates.
  final String rule;

  /// Slot this suffix occupies.
  final SuffixSlot slot;

  /// Template string.
  final String template;

  /// Pronominal-n case variant that must follow a third-person possessive.
  final bool needsPoss3;

  /// Third-person possessive, or -ki, which licenses pronominal n.
  final bool poss3;

  /// Surface only occurs before a vowel-initial suffix.
  final bool vowelFollows;

  /// Past or conditional, which take the short personal endings.
  final bool shortBase;

  /// Personal ending type.
  final PersonKind person;

  /// Narrowed negation that only occurs before the progressive.
  final bool beforeProg;

  /// Tense that already contains negation.
  final bool negIncluded;

  /// Persian or Arabic morphology, ranked after Turkish analyses.
  final bool foreign;

  /// Strings appended to the stem to restore the singular root.
  final List<String> restore;

  /// Only stripped at a hyphen in the input.
  final bool hyphenOnly;

  /// Temporal -kü that attaches directly to the root.
  final bool direct;

  /// Potential -(y)A that only occurs before a negation.
  final bool needsOuterNeg;

  /// Creates a suffix template.
  const LatinSuffix(
    this.rule,
    this.slot,
    this.template, {
    this.needsPoss3 = false,
    this.poss3 = false,
    this.vowelFollows = false,
    this.shortBase = false,
    this.person = PersonKind.none,
    this.beforeProg = false,
    this.negIncluded = false,
    this.foreign = false,
    this.restore = const [],
    this.hyphenOnly = false,
    this.direct = false,
    this.needsOuterNeg = false,
  });
}

/// Suffix table.
const List<LatinSuffix> latinSuffixes = [
  LatinSuffix('conj-ki', SuffixSlot.conj, 'ki'),
  LatinSuffix('pers1sg', SuffixSlot.person, '(y)Im', person: PersonKind.long),
  LatinSuffix('pers2sg', SuffixSlot.person, 'sIn', person: PersonKind.long),
  LatinSuffix('pers1pl', SuffixSlot.person, '(y)Iz', person: PersonKind.long),
  LatinSuffix('pers2pl', SuffixSlot.person, 'sInIz', person: PersonKind.long),
  LatinSuffix('pers1sg', SuffixSlot.person, 'm', person: PersonKind.short),
  LatinSuffix('pers2sg', SuffixSlot.person, 'n', person: PersonKind.short),
  LatinSuffix('pers1pl', SuffixSlot.person, 'k', person: PersonKind.short),
  LatinSuffix('pers2pl', SuffixSlot.person, 'nIz', person: PersonKind.short),
  LatinSuffix('pers3pl', SuffixSlot.person, 'lAr', person: PersonKind.verbBase),
  LatinSuffix('pers3pl', SuffixSlot.innerPerson, 'lAr',
      person: PersonKind.verbBase),
  LatinSuffix('cop3', SuffixSlot.copTense, 'DIr'),
  LatinSuffix('cop-past', SuffixSlot.copTense, '(y)DI', shortBase: true),
  LatinSuffix('cop-evid', SuffixSlot.copTense, '(y)mIş'),
  LatinSuffix('cop-cond', SuffixSlot.copTense, '(y)sA', shortBase: true),
  LatinSuffix('cop-ken', SuffixSlot.copTense, '(y)ken'),
  LatinSuffix('cop-past', SuffixSlot.copTense, 'idi', shortBase: true),
  LatinSuffix('cop-evid', SuffixSlot.copTense, 'imiş'),
  LatinSuffix('cop-cond', SuffixSlot.copTense, 'ise', shortBase: true),
  LatinSuffix('cop-ken', SuffixSlot.copTense, 'iken'),
  LatinSuffix('abl', SuffixSlot.caseMarker, 'DAn'),
  LatinSuffix('abl', SuffixSlot.caseMarker, 'nDAn', needsPoss3: true),
  LatinSuffix('loc', SuffixSlot.caseMarker, 'DA'),
  LatinSuffix('loc', SuffixSlot.caseMarker, 'nDA', needsPoss3: true),
  LatinSuffix('dat', SuffixSlot.caseMarker, '(y)A'),
  LatinSuffix('dat', SuffixSlot.caseMarker, 'nA', needsPoss3: true),
  LatinSuffix('acc', SuffixSlot.caseMarker, '(y)I'),
  LatinSuffix('acc', SuffixSlot.caseMarker, 'nI', needsPoss3: true),
  LatinSuffix('gen', SuffixSlot.caseMarker, '(n)In'),
  LatinSuffix('ins', SuffixSlot.caseMarker, '(y)lA'),
  LatinSuffix('ins', SuffixSlot.caseMarker, 'ile'),
  LatinSuffix('eq', SuffixSlot.caseMarker, 'CA'),
  LatinSuffix('eq', SuffixSlot.caseMarker, 'nCA', needsPoss3: true),
  LatinSuffix('izafet', SuffixSlot.caseMarker, 'i',
      foreign: true, hyphenOnly: true),
  LatinSuffix('izafet', SuffixSlot.caseMarker, 'ı',
      foreign: true, hyphenOnly: true),
  LatinSuffix('izafet', SuffixSlot.caseMarker, '(y)I',
      foreign: true, hyphenOnly: true),
  LatinSuffix('poss1sg', SuffixSlot.possessive, '(I)m'),
  LatinSuffix('poss2sg', SuffixSlot.possessive, '(I)n'),
  LatinSuffix('poss3sg', SuffixSlot.possessive, '(s)I', poss3: true),
  LatinSuffix('poss1pl', SuffixSlot.possessive, '(I)mIz'),
  LatinSuffix('poss2pl', SuffixSlot.possessive, '(I)nIz'),
  LatinSuffix('poss3pl', SuffixSlot.possessive, 'lArI', poss3: true),
  LatinSuffix('plural', SuffixSlot.plural, 'lAr'),
  LatinSuffix('persian-plural-an', SuffixSlot.plural, '(y)an', foreign: true),
  LatinSuffix('persian-plural-gan', SuffixSlot.plural, 'gan', foreign: true),
  LatinSuffix('arabic-plural-at', SuffixSlot.plural, 'at',
      foreign: true, restore: ['e', 'et']),
  LatinSuffix('arabic-plural-un', SuffixSlot.plural, 'un', foreign: true),
  LatinSuffix('arabic-plural-in', SuffixSlot.plural, 'in', foreign: true),
  LatinSuffix('rel-ki', SuffixSlot.ki, 'ki', poss3: true),
  LatinSuffix('rel-ki', SuffixSlot.ki, 'kü', poss3: true, direct: true),
  LatinSuffix('der-li', SuffixSlot.derivational, 'lI'),
  LatinSuffix('der-siz', SuffixSlot.derivational, 'sIz'),
  LatinSuffix('der-lik', SuffixSlot.derivational, 'lIk'),
  LatinSuffix('der-lik', SuffixSlot.derivational, 'lIğ', vowelFollows: true),
  LatinSuffix('der-lik', SuffixSlot.derivational, 'lIg', vowelFollows: true),
  LatinSuffix('der-ci', SuffixSlot.derivational, 'CI'),
  LatinSuffix('der-lAs', SuffixSlot.derivational, 'lAş'),
  LatinSuffix('nisbe-iyye', SuffixSlot.derivational, 'iyye', foreign: true),
  LatinSuffix('nisbe-iyye', SuffixSlot.derivational, 'iye', foreign: true),
  LatinSuffix('nisbe-iyet', SuffixSlot.derivational, 'iyyet', foreign: true),
  LatinSuffix('nisbe-iyet', SuffixSlot.derivational, 'iyet', foreign: true),
  LatinSuffix('persian-ane', SuffixSlot.derivational, '(y)ane', foreign: true),
  LatinSuffix('persian-dar', SuffixSlot.derivational, 'dar', foreign: true),
  LatinSuffix('persian-hane', SuffixSlot.derivational, 'hane', foreign: true),
  LatinSuffix('persian-gah', SuffixSlot.derivational, 'gah', foreign: true),
  LatinSuffix('persian-istan', SuffixSlot.derivational, 'istan', foreign: true),
  LatinSuffix('persian-kar', SuffixSlot.derivational, 'kar', foreign: true),
  LatinSuffix('persian-nak', SuffixSlot.derivational, 'nak', foreign: true),
  LatinSuffix('persian-zade', SuffixSlot.derivational, 'zade', foreign: true),
  LatinSuffix('persian-zar', SuffixSlot.derivational, 'zar', foreign: true),
  LatinSuffix('persian-var', SuffixSlot.derivational, 'var', foreign: true),
  LatinSuffix('persian-baz', SuffixSlot.derivational, 'baz', foreign: true),
  LatinSuffix('persian-kes', SuffixSlot.derivational, 'keş', foreign: true),
  LatinSuffix('persian-perest', SuffixSlot.derivational, 'perest',
      foreign: true),
  LatinSuffix('persian-sinas', SuffixSlot.derivational, 'şinas', foreign: true),
  LatinSuffix('part-an', SuffixSlot.nominalizer, '(y)An'),
  LatinSuffix('part-dik', SuffixSlot.nominalizer, 'DIk'),
  LatinSuffix('part-dik', SuffixSlot.nominalizer, 'DIğ', vowelFollows: true),
  LatinSuffix('part-dik', SuffixSlot.nominalizer, 'DIg', vowelFollows: true),
  LatinSuffix('part-acak', SuffixSlot.nominalizer, '(y)AcAk'),
  LatinSuffix('part-acak', SuffixSlot.nominalizer, '(y)AcAğ',
      vowelFollows: true),
  LatinSuffix('part-acak', SuffixSlot.nominalizer, '(y)AcAg',
      vowelFollows: true),
  LatinSuffix('part-mis', SuffixSlot.nominalizer, 'mIş'),
  LatinSuffix('vn-ma', SuffixSlot.nominalizer, 'mA'),
  LatinSuffix('vn-is', SuffixSlot.nominalizer, '(y)Iş'),
  LatinSuffix('inf', SuffixSlot.nominalizer, 'mAk'),
  LatinSuffix('inf', SuffixSlot.nominalizer, 'mAğ'),
  LatinSuffix('inf', SuffixSlot.nominalizer, 'mAg', vowelFollows: true),
  LatinSuffix('conv-ip', SuffixSlot.nominalizer, '(y)Ip'),
  LatinSuffix('conv-ince', SuffixSlot.nominalizer, '(y)IncA'),
  LatinSuffix('conv-arak', SuffixSlot.nominalizer, '(y)ArAk'),
  LatinSuffix('conv-icek', SuffixSlot.nominalizer, '(y)IcAk'),
  LatinSuffix('der-ici', SuffixSlot.nominalizer, '(y)IcI'),
  LatinSuffix('prog', SuffixSlot.tense, '(I)yor'),
  LatinSuffix('past', SuffixSlot.tense, 'DI', shortBase: true),
  LatinSuffix('evid', SuffixSlot.tense, 'mIş'),
  LatinSuffix('fut', SuffixSlot.tense, '(y)AcAk'),
  LatinSuffix('fut', SuffixSlot.tense, '(y)AcAğ', vowelFollows: true),
  LatinSuffix('fut', SuffixSlot.tense, '(y)AcAg', vowelFollows: true),
  LatinSuffix('aor', SuffixSlot.tense, '(A)r'),
  LatinSuffix('aor', SuffixSlot.tense, '(I)r'),
  LatinSuffix('neg-aor', SuffixSlot.tense, 'mAz', negIncluded: true),
  LatinSuffix('cond', SuffixSlot.tense, 'sA', shortBase: true),
  LatinSuffix('necess', SuffixSlot.tense, 'mAlI'),
  LatinSuffix('opt', SuffixSlot.tense, '(y)A'),
  LatinSuffix('opt1sg', SuffixSlot.tense, '(y)AyIm'),
  LatinSuffix('opt1sg', SuffixSlot.tense, '(y)AyIn'),
  LatinSuffix('opt1pl', SuffixSlot.tense, '(y)AlIm'),
  LatinSuffix('imp2pl', SuffixSlot.tense, '(y)In'),
  LatinSuffix('imp2pl', SuffixSlot.tense, '(y)InIz'),
  LatinSuffix('imp3sg', SuffixSlot.tense, 'sIn'),
  LatinSuffix('imp3pl', SuffixSlot.tense, 'sInlAr'),
  LatinSuffix('neg', SuffixSlot.negation, 'mA'),
  LatinSuffix('neg', SuffixSlot.negation, 'mI', beforeProg: true),
  LatinSuffix('voice-pass', SuffixSlot.voice, 'Il'),
  LatinSuffix('voice-pass', SuffixSlot.voice, 'In'),
  LatinSuffix('voice-caus', SuffixSlot.voice, 'DIr'),
  LatinSuffix('voice-caus', SuffixSlot.voice, 'Ir'),
  LatinSuffix('voice-caus', SuffixSlot.voice, 'Ar'),
  LatinSuffix('voice-recip', SuffixSlot.voice, 'Iş'),
  LatinSuffix('abil', SuffixSlot.voice, '(y)Abil'),
  LatinSuffix('iver', SuffixSlot.voice, '(y)Iver'),
  LatinSuffix('pot', SuffixSlot.voice, '(y)A', needsOuterNeg: true),
];

/// Rule ids of Persian and Arabic morphology.
final Set<String> latinForeignRules = {
  for (final s in latinSuffixes)
    if (s.foreign) s.rule,
};
