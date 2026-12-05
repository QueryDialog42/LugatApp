import 'arabic_normalizer.dart';
import 'latin_normalizer.dart';

const Set<int> _latinVowels = {
  0x61,
  0x65,
  0x131,
  0x69,
  0x6F,
  0x00F6,
  0x75,
  0x00FC
};

const Map<String, String> _leanDevoiced = {'b': 'p', 'd': 't', 'g': 'k'};

const Map<int, int> _arabicLeanMerged = {0x067E: 0x0628, 0x0686: 0x062C};

const Set<int> _arabicLeanDropped = {0x0627, 0x0648, 0x06CC, 0x0647, 0x0639};

/// A consonant skeleton pair: the full form and the reduced lean form.
class Skeleton {
  /// Skeleton that keeps v, y, h and maps ğ to g.
  final String full;

  /// Skeleton that drops v, y, h and ğ.
  final String lean;

  /// Creates a skeleton pair.
  const Skeleton(this.full, this.lean);

  @override
  bool operator ==(Object other) =>
      other is Skeleton && other.full == full && other.lean == lean;

  @override
  int get hashCode => Object.hash(full, lean);

  @override
  String toString() => 'Skeleton(full: $full, lean: $lean)';
}

/// Derives the consonant skeleton of Arabic-script text.
Skeleton arabicSkeleton(String s) {
  final letters = <int>[];
  for (final rune in normalizeArabicLoose(s).runes) {
    if (_isArabicLetter(rune)) letters.add(rune);
  }
  final full = <int>[];
  final lean = <int>[];
  for (final rune in letters) {
    if (rune == 0x0627) continue;
    full.add(rune);
    if (!_arabicLeanDropped.contains(rune)) {
      lean.add(_arabicLeanMerged[rune] ?? rune);
    }
  }
  return Skeleton(_collapse(full), _collapse(lean));
}

/// Derives the consonant skeleton of Latin transcription text.
Skeleton latinSkeleton(String s) {
  final full = <int>[];
  final lean = <int>[];
  for (final rune in latinAccentKey(s).runes) {
    if (_latinVowels.contains(rune)) continue;
    if (rune >= 0x30 && rune <= 0x39) continue;
    String mapped;
    switch (rune) {
      case 0x71:
        mapped = 'k';
      case 0x77:
        mapped = 'v';
      case 0x78:
        mapped = 'ks';
      case 0x00E7:
        mapped = 'c';
      case 0x011F:
        full.add(0x67);
        continue;
      default:
        mapped = String.fromCharCode(rune);
    }
    full.addAll(mapped.runes);
    if (mapped == 'v' || mapped == 'y' || mapped == 'h') continue;
    lean.addAll((_leanDevoiced[mapped] ?? mapped).runes);
  }
  return Skeleton(_collapse(full), _collapse(lean));
}

bool _isArabicLetter(int rune) =>
    (rune >= 0x0621 && rune <= 0x064A) || (rune >= 0x066E && rune <= 0x06FF);

String _collapse(List<int> runes) {
  final buffer = StringBuffer();
  int? previous;
  for (final rune in runes) {
    if (rune == previous) continue;
    buffer.writeCharCode(rune);
    previous = rune;
  }
  return buffer.toString();
}

const Map<String, String> _latinShapeFolds = {
  'ı': 'i',
  'ö': 'o',
  'ü': 'u',
  'q': 'k',
  'w': 'v',
  'x': 'ks',
  'ç': 'c',
};

const String _latinShapeFillers = 'aeiou';

const String _latinLeanShapeFillers = 'aeiouvyhğ';

/// Tests whether a spelling is written like a fixed query; built by
/// [latinShapeMatcher] and [arabicShapeMatcher].
typedef ShapeMatcher = bool Function(String spelling);

/// Whether the Latin [spelling] is written like the [query]: the query's
/// letters in the same order, with only vowels added between them, never
/// before its first or after its last letter.
///
/// Letters are compared with the full skeleton's folds (q as k, ç as c, ...)
/// and ASCII vowels, and a repeated letter counts once, so `klm` matches
/// `kalem` and `kilim` but not `kelime` or `aklâm`. With [lean], letters are
/// compared as the lean skeleton compares them (b as p, d as t, g as k) and
/// v, y, h and ğ may also be added.
bool latinSameShape(String query, String spelling, {bool lean = false}) =>
    latinShapeMatcher(query, lean: lean)(spelling);

/// Returns the [latinSameShape] test for [query], compiled once so it can be
/// run against many spellings.
ShapeMatcher latinShapeMatcher(String query, {bool lean = false}) {
  final pattern = _shapePattern(_latinShape(query, lean),
      lean ? _latinLeanShapeFillers : _latinShapeFillers);
  if (pattern == null) return _never;
  return (spelling) => pattern.hasMatch(_latinShape(spelling, lean));
}

/// Whether the Arabic-script [spelling] is written like the [query]: the
/// query's letters in the same order, with only alif added between them,
/// never before its first or after its last letter. A repeated letter counts
/// once. With [lean], letters are compared as the lean skeleton compares them
/// and every letter the lean skeleton drops may also be added.
bool arabicSameShape(String query, String spelling, {bool lean = false}) =>
    arabicShapeMatcher(query, lean: lean)(spelling);

/// Returns the [arabicSameShape] test for [query], compiled once so it can be
/// run against many spellings.
ShapeMatcher arabicShapeMatcher(String query, {bool lean = false}) {
  final pattern = _shapePattern(
    _arabicShape(query, lean),
    String.fromCharCodes(lean ? _arabicLeanDropped : const {0x0627}),
  );
  if (pattern == null) return _never;
  return (spelling) => pattern.hasMatch(_arabicShape(spelling, lean));
}

bool _never(String spelling) => false;

String _latinShape(String s, bool lean) {
  final runes = <int>[];
  for (final rune in latinAccentKey(s).runes) {
    if (rune >= 0x30 && rune <= 0x39) continue;
    final ch = String.fromCharCode(rune);
    var mapped = _latinShapeFolds[ch] ?? ch;
    if (lean) {
      mapped = _leanDevoiced[mapped] ?? mapped;
    } else if (mapped == 'ğ') {
      mapped = 'g';
    }
    runes.addAll(mapped.runes);
  }
  return _collapse(runes);
}

String _arabicShape(String s, bool lean) => _collapse([
      for (final rune in normalizeArabicLoose(s).runes)
        if (_isArabicLetter(rune))
          lean ? (_arabicLeanMerged[rune] ?? rune) : rune,
    ]);

RegExp? _shapePattern(String query, String fillers) {
  if (query.isEmpty) return null;
  final gap = '[$fillers]*';
  final pattern = [
    for (final rune in query.runes) RegExp.escape(String.fromCharCode(rune)),
  ].join(gap);
  return RegExp('^$pattern\$', unicode: true);
}
