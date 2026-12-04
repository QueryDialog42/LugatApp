import 'package:lugat_core/lugat_core.dart';
import 'package:test/test.dart';

const List<List<String>> _looseGroups = [
  ['كتاب', 'کتاب', 'كِتَاب', 'كـتـاب'],
  ['عربي', 'عربی', 'عربى'],
  ['مدرسه', 'مدرسة'],
  ['أحمد', 'احمد', 'إحمد'],
  ['قَلَم', 'قلم'],
  ['٣', '۳', '3'],
  ['می\u200cگویم', 'میگویم'],
  ['ﻛﺘﺎﺏ', 'كتاب'],
  ['ﻻ', 'لا'],
];

void main() {
  group('loose equality groups', () {
    for (final group in _looseGroups) {
      test(group.join(' | '), () {
        final expected = normalizeArabicLoose(group.first);
        for (final variant in group.skip(1)) {
          expect(normalizeArabicLoose(variant), expected);
        }
      });
    }
  });

  test('presentation forms expand to base letters', () {
    expect(normalizeArabicLoose('\uFE8D'), '\u0627');
    expect(normalizeArabicLoose('\uFEFB'), '\u0644\u0627');
    expect(normalizeArabicLoose('\uFEDB'), '\u06A9');
  });

  test('kef unification', () {
    expect(normalizeArabicLoose('گل'), normalizeArabicLoose('كل'));
    expect(normalizeArabicLoose('گل'), normalizeArabicLoose('ڭل'));
    expect(normalizeArabicStrict('گل'), isNot(normalizeArabicStrict('كل')));
    expect(normalizeArabicStrict('ڭل'), isNot(normalizeArabicStrict('كل')));
    expect(normalizeArabicStrict('كل'), normalizeArabicStrict('کل'));
  });

  test('hamza handling', () {
    expect(normalizeArabicLoose('مسئله'), normalizeArabicLoose('مسله'));
    expect(
        normalizeArabicStrict('مسئله'), isNot(normalizeArabicStrict('مسله')));
  });

  test('whitespace collapse and trim', () {
    expect(normalizeArabicLoose('  كتاب   قلم  '), 'کتاب قلم');
    expect(normalizeArabicStrict('\tكتاب\nقلم '), 'کتاب قلم');
  });

  test('non-Arabic characters pass through', () {
    expect(normalizeArabicLoose('abc-1'), 'abc-1');
  });

  test('idempotence', () {
    final samples = <String>[
      for (final group in _looseGroups) ...group,
      'گل',
      'ڭل',
      'مسئله',
      '  كتاب   قلم  ',
      '\uFE8D\uFEFB\uFEDB',
    ];
    for (final sample in samples) {
      final loose = normalizeArabicLoose(sample);
      final strict = normalizeArabicStrict(sample);
      expect(normalizeArabicLoose(loose), loose);
      expect(normalizeArabicStrict(strict), strict);
    }
  });
}
