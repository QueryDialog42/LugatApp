import json, collections, datetime, subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CORE = ROOT / 'packages/lugat_core'
IN = ROOT / 'data/staging/merged.jsonl'
CORPUS_FORMS = ROOT / 'data/staging/corpus_forms.jsonl'
OUT = ROOT / 'data/staging/entry_keys.jsonl'
LOG = ROOT / 'data/staging/entry_keys.log.json'

subprocess.run(
    ['fvm', 'dart', 'run', 'bin/entry_keys.dart', str(IN), str(OUT),
     str(CORPUS_FORMS)],
    cwd=CORE, check=True,
)

merged = sum(1 for l in open(IN, encoding='utf-8') if l.strip())
rows = [json.loads(l) for l in open(OUT, encoding='utf-8')]
assert len(rows) == merged, (len(rows), merged)
assert [r['entry'] for r in rows] == list(range(1, merged + 1))

stats = collections.Counter()
owners = collections.defaultdict(lambda: collections.defaultdict(set))
for r in rows:
    stats['entries'] += 1
    stats['texts'] += len(r['texts'])
    stats['corpus_forms'] += len(r.get('corpus_forms', []))
    if r.get('corpus_forms'):
        stats['entries_with_corpus_forms'] += 1
    kinds = set()
    for t in r['texts']:
        for kind, key in t['keys'].items():
            owners[kind][key].add(r['entry'])
            kinds.add(kind)
    if not any(k.startswith('latin_') for k in kinds):
        stats['entries_without_latin_key'] += 1
    if not any(k.startswith('arabic_') for k in kinds):
        stats['entries_without_arabic_key'] += 1
    if not kinds:
        stats['entries_without_any_key'] += 1

per_kind = {}
for kind in sorted(owners):
    m = owners[kind]
    sizes = sorted((len(v) for v in m.values()), reverse=True)
    top = sorted(m.items(), key=lambda kv: -len(kv[1]))[:5]
    per_kind[kind] = {
        'distinct_keys': len(m),
        'keys_shared_by_entries': sum(1 for s in sizes if s > 1),
        'max_entries_per_key': sizes[0] if sizes else 0,
        'top_keys': [[k, len(v)] for k, v in top],
    }

log = {
    'script': '03_keys.py',
    'run_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
    'counts': dict(stats),
    'per_kind': per_kind,
}
LOG.write_text(json.dumps(log, ensure_ascii=False, indent=1), encoding='utf-8')
print(json.dumps(log, ensure_ascii=False, indent=1))
