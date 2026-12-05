import 'dart:convert';
import 'dart:io';

import 'package:lugat_core/lugat_core.dart';

/// Reads merged entries as JSONL and writes one JSONL line of match keys per
/// entry, in input order:
/// `{"entry": n, "texts": [{"text": s, "keys": {kindId: key}}]}`.
///
/// Usage: `fvm dart run bin/entry_keys.dart <merged.jsonl> <out.jsonl>`.
void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('usage: entry_keys.dart <merged.jsonl> <out.jsonl>');
    exit(64);
  }
  final out = File(args[1]).openSync(mode: FileMode.write);
  var entry = 0;
  for (final line in File(args[0]).readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    entry++;
    final e = jsonDecode(line) as Map<String, dynamic>;
    final headword = (e['headword'] as String?) ?? '';
    final texts = <String>{
      ...((e['latin'] as List?) ?? const []).cast<String>(),
      if (e['latin_display'] is String) e['latin_display'] as String,
      if (e['arabic_script'] is String) e['arabic_script'] as String,
      if (headword.isNotEmpty) headword,
    }..removeWhere((s) => s.trim().isEmpty);
    final record = {
      'entry': entry,
      'texts': [
        for (final s in texts)
          {
            'text': s,
            'keys': {
              for (final k in indexKeys(s).entries) k.key.id: k.value,
            },
          },
      ],
    };
    out.writeStringSync('${jsonEncode(record)}\n');
  }
  out.closeSync();
  stdout.writeln(jsonEncode({
    'entries': entry,
    'kinds': [for (final k in KeyKind.values) k.id],
  }));
}
