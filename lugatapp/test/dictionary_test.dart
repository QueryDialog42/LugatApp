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

    test('EN-only entries carry senses mapped through translation tables', () {
      final mervarid = dictionary
          .search('mervarid')
          .expand((r) => r.entries)
          .firstWhere((e) => e.arabic == 'مروارید');
      expect(mervarid.senses.single.glosses, ['inci']);
      expect(mervarid.senses.single.isPivotMeaning, isTrue);
      expect(
        mervarid.sources.map((s) => s.source),
        contains(startsWith('tr.wiktionary.org translation tables')),
      );
    });

    test('form-of EN-only entries refer to their headword only', () {
      final men = dictionary
          .search('من')
          .expand((r) => r.entries)
          .firstWhere((e) => e.latin == 'men');
      expect(men.senses.single.glosses, isEmpty);
      expect(men.senses.single.seeAlso, ['بن']);
      expect(men.senses.single.isPivotMeaning, isFalse);
      expect(men.senses.single.text, 'bkz. بن');
    });

    test('no Arabic spelling carries a stray Latin letter', () {
      final results = dictionary.search('kelime');
      expect(results.first.entries.first.arabic, 'كلمه');
      final spellings = results
          .expand((r) => r.entries)
          .map((e) => e.arabic ?? '');
      expect(spellings, everyElement(isNot(matches(RegExp('[A-Za-z]')))));
    });

    test('bkz. links never show English text', () {
      final sel = dictionary
          .search('sel')
          .expand((r) => r.entries)
          .firstWhere((e) => e.arabic == 'سل' && e.senses.isNotEmpty);
      expect(sel.senses.single.seeAlso, ['سیل']);
      final ezafe = dictionary
          .search('ـی')
          .expand((r) => r.entries)
          .where((e) => e.arabic == 'ـی');
      expect(ezafe.expand((e) => e.senses), isEmpty);
    });

    test('a word-final kef is shown as the Arabic kaf', () {
      final semek = dictionary
          .search('semek')
          .expand((r) => r.entries)
          .firstWhere((e) => e.latin == 'semek');
      expect(semek.arabic, 'سمك');
    });

    test('entries without a transliteration keep vocalized Arabic', () {
      final hits = dictionary.search('وكيل');
      final vekil = hits
          .expand((r) => r.entries)
          .firstWhere((e) => e.arabicVocalized.isNotEmpty);
      expect(vekil.latin, isNull);
      expect(vekil.arabicVocalized, contains('وَكِيل'));
    });

    test('a sentence is written in Ottoman and back, spelling only', () {
      final ottoman = dictionary.transliterate('Kitabı buraya bırakmıştım.');
      expect(ottoman.toOttoman, isTrue);
      expect(
        ottoman.words.map((w) => w.options.firstOrNull ?? w.source).join(),
        'كتابی بورایه براقمشدم.',
      );
      final latin = dictionary.transliterate('كتابى براقمشدم.');
      expect(latin.toOttoman, isFalse);
      expect(
        latin.words.map((w) => w.options.firstOrNull ?? w.source).join(),
        'Kitâbî bırakmıştım.',
      );
      expect(latin.words.first.options, contains('kitâbı'));
    });

    test('an Arabic article construction is written in both scripts', () {
      String best(SentenceView v) =>
          v.words.map((w) => w.options.firstOrNull ?? w.source).join();
      final ottoman = dictionary.transliterate("Sahibü'l-Hayrât ve'l-hasenât.");
      expect(best(ottoman), 'صاحب الخيرات والحسنات.');
      expect(
        ottoman.words.map((w) => w.source).join(),
        "Sahibü'l-Hayrât ve'l-hasenât.",
      );
      final latin = dictionary.transliterate('صاحب الخيرات والحسنات.');
      expect(best(latin), "sahibü'l-Hayrât ve'l-hasenât.");
    });

    test('each Ottoman option carries its Latin reading', () {
      final ben = dictionary.transliterate('Ben').words.single;
      expect(ben.readings, hasLength(ben.options.length));
      expect(ben.readingOf(0), 'ben');
      expect(ben.readings, contains('beñ'));
      final gidiyor = dictionary.transliterate('gidiyor').words.single;
      expect(gidiyor.readingOf(0), 'gidiyor');
      final latin = dictionary.transliterate('كتابى').words.single;
      expect(latin.readings, everyElement(isNull));
    });

    test('a transliterated word-final kef is shown as the Arabic kaf', () {
      final pek = dictionary.transliterate('pek').words.single;
      expect(pek.options.first, endsWith('ك'));
      expect(pek.options.first, isNot(contains('ک')));
    });

    test('a kâf-ı nûnî is shown as a kef, with its ڭ spelling next', () {
      final word = dictionary.transliterate('kalemin').words.single;
      expect(word.options.first, isNot(contains('ڭ')));
      final i = word.options.indexWhere(hasKafINuni);
      expect(i, greaterThan(0), reason: '${word.options}');
      expect(word.options[i - 1], ottomanDisplay(word.options[i]));
      expect(word.readingOf(i), word.readingOf(i - 1));
      expect(word.readings, hasLength(word.options.length));
    });

    test('a maddah above a vav is not shown, nor offered as a spelling', () {
      final word = dictionary.transliterate('kokulu').words.single;
      expect(word.options, isNotEmpty);
      expect(word.options, everyElement(isNot(contains('\u0653'))));
      expect(word.options.toSet(), hasLength(word.options.length));
      final koku = dictionary
          .search('koku')
          .expand((r) => r.entries)
          .where((e) => e.arabic != null);
      expect(
        koku.map((e) => e.arabic),
        everyElement(isNot(contains('\u0653'))),
      );
    });

    test('a word cut off inside a suffix awaits it; nonsense does not', () {
      for (final q in ['yapd', 'yapdıkl', 'kitapl', 'bırakmışt', 'یاپیو']) {
        expect(dictionary.search(q), isEmpty, reason: q);
        expect(dictionary.awaitsSuffix(q), isTrue, reason: q);
      }
      for (final q in ['yapdx', 'kalemx', 'qwerty', 'yapdddd']) {
        expect(dictionary.awaitsSuffix(q), isFalse, reason: q);
      }
    });

    test('a query with no match returns nothing', () {
      expect(dictionary.search('vvvv'), isEmpty);
    });
  });
}
