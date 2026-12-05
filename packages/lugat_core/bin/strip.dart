import 'dart:convert';
import 'dart:io';

import 'package:lugat_core/lugat_core.dart';

const JsonEncoder _encoder = JsonEncoder.withIndent('  ');

void main(List<String> args) {
  var keysDir = '../../data/staging/keys';
  String? batchPath;
  var validate = true;
  final words = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--keys' && i + 1 < args.length) {
      keysDir = args[++i];
    } else if (args[i] == '--batch' && i + 1 < args.length) {
      batchPath = args[++i];
    } else if (args[i] == '--no-validate') {
      validate = false;
    } else {
      words.add(args[i]);
    }
  }
  if (batchPath != null) {
    words.addAll(File(batchPath)
        .readAsLinesSync()
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty));
  }
  if (words.isEmpty) {
    stderr.writeln('usage: strip.dart [--keys <dir>] [--batch <file>] <word>...');
    exit(64);
  }

  final latinRoots = _readKeys('$keysDir/latin_voicing.txt');
  final arabicRoots = _readKeys('$keysDir/arabic_root.txt');

  var calls = 0;
  final latin = LatinSuffixStripper((k) {
    calls++;
    return !validate || latinRoots.contains(k);
  });
  final arabic = ArabicSuffixStripper((k) {
    calls++;
    return !validate || arabicRoots.contains(k);
  });

  for (final word in words) {
    final isArabic = _isArabic(word);
    final key = isArabic ? arabicRootKey(word) : latinVoicingKey(word);
    calls = 0;
    final candidates = isArabic ? arabic.analyze(word) : latin.analyze(word);
    final record = {
      'input': word,
      'script': isArabic ? 'arabic' : 'latin',
      'key': key,
      'exactRoot': (isArabic ? arabicRoots : latinRoots).contains(key),
      'existsCalls': calls,
      'candidates': [for (final c in candidates) c.toJson()],
    };
    stdout.writeln(batchPath == null
        ? _encoder.convert(record)
        : jsonEncode(record));
  }
}

Set<String> _readKeys(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('missing $path; run bin/export_keys.dart first');
    exit(66);
  }
  return {
    for (final line in file.readAsLinesSync())
      if (line.isNotEmpty) line,
  };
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
