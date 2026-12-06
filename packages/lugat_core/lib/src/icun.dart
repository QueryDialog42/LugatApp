import 'latin_normalizer.dart';
import 'ottoman_form.dart';

/// The postposition `içün` written joined to a noun after its possessive
/// vowel: `روحیچون` is `روح` + `یچون`, read `rûhıyçün`.
class JoinedIcun {
  /// The noun before the postposition.
  final String head;

  /// The postposition as written after [head] (`یچون`, `iyçün`).
  final String suffix;

  /// Creates a split word.
  const JoinedIcun(this.head, this.suffix);
}

const List<String> _arabicSuffixes = ['یچون', 'یچین', 'يچون', 'يچين'];

/// The Ottoman spelling of the joined postposition.
const String arabicJoinedIcun = 'یچون';

/// Reads a joined `içün` at the end of the Arabic-script [word], or null.
JoinedIcun? parseArabicIcun(String word) {
  for (final s in _arabicSuffixes) {
    if (word.endsWith(s) && word.length >= s.length + 2) {
      return JoinedIcun(word.substring(0, word.length - s.length), s);
    }
  }
  return null;
}

final RegExp _latinIcun =
    RegExp(r'^(.+?)([ıiuü]yç[üi]n)$', unicode: true, caseSensitive: false);

/// Reads a joined `içün` at the end of the Latin [word] (`rûhıyçün`,
/// `rûhiyçün`), or null.
JoinedIcun? parseLatinIcun(String word) {
  final m = _latinIcun.firstMatch(word);
  if (m == null || latinAccentKey(m[1]!).length < 2) return null;
  return JoinedIcun(m[1]!, m[2]!);
}

/// The Latin reading of [headLatin] with the joined postposition: the
/// possessive vowel follows the last vowel, `ı` after a back one and `i`
/// after a front one, as the izafet does (`rûhıyçün`, `dîniyçün`).
String latinIcunForm(String headLatin) {
  final vowel = latinLastVowelBack(headLatin) == true ? 'ı' : 'i';
  return '$headLatin${vowel}yçün';
}
