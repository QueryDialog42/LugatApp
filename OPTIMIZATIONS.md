[SUMMARY]

**Optimization health: Good, with two clear wins left.** The app is offline, the search is index-backed and every SQL statement is prepared. Desktop latency is already sub-millisecond at p50. The cost sits in a few spots: per-candidate SQL round-trips in the worst-case queries, a DB that stores ~25 MB of repeated strings, and 3 key sets (~150k strings) loaded at startup.

Measured on desktop (Dart JIT, Linux) with `tool/bench_search.dart`, over 5,315 cold queries (every 2+ letter prefix of a headword sample, as typed). The target phone (SM-N950F, Android 9) is likely 3–6× slower; it has not been measured.

| Metric | Before | After all fixes | Change |
|---|---|---|---|
| Sweep total (pass 2) | 4,006 ms | 2,196 ms | −45% |
| p95 / p99 per query | 2.43 / 6.99 ms | 0.99 / 2.48 ms | −59% / −65% |
| Worst query | 13.8 ms | 5.0 ms | −64% |
| Open + key sets | 112 ms, +28 MB RSS | 31 ms, no key sets held | −72% |
| Bundled/on-device DB | 47.2 MB | 21.8 MB | −54% |

**Top 3 improvements**
1. Fetch entry facts in the same query as the key lookup (F1). This removes ~1,000 point queries from the worst-case searches.
2. Intern repeated strings in the DB: key kind, source/license/used_for, flag sets (F2). 47.2 MB → 21.8 MB, with no data dropped.
3. Validate stripper roots with an indexed `EXISTS` query instead of in-memory key sets (F3). 112 ms → 31 ms startup, ~28 MB less memory.

**Biggest risk if ignored:** the lean-skeleton fallback (`Teve`, `İhti`, `Tö`) costs ~14 ms per keystroke on desktop. Scaled to the 2017 phone, that is likely 40–80 ms of synchronous work on the UI isolate per keystroke: visible typing jank. The 47 MB DB is also copied whole into app storage, and on first run it is loaded whole into the Dart heap.

[FINDINGS]

### F1. N+1 facts loading per lookup hit
- **Category:** Database · Algorithms
- **Severity:** High
- **Impact:** worst-case query latency on every keystroke
- **Evidence:** `packages/lugat_core/lib/sqlite_index.dart` `lookup()` returns bare ids. `DictionarySearch._searchWord` then calls `index.entry(id)` for each one, and that runs 2 statements (`_entry` with a correlated `senses` subquery, plus `_latinForms`) and `jsonDecode(flags)`. Profile of `Teve`: 969 facts loads took 8.85 ms of 11.98 ms total (74%). `Tağd`, `Tö` and `Etây` look the same (~950–1,000 loads, ~9 ms).
- **Why inefficient:** about 2,000 FFI statement executions per query where one join would do. Every id that `lookup()` returns gets its facts loaded anyway: the skeleton shape filter needs them before it can reject the entry.
- **Fix:** one statement per lookup. `match_keys JOIN entries`, with scalar subqueries for the Turkish sense count, a `form_or_alt_of` test in SQL and `json_group_array` for the Latin forms. It fills the facts cache from the same rows. `entry(id)` becomes a cache hit.
- **Tradeoffs:** a repeated identical query (all facts cached) now re-reads facts columns it already has. In the warm benchmark, `ka` went from 0.55 to 0.68 ms p50. Real typing produces new queries, where it is a net win. It also needs JSON1, which the bundled SQLite in `sqlite3` 3.x includes.
- **Expected impact:** worst case 11.98 → 4.9 ms (`Teve`). Over the sweep, total −45%, p99 −65% (combined with F3/F4).
- **Removal Safety:** safe. The `DictionaryIndex` interface is unchanged and the results are identical. All 231 `lugat_core` tests pass, including `ranking_test` and `acceptance_test` on the real DB.
- **Reuse Scope:** every `DictionaryIndex` consumer, i.e. the app, `bin/search.dart` and the tests.

### F2. DB stores ~25 MB of repeated strings
- **Category:** Database · Cost · Memory
- **Severity:** High (cost)
- **Impact:** APK asset, on-device copy and first-run heap
- **Evidence:** `lugatapp/assets/db/lugat.db` is 47.2 MB. By `dbstat`: match_keys 22.4 MB, provenance 13.9 MB, entries 8.0 MB.
  - `match_keys.kind` is TEXT in all 724,595 rows: 9.7 MB of strings like `'latin_skel_full'`, for 11 distinct values.
  - `provenance` has 85,550 rows but only 8 distinct (source, license, used_for) triples. The strings total ~11 MB (used_for alone is 6.8 MB).
  - `entries.flags` is 4.3 MB of JSON for 62 distinct values.
  - `SqliteDictionary.open` copies the whole file to app support storage, and on first run or after an update it `rootBundle.load`s all of it into the Dart heap.
- **Why inefficient:** the same few strings are stored hundreds of thousands of times, and the bytes are paid three times (APK asset, on-device copy, first-run heap buffer).
- **Fix:** schema v2 in `tools/pipeline/lugat_db.py` adds `key_kinds(id, name)`, `sources(id, source, license, used_for)` and `flag_sets(id, flags)`. `match_keys.kind`, `provenance.source_id` and `entries.flag_set` become integer FKs. `SCHEMA_VERSION = 2`, which changes `lugat.db.version`, so `SqliteDictionary.open` re-copies the DB on update. Readers change to match: `sqlite_index.dart` maps `KeyKind.id` → int once at open; the `dictionary.dart` sources query joins `sources`; `acceptance_test.dart` joins `key_kinds`.
- **Tradeoffs:** raw SQL needs one join. `KeyKind.id` names stay the source of truth (they are stored in `key_kinds.name`), so keys still come only from `lugat_core`. The gzip-compressed size barely changes (9.1 → 8.4 MB), so the gain is in storage and memory, not in download size.
- **Expected impact:** 47.2 → 21.8 MB, measured on a v2 build from `data/staging`.
  - match_keys 22.4 → 13.3 MB; provenance 13.9 → 2.0 MB; entries 8.0 → 3.5 MB.
  - First-run heap buffer and on-device copy shrink by 25 MB.
- **Removal Safety:** safe. Every logical row is identical: SHA-256 over all tables with the interned values resolved matches the v1 DB (entries 72,212, provenance 85,550, match_keys 724,595, latin_forms, arabic_vocalized, senses, en_index, corpus_forms). `integrity_check` ok, 0 FK violations. `needs_human_verification` flags and the hidden `en_index` are preserved.
- **Reuse Scope:** the production DB, the HF prototype DB (it uses the same `build()`) and every reader of `match_keys`/`provenance`.

### F3. Startup loads 3 full key sets into memory
- **Category:** Memory · Startup
- **Severity:** Medium
- **Impact:** time to first search, resident memory for the whole session
- **Evidence:** `SqliteDictionaryIndex.search()` runs `SELECT DISTINCT key` for `latin_voicing` (63k), `arabic_root` (58k) and `latin_skel_full` (27k) before the first search. That is 112 ms and +28 MB RSS on desktop, on the UI isolate (`SqliteDictionary` factory). Instrumented: the stripper calls `rootExists` only **2.9 times per query** on average.
- **Why inefficient:** ~150k strings are kept alive to answer about 3 membership checks per query, and the PK index `(kind, key, …)` already answers each one in microseconds.
- **Fix:** add `contains(kind, key)`, a prepared `SELECT 1 … LIMIT 1` on the PK prefix, and build the planner from it. `keys()` stays for tests.
- **Tradeoffs:** ~3 extra indexed point queries per keystroke (µs each); no measurable change in sweep latency (1,940 → 1,918 ms).
- **Expected impact:** open 112 → 31 ms; the key-set memory (~28 MB RSS on desktop) is gone.
- **Removal Safety:** safe. Same predicate, same results; all tests pass.
- **Reuse Scope:** the app, `bin/search.dart`, `ranking_test`.

