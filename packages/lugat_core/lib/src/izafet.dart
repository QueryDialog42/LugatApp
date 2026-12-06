import 'ottoman_form.dart';

/// A Latin word with a Persian izafet: `edebiyât-ı` is [head] `edebiyât`
/// and [suffix] `-ı`.
class LatinIzafet {
  /// The word before the izafet.
  final String head;

  /// The izafet as written, with its hyphen (`-ı`, `-i`, `-yı`).
  final String suffix;

  /// Creates an izafet word.
  const LatinIzafet(this.head, this.suffix);
}

final RegExp _latinIzafet = RegExp(r'^(.+)(-y?[ıiuüIİUÜ])$', unicode: true);

/// Reads the izafet at the end of the Latin [word], or null. Reads the raw
/// input: the search keys delete the hyphen.
LatinIzafet? parseLatinIzafet(String word) {
  final m = _latinIzafet.firstMatch(word);
  return m == null ? null : LatinIzafet(m[1]!, m[2]!);
}

const Set<String> _longVowelLetters = {'ا', 'و'};
const Set<String> _silentH = {'ه', 'ة'};
const String _yeh = 'ی';
const String _hehHamza = 'ۀ';
const String _hamzaAbove = 'ٔ';

String _last(String s) => s.isEmpty ? '' : s[s.length - 1];

/// The Ottoman spellings of [headArabic] with an izafet, best first:
/// - after ا or و a ی is written (`معنا` → `معنای`);
/// - a silent ه stays (user rule; UD BOUN 51 of 57), then `ۀ` (`نامه`,
///   `نامۀ`);
/// - a final ی read â, as [headLatin] shows, becomes `ای` (`معنی` →
///   `معنای`, UD BOUN `معناى`);
/// - otherwise the izafet is not written (`ادبیات`).
List<String> ottomanIzafetForms(String headArabic, {String? headLatin}) {
  final last = _last(headArabic);
  if (_longVowelLetters.contains(last)) return ['$headArabic$_yeh'];
  if ({'ی', 'ى'}.contains(last) &&
      headLatin != null &&
      RegExp(r'[âÂ]$').hasMatch(headLatin)) {
    return ['${headArabic.substring(0, headArabic.length - 1)}ا$_yeh'];
  }
  if (last == 'ه') {
    return [
      headArabic,
      '${headArabic.substring(0, headArabic.length - 1)}$_hehHamza',
    ];
  }
  return [headArabic];
}

/// The head of an Arabic-script [word] whose izafet is written, or null:
/// `نامۀ` and `نامهٔ` → `نامه`, `معنای` → `معنا`. An izafet after a
/// consonant is not written, so it is never read.
String? arabicIzafetHead(String word) {
  if (word.length < 3) return null;
  final last = _last(word);
  final stem = word.substring(0, word.length - 1);
  if (last == _hehHamza) return '${stem}ه';
  if (last == _hamzaAbove && _last(stem) == 'ه') return stem;
  if ({'ی', 'ى', 'ي'}.contains(last) &&
      _longVowelLetters.contains(_last(stem))) {
    return stem;
  }
  return null;
}

/// Whether the Arabic-script [word] ends in an izafet written on a silent
/// h (`نامۀ`, `نامهٔ`), which is never part of the word itself.
bool izafetMarked(String word) =>
    word.endsWith(_hehHamza) || word.endsWith('ه$_hamzaAbove');

/// The Latin reading of [headLatin], written in Arabic as [headArabic],
/// with an izafet (UD BOUN): `-i` after a silent h (`nâme-i`, `saha-i`),
/// `-yı`/`-yi` after ا or و (`ma'nâ-yı`), otherwise `-ı` after a back vowel
/// and `-i` after a front one (`edebiyât-ı`, `emr-i`).
String latinIzafetForm(String headLatin, String headArabic) {
  final last = _last(headArabic);
  if (_silentH.contains(last)) return '$headLatin-i';
  final vowel = latinLastVowelBack(headLatin) == true ? 'ı' : 'i';
  if (_longVowelLetters.contains(last)) return '$headLatin-y$vowel';
  return '$headLatin-$vowel';
}
