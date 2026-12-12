/// Display rules for Ottoman-script text. They change only how a spelling is
/// shown, never the stored spelling or its search keys.
library;

const String _keheh = 'ک';
const String _arabicKaf = 'ك';
const String _kafINuni = 'ڭ';

final RegExp _wordFinalKeheh = RegExp(
  '$_keheh(?=[ً-ٰٟ]*'
  '(?:[^ء-يٮ-ۓەۺ-ۿ]|\$))',
);

final RegExp _maddahNotOnAlef = RegExp('(?<!ا)ٓ');

/// Returns [text] with every kâf-ı nûnî (ڭ, U+06AD) written as a plain kef
/// and every word-final keheh (ک, U+06A9) written as the Arabic kaf (ك,
/// U+0643), so a final kef always shows its isolated/final form with the
/// inner mark, and with every maddah above (U+0653) dropped unless it sits
/// on an alef (user rules).
///
/// A kâf-ı nûnî becomes a keheh, so it follows the same final-kef rule. A
/// kef is word-final when no Arabic letter follows it; diacritics after it
/// do not count. Medial and initial kefs, and Latin text, are unchanged.
String ottomanDisplay(String text) =>
    ottomanDisplayKeepingKafINuni(text.replaceAll(_kafINuni, _keheh));

/// Returns [text] with every word-final keheh written as the Arabic kaf and
/// every maddah above not on an alef dropped, as [ottomanDisplay] does, but
/// keeps each kâf-ı nûnî (ڭ). Used for the alternative spelling that shows
/// the kâf-ı nûnî.
String ottomanDisplayKeepingKafINuni(String text) => text
    .replaceAll(_maddahNotOnAlef, '')
    .replaceAll(_wordFinalKeheh, _arabicKaf);

/// Whether [text] contains a kâf-ı nûnî (ڭ).
bool hasKafINuni(String text) => text.contains(_kafINuni);
