/// Suffix slots, outermost first.
enum LatinSlot {
  conj,
  person,
  copTense,
  caseMarker,
  possessive,
  plural,
  ki,
  derivational,
  nominalizer,
  tense,
  negation,
  voice,
}

/// Personal ending type.
enum LatinPerson {
  /// Not a personal ending.
  none,

  /// Short set (-m, -n, -k, -nIz) that must follow past or conditional.
  short,

  /// Long set (-(y)Im, -sIn, -(y)Iz, -sInIz) that must not follow them.
  long,

  /// Third-person plural -lAr that must follow a tense or copula.
  verbBase,
}

/// A Latin suffix template.
///
/// Templates use archiphonemes A (a/e), I (ı/i/u/ü), D (d/t), C (c/ç).
/// A parenthesized consonant is a buffer present only after a vowel;
/// a parenthesized vowel is a connective present only after a consonant.
class LatinSuffix {
  /// Rule id reported in candidates.
  final String rule;

  /// Slot this suffix occupies.
  final LatinSlot slot;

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
  final LatinPerson person;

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

  /// Creates a suffix template.
  const LatinSuffix(
    this.rule,
    this.slot,
    this.template, {
    this.needsPoss3 = false,
    this.poss3 = false,
    this.vowelFollows = false,
    this.shortBase = false,
    this.person = LatinPerson.none,
    this.beforeProg = false,
    this.negIncluded = false,
    this.foreign = false,
    this.restore = const [],
    this.hyphenOnly = false,
    this.direct = false,
  });
}

