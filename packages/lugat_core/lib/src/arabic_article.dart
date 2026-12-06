import 'latin_normalizer.dart';
import 'ottoman_form.dart';

/// Arabic sun letters: the article's lam assimilates to them in reading
/// (`السلام` → `es-selâm`), though it is still written.
const Set<String> arabicSunLetters = {
  'ت', 'ث', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص', 'ض', 'ط', 'ظ', 'ل', 'ن', //
};

/// Latin letters that write an assimilated article (`Dârü's-selâm`).
const Set<String> latinSunLetters = {'t', 's', 'd', 'z', 'r', 'ş', 'n', 'l'};

/// The Arabic article as written in Ottoman.
const String arabicArticle = 'ال';

/// Arabic one-letter particles written joined to an article word, by their
/// Latin reading: `ve'l-hasenât` → `والحسنات`.
const Map<String, String> articleParticles = {
  've': 'و',
  'bi': 'ب',
  'li': 'ل',
  'ke': 'ك',
};

/// The Ottoman spelling of the article with an optional [particle] from
/// [articleParticles], to be followed by the word: `ال`, `وال`, `لل`.
String ottomanArticle({String? particle}) => switch (particle) {
      null => arabicArticle,
      'li' => 'لل',
      final p => '${articleParticles[p]}$arabicArticle',
    };

/// A Latin Arabic-article construction read from raw input:
/// `Sahibü'l-Hayrât` is [head] `Sahibü`, [article] `'l-`, [tail] `Hayrât`.
class LatinArticle {
  /// The word before the article with its connecting vowel (`Sahibü`,
  /// `fi`, `ve`); empty for a phrase that starts with the article (`el-`).
  final String head;

  /// The connecting vowel at the end of [head]; empty when [head] is.
  final String vowel;

  /// The article as written (`'l-`, `'s-`, `el-`, `es-`).
  final String article;

  /// The text after the article; it may hold further constructions.
  final String tail;

  /// Creates a construction.
  const LatinArticle(this.head, this.vowel, this.article, this.tail);

  /// [head] without its connecting vowel.
  String get bareHead => head.substring(0, head.length - vowel.length);

  /// The particle in [articleParticles] that [head] is, or null.
  String? get particle {
    final key = latinAccentKey(head);
    return articleParticles.containsKey(key) ? key : null;
  }
}

const String _vowels = 'aeıioöuüâîûAEIİOÖUÜÂÎÛ';

final RegExp _linked = RegExp(
  "^(.*?[$_vowels])(['’](\\p{L})-)(.+)\$",
  unicode: true,
);

final RegExp _standalone = RegExp(r'^([eE](\p{L})-)(.+)$', unicode: true);

/// Reads the first Arabic article in the Latin [word], or null.
///
/// The article counts only when it is `l` or a sun letter equal to the
/// first letter of the next word, so ayn and hamza apostrophes (`va'z-ı`,
/// `Ka'b-ı`) are not read as articles. Reads the raw input: the search keys
/// delete apostrophes and hyphens.
LatinArticle? parseLatinArticle(String word) {
  final linked = _linked.firstMatch(word);
  if (linked != null && _assimilates(linked[3]!, linked[4]!)) {
    final head = linked[1]!;
    return LatinArticle(
        head, head.substring(head.length - 1), linked[2]!, linked[4]!);
  }
  final standalone = _standalone.firstMatch(word);
  if (standalone != null && _assimilates(standalone[2]!, standalone[3]!)) {
    return LatinArticle('', '', standalone[1]!, standalone[3]!);
  }
  return null;
}

bool _assimilates(String letter, String tail) {
  final art = latinAccentKey(letter);
  if (art == 'l') return true;
  if (!latinSunLetters.contains(art)) return false;
  final first = latinAccentKey(tail);
  return first.isNotEmpty && first[0] == art;
}

/// An Arabic-script word split after its article: `والحسنات` is
/// [particle] `ve` and [word] `حسنات`.
class ArabicArticle {
  /// The particle's Latin reading from [articleParticles], or null.
  final String? particle;

  /// The word after the article.
  final String word;

  /// Creates a split word.
  const ArabicArticle(this.particle, this.word);
}

/// Splits the article off the Arabic-script [word], or returns null when it
/// does not start with one. Whether the rest is a word is for the caller to
/// check against the dictionary.
ArabicArticle? parseArabicArticle(String word) {
  word = word.replaceFirst(RegExp('^کال'), 'كال');
  for (final particle in [...articleParticles.keys, null]) {
    final prefix = ottomanArticle(particle: particle);
    if (word.startsWith(prefix) && word.length >= prefix.length + 2) {
      return ArabicArticle(particle, word.substring(prefix.length));
    }
  }
  return null;
}

/// The Latin article letter before [wordLatin], written in Arabic as
/// [wordArabic]: the word's first letter after a sun letter, else `l`.
String _articleLetter(String wordLatin, String wordArabic) {
  if (wordArabic.isEmpty || !arabicSunLetters.contains(wordArabic[0])) {
    return 'l';
  }
  final key = latinAccentKey(wordLatin);
  return key.isNotEmpty && latinSunLetters.contains(key[0]) ? key[0] : 'l';
}

/// The Latin reading of an article and [wordLatin], whose Arabic spelling
/// is [wordArabic]:
/// - after [particle]: `ve'l-hasenât`, `bi's-sıhha`;
/// - [linked] to the word before: `'l-Hayrât`, `'s-selâm`;
/// - otherwise on its own: `el-Hayrât`, `es-selâm`.
String latinArticleForm(String wordLatin, String wordArabic,
    {String? particle, bool linked = false}) {
  final letter = _articleLetter(wordLatin, wordArabic);
  if (particle != null) return "$particle'$letter-$wordLatin";
  return linked ? "'$letter-$wordLatin" : 'e$letter-$wordLatin';
}

const Map<String, String> _shortened = {
  'â': 'a',
  'î': 'i',
  'û': 'u',
  'Â': 'A',
  'Î': 'I',
  'Û': 'U',
};

/// [headLatin] as written before a linked article: a final long vowel is
/// shortened (`fî` → `fi`), a final short vowel stays, and a final consonant
/// takes `u` after a back vowel or `ü` after a front one (`Dâr` → `Dâru`,
/// `sahib` → `sahibü`).
String latinConnective(String headLatin) {
  if (headLatin.isEmpty) return headLatin;
  final last = headLatin[headLatin.length - 1];
  final short = _shortened[last];
  if (short != null) {
    return '${headLatin.substring(0, headLatin.length - 1)}$short';
  }
  if (_vowels.contains(last)) return headLatin;
  return headLatin + (latinLastVowelBack(headLatin) == true ? 'u' : 'ü');
}
