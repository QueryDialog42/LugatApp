import 'dart:collection';

import 'arabic_normalizer.dart';
import 'latin_form.dart';
import 'latin_normalizer.dart';
import 'ottoman_form.dart';
import 'pronoun.dart';
import 'search_keys.dart';
import 'skeleton.dart';
import 'suffix_types.dart';

/// What ranking needs to know about one dictionary entry.
class EntryFacts {
  /// The entry id.
  final int id;

  /// The Arabic-script spelling, if any.
  final String? arabic;

  /// The displayed Latin spelling, if any.
  final String? latinDisplay;

  /// Every Latin spelling of the entry, including [latinDisplay].
  final List<String> latinForms;

  /// Number of Turkish senses from the source; zero when the entry has none.
  /// Unverified senses mapped through the Wiktionary translation tables
  /// (tag `en-pivot`) are not counted, so they do not change the ranking.
  final int senseCount;

  /// Whether the source marks the entry as a form or alternative of another.
  final bool formOrAltOf;

  /// Creates entry facts.
  const EntryFacts({
    required this.id,
    required this.arabic,
    required this.latinDisplay,
    required this.latinForms,
    required this.senseCount,
    required this.formOrAltOf,
  });
}

/// Read access to the dictionary's match keys and entries.
abstract interface class DictionaryIndex {
  /// Returns the ids of entries indexed under [key] of [kind].
  Iterable<int> lookup(KeyKind kind, String key);

  /// Returns the facts of entry [id].
  EntryFacts entry(int id);
}

/// Result groups, best first.
enum MatchGroup {
  /// Same spelling as the query (accent key or strict Arabic).
  exactSpelling,

  /// Same normalized key (voicing, ASCII, loose or root Arabic), or a case
  /// form of a pronoun (`onu`, `sizi`, see [isPronounForm]),
  /// which comes first.
  exactNormalized,

  /// A root found by suffix stripping.
  stripped,

  /// Same full consonant skeleton and written like the query: only vowels
  /// added between its letters (see [latinSameShape], [arabicSameShape]).
  skeletonCompatible,

  /// A stripped root that needed only a one-letter suffix while the query
  /// also has an exact hit.
  strippedWeak,

  /// Same lean skeleton and written like the query in lean terms; only used
  /// when no other group has hits.
  skeletonLoose,
}

/// One ranked result: entries that share a Latin spelling and a loose Arabic
/// key, merged.
class SearchResult {
  /// The merged entries, best first.
  final List<EntryFacts> entries;

  /// The best group among [entries].
  final MatchGroup group;

  /// The suffix analysis that found the root, for stripped results.
  final StripCandidate? candidate;

  /// The Ottoman spelling of the auxiliary verb, for compound verb results
  /// such as `yardım etmek`; [entries] are then the noun part.
  final String? auxiliaryOttoman;

  /// The Latin spelling of the auxiliary verb, for compound verb results of
  /// an Arabic-script query such as `یاردم ایتدی`.
  final String? auxiliaryLatin;

  /// Creates a result.
  const SearchResult(this.entries, this.group,
      {this.candidate, this.auxiliaryOttoman, this.auxiliaryLatin});

  /// The best entry.
  EntryFacts get primary => entries.first;

  /// The query's Ottoman spelling, built from the root and the stripped
  /// suffixes; null unless a stripped root has an Arabic spelling and every
  /// suffix has an Ottoman counterpart.
  ///
  /// For compound verb results it is the noun's spelling followed by
  /// [auxiliaryOttoman].
  String? get derivedOttoman {
    final c = candidate;
    final arabic = primary.arabic;
    if (arabic == null) return null;
    final head = c == null ? arabic : ottomanInflectedForm(arabic, c);
    final aux = auxiliaryOttoman;
    if (aux != null) return head == null ? null : '$head $aux';
    return c == null ? null : head;
  }

  /// The Latin spelling of an Arabic-script query, built from the root's
  /// Latin spelling and the stripped suffixes; null for Latin queries and
  /// when the root has no Latin spelling.
  ///
  /// When a suffix has no Latin counterpart it is the root's Latin spelling.
  /// For compound verb results it is followed by [auxiliaryLatin].
  String? get derivedLatin {
    final latin = primary.latinDisplay;
    if (latin == null) return null;
    final c = candidate;
    final arabic = c != null && c.suffixes.any(containsArabicScript);
    final aux = auxiliaryLatin;
    if (!arabic && aux == null) return null;
    final head = arabic ? latinInflectedForm(latin, c) ?? latin : latin;
    return aux == null ? head : '$head $aux';
  }
}

