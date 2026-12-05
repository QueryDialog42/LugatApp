import 'dart:convert';
import 'dart:io';

import 'package:lugat_core/lugat_core.dart';

/// Reads merged entries as JSONL and writes one JSONL line of match keys per
/// entry, in input order:
/// `{"entry": n, "texts": [{"text": s, "keys": {kindId: key}}], "corpus_forms": [...]}`.
///
/// Usage: `fvm dart run bin/entry_keys.dart <merged.jsonl> <out.jsonl> [corpus_forms.jsonl]`.
void main(List<String> args) {
  if (args.length < 2 || args.length > 3) {
    stderr.writeln(
        'usage: entry_keys.dart <merged.jsonl> <out.jsonl> [corpus_forms.jsonl]');
    exit(64);
  }
  final corpusForms = args.length == 3 ? _readCorpusForms(args[2]) : const {};
  final out = File(args[1]).openSync(mode: FileMode.write);
  var entry = 0;
  var entriesWithCorpusForms = 0;
  var corpusFormRows = 0;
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
    final arabic = e['arabic_script'];
    final List<_CorpusForm> forms = arabic is String
        ? (corpusForms[arabicRootKey(arabic)] ?? const <_CorpusForm>[])
        : const <_CorpusForm>[];
    if (forms.isNotEmpty) {
      entriesWithCorpusForms++;
      corpusFormRows += forms.length;
    }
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
        for (final f in forms)
          {
            'text': f.form,
            'keys': {KeyKind.arabicCorpus.id: arabicRootKey(f.form)},
          },
      ],
      'corpus_forms': [
        for (final f in forms) {'form': f.form, 'count': f.count},
      ],
    };
    out.writeStringSync('${jsonEncode(record)}\n');
  }
  out.closeSync();
  stdout.writeln(jsonEncode({
    'entries': entry,
    'entries_with_corpus_forms': entriesWithCorpusForms,
    'corpus_form_rows': corpusFormRows,
    'kinds': [for (final k in KeyKind.values) k.id],
  }));
}

class _CorpusForm {
  final String form;
  final int count;

  const _CorpusForm(this.form, this.count);
}

Map<String, List<_CorpusForm>> _readCorpusForms(String path) {
  final file = File(path);
  if (!file.existsSync()) return const {};
  final map = <String, List<_CorpusForm>>{};
  for (final line in file.readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final r = jsonDecode(line) as Map<String, dynamic>;
    final key = arabicRootKey(r['root'] as String);
    if (key.isEmpty) continue;
    map[key] = [
      for (final f in (r['forms'] as List).cast<Map<String, dynamic>>())
        _CorpusForm(f['form'] as String, (f['count'] as num).toInt()),
    ];
  }
  return map;
}
