import 'dart:io';

import 'package:lugat_core/lugat_core.dart';

class Token {
  final String form;
  final String lemma;
  final String upos;
  final String arabic;

  Token(this.form, this.lemma, this.upos, this.arabic);
}

final RegExp _arabicLetter = RegExp('[\u0600-\u06FF]');
final RegExp _nonArabic = RegExp('[^\u0600-\u06FF]');

List<Token> readConllu(List<String> paths) {
  final out = <Token>[];
  for (final path in paths) {
    for (final line in File(path).readAsLinesSync()) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final c = line.split('\t');
      if (c.length != 10 || c[0].contains('-') || c[0].contains('.')) continue;
      final misc =
          c[9].split('|').firstWhere(_arabicLetter.hasMatch, orElse: () => '');
      out.add(Token(
          c[1],
          c[2],
          c[3],
          _arabicLetter.hasMatch(misc)
              ? arabicRootKey(misc).replaceAll(_nonArabic, '')
              : ''));
    }
  }
  return out;
}

const Set<String> _scored = {'NOUN', 'ADJ', 'VERB', 'PROPN', 'ADV'};

String _inf(String stem) {
  for (var i = stem.length - 1; i >= 0; i--) {
    if ('aıou'.contains(stem[i])) return '${stem}mak';
    if ('eiöü'.contains(stem[i])) return '${stem}mek';
  }
  return '${stem}mek';
}

class Score {
  int total = 0, any = 0, first = 0, candidates = 0, empty = 0;
  final misses = <String, int>{};

  void add(List<StripCandidate> result, String expected, String label) {
    total++;
    candidates += result.length;
    if (result.isEmpty) empty++;
    if (result.any((c) => c.root == expected)) {
      any++;
      if (result.first.root == expected) first++;
    } else {
      misses.update(label, (v) => v + 1, ifAbsent: () => 1);
    }
  }

  String pct(int n) =>
      total == 0 ? '-' : '${(100 * n / total).toStringAsFixed(1)}%';

  void report(String name) {
    stdout.writeln('$name: $total inflected tokens; root found ${pct(any)}, '
        'ranked first ${pct(first)}, no candidate ${pct(empty)}, '
        'avg candidates ${(candidates / (total == 0 ? 1 : total)).toStringAsFixed(2)}');
    final top = misses.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    stdout.writeln(
        '  top misses: ${top.take(25).map((e) => '${e.key}×${e.value}').join(', ')}');
  }
}

void evalLatin(String name, List<Token> tokens) {
  final keys = <String>{};
  for (final t in tokens) {
    if (!_scored.contains(t.upos)) continue;
    final l = latinAccentKey(t.lemma);
    keys.add(latinVoicingKey(t.upos == 'VERB' ? _inf(l) : l));
  }
  final stripper = LatinSuffixStripper(keys.contains);
  final score = Score();
  for (final t in tokens) {
    if (!_scored.contains(t.upos)) continue;
    final l = latinAccentKey(t.lemma);
    if (latinAccentKey(t.form) == l || l.isEmpty) continue;
    final expected = latinVoicingKey(t.upos == 'VERB' ? _inf(l) : l);
    if (latinVoicingKey(t.form) == expected) continue;
    score.add(stripper.analyze(t.form), expected, '${t.form}→${t.lemma}');
  }
  score.report(name);
}

void evalArabic(String name, List<Token> tokens) {
  final roots = <String, Map<String, int>>{};
  void vote(String lemma, String key) =>
      (roots[lemma] ??= {}).update(key, (v) => v + 1, ifAbsent: () => 1);
  for (final t in tokens) {
    if (t.arabic.isEmpty || !_scored.contains(t.upos)) continue;
    final f = latinAccentKey(t.form);
    final l = latinAccentKey(t.lemma);
    if (t.upos != 'VERB' && f == l) vote(l, t.arabic);
    if (t.upos == 'VERB' && f == _inf(l)) vote('$l#v', t.arabic);
  }
  String best(Map<String, int> m) =>
      (m.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .first
          .key;
  final rootOf = {for (final e in roots.entries) e.key: best(e.value)};
  final stripper = ArabicSuffixStripper(rootOf.values.toSet().contains);
  final score = Score();
  for (final t in tokens) {
    if (t.arabic.isEmpty || !_scored.contains(t.upos)) continue;
    final l = latinAccentKey(t.lemma);
    if (latinAccentKey(t.form) == l) continue;
    final expected = rootOf[t.upos == 'VERB' ? '$l#v' : l];
    if (expected == null || expected == t.arabic) continue;
    score.add(stripper.analyze(t.arabic), expected, '${t.arabic}→$expected');
  }
  stdout.writeln('arabic roots known from the corpus: ${rootOf.length}');
  score.report(name);
}

void main(List<String> args) {
  final boun = readConllu(args.where((p) => p.contains('boun')).toList());
  final dudu = readConllu(args.where((p) => p.contains('dudu')).toList());
  evalLatin('Latin BOUN', boun);
  evalLatin('Latin DUDU', dudu);
  evalArabic('Arabic BOUN', boun);
}
