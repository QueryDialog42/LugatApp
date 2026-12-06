import 'dictionary_search.dart';
import 'latin_form.dart';
import 'ottoman_form.dart';
import 'search_keys.dart';

/// One piece of a transliterated sentence: a word or the text between words.
class TransliteratedToken {
  /// The text as it was written in the input.
  final String source;

  /// Whether this token is a word; otherwise it is spacing, punctuation or
  /// digits.
  final bool isWord;

  /// The spellings in the target script, best first. Empty for a word that
  /// could not be found.
  final List<String> options;

  /// How each of [options] reads in Latin, in the same order; null where
  /// there is no reading, empty when [options] is.
  final List<String?> readings;

  /// Creates a token.
  const TransliteratedToken(this.source,
      {required this.isWord, required this.options, this.readings = const []});

  /// Whether the token has a spelling in the target script.
  bool get found => options.isNotEmpty;

  /// Whether the token has more than one spelling to choose from.
  bool get ambiguous => options.length > 1;

  /// The best spelling, or [source] when none was found.
  String get text => options.isEmpty ? source : options.first;
}

/// One spelling of a word in the target script.
class SpellingOption {
  /// The spelling.
  final String text;

  /// The search result the spelling was built from.
  final SearchResult result;

  /// How an Ottoman spelling reads in Latin, from the root's source
  /// spelling and the typed suffixes; null for Latin spellings and when it
  /// cannot be rebuilt.
  final String? reading;

  /// Creates an option.
  const SpellingOption(this.text, this.result, {this.reading});
}

/// A sentence written in the other script, token by token.
class SentenceTransliteration {
  /// Whether the target script is Ottoman (Arabic script); otherwise Latin.
  final bool toOttoman;

  /// The tokens in input order.
  final List<TransliteratedToken> tokens;

  /// Creates a transliteration.
  const SentenceTransliteration(this.toOttoman, this.tokens);

  /// The whole sentence with the best spelling of every token.
  String get text => tokens.map((t) => t.text).join();
}

/// Writes a sentence in the other script, word by word, from dictionary
/// roots and the suffix spellers.
///
/// A sentence with Arabic-script letters is written in Latin, any other in
/// Ottoman. Each word is looked up on its own with [search]; only exact and
/// suffix-stripped hits are used, never skeleton hits, which guess the
/// vowels. A stripped word is spelled with `ottomanInflectedForm` or
/// `latinInflectedForm`, and dropped when they cannot spell every suffix.
/// Nothing is invented: a word without hits keeps its source text and is
/// marked as not found. A Latin word with an izafet hyphen (`edebiyat-ı`) is
/// not spelled yet and is marked as not found.
class SentenceTransliterator {
  /// The dictionary search used for every word.
  final DictionarySearch search;

  /// Maximum number of spellings kept per word.
  final int maxOptions;

  /// Creates a transliterator over [search].
  SentenceTransliterator(this.search, {this.maxOptions = 6});

  static final RegExp _word = RegExp(
    r"[\p{L}\p{M}‌]+(?:['’\-][\p{L}\p{M}‌]+)*",
    unicode: true,
  );

  static final RegExp _izafet = RegExp(r'-y?[ıiuüIİUÜ]$', unicode: true);

  static const Map<String, String> _toOttomanPunctuation = {
    ',': '،',
    ';': '؛',
    '?': '؟',
  };

  static final Map<String, String> _toLatinPunctuation = {
    for (final e in _toOttomanPunctuation.entries) e.value: e.key,
  };

  static const Set<MatchGroup> _usedGroups = {
    MatchGroup.exactSpelling,
    MatchGroup.exactNormalized,
    MatchGroup.stripped,
    MatchGroup.strippedWeak,
  };

  /// Returns [sentence] written in the other script.
  SentenceTransliteration transliterate(String sentence) {
    final toOttoman = !containsArabicScript(sentence);
    final tokens = <TransliteratedToken>[];
    var at = 0;
    for (final m in _word.allMatches(sentence)) {
      if (m.start > at) {
        tokens.add(_separator(sentence.substring(at, m.start), toOttoman));
      }
      final word = m[0]!;
      final passThrough = containsArabicScript(word) == toOttoman;
      final options = passThrough
          ? const <SpellingOption>[]
          : spell(word, toOttoman: toOttoman);
      tokens.add(TransliteratedToken(word,
          isWord: true,
          options: passThrough ? [word] : [for (final o in options) o.text],
          readings: passThrough
              ? const [null]
              : [for (final o in options) o.reading]));
      at = m.end;
    }
    if (at < sentence.length) {
      tokens.add(_separator(sentence.substring(at), toOttoman));
    }
    return SentenceTransliteration(toOttoman, tokens);
  }

  static TransliteratedToken _separator(String text, bool toOttoman) {
    final map = toOttoman ? _toOttomanPunctuation : _toLatinPunctuation;
    final mapped = text.split('').map((c) => map[c] ?? c).join();
    return TransliteratedToken(text, isWord: false, options: [mapped]);
  }

  /// Returns the spellings of the single [word] in the target script, best
  /// first, each with the search result it was built from.
  List<SpellingOption> spell(String word, {required bool toOttoman}) {
    if (toOttoman && _izafet.hasMatch(word)) return const [];
    final results = [
      for (final r in search.search(word))
        if (_usedGroups.contains(r.group)) r,
    ];
    bool sensed(SearchResult r) => r.entries.any((e) => e.senseCount > 0);
    final ranked = [
      ...results.where(sensed),
      ...results.where((r) => !sensed(r)),
    ];
    final options = <SpellingOption>[];
    final seen = <String>{};
    for (final r in ranked) {
      final spelling = toOttoman ? _ottoman(r) : _latin(r);
      if (spelling == null || spelling.trim().isEmpty) continue;
      if (!seen.add(_sameLook(spelling))) continue;
      options.add(SpellingOption(spelling, r,
          reading: toOttoman ? _reading(r, word) : null));
      if (options.length == maxOptions) break;
    }
    return options;
  }

  static String? _ottoman(SearchResult r) {
    final arabic = r.primary.arabic;
    if (arabic == null) return null;
    final c = r.candidate;
    return c == null ? arabic : ottomanInflectedForm(arabic, c);
  }

  static String? _reading(SearchResult r, String word) {
    final latin = r.primary.latinDisplay;
    if (latin == null) return null;
    final c = r.candidate;
    return c == null ? latin : latinReading(latin, c, typed: word);
  }

  static String? _latin(SearchResult r) {
    final latin = r.primary.latinDisplay;
    if (latin == null) return null;
    final c = r.candidate;
    if (c == null || c.suffixes.isEmpty) return latin;
    return latinInflectedForm(latin, c);
  }

  /// Folds letters that are drawn alike, so two spellings that look the
  /// same are offered once.
  static String _sameLook(String s) =>
      s.replaceAll('ک', 'ك').replaceAll('ى', 'ی');
}
