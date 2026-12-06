/// The JSON line protocol between the Lügât GNOME Shell extension and the
/// dictionary.
///
/// Every request is one JSON object per line with an `id` and an `op`; every
/// answer echoes the `id` and carries either the result fields or `error`.
/// All text is ready to display: Ottoman spellings already went through
/// `ottomanDisplay`, and only Turkish senses are included.
library;

import 'package:lugat_core/dictionary_view.dart';

/// Answers requests of the GNOME Shell extension from a [SqliteDictionary].
class HelperProtocol {
  /// The dictionary the answers come from.
  final SqliteDictionary dictionary;

  /// Creates a protocol over [dictionary].
  HelperProtocol(this.dictionary);

  /// The line written once the dictionary is open.
  static const Map<String, Object?> ready = {'ready': true};

  /// Answers one decoded [request].
  ///
  /// `{"op": "search", "q": …}` gives [search]; `{"op": "translate",
  /// "text": …}` gives [translate].
  Map<String, Object?> handle(Object? request) {
    if (request is! Map)
      return {'id': null, 'error': 'request is not an object'};
    final id = request['id'];
    try {
      final result = switch (request['op']) {
        'search' => search(_string(request, 'q')),
        'translate' => translate(_string(request, 'text')),
        final op => throw FormatException('unknown op: $op'),
      };
      return {'id': id, ...result};
    } on FormatException catch (e) {
      return {'id': id, 'error': e.message};
    }
  }

  /// What the search screen shows for [text].
  ///
  /// `state` is `empty`, `found`, `awaitingSuffix` or `notFound`. `header`
  /// is the large entry header (null when empty); `rest` lists the other
  /// results, each a list of merged entries.
  Map<String, Object?> search(String text) {
    final query = text.trim();
    if (query.isEmpty) {
      return {'query': '', 'state': 'empty', 'header': null, 'rest': const []};
    }
    final results = dictionary.search(query);
    final String state;
    final EntryHeaderData header;
    if (results.isNotEmpty) {
      state = 'found';
      header = EntryHeaderData.fromResult(results.first, query: query);
    } else if (dictionary.awaitsSuffix(query)) {
      state = 'awaitingSuffix';
      header = EntryHeaderData.awaitingSuffix(query);
    } else {
      state = 'notFound';
      header = EntryHeaderData.notFound(query);
    }
    return {
      'query': query,
      'state': state,
      'header': _header(header),
      'rest': [
        for (final r in results.skip(1)) [for (final e in r.entries) _entry(e)],
      ],
    };
  }

  /// [text] written in the other script, word by word.
  Map<String, Object?> translate(String text) {
    if (text.trim().isEmpty) return {'toOttoman': true, 'words': const []};
    final sentence = dictionary.transliterate(text);
    return {
      'toOttoman': sentence.toOttoman,
      'words': [
        for (final w in sentence.words)
          {
            'source': w.source,
            'isWord': w.isWord,
            'options': w.options,
            'readings': [
              for (var i = 0; i < w.options.length; i++) w.readingOf(i),
            ],
          },
      ],
    };
  }

  static Map<String, Object?> _header(EntryHeaderData h) => {
        'latin': h.latin,
        'ottoman': h.ottoman,
        'meta': h.meta,
        'lines': [
          for (final l in h.lines) {'text': l.text, 'isLabel': l.isLabel},
        ],
      };

  static Map<String, Object?> _entry(EntryView e) {
    final etymology = e.etymology.isEmpty ? missing : e.etymology.join(', ');
    return {
      'id': e.id,
      'arabic': e.arabic ?? missing,
      'vocalized': e.arabicVocalized,
      'latin': e.latin ?? '$missing (${EntryHeaderData.notTransliterated})',
      'meta': '$etymology • ${posLabel(e.pos)}',
      'senses': [
        for (final (i, s) in e.senses.indexed) '${i + 1}. ${s.text}',
      ],
      'pivotNote': e.senses.any((s) => s.isPivotMeaning)
          ? EntryHeaderData.pivotNote
          : null,
      'sources': [for (final s in e.sources) '${s.source} · ${s.license}'],
      'term': e.latin ?? e.arabic,
    };
  }

  static String _string(Map<Object?, Object?> request, String key) {
    final value = request[key];
    if (value is String) return value;
    throw FormatException('"$key" must be a string');
  }
}
