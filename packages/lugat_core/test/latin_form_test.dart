import 'package:lugat_core/lugat_core.dart';
import 'package:test/test.dart';

StripCandidate _c(String root, List<String> suffixes, List<String> rules) =>
    StripCandidate(root: root, suffixes: suffixes, rules: rules);

void main() {
  test('the root keeps its spelling and the suffixes follow it', () {
    expect(
      latinInflectedForm(
          'kitâb', _c('کتاب', ['لر', 'م', 'دن'], ['plural', 'poss1sg', 'abl'])),
      'kitâblarımdan',
    );
    expect(
        latinInflectedForm('kitâb', _c('کتاب', ['دن'], ['abl'])), 'kitâbdan');
    expect(latinInflectedForm('kitâb', _c('کتاب', ['ی'], ['acc'])), 'kitâbı');
    expect(latinInflectedForm('kalem', _c('قلم', ['دن'], ['abl'])), 'kalemden');
  });

  test('a verb is inflected from its stem', () {
    expect(
      latinInflectedForm(
          'yazmak', _c('یازمق', ['یور'], ['verb-infinitive', 'prog'])),
      'yazıyor',
    );
    expect(
      latinInflectedForm('yazmak',
          _c('یازمق', ['می', 'یور'], ['verb-infinitive', 'neg', 'prog'])),
      'yazmıyor',
    );
    expect(
      latinInflectedForm(
          'etmek', _c('ایتمك', ['دی'], ['verb-infinitive', 'past'])),
      'etti',
    );
  });

  test('the progressive narrows a final vowel', () {
    expect(
      latinInflectedForm(
        'beklemek',
        _c('بكلهمك', ['یور'],
            ['progressive-narrowing', 'verb-infinitive', 'prog']),
      ),
      'bekliyor',
    );
  });

  test('a softened stem is written as the query wrote it', () {
    expect(
      latinInflectedForm(
        'etmek',
        _c('ایتمك', ['یور'], ['softening-reversal', 'verb-infinitive', 'prog']),
      ),
      'ediyor',
    );
  });

  test('personal endings follow the tense', () {
    expect(
      latinInflectedForm('yazmak',
          _c('یازمق', ['د', 'م'], ['verb-infinitive', 'past', 'pers1sg'])),
      'yazdım',
    );
    expect(
      latinInflectedForm('yazmak',
          _c('یازمق', ['ار', 'م'], ['verb-infinitive', 'aor', 'pers1sg'])),
      'yazarım',
    );
  });

  test('the written vowel chooses the aorist', () {
    expect(
      latinInflectedForm(
          'okunmak', _c('اوقونمق', ['ور'], ['verb-infinitive', 'aor'])),
      'okunur',
    );
    expect(
      latinInflectedForm(
          'yazmak', _c('یازمق', ['ار'], ['verb-infinitive', 'aor'])),
      'yazar',
    );
  });

  test('an unwritten possessive before a pronominal n is added', () {
    expect(
      latinInflectedForm(
          'kitâb', _c('کتاب', ['لر', 'ندن'], ['plural', 'abl-n'])),
      'kitâblarından',
    );
    expect(
      latinInflectedForm(
          'kitâb', _c('کتاب', ['ی', 'نه'], ['poss3sg', 'dat-n'])),
      'kitâbına',
    );
  });

  test('غ picks the softened template', () {
    expect(
      latinInflectedForm(
          'kitâb', _c('کتاب', ['لغ', 'ی'], ['der-lik', 'poss3sg'])),
      'kitâblığı',
    );
  });

  test('a separate copula is written as a word', () {
    expect(
      latinInflectedForm('kitâb', _c('کتاب', ['ایدی'], ['cop-past'])),
      'kitâb idi',
    );
  });

  test('nothing is invented', () {
    expect(
      latinInflectedForm(
          'okumak', _c('اوقومق', ['دقجه'], ['verb-infinitive', 'conv-dikce'])),
      isNull,
    );
    expect(
      latinInflectedForm(
          'yaz', _c('یازمق', ['یور'], ['verb-infinitive', 'prog'])),
      isNull,
    );
    expect(
      latinInflectedForm('hareket',
          _c('حركت', ['ات'], ['singular-restore', 'arabic-plural-at'])),
      isNull,
    );
    expect(latinInflectedForm('', _c('کتاب', ['دن'], ['abl'])), isNull);
  });

  test('Latin candidates are left to the query', () {
    expect(
      latinInflectedForm(
          'kitâb', _c('kitab', ['ım', 'dan'], ['poss1sg', 'abl'])),
      isNull,
    );
  });

  group('latinReading', () {
    test('the root keeps its source spelling, the suffixes follow as typed',
        () {
      expect(latinReading('kitâb', _c('kitap', ['ı'], ['acc'])), 'kitâbı');
      expect(
        latinReading('okumak',
            _c('okumak', ['du', 'm'], ['verb-infinitive', 'past', 'pers1sg'])),
        'okudum',
      );
    });

    test('the root repairs of the stripper are undone', () {
      expect(
        latinReading('ağız',
            _c('agız', ['ı', 'nı'], ['vowel-drop-reinsert', 'poss3sg', 'acc'])),
        'ağzını',
      );
      expect(
        latinReading('hak', _c('hak', ['ı'], ['geminate-reduction', 'acc'])),
        'hakkı',
      );
      expect(
        latinReading(
            'beklemek', _c('beklemek', ['iyor'], ['verb-infinitive', 'prog'])),
        'bekliyor',
      );
    });

    test('a softening the source cannot show is taken from the typed word', () {
      final gidiyor = _c('gitmek', ['iyor'], ['verb-infinitive', 'prog']);
      expect(latinReading('gitmek', gidiyor), 'gitiyor');
      expect(latinReading('gitmek', gidiyor, typed: 'gidiyor'), 'gidiyor');
      expect(
        latinReading('ağaç', _c('agac', ['ı'], ['acc']), typed: 'Ağacı'),
        'ağacı',
      );
      expect(
        latinReading('kitâb', _c('kitap', ['ı'], ['acc']), typed: 'kitapı'),
        'kitâbı',
      );
    });

    test('a restored singular or Arabic-script suffixes have no reading', () {
      expect(
        latinReading('kalem', _c('kalem', ['ler'], ['singular-restore'])),
        isNull,
      );
      expect(latinReading('kalem', _c('قلم', ['دن'], ['abl'])), isNull);
    });
  });
}
