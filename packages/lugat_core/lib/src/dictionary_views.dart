import 'dart:collection';
import 'dart:convert';

import 'package:sqlite3/common.dart';

import '../lugat_core.dart';
import '../sqlite_index.dart';
import 'entry_header_data.dart';
import 'labels.dart';

/// One sense of an entry, as displayed.
class SenseView {
  /// Turkish glosses of the sense.
  final List<String> glosses;

  /// Headwords this sense refers to as a form or alternative of.
  final List<String> seeAlso;

  /// Source tags of the sense, e.g. `en-pivot`.
  final List<String> tags;

  /// Creates a sense view.
  const SenseView(this.glosses, this.seeAlso, {this.tags = const []});

  /// Tag of senses whose Turkish glosses were mapped from English glosses
  /// through the Wiktionary translation tables.
  static const String pivotTag = 'en-pivot';

  /// Whether the Turkish glosses were mapped through the translation tables
  /// and still need human verification.
  bool get isPivotMeaning => glosses.isNotEmpty && tags.contains(pivotTag);

  /// The displayed text: glosses, then `(bkz. …)`; a sense with only a
  /// reference reads `bkz. …`.
  String get text {
    final see = seeAlso.join(', ');
    if (glosses.isEmpty) return see.isEmpty ? '' : 'bkz. $see';
    return [glosses.join('; '), if (see.isNotEmpty) '(bkz. $see)'].join(' ');
  }
}

/// One source attribution of an entry.
class SourceView {
  /// Source name.
  final String source;

  /// Source license.
  final String license;

  /// Creates a source view.
  const SourceView(this.source, this.license);
}

/// Everything shown for one dictionary entry.
class EntryView {
  /// Entry id.
  final int id;

  /// Arabic-script spelling, if any.
  final String? arabic;

  /// Vocalized Arabic spellings the source gave in place of a transliteration.
  final List<String> arabicVocalized;

  /// Displayed Latin spelling, if any.
  final String? latin;

  /// Word class code from the source, e.g. `noun`.
  final String? pos;

  /// Etymology labels from the source, e.g. `Arapça`.
  final List<String> etymology;

  /// Turkish senses; empty when the entry has no Turkish meaning.
  final List<SenseView> senses;

  /// Source attributions.
  final List<SourceView> sources;

  /// Creates an entry view.
  const EntryView({
    required this.id,
    required this.arabic,
    required this.arabicVocalized,
    required this.latin,
    required this.pos,
    required this.etymology,
    required this.senses,
    required this.sources,
  });

  /// The displayed Latin spelling, or [missing] with a note when the source
  /// gives none.
  String get latinLine =>
      latin ?? '$missing (${EntryHeaderData.notTransliterated})';

  /// Etymology and word class, e.g. `Arapça • İsim`.
  String get metaLine {
    final origin = etymology.isEmpty ? missing : etymology.join(', ');
    return '$origin • ${posLabel(pos)}';
  }

  /// The numbered sense texts, e.g. `1. kalem`.
  List<String> get senseLines =>
      [for (final (i, s) in senses.indexed) '${i + 1}. ${s.text}'];

  /// Whether a sense was mapped through the translation tables and still
  /// needs [EntryHeaderData.pivotNote].
  bool get hasPivotMeaning => senses.any((s) => s.isPivotMeaning);
}

/// One ranked result: merged entries and how they matched.
class ResultView {
  /// How the best entry matched the query.
  final MatchGroup group;

  /// Merged entries, best first.
  final List<EntryView> entries;

  /// The query's Ottoman spelling when a stripped root was found.
  final String? derivedOttoman;

  /// The Latin spelling of an Arabic-script query when a stripped root was
  /// found; the root's Latin spelling when a suffix has no Latin form.
  final String? derivedLatin;

  /// Creates a result view.
  const ResultView(
    this.group,
    this.entries, {
    this.derivedOttoman,
    this.derivedLatin,
  });
}

/// Dictionary lookups used by the UI.
abstract interface class Dictionary {
  /// Returns ranked results for [query].
  List<ResultView> search(String query);

  /// Whether [query] may be a word cut off inside a suffix (`yapd` on the
  /// way to `yapdıklar`), so a query without results is still being typed
  /// rather than not found.
  bool awaitsSuffix(String query);
}

/// One piece of a transliterated sentence, as displayed.
class WordView {
  /// The text as it was written in the input, as displayed.
  final String source;

  /// Whether this piece is a word; otherwise it is spacing or punctuation.
  final bool isWord;

  /// The displayed spellings in the target script, best first; empty for a
  /// word that was not found. A spelling with kâf-ı nûnî (ڭ) is shown with a
  /// plain kef and followed by its ڭ form as an alternative.
  final List<String> options;

  /// How each of [options] reads in Latin, in the same order; null where
  /// there is none. Only Ottoman options have readings.
  final List<String?> readings;

  /// Creates a word view.
  const WordView(
    this.source, {
    required this.isWord,
    required this.options,
    this.readings = const [],
  });

  /// The Latin reading of option [i], or null.
  String? readingOf(int i) => i < readings.length ? readings[i] : null;

  /// Whether the word has a spelling in the target script.
  bool get found => options.isNotEmpty;

  /// Whether the word has more than one spelling to choose from.
  bool get ambiguous => options.length > 1;

  /// This word without its kâf-ı nûnî (ڭ) spellings, with their readings,
  /// for a font that writes ڭ only as a plain kef.
  WordView withoutKafINuni() {
    final keep = [
      for (final (i, o) in options.indexed)
        if (!hasKafINuni(o)) i,
    ];
    if (keep.length == options.length) return this;
    return WordView(
      source,
      isWord: isWord,
      options: [for (final i in keep) options[i]],
      readings: [for (final i in keep) readingOf(i)],
    );
  }
}