/// Infinitives of the auxiliary verbs that form compound verbs with a noun,
/// in [latinAccentKey] space: `yardım etmek`, `memnun olmak`, `namaz kılmak`.
const Set<String> auxiliaryVerbs = {
  'etmek',
  'eylemek',
  'edilmek',
  'olmak',
  'olunmak',
  'kılmak',
  'buyurmak',
};

/// Runs a query against a [DictionaryIndex] and ranks the hits.
///
/// Skeleton hits are kept only when the entry is written like the query, so
/// `klm` finds `kalem` but not `kelime`, `kalemi` or `aklâm`.
///
/// Results are ordered by [MatchGroup]. Within a group, stripped roots keep
/// the stripper's order; then the closest length to the query comes first,
/// then entries with a Turkish meaning, then entries that are not forms of
/// others, then more senses, then lower id.
class DictionarySearch {
  /// The searched index.
  final DictionaryIndex index;

  /// The planner that turns queries into lookups.
  final QueryPlanner planner;

  /// Maximum number of results returned.
  final int maxResults;

  /// Creates a search over [index].
  DictionarySearch(this.index, this.planner, {this.maxResults = 50});

  /// Returns ranked, merged results for [query].
  ///
  /// A query of several words whose last word is a form of an
  /// [auxiliaryVerbs] verb is also read as a compound verb: the noun part is
  /// searched on its own and spelled together with the auxiliary. Exact hits
  /// of the whole query come first, then compound results, then the rest.
  List<SearchResult> search(String query) {
    final text = query.trim();
    final direct = _searchWord(text);
    final compound = _compound(text);
    if (compound.isEmpty) return direct;
    bool exact(SearchResult r) =>
        r.group == MatchGroup.exactSpelling ||
        r.group == MatchGroup.exactNormalized;
    bool multiWord(SearchResult r) =>
        r.entries.any((e) => e.latinForms.any((l) => l.trim().contains(' ')));
    return [
      ...direct.where((r) => exact(r)),
      ...compound,
      ...direct.where(
          (r) => !exact(r) && r.group == MatchGroup.stripped && multiWord(r)),
    ].take(maxResults).toList();
  }

  /// Whether [query] may be a word cut off inside a suffix, so a query
  /// without results is still being typed rather than not found: `yapd`
  /// can become `yapdıklar`, `yapdx` cannot.
  bool awaitsSuffix(String query) => planner.completion(query) != null;

  static final RegExp _space = RegExp(r'\s');

  /// Latin queries, as [latinAccentKey]s, that are always the Turkish word
  /// and never an entry with an ayn or hemze that reads alike: `seni` is
  /// `سنی`, never `Senî'` `سنیع` (user rule). Such an entry is still found
  /// by its Arabic spelling or when the query writes the apostrophe.
  static const Set<String> alwaysTurkish = {'seni'};

  static bool _neverMeant(EntryFacts f, String queryKey) {
    final latin = f.latinDisplay;
    return latin != null &&
        latinApostrophe.hasMatch(latin) &&
        latinAccentKey(latin) == queryKey;
  }

  List<SearchResult> _compound(String text) {
    final split = text.lastIndexOf(_space);
    if (split <= 0) return const [];
    final head = text.substring(0, split).trim();
    final tail = text.substring(split + 1).trim();
    if (head.isEmpty || tail.isEmpty) return const [];
    String? auxiliary;
    String? auxiliaryLatin;
    for (final r in _searchWord(tail)) {
      if (r.group.index > MatchGroup.stripped.index) break;
      final forms = [
        for (final e in r.entries) ...e.latinForms.map(latinAccentKey),
      ];
      if (!forms.any(auxiliaryVerbs.contains)) continue;
      auxiliary = r.derivedOttoman ?? r.primary.arabic;
      if (auxiliary != null) {
        if (containsArabicScript(text)) {
          auxiliaryLatin = r.derivedLatin ?? r.primary.latinDisplay;
        }
        break;
      }
    }
    if (auxiliary == null) return const [];
    final heads = _searchWord(head);
    final strong = heads
        .where((r) => r.group.index <= MatchGroup.exactNormalized.index)
        .toList();
    final picked = strong.isNotEmpty
        ? strong
        : heads.where((r) => r.group == MatchGroup.stripped).toList();
    return [
      for (final r in picked)
        SearchResult(r.entries, r.group,
            candidate: r.candidate,
            auxiliaryOttoman: auxiliary,
            auxiliaryLatin: auxiliaryLatin),
    ];
  }

