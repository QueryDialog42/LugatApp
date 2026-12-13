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
        'JOIN key_kinds k ON m.kinds & (1 << k.id) '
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
