import 'package:lugat_core/lugat_core.dart';
import 'package:test/test.dart';

StripCandidate _c(String root, List<String> suffixes, List<String> rules) =>
    StripCandidate(root: root, suffixes: suffixes, rules: rules);

void main() {
  test('suffix variants follow the Latin surface', () {
    expect(ottomanSuffix('abl', 'dan'), 'دن');
    expect(ottomanSuffix('abl', 'ten'), 'تن');
    expect(ottomanSuffix('loc', 'de'), 'ده');
    expect(ottomanSuffix('loc', 'te'), 'ته');
    expect(ottomanSuffix('poss1sg', 'ım'), 'م');
    expect(ottomanSuffix('poss3pl', 'ları'), 'لری');
    expect(ottomanSuffix('plural', 'lar'), 'لر');
    expect(ottomanSuffix('dat', 'a'), 'ه');
  });

  test('the infinitive is written with kalın k after a back vowel', () {
    expect(ottomanSuffix('inf', 'mak'), 'مق');
    expect(ottomanSuffix('inf', 'mek'), 'مك');
    expect(
      ottomanInflectedForm(
        'یاپمق',
        _c('yapmak', ['ış', 'tır', 'mak'],
            ['verb-infinitive', 'voice-recip', 'voice-caus', 'inf']),
      ),
      endsWith('مق'),
    );
  });

  test('a rule without an Ottoman counterpart has no spelling', () {
    expect(ottomanSuffix('opt', 'a'), isNull);
    expect(ottomanSuffix('conv-icek', 'ıcak'), isNull);
  });

  test('the root is written first, then the suffixes', () {
    expect(
      ottomanInflectedForm(
        'کتاب',
        _c('kitab', ['ım', 'dan'], ['poss1sg', 'abl']),
      ),
      'کتابمدن',
    );
    expect(
      ottomanInflectedForm('کتاب', _c('kitab', ['dan'], ['abl'])),
      'کتابدن',
    );
  });

  test('the -dık participle is written with د, never ت', () {
    expect(ottomanSuffix('part-dik', 'tık'), 'دک');
    expect(ottomanSuffix('part-dik', 'tik'), 'دک');
    final form = ottomanInflectedForm(
      'یابمق',
      _c('yapmak', [
        'tık',
        'lar',
        'ınız',
        'dan',
      ], [
        'verb-infinitive',
        'part-dik',
        'plural',
        'poss2pl',
        'abl',
      ]),
    );
    expect(form, startsWith('یابد'));
    expect(form, isNot(contains('ت')));
    expect(form, endsWith('دن'));
  });

  test('an unmapped suffix yields no form', () {
    expect(
      ottomanInflectedForm('کتاب', _c('kitab', ['ıcak'], ['conv-icek'])),
      isNull,
    );
  });

  test('a word-final genitive n is written with kaf-ı nuni', () {
    expect(
      ottomanInflectedForm(
        'قلم',
        _c('kalem', ['ler', 'im', 'in'], ['plural', 'poss1sg', 'gen']),
      ),
      endsWith(kafINuni),
    );
    expect(
      ottomanInflectedForm('قلم', _c('kalem', ['in'], ['gen'])),
      'قلمڭ',
    );
    expect(
      ottomanInflectedForm('قلم', _c('kalem', ['in'], ['poss2sg'])),
      'قلمڭ',
    );
  });

  test('a non-final n keeps its dots', () {
    expect(
      ottomanInflectedForm('قلم', _c('kalem', ['an'], ['part-an'])),
      isNot(contains(kafINuni)),
    );
  });

  test('a verb is written from its stem, without the infinitive', () {
    expect(
      ottomanInflectedForm(
        'براقمق',
        _c('bırakmak', ['ıyor'], ['verb-infinitive', 'prog']),
      ),
      'براقیور',
    );
    expect(
      ottomanInflectedForm(
        'براقمق',
        _c('bırakmak', ['dı'], ['verb-infinitive', 'past']),
      ),
      'براقدی',
    );
  });

  test('a verb root without an infinitive yields no form', () {
    expect(
      ottomanInflectedForm(
        'براق',
        _c('bırakmak', ['ıyor'], ['verb-infinitive', 'prog']),
      ),
      isNull,
    );
  });

  test('the negative before the progressive is written می', () {
    expect(
      ottomanInflectedForm(
        'یاپمق',
        _c('yapmak', ['mı', 'yor'], ['verb-infinitive', 'neg', 'prog']),
      ),
      'یاپمیور',
    );
  });

  test('the potential follows the buffer y', () {
    expect(
      ottomanInflectedForm(
        'اوقومق',
        _c('okumak', ['ya', 'mı', 'yor'],
            ['verb-infinitive', 'pot', 'buffer-y', 'neg', 'prog']),
      ),
      'اوقویهمیور',
    );
    expect(
      ottomanInflectedForm(
        'یازمق',
        _c('yazmak', ['a', 'mı', 'yor'],
            ['verb-infinitive', 'pot', 'neg', 'prog']),
      ),
      'یازامیور',
    );
  });

  test('a long verb chain keeps every suffix', () {
    expect(
      ottomanInflectedForm(
        'اوقومق',
        _c('okumak', ['ya', 'mı', 'yor', 'lar', 'dı'],
            ['verb-infinitive', 'pot', 'buffer-y', 'neg', 'prog', 'pers3pl',
              'cop-past']),
      ),
      'اوقویهمیورلردی',
    );
  });

  test('Arabic-script suffixes are joined as written', () {
    expect(
      ottomanInflectedForm(
        'کتاب',
        _c('کتب', ['م', 'دن'], ['poss1sg', 'abl']),
      ),
      'کتابمدن',
    );
  });
}
