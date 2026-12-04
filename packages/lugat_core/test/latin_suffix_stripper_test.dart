import 'package:lugat_core/lugat_core.dart';
import 'package:test/test.dart';

LatinSuffixStripper _stripper(Set<String> roots,
        {int maxSuffixes = 4, int minRootLength = 2}) =>
    LatinSuffixStripper(roots.contains,
        maxSuffixes: maxSuffixes, minRootLength: minRootLength);

const Set<String> _roots = {'kalem', 'kapı', 'kitap', 'ev', 'göz'};

void main() {
  final stripper = _stripper(_roots);

  group('nominal inflection', () {
    test('kalemden -> kalem', () {
      final c = stripper.analyze('kalemden').first;
      expect(c.root, 'kalem');
      expect(c.suffixes, ['den']);
      expect(c.rules, ['abl']);
      expect(c.harmonyViolation, isFalse);
      expect(c.apostrophe, isFalse);
    });

    test('kalemlerimizden -> kalem with ler, imiz, den', () {
      final c = stripper.analyze('kalemlerimizden').first;
      expect(c.root, 'kalem');
      expect(c.suffixes, ['ler', 'imiz', 'den']);
      expect(c.rules, ['plural', 'poss1pl', 'abl']);
    });

    test('kapıyı -> kapı with buffer y', () {
      final c = stripper.analyze('kapıyı').single;
      expect(c.root, 'kapı');
      expect(c.suffixes, ['yı']);
      expect(c.rules, ['acc', 'buffer-y']);
    });

    test('evinden -> ev via pronominal n', () {
      final c = stripper.analyze('evinden').first;
      expect(c.root, 'ev');
      expect(c.suffixes, ['i', 'nden']);
      expect(c.rules, ['poss3sg', 'abl', 'buffer-n']);
    });

    test('kapıdaydı -> kapı with copula past', () {
      final c = stripper.analyze('kapıdaydı').single;
      expect(c.root, 'kapı');
      expect(c.suffixes, ['da', 'ydı']);
      expect(c.rules, ['loc', 'cop-past', 'buffer-y']);
    });

    test('derivational suffixes stack', () {
      final c = stripper.analyze('gözlükçülüğü').first;
      expect(c.root, 'göz');
      expect(c.suffixes, ['lük', 'çü', 'lüğ', 'ü']);
    });

    test('uppercase and circumflex input is normalized', () {
      expect(stripper.analyze('KAPIYI').single.root, 'kapı');
    });
  });

  group('harmony and voicing', () {
    test('strict harmony has no violation', () {
      expect(stripper.analyze('kitapta').single.harmonyViolation, isFalse);
    });

    test('wrong vowel harmony is accepted but flagged', () {
      final c = stripper.analyze('kalemdan').single;
      expect(c.root, 'kalem');
      expect(c.harmonyViolation, isTrue);
      expect(c.rules, ['abl', 'harmony-relaxed']);
    });

    test('unassimilated D is accepted but flagged', () {
      final c = stripper.analyze('kitapda').single;
      expect(c.root, 'kitap');
      expect(c.harmonyViolation, isTrue);
      expect(c.rules, ['loc', 'voicing-relaxed']);
    });
  });

  group('rejections', () {
    test('exact headword returns empty list', () {
      expect(stripper.analyze('kalem'), isEmpty);
    });

    test('nonsense returns empty list', () {
      expect(stripper.analyze('xqzzt'), isEmpty);
      expect(stripper.analyze('kalemxyz'), isEmpty);
      expect(stripper.analyze(''), isEmpty);
    });

    test('no blind truncation: only morpheme boundaries are queried', () {
      final queried = <String>{};
      final s = LatinSuffixStripper((k) {
        queried.add(k);
        return true;
      });
      s.analyze('kalemden');
      expect(queried, isNot(contains('kalemd')));
      expect(queried, isNot(contains('kal')));
      expect(queried, isNot(contains('ka')));
      expect(queried, isNot(contains('kalemden')));
    });

    test('root that is only a truncation is never returned', () {
      expect(_stripper({'kalemd', 'kal', 'ka'}).analyze('kalemden'), isEmpty);
    });

    test('pronominal n requires a third-person possessive', () {
      expect(stripper.analyze('kalemnden'), isEmpty);
    });

    test('buffer y requires a vowel-final stem', () {
      expect(stripper.analyze('kalemyi'), isEmpty);
    });

    test('maxSuffixes is honored', () {
      expect(_stripper(_roots, maxSuffixes: 2).analyze('kalemlerimizden'),
          isEmpty);
    });

    test('minRootLength is honored', () {
      expect(stripper.analyze('evde').single.root, 'ev');
      expect(_stripper(_roots, minRootLength: 3).analyze('evde'), isEmpty);
    });
  });

  group('ordering', () {
    test('fewer suffixes rank first and roots are unique', () {
      final result = _stripper({'kalem', 'kale'}).analyze('kalemden');
      expect(result.map((c) => c.root), ['kalem', 'kale']);
      expect(result[1].suffixes, ['m', 'den']);
    });

    test('violations rank after strict analyses', () {
      final result = _stripper({'kalem', 'kalemda'}).analyze('kalemdan');
      expect(result.first.harmonyViolation, isFalse);
      expect(result.last.harmonyViolation, isTrue);
    });

    test('output is deterministic', () {
      final s = _stripper({'kalem', 'kale', 'kalemler'});
      final a = s.analyze('kalemlerimizden').map((c) => c.toString()).toList();
      final b = s.analyze('kalemlerimizden').map((c) => c.toString()).toList();
      expect(a, b);
    });
  });

  group('root repairs', () {
    StripCandidate first(Set<String> roots, String word) =>
        _stripper(roots).analyze(word).first;

    test('kitabı -> kitap via softening reversal', () {
      final c = first({'kitap'}, 'kitabı');
      expect(c.root, 'kitap');
      expect(c.suffixes, ['ı']);
      expect(c.rules.first, 'softening-reversal');
    });

    test('kitabı -> kitab when the data spells it with b', () {
      final c = first({'kitab'}, 'kitâbı');
      expect(c.root, 'kitab');
      expect(c.rules, isNot(contains('softening-reversal')));
    });

    test('both soft and hard roots are returned when both exist', () {
      final roots = _stripper({'kitap', 'kitab'}).analyze('kitabı');
      expect(roots.map((c) => c.root), containsAll(['kitap', 'kitab']));
    });

    test('rengi -> renk (ng -> nk)', () {
      expect(first({'renk'}, 'rengi').root, 'renk');
    });

    test('çocuğu -> çocuk', () {
      expect(first({'çocuk'}, 'çocuğu').root, 'çocuk');
    });

    test('ağacı -> ağaç', () {
      expect(first({'ağaç'}, 'ağacı').root, 'ağaç');
    });

    test('ağzı -> ağız via vowel reinsertion', () {
      final c = first({'ağız'}, 'ağzı');
      expect(c.root, 'ağız');
      expect(c.rules.first, 'vowel-drop-reinsert');
    });

    test('şehri -> şehir', () {
      expect(first({'şehir'}, 'şehri').root, 'şehir');
    });

    test('kaydı -> kayıt via reinsertion and softening reversal', () {
      final c = first({'kayıt'}, 'kaydı');
      expect(c.root, 'kayıt');
      expect(c.rules.take(2), ['vowel-drop-reinsert', 'softening-reversal']);
    });

    test('hakkı -> hak via geminate reduction', () {
      final c = first({'hak'}, 'hakkı');
      expect(c.root, 'hak');
      expect(c.rules.first, 'geminate-reduction');
    });

    test('hakkı -> hakk when the data keeps the geminate', () {
      expect(first({'hakk'}, 'hakkı').root, 'hakk');
    });

    test('reddi -> ret via geminate reduction and softening reversal', () {
      expect(first({'ret'}, 'reddi').root, 'ret');
    });

    test('hâli -> hal with inverse harmony flagged', () {
      final c = first({'hal'}, 'hâli');
      expect(c.root, 'hal');
      expect(c.harmonyViolation, isTrue);
      expect(c.rules, contains('inverse-harmony'));
    });

    test('saati -> saat with inverse harmony flagged', () {
      final c = first({'saat'}, 'saati');
      expect(c.root, 'saat');
      expect(c.harmonyViolation, isTrue);
    });

    test('repairs only apply before a vowel-initial suffix', () {
      expect(_stripper({'kitap'}).analyze('kitabdan'), isEmpty);
      expect(_stripper({'ağız'}).analyze('ağzdan'), isEmpty);
      expect(_stripper({'kitab'}).analyze('kitabdan').single.root, 'kitab');
    });

    test('repairs never create roots from non-boundaries', () {
      expect(_stripper({'ağ', 'ağı', 'ağzı'}).analyze('ağzı'), isEmpty);
    });
  });

  group('apostrophe', () {
    test("Kalem'den -> kalem with apostrophe", () {
      final c = stripper.analyze("Kalem'den").single;
      expect(c.root, 'kalem');
      expect(c.suffixes, ['den']);
      expect(c.apostrophe, isTrue);
      expect(c.rules, ['apostrophe', 'abl']);
    });

    test('typographic apostrophe is recognized', () {
      expect(stripper.analyze('Kalem’den').single.apostrophe, isTrue);
    });

    test('analyses not aligned with the apostrophe are dropped', () {
      final result = _stripper({'kalem', 'kale'}).analyze("Kalem'den");
      expect(result.map((c) => c.root), ['kalem']);
    });

    test('an apostrophe inside the root is not a boundary', () {
      final c = _stripper({'talim'}).analyze("ta'limi").single;
      expect(c.root, 'talim');
      expect(c.apostrophe, isFalse);
    });
  });
}
