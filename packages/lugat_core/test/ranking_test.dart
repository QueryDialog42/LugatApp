import 'dart:io';

import 'package:lugat_core/lugat_core.dart';
import 'package:lugat_core/sqlite_index.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

const _dbPath = '../../data/build/lugat.db';

class _MemoryIndex implements DictionaryIndex {
  final Map<int, EntryFacts> entries = {};
  final Map<String, List<int>> keys = {};

  void add(EntryFacts e) {
    entries[e.id] = e;
    for (final text in {...e.latinForms, if (e.arabic != null) e.arabic!}) {
      for (final k in indexKeys(text).entries) {
        keys.putIfAbsent('${k.key.id}:${k.value}', () => []).add(e.id);
      }
    }
  }

  @override
  Iterable<int> lookup(KeyKind kind, String key) =>
      keys['${kind.id}:$key'] ?? const [];

  @override
  EntryFacts entry(int id) => entries[id]!;
}

EntryFacts _e(int id, String latin,
        {String? arabic, int senses = 1, bool formOf = false}) =>
    EntryFacts(
      id: id,
      arabic: arabic,
      latinDisplay: latin,
      latinForms: [latin],
      senseCount: senses,
      formOrAltOf: formOf,
    );

void main() {
  group('ranking rules on a small index', () {
    DictionarySearch searchOver(List<EntryFacts> entries) {
      final index = _MemoryIndex();
      entries.forEach(index.add);
      final latin = <String>{
        for (final e in entries)
          for (final f in e.latinForms) latinVoicingKey(f),
      };
      return DictionarySearch(
        index,
        QueryPlanner(
            latinRootExists: latin.contains, arabicRootExists: (_) => false),
      );
    }

    List<String?> latins(List<SearchResult> rs) =>
        [for (final r in rs) r.primary.latinDisplay];

    test('closer length beats a Turkish meaning', () {
      final s = searchOver([
        _e(1, 'kitâb', senses: 2),
        _e(2, 'kutb', senses: 0),
      ]);
      expect(latins(s.search('ktb')), ['kutb', 'kitâb']);
    });

    test('a Turkish meaning beats no meaning at equal length', () {
      final s = searchOver([_e(1, 'kalem', senses: 0), _e(2, 'kilim')]);
      expect(latins(s.search('klm')), ['kilim', 'kalem']);
    });

    test('seni is always the Turkish word (user rule)', () {
      final s = searchOver([
        _e(1, "Senî'", arabic: 'سنیع', senses: 0),
        _e(2, 'seni', arabic: 'سنی', senses: 0, formOf: true),
        _e(3, 'su’âl', arabic: 'سؤال'),
      ]);
      for (final q in ['seni', 'Seni', 'senî']) {
        expect(latins(s.search(q)), ['seni'], reason: q);
      }
      expect(latins(s.search("senî'")), contains("Senî'"));
      expect(latins(s.search('sual')), ['su’âl']);
    });

    test('a pronoun takes a pronominal n before its case ending', () {
      final s = searchOver([
        _e(1, 'o', arabic: 'او'),
        _e(2, 'Önü', arabic: 'اوڭی', senses: 0),
        _e(3, 'on', arabic: 'اون'),
        _e(4, 'bû', arabic: 'بو'),
        _e(5, "Bû'", arabic: 'بوع', senses: 0),
      ]);
      for (final (q, spelling) in [
        ('onu', 'اونی'),
        ('Onu', 'اونی'),
        ('onun', 'اونڭ'),
        ('onda', 'اونده'),
        ('ondan', 'اوندن'),
      ]) {
        final r = s.search(q).first;
        expect(r.primary.latinDisplay, 'o', reason: q);
        expect(r.derivedOttoman, spelling, reason: q);
      }
      expect(latins(s.search('bunu')).first, 'bû');
      expect(latins(s.search('önü')).first, 'Önü');
    });

    test('skeleton hits must be written like the query', () {
      final s = searchOver([
        _e(1, 'kalem'),
        _e(2, 'kelime'),
        _e(3, 'kalemi'),
        _e(4, 'aklâm'),
        _e(5, 'kilim'),
      ]);
      expect(latins(s.search('klm')), ['kalem', 'kilim']);
      expect(latins(s.search('klmi')), ['kalemi']);
      expect(latins(s.search('kalm')), ['kalem']);
      expect(latins(s.search('kalem')), ['kalem']);
    });

    test('forms of other words come after headwords', () {
      final s = searchOver([_e(1, 'kalem', formOf: true), _e(2, 'kilim')]);
      expect(latins(s.search('klm')), ['kilim', 'kalem']);
    });

    test('typed vowels must match', () {
      final s = searchOver([_e(1, 'kilim'), _e(2, 'kelam')]);
      final rs = s.search('kelâm');
      expect(latins(rs), ['kelam']);
      expect(rs.single.group, MatchGroup.exactSpelling);
    });

    test('Arabic skeleton hits may only add alif between letters', () {
      final s = searchOver([
        _e(1, 'kitâb', arabic: 'کتاب'),
        _e(2, 'kalemen', arabic: 'قلما'),
        _e(3, 'aklâm', arabic: 'اقلام'),
        _e(4, 'kalem', arabic: 'قلم'),
      ]);
      expect(latins(s.search('كتب')), ['kitâb']);
      expect(latins(s.search('قلم')), ['kalem']);
    });

    test('same Latin and loose Arabic merge; different Arabic does not', () {
      final s = searchOver([
        _e(1, 'kitâb', arabic: 'کتاب'),
        _e(2, 'kitâb', arabic: 'كتاب', senses: 2),
        _e(3, 'kitâb', arabic: 'کتب'),
      ]);
      final rs = s.search('kitâb');
      expect(rs, hasLength(2));
      expect(rs.first.entries.map((e) => e.id), [2, 1]);
      expect(rs.last.entries.map((e) => e.id), [3]);
    });

    test('results are capped', () {
      final s = DictionarySearch(
        (_MemoryIndex()
          ..add(_e(1, 'kalem'))
          ..add(_e(2, 'kilim'))
          ..add(_e(3, 'kelam'))),
        QueryPlanner(
            latinRootExists: (_) => false, arabicRootExists: (_) => false),
        maxResults: 2,
      );
      expect(s.search('klm'), hasLength(2));
    });

    test('blank queries return nothing', () {
      expect(searchOver([_e(1, 'kalem')]).search('  '), isEmpty);
    });
  });

  final skip = File(_dbPath).existsSync()
      ? false
      : 'missing $_dbPath; run tools/pipeline/04_build_db.py';
  late Database db;
  late SqliteDictionaryIndex index;
  late DictionarySearch search;

  setUpAll(() {
    if (skip != false) return;
    db = sqlite3.open(_dbPath, mode: OpenMode.readOnly);
    index = SqliteDictionaryIndex(db);
    search = index.search();
  });

  tearDownAll(() {
    if (skip != false) return;
    index.close();
    db.close();
  });

  List<String?> latins(List<SearchResult> rs, [int n = 100]) =>
      [for (final r in rs.take(n)) r.primary.latinDisplay];

  group('ranking on the real DB', skip: skip, () {
    test('klm ranks kalem, kelam, kilim and kelim first', () {
      final rs = search.search('klm');
      expect(latins(rs).take(4), ['kalem', 'kelam', 'kilim', 'kelim']);
      expect(rs.every((r) => r.group == MatchGroup.skeletonCompatible), isTrue);
    });

    test('kalem ranks kalem first', () {
      expect(latins(search.search('kalem')).first, 'kalem');
    });

    test('kitâb spelled with ك and ک is one result', () {
      for (final q in ['ktb', 'kitabı', 'كتاب', 'kitap']) {
        final kitab =
            search.search(q).where((r) => r.primary.latinDisplay == 'kitâb');
        expect(kitab, hasLength(1), reason: q);
        expect(
            {for (final e in kitab.single.entries) e.arabic}, {'کتاب', 'كتاب'},
            reason: q);
      }
    });

    test('kitabımdan spells the query from the kitâb root', () {
      final r = search.search('kitabımdan').first;
      expect(r.primary.latinDisplay, 'kitâb');
      expect(r.group, MatchGroup.stripped);
      expect(r.derivedOttoman, 'کتابمدن');
    });

    test('ktbmdn reaches the kitâb root through the skeletons', () {
      final r = search.search('ktbmdn').first;
      expect(r.primary.latinDisplay, 'kitâb');
      expect(r.group, MatchGroup.stripped);
      expect(r.candidate!.suffixes, ['im', 'dan']);
      expect(r.derivedOttoman, 'کتابمدن');
    });

    test('a query with vowels is not stripped as skeletons', () {
      final results = search.search('manyak');
      expect(
        results.map((r) => r.primary.latinDisplay),
        isNot(contains('Ümniye')),
      );
      expect(results.where((r) => r.derivedOttoman != null), isEmpty);
      expect(
        search.search('mahser').map((r) => r.primary.latinDisplay),
        isNot(contains('mahsus')),
      );
    });

    test('ktbdn spells kitabdan', () {
      final kitab = search
          .search('ktbdn')
          .firstWhere((r) => r.primary.latinDisplay == 'kitâb');
      expect(kitab.derivedOttoman, 'کتابدن');
    });

    test('bırakıyor is written from the verb stem', () {
      final r = search.search('bırakıyor').first;
      expect(r.primary.latinDisplay, 'bırakmak');
      expect(r.derivedOttoman, 'براقیور');
    });

    test('gelmeyebiliyorlardı keeps the negative inside the abilitative', () {
      final r = search.search('gelmeyebiliyorlardı').first;
      expect(r.primary.latinDisplay, 'gelmek');
      expect(r.candidate!.rules, [
        'verb-infinitive',
        'neg',
        'abil',
        'buffer-y',
        'prog',
        'pers3pl',
        'cop-past',
      ]);
      expect(r.derivedOttoman, 'كلمهیهبیلیورلردی');
    });

    test('okuyamıyorlardı keeps all five suffixes', () {
      final r = search.search('okuyamıyorlardı').first;
      expect(r.primary.latinDisplay, 'okumak');
      expect(r.candidate!.rules, [
        'verb-infinitive',
        'pot',
        'buffer-y',
        'neg',
        'prog',
        'pers3pl',
        'cop-past',
      ]);
      expect(r.derivedOttoman, 'اوقویامیورلردی');
    });

    test('haberleşemiyorlarmış strips to the verb haberleşmek', () {
      final r = search.search('haberleşemiyorlarmış').first;
      expect(r.primary.latinDisplay, 'haberleşmek');
      expect(r.candidate!.rules, [
        'verb-infinitive',
        'pot',
        'neg',
        'prog',
        'pers3pl',
        'cop-evid',
      ]);
      expect(r.derivedOttoman, 'خبرلشهمیورلرمش');
    });

    test('haberleşemezlerse strips to the verb haberleşmek', () {
      final r = search.search('haberleşemezlerse').first;
      expect(r.primary.latinDisplay, 'haberleşmek');
      expect(r.candidate!.rules, [
        'verb-infinitive',
        'pot',
        'neg-aor',
        'pers3pl',
        'cop-cond',
      ]);
      expect(r.derivedOttoman, 'خبرلشهمزلرسه');
    });

    test('kitabı and kalemden reach the stripped root', () {
      final kitab = search
          .search('kitabı')
          .firstWhere((r) => r.primary.latinDisplay == 'kitâb');
      expect(kitab.group, MatchGroup.strippedWeak);
      expect(kitab.derivedOttoman, 'کتابی');
      expect(search.search('kalemden').first.primary.latinDisplay, 'kalem');
    });

    test('kalem and قلم rank the exact entry first', () {
      for (final q in ['kalem', 'قلم']) {
        final first = search.search(q).first;
        expect(first.primary.latinDisplay, 'kalem', reason: q);
        expect(first.group, MatchGroup.exactSpelling, reason: q);
      }
    });

    test('قلم ranks the one-letter strip to gûl as strippedWeak', () {
      final gul = search
          .search('قلم')
          .firstWhere((r) => r.primary.latinDisplay == 'gûl');
      expect(gul.group, MatchGroup.strippedWeak);
    });

    test('yardım etmek is read as noun plus auxiliary verb', () {
      final r = search.search('yardım etmek').first;
      expect(r.primary.latinDisplay, 'yardım');
      expect(r.auxiliaryOttoman, isNotNull);
      expect(r.derivedOttoman, '${r.primary.arabic} ${r.auxiliaryOttoman}');
    });

    test('an inflected auxiliary keeps the noun as the result', () {
      for (final q in ['yardım ediyorum', 'yardım etti', 'kabul etmek']) {
        final r = search.search(q).first;
        expect(r.auxiliaryOttoman, isNotNull, reason: q);
        expect(r.derivedOttoman!.contains(' '), isTrue, reason: q);
      }
    });

    test('a compound headword in the data still ranks first', () {
      final r = search.search('memnun olmak').first;
      expect(r.primary.latinDisplay, 'memnun olmak');
      expect(r.group, MatchGroup.exactSpelling);
    });

    test('two words without an auxiliary are not glued together', () {
      expect(
        search.search('güzel kitap').where((r) => r.auxiliaryOttoman != null),
        isEmpty,
      );
    });

    test('an inflected Ottoman query is spelled in Latin', () {
      final r = search.search('كتابلرمدن').first;
      expect(r.primary.latinDisplay, 'kitâb');
      expect(r.derivedLatin, 'kitâblarımdan');
      expect(search.search('كتابلرندن').first.derivedLatin, 'kitâblarından');
      expect(search.search('بكلیور').first.derivedLatin, 'bekliyor');
    });

    test('an Ottoman compound verb is spelled in Latin', () {
      final r = search.search('یاردم ایتدی').first;
      expect(r.primary.latinDisplay, 'yardım');
      expect(r.derivedLatin, 'yardım etti');
    });

    test('a Latin query has no derived Latin spelling', () {
      expect(search.search('kitabımdan').first.derivedLatin, isNull);
      expect(search.search('yardım etti').first.derivedLatin, isNull);
    });

    test('hak still reaches both hakk entries', () {
      final hakk = search
          .search('hak')
          .where((r) => r.primary.latinDisplay == 'hakk')
          .toList();
      expect(hakk, hasLength(2));
      expect(
          hakk.every((r) => r.group == MatchGroup.skeletonCompatible), isTrue);
    });

    test('the loose skeleton is only a fallback', () {
      final rs = search.search('gklm');
      expect(rs, isNotEmpty);
      expect(rs.every((r) => r.group == MatchGroup.skeletonLoose), isTrue);
      expect(latins(rs, 1), ['kalem']);
    });

    test('groups never go backwards and results stay within the cap', () {
      for (final q in ['klm', 'kalem', 'kitabı', 'قلم', 'hak', 't', 'gz']) {
        final rs = search.search(q);
        expect(rs.length, lessThanOrEqualTo(50), reason: q);
        final groups = [for (final r in rs) r.group.index];
        expect(groups, orderedEquals([...groups]..sort()), reason: q);
      }
    });
  });

  group('derived Ottoman spelling', () {
    DictionarySearch searchOver(List<EntryFacts> entries) {
      final index = _MemoryIndex();
      entries.forEach(index.add);
      final latin = <String>{
        for (final e in entries)
          for (final f in e.latinForms) latinVoicingKey(f),
      };
      return DictionarySearch(
        index,
        QueryPlanner(
            latinRootExists: latin.contains, arabicRootExists: (_) => false),
      );
    }

    test('a stripped root spells the query with Ottoman suffixes', () {
      final s = searchOver([_e(1, 'kitâb', arabic: 'کتاب')]);
      final r = s.search('kitabımdan').first;
      expect(r.group, MatchGroup.stripped);
      expect(r.candidate!.suffixes, ['ım', 'dan']);
      expect(r.derivedOttoman, 'کتابمدن');
    });

    test('an exact hit has no derived spelling', () {
      final s = searchOver([_e(1, 'kitâb', arabic: 'کتاب')]);
      expect(s.search('kitâb').first.derivedOttoman, isNull);
    });

    test('a root without an Arabic spelling has no derived spelling', () {
      final s = searchOver([_e(1, 'kitâb')]);
      expect(s.search('kitabımdan').first.derivedOttoman, isNull);
    });
  });
}
