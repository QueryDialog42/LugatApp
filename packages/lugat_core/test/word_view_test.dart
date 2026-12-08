import 'package:lugat_core/dictionary_view.dart';
import 'package:test/test.dart';

void main() {
  group('withoutKafINuni', () {
    test('drops the ڭ spellings with their readings', () {
      const w = WordView(
        'senin',
        isWord: true,
        options: ['سنك', 'سنڭ', 'ثك', 'ثڭ'],
        readings: ['seniñ', 'senin', 'senin', null],
      );
      final shown = w.withoutKafINuni();
      expect(shown.options, ['سنك', 'ثك']);
      expect(shown.readings, ['seniñ', 'senin']);
      expect(shown.source, 'senin');
      expect(shown.isWord, isTrue);
    });

    test('a word without ڭ spellings is unchanged', () {
      const w = WordView('pek', isWord: true, options: ['پك']);
      expect(identical(w.withoutKafINuni(), w), isTrue);
    });

    test('a sentence drops them in every word', () {
      const s = SentenceView(true, [
        WordView('kalemin', isWord: true, options: ['قلمك', 'قلمڭ']),
        WordView(' ', isWord: false, options: [' ']),
      ]);
      final shown = s.withoutKafINuni();
      expect(shown.toOttoman, isTrue);
      expect(shown.words.first.options, ['قلمك']);
      expect(shown.words.first.ambiguous, isFalse);
      expect(shown.words.last.options, [' ']);
    });
  });
}
