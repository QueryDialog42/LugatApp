import 'arabic_normalizer.dart';
import 'arabic_suffix_stripper.dart';
import 'latin_normalizer.dart';
import 'latin_suffix_stripper.dart';
import 'skeleton.dart';
import 'skeleton_strip.dart';
import 'suffix_types.dart';

/// A kind of match key, with the id stored in the dictionary DB.
enum KeyKind {
  /// [latinAccentKey] of a Latin spelling.
  latinAccent('latin_accent', skeleton: false),

  /// [latinVoicingKey] of a Latin spelling; the Latin stripper's root space.
  latinVoicing('latin_voicing', skeleton: false),

  /// [latinAsciiKey] of a Latin spelling.
  latinAscii('latin_ascii', skeleton: false),

  /// Full [latinSkeleton] of a Latin spelling.
  latinSkeletonFull('latin_skel_full', skeleton: true),

  /// Lean [latinSkeleton] of a Latin spelling.
  latinSkeletonLean('latin_skel_lean', skeleton: true),

  /// [normalizeArabicLoose] of an Arabic-script spelling.
  arabicLoose('arabic_loose', skeleton: false),

  /// [normalizeArabicStrict] of an Arabic-script spelling.
  arabicStrict('arabic_strict', skeleton: false),

  /// [arabicRootKey] of an Arabic-script spelling; the Arabic stripper's root
  /// space.
  arabicRoot('arabic_root', skeleton: false),

  /// [arabicRootKey] of an attested corpus spelling of the entry, so a query
  /// written the way an Ottoman text writes it reaches the root.
  arabicCorpus('arabic_corpus', skeleton: false),

  /// Full [arabicSkeleton] of an Arabic-script spelling.
  arabicSkeletonFull('arabic_skel_full', skeleton: true),

  /// Lean [arabicSkeleton] of an Arabic-script spelling.
  arabicSkeletonLean('arabic_skel_lean', skeleton: true);

  const KeyKind(this.id, {required this.skeleton});

  /// The name in the DB's `key_kinds` table, whose id is this kind's bit in
  /// `match_keys.kinds`.
  final String id;

  /// Whether this kind is a consonant skeleton.
  final bool skeleton;
}

/// Returns whether [s] contains an Arabic-script letter or presentation form.
bool containsArabicScript(String s) {
  for (final rune in s.runes) {
    if ((rune >= 0x0600 && rune <= 0x06FF) ||
        (rune >= 0xFB50 && rune <= 0xFEFF)) {
      return true;
    }
  }
  return false;
}

/// Returns every non-empty match key of one spelling, Latin or Arabic script.
///
/// The dictionary build indexes each spelling with these keys, and
/// [QueryPlanner] looks queries up with the same functions.
Map<KeyKind, String> indexKeys(String text) {
  final Map<KeyKind, String> keys;
  if (containsArabicScript(text)) {
    final skeleton = arabicSkeleton(text);
    keys = {
      KeyKind.arabicLoose: normalizeArabicLoose(text),
      KeyKind.arabicStrict: normalizeArabicStrict(text),
      KeyKind.arabicRoot: arabicRootKey(text),
      KeyKind.arabicSkeletonFull: skeleton.full,
      KeyKind.arabicSkeletonLean: skeleton.lean,
    };
  } else {
    final skeleton = latinSkeleton(text);
    keys = {
      KeyKind.latinAccent: latinAccentKey(text),
      KeyKind.latinVoicing: latinVoicingKey(text),
      KeyKind.latinAscii: latinAsciiKey(text),
      KeyKind.latinSkeletonFull: skeleton.full,
      KeyKind.latinSkeletonLean: skeleton.lean,
    };
  }
  keys.removeWhere((_, v) => v.isEmpty);
  return keys;
}

/// How a [KeyLookup] relates to the query.
enum MatchSource {
  /// The query's own normalized key.
  exact,

  /// A root found by suffix stripping.
  stripped,

