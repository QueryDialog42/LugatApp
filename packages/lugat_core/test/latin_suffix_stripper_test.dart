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
}
