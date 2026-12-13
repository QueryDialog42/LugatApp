import 'arabic_article.dart';
import 'arabic_normalizer.dart';
import 'arabic_suffixes.dart';
import 'dictionary_search.dart';
import 'icun.dart';
import 'izafet.dart';
import 'latin_form.dart';
import 'latin_normalizer.dart';
import 'latin_suffixes.dart';
import 'ottoman_form.dart';
import 'pronoun.dart';
import 'search_keys.dart';
import 'tenvin.dart';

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
/// marked as not found. An Ottoman alternative is offered only when the
/// dictionary spells the best option's word another way: the same root and
/// the same suffixes, never another analysis of the typed letters (user
/// rule). Arabic article constructions and the Persian izafet
/// are read from their words (`arabic_article.dart`, `izafet.dart`); an
/// izafet that Arabic script does not write is never added. A written
/// tenvin is read on the word's head (`tenvin.dart`), and so is a joined
/// `içün` (`icun.dart`). A vav written
/// on its own is the conjunction [conjunctionVe], then the Persian
/// conjunction ([persianConjunction]); a Latin Persian conjunction
/// ([persianConjunctions]) is written as a vav.
class SentenceTransliterator {
  /// The Latin reading of a vav written on its own (user rule).
  static const String conjunctionVe = 've';

  /// The Latin spellings of the Persian conjunction, written as a vav on
  /// its own: `aşk u muhabbet`, `leyl ü nehâr`, `dânâ vü bînâ`.
  static const Set<String> persianConjunctions = {'u', 'ü', 'vu', 'vü'};

  static const String _vav = 'و';

  /// Rules of the copula on a noun (`bâk` + `tı`). A word read only as a
  /// noun with the copula ranks with the words without senses, so a verb
  /// that has only hidden pivot senses comes first: `baktı` is `bakmak` +
  /// past, not `bâk` + copula.
  static const Set<String> _copulaRules = {
    'cop-past',
    'cop3',
    'cop-evid',
    'cop-cond',
    'cop-ken',
  };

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

  static const Map<String, String> _toOttomanPunctuation = {
    ',': '،',
    ';': '؛',
    '?': '؟',
  };

  static final Map<String, String> _toLatinPunctuation = {
    for (final e in _toOttomanPunctuation.entries) e.value: e.key,
  };

  static final Set<String> _foreignRules = {
    for (final s in latinSuffixes)
      if (s.foreign) s.rule,
    for (final s in arabicSuffixes)
      if (s.foreign) s.rule,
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
    final linked = <int, List<String>>{};
    final heads = Set<TransliteratedToken>.identity();
    var at = 0;
    for (final m in _word.allMatches(sentence)) {
      if (m.start > at) {
        tokens.add(_separator(sentence.substring(at, m.start), toOttoman));
      }
      final word = m[0]!;
      if (containsArabicScript(word) == toOttoman) {
        tokens.add(TransliteratedToken(word,
            isWord: true, options: [word], readings: const [null]));
      } else if (toOttoman) {
        final conjunction = _ottomanConjunction(word);
        if (conjunction != null) {
          tokens.add(conjunction);
        } else {
          tokens.addAll(_toOttomanWord(word));
        }
      } else {
        final (token, link, head) = _toLatinWord(word);
        if (link != null) linked[tokens.length] = link;
        if (head) heads.add(token);
        tokens.add(token);
      }
      at = m.end;
    }
    if (at < sentence.length) {
      tokens.add(_separator(sentence.substring(at), toOttoman));
    }
    return SentenceTransliteration(
        toOttoman,
        toOttoman
            ? tokens
            : _offerPersianConjunction(_offerUnwrittenIzafet(
                _joinPhrases(_joinArticles(tokens, linked, heads)))));
  }

  /// Joins two Arabic-script words with a space between them into one when
  /// the dictionary has them as one headword (`مغفورٌ له` → `Mağfûrun Leh`).
  /// A vav on its own is never joined: it reads ve (user rule).
  List<TransliteratedToken> _joinPhrases(List<TransliteratedToken> tokens) {
    final out = <TransliteratedToken>[];
    for (final t in tokens) {
      if (out.length < 2 ||
          !t.isWord ||
          !_joinable(t) ||
          out.last.isWord ||
          out.last.source.isEmpty ||
          out.last.source.trim().isNotEmpty ||
          out.last.source.contains('\n') ||
          !out[out.length - 2].isWord ||
          !_joinable(out[out.length - 2])) {
        out.add(t);
        continue;
      }
      final prev = out[out.length - 2];
      final phrase = [
        for (final o in spell('${prev.source} ${t.source}', toOttoman: false))
          if (_exact(o)) o,
      ];
      if (phrase.isEmpty) {
        out.add(t);
        continue;
      }
      final space = out.last.source;
      out
        ..removeLast()
        ..removeLast()
        ..add(_wordToken('${prev.source}$space${t.source}', phrase));
    }
    return out;
  }

