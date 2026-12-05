import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lugat_core/lugat_core.dart';
import 'package:lugatapp/data/dictionary.dart';
import 'package:sqlite3/sqlite3.dart';

const _dbPath = '../data/build/lugat.db';

void main() {
  final skip = File(_dbPath).existsSync()
      ? false
      : 'missing $_dbPath; run tools/pipeline/04_build_db.py';
  late SqliteDictionary dictionary;

  setUpAll(() {
    if (skip != false) return;
    dictionary = SqliteDictionary(
      sqlite3.open(_dbPath, mode: OpenMode.readOnly),
    );
  });

  tearDownAll(() {
    if (skip == false) dictionary.close();
  });

  group('SqliteDictionary on the real DB', skip: skip, () {
    test('klm lists kalem first, with no Turkish meaning', () {
      final first = dictionary.search('klm').first;
      expect(first.group, MatchGroup.skeletonCompatible);
      expect(first.entries.single.latin, 'kalem');
      expect(first.entries.single.arabic, 'قلم');
      expect(first.entries.single.senses, isEmpty);
      expect(
        first.entries.single.sources.single.source,
        startsWith('en.wiktionary.org'),
      );
    });

    test('kitabı gives one merged kitâb result with Turkish senses', () {
      final kitab = dictionary
          .search('kitabı')
          .firstWhere((r) => r.entries.first.latin == 'kitâb');
      expect(kitab.group, MatchGroup.strippedWeak);
      expect(kitab.entries, hasLength(2));
      expect(kitab.entries.every((e) => e.latin == 'kitâb'), isTrue);
      expect(kitab.entries.expand((e) => e.senses), isNotEmpty);
      expect(kitab.entries.first.pos, 'noun');
    });

    test('entries without a transliteration keep vocalized Arabic', () {
      final hits = dictionary.search('وكيل');
      final vekil = hits
          .expand((r) => r.entries)
          .firstWhere((e) => e.arabicVocalized.isNotEmpty);
      expect(vekil.latin, isNull);
      expect(vekil.arabicVocalized, contains('وَكِيل'));
    });

    test('a query with no match returns nothing', () {
      expect(dictionary.search('vvvv'), isEmpty);
    });
  });
}