  /// The query's consonant skeleton.
  skeleton,
}

/// One `match_keys` lookup derived from a query.
class KeyLookup {
  /// The key kind to search.
  final KeyKind kind;

  /// The key to search.
  final String key;

  /// How this lookup was derived.
  final MatchSource source;

  /// The stripper analysis, for [MatchSource.stripped] lookups.
  final StripCandidate? candidate;

  /// Creates a lookup.
  const KeyLookup(this.kind, this.key, this.source, [this.candidate]);

  @override
  String toString() => 'KeyLookup(${kind.id}, $key, ${source.name})';
}

/// Turns a user query into the `match_keys` lookups to run.
///
/// Lookups come out in a fixed order: exact keys, then stripped roots, then
/// skeletons. Each (kind, key) pair appears once, at its first position.
/// This order is not a ranking of results.
class QueryPlanner {
  final LatinSuffixStripper _latin;
  final ArabicSuffixStripper _arabic;
  final RootExists? _latinSkeleton;

  /// Creates a planner whose strippers validate roots with [latinRootExists]
  /// (in [KeyKind.latinVoicing] space) and [arabicRootExists] (in
  /// [KeyKind.arabicRoot] space).
  ///
  /// [latinSkeletonRootExists] validates root skeletons in
  /// [KeyKind.latinSkeletonFull] space; when given, a consonant-only query
  /// such as `ktbmdn` is stripped as skeletons too.
  QueryPlanner({
    required RootExists latinRootExists,
    required RootExists arabicRootExists,
    RootExists? latinSkeletonRootExists,
  })  : _latin = LatinSuffixStripper(latinRootExists),
        _arabic = ArabicSuffixStripper(arabicRootExists),
        _latinSkeleton = latinSkeletonRootExists;

  /// Returns the lookups for [query]; empty if it has no usable characters.
  List<KeyLookup> plan(String query) {
    final text = query.trim();
    final keys = indexKeys(text);
    if (keys.isEmpty) return const [];
    final arabic = containsArabicScript(text);
    final skeletonRoot = _latinSkeleton;
    final lookups = <KeyLookup>[
      for (final e in keys.entries)
        if (!e.key.skeleton) KeyLookup(e.key, e.value, MatchSource.exact),
      for (final c in arabic ? _arabic.analyze(text) : _latin.analyze(text))
        KeyLookup(
          arabic ? KeyKind.arabicRoot : KeyKind.latinVoicing,
          c.root,
          MatchSource.stripped,
          c,
        ),
      if (arabic)
        KeyLookup(
          KeyKind.arabicCorpus,
          arabicRootKey(text),
          MatchSource.stripped,
        ),
      if (!arabic && skeletonRoot != null && _consonantOnly(text))
        for (final c in stripSkeleton(
          latinSkeleton(text).full,
          exists: skeletonRoot,
        ))
          KeyLookup(
            KeyKind.latinSkeletonFull,
            c.rootSkeleton,
            MatchSource.stripped,
            c.toStripCandidate(),
          ),
      for (final e in keys.entries)
        if (e.key.skeleton) KeyLookup(e.key, e.value, MatchSource.skeleton),
    ];
    final seen = <String>{};
    return [
      for (final l in lookups)
        if (seen.add('${l.kind.id}\u0000${l.key}')) l,
    ];
  }

  /// Returns a root analysis of a completion of [query] when it is one word
  /// that ends inside an unfinished suffix, such as `yapd` on the way to
  /// `yapdıklar`; null when no suffix can finish it.
  StripCandidate? completion(String query) {
    final text = query.trim();
    if (text.isEmpty || text.contains(_space)) return null;
    return containsArabicScript(text)
        ? _arabic.completion(text)
        : _latin.completion(text);
  }

  static final _vowel = RegExp('[aeıioöuü]');

  static final _space = RegExp(r'\s');

  static bool _consonantOnly(String text) =>
      !text.contains(_space) && !latinAccentKey(text).contains(_vowel);
}
