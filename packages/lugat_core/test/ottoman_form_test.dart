import 'package:lugat_core/lugat_core.dart';
import 'package:test/test.dart';

StripCandidate _c(String root, List<String> suffixes, List<String> rules) =>
    StripCandidate(root: root, suffixes: suffixes, rules: rules);

void main() {
  test('suffix variants follow the Latin surface', () {
    expect(ottomanSuffix('abl', 'dan'), 'دن');
    expect(ottomanSuffix('abl', 'ten'), 'دن');
    expect(ottomanSuffix('loc', 'de'), 'ده');
    expect(ottomanSuffix('loc', 'te'), 'ده');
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
    expect(ottomanSuffix('part-dik', 'tık'), 'دق');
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
        _c('okumak', [
          'ya',
          'mı',
          'yor',
          'lar',
          'dı'
        ], [
          'verb-infinitive',
          'pot',
          'buffer-y',
          'neg',
          'prog',
          'pers3pl',
          'cop-past'
        ]),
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

  group('spellings measured on the UD BOUN treebank', () {
    test('-DA, -DAn, -DI and -DIr take د after a voiceless consonant', () {
      expect(ottomanInflectedForm('باش', _c('baş', ['ta'], ['loc'])), 'باشده');
      expect(
        ottomanInflectedForm('طوپراق', _c('toprak', ['tan'], ['abl'])),
        'طوپراقدن',
      );
      expect(
        ottomanInflectedForm(
            'طوتمق', _c('tutmak', ['tu'], ['verb-infinitive', 'past'])),
        'طوتدی',
      );
      expect(ottomanSuffix('cop3', 'tür'), 'در');
    });

    test('the past before a short personal ending has no ی', () {
      expect(
        ottomanInflectedForm('اوقومق',
            _c('okumak', ['du', 'm'], ['verb-infinitive', 'past', 'pers1sg'])),
        'اوقودم',
      );
      expect(
        ottomanInflectedForm(
            'براقمق',
            _c('bırakmak', ['mış', 'tı', 'm'],
                ['verb-infinitive', 'evid', 'past', 'pers1sg'])),
        'براقمشدم',
      );
      expect(
        ottomanInflectedForm('اوقومق',
            _c('okumak', ['du', 'n'], ['verb-infinitive', 'past', 'pers2sg'])),
        'اوقود$kafINuni',
      );
    });

    test('the progressive is ویور after u and ü, یور otherwise', () {
      expect(
        ottomanInflectedForm(
            'قورقمق', _c('korkmak', ['uyor'], ['verb-infinitive', 'prog'])),
        'قورقویور',
      );
      expect(
        ottomanInflectedForm(
            'ایستهمك', _c('istemek', ['iyor'], ['verb-infinitive', 'prog'])),
        'ایستهیور',
      );
    });

    test('k and ğ follow vowel harmony', () {
      expect(
        ottomanInflectedForm(
            'كوسترمك',
            _c('göstermek', ['diğ', 'i'],
                ['verb-infinitive', 'part-dik', 'poss3sg'])),
        'كوستردیکی',
      );
      expect(
        ottomanInflectedForm(
            'طالمق',
            _c('dalmak', ['dığ', 'ı'],
                ['verb-infinitive', 'part-dik', 'poss3sg'])),
        'طالدیغی',
      );
      expect(ottomanSuffix('conv-arak', 'erek'), 'هرک');
      expect(ottomanSuffix('conv-arak', 'arak'), 'هرق');
      expect(
        ottomanInflectedForm(
            'یازمق', _c('yazmak', ['a'], ['softening-reversal', 'dat'])),
        'یازمغه',
      );
      expect(
        ottomanInflectedForm(
            'ایتمك', _c('etmek', ['e'], ['softening-reversal', 'dat'])),
        'ایتمكه',
      );
    });

    test('the participle -(y)An is ن after a front vowel, ان after a back one',
        () {
      expect(
        ottomanInflectedForm(
            'كوسترمك', _c('göstermek', ['en'], ['verb-infinitive', 'part-an'])),
        'كوسترن',
      );
      expect(
        ottomanInflectedForm(
            'قالمق', _c('kalmak', ['an'], ['verb-infinitive', 'part-an'])),
        'قالان',
      );
    });

    test('a pronominal n case after the third-person possessive', () {
      expect(
        ottomanInflectedForm(
            'طرف', _c('taraf', ['ı', 'nda'], ['poss3sg', 'loc', 'buffer-n'])),
        'طرفنده',
      );
      expect(
        ottomanInflectedForm(
            'لقمه',
            _c('lokma', ['sı', 'nı'],
                ['poss3sg', 'buffer-s', 'acc', 'buffer-n'])),
        'لقمهسنی',
      );
      expect(
        ottomanInflectedForm(
            'یر', _c('yer', ['i', 'ne'], ['poss3sg', 'dat', 'buffer-n'])),
        'یرنه',
      );
      expect(
        ottomanInflectedForm(
            'شعر', _c('şiir', ['leri', 'ni'], ['poss3pl', 'acc', 'buffer-n'])),
        'شعرلرینی',
      );
      expect(
        ottomanInflectedForm('یاناق',
            _c('yanak', ['ları', 'nda'], ['poss3pl', 'loc', 'buffer-n'])),
        'یاناقلرنده',
      );
    });
  });
}
