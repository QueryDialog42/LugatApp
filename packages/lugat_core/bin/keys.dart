import 'dart:convert';
import 'dart:io';

import 'package:lugat_core/lugat_core.dart';

const JsonEncoder _encoder = JsonEncoder.withIndent('  ');

void main(List<String> args) {
  final texts = <String>[];
  var batch = false;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--batch' && i + 1 < args.length) {
      batch = true;
      texts.addAll(File(args[++i])
          .readAsLinesSync()
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty));
    } else {
      texts.add(args[i]);
    }
  }
  for (final text in texts) {
    final arabic = _isArabic(text);
    final out = <String, String>{
      'input': text,
      'script': arabic ? 'arabic' : 'latin',
    };
    if (arabic) {
      final skeleton = arabicSkeleton(text);
      out['loose'] = normalizeArabicLoose(text);
      out['strict'] = normalizeArabicStrict(text);
      out['root'] = arabicRootKey(text);
      out['skeletonFull'] = skeleton.full;
      out['skeletonLean'] = skeleton.lean;
    } else {
      final skeleton = latinSkeleton(text);
      out['accentKey'] = latinAccentKey(text);
      out['voicingKey'] = latinVoicingKey(text);
      out['asciiKey'] = latinAsciiKey(text);
      out['skeletonFull'] = skeleton.full;
      out['skeletonLean'] = skeleton.lean;
    }
    print(batch ? jsonEncode(out) : _encoder.convert(out));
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