  static bool _joinable(TransliteratedToken t) =>
      containsArabicScript(t.source) &&
      arabicRootKey(t.source) != arabicRootKey(_vav);

  /// The vav token of a Latin Persian conjunction (`ü`, `vü`), or null when
  /// [word] is not one. The vav comes first, any other spellings follow.
  TransliteratedToken? _ottomanConjunction(String word) {
    if (!persianConjunctions.contains(latinAccentKey(word))) return null;
    final others = [
      for (final o in spell(word, toOttoman: true))
        if (_sameLook(o.text) != _vav) o,
    ];
    return TransliteratedToken(word,
        isWord: true,
        options: [_vav, for (final o in others) o.text],
        readings: [word, for (final o in others) o.reading]);
  }

  /// Adds the Persian conjunction as the second option of a vav written on
  /// its own between two words, after [conjunctionVe] (user rule). Its
  /// form follows the best reading of the word before: `u` or `ü` after a
  /// consonant, `vu` or `vü` after a vowel, by the last vowel's harmony
  /// (`aşk u muhabbet`, `leyl ü nehâr`, `dânâ vü bînâ`).
  List<TransliteratedToken> _offerPersianConjunction(
      List<TransliteratedToken> tokens) {
    return [
      for (final (i, t) in tokens.indexed)
        if (i >= 2 &&
            i + 2 < tokens.length &&
            t.isWord &&
            arabicRootKey(t.source) == arabicRootKey(_vav) &&
            tokens[i - 2].isWord &&
            tokens[i - 2].found &&
            !tokens[i - 1].isWord &&
            tokens[i - 1].source.trim().isEmpty &&
            !tokens[i + 1].isWord &&
            tokens[i + 1].source.trim().isEmpty &&
            tokens[i + 2].isWord)
          _withPersianConjunction(t, tokens[i - 2].text)
        else
          t,
    ];
  }

  static TransliteratedToken _withPersianConjunction(
      TransliteratedToken t, String before) {
    final back = latinLastVowelBack(before);
    if (back == null) return t;
    final key = latinAccentKey(before);
    final afterVowel = _latinVowelKeys.contains(key[key.length - 1]);
    final conjunction = '${afterVowel ? 'v' : ''}${back ? 'u' : 'ü'}';
    final rest = [
      for (final o in t.options)
        if (o != conjunctionVe && latinAccentKey(o) != conjunction) o,
    ];
    return TransliteratedToken(t.source, isWord: true, options: [
      if (t.options.contains(conjunctionVe)) conjunctionVe,
      conjunction,
      ...rest,
    ]);
  }

  static const String _latinVowelKeys = 'aeıioöuü';

  static TransliteratedToken _wordToken(
          String source, List<SpellingOption> options) =>
      TransliteratedToken(source,
          isWord: true,
          options: [for (final o in options) o.text],
          readings: [for (final o in options) o.reading]);

  static bool _exact(SpellingOption o) => o.result.candidate == null;

  /// Whether [o] is a dictionary word as the dictionary spells it, not a
  /// reading built on it (`Mağfûrun`, `nâme-i`, `rûhıyçün`).
  static bool _plainEntry(SpellingOption o) =>
      _exact(o) && o.text == o.result.primary.latinDisplay;

  /// The Ottoman tokens of the Latin [word]. An Arabic article construction
  /// that is not a dictionary headword (`Sahibü'l-Hayrât`) is split into its
  /// words, each spelled on its own, with the article joined to the word
  /// after it: `صاحب` + ` ` + `الخيرات`.
  List<TransliteratedToken> _toOttomanWord(String word) {
    final whole = spell(word, toOttoman: true);
    if (whole.any(_exact)) return [_wordToken(word, whole)];
    final pieces = <TransliteratedToken>[];
    var rest = word;
    var source = '';
    String? prefix;
    String? particle;
    for (var a = parseLatinArticle(rest);
        a != null;
        a = parseLatinArticle(rest)) {
      if (a.head.isEmpty) {
        if (prefix != null) break;
        source = a.article;
        prefix = ottomanArticle();
      } else if (prefix == null && a.particle != null) {
        particle = a.particle;
        source = a.head + a.article;
        prefix = ottomanArticle(particle: particle);
      } else {
        final head = spell(a.head, toOttoman: true).where(_exact).toList();
        pieces
          ..add(_articlePiece(
              source + a.head,
              head.isNotEmpty ? head : spell(a.bareHead, toOttoman: true),
              prefix,
              particle))
          ..add(const TransliteratedToken('', isWord: false, options: [' ']));
        source = a.article;
        prefix = ottomanArticle();
        particle = null;
      }
      rest = a.tail;
    }
    if (prefix == null) return [_wordToken(word, whole)];
    pieces.add(_articlePiece(
        source + rest, spell(rest, toOttoman: true), prefix, particle));
    return pieces;
  }