  List<SearchResult> _searchWord(String text) {
    final lookups = planner.plan(text);
    if (lookups.isEmpty) return const [];

    final arabicQuery = containsArabicScript(text);
    final queryKey =
        arabicQuery ? normalizeArabicLoose(text) : latinAccentKey(text);

    final turkishOnly = !arabicQuery &&
        alwaysTurkish.contains(queryKey) &&
        !latinApostrophe.hasMatch(text);

    final lean =
        arabicQuery ? KeyKind.arabicSkeletonLean : KeyKind.latinSkeletonLean;
    ShapeMatcher? fullShape;
    final best = <int, _Hit>{};
    var strippedOrder = 0;
    var hasExact = false;
    for (final l in lookups) {
      if (l.kind == lean) continue;
      final lookupOrder =
          l.source == MatchSource.stripped ? strippedOrder++ : 0;
      for (final id in index.lookup(l.kind, l.key)) {
        final facts = best[id]?.facts ?? index.entry(id);
        if (turkishOnly && _neverMeant(facts, queryKey)) continue;
        if (l.source == MatchSource.skeleton &&
            !_sameShape(
                facts,
                fullShape ??= _shapeMatcher(text, arabicQuery, lean: false),
                arabicQuery)) {
          continue;
        }
        var group = _group(l);
        var order = lookupOrder;
        if (l.source == MatchSource.exact) hasExact = true;
        if (group == MatchGroup.stripped &&
            hasExact &&
            _suffixLetters(l) == 1) {
          group = MatchGroup.strippedWeak;
        }
        if (isPronounForm(facts.latinDisplay, l.candidate) &&
            (!arabicQuery || _writtenOn(text, facts))) {
          group = MatchGroup.exactNormalized;
          order = -1;
        } else if (l.source == MatchSource.exact &&
            isListedPronoun(facts.latinDisplay, text)) {
          order = -1;
        }
        final old = best[id];
        if (old == null ||
            group.index < old.group.index ||
            (group == old.group && order < old.strippedOrder)) {
          best[id] = _Hit(
            facts,
            group,
            order,
            l.candidate,
            l.source == MatchSource.stripped &&
                l.kind == KeyKind.latinSkeletonFull,
          );
        }
      }
    }
    if (best.isEmpty) {
      final leanShape = _shapeMatcher(text, arabicQuery, lean: true);
      for (final l in lookups.where((l) => l.kind == lean)) {
        for (final id in index.lookup(l.kind, l.key)) {
          if (best.containsKey(id)) continue;
          final facts = index.entry(id);
          if (_sameShape(facts, leanShape, arabicQuery)) {
            best[id] = _Hit(facts, MatchGroup.skeletonLoose, 0);
          }
        }
      }
    }

    final gaps = {
      for (final h in best.values)
        h.facts.id: _lengthGap(h.facts, queryKey, arabicQuery),
    };
    final hits = best.values.toList()..sort((a, b) => _compare(a, b, gaps));

    final merged = <String, List<_Hit>>{};
    for (final h in hits) {
      merged.putIfAbsent(_mergeKey(h.facts), () => []).add(h);
    }
    return [
      for (final group in merged.values.take(maxResults))
        SearchResult(
          [for (final h in group) h.facts],
          group.first.group,
          candidate: group.first.candidate,
        ),
    ];
  }

  /// Whether [query] starts with the spelling of [f] letter by letter, so
  /// `شئونك`, with a hemze, is not read as `شو` + `نك`.
  static bool _writtenOn(String query, EntryFacts f) =>
      f.arabic != null &&
      normalizeArabicStrict(query).startsWith(normalizeArabicStrict(f.arabic!));

