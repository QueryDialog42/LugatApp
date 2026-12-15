/// The D-Bus service that answers the Lügât GNOME Shell extension from the
/// dictionary.
///
/// Both methods take one string and return one JSON object as a string. All
/// text is ready to display: Ottoman spellings already went through
/// `ottomanDisplay`, and only Turkish senses are included.
library;

import 'dart:convert';

import 'package:dbus/dbus.dart';
import 'package:lugat_core/dictionary_view.dart';

/// The service on the session bus: `Search(s) → s` gives
/// [HelperProtocol.search] and `Translate(s) → s` gives
/// [HelperProtocol.translate], as JSON.
class LugatService extends DBusObject {
  /// The well-known bus name, which is also the interface name.
  static const String busName = 'io.github.querydialog42.Lugat';

  /// The path the service is exported at.
  static const String objectPath = '/io/github/querydialog42/Lugat';

  /// Where the answers come from.
  final HelperProtocol protocol;

  /// Called at every method call.
  final void Function()? onCall;

  /// Creates a service over [protocol].
  LugatService(this.protocol, {this.onCall})
      : super(DBusObjectPath(objectPath));

  @override
  List<DBusIntrospectInterface> introspect() => [
        DBusIntrospectInterface(busName, methods: [
          _introspectMethod('Search', 'query'),
          _introspectMethod('Translate', 'text'),
        ]),
      ];

  static DBusIntrospectMethod _introspectMethod(String name, String argument) =>
      DBusIntrospectMethod(name, args: [
        DBusIntrospectArgument(DBusSignature('s'), DBusArgumentDirection.in_,
            name: argument),
        DBusIntrospectArgument(DBusSignature('s'), DBusArgumentDirection.out,
            name: 'json'),
      ]);

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall methodCall) async {
    onCall?.call();
    if (methodCall.interface != null && methodCall.interface != busName) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    final answer = switch (methodCall.name) {
      'Search' => protocol.search,
      'Translate' => protocol.translate,
      _ => null,
    };
    if (answer == null) return DBusMethodErrorResponse.unknownMethod();
    if (methodCall.signature != DBusSignature('s')) {
      return DBusMethodErrorResponse.invalidArgs();
    }
    try {
      final json = jsonEncode(answer(methodCall.values.single.asString()));
      return DBusMethodSuccessResponse([DBusString(json)]);
    } on FormatException catch (e) {
      return DBusMethodErrorResponse.invalidArgs(e.message);
    }
  }
}

/// Builds the answers for the GNOME Shell extension from a
/// [SqliteDictionary].
///
/// A text longer than [maxQueryLength] or [maxSentenceLength] throws a
/// [FormatException]: requests are answered one at a time, and a very long
/// word would hold up every later one for seconds.
class HelperProtocol {
  /// The dictionary the answers come from.
  final SqliteDictionary dictionary;

  /// Creates a protocol over [dictionary].
  HelperProtocol(this.dictionary);

  /// Most characters of a search query, as in the phone app.
  static const int maxQueryLength = 100;

  /// Most characters of a Çeviri sentence, as in the phone app.
  static const int maxSentenceLength = 500;

  /// What the search screen shows for [text].
  ///
  /// `state` is `empty`, `found`, `awaitingSuffix` or `notFound`. `header`
  /// is the large entry header (null when empty); `rest` lists the other
  /// results, each a list of merged entries.
  Map<String, Object?> search(String text) {
    _checkLength(text, maxQueryLength);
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
    _checkLength(text, maxSentenceLength);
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

  static Map<String, Object?> _entry(EntryView e) => {
        'id': e.id,
        'arabic': e.arabic ?? missing,
        'vocalized': e.arabicVocalized,
        'latin': e.latinLine,
        'meta': e.metaLine,
        'senses': e.senseLines,
        'pivotNote': e.hasPivotMeaning ? EntryHeaderData.pivotNote : null,
        'sources': [for (final s in e.sources) '${s.source} · ${s.license}'],
        'term': e.latin ?? e.arabic,
      };

  static void _checkLength(String text, int max) {
    if (text.trim().runes.length > max) {
      throw FormatException('Metin çok uzun (en fazla $max karakter)');
    }
  }
}