  static TransliteratedToken _articlePiece(String source,
      List<SpellingOption> options, String? prefix, String? particle) {
    if (prefix == null) return _wordToken(source, options);
    return TransliteratedToken(source, isWord: true, options: [
      for (final o in options) '$prefix${o.text}'
    ], readings: [
      for (final o in options)
        o.reading == null
            ? null
            : latinArticleForm(o.reading!, o.text, particle: particle),
    ]);
  }

  /// The Latin token of the Arabic-script [word], its options as linked to
  /// the word before (`'l-Hayrât`) or null when it cannot be linked, and
  /// whether an article word after it may link to it: its best reading is
  /// a dictionary word as the dictionary spells it, or a linked article word.
  ///
  /// A word that is not in the dictionary but starts with the article
  /// (`الخيرات`, `والحسنات`) is read as the article and a dictionary word.
  /// Readings of the whole word come first: Turkish `el` is written `ال`
  /// (`النده` elinde). Only a plain `ال` word without such readings can be
  /// linked, so a chosen option never glues two words together.
  (TransliteratedToken, List<String>?, bool) _toLatinWord(String word) {
    final whole = spell(word, toOttoman: false);
    final a = whole.any(_exact) ? null : parseArabicArticle(word);
    final tail =
        a == null ? const <SpellingOption>[] : spell(a.word, toOttoman: false);
    if (a == null || tail.isEmpty) {
      return (
        _wordToken(word, whole),
        null,
        whole.isNotEmpty && _plainEntry(whole.first)
      );
    }
    final options = <String>{
      for (final o in whole) o.text,
      for (final o in tail)
        latinArticleForm(o.text, a.word, particle: a.particle),
    }.take(maxOptions).toList();
    final link = a.particle == null && whole.isEmpty
        ? [
            for (final o in tail)
              latinArticleForm(o.text, a.word, linked: true),
          ]
        : null;
    return (
      TransliteratedToken(word, isWord: true, options: options),
      link,
      link != null
    );
  }

  /// Joins Arabic article words to the found word before them: a phrase the
  /// dictionary has (`دار السلام`) becomes its headword, otherwise the word
  /// before takes its connecting vowel and the space goes (`sahibü'l-Hayrât`).
  List<TransliteratedToken> _joinArticles(List<TransliteratedToken> tokens,
      Map<int, List<String>> linked, Set<TransliteratedToken> heads) {
    final out = <TransliteratedToken>[];
    for (final (i, t) in tokens.indexed) {
      final article = t.isWord ? parseArabicArticle(t.source) : null;
      if (article == null ||
          article.particle != null ||
          out.length < 2 ||
          out.last.isWord ||
          out.last.source.trim().isNotEmpty) {
        out.add(t);
        continue;
      }
      final prev = out[out.length - 2];
      if (!heads.contains(prev)) {
        out.add(t);
        continue;
      }
      final phrase = [
        for (final o in spell('${prev.source} ${t.source}', toOttoman: false))
          if (_exact(o)) o.text,
      ];
      final link = linked[i];
      if (phrase.isNotEmpty) {
        final source = prev.source + out.last.source + t.source;
        final joined =
            TransliteratedToken(source, isWord: true, options: phrase);
        heads.add(joined);
        out
          ..removeLast()
          ..removeLast()
          ..add(joined);
      } else if (link != null) {
        out[out.length - 2] = TransliteratedToken(prev.source,
            isWord: true,
            options: [for (final o in prev.options) latinConnective(o)]);
        out.last = TransliteratedToken(out.last.source,
            isWord: false, options: const ['']);
        final joined =
            TransliteratedToken(t.source, isWord: true, options: link);
        heads.add(joined);
        out.add(joined);
      } else {
        out.add(t);
      }
    }
    return out;
  }

