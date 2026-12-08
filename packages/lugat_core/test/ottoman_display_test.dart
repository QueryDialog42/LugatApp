import 'package:lugat_core/lugat_core.dart';
import 'package:test/test.dart';

void main() {
  group('ottomanDisplay', () {
    test('a word-final keheh becomes the Arabic kaf', () {
      expect(ottomanDisplay('سمک'), 'سمك');
    });

    test('only the final kef changes; medial and initial ones stay', () {
      expect(ottomanDisplay('کتاب'), 'کتاب');
      expect(ottomanDisplay('اکمک'), 'اکمك');
    });

    test('every word of a phrase is handled', () {
      expect(ottomanDisplay('یاردم ایتمک'), 'یاردم ایتمك');
      expect(ottomanDisplay('سمک، کتاب'), 'سمك، کتاب');
    });

    test('diacritics after the final kef do not hide the word end', () {
      expect(ottomanDisplay('سَمَکْ'), 'سَمَكْ');
    });

    test('a kef before a joining letter stays keheh', () {
      expect(ottomanDisplay('سمکلر'), 'سمکلر');
    });

    test('a kâf-ı nûnî is shown as a plain kef', () {
      expect(ottomanDisplay('قلمڭ'), 'قلمك');
      expect(ottomanDisplay('یالڭز'), 'یالکز');
      expect(ottomanDisplay('سنڭ کتابڭ'), 'سنك کتابك');
    });

    test('ottomanDisplayKeepingKafINuni keeps the kâf-ı nûnî', () {
      expect(ottomanDisplayKeepingKafINuni('قلمڭ'), 'قلمڭ');
      expect(ottomanDisplayKeepingKafINuni('سمک قلمڭ'), 'سمك قلمڭ');
      expect(hasKafINuni('قلمڭ'), isTrue);
      expect(hasKafINuni('قلمك'), isFalse);
    });

    test('Latin text and the Arabic kaf are unchanged', () {
      expect(ottomanDisplay('semek'), 'semek');
      expect(ottomanDisplay('ملك'), 'ملك');
      expect(ottomanDisplay(''), '');
    });
  });
}
