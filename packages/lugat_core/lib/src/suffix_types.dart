/// Suffix slots, outermost first.
enum SuffixSlot {
  conj,
  person,
  copTense,
  innerPerson,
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
enum PersonKind {
  /// Not a personal ending.
  none,

  /// Short set (-m, -n, -k, -nIz) that must follow past or conditional.
  short,

  /// Long set (-(y)Im, -sIn, -(y)Iz, -sInIz) that must not follow them.
  long,

  /// Third-person plural -lAr that must follow a tense or copula.
  verbBase,
}

/// Returns whether [key] is a known dictionary root in the stripper's key space.
typedef RootExists = bool Function(String key);

/// One root analysis produced by a suffix stripper.
class StripCandidate {
  /// The validated root, in the stripper's key space.
  final String root;

  /// Stripped suffix surfaces, innermost first.
  final List<String> suffixes;

  /// Rule ids applied, innermost first.
  final List<String> rules;

  /// Whether the analysis needed relaxed vowel harmony or voicing.
  final bool harmonyViolation;

  /// Whether the input separated the root from its suffixes with an apostrophe.
  final bool apostrophe;

  /// Creates a candidate.
  const StripCandidate({
    required this.root,
    required this.suffixes,
    required this.rules,
    this.harmonyViolation = false,
    this.apostrophe = false,
  });

  /// JSON-compatible view of this candidate.
  Map<String, Object> toJson() => {
        'root': root,
        'suffixes': suffixes,
        'rules': rules,
        'harmonyViolation': harmonyViolation,
        'apostrophe': apostrophe,
      };

  @override
  String toString() => 'StripCandidate(${toJson()})';
}
