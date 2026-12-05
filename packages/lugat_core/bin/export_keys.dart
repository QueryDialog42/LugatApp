import 'dart:convert';
import 'dart:io';

import 'package:lugat_core/lugat_core.dart';

const JsonEncoder _encoder = JsonEncoder.withIndent('  ');

void main(List<String> args) {
  final inputPath =
      args.isNotEmpty ? args[0] : '../../data/staging/merged.jsonl';
  final outDir = args.length > 1 ? args[1] : '../../data/staging/keys';

  final latinOwners = <String, int>{};
  final arabicOwners = <String, int>{};
  final enFilledArabic = <String>{};
  var entries = 0;
  var noLatin = 0;
  var noArabic = 0;
  var noKey = 0;

  for (final line in File(inputPath).readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final e = jsonDecode(line) as Map<String, dynamic>;
    entries++;

    final headword = (e['headword'] as String?) ?? '';
    final latinSources = <String>[
      ...((e['latin'] as List?) ?? const []).cast<String>(),
      if (e['latin_display'] is String) e['latin_display'] as String,
      if (headword.isNotEmpty && !_isArabic(headword)) headword,
    ];
    final arabicSources = <String>[
      if (e['arabic_script'] is String) e['arabic_script'] as String,
      if (_isArabic(headword)) headword,
    ];

    final latinKeys = {
      for (final s in latinSources) latinVoicingKey(s),
    }..remove('');
    final arabicKeys = {
      for (final s in arabicSources) arabicRootKey(s),
    }..remove('');

    for (final k in latinKeys) {
      latinOwners.update(k, (v) => v + 1, ifAbsent: () => 1);
    }
    for (final k in arabicKeys) {
      arabicOwners.update(k, (v) => v + 1, ifAbsent: () => 1);
    }

    final flags = ((e['flags'] as List?) ?? const []).cast<String>();
    if (flags.any((f) => f.startsWith('arabic_filled_from_en'))) {
      enFilledArabic.addAll(arabicKeys);
    }

    if (latinKeys.isEmpty) noLatin++;
    if (arabicKeys.isEmpty) noArabic++;
    if (latinKeys.isEmpty && arabicKeys.isEmpty) noKey++;
  }

  Directory(outDir).createSync(recursive: true);
  _writeKeys('$outDir/latin_voicing.txt', latinOwners.keys);
  _writeKeys('$outDir/arabic_root.txt', arabicOwners.keys);

  stdout.writeln(_encoder.convert({
    'input': inputPath,
    'entries': entries,
    'latinKeys': latinOwners.length,
    'arabicKeys': arabicOwners.length,
    'entriesWithoutLatinKey': noLatin,
    'entriesWithoutArabicKey': noArabic,
    'entriesWithoutAnyKey': noKey,
    'arabicKeysFromEnFilledEntries': enFilledArabic.length,
    'latinKeysSharedByEntries': latinOwners.values.where((v) => v > 1).length,
    'arabicKeysSharedByEntries': arabicOwners.values.where((v) => v > 1).length,
  }));
}

void _writeKeys(String path, Iterable<String> keys) {
  final sorted = keys.toList()..sort();
  File(path).writeAsStringSync('${sorted.join('\n')}\n');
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