  static MatchGroup _group(KeyLookup l) => switch (l.source) {
        MatchSource.exact =>
          l.kind == KeyKind.latinAccent || l.kind == KeyKind.arabicStrict
              ? MatchGroup.exactSpelling
              : MatchGroup.exactNormalized,
        MatchSource.stripped => MatchGroup.stripped,
        MatchSource.skeleton => MatchGroup.skeletonCompatible,
      };

  static ShapeMatcher _shapeMatcher(String query, bool arabicQuery,
          {required bool lean}) =>
      arabicQuery
          ? arabicShapeMatcher(query, lean: lean)
          : latinShapeMatcher(query, lean: lean);

  static bool _sameShape(EntryFacts f, ShapeMatcher shape, bool arabicQuery) {
    if (arabicQuery) return f.arabic != null && shape(f.arabic!);
    return f.latinForms.any(shape);
  }

  static int _suffixLetters(KeyLookup l) =>
      l.candidate?.suffixes.fold<int>(0, (n, s) => n + s.runes.length) ?? 0;

  static int _compare(_Hit a, _Hit b, Map<int, int> gaps) {
    final byGroup = a.group.index.compareTo(b.group.index);
    if (byGroup != 0) return byGroup;
    final byOrder = a.strippedOrder.compareTo(b.strippedOrder);
    if (byOrder != 0) return byOrder;
    final skeletonRoots = a.skeletonRoot && b.skeletonRoot;
    if (!skeletonRoots) {
      final byLength = gaps[a.facts.id]!.compareTo(gaps[b.facts.id]!);
      if (byLength != 0) return byLength;
    }
    final byMeaning =
        _bit(a.facts.senseCount == 0).compareTo(_bit(b.facts.senseCount == 0));
    if (byMeaning != 0) return byMeaning;
    final byForm =
        _bit(a.facts.formOrAltOf).compareTo(_bit(b.facts.formOrAltOf));
    if (byForm != 0) return byForm;
    if (skeletonRoots) return a.facts.id.compareTo(b.facts.id);
    final bySenses = b.facts.senseCount.compareTo(a.facts.senseCount);
    if (bySenses != 0) return bySenses;
    return a.facts.id.compareTo(b.facts.id);
  }

  static int _bit(bool b) => b ? 1 : 0;

  static int _lengthGap(EntryFacts f, String queryKey, bool arabicQuery) {
    final q = queryKey.runes.length;
    final keys = arabicQuery
        ? [if (f.arabic != null) normalizeArabicLoose(f.arabic!)]
        : [for (final l in f.latinForms) latinAccentKey(l)];
    var gap = 1 << 20;
    for (final k in keys) {
      final d = (k.runes.length - q).abs();
      if (d < gap) gap = d;
    }
    return gap;
  }

  static String _mergeKey(EntryFacts f) {
    if (f.latinDisplay == null || f.arabic == null) return '#${f.id}';
    return '${f.latinDisplay}\u0000${normalizeArabicLoose(f.arabic!)}';
  }
}

class _Hit {
  final EntryFacts facts;
  final MatchGroup group;
  final int strippedOrder;
  final StripCandidate? candidate;
  final bool skeletonRoot;

  _Hit(this.facts, this.group, this.strippedOrder,
      [this.candidate, this.skeletonRoot = false]);
}

/// A [DictionarySearch] that remembers the results of its last [cacheSize]
/// queries.
///
/// [SentenceTransliterator] searches every word of a sentence, and its
/// izafet, için, tenvin and word-pair forms, again on every live re-run; with
/// this cache only the words that changed are searched.
class CachedDictionarySearch extends DictionarySearch {
  /// Maximum number of queries whose results are kept.
  final int cacheSize;

  final LinkedHashMap<String, List<SearchResult>> _results = LinkedHashMap();

  /// Wraps [search], sharing its index, planner and [maxResults].
  CachedDictionarySearch(DictionarySearch search, {this.cacheSize = 1024})
      : super(search.index, search.planner, maxResults: search.maxResults);

  @override
  List<SearchResult> search(String query) {
    final cached = _results.remove(query);
    if (cached != null) return _results[query] = cached;
    final results = List<SearchResult>.unmodifiable(super.search(query));
    _results[query] = results;
    if (_results.length > cacheSize) _results.remove(_results.keys.first);
    return results;
  }
}
