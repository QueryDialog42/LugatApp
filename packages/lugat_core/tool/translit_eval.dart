import 'dart:io';

import 'package:lugat_core/lugat_core.dart';
import 'package:lugat_core/sqlite_index.dart';
import 'package:sqlite3/sqlite3.dart';

/// Measures word transliteration against the parallel Latin and Arabic
/// spellings of a UD treebank (test and reference use only).
///
/// Usage: `fvm dart run tool/translit_eval.dart [--db <path>] [--churro]
/// <file.conllu>...`. With `--churro`, the options of each Ottoman word are
/// also re-ranked by the CHURRO counts in `corpus_forms`, and both rankings
/// are reported.
void main(List<String> args) {
  var dbPath = '../../data/build/lugat.db';
  var churro = false;
  final paths = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--db' && i + 1 < args.length) {
      dbPath = args[++i];
    } else if (args[i] == '--churro') {
      churro = true;
    } else {
      paths.add(args[i]);
    }
  }
  final pairs = _readPairs(paths);
  final db = sqlite3.open(dbPath, mode: OpenMode.readOnly);
  final index = SqliteDictionaryIndex(db);
  final t = SentenceTransliterator(index.search());
  stdout.writeln('${pairs.length} word tokens with both spellings');

  final toOttoman = _Score('Latin → Ottoman');
  final toLatin = _Score('Ottoman → Latin');
  final toLatinChurro = _Score('Ottoman → Latin, CHURRO re-rank');
  final counts = churro ? _ChurroCounts(db) : null;
  final ottomanCache = <String, List<SpellingOption>>{};
  final latinCache = <String, List<SpellingOption>>{};
  for (final (latin, arabic) in pairs) {
    final o = ottomanCache[latin] ??= t.spell(latin, toOttoman: true);
    toOttoman.add(
        latin, arabic, o, (s) => arabicRootKey(s) == arabicRootKey(arabic));
    if (_izafet.hasMatch(latin)) continue;
    final input = arabic.replaceAll(' ', '');
    final l = latinCache[input] ??= t.spell(input, toOttoman: false);
    bool latinMatch(String s) => latinAccentKey(s) == latinAccentKey(latin);
    toLatin.add(input, latin, l, latinMatch);
    if (counts != null) {
      toLatinChurro.add(input, latin, counts.rerank(input, l), latinMatch);
    }
  }
  toOttoman.report();
  toLatin.report();
  if (counts != null) toLatinChurro.report();
  index.close();
  db.close();
}

final RegExp _izafet = RegExp(r'-y?[ıiuüIİUÜ]$', unicode: true);

List<(String, String)> _readPairs(List<String> paths) {
  final arabicLetter = RegExp('[؀-ۿ]');
  final latinLetter = RegExp(r'\p{L}', unicode: true);
  final out = <(String, String)>[];
  for (final path in paths) {
    for (final line in File(path).readAsLinesSync()) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final c = line.split('\t');
      if (c.length != 10 || c[0].contains('-') || c[0].contains('.')) continue;
      if (c[3] == 'PUNCT' || !latinLetter.hasMatch(c[1])) continue;
      final arabic = c[9]
          .split('|')
          .firstWhere(arabicLetter.hasMatch, orElse: () => '')
          .replaceFirst(RegExp(r'^TokenRange=\d+:\d+'), '')
          .trim();
      if (arabic.isEmpty || arabicLetter.hasMatch(c[1])) continue;
      out.add((c[1], arabic));
    }
  }
  return out;
}

class _Score {
  final String name;
  int total = 0, found = 0, first = 0, any = 0;
  final ranking = <String, List<String>>{};
  final spelling = <String, List<String>>{};

  _Score(this.name);

  void add(String input, String expected, List<SpellingOption> options,
      bool Function(String) matches) {
    total++;
    if (options.isEmpty) return;
    found++;
    final hit = options.indexWhere((o) => matches(o.text));
    if (hit == 0) {
      first++;
      any++;
      return;
    }
    final example = '$input → ${options.first.text} (want $expected)';
    if (hit > 0) {
      any++;
      (ranking[_rules(options.first)] ??= []).add(example);
    } else {
      (spelling[_rules(options.first)] ??= []).add(example);
    }
  }

  static String _rules(SpellingOption o) {
    final c = o.result.candidate;
    if (c == null || c.rules.isEmpty) return 'root';
    return c.rules.join('+');
  }

  String _pct(int n) =>
      '${(100 * n / (total == 0 ? 1 : total)).toStringAsFixed(1)}%';

  void report() {
    stdout.writeln('\n## $name: $total tokens');
    stdout.writeln('found ${_pct(found)}, first right ${_pct(first)}, '
        'right among options ${_pct(any)}');
    _top('right spelling offered but not first', ranking);
    _top('right spelling not offered', spelling);
  }

  void _top(String title, Map<String, List<String>> groups) {
    final sorted = groups.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    final n = groups.values.fold<int>(0, (s, v) => s + v.length);
    stdout.writeln('### $title: $n, by rules of the first option');
    for (final g in sorted.take(15)) {
      final examples = {...g.value}.take(4).join('; ');
      stdout.writeln('  ${g.key} ×${g.value.length}: $examples');
    }
  }
}

class _ChurroCounts {
  final Map<int, Map<String, int>> _forms = {};

  _ChurroCounts(Database db) {
    for (final r
        in db.select('SELECT entry_id, form, count FROM corpus_forms')) {
      (_forms[r['entry_id'] as int] ??= {}).update(
          arabicRootKey(r['form'] as String), (v) => v + (r['count'] as int),
          ifAbsent: () => r['count'] as int);
    }
  }

  int _count(SpellingOption o, String key) {
    var n = 0;
    for (final e in o.result.entries) {
      n += _forms[e.id]?[key] ?? 0;
    }
    return n;
  }

  List<SpellingOption> rerank(String input, List<SpellingOption> options) {
    final key = arabicRootKey(input);
    final indexed = options.indexed.toList()
      ..sort((a, b) {
        final byCount = _count(b.$2, key).compareTo(_count(a.$2, key));
        return byCount != 0 ? byCount : a.$1.compareTo(b.$1);
      });
    return [for (final (_, o) in indexed) o];
  }
}
