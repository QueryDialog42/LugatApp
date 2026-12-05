import 'package:lugat_core/lugat_core.dart';
import 'package:test/test.dart';

void main() {
  group('latin skeleton', () {
    test('kalem family collapses to klm', () {
      for (final word in [
        'kalem',
        'kelam',
        'kelâm',
        'kilim',
        'kelime',
        'kâlem'
      ]) {
        expect(latinSkeleton(word), const Skeleton('klm', 'klm'), reason: word);
      }
    });

    test('central requirement: typed klm matches the kalem family', () {
      const typed = Skeleton('klm', 'klm');
      expect(latinSkeleton('klm'), typed);
      for (final word in ['kalem', 'kelam', 'kilim', 'kelime']) {
        expect(latinSkeleton(word), typed, reason: word);
      }
    });

    test('voicing pairs', () {
      expect(latinSkeleton('kitap'), const Skeleton('ktp', 'ktp'));
      expect(latinSkeleton('kitab'), const Skeleton('ktb', 'ktp'));
      expect(latinSkeleton('kâtib'), const Skeleton('ktb', 'ktp'));
    });

    test('ğ, v, y, h handling', () {
      expect(latinSkeleton('ağız'), const Skeleton('gz', 'z'));
      expect(latinSkeleton('sabah'), const Skeleton('sbh', 'sp'));
      expect(latinSkeleton('şeyh'), const Skeleton('şyh', 'ş'));
      expect(latinSkeleton('hâl'), const Skeleton('hl', 'l'));
    });

    test('q, w, x, ç, ş mapping', () {
      expect(latinSkeleton('qalem'), const Skeleton('klm', 'klm'));
      expect(latinSkeleton('watan'), const Skeleton('vtn', 'tn'));
      expect(latinSkeleton('x'), const Skeleton('ks', 'ks'));
      expect(latinSkeleton('çiçek'), const Skeleton('ck', 'ck'));
      expect(latinSkeleton('şehr'), const Skeleton('şhr', 'şr'));
      expect(latinSkeleton('seher'), const Skeleton('shr', 'sr'));
    });

    test('doubled consonants collapse', () {
      expect(latinSkeleton('millet'), const Skeleton('mlt', 'mlt'));
    });

    test('digits are dropped', () {
      expect(latinSkeleton('cilt2'), const Skeleton('clt', 'clt'));
    });
  });

  group('arabic skeleton', () {
    test('قلم', () {
      expect(arabicSkeleton('قلم'), const Skeleton('قلم', 'قلم'));
    });

    test('كتاب and كتب', () {
      expect(arabicSkeleton('كتاب'), const Skeleton('کتب', 'کتب'));
      expect(arabicSkeleton('كتب'), const Skeleton('کتب', 'کتب'));
    });

    test('كلمه and كلمة', () {
      expect(arabicSkeleton('كلمه'), const Skeleton('کلمه', 'کلم'));
      expect(arabicSkeleton('كلمة'), const Skeleton('کلمه', 'کلم'));
    });

    test('كوتاه', () {
      expect(arabicSkeleton('كوتاه'), const Skeleton('کوته', 'کت'));
    });

    test('shadda is ignored', () {
      expect(arabicSkeleton('قلّم'), const Skeleton('قلم', 'قلم'));
    });

    test('doubled letters collapse', () {
      expect(arabicSkeleton('ملل'), const Skeleton('مل', 'مل'));
    });

    test('script variants share one skeleton', () {
      final expected = arabicSkeleton('كتاب');
      expect(arabicSkeleton('کتاب'), expected);
      expect(arabicSkeleton('كِتَاب'), expected);
    });

    test('non-letters are dropped', () {
      expect(arabicSkeleton('كتاب 2'), const Skeleton('کتب', 'کتب'));
    });
  });

  test('Skeleton equality and toString', () {
    expect(const Skeleton('klm', 'klm'), const Skeleton('klm', 'klm'));
    expect(const Skeleton('klm', 'klm').hashCode,
        const Skeleton('klm', 'klm').hashCode);
    expect(const Skeleton('klm', 'klm').toString(),
        'Skeleton(full: klm, lean: klm)');
  });

  group('latinSameShape', () {
    test('allows vowels only between the query letters', () {
      for (final w in ['kalem', 'kelâm', 'kilim']) {
        expect(latinSameShape('klm', w), isTrue, reason: w);
      }
      for (final w in ['kelime', 'kalemi', 'aklâm', 'ıklîm']) {
        expect(latinSameShape('klm', w), isFalse, reason: w);
      }
    });

    test('typed vowels must be present', () {
      expect(latinSameShape('kalm', 'kalem'), isTrue);
      expect(latinSameShape('kalm', 'kelam'), isFalse);
      expect(latinSameShape('kitab', 'kitâb'), isTrue);
    });

    test('repeated letters count once', () {
      expect(latinSameShape('hak', 'hakk'), isTrue);
      expect(latinSameShape('ktb', 'küttâb'), isTrue);
      expect(latinSameShape('hk', 'hakkâk'), isFalse);
    });

    test('lean devoices and allows v, y, h', () {
      expect(latinSameShape('ktp', 'kitâb'), isFalse);
      expect(latinSameShape('ktp', 'kitâb', lean: true), isTrue);
      expect(latinSameShape('ktp', 'kitâbe', lean: true), isFalse);
    });

    test('an empty query matches nothing', () {
      expect(latinSameShape('', 'kalem'), isFalse);
    });
  });

  group('arabicSameShape', () {
    test('allows alif only between the query letters', () {
      expect(arabicSameShape('كتب', 'کتاب'), isTrue);
      expect(arabicSameShape('قلم', 'قلما'), isFalse);
      expect(arabicSameShape('قلم', 'اقلام'), isFalse);
      expect(arabicSameShape('قلم', 'قلمی'), isFalse);
    });

    test('lean allows the letters the lean skeleton drops', () {
      expect(arabicSameShape('قلم', 'قلمی', lean: true), isFalse);
      expect(arabicSameShape('كتب', 'كتوب', lean: true), isTrue);
    });
  });
}