  /// Adds `-i` as the last option of a word ending in a silent h that has
  /// an exact hit and is followed by another word (`نامه همایون` → `nâme`,
  /// or `nâme-i` on a tap). Written unchanged, such an izafet cannot be
  /// seen, and UD BOUN reads only 44 of 1,298 such words with it, so it is
  /// never first (user decision).
  List<TransliteratedToken> _offerUnwrittenIzafet(
      List<TransliteratedToken> tokens) {
    return [
      for (final (i, t) in tokens.indexed)
        if (i + 2 < tokens.length &&
            t.isWord &&
            t.found &&
            !t.source.contains(' ') &&
            const {'ه', 'ة'}.contains(t.source[t.source.length - 1]) &&
            !tokens[i + 1].isWord &&
            tokens[i + 1].source.trim().isEmpty &&
            tokens[i + 1].text.isNotEmpty &&
            tokens[i + 2].isWord)
          _withIzafet(t)
        else
          t,
    ];
  }

  TransliteratedToken _withIzafet(TransliteratedToken t) {
    final head =
        _spellWord(t.source, toOttoman: false, exactOnly: true).firstOrNull;
    if (head == null) return t;
    final form = latinIzafetForm(head.text, t.source);
    if (t.options.contains(form)) return t;
    return TransliteratedToken(t.source,
        isWord: true, options: [...t.options, form], readings: t.readings);
  }

  static TransliteratedToken _separator(String text, bool toOttoman) {
    final map = toOttoman ? _toOttomanPunctuation : _toLatinPunctuation;
    final mapped = text.split('').map((c) => map[c] ?? c).join();
    return TransliteratedToken(text, isWord: false, options: [mapped]);
  }

  /// Returns the spellings of the single [word] in the target script, best
  /// first, each with the search result it was built from.
  ///
  /// A Latin izafet word (`edebiyât-ı`) is spelled from its head. An
  /// Arabic-script word whose izafet is written (`نامۀ`, `معنای`) also reads
  /// as head + izafet: first when it is marked on ه (`ۀ`, `هٔ`), otherwise
  /// after any exact hit of the whole word (`سرای` is serây).
  List<SpellingOption> spell(String word, {required bool toOttoman}) {
    if (toOttoman) {
      final izafet = parseLatinIzafet(word);
      if (izafet != null) return _ottomanIzafet(izafet);
      final whole = _spellWord(word, toOttoman: true);
      final icun = parseLatinIcun(word);
      if (icun == null) return whole;
      return _withIcun(whole, [
        for (final o in _izafetHeads(icun.head, toOttoman: true))
          SpellingOption('${o.text}$arabicJoinedIcun', o.result,
              reading: o.reading == null ? null : latinIcunForm(o.reading!)),
      ]);
    }
    final whole = _spellWord(word, toOttoman: false);
    final icun = parseArabicIcun(word);
    if (icun != null) {
      return _withIcun(whole, [
        for (final o in _izafetHeads(icun.head, toOttoman: false))
          SpellingOption(latinIcunForm(o.text), o.result),
      ]);
    }
    final tenvin = parseArabicTenvin(word);
    if (tenvin != null) return _latinTenvin(tenvin, whole);
    final head = arabicIzafetHead(word);
    if (head == null) return whole;
    final izafet = [
      for (final o in _izafetHeads(head, toOttoman: false))
        SpellingOption(latinIzafetForm(o.text, head), o.result),
    ];
    final seen = <String>{};
    return [
      for (final o in [
        if (!izafetMarked(word)) ...whole.where(_exact),
        ...izafet,
        ...whole,
      ])
        if (seen.add(o.text)) o,
    ].take(maxOptions).toList();
  }

  /// [whole] with the [icun] spellings of a joined `içün` after its exact
  /// hits and before its other spellings.
  List<SpellingOption> _withIcun(
      List<SpellingOption> whole, List<SpellingOption> icun) {
    final seen = <String>{};
    return [
      for (final o in [...whole.where(_exact), ...icun, ...whole])
        if (seen.add(_sameLook(o.text))) o,
    ].take(maxOptions).toList();
  }

