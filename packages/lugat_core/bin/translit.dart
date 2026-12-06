import 'dart:io';

import 'package:lugat_core/lugat_core.dart';
import 'package:lugat_core/sqlite_index.dart';
import 'package:sqlite3/sqlite3.dart';

/// Prints each sentence written in the other script, with the spellings
/// offered for every word.
///
/// Usage: `fvm dart run bin/translit.dart [--db <path>] <sentence>...`.
void main(List<String> args) {
  var dbPath = '../../data/build/lugat.db';
  final sentences = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--db' && i + 1 < args.length) {
      dbPath = args[++i];
    } else {
      sentences.add(args[i]);
    }
  }
  if (sentences.isEmpty || !File(dbPath).existsSync()) {
    stderr.writeln('usage: translit.dart [--db <path>] <sentence>...');
    exit(64);
  }
  final db = sqlite3.open(dbPath, mode: OpenMode.readOnly);
  final index = SqliteDictionaryIndex(db);
  final transliterator = SentenceTransliterator(index.search());
  for (final s in sentences) {
    final t = transliterator.transliterate(s);
    final text = t.toOttoman ? ottomanDisplay(t.text) : t.text;
    stdout.writeln('$s\n  → $text');
    for (final w in t.tokens.where((w) => w.isWord)) {
      final options = [
        for (final (i, o) in w.options.indexed)
          !t.toOttoman
              ? o
              : i < w.readings.length && w.readings[i] != null
                  ? '${ottomanDisplay(o)} (${w.readings[i]})'
                  : ottomanDisplay(o),
      ].join(' | ');
      stdout.writeln('    ${w.source}: ${w.found ? options : '(bulunamadı)'}');
    }
  }
  index.close();
  db.close();
}