### F4. A RegExp is compiled for every (query, candidate) pair
- **Category:** Algorithms · CPU
- **Severity:** Medium
- **Impact:** skeleton queries (`klm`, `kl`, lean fallback)
- **Evidence:** `skeleton.dart _sameShape` builds `RegExp('^…$', unicode: true)` and recomputes the query's shape on every call. `DictionarySearch._sameShape` calls it once per Latin form per candidate: 126 for `kl`, ~1,000 in the lean fallback.
- **Why inefficient:** the pattern depends only on the query, yet it is compiled once per candidate.
- **Fix:** `latinShapeMatcher` / `arabicShapeMatcher` compile once per query and return a `ShapeMatcher`. `latinSameShape` / `arabicSameShape` stay as wrappers, so the public API is unchanged. `_searchWord` builds the full matcher lazily and the lean one once.
- **Tradeoffs:** none. The regex semantics are unchanged (exact same pattern).
- **Expected impact:** together with F5, the sweep total drops by 13% (3,851 → 3,352 ms) and the worst case by 19% (14.7 → 11.9 ms), before F1.
- **Removal Safety:** safe; `skeleton_test` still exercises the wrappers.
- **Reuse Scope:** every caller of the same-shape functions.

### F5. The sort comparator recomputes normalization
- **Category:** Algorithms
- **Severity:** Low–Medium
- **Impact:** queries with many hits
- **Evidence:** `DictionarySearch._compare` calls `_lengthGap` twice per comparison: `latinAccentKey` or `normalizeArabicLoose`, plus a `runes` walk, for every Latin form. A sort makes O(n log n) comparisons, so that is ~2·n·log n normalizations.
- **Why inefficient:** the value is constant per hit.
- **Fix:** precompute `gaps[id]` once per hit before sorting and pass the map to `_compare`.
- **Tradeoffs:** one `Map<int, int>` per query.
- **Expected impact:** included in the F4 measurement. It grows with hit count (up to ~1,000 in the lean fallback).
- **Removal Safety:** safe; same ordering, and `ranking_test` passes.
- **Reuse Scope:** `DictionarySearch` only.

### F6. Search runs synchronously on every keystroke
- **Category:** Frontend · Concurrency
- **Severity:** Medium (likely)
- **Impact:** typing smoothness on the target phone
- **Evidence:** `search_screen.dart _onChanged` calls `_search` → `Dictionary.search` synchronously on the UI isolate for every change of 2+ characters. Each change also rebuilds up to 49 eagerly built `_ResultTile`s, in a `Column` inside `SliverFillRemaining(hasScrollBody: false)`. After F1–F5, desktop p99 is 2.5 ms per search, but the phone and the widget rebuild cost are unmeasured.
- **Why inefficient:** fast typing searches and lays out intermediate prefixes that the user never reads.
- **Fix:** an opt-in `SearchScreen.liveSearchDelay`. It defaults to `Duration.zero`, which keeps the current behavior and keeps every existing test unchanged. The timer is cancelled on each change, on clearing and on submit; submit and entry taps still search at once. `main.dart` passes 120 ms. **Apply the `main.dart` part only if phone profiling shows frames over 16 ms while typing.** The same block moves `_fieldEmpty = false` into `setState` in `_searchEntry`.
- **Tradeoffs:** results appear 120 ms after the last keystroke instead of at once. This is a user-visible behavior change, so it is the user's decision.
- **Expected impact:** fast typing gets one search and one rebuild per pause, instead of one per keystroke.
- **Removal Safety:** safe at the default of zero. A temporary widget test checked the 120 ms path (pause, below-minimum cancel, immediate submit) and passed; all 57 app tests pass.
- **Reuse Scope:** `SearchScreen`.

### F7. EntryView N+1 and no reuse across keystrokes
- **Category:** Database · Caching
- **Severity:** Low
- **Impact:** the UI-isolate time per search
- **Evidence:** `SqliteDictionary.search` → `_view(id)` runs 4 statements plus JSON decode for every entry of every result, on every search. Consecutive prefixes (`kal`, `kale`, `kalem`) rebuild the same views. Measured cost on top of the search: +0.05–0.5 ms on desktop.
- **Why inefficient:** the same immutable views are rebuilt on every keystroke.
- **Fix:** a bounded LRU (512 views) in `SqliteDictionary`.
- **Tradeoffs:** ≤512 small objects held; the DB is read-only, so the cache can never go stale.
- **Expected impact:** repeated entries cost nothing. Small in absolute terms.
- **Removal Safety:** safe. A real-DB smoke test confirmed that cached views are identical (`same`).
- **Reuse Scope:** `SqliteDictionary`.

### F8. Unbounded facts cache
- **Category:** Memory
- **Severity:** Low
- **Impact:** long sessions
- **Evidence:** `SqliteDictionaryIndex._cache` is a plain `Map` that only grows. Its upper bound is all 72,212 entries.
- **Why inefficient:** memory grows without limit for no benefit after the working set.
- **Fix:** an LRU on a `LinkedHashMap`, `cacheSize` 4,096 by default (in the F1 block).
- **Tradeoffs:** evicted entries are re-read in a single query (F1).
- **Expected impact:** a bounded heap.
- **Removal Safety:** safe.
- **Reuse Scope:** `SqliteDictionaryIndex`.

### F9. RegExp built on every call
- **Category:** CPU
- **Severity:** Low
- **Impact:** every query
- **Evidence:** `DictionarySearch._compound` runs `lastIndexOf(RegExp(r'\s'))`, and `QueryPlanner._consonantOnly` runs `contains(RegExp(r'\s'))`.
- **Why inefficient:** the regex is rebuilt per call.
- **Fix:** hoist both to `static final _space`.
- **Tradeoffs:** none.
- **Expected impact:** small.
- **Removal Safety:** safe.
- **Reuse Scope:** local.

### F10. Dead code and duplication
- **Category:** Dead Code
- **Severity:** Low
- **Impact:** maintenance
- **Evidence:** a scan of public top-level symbols in `lugat_core/lib` and `lugatapp/lib` found no unreferenced symbols, only framework overrides. `dart analyze` is clean. After F3, `SqliteDictionaryIndex.keys()` is used only by `acceptance_test.dart`. Entry rows are read twice per displayed entry: `EntryFacts` in the core, then `EntryView` in the app (`arabic` and `latin_display` both times).
- **Why inefficient:** duplicate reads of the same row; a public method kept only for one test.
- **Fix:** keep `keys()`; it is public API used by a test. The duplicate read is listed under [DEEPER].
- **Tradeoffs:** none.
- **Expected impact:** none now.
- **Removal Safety:** removing `keys()` breaks `acceptance_test`, so do not remove it.
- **Reuse Scope:** none.

[QUICK WINS]
1. F1 (one batched query per lookup) and F8 (bounded cache): one file, `sqlite_index.dart`, the largest latency win.
2. F3 (`EXISTS` root checks): the same file; startup −72% and ~28 MB less memory.
3. F4 + F5 + F9: `skeleton.dart`, `dictionary_search.dart`, `search_keys.dart`, pure CPU with no behavior change.
4. F7 (view LRU): `dictionary.dart`, about 10 lines.

