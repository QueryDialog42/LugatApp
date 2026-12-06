import 'dart:convert';
import 'dart:io';

import 'package:lugat_core/dictionary_view.dart';
import 'package:lugat_helper/lugat_helper.dart';
import 'package:sqlite3/sqlite3.dart';

/// Answers the GNOME Shell extension's JSON lines on stdin, one JSON line per
/// request on stdout, until stdin closes.
///
/// Usage: `lugat_helper --db <path to lugat.db>`.
Future<void> main(List<String> args) async {
  final at = args.indexOf('--db');
  final dbPath = at >= 0 && at + 1 < args.length ? args[at + 1] : null;
  if (dbPath == null || !File(dbPath).existsSync()) {
    stderr.writeln('usage: lugat_helper --db <path to lugat.db>');
    exit(64);
  }
  final dictionary = SqliteDictionary(
    sqlite3.open(dbPath, mode: OpenMode.readOnly),
  );
  final protocol = HelperProtocol(dictionary);
  stdout.writeln(jsonEncode(HelperProtocol.ready));
  await for (final line
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.trim().isEmpty) continue;
    Object? request;
    try {
      request = jsonDecode(line);
    } on FormatException catch (e) {
      stdout
          .writeln(jsonEncode({'id': null, 'error': 'bad JSON: ${e.message}'}));
      continue;
    }
    stdout.writeln(jsonEncode(protocol.handle(request)));
  }
  dictionary.close();
}
