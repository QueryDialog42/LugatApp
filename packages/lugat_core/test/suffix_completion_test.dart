import 'package:lugat_core/lugat_core.dart';
import 'package:test/test.dart';

void main() {
  group('Latin words cut off inside a suffix', () {
    final roots = {
      for (final r in ['yapmak', 'kitâb', 'gitmek', 'kalem'])
        latinVoicingKey(r),
    };
    final stripper = LatinSuffixStripper(roots.contains);

    test('a started suffix after a verb root awaits its end', () {
      expect(stripper.completion('yapd')?.root, latinVoicingKey('yapmak'));
      expect(stripper.completion('yapdıkl')?.root, latinVoicingKey('yapmak'));
      expect(stripper.completion('gidiyo')?.root, latinVoicingKey('gitmek'));
    });

    test('a started suffix after a suffix chain awaits its end', () {
      expect(stripper.completion('kitabl'), isNotNull);
      expect(stripper.completion('kalemlerimizd'), isNotNull);
    });

    test('a tail no suffix starts with has no completion', () {
      expect(stripper.completion('yapdx'), isNull);
      expect(stripper.completion('kalemx'), isNull);
      expect(stripper.completion('yapdddd'), isNull);
    });

    test('a word without a known root has no completion', () {
      expect(stripper.completion('qwerty'), isNull);
      expect(stripper.completion('asdfgh'), isNull);
    });
  });

  group('Ottoman words cut off inside a suffix', () {
    final roots = {arabicRootKey('یاپمق'), arabicRootKey('کتاب')};
    final stripper = ArabicSuffixStripper(roots.contains);

    test('a started suffix awaits its end', () {
      expect(stripper.completion('یاپیو'), isNotNull);
      expect(stripper.completion('کتابلرمد'), isNotNull);
    });

    test('a tail no suffix starts with has no completion', () {
      expect(stripper.completion('یاپژ'), isNull);
      expect(stripper.completion('ژژژژ'), isNull);
    });
  });

  test('the planner only completes single words', () {
    final planner = QueryPlanner(
      latinRootExists: {latinVoicingKey('yapmak')}.contains,
      arabicRootExists: (_) => false,
    );
    expect(planner.completion(' yapd '), isNotNull);
    expect(planner.completion('yapd yapd'), isNull);
    expect(planner.completion(''), isNull);
  });
}