[DEEPER]
1. **Schema v2 (F2).** It touches the pipeline, the core reader, the app reader and the acceptance test, and needs a DB rebuild and re-bundle (`04_build_db.py`, then `05_bundle_db.py`). Ship it as one change.
2. **Search on a background isolate.** If phone profiling still shows jank after F1–F6, open a second read-only connection in a long-lived isolate. Send the query, return plain data and drop superseded results. `sqlite3` 3.x connections cannot cross isolates, so the isolate must open its own.
3. **Lazy result list.** Render tiles with `SliverList.builder`, so only visible tiles are built. The current `Column` inside `SliverFillRemaining` with `spaceBetween` pins the results to the bottom of short pages, which a sliver list cannot reproduce. It needs a design decision first (AGENTS.md: no UI design without the user's HTML).
4. **Precomputed columns.** `entries.turkish_senses INTEGER` and `entries.form_or_alt_of INTEGER` at build time would remove the per-entry `senses` subquery with `LIKE` and the `flag_sets` lookup from the hot path.
5. **One entry loader.** Build `EntryView` on top of the cached `EntryFacts`, so `arabic` and `latin_display` are read once.

[VALIDATION]
- **Benchmark:** `cd packages/lugat_core && fvm dart run tool/bench_search.dart ../../data/build/lugat.db` (the file is in [CODE]). It reports open time, RSS delta, the sweep total and p50/p95/p99/max over 5,315 cold queries, plus the 5 slowest. Run it before and after under `systemd-run --user --scope -p MemoryMax=3G`.
- **Before/after metrics:** see the table in [SUMMARY]. Intermediate steps (pass-2 totals):
  - baseline 3,851 ms;
  - + F4/F5 3,352 ms;
  - + F1 1,940 ms;
  - + F3 1,918 ms;
  - on the v2 DB 2,077–2,196 ms (the extra `flag_sets` subquery costs ~5%).
- **Phone profiling:**
  1. Run `fvm flutter run --profile` on the SM-N950F.
  2. In DevTools Performance, type `teevvü` and `İhti` letter by letter.
  3. Record UI-thread frame times, before and after.

  Apply the F6 `main.dart` change only if frames go over 16 ms.
- **DB checks:**
  - after `04_build_db.py`, `data/staging/build_db.log.json` must show `integrity_check: ok`, `foreign_key_violations: 0`, and `query_plan` using `PRIMARY KEY (kind=? AND key=?)`;
  - the file size is ~21.8 MB;
  - the per-table SHA-256 comparison against the v1 DB matched in this audit.
- **Correctness tests:**
  - `cd packages/lugat_core && fvm dart analyze && fvm dart test`: 231 passed;
  - `cd lugatapp && fvm flutter test`: 57 passed, `dictionary_test` included, run on the v2 DB;
  - `fvm flutter analyze`: only the 22 existing `deprecated_member_use` infos.

[CODE]

All blocks below were compiled and tested in a scratch copy of the repo. Apply the whole set, then rebuild and re-bundle the DB:
`tools/.venv/bin/python tools/pipeline/04_build_db.py && tools/.venv/bin/python tools/pipeline/05_bundle_db.py`.

#### `packages/lugat_core/lib/sqlite_index.dart` (F1, F2 (reader), F3, F8)

```dart
/// A [DictionaryIndex] over the SQLite DB built by `tools/pipeline/04_build_db.py`.
library;

import 'dart:collection';
import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import 'lugat_core.dart';

/// Reads match keys and entry facts from an open dictionary [Database].
class SqliteDictionaryIndex implements DictionaryIndex {
  /// The open dictionary DB; the caller owns and closes it.
  final Database db;

  /// Maximum number of entries whose facts are kept between queries.
  final int cacheSize;

  final Map<String, int> _kinds;
  final PreparedStatement _lookup;
  final PreparedStatement _entry;
  final PreparedStatement _exists;
  final LinkedHashMap<int, EntryFacts> _cache = LinkedHashMap();

  static const _facts = 'e.id, e.arabic, e.latin_display, '
      '(SELECT f.flags LIKE \'%"form_or_alt_of"%\' FROM flag_sets f '
      'WHERE f.id = e.flag_set) AS form_or_alt_of, '
      '(SELECT COUNT(*) FROM senses s WHERE s.entry_id = e.id '
      'AND s.tags NOT LIKE \'%"en-pivot"%\') AS senses, '
      '(SELECT json_group_array(text) FROM (SELECT text FROM latin_forms l '
      'WHERE l.entry_id = e.id ORDER BY l.ord)) AS forms';

  /// Prepares statements on [db]; keeps the facts of at most [cacheSize]
  /// entries.
  SqliteDictionaryIndex(this.db, {this.cacheSize = 4096})
      : _kinds = {
          for (final r in db.select('SELECT id, name FROM key_kinds'))
            r['name'] as String: r['id'] as int,
        },
        _lookup = db.prepare('SELECT $_facts FROM match_keys m '
            'JOIN entries e ON e.id = m.entry_id '
            'WHERE m.kind = ? AND m.key = ?'),
        _entry = db.prepare('SELECT $_facts FROM entries e WHERE e.id = ?'),
        _exists = db.prepare(
            'SELECT 1 FROM match_keys WHERE kind = ? AND key = ? LIMIT 1');

  /// Returns every distinct key of [kind], e.g. a stripper's root set.
  Set<String> keys(KeyKind kind) => {
        for (final r in db.select(
            'SELECT DISTINCT key FROM match_keys WHERE kind = ?',
            [_kinds[kind.id]]))
          r['key'] as String,
      };

  /// Whether [key] of [kind] is in the DB.
  bool contains(KeyKind kind, String key) =>
      _exists.select([_kinds[kind.id], key]).isNotEmpty;

  /// Creates a [DictionarySearch] whose strippers validate roots against
  /// this DB's [KeyKind.latinVoicing], [KeyKind.arabicRoot] and
  /// [KeyKind.latinSkeletonFull] keys, read with [contains].
  DictionarySearch search({int maxResults = 50}) => DictionarySearch(
        this,
        QueryPlanner(
          latinRootExists: (k) => contains(KeyKind.latinVoicing, k),
          arabicRootExists: (k) => contains(KeyKind.arabicRoot, k),
          latinSkeletonRootExists: (k) =>
              contains(KeyKind.latinSkeletonFull, k),
        ),
        maxResults: maxResults,
      );

  /// Returns the ids of entries under [key] of [kind], and caches their
  /// facts from the same query.
  @override
  Iterable<int> lookup(KeyKind kind, String key) => [
        for (final r in _lookup.select([_kinds[kind.id], key])) _remember(r).id,
      ];

  @override
  EntryFacts entry(int id) {
    final cached = _cache.remove(id);
    if (cached != null) return _cache[id] = cached;
    return _remember(_entry.select([id]).single);
  }

  EntryFacts _remember(Row r) {
    final id = r['id'] as int;
    final cached = _cache.remove(id);
    if (cached != null) return _cache[id] = cached;
    final display = r['latin_display'] as String?;
    final facts = EntryFacts(
      id: id,
      arabic: r['arabic'] as String?,
      latinDisplay: display,
      latinForms: {
        ...(jsonDecode(r['forms'] as String) as List).cast<String>(),
        if (display != null) display,
      }.toList(),
      senseCount: r['senses'] as int,
      formOrAltOf: r['form_or_alt_of'] == 1,
    );
    _cache[id] = facts;
    if (_cache.length > cacheSize) _cache.remove(_cache.keys.first);
    return facts;
  }

  /// Releases the prepared statements; does not close [db].
  void close() {
    _lookup.close();
    _entry.close();
    _exists.close();
  }
}
```

#### `packages/lugat_core/lib/src/skeleton.dart` (F4)

```dart
import 'arabic_normalizer.dart';
import 'latin_normalizer.dart';

const Set<int> _latinVowels = {
  0x61,
  0x65,
  0x131,
  0x69,
  0x6F,
  0x00F6,
  0x75,
  0x00FC
};

const Map<String, String> _leanDevoiced = {'b': 'p', 'd': 't', 'g': 'k'};

const Map<int, int> _arabicLeanMerged = {0x067E: 0x0628, 0x0686: 0x062C};

const Set<int> _arabicLeanDropped = {0x0627, 0x0648, 0x06CC, 0x0647, 0x0639};

/// A consonant skeleton pair: the full form and the reduced lean form.
class Skeleton {
  /// Skeleton that keeps v, y, h and maps ğ to g.
  final String full;

  /// Skeleton that drops v, y, h and ğ.
  final String lean;

  /// Creates a skeleton pair.
  const Skeleton(this.full, this.lean);

  @override
  bool operator ==(Object other) =>
      other is Skeleton && other.full == full && other.lean == lean;

  @override
  int get hashCode => Object.hash(full, lean);

  @override
  String toString() => 'Skeleton(full: $full, lean: $lean)';
}

/// Derives the consonant skeleton of Arabic-script text.
Skeleton arabicSkeleton(String s) {
  final letters = <int>[];
  for (final rune in normalizeArabicLoose(s).runes) {
    if (_isArabicLetter(rune)) letters.add(rune);
  }
  final full = <int>[];
  final lean = <int>[];
  for (final rune in letters) {
    if (rune == 0x0627) continue;
    full.add(rune);
    if (!_arabicLeanDropped.contains(rune)) {
      lean.add(_arabicLeanMerged[rune] ?? rune);
    }
  }
  return Skeleton(_collapse(full), _collapse(lean));
}

/// Derives the consonant skeleton of Latin transcription text.
Skeleton latinSkeleton(String s) {
  final full = <int>[];
  final lean = <int>[];
  for (final rune in latinAccentKey(s).runes) {
    if (_latinVowels.contains(rune)) continue;
    if (rune >= 0x30 && rune <= 0x39) continue;
    String mapped;
    switch (rune) {
      case 0x71:
        mapped = 'k';
      case 0x77:
        mapped = 'v';
      case 0x78:
        mapped = 'ks';
      case 0x00E7:
        mapped = 'c';
      case 0x011F:
        full.add(0x67);
        continue;
      default:
        mapped = String.fromCharCode(rune);
    }
    full.addAll(mapped.runes);
    if (mapped == 'v' || mapped == 'y' || mapped == 'h') continue;
    lean.addAll((_leanDevoiced[mapped] ?? mapped).runes);
  }
  return Skeleton(_collapse(full), _collapse(lean));
}

bool _isArabicLetter(int rune) =>
    (rune >= 0x0621 && rune <= 0x064A) || (rune >= 0x066E && rune <= 0x06FF);

String _collapse(List<int> runes) {
  final buffer = StringBuffer();
  int? previous;
  for (final rune in runes) {
    if (rune == previous) continue;
    buffer.writeCharCode(rune);
    previous = rune;
  }
  return buffer.toString();
}

const Map<String, String> _latinShapeFolds = {
  'ı': 'i',
  'ö': 'o',
  'ü': 'u',
  'q': 'k',
  'w': 'v',
  'x': 'ks',
  'ç': 'c',
};

const String _latinShapeFillers = 'aeiou';

const String _latinLeanShapeFillers = 'aeiouvyhğ';

/// Tests whether a spelling is written like a fixed query; built by
/// [latinShapeMatcher] and [arabicShapeMatcher].
typedef ShapeMatcher = bool Function(String spelling);

/// Whether the Latin [spelling] is written like the [query]: the query's
/// letters in the same order, with only vowels added between them, never
/// before its first or after its last letter.
///
/// Letters are compared with the full skeleton's folds (q as k, ç as c, ...)
/// and ASCII vowels, and a repeated letter counts once, so `klm` matches
/// `kalem` and `kilim` but not `kelime` or `aklâm`. With [lean], letters are
/// compared as the lean skeleton compares them (b as p, d as t, g as k) and
/// v, y, h and ğ may also be added.
bool latinSameShape(String query, String spelling, {bool lean = false}) =>
    latinShapeMatcher(query, lean: lean)(spelling);

/// Returns the [latinSameShape] test for [query], compiled once so it can be
/// run against many spellings.
ShapeMatcher latinShapeMatcher(String query, {bool lean = false}) {
  final pattern = _shapePattern(_latinShape(query, lean),
      lean ? _latinLeanShapeFillers : _latinShapeFillers);
  if (pattern == null) return _never;
  return (spelling) => pattern.hasMatch(_latinShape(spelling, lean));
}

/// Whether the Arabic-script [spelling] is written like the [query]: the
/// query's letters in the same order, with only alif added between them,
/// never before its first or after its last letter. A repeated letter counts
/// once. With [lean], letters are compared as the lean skeleton compares them
/// and every letter the lean skeleton drops may also be added.
bool arabicSameShape(String query, String spelling, {bool lean = false}) =>
    arabicShapeMatcher(query, lean: lean)(spelling);

/// Returns the [arabicSameShape] test for [query], compiled once so it can be
/// run against many spellings.
ShapeMatcher arabicShapeMatcher(String query, {bool lean = false}) {
  final pattern = _shapePattern(
    _arabicShape(query, lean),
    String.fromCharCodes(lean ? _arabicLeanDropped : const {0x0627}),
  );
  if (pattern == null) return _never;
  return (spelling) => pattern.hasMatch(_arabicShape(spelling, lean));
}

bool _never(String spelling) => false;

String _latinShape(String s, bool lean) {
  final runes = <int>[];
  for (final rune in latinAccentKey(s).runes) {
    if (rune >= 0x30 && rune <= 0x39) continue;
    final ch = String.fromCharCode(rune);
    var mapped = _latinShapeFolds[ch] ?? ch;
    if (lean) {
      mapped = _leanDevoiced[mapped] ?? mapped;
    } else if (mapped == 'ğ') {
      mapped = 'g';
    }
    runes.addAll(mapped.runes);
  }
  return _collapse(runes);
}

String _arabicShape(String s, bool lean) => _collapse([
      for (final rune in normalizeArabicLoose(s).runes)
        if (_isArabicLetter(rune))
          lean ? (_arabicLeanMerged[rune] ?? rune) : rune,
    ]);

RegExp? _shapePattern(String query, String fillers) {
  if (query.isEmpty) return null;
  final gap = '[$fillers]*';
  final pattern = [
    for (final rune in query.runes) RegExp.escape(String.fromCharCode(rune)),
  ].join(gap);
  return RegExp('^$pattern\$', unicode: true);
}
```

#### `packages/lugat_core/lib/src/dictionary_search.dart` (F4, F5, F9)

```dart
import 'arabic_normalizer.dart';
import 'latin_normalizer.dart';
import 'ottoman_form.dart';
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

  /// Same normalized key (voicing, ASCII, loose or root Arabic).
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

  /// Creates a result.
  const SearchResult(this.entries, this.group,
      {this.candidate, this.auxiliaryOttoman});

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

  static final RegExp _space = RegExp(r'\s');

  List<SearchResult> _compound(String text) {
    final split = text.lastIndexOf(_space);
    if (split <= 0) return const [];
    final head = text.substring(0, split).trim();
    final tail = text.substring(split + 1).trim();
    if (head.isEmpty || tail.isEmpty) return const [];
    String? auxiliary;
    for (final r in _searchWord(tail)) {
      if (r.group.index > MatchGroup.stripped.index) break;
      final forms = [
        for (final e in r.entries) ...e.latinForms.map(latinAccentKey),
      ];
      if (!forms.any(auxiliaryVerbs.contains)) continue;
      auxiliary = r.derivedOttoman ?? r.primary.arabic;
      if (auxiliary != null) break;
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
            candidate: r.candidate, auxiliaryOttoman: auxiliary),
    ];
  }

  List<SearchResult> _searchWord(String text) {
    final lookups = planner.plan(text);
    if (lookups.isEmpty) return const [];

    final arabicQuery = containsArabicScript(text);
    final queryKey =
        arabicQuery ? normalizeArabicLoose(text) : latinAccentKey(text);

    final lean =
        arabicQuery ? KeyKind.arabicSkeletonLean : KeyKind.latinSkeletonLean;
    ShapeMatcher? fullShape;
    final best = <int, _Hit>{};
    var strippedOrder = 0;
    var hasExact = false;
    for (final l in lookups) {
      if (l.kind == lean) continue;
      final order = l.source == MatchSource.stripped ? strippedOrder++ : 0;
      for (final id in index.lookup(l.kind, l.key)) {
        final facts = best[id]?.facts ?? index.entry(id);
        if (l.source == MatchSource.skeleton &&
            !_sameShape(
                facts,
                fullShape ??= _shapeMatcher(text, arabicQuery, lean: false),
                arabicQuery)) {
          continue;
        }
        var group = _group(l);
        if (l.source == MatchSource.exact) hasExact = true;
        if (group == MatchGroup.stripped &&
            hasExact &&
            _suffixLetters(l) == 1) {
          group = MatchGroup.strippedWeak;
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
```

#### `packages/lugat_core/lib/src/search_keys.dart` (F9)

```dart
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

  /// The id stored in the DB's `match_keys.kind` column.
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

  static final _vowel = RegExp('[aeıioöuü]');

  static final _space = RegExp(r'\s');

  static bool _consonantOnly(String text) =>
      !text.contains(_space) && !latinAccentKey(text).contains(_vowel);
}
```

#### `tools/pipeline/lugat_db.py` (F2 (schema v2))

```python
"""SQLite dictionary schema and builder shared by the production and HF prototype DB scripts."""
import json, collections, datetime, re, sqlite3, time
from pathlib import Path

SCHEMA_VERSION = 2

ARABIC_CHAR = re.compile('[\u0600-\u06ff\u0750-\u077f\ufb50-\ufdff\ufe70-\ufeff]')
ARABIC_LETTER = re.compile(
    '[\u0621-\u064a\u0671-\u06d3\u06fa-\u06ff\u0750-\u077f\ufb50-\ufdff\ufe70-\ufeff]')
LATIN_LETTER = re.compile('[A-Za-z\u00c0-\u024f]')
DIGIT = re.compile('[0-9\u0660-\u0669\u06f0-\u06f9]')


def is_broken_arabic(text):
    """True if an Arabic-script spelling carries a Latin letter, or a digit
    next to Arabic letters (`كلمh`, `استغاث١`). A digit-only numeral is kept."""
    return bool(LATIN_LETTER.search(text)) or bool(
        DIGIT.search(text) and ARABIC_LETTER.search(text))


def is_arabic_target(text):
    """True if a form-of/alt-of target is an Arabic-script word, not English text."""
    return bool(ARABIC_CHAR.search(text)) and not is_broken_arabic(text)


def broken_arabic_fields(entry):
    """Lists the Arabic-script fields of a merged entry that fail [is_broken_arabic]."""
    found = []
    if entry.get('arabic_script') and is_broken_arabic(entry['arabic_script']):
        found.append(('arabic_script', entry['arabic_script']))
    head = entry.get('headword') or ''
    if ARABIC_CHAR.search(head) and is_broken_arabic(head):
        found.append(('headword', head))
    for v in entry.get('arabic_vocalized') or []:
        if is_broken_arabic(v):
            found.append(('arabic_vocalized', v))
    for s in entry.get('senses') or []:
        for kind in ('form_of', 'alt_of'):
            for t in s.get(kind) or []:
                if t.get('word') and not is_arabic_target(t['word']):
                    found.append((kind, t['word']))
    return found


SCHEMA = """
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
CREATE TABLE flag_sets (id INTEGER PRIMARY KEY, flags TEXT NOT NULL UNIQUE);
CREATE TABLE entries (
  id INTEGER PRIMARY KEY,
  headword TEXT NOT NULL,
  arabic TEXT,
  latin_display TEXT,
  pos TEXT,
  etymology TEXT NOT NULL,
  flag_set INTEGER NOT NULL REFERENCES flag_sets(id)
);
CREATE TABLE latin_forms (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  text TEXT NOT NULL,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
CREATE TABLE arabic_vocalized (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  text TEXT NOT NULL,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
CREATE TABLE senses (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  glosses TEXT NOT NULL,
  tags TEXT NOT NULL,
  form_of TEXT,
  alt_of TEXT,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
CREATE TABLE sources (
  id INTEGER PRIMARY KEY,
  source TEXT NOT NULL,
  license TEXT NOT NULL,
  used_for TEXT
);
CREATE TABLE provenance (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  source_id INTEGER NOT NULL REFERENCES sources(id),
  source_lines TEXT,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
CREATE TABLE key_kinds (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);
CREATE TABLE match_keys (
  kind INTEGER NOT NULL REFERENCES key_kinds(id),
  key TEXT NOT NULL,
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  PRIMARY KEY (kind, key, entry_id)
) WITHOUT ROWID;
CREATE TABLE en_index (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  gloss TEXT NOT NULL,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
CREATE TABLE corpus_forms (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  form TEXT NOT NULL,
  count INTEGER NOT NULL,
  source TEXT NOT NULL,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
"""

LOOKUP = """
SELECT e.id, e.headword, e.latin_display, e.pos
FROM match_keys m JOIN entries e ON e.id = m.entry_id
WHERE m.kind = (SELECT id FROM key_kinds WHERE name = ?) AND m.key = ?
"""


def dumps(x):
    return json.dumps(x, ensure_ascii=False)


def read_jsonl(path):
    return [json.loads(l) for l in open(path, encoding='utf-8') if l.strip()]


class _Interned(dict):
    """Assigns ids 1, 2, ... to values in first-seen order."""

    def id(self, value):
        return self.setdefault(value, len(self) + 1)


def build(entries, keys, out, meta, sample_queries):
    """Writes entries and their lugat_core keys to a fresh SQLite file at out; returns a report dict."""
    assert len(entries) == len(keys), (len(entries), len(keys))
    out = Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    if out.exists():
        out.unlink()
    db = sqlite3.connect(out)
    db.executescript(SCHEMA)

    stats = collections.Counter()
    flag_sets, sources, kinds = _Interned(), _Interned(), _Interned()
    for name in sorted({kind for k in keys for t in k['texts'] for kind in t['keys']}):
        kinds.id(name)
    for i, (e, k) in enumerate(zip(entries, keys), 1):
        assert k['entry'] == i
        db.execute(
            'INSERT INTO entries VALUES (?,?,?,?,?,?,?)',
            (i, e['headword'], e['arabic_script'], e['latin_display'], e['pos'],
             dumps(e['etymology']), flag_sets.id(dumps(e['flags']))))
        for o, t in enumerate(e['latin']):
            db.execute('INSERT INTO latin_forms VALUES (?,?,?)', (i, o, t))
        for o, t in enumerate(e.get('arabic_vocalized') or []):
            db.execute('INSERT INTO arabic_vocalized VALUES (?,?,?)', (i, o, t))
        for o, s in enumerate(e['senses']):
            db.execute(
                'INSERT INTO senses VALUES (?,?,?,?,?,?)',
                (i, o, dumps(s['glosses']), dumps(s['tags'] + s['raw_tags']),
                 dumps(s['form_of']) if s['form_of'] else None,
                 dumps(s['alt_of']) if s['alt_of'] else None))
        for o, p in enumerate(e['provenance']):
            db.execute(
                'INSERT INTO provenance VALUES (?,?,?,?)',
                (i, o, sources.id((p['source'], p['license'], p.get('used_for'))),
                 p.get('source_lines')))
        for o, g in enumerate(e['en_index_glosses']):
            db.execute('INSERT INTO en_index VALUES (?,?,?)', (i, o, g))
        for o, f in enumerate(k.get('corpus_forms') or []):
            db.execute(
                'INSERT INTO corpus_forms VALUES (?,?,?,?,?)',
                (i, o, f['form'], f['count'], 'churro'))
            stats['corpus_form_rows'] += 1
        rows = {(kinds[kind], key, i)
                for t in k['texts'] for kind, key in t['keys'].items() if key}
        db.executemany('INSERT INTO match_keys VALUES (?,?,?)', sorted(rows))
        stats['match_key_rows'] += len(rows)
        if not rows:
            stats['entries_without_any_key'] += 1

    db.executemany('INSERT INTO flag_sets VALUES (?,?)',
                   [(n, flags) for flags, n in flag_sets.items()])
    db.executemany('INSERT INTO sources VALUES (?,?,?,?)',
                   [(n, *source) for source, n in sources.items()])
    db.executemany('INSERT INTO key_kinds VALUES (?,?)',
                   [(n, name) for name, n in kinds.items()])

    built_at = datetime.datetime.now(datetime.timezone.utc).isoformat()
    db.executemany('INSERT INTO meta VALUES (?,?)', [
        ('schema_version', str(SCHEMA_VERSION)),
        ('built_at', built_at),
        *sorted(meta.items()),
    ])
    db.commit()

    counts = {t: db.execute(f'SELECT COUNT(*) FROM {t}').fetchone()[0] for t in (
        'entries', 'flag_sets', 'latin_forms', 'arabic_vocalized', 'senses',
        'sources', 'provenance', 'key_kinds', 'match_keys', 'en_index',
        'corpus_forms')}
    per_kind = dict(db.execute(
        'SELECT k.name, COUNT(DISTINCT m.key) FROM match_keys m '
        'JOIN key_kinds k ON k.id = m.kind GROUP BY k.name').fetchall())
    integrity = db.execute('PRAGMA integrity_check').fetchone()[0]
    fk = db.execute('PRAGMA foreign_key_check').fetchall()
    db.execute('VACUUM')
    db.close()

    ro = sqlite3.connect(f'file:{out}?mode=ro', uri=True)
    plan = [r[3] for r in ro.execute('EXPLAIN QUERY PLAN ' + LOOKUP, sample_queries[0])]
    samples = []
    for kind, key in sample_queries:
        reps = 200
        hits = []
        t0 = time.perf_counter()
        for _ in range(reps):
            hits = ro.execute(LOOKUP, (kind, key)).fetchall()
        ms = (time.perf_counter() - t0) / reps * 1000
        samples.append({
            'kind': kind, 'key': key, 'hits': len(hits), 'avg_ms': round(ms, 4),
            'first_hits': [[r[1], r[2], r[3]] for r in hits[:8]],
        })
    ro.close()

    return {
        'run_at': built_at,
        'size_bytes': out.stat().st_size,
        'schema_version': SCHEMA_VERSION,
        'integrity_check': integrity,
        'foreign_key_violations': len(fk),
        'table_rows': counts,
        'distinct_keys_per_kind': per_kind,
        'counts': dict(stats),
        'query_plan': plan,
        'sample_queries': samples,
    }
```

#### `packages/lugat_core/test/acceptance_test.dart` (F2 (raw query on schema v2))

```dart
import 'dart:io';

import 'package:lugat_core/lugat_core.dart';
import 'package:lugat_core/sqlite_index.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

const _dbPath = '../../data/build/lugat.db';

class _Hit {
  final int id;
  final String headword;
  final String? latin;
  final MatchSource source;

  _Hit(this.id, this.headword, this.latin, this.source);
}

void main() {
  final skip = File(_dbPath).existsSync()
      ? false
      : 'missing $_dbPath; run tools/pipeline/04_build_db.py';
  late Database db;
  late QueryPlanner planner;

  setUpAll(() {
    if (skip != false) return;
    db = sqlite3.open(_dbPath, mode: OpenMode.readOnly);
    final index = SqliteDictionaryIndex(db);
    final latinRoots = index.keys(KeyKind.latinVoicing);
    final arabicRoots = index.keys(KeyKind.arabicRoot);
    index.close();
    planner = QueryPlanner(
      latinRootExists: latinRoots.contains,
      arabicRootExists: arabicRoots.contains,
    );
  });

  tearDownAll(() {
    if (skip == false) db.close();
  });

  List<_Hit> search(String query) {
    final hits = <int, _Hit>{};
    for (final l in planner.plan(query)) {
      final rows = db.select(
        'SELECT e.id, e.headword, e.latin_display FROM match_keys m '
        'JOIN entries e ON e.id = m.entry_id '
        'JOIN key_kinds k ON k.id = m.kind '
        'WHERE k.name = ? AND m.key = ? ORDER BY e.id',
        [l.kind.id, l.key],
      );
      for (final r in rows) {
        final id = r['id'] as int;
        hits.putIfAbsent(
          id,
          () => _Hit(id, r['headword'] as String, r['latin_display'] as String?,
              l.source),
        );
      }
    }
    return hits.values.toList();
  }

  MatchSource? sourceOf(List<_Hit> hits, String latin) {
    for (final h in hits) {
      if (h.latin == latin) return h.source;
    }
    return null;
  }

  Set<String?> latins(List<_Hit> hits) => {for (final h in hits) h.latin};

  group('real DB', skip: skip, () {
    test('klm finds kalem, kelam, kilim and kelime by skeleton', () {
      final hits = search('klm');
      expect(latins(hits), containsAll(['kalem', 'kelam', 'kilim', 'kelime']));
      for (final w in ['kalem', 'kelam', 'kilim', 'kelime']) {
        expect(sourceOf(hits, w), MatchSource.skeleton, reason: w);
      }
    });

    test('ktb finds kitâb by skeleton', () {
      expect(sourceOf(search('ktb'), 'kitâb'), MatchSource.skeleton);
    });

    test('kalem is an exact match', () {
      expect(sourceOf(search('kalem'), 'kalem'), MatchSource.exact);
    });

    test('kalemden and kalemlerimizden strip to kalem', () {
      expect(sourceOf(search('kalemden'), 'kalem'), MatchSource.stripped);
      expect(
          sourceOf(search('kalemlerimizden'), 'kalem'), MatchSource.stripped);
    });

    test('kitabı strips to both kitâb entries', () {
      final hits = search('kitabı');
      final kitab = hits.where((h) => h.latin == 'kitâb').toList();
      expect(kitab.map((h) => h.headword), containsAll(['کتاب', 'كتاب']));
      expect(kitab.every((h) => h.source == MatchSource.stripped), isTrue);
    });

    test('modern kitap finds kitâb through the voicing key', () {
      expect(sourceOf(search('kitap'), 'kitâb'), MatchSource.exact);
    });

    test('ASCII cuzdan finds cüzdan', () {
      expect(sourceOf(search('cuzdan'), 'cüzdan'), MatchSource.exact);
    });

    test('ağzı strips to ağız', () {
      expect(sourceOf(search('ağzı'), 'ağız'), MatchSource.stripped);
    });

    test('yazdım strips to the infinitive yazmak', () {
      expect(sourceOf(search('yazdım'), 'yazmak'), MatchSource.stripped);
    });

    test('Arabic قلم is exact and قلمدن strips to it', () {
      expect(sourceOf(search('قلم'), 'kalem'), MatchSource.exact);
      expect(sourceOf(search('قلمدن'), 'kalem'), MatchSource.stripped);
    });

    test('Arabic spelling variants of kitâb return the same entries', () {
      const variants = ['كتاب', 'کتاب', 'ﻛﺘﺎﺏ', 'كِتَابٌ', ' کتاب '];
      final expected = {
        for (final h in search(variants.first))
          if (h.source == MatchSource.exact) h.id,
      };
      expect(expected, hasLength(greaterThanOrEqualTo(2)));
      for (final v in variants) {
        final got = {
          for (final h in search(v))
            if (h.source == MatchSource.exact) h.id,
        };
        expect(got, expected, reason: v);
      }
    });
  });

  group('QueryPlanner without a DB', () {
    final empty = QueryPlanner(
      latinRootExists: (_) => false,
      arabicRootExists: (_) => false,
    );

    test('blank or punctuation-only queries plan no lookups', () {
      expect(empty.plan(''), isEmpty);
      expect(empty.plan('   '), isEmpty);
      expect(empty.plan("'-"), isEmpty);
    });

    test('lookups are exact, then stripped, then skeleton, without repeats',
        () {
      final plan = QueryPlanner(
        latinRootExists: (k) => k == 'kalem',
        arabicRootExists: (_) => false,
      ).plan('kalemden');
      final order = plan.map((l) => l.source.index).toList();
      expect(order, orderedEquals([...order]..sort()));
      expect(plan.where((l) => l.source == MatchSource.stripped).single.key,
          'kalem');
      final pairs = plan.map((l) => '${l.kind.id}:${l.key}').toList();
      expect(pairs.toSet(), hasLength(pairs.length));
    });

    test('index keys and query keys agree for every kind', () {
      for (final text in ['kitâb', 'كتاب']) {
        final keys = indexKeys(text);
        final planned = {
          for (final l in empty.plan(text))
            if (l.kind != KeyKind.arabicCorpus) l.kind: l.key,
        };
        expect(planned, keys, reason: text);
      }
    });

    test('the corpus kind is planned for Arabic queries only', () {
      expect(
        empty.plan('كتاب').where((l) => l.kind == KeyKind.arabicCorpus),
        hasLength(1),
      );
      expect(
        empty.plan('kitâb').where((l) => l.kind == KeyKind.arabicCorpus),
        isEmpty,
      );
    });
  });
}
```

#### `lugatapp/lib/data/dictionary.dart` (F2 (reader), F7)

```dart
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:lugat_core/lugat_core.dart';
import 'package:lugat_core/sqlite_index.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

/// One sense of an entry, as displayed.
class SenseView {
  /// Turkish glosses of the sense.
  final List<String> glosses;

  /// Headwords this sense refers to as a form or alternative of.
  final List<String> seeAlso;

  /// Source tags of the sense, e.g. `en-pivot`.
  final List<String> tags;

  /// Creates a sense view.
  const SenseView(this.glosses, this.seeAlso, {this.tags = const []});

  /// Tag of senses whose Turkish glosses were mapped from English glosses
  /// through the Wiktionary translation tables.
  static const String pivotTag = 'en-pivot';

  /// Whether the Turkish glosses were mapped through the translation tables
  /// and still need human verification.
  bool get isPivotMeaning => glosses.isNotEmpty && tags.contains(pivotTag);

  /// The displayed text: glosses, then `(bkz. …)`; a sense with only a
  /// reference reads `bkz. …`.
  String get text {
    final see = seeAlso.join(', ');
    if (glosses.isEmpty) return see.isEmpty ? '' : 'bkz. $see';
    return [glosses.join('; '), if (see.isNotEmpty) '(bkz. $see)'].join(' ');
  }
}

/// One source attribution of an entry.
class SourceView {
  /// Source name.
  final String source;

  /// Source license.
  final String license;

  /// Creates a source view.
  const SourceView(this.source, this.license);
}

/// Everything shown for one dictionary entry.
class EntryView {
  /// Entry id.
  final int id;

  /// Arabic-script spelling, if any.
  final String? arabic;

  /// Vocalized Arabic spellings the source gave in place of a transliteration.
  final List<String> arabicVocalized;

  /// Displayed Latin spelling, if any.
  final String? latin;

  /// Word class code from the source, e.g. `noun`.
  final String? pos;

  /// Etymology labels from the source, e.g. `Arapça`.
  final List<String> etymology;

  /// Turkish senses; empty when the entry has no Turkish meaning.
  final List<SenseView> senses;

  /// Source attributions.
  final List<SourceView> sources;

  /// Creates an entry view.
  const EntryView({
    required this.id,
    required this.arabic,
    required this.arabicVocalized,
    required this.latin,
    required this.pos,
    required this.etymology,
    required this.senses,
    required this.sources,
  });
}

/// One ranked result: merged entries and how they matched.
class ResultView {
  /// How the best entry matched the query.
  final MatchGroup group;

  /// Merged entries, best first.
  final List<EntryView> entries;

  /// The query's Ottoman spelling when a stripped root was found.
  final String? derivedOttoman;

  /// Creates a result view.
  const ResultView(this.group, this.entries, {this.derivedOttoman});
}

/// Dictionary lookups used by the UI.
abstract interface class Dictionary {
  /// Returns ranked results for [query].
  List<ResultView> search(String query);
}

/// A [Dictionary] backed by the bundled SQLite DB.
class SqliteDictionary implements Dictionary {
  static const _dbAsset = 'assets/db/lugat.db';
  static const _versionAsset = 'assets/db/lugat.db.version';

  final Database _db;
  final SqliteDictionaryIndex _index;
  final DictionarySearch _search;
  final PreparedStatement _entry;
  final PreparedStatement _senses;
  final PreparedStatement _vocalized;
  final PreparedStatement _sources;
  final LinkedHashMap<int, EntryView> _views = LinkedHashMap();

  /// Maximum number of entry views kept between queries.
  static const int viewCacheSize = 512;

  /// Wraps an open dictionary [db]; closing this dictionary closes [db].
  factory SqliteDictionary(Database db) {
    final index = SqliteDictionaryIndex(db);
    return SqliteDictionary._(db, index, index.search());
  }

  SqliteDictionary._(this._db, this._index, this._search)
    : _entry = _db.prepare(
        'SELECT arabic, latin_display, pos, etymology FROM entries WHERE id = ?',
      ),
      _senses = _db.prepare(
        'SELECT glosses, tags, form_of, alt_of FROM senses '
        'WHERE entry_id = ? ORDER BY ord',
      ),
      _vocalized = _db.prepare(
        'SELECT text FROM arabic_vocalized WHERE entry_id = ? ORDER BY ord',
      ),
      _sources = _db.prepare(
        'SELECT s.source, s.license FROM provenance p '
        'JOIN sources s ON s.id = p.source_id '
        'WHERE p.entry_id = ? ORDER BY p.ord',
      );

  /// Copies the bundled DB to app storage when missing or outdated, then
  /// opens it read-only.
  static Future<SqliteDictionary> open() async {
    final dir = await getApplicationSupportDirectory();
    final dbFile = File('${dir.path}/lugat.db');
    final versionFile = File('${dir.path}/lugat.db.version');
    final bundled = await rootBundle.loadString(_versionAsset);
    final current = await versionFile.exists()
        ? await versionFile.readAsString()
        : null;
    if (!await dbFile.exists() || current != bundled) {
      final data = await rootBundle.load(_dbAsset);
      final tmp = File('${dbFile.path}.tmp');
      await tmp.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      await tmp.rename(dbFile.path);
      await versionFile.writeAsString(bundled, flush: true);
    }
    return SqliteDictionary(sqlite3.open(dbFile.path, mode: OpenMode.readOnly));
  }

  @override
  List<ResultView> search(String query) => [
    for (final r in _search.search(query))
      ResultView(r.group, [
        for (final e in r.entries) _view(e.id),
      ], derivedOttoman: _display(r.derivedOttoman)),
  ];

  EntryView _view(int id) {
    final cached = _views.remove(id);
    if (cached != null) return _views[id] = cached;
    final view = _load(id);
    _views[id] = view;
    if (_views.length > viewCacheSize) _views.remove(_views.keys.first);
    return view;
  }

  EntryView _load(int id) {
    final e = _entry.select([id]).single;
    return EntryView(
      id: id,
      arabic: _display(e['arabic'] as String?),
      arabicVocalized: [
        for (final r in _vocalized.select([id]))
          ottomanDisplay(r['text'] as String),
      ],
      latin: e['latin_display'] as String?,
      pos: e['pos'] as String?,
      etymology: _strings(e['etymology'] as String?),
      senses: [
        for (final s in _senses.select([id]))
          SenseView(
            [
              for (final g in _strings(s['glosses'] as String?))
                ottomanDisplay(g),
            ],
            [
              for (final w in [
                ..._words(s['form_of'] as String?),
                ..._words(s['alt_of'] as String?),
              ])
                ottomanDisplay(w),
            ],
            tags: _strings(s['tags'] as String?),
          ),
      ],
      sources: [
        for (final s in _sources.select([id]))
          SourceView(s['source'] as String, s['license'] as String),
      ],
    );
  }

  static String? _display(String? text) =>
      text == null ? null : ottomanDisplay(text);

  static List<String> _strings(String? json) =>
      json == null ? const [] : (jsonDecode(json) as List).cast<String>();

  static List<String> _words(String? json) {
    if (json == null) return const [];
    return [
      for (final x in jsonDecode(json) as List)
        if (x is Map && x['word'] is String) x['word'] as String,
    ];
  }

  /// Releases statements and closes the DB.
  void close() {
    for (final s in [_entry, _senses, _vocalized, _sources]) {
      s.close();
    }
    _index.close();
    _db.close();
  }
}
```

#### `lugatapp/lib/ui/search_screen.dart` (F6)

```dart
import 'dart:async';

import 'package:flutter/material.dart';

import '../data/dictionary.dart';
import 'components/entry_header.dart';
import 'components/ottoman_text_style.dart';
import 'components/search_bar.dart';
import 'debug_mode.dart';
import 'labels.dart';
import 'licenses_screen.dart';
import 'theme/tokens.dart';

/// Unstyled search screen for testing the dictionary.
class SearchScreen extends StatefulWidget {
  /// The searched dictionary.
  final Dictionary dictionary;

  /// How long typing must pause before a live search runs; zero searches on
  /// every change. Submitting always searches at once.
  final Duration liveSearchDelay;

  /// Creates the search screen.
  const SearchScreen({
    super.key,
    required this.dictionary,
    this.liveSearchDelay = Duration.zero,
  });

  /// App bar title.
  static const String title = 'LÜGÂT';

  /// Shown in the middle of the screen while the search field is empty.
  static const String prompt = 'Kelime ara (kalem, klm, قلم)';

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _query = '';
  bool _fieldEmpty = true;
  List<ResultView> _results = const [];
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  Timer? _liveSearch;

  /// Minimum trimmed length for searching while typing, as in the HTML.
  static const int _liveMinLength = 2;

  @override
  void dispose() {
    _liveSearch?.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _searchEntry(EntryView entry) {
    final term = entry.latin ?? entry.arabic;
    if (term == null) return;
    _controller.value = TextEditingValue(
      text: term,
      selection: TextSelection.collapsed(offset: term.length),
    );
    FocusScope.of(context).unfocus();
    setState(() => _fieldEmpty = false);
    _search(term);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _search(String text) {
    _liveSearch?.cancel();
    final query = text.trim();
    if (query.isEmpty) return;
    setState(() {
      _query = query;
      _results = widget.dictionary.search(query);
    });
  }

  void _onChanged(String text) {
    _liveSearch?.cancel();
    final query = text.trim();
    if (query.isEmpty) {
      setState(() {
        _fieldEmpty = true;
        _query = '';
        _results = const [];
      });
      return;
    }
    if (_fieldEmpty) setState(() => _fieldEmpty = false);
    if (query.length < _liveMinLength) return;
    final delay = widget.liveSearchDelay;
    if (delay == Duration.zero) return _search(text);
    _liveSearch = Timer(delay, () => _search(text));
  }

  @override
  Widget build(BuildContext context) {
    final c = LugatColors.of(context);
    final rest = _results.skip(1).toList();
    final EntryHeaderData? header = _results.isNotEmpty
        ? EntryHeaderData.fromResult(_results.first, query: _query)
        : _query.isNotEmpty
        ? EntryHeaderData.notFound(_query)
        : null;
    final headerName = _results.isNotEmpty
        ? 'EntryHeader · ${_results.first.group.name}'
        : 'EntryHeader · notFound';
    const padding = EdgeInsets.fromLTRB(
      LugatSpacing.pageMargin,
      LugatSpacing.gutterXl,
      LugatSpacing.pageMargin,
      LugatSpacing.gutterXl,
    );
    final Widget page;
    if (_fieldEmpty) {
      page = Center(
        child: DebugTag(
          name: 'Prompt',
          child: Text(
            SearchScreen.prompt,
            textAlign: TextAlign.center,
            style: LugatType.bodyLg.copyWith(
              color: c.explanation,
              fontFamilyFallback: const [LugatFonts.ottoman],
            ),
          ),
        ),
      );
    } else {
      page = Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            DebugTag(
              name: headerName,
              child: EntryHeader(data: header),
            ),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: LugatSpacing.gutterXl),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, r) in rest.indexed)
                  DebugTag(
                    name: 'ResultTile ${i + 2} · ${r.group.name}',
                    child: _ResultTile(r, onEntryTap: _searchEntry),
                  ),
              ],
            ),
          ],
        ],
      );
    }
    final titleStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
      color: c.primary,
      fontWeight: FontWeight.w700,
      fontVariations: const [FontVariation('wght', 700)],
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverAppBar(
                    floating: true,
                    centerTitle: true,
                    title: DebugTag(
                      name: 'AppBar.title',
                      child: Text(SearchScreen.title, style: titleStyle),
                    ),
                    actions: [
                      DebugTag(
                        name: 'AppBar.licenses',
                        child: IconButton(
                          tooltip: 'Lisanslar',
                          icon: const Icon(Icons.info_outline),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const LicensesScreen(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: LugatSpacing.maxContentWidth,
                            ),
                            child: Padding(padding: padding, child: page),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: LugatSpacing.maxContentWidth,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    LugatSpacing.pageMargin,
                    LugatSpacing.gutterSm,
                    LugatSpacing.pageMargin,
                    LugatSpacing.gutterSm + LugatSpacing.gutterLg,
                  ),
                  child: LugatSearchBar(
                    controller: _controller,
                    onChanged: _onChanged,
                    onSubmitted: _search,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  final ResultView result;
  final ValueChanged<EntryView> onEntryTap;

  const _ResultTile(this.result, {required this.onEntryTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        for (final e in result.entries)
          DebugTag(
            name: 'Entry #${e.id}',
            child: InkWell(
              onTap: e.latin == null && e.arabic == null
                  ? null
                  : () => onEntryTap(e),
              child: _EntryBlock(e),
            ),
          ),
      ],
    );
  }
}

class _EntryBlock extends StatelessWidget {
  final EntryView entry;

  const _EntryBlock(this.entry);

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final etymology = e.etymology.isEmpty ? missing : e.etymology.join(', ');
    final arabicStyle = ottomanTextStyle(
      context,
      const TextStyle(fontSize: 24),
    );
    final vocalizedStyle = ottomanTextStyle(
      context,
      const TextStyle(fontSize: 20),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          e.arabic ?? missing,
          textDirection: TextDirection.rtl,
          style: arabicStyle,
        ),
        for (final v in e.arabicVocalized)
          Text(v, textDirection: TextDirection.rtl, style: vocalizedStyle),
        Text(e.latin ?? '$missing (çevrilemedi)'),
        Text('$etymology • ${posLabel(e.pos)}'),
        for (final (i, s) in e.senses.indexed) Text('${i + 1}. ${s.text}'),
        if (e.senses.any((s) => s.isPivotMeaning))
          const Text(EntryHeaderData.pivotNote),
        if (e.sources.isNotEmpty)
          DebugTag(name: 'Entry.sources', child: _Sources(e.sources)),
      ],
    );
  }
}

class _Sources extends StatelessWidget {
  final List<SourceView> sources;

  const _Sources(this.sources);

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: const Text('Kaynaklar'),
      dense: true,
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      shape: const Border(),
      collapsedShape: const Border(),
      expandedAlignment: Alignment.centerLeft,
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final s in sources) Text('${s.source} · ${s.license}')],
    );
  }
}
```

#### `lugatapp/lib/main.dart` (F6 (apply only after phone profiling))

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/dictionary.dart';
import 'data/settings.dart';
import 'ui/debug_mode.dart';
import 'ui/search_screen.dart';
import 'ui/theme/app_theme.dart';
import 'ui/settings_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final (name, dir) in const [
      ('Noto Naskh Arabic', 'noto_naskh_arabic'),
      ('Crimson Pro', 'crimson_pro'),
      ('Commissioner', 'commissioner'),
      ('Amiri', 'amiri'),
      ('Aref Ruqaa', 'aref_ruqaa'),
      ('Noto Nastaliq Urdu', 'noto_nastaliq_urdu'),
      ('Lugat Sülüs', 'lugat_sulus'),
    ]) {
      final ofl = await rootBundle.loadString('assets/fonts/$dir/OFL.txt');
      yield LicenseEntryWithLineBreaks([name], ofl);
    }
    for (final (name, dir) in const [
      ('Aref Ruqaa', 'aref_ruqaa'),
      ('Lugat Sülüs', 'lugat_sulus'),
    ]) {
      final log = await rootBundle.loadString('assets/fonts/$dir/FONTLOG.txt');
      yield LicenseEntryWithLineBreaks([name], log);
    }
  });
  runApp(LugatApp(settings: await AppSettings.load()));
}

