import 'dart:convert';

import 'package:lugat_core/lugat_core.dart';

const JsonEncoder _encoder = JsonEncoder.withIndent('  ');

void main(List<String> args) {
  for (final text in args) {
    final arabic = _isArabic(text);
    final out = <String, String>{
      'input': text,
      'script': arabic ? 'arabic' : 'latin',
    };
    if (arabic) {
      final skeleton = arabicSkeleton(text);
      out['loose'] = normalizeArabicLoose(text);
      out['strict'] = normalizeArabicStrict(text);
      out['skeletonFull'] = skeleton.full;
      out['skeletonLean'] = skeleton.lean;
    } else {
      final skeleton = latinSkeleton(text);
      out['accentKey'] = latinAccentKey(text);
      out['asciiKey'] = latinAsciiKey(text);
      out['skeletonFull'] = skeleton.full;
      out['skeletonLean'] = skeleton.lean;
    }
    print(_encoder.convert(out));
  }
}

bool _isArabic(String s) {
  for (final rune in s.runes) {
    if ((rune >= 0x0600 && rune <= 0x06FF) ||
        (rune >= 0xFB50 && rune <= 0xFEFF)) {
      return true;
    }
  }
  return false;
}
