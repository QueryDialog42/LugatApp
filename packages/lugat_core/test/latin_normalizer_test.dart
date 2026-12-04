import 'package:lugat_core/lugat_core.dart';
import 'package:test/test.dart';

void main() {
  test('lazim variants share the ascii key', () {
    for (final variant in ['Lâzım', 'lazım', 'LAZIM', 'lazim']) {
      expect(latinAsciiKey(variant), 'lazim');
    }
  });

  test('accent key keeps Turkish letters', () {
    expect(latinAccentKey('Lâzım'), 'lazım');
    expect(latinAccentKey('lazim'), 'lazim');
  });

  test('Turkish dotted and dotless i', () {
    expect(latinAccentKey('İstanbul'), 'istanbul');
    expect(latinAccentKey('IŞIK'), 'ışık');
  });

  test('apostrophes and hyphens are removed', () {
    expect(latinAccentKey('ab-ı hayat'), latinAccentKey('abıhayat'));
    expect(latinAccentKey("ab'ı"), latinAccentKey('abı'));
  });

  test('decomposed input is pre-composed', () {
    expect(latinAccentKey('s\u0327ehir'), 'şehir');
    expect(latinAccentKey('gu\u0308zel'), 'güzel');
  });

  test('IJMES transliteration maps to Turkish letters', () {
    expect(latinAsciiKey('ḳalem'), 'kalem');
    expect(latinAsciiKey('ṣabāḥ'), 'sabah');
    expect(latinAccentKey('ġ'), 'ğ');
    expect(latinAccentKey('ŋ'), 'ng');
  });

  test('digits are kept, punctuation dropped', () {
    expect(latinAccentKey('cilt 2.'), 'cilt2');
  });

  test('Arabic letters are dropped from latin keys', () {
    expect(latinAccentKey('كتاب kitab'), 'kitab');
  });
}
