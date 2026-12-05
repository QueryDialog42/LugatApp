import 'dart:io';

import 'package:lugat_core/lugat_core.dart';

class Token {
  final String form;
  final String lemma;
  final String upos;
  final String feats;
  final String arabic;

  Token(this.form, this.lemma, this.upos, this.feats, this.arabic);
}

String arKey(String s) => normalizeArabicLoose(s).replaceAll(' ', '');

void main(List<String> args) {
  final tokens = <Token>[];
  for (final path in args) {
    for (final line in File(path).readAsLinesSync()) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final c = line.split('\t');
      if (c.length != 10 || c[0].contains('-') || c[0].contains('.')) continue;
      final ar = arKey(c[9].split('|').firstWhere(
          (x) => RegExp('[\u0600-\u06FF]').hasMatch(x),
          orElse: () => ''));
      if (ar.isEmpty || ar == '_' || !RegExp('[؀-ۿ]').hasMatch(ar)) {
        continue;
      }
      tokens.add(Token(c[1], c[2], c[3], c[5], ar));
    }
  }
  final roots = <String, Map<String, int>>{};
  final verbStems = <String, Map<String, int>>{};
  for (final t in tokens) {
    final f = latinAccentKey(t.form);
    final l = latinAccentKey(t.lemma);
    if (t.upos != 'VERB' && f == l) {
      (roots[l] ??= {}).update(t.arabic, (v) => v + 1, ifAbsent: () => 1);
    }
    if (t.upos == 'VERB' && (f == '${l}mak' || f == '${l}mek')) {
      for (final inf in ['مق', 'مک']) {
        if (t.arabic.endsWith(inf) && t.arabic.length > inf.length) {
          final stem = t.arabic.substring(0, t.arabic.length - inf.length);
          (verbStems[l] ??= {}).update(stem, (v) => v + 1, ifAbsent: () => 1);
        }
      }
    }
  }
  String? best(Map<String, int>? m) => m == null
      ? null
      : (m.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .first
          .key;

  final nominal = <String, int>{};
  final verbal = <String, int>{};
  final examples = <String, String>{};
  var inflected = 0, withRoot = 0, prefixMatch = 0;
  for (final t in tokens) {
    final l = latinAccentKey(t.lemma);
    if (latinAccentKey(t.form) == l) continue;
    inflected++;
    final isVerb = t.upos == 'VERB';
    final root = isVerb ? best(verbStems[l]) : best(roots[l]);
    if (root == null) continue;
    withRoot++;
    if (!t.arabic.startsWith(root) || t.arabic == root) continue;
    prefixMatch++;
    final suffix = t.arabic.substring(root.length);
    (isVerb ? verbal : nominal).update(suffix, (v) => v + 1, ifAbsent: () => 1);
    examples.putIfAbsent('${isVerb ? 'V' : 'N'}$suffix',
        () => '${t.form} (${t.lemma}) ${t.feats}');
  }
  stdout.writeln('tokens with arabic: ${tokens.length}');
  stdout.writeln('nominal roots with arabic spelling: ${roots.length}, '
      'verb stems: ${verbStems.length}');
  stdout.writeln('inflected tokens: $inflected, with known root: $withRoot, '
      'root is arabic prefix: $prefixMatch');
  for (final (name, map) in [('NOMINAL', nominal), ('VERBAL', verbal)]) {
    stdout.writeln('== $name suffixes (top 70)');
    final sorted = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in sorted.take(70)) {
      final ex = examples['${name[0]}${e.key}'];
      stdout.writeln('${e.value}\t${e.key}\t$ex');
    }
  }
}
