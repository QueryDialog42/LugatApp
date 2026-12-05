/// A [DictionaryIndex] over the SQLite DB built by `tools/pipeline/04_build_db.py`.
library;

import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import 'lugat_core.dart';

/// Reads match keys and entry facts from an open dictionary [Database].
class SqliteDictionaryIndex implements DictionaryIndex {
  /// The open dictionary DB; the caller owns and closes it.
  final Database db;

  final PreparedStatement _lookup;
  final PreparedStatement _entry;
  final PreparedStatement _latinForms;
  final Map<int, EntryFacts> _cache = {};

  /// Prepares statements on [db].
  SqliteDictionaryIndex(this.db)
      : _lookup = db.prepare(
            'SELECT entry_id FROM match_keys WHERE kind = ? AND key = ?'),
        _entry = db.prepare('SELECT e.arabic, e.latin_display, e.flags, '
            '(SELECT COUNT(*) FROM senses s WHERE s.entry_id = e.id '
            'AND s.tags NOT LIKE \'%"en-pivot"%\') AS senses '
            'FROM entries e WHERE e.id = ?'),
        _latinForms = db.prepare(
            'SELECT text FROM latin_forms WHERE entry_id = ? ORDER BY ord');

  /// Returns every distinct key of [kind], e.g. a stripper's root set.
  Set<String> keys(KeyKind kind) => {
        for (final r in db.select(
            'SELECT DISTINCT key FROM match_keys WHERE kind = ?', [kind.id]))
          r['key'] as String,
      };

  /// Creates a [DictionarySearch] whose strippers validate roots against
  /// this DB's [KeyKind.latinVoicing] and [KeyKind.arabicRoot] keys.
  DictionarySearch search({int maxResults = 50}) {
    final latin = keys(KeyKind.latinVoicing);
    final arabic = keys(KeyKind.arabicRoot);
    final skeletons = keys(KeyKind.latinSkeletonFull);
    return DictionarySearch(
      this,
      QueryPlanner(
        latinRootExists: latin.contains,
        arabicRootExists: arabic.contains,
        latinSkeletonRootExists: skeletons.contains,
      ),
      maxResults: maxResults,
    );
  }

  @override
  Iterable<int> lookup(KeyKind kind, String key) => [
        for (final r in _lookup.select([kind.id, key])) r['entry_id'] as int,
      ];

  @override
  EntryFacts entry(int id) => _cache.putIfAbsent(id, () {
        final r = _entry.select([id]).single;
        final display = r['latin_display'] as String?;
        final flags = (jsonDecode(r['flags'] as String) as List).cast<String>();
        return EntryFacts(
          id: id,
          arabic: r['arabic'] as String?,
          latinDisplay: display,
          latinForms: {
            for (final f in _latinForms.select([id])) f['text'] as String,
            if (display != null) display,
          }.toList(),
          senseCount: r['senses'] as int,
          formOrAltOf: flags.contains('form_or_alt_of'),
        );
      });

  /// Releases the prepared statements; does not close [db].
  void close() {
    _lookup.close();
    _entry.close();
    _latinForms.close();
  }
}
