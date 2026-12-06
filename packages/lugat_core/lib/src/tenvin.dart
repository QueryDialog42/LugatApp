import 'ottoman_form.dart';

/// The Arabic tenvin marks: fethatan, dammetan and kesretan.
const String _fethatan = 'ً';
const String _dammetan = 'ٌ';
const String _kesretan = 'ٍ';

const String _alif = 'ا';
const Set<String> _tehMarbuta = {'ة', 'ه'};
const String _latinVowelKeys = 'aâeıîioöuûü';

/// An Arabic-script word that ends in a written tenvin: `ابداً` is [head]
/// `ابد` with a fethatan, `مغفورٌ` is [head] `مغفور` with a dammetan.
class ArabicTenvin {
  /// The word without the tenvin mark and, for fethatan, its alif.
  final String head;

  /// The tenvin mark.
  final String mark;

  /// Creates a split word.
  const ArabicTenvin(this.head, this.mark);
}

/// Reads a written tenvin at the end of the Arabic-script [word], or null.
/// The fethatan may sit on or before a final alif (`ابداً`, `ابدًا`) or on a
/// final teh marbuta (`نسبةً`).
ArabicTenvin? parseArabicTenvin(String word) {
  for (final mark in const [_fethatan, _dammetan, _kesretan]) {
    final at = word.lastIndexOf(mark);
    if (at < 1) continue;
    final before = word.substring(0, at);
    final after = word.substring(at + 1);
    if (after.isEmpty || (mark == _fethatan && after == _alif)) {
      final head = mark == _fethatan && before.endsWith(_alif)
          ? before.substring(0, before.length - 1)
          : before;
      if (head.length >= 2) return ArabicTenvin(head, mark);
    }
  }
  return null;
}

/// The Latin reading of [headLatin], written in Arabic as [headArabic],
/// with the tenvin [mark]: fethatan reads `en` (`ebeden`, `kat'en`),
/// dammetan `un`/`ün` and kesretan `ın`/`in` by the head's last vowel
/// (`mağfûrun`). A teh marbuta read as a vowel is read `t` before it
/// (`nisbe` → `nisbeten`).
String latinTenvinForm(String headLatin, String headArabic, String mark) {
  var head = headLatin;
  final last = head.isEmpty ? '' : head[head.length - 1].toLowerCase();
  if (headArabic.isNotEmpty &&
      _tehMarbuta.contains(headArabic[headArabic.length - 1]) &&
      _latinVowelKeys.contains(last)) {
    head = '${head}t';
  }
  final back = latinLastVowelBack(headLatin) == true;
  final ending = switch (mark) {
    _dammetan => back ? 'un' : 'ün',
    _kesretan => back ? 'ın' : 'in',
    _ => 'en',
  };
  return '$head$ending';
}
