/// A [DictionaryIndex] over the SQLite DB built by `tools/pipeline/04_build_db.py`.
library;

import 'dart:collection';
import 'dart:convert';

import 'package:sqlite3/common.dart';

import 'lugat_core.dart';

/// Reads match keys and entry facts from an open dictionary [CommonDatabase].
class SqliteDictionaryIndex implements DictionaryIndex {
  /// The open dictionary DB; the caller owns and closes it.
  final CommonDatabase db;

  /// Maximum number of entries whose facts are kept between queries.
  final int cacheSize;

  /// The bit of each key kind in `match_keys.kinds`.
  final Map<String, int> _kindBits;
  final CommonPreparedStatement _lookup;
  final CommonPreparedStatement _entry;
  final CommonPreparedStatement _exists;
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
      : _kindBits = {
          for (final r in db.select('SELECT id, name FROM key_kinds'))
            r['name'] as String: 1 << (r['id'] as int),
        },
        _lookup = db.prepare('SELECT $_facts FROM match_keys m '
            'JOIN entries e ON e.id = m.entry_id '
            'WHERE m.key = ? AND m.kinds & ? ORDER BY m.entry_id'),
        _entry = db.prepare('SELECT $_facts FROM entries e WHERE e.id = ?'),
        _exists = db.prepare(
            'SELECT 1 FROM match_keys WHERE key = ? AND kinds & ? LIMIT 1');

  /// Returns every distinct key of [kind], e.g. a stripper's root set.
  Set<String> keys(KeyKind kind) => {
        for (final r in db.select(
            'SELECT DISTINCT key FROM match_keys WHERE kinds & ?',
            [_kindBits[kind.id]]))
          r['key'] as String,
      };

  /// Whether [key] of [kind] is in the DB.
  bool contains(KeyKind kind, String key) =>
      _exists.select([key, _kindBits[kind.id]]).isNotEmpty;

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
        for (final r in _lookup.select([key, _kindBits[kind.id]]))
          _remember(r).id,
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
