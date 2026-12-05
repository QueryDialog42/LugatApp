import 'package:lugat_core/lugat_core.dart';
import 'package:test/test.dart';

ArabicSuffixStripper _stripper(Set<String> roots, {int maxSuffixes = 3}) =>
    ArabicSuffixStripper({for (final r in roots) arabicRootKey(r)}.contains,
        maxSuffixes: maxSuffixes);

String _k(String s) => arabicRootKey(s);

void main() {
  final nouns = _stripper({'قلم', 'كتاب', 'كلمه', 'كوز', 'حال', 'آرا'});

  group('nominal suffixes', () {
    test('قلمدن -> قلم', () {
      final c = nouns.analyze('قلمدن').first;
      expect(c.root, _k('قلم'));
      expect(c.suffixes, [_k('دن')]);
      expect(c.rules, ['abl']);
    });

    test('كتابلرمزدن -> كتاب with plural, possessive, ablative', () {
      final c = nouns.analyze('كتابلرمزدن').first;
      expect(c.root, _k('كتاب'));
      expect(c.rules, ['plural', 'poss1pl', 'abl']);
    });

    test('unwritten possessive vowel: كوزندن, حالنه', () {
      expect(nouns.analyze('كوزندن').first.root, _k('كوز'));
      expect(nouns.analyze('حالنه').first.rules, ['dat-n']);
    });

    test('defective possessive س before n-case: آراسنده', () {
      final c = nouns.analyze('آراسنده').first;
      expect(c.root, _k('آرا'));
      expect(c.rules, ['poss3sg', 'loc-n']);
    });

    test('genitive written with ڭ', () {
      expect(nouns.analyze('قلمڭ').first.root, _k('قلم'));
    });

    test('ZWNJ before a suffix: كلمه‌لر', () {
      expect(nouns.analyze('كلمه‌لر').first.root, _k('كلمه'));
    });

    test('relative -ki and conjunction ki', () {
      expect(nouns.analyze('قلمده‌کی').first.rules, ['loc', 'rel-ki']);
      expect(nouns.analyze('قلمکه').first.rules, ['conj-ki']);
    });

    test('separately written copula and ile', () {
      expect(nouns.analyze('قلم ایدی').first.rules, ['cop-past']);
      expect(nouns.analyze('قلم ایدم').first.suffixes, [_k('اید'), _k('م')]);
      expect(nouns.analyze('قلم ایله').first.rules, ['ins']);
    });
  });

  group('Arabic and Persian morphology', () {
    test('كلمات -> كلمه via singular restoration', () {
      final c = nouns.analyze('كلمات').single;
      expect(c.root, _k('كلمه'));
      expect(c.rules, ['singular-restore', 'arabic-plural-at']);
    });

    test('حركات -> حركت', () {
      expect(_stripper({'حركت'}).analyze('حركات').single.root, _k('حركت'));
    });

    test('Persian plural and derivation', () {
      expect(_stripper({'شاعر'}).analyze('شاعران').single.rules,
          ['persian-plural-an']);
      expect(_stripper({'كتاب'}).analyze('كتابخانه').single.rules,
          ['persian-hane']);
    });

    test('Turkish analyses rank before foreign ones', () {
      final result = _stripper({'قلم', 'قلمان'}).analyze('قلمانده');
      expect(result.map((c) => c.root), [_k('قلمان'), _k('قلم')]);
    });
  });

  group('verbs', () {
    final verbs = _stripper({'ایتمك', 'اولمق', 'كلمك', 'یاشامق'});

    test('ایتدی -> ایتمک', () {
      final c = verbs.analyze('ایتدی').first;
      expect(c.root, _k('ایتمك'));
      expect(c.rules, ['verb-infinitive', 'past']);
    });

    test('اولدیغی, اولهجق, كلیور -> infinitives', () {
      expect(verbs.analyze('اولدیغی').first.root, _k('اولمق'));
      expect(verbs.analyze('اولهجق').first.root, _k('اولمق'));
      expect(verbs.analyze('كلیور').first.root, _k('كلمك'));
    });

    test('infinitive with case: ایتمکه, یاشامغه', () {
      expect(verbs.analyze('ایتمکه').first.root, _k('ایتمك'));
      expect(verbs.analyze('یاشامغه').first.root, _k('یاشامق'));
    });

    test('suffixes separated by a space: سویله مک style', () {
      expect(verbs.analyze('ایت دی').first.root, _k('ایتمك'));
    });
  });

  group('rejections and invariants', () {
    test('exact headword returns empty list', () {
      expect(nouns.analyze('قلم'), isEmpty);
    });

    test('foreign suffix never wraps verbal morphology: كلمات', () {
      final roots = _stripper({'كلمه', 'كلمك'})
          .analyze('كلمات')
          .map((c) => c.root)
          .toList();
      expect(roots, [_k('كلمه')]);
    });

    test('nonsense returns empty list', () {
      expect(nouns.analyze('ثثثثث'), isEmpty);
      expect(nouns.analyze(''), isEmpty);
    });

    test('no blind truncation: only suffix boundaries are queried', () {
      final queried = <String>{};
      ArabicSuffixStripper((k) {
        queried.add(k);
        return true;
      }).analyze('قلمدن');
      expect(queried, isNot(contains(_k('قلمد'))));
      expect(queried, isNot(contains(_k('ق'))));
      expect(queried, isNot(contains(_k('قلمدن'))));
    });

    test('spelling variants give identical candidates', () {
      final variants = [
        'كتابلردن',
        'کتابلردن',
        'كِتَابلردن',
        'كتابـلردن',
        'كتاب لردن',
        'ﻛﺘﺎﺑﻠﺮﺩﻥ',
      ];
      final results = [
        for (final v in variants) nouns.analyze(v).map((c) => '$c').toList(),
      ];
      expect(results.first, isNotEmpty);
      for (final r in results) {
        expect(r, results.first);
      }
    });

    test('maxSuffixes is honored', () {
      expect(
          _stripper({'كتاب'}, maxSuffixes: 2).analyze('كتابلرمزدن'), isEmpty);
    });
  });

  group('lean skeleton merges dotted variants', () {
    test('پ/ب and چ/ج', () {
      expect(arabicSkeleton('کوپری').lean, arabicSkeleton('کوبری').lean);
      expect(arabicSkeleton('چوق').lean, arabicSkeleton('جوق').lean);
      expect(arabicSkeleton('کوپری').full, isNot(arabicSkeleton('کوبری').full));
    });
  });

  group('cases found in the BOUN treebank', () {
    final verbs = _stripper({'ایتمك', 'اولمق', 'سویلهمك'});

    test('written softening: ایدن, ایدهجک -> ایتمک', () {
      final c = verbs.analyze('ایدن').first;
      expect(c.root, _k('ایتمك'));
      expect(c.rules, ['softening-reversal', 'verb-infinitive', 'part-an']);
      expect(verbs.analyze('ایدهجک').first.root, _k('ایتمك'));
    });

    test('defective negation: ایتمدیکنی', () {
      expect(verbs.analyze('ایتمدیکنی').first.root, _k('ایتمك'));
    });

    test('dropped stem vowel before -yor: سویلیوردی', () {
      expect(verbs.analyze('سویلیوردی').first.root, _k('سویلهمك'));
    });

    test('potential before negation: اولهماز', () {
      expect(verbs.analyze('اولهماز').first.rules,
          ['verb-infinitive', 'pot', 'neg-aor']);
    });

    test('nominal softening and final he: چوجوغی, صیراده', () {
      expect(_stripper({'چوجوق'}).analyze('چوجوغی').first.root, _k('چوجوق'));
      expect(_stripper({'صیره'}).analyze('صیراده').first.rules,
          ['final-he-restore', 'loc']);
    });
  });
}
