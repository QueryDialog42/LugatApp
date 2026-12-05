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
      case 0x015F:
        mapped = 's';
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
