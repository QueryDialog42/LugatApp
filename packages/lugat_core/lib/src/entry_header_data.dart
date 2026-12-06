import '../lugat_core.dart';
import 'dictionary_views.dart';
import 'labels.dart';

/// One line under the meta line: a numbered sense or a word-class label that
/// starts another merged entry's senses.
class EntryLine {
  /// The line text.
  final String text;

  /// Whether this line labels a group of senses (styled like the meta line).
  final bool isLabel;

  /// Creates a line.
  const EntryLine(this.text, {this.isLabel = false});

  @override
  bool operator ==(Object other) =>
      other is EntryLine && other.text == text && other.isLabel == isLabel;

  @override
  int get hashCode => Object.hash(text, isLabel);

  @override
  String toString() => isLabel ? '[$text]' : text;
}

/// What the entry header shows.
class EntryHeaderData {
  /// The large Latin headword.
  final String latin;

  /// The Ottoman spelling; null shows nothing (the HTML's no-result state).
  final String? ottoman;

  /// The meta line, e.g. `Arapça • İsim`.
  final String meta;

  /// Senses and group labels below the meta line.
  final List<EntryLine> lines;

  /// Creates header data.
  const EntryHeaderData({
    required this.latin,
    required this.ottoman,
    required this.meta,
    required this.lines,
  });

  /// Meta line of the HTML's no-result state.
  static const String notFoundMeta = 'Kayıt bulunamadı';

  /// Message of the HTML's no-result state.
  static const String notFoundMessage =
      'Aradığınız kelime sözlükte yer almıyor. '
      'Başka bir Osmanlıca veya Latin harfli kelime deneyin.';

  /// Shown after the senses when some of them were mapped through the
  /// Wiktionary translation tables.
  static const String pivotNote =
      'Vikisözlük çevirisinden eşlendi, doğrulanmadı';

  /// Marks an entry without a Latin transliteration.
  static const String notTransliterated = 'çevrilemedi';

  /// Meta line of a word cut off inside a suffix.
  static const String awaitingSuffixMeta = 'Ek bekleniyor';

  /// The state of a [query] without results that a suffix can still finish
  /// (`yapd` on the way to `yapdıklar`): the query with a trailing hyphen,
  /// and no "not found" message.
  factory EntryHeaderData.awaitingSuffix(String query) {
    final text = query.trim();
    final rtl = containsArabicScript(text);
    return EntryHeaderData(
      latin: rtl ? '$text-\u200F' : '$text-',
      ottoman: null,
      meta: awaitingSuffixMeta,
      lines: const [],
    );
  }

  /// The HTML's no-result state for [query].
  factory EntryHeaderData.notFound(String query) => EntryHeaderData(
        latin: query.trim(),
        ottoman: null,
        meta: notFoundMeta,
        lines: const [EntryLine(notFoundMessage)],
      );

  /// The best result. Merged entries that share the same meta line pool their
  /// senses; otherwise each further group starts with its own label.
  ///
  /// When [query] is given and the result was found by stripping suffixes,
  /// the Ottoman spelling is the derived form of the query. The Latin
  /// headword is a Latin query as typed; for an Arabic-script query it is the
  /// derived Latin form, or the root's Latin spelling when there is none.
  factory EntryHeaderData.fromResult(ResultView result, {String? query}) {
    final primary = result.entries.first;
    final derived = result.derivedOttoman;
    final latin = derived == null || query == null
        ? primary.latin ?? missing
        : containsArabicScript(query)
            ? result.derivedLatin ?? primary.latin ?? missing
            : query.trim();
    final ottoman = derived ?? primary.arabic ?? missing;
    final withSenses = [
      for (final e in result.entries)
        if (e.senses.isNotEmpty) e,
    ];
    if (withSenses.isEmpty) {
      return EntryHeaderData(
        latin: latin,
        ottoman: ottoman,
        meta: _meta(primary),
        lines: const [],
      );
    }
    final groups = <String, List<SenseView>>{};
    for (final e in withSenses) {
      groups.putIfAbsent(_meta(e), () => []).addAll(e.senses);
    }
    final lines = <EntryLine>[];
    for (final (i, MapEntry(key: meta, value: senses))
        in groups.entries.indexed) {
      if (i > 0) lines.add(EntryLine(meta, isLabel: true));
      for (final (n, s) in senses.indexed) {
        lines.add(
          EntryLine(senses.length > 1 ? '${n + 1}. ${s.text}' : s.text),
        );
      }
    }
    if (withSenses.any((e) => e.senses.any((s) => s.isPivotMeaning))) {
      lines.add(const EntryLine(pivotNote, isLabel: true));
    }
    return EntryHeaderData(
      latin: latin,
      ottoman: ottoman,
      meta: groups.keys.first,
      lines: lines,
    );
  }

  static String _meta(EntryView e) => [
        e.etymology.isEmpty ? missing : e.etymology.join(', '),
        posLabel(e.pos),
        if (e.latin == null) notTransliterated,
      ].join(' • ');
}
