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

EntryFacts _e(int id, String latin, String arabic, {int senses = 1}) =>
    EntryFacts(
      id: id,
      arabic: arabic,
      latinDisplay: latin,
      latinForms: [latin],
      senseCount: senses,
      formOrAltOf: false,
    );

SentenceTransliterator _over(List<EntryFacts> entries) {
  final index = _MemoryIndex();
  entries.forEach(index.add);
  final latin = {
    for (final e in entries)
      for (final f in e.latinForms) latinVoicingKey(f),
  };
  final arabic = {
    for (final e in entries)
      if (e.arabic != null) arabicRootKey(e.arabic!),
  };
  return SentenceTransliterator(DictionarySearch(
    index,
    QueryPlanner(
        latinRootExists: latin.contains, arabicRootExists: arabic.contains),
  ));
}

void main() {
  group('on a small index', () {
    final t = _over([
      _e(1, 'kitâb', 'کتاب', senses: 2),
      _e(2, 'Kitâbî', 'كتابی', senses: 0),
      _e(3, 'ben', 'بن'),
      _e(4, 'beñ', 'بك', senses: 0),
      _e(5, 'bu', 'بو'),
    ]);

    test('keeps spacing and maps punctuation to Ottoman', () {
      final r = t.transliterate('ben, bu?');
      expect(r.toOttoman, isTrue);
      expect(r.text, 'بن، بو؟');
      expect([for (final w in r.tokens) w.isWord], [true, false, true, false]);
    });

    test('maps punctuation back to Latin', () {
      expect(t.transliterate('بن، بو؟').text, 'ben, bu?');
    });

    test('an unknown word keeps its source text and is not found', () {
      final w = t.transliterate('ben Zeynep').tokens.last;
      expect(w.found, isFalse);
      expect(w.text, 'Zeynep');
    });

    test('a word in the target script passes through', () {
      final r = t.transliterate('ben قلم');
      expect(r.toOttoman, isFalse);
      expect(r.tokens.first.options, ['ben']);
      expect(r.tokens.last.found, isFalse);
    });

    test('an ambiguous word offers every spelling, best first', () {
      final w = t.transliterate('ben').tokens.single;
      expect(w.ambiguous, isTrue);
      expect(w.options, ['بن', 'بك']);
    });

    test('each Ottoman option has its Latin reading', () {
      final w = t.transliterate('ben').tokens.single;
      expect(w.readings, ['ben', 'beñ']);
      expect(t.transliterate('kitabı').tokens.single.readings.first, 'kitâbı');
    });

    test('Latin options and passed-through words have no reading', () {
      expect(t.transliterate('كتابى').tokens.single.readings,
          everyElement(isNull));
      expect(t.transliterate('ben قلم').tokens.first.readings, [null]);
    });

    test('an entry with a Turkish meaning comes before one without', () {
      expect(t.transliterate('كتابى').tokens.single.options.first, 'kitâbı');
    });

    test('an izafet word is not guessed', () {
      expect(t.transliterate('kitâb-ı').tokens.single.found, isFalse);
    });

    test('a word-final keheh shows as kaf only through ottomanDisplay', () {
      final r = t.transliterate('kitâb');
      expect(r.text, 'کتاب');
      expect(
          ottomanDisplay(_over([_e(1, 'pek', 'پک')]).transliterate('pek').text),
          'پك');
    });
  });

  group('on the real DB', () {
    final skip = File(_dbPath).existsSync()
        ? false
        : 'missing $_dbPath; run tools/pipeline/04_build_db.py';
    late Database db;
    late SqliteDictionaryIndex index;
    late SentenceTransliterator t;

    setUpAll(() {
      if (skip != false) return;
      db = sqlite3.open(_dbPath, mode: OpenMode.readOnly);
      index = SqliteDictionaryIndex(db);
      t = SentenceTransliterator(index.search());
    });

    tearDownAll(() {
      if (skip != false) return;
      index.close();
      db.close();
    });

    test('Ottoman sentence to Latin', () {
      expect(t.transliterate('كتابى براقمشدم.').text, 'kitâbı bırakmıştım.');
    }, skip: skip);

    test('Latin sentence to Ottoman', () {
      final r = t.transliterate('Kitabı buraya');
      expect(r.text, 'کتابی بورایه');
      expect(r.tokens.every((w) => w.found), isTrue);
    }, skip: skip);
  });
}
