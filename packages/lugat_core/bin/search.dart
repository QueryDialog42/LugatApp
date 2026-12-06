import 'dart:io';

import 'package:lugat_core/sqlite_index.dart';
import 'package:sqlite3/sqlite3.dart';

/// Prints ranked, merged results for each query from the dictionary DB.
///
/// Usage: `fvm dart run bin/search.dart [--db <path>] <query>...`.
void main(List<String> args) {
  var dbPath = '../../data/build/lugat.db';
  final queries = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--db' && i + 1 < args.length) {
      dbPath = args[++i];
    } else {
      queries.add(args[i]);
    }
  }
  if (queries.isEmpty || !File(dbPath).existsSync()) {
    stderr.writeln('usage: search.dart [--db <path>] <query>...');
    exit(64);
  }
  final db = sqlite3.open(dbPath, mode: OpenMode.readOnly);
  final index = SqliteDictionaryIndex(db);
  final search = index.search();
  for (final q in queries) {
    final watch = Stopwatch()..start();
    final results = search.search(q);
    watch.stop();
    stdout.writeln('$q: ${results.length} results, '
        '${watch.elapsedMicroseconds / 1000} ms');
    for (final r in results) {
      final e = r.primary;
      final ids = r.entries.map((x) => '#${x.id}').join(',');
      stdout.writeln('  ${r.group.name.padRight(18)} '
          '${e.latinDisplay ?? '—'}  ${e.arabic ?? '—'}  '
          'senses=${r.entries.fold<int>(0, (n, x) => n + x.senseCount)}  '
          '$ids'
          '${r.derivedOttoman == null ? '' : '  → ${r.derivedOttoman}'}'
          '${r.derivedLatin == null ? '' : '  / ${r.derivedLatin}'}');
    }
  }
  index.close();
  db.close();
}