/// The app root: opens the dictionary, then shows the search screen.
class LugatApp extends StatefulWidget {
  /// The saved user settings.
  final AppSettings settings;

  /// Creates the app with the saved [settings].
  const LugatApp({super.key, required this.settings});

  @override
  State<LugatApp> createState() => _LugatAppState();
}

class _LugatAppState extends State<LugatApp> {
  final Future<SqliteDictionary> _dictionary = SqliteDictionary.open();
  final ValueNotifier<bool> _debugMode = ValueNotifier(false);

  @override
  void dispose() {
    _debugMode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DebugMode(
      notifier: _debugMode,
      child: SettingsScope(
        notifier: widget.settings,
        child: ListenableBuilder(
          listenable: widget.settings,
          builder: (context, _) => _app(widget.settings.themeMode),
        ),
      ),
    );
  }

  Widget _app(ThemeMode mode) {
    return MaterialApp(
      title: 'Lügat',
      theme: lugatTheme(Brightness.light),
      darkTheme: lugatTheme(Brightness.dark),
      themeMode: mode,
      debugShowCheckedModeBanner: false,
      home: FutureBuilder<SqliteDictionary>(
        future: _dictionary,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Scaffold(body: Text('Sözlük açılamadı: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Scaffold(
              body: Center(child: Text('Sözlük hazırlanıyor…')),
            );
          }
          return SearchScreen(
            dictionary: snapshot.data!,
            liveSearchDelay: const Duration(milliseconds: 120),
          );
        },
      ),
    );
  }
}
```

#### `packages/lugat_core/tool/bench_search.dart` ([VALIDATION] benchmark (new file))

```dart
import 'dart:io';

