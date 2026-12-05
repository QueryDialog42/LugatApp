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