/// Suffix table.
const List<LatinSuffix> latinSuffixes = [
  LatinSuffix('conj-ki', LatinSlot.conj, 'ki'),
  LatinSuffix('pers1sg', LatinSlot.person, '(y)Im', person: LatinPerson.long),
  LatinSuffix('pers2sg', LatinSlot.person, 'sIn', person: LatinPerson.long),
  LatinSuffix('pers1pl', LatinSlot.person, '(y)Iz', person: LatinPerson.long),
  LatinSuffix('pers2pl', LatinSlot.person, 'sInIz', person: LatinPerson.long),
  LatinSuffix('pers1sg', LatinSlot.person, 'm', person: LatinPerson.short),
  LatinSuffix('pers2sg', LatinSlot.person, 'n', person: LatinPerson.short),
  LatinSuffix('pers1pl', LatinSlot.person, 'k', person: LatinPerson.short),
  LatinSuffix('pers2pl', LatinSlot.person, 'nIz', person: LatinPerson.short),
  LatinSuffix('pers3pl', LatinSlot.person, 'lAr', person: LatinPerson.verbBase),
  LatinSuffix('cop3', LatinSlot.copTense, 'DIr'),
  LatinSuffix('cop-past', LatinSlot.copTense, '(y)DI', shortBase: true),
  LatinSuffix('cop-evid', LatinSlot.copTense, '(y)mIş'),
  LatinSuffix('cop-cond', LatinSlot.copTense, '(y)sA', shortBase: true),
  LatinSuffix('cop-ken', LatinSlot.copTense, '(y)ken'),
  LatinSuffix('cop-past', LatinSlot.copTense, 'idi', shortBase: true),
  LatinSuffix('cop-evid', LatinSlot.copTense, 'imiş'),
  LatinSuffix('cop-cond', LatinSlot.copTense, 'ise', shortBase: true),
  LatinSuffix('cop-ken', LatinSlot.copTense, 'iken'),
  LatinSuffix('abl', LatinSlot.caseMarker, 'DAn'),
  LatinSuffix('abl', LatinSlot.caseMarker, 'nDAn', needsPoss3: true),
  LatinSuffix('loc', LatinSlot.caseMarker, 'DA'),
  LatinSuffix('loc', LatinSlot.caseMarker, 'nDA', needsPoss3: true),
  LatinSuffix('dat', LatinSlot.caseMarker, '(y)A'),
  LatinSuffix('dat', LatinSlot.caseMarker, 'nA', needsPoss3: true),
  LatinSuffix('acc', LatinSlot.caseMarker, '(y)I'),
  LatinSuffix('acc', LatinSlot.caseMarker, 'nI', needsPoss3: true),
  LatinSuffix('gen', LatinSlot.caseMarker, '(n)In'),
  LatinSuffix('ins', LatinSlot.caseMarker, '(y)lA'),
  LatinSuffix('ins', LatinSlot.caseMarker, 'ile'),
  LatinSuffix('eq', LatinSlot.caseMarker, 'CA'),
  LatinSuffix('eq', LatinSlot.caseMarker, 'nCA', needsPoss3: true),
  LatinSuffix('izafet', LatinSlot.caseMarker, '(y)I',
      foreign: true, hyphenOnly: true),
  LatinSuffix('poss1sg', LatinSlot.possessive, '(I)m'),
  LatinSuffix('poss2sg', LatinSlot.possessive, '(I)n'),
  LatinSuffix('poss3sg', LatinSlot.possessive, '(s)I', poss3: true),
  LatinSuffix('poss1pl', LatinSlot.possessive, '(I)mIz'),
  LatinSuffix('poss2pl', LatinSlot.possessive, '(I)nIz'),
  LatinSuffix('poss3pl', LatinSlot.possessive, 'lArI', poss3: true),
  LatinSuffix('plural', LatinSlot.plural, 'lAr'),
  LatinSuffix('persian-plural-an', LatinSlot.plural, '(y)an', foreign: true),
  LatinSuffix('persian-plural-gan', LatinSlot.plural, 'gan', foreign: true),
  LatinSuffix('arabic-plural-at', LatinSlot.plural, 'at',
      foreign: true, restore: ['e', 'et']),
  LatinSuffix('arabic-plural-un', LatinSlot.plural, 'un', foreign: true),
  LatinSuffix('arabic-plural-in', LatinSlot.plural, 'in', foreign: true),
  LatinSuffix('rel-ki', LatinSlot.ki, 'ki', poss3: true),
  LatinSuffix('rel-ki', LatinSlot.ki, 'kü', poss3: true, direct: true),
  LatinSuffix('der-li', LatinSlot.derivational, 'lI'),
  LatinSuffix('der-siz', LatinSlot.derivational, 'sIz'),
  LatinSuffix('der-lik', LatinSlot.derivational, 'lIk'),
  LatinSuffix('der-lik', LatinSlot.derivational, 'lIğ', vowelFollows: true),
  LatinSuffix('der-ci', LatinSlot.derivational, 'CI'),
  LatinSuffix('nisbe-iyye', LatinSlot.derivational, 'iyye', foreign: true),
  LatinSuffix('nisbe-iyye', LatinSlot.derivational, 'iye', foreign: true),
  LatinSuffix('nisbe-iyet', LatinSlot.derivational, 'iyyet', foreign: true),
  LatinSuffix('nisbe-iyet', LatinSlot.derivational, 'iyet', foreign: true),
  LatinSuffix('persian-ane', LatinSlot.derivational, '(y)ane', foreign: true),
  LatinSuffix('persian-dar', LatinSlot.derivational, 'dar', foreign: true),
  LatinSuffix('persian-hane', LatinSlot.derivational, 'hane', foreign: true),
  LatinSuffix('persian-gah', LatinSlot.derivational, 'gah', foreign: true),
  LatinSuffix('persian-istan', LatinSlot.derivational, 'istan', foreign: true),
  LatinSuffix('persian-kar', LatinSlot.derivational, 'kar', foreign: true),
  LatinSuffix('persian-nak', LatinSlot.derivational, 'nak', foreign: true),
  LatinSuffix('persian-zade', LatinSlot.derivational, 'zade', foreign: true),
  LatinSuffix('persian-zar', LatinSlot.derivational, 'zar', foreign: true),
  LatinSuffix('persian-var', LatinSlot.derivational, 'var', foreign: true),
  LatinSuffix('persian-baz', LatinSlot.derivational, 'baz', foreign: true),
  LatinSuffix('persian-kes', LatinSlot.derivational, 'keş', foreign: true),
  LatinSuffix('persian-perest', LatinSlot.derivational, 'perest',
      foreign: true),
  LatinSuffix('persian-sinas', LatinSlot.derivational, 'şinas', foreign: true),
  LatinSuffix('part-an', LatinSlot.nominalizer, '(y)An'),
  LatinSuffix('part-dik', LatinSlot.nominalizer, 'DIk'),
  LatinSuffix('part-dik', LatinSlot.nominalizer, 'DIğ', vowelFollows: true),
  LatinSuffix('part-acak', LatinSlot.nominalizer, '(y)AcAk'),
  LatinSuffix('part-acak', LatinSlot.nominalizer, '(y)AcAğ',
      vowelFollows: true),
  LatinSuffix('part-mis', LatinSlot.nominalizer, 'mIş'),
  LatinSuffix('vn-ma', LatinSlot.nominalizer, 'mA'),
  LatinSuffix('vn-is', LatinSlot.nominalizer, '(y)Iş'),
  LatinSuffix('inf', LatinSlot.nominalizer, 'mAk'),
  LatinSuffix('inf', LatinSlot.nominalizer, 'mAğ', vowelFollows: true),
  LatinSuffix('conv-ip', LatinSlot.nominalizer, '(y)Ip'),
  LatinSuffix('conv-ince', LatinSlot.nominalizer, '(y)IncA'),
  LatinSuffix('conv-arak', LatinSlot.nominalizer, '(y)ArAk'),
  LatinSuffix('der-ici', LatinSlot.nominalizer, '(y)IcI'),
  LatinSuffix('prog', LatinSlot.tense, '(I)yor'),
  LatinSuffix('past', LatinSlot.tense, 'DI', shortBase: true),
  LatinSuffix('evid', LatinSlot.tense, 'mIş'),
  LatinSuffix('fut', LatinSlot.tense, '(y)AcAk'),
  LatinSuffix('fut', LatinSlot.tense, '(y)AcAğ', vowelFollows: true),
  LatinSuffix('aor', LatinSlot.tense, '(A)r'),
  LatinSuffix('aor', LatinSlot.tense, '(I)r'),
  LatinSuffix('neg-aor', LatinSlot.tense, 'mAz', negIncluded: true),
  LatinSuffix('cond', LatinSlot.tense, 'sA', shortBase: true),
  LatinSuffix('necess', LatinSlot.tense, 'mAlI'),
  LatinSuffix('opt', LatinSlot.tense, '(y)A'),
  LatinSuffix('opt1sg', LatinSlot.tense, '(y)AyIm'),
  LatinSuffix('opt1pl', LatinSlot.tense, '(y)AlIm'),
  LatinSuffix('imp2pl', LatinSlot.tense, '(y)In'),
  LatinSuffix('imp2pl', LatinSlot.tense, '(y)InIz'),
  LatinSuffix('imp3sg', LatinSlot.tense, 'sIn'),
  LatinSuffix('imp3pl', LatinSlot.tense, 'sInlAr'),
  LatinSuffix('neg', LatinSlot.negation, 'mA'),
  LatinSuffix('neg', LatinSlot.negation, 'mI', beforeProg: true),
  LatinSuffix('voice-pass', LatinSlot.voice, 'Il'),
  LatinSuffix('voice-pass', LatinSlot.voice, 'In'),
  LatinSuffix('voice-caus', LatinSlot.voice, 'DIr'),
  LatinSuffix('voice-caus', LatinSlot.voice, 'Ir'),
  LatinSuffix('voice-caus', LatinSlot.voice, 'Ar'),
  LatinSuffix('voice-recip', LatinSlot.voice, 'Iş'),
];

/// Rule ids of Persian and Arabic morphology.
final Set<String> latinForeignRules = {
  for (final s in latinSuffixes)
    if (s.foreign) s.rule,
};