/// A sentence written in the other script, as displayed.
class SentenceView {
  /// Whether the target script is Ottoman; otherwise Latin.
  final bool toOttoman;

  /// The pieces of the sentence in input order.
  final List<WordView> words;

  /// Creates a sentence view.
  const SentenceView(this.toOttoman, this.words);

  /// This sentence without kâf-ı nûnî (ڭ) spellings; see
  /// [WordView.withoutKafINuni].
  SentenceView withoutKafINuni() =>
      SentenceView(toOttoman, [for (final w in words) w.withoutKafINuni()]);
}

/// Writes sentences in the other script; shows spelling, never meanings.
abstract interface class SentenceTranslator {
  /// Returns [sentence] written in the other script.
  SentenceView transliterate(String sentence);
}

/// A [Dictionary] backed by the bundled SQLite DB.
class SqliteDictionary implements Dictionary, SentenceTranslator {
  final CommonDatabase _db;
  final SqliteDictionaryIndex _index;
  final DictionarySearch _search;
  final CommonPreparedStatement _entry;
  final CommonPreparedStatement _senses;
  final CommonPreparedStatement _vocalized;
  final CommonPreparedStatement _sources;
  final LinkedHashMap<int, EntryView> _views = LinkedHashMap();

  /// Maximum number of entry views kept between queries.
  static const int viewCacheSize = 512;

  /// Wraps an open dictionary [db]; closing this dictionary closes [db].
  factory SqliteDictionary(CommonDatabase db) {
    final index = SqliteDictionaryIndex(db);
    return SqliteDictionary._(db, index, index.search());
  }

  SqliteDictionary._(this._db, this._index, this._search)
      : _entry = _db.prepare(
          'SELECT arabic, latin_display, pos, etymology FROM entries WHERE id = ?',
        ),
        _senses = _db.prepare(
          'SELECT glosses, tags, form_of, alt_of FROM senses '
          'WHERE entry_id = ? ORDER BY ord',
        ),
        _vocalized = _db.prepare(
          'SELECT text FROM arabic_vocalized WHERE entry_id = ? ORDER BY ord',
        ),
        _sources = _db.prepare(
          'SELECT s.source, s.license FROM provenance p '
          'JOIN sources s ON s.id = p.source_id '
          'WHERE p.entry_id = ? ORDER BY p.ord',
        );

  @override
  List<ResultView> search(String query) => [
        for (final r in _search.search(query))
          ResultView(
            r.group,
            [for (final e in r.entries) _view(e.id)],
            derivedOttoman: _display(r.derivedOttoman),
            derivedLatin: r.derivedLatin,
          ),
      ];

  @override
  bool awaitsSuffix(String query) => _search.awaitsSuffix(query);

  late final SentenceTransliterator _transliterator = SentenceTransliterator(
    CachedDictionarySearch(_search),
  );

  @override
  SentenceView transliterate(String sentence) {
    final t = _transliterator.transliterate(sentence);
    return SentenceView(t.toOttoman, [
      for (final w in t.tokens) _wordView(w),
    ]);
  }

  static WordView _wordView(TransliteratedToken w) {
    final options = <String>[];
    final readings = <String?>[];
    void add(String option, String? reading) {
      if (options.contains(option)) return;
      options.add(option);
      readings.add(reading);
    }

    for (final (i, o) in w.options.indexed) {
      final reading = i < w.readings.length ? w.readings[i] : null;
      add(ottomanDisplay(o), reading);
      if (hasKafINuni(o)) add(ottomanDisplayKeepingKafINuni(o), reading);
    }
    return WordView(
      ottomanDisplay(w.source),
      isWord: w.isWord,
      options: options,
      readings: readings,
    );
  }

  EntryView _view(int id) {
    final cached = _views.remove(id);
    if (cached != null) return _views[id] = cached;
    final view = _load(id);
    _views[id] = view;
    if (_views.length > viewCacheSize) _views.remove(_views.keys.first);
    return view;
  }

  EntryView _load(int id) {
    final e = _entry.select([id]).single;
    return EntryView(
      id: id,
      arabic: _display(e['arabic'] as String?),
      arabicVocalized: [
        for (final r in _vocalized.select([id]))
          ottomanDisplay(r['text'] as String),
      ],
      latin: e['latin_display'] as String?,
      pos: e['pos'] as String?,
      etymology: _strings(e['etymology'] as String?),
      senses: [
        for (final s in _senses.select([id]))
          SenseView(
            [
              for (final g in _strings(s['glosses'] as String?))
                ottomanDisplay(g),
            ],
            [
              for (final w in [
                ..._words(s['form_of'] as String?),
                ..._words(s['alt_of'] as String?),
              ])
                ottomanDisplay(w),
            ],
            tags: _strings(s['tags'] as String?),
          ),
      ],
      sources: [
        for (final s in _sources.select([id]))
          SourceView(s['source'] as String, s['license'] as String),
      ],
    );
  }

  static String? _display(String? text) =>
      text == null ? null : ottomanDisplay(text);

  static List<String> _strings(String? json) =>
      json == null ? const [] : (jsonDecode(json) as List).cast<String>();

  static List<String> _words(String? json) {
    if (json == null) return const [];
    return [
      for (final x in jsonDecode(json) as List)
        if (x is Map && x['word'] is String) x['word'] as String,
    ];
  }

  /// Releases statements and closes the DB.
  void close() {
    for (final s in [_entry, _senses, _vocalized, _sources]) {
      s.close();
    }
    _index.close();
    _db.close();
  }
}