import 'package:lugat_core/lugat_core.dart';
import 'package:lugat_core/sqlite_index.dart';
import 'package:sqlite3/sqlite3.dart';

/// Times cold searches for every prefix (2+ letters) of a sample of
/// headwords, as typed one letter at a time.
///
/// Usage: `fvm dart run tool/bench_search.dart ../../data/build/lugat.db`
void main(List<String> args) {
  final path = args.isEmpty ? '../../data/build/lugat.db' : args.first;
  final rss = ProcessInfo.currentRss;
  final open = Stopwatch()..start();
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  final planner = SqliteDictionaryIndex(db).search().planner;
  open.stop();
  stdout.writeln('open: ${open.elapsedMilliseconds} ms, '
      'rss +${((ProcessInfo.currentRss - rss) / 1048576).toStringAsFixed(1)} MB');

  final samples = [
    for (final r in db.select('SELECT latin_display AS w FROM entries '
        'WHERE latin_display IS NOT NULL AND id % 97 = 0'))
      r['w'] as String,
    for (final r in db.select(
        'SELECT arabic AS w FROM entries WHERE arabic IS NOT NULL AND id % 197 = 0'))
      r['w'] as String,
  ];
  final queries = <String>{
    for (final w in samples)
      for (var n = 2; n <= w.runes.length; n++)
        String.fromCharCodes(w.runes.take(n)),
  };

  for (var pass = 1; pass <= 2; pass++) {
    final times = <(double, String)>[];
    final total = Stopwatch()..start();
    for (final q in queries) {
      final index = SqliteDictionaryIndex(db);
      final search = DictionarySearch(index, planner);
      final t = Stopwatch()..start();
      search.search(q);
      times.add((t.elapsedMicroseconds / 1000, q));
      index.close();
    }
    times.sort((a, b) => a.$1.compareTo(b.$1));
    String p(double x) =>
        times[((times.length - 1) * x).round()].$1.toStringAsFixed(2);
    stdout.writeln('pass $pass: ${times.length} queries, '
        'total ${total.elapsedMilliseconds} ms, p50 ${p(.5)}, p95 ${p(.95)}, '
        'p99 ${p(.99)}, max ${p(1)} ms');
    if (pass == 2) {
      for (final (ms, q) in times.reversed.take(5)) {
        stdout.writeln('  ${ms.toStringAsFixed(1)} ms  $q');
      }
    }
  }
  db.close();
}
```