  /// The readings of a word with a written tenvin, best first: dictionary
  /// readings of the whole word that already end in it (`Nisbeten`), then
  /// the head read with it (`Mağfûr` → `Mağfûrun`), then the other readings
  /// of the whole word.
  List<SpellingOption> _latinTenvin(
      ArabicTenvin tenvin, List<SpellingOption> whole) {
    final ending = latinAccentKey(latinTenvinForm('', '', tenvin.mark));
    bool read(SpellingOption o) => latinAccentKey(o.text).endsWith(ending);
    final wholeKeys = {for (final o in whole) latinAccentKey(o.text)};
    final seen = <String>{};
    return [
      for (final o in [
        ...whole.where(read),
        for (final h in _izafetHeads(tenvin.head, toOttoman: false))
          if (!(read(h) && wholeKeys.contains(latinAccentKey(h.text))))
            SpellingOption(
                latinTenvinForm(h.text, tenvin.head, tenvin.mark), h.result),
        ...whole,
      ])
        if (seen.add(latinAccentKey(o.text))) o,
    ].take(maxOptions).toList();
  }

  /// The spellings of an izafet head: an uninflected noun, so exact hits
  /// only, unless there are none.
  List<SpellingOption> _izafetHeads(String head, {required bool toOttoman}) {
    final exact = _spellWord(head, toOttoman: toOttoman, exactOnly: true);
    return exact.isNotEmpty ? exact : _spellWord(head, toOttoman: toOttoman);
  }

  List<SpellingOption> _ottomanIzafet(LatinIzafet izafet) {
    final seen = <String>{};
    return [
      for (final o in _izafetHeads(izafet.head, toOttoman: true))
        for (final form in ottomanIzafetForms(o.text, headLatin: o.reading))
          if (seen.add(_sameLook(form)))
            SpellingOption(form, o.result,
                reading:
                    o.reading == null ? null : '${o.reading}${izafet.suffix}'),
    ].take(maxOptions).toList();
  }

  List<SpellingOption> _spellWord(String word,
      {required bool toOttoman, bool exactOnly = false}) {
    final results = [
      for (final r in search.search(word))
        if (_usedGroups.contains(r.group) &&
            (!exactOnly ||
                r.candidate == null &&
                    !listedPronounForms.containsValue(r.primary.latinDisplay)))
          r,
    ];
    bool sensed(SearchResult r) => r.entries.any((e) => e.senseCount > 0);
    int tier(SearchResult r) {
      final c = r.candidate;
      if (c == null) {
        if (isListedPronoun(r.primary.latinDisplay, word)) {
          return 0;
        }
        return (r.group == MatchGroup.exactSpelling ? 0 : 2) +
            (sensed(r) ? 0 : 1);
      }
      if (r.group == MatchGroup.exactNormalized) return 1;
      if (c.rules.any(_foreignRules.contains)) return sensed(r) ? 5 : 6;
      if (c.rules.every(_copulaRules.contains)) return 6;
      return sensed(r) ? 4 : 6;
    }

    final ranked = [
      for (var t = 0; t <= 6; t++) ...results.where((r) => tier(r) == t),
    ];
    final options = <SpellingOption>[];
    final seen = <String>{};
    SearchResult? best;
    for (final r in ranked) {
      if (toOttoman && best != null && !_sameWord(best, r)) continue;
      final spelling = toOttoman ? _ottoman(r) : _latin(r);
      if (spelling == null || spelling.trim().isEmpty) continue;
      if (!seen.add(_sameLook(spelling))) continue;
      best ??= r;
      options.add(SpellingOption(spelling, r,
          reading: toOttoman ? _reading(r, word) : null));
      if (options.length == maxOptions) break;
    }
    if (!toOttoman && arabicRootKey(word) == arabicRootKey(_vav)) {
      final ve = options.indexWhere((o) => o.text == conjunctionVe);
      if (ve > 0) options.insert(0, options.removeAt(ve));
    }
    return options;
  }

  /// Whether [a] and [b] are the same word: the same root by
  /// [latinAccentKey] of its Latin spelling and the same suffix analysis,
  /// so they differ only in how the dictionary spells the root in Arabic
  /// script (user rule). A pronoun form (`saña`, `benden`) is never the same
  /// word as an entry that reads alike (`Sanâ`, `beñ` + `den`).
  static bool _sameWord(SearchResult a, SearchResult b) {
    final la = a.primary.latinDisplay;
    final lb = b.primary.latinDisplay;
    if (la == null || lb == null) return identical(a, b);
    if (la != lb &&
        (listedPronounForms.containsValue(la) ||
            isPronounForm(la, a.candidate))) {
      return false;
    }
    if (latinAccentKey(la) != latinAccentKey(lb)) return false;
    final ca = a.candidate;
    final cb = b.candidate;
    if (ca == null || cb == null) return ca == null && cb == null;
    return _sameList(ca.rules, cb.rules) && _sameList(ca.suffixes, cb.suffixes);
  }

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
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
