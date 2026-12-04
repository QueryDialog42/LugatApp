/// Nominal suffix slots, outermost first.
enum LatinSlot { copula, caseMarker, possessive, plural, derivational }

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

  /// Whether this is the pronominal-n case variant that must follow a
  /// third-person possessive.
  final bool needsPoss3;

  /// Whether this is a third-person possessive.
  final bool poss3;

  /// Whether this surface only occurs before a vowel-initial suffix.
  final bool vowelFollows;

  /// Creates a suffix template.
  const LatinSuffix(
    this.rule,
    this.slot,
    this.template, {
    this.needsPoss3 = false,
    this.poss3 = false,
    this.vowelFollows = false,
  });
}

/// Nominal suffix table.
const List<LatinSuffix> latinNominalSuffixes = [
  LatinSuffix('cop3', LatinSlot.copula, 'DIr'),
  LatinSuffix('cop1sg', LatinSlot.copula, '(y)Im'),
  LatinSuffix('cop2sg', LatinSlot.copula, 'sIn'),
  LatinSuffix('cop1pl', LatinSlot.copula, '(y)Iz'),
  LatinSuffix('cop2pl', LatinSlot.copula, 'sInIz'),
  LatinSuffix('cop-past', LatinSlot.copula, '(y)DI'),
  LatinSuffix('cop-evid', LatinSlot.copula, '(y)mIş'),
  LatinSuffix('cop-cond', LatinSlot.copula, '(y)sA'),
  LatinSuffix('cop-ken', LatinSlot.copula, '(y)ken'),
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
  LatinSuffix('eq', LatinSlot.caseMarker, 'CA'),
  LatinSuffix('eq', LatinSlot.caseMarker, 'nCA', needsPoss3: true),
  LatinSuffix('poss1sg', LatinSlot.possessive, '(I)m'),
  LatinSuffix('poss2sg', LatinSlot.possessive, '(I)n'),
  LatinSuffix('poss3sg', LatinSlot.possessive, '(s)I', poss3: true),
  LatinSuffix('poss1pl', LatinSlot.possessive, '(I)mIz'),
  LatinSuffix('poss2pl', LatinSlot.possessive, '(I)nIz'),
  LatinSuffix('poss3pl', LatinSlot.possessive, 'lArI', poss3: true),
  LatinSuffix('plural', LatinSlot.plural, 'lAr'),
  LatinSuffix('der-li', LatinSlot.derivational, 'lI'),
  LatinSuffix('der-siz', LatinSlot.derivational, 'sIz'),
  LatinSuffix('der-lik', LatinSlot.derivational, 'lIk'),
  LatinSuffix('der-lik', LatinSlot.derivational, 'lIğ', vowelFollows: true),
  LatinSuffix('der-ci', LatinSlot.derivational, 'CI'),
];
