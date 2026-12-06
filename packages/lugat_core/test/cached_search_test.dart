import 'dart:io';

import 'package:lugat_core/lugat_core.dart';
import 'package:lugat_core/sqlite_index.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

const _dbPath = '../../data/build/lugat.db';

String _render(SentenceTransliteration t) => [
      for (final w in t.tokens)
        '${w.source}=${w.options.join('|')}/${w.readings.join('|')}',
    ].join(' ');

void main() {
  final skip = File(_dbPath).existsSync() ? null : 'no $_dbPath';

  group('CachedDictionarySearch on the real DB', () {
    late Database db;
    late DictionarySearch plain;

    setUpAll(() {
      db = sqlite3.open(_dbPath, mode: OpenMode.readOnly);
      plain = SqliteDictionaryIndex(db).search();
    });

    tearDownAll(() => db.close());

    test('returns the same results and reuses them', () {
      final cached = CachedDictionarySearch(plain);
      for (final q in ['kalem', 'klm', 'kitâblarımdan', 'كتابلرمدن']) {
        final first = cached.search(q);
        expect(identical(cached.search(q), first), isTrue);
        expect([for (final r in first) r.primary.id],
            [for (final r in plain.search(q)) r.primary.id]);
      }
    });

    test('evicts the oldest query beyond cacheSize', () {
      final cached = CachedDictionarySearch(plain, cacheSize: 1);
      final kalem = cached.search('kalem');
      cached.search('klm');
      expect(identical(cached.search('kalem'), kalem), isFalse);
    });

    test('leaves transliteration unchanged', () {
      const sentences = [
        'Kitâbı buraya bırakmıştım ama sonra kalemlerimi de aldım.',
        "Sâhibü'l-hayrât ve'l-hasenât olan zât câmi'i yaptırdı.",
        'Nâme-i hümâyûn okundu; edebiyât-ı cedîde hakkında konuştu.',
        'Ertesi gün yardım etmek için erkenden kalktım.',
      ];
      final a = SentenceTransliterator(plain);
      final b = SentenceTransliterator(CachedDictionarySearch(plain));
      for (final s in sentences) {
        final latin = a.transliterate(s);
        expect(_render(b.transliterate(s)), _render(latin));
        expect(_render(b.transliterate(s)), _render(latin));
        final ottoman = [
          for (final w in latin.tokens)
            w.options.isEmpty ? w.source : w.options.first,
        ].join();
        expect(_render(b.transliterate(ottoman)),
            _render(a.transliterate(ottoman)));
      }
    });
  }, skip: skip);
}
