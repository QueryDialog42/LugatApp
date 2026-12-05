"""Builds the CHURRO corpus spelling index and the staged headword candidates."""
import json, collections, datetime, re, subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CORE = ROOT / 'packages/lugat_core'
SRC = ROOT / 'data/raw/churro/churro_ota.jsonl'
KEYS = ROOT / 'data/staging/keys'
TOKENS = ROOT / 'data/build/corpus_tokens.txt'
STRIPPED = ROOT / 'data/build/corpus_stripped.jsonl'
STRIPPED_ALL = ROOT / 'data/build/corpus_stripped_all.jsonl'
FORMS = ROOT / 'data/staging/corpus_forms.jsonl'
CANDIDATES = ROOT / 'data/staging/corpus_candidates.jsonl'
LOG = ROOT / 'data/staging/corpus.log.json'

ARABIC_WORD = re.compile(
    '[\u0621-\u064a\u0671-\u06d3\u06fa-\u06ff\ufb50-\ufdff\ufe70-\ufeff]+')
MIN_CANDIDATE_LENGTH = 3
MIN_CANDIDATE_FREQ = 3
MIN_CANDIDATE_PAGES = 2

rows = [json.loads(l) for l in open(SRC, encoding='utf-8') if l.strip()]
freq = collections.Counter()
pages = collections.defaultdict(set)
for row in rows:
    for word in ARABIC_WORD.findall(row['text']):
        freq[word] += 1
        pages[word].add(row['row_idx'])

TOKENS.parent.mkdir(parents=True, exist_ok=True)
TOKENS.write_text('\n'.join(sorted(freq)) + '\n', encoding='utf-8')

with open(STRIPPED, 'w', encoding='utf-8') as stripped:
    subprocess.run(
        ['fvm', 'dart', 'run', 'bin/strip.dart', '--batch', str(TOKENS),
         '--keys', str(KEYS)],
        cwd=CORE, check=True, stdout=stripped,
    )

with open(STRIPPED_ALL, 'w', encoding='utf-8') as stripped:
    subprocess.run(
        ['fvm', 'dart', 'run', 'bin/strip.dart', '--batch', str(TOKENS),
         '--keys', str(KEYS), '--no-validate'],
        cwd=CORE, check=True, stdout=stripped,
    )

by_root = collections.defaultdict(list)
for line in open(STRIPPED, encoding='utf-8'):
    r = json.loads(line)
    roots = {c['root'] for c in r['candidates']}
    if len(roots) != 1:
        continue
    root = next(iter(roots))
    if freq.get(root, 0) == 0:
        continue
    by_root[root].append({'form': r['input'], 'count': freq[r['input']]})

candidates = []
for line in open(STRIPPED_ALL, encoding='utf-8'):
    r = json.loads(line)
    word = r['input']
    if (not r['candidates'] and not r['exactRoot']
            and len(word) >= MIN_CANDIDATE_LENGTH
            and freq[word] >= MIN_CANDIDATE_FREQ
            and len(pages[word]) >= MIN_CANDIDATE_PAGES):
        candidates.append({
            'headword': word,
            'count': freq[word],
            'pages': len(pages[word]),
            'flags': ['corpus_attested', 'needs_human_verification',
                      'no_turkish_meaning'],
        })

with open(FORMS, 'w', encoding='utf-8') as f:
    for root, forms in sorted(by_root.items()):
        forms.sort(key=lambda x: (-x['count'], x['form']))
        f.write(json.dumps({'root': root, 'forms': forms},
                           ensure_ascii=False) + '\n')

candidates.sort(key=lambda x: (-x['count'], x['headword']))
with open(CANDIDATES, 'w', encoding='utf-8') as f:
    for c in candidates:
        f.write(json.dumps(c, ensure_ascii=False) + '\n')

log = {
    'script': '02a_corpus.py',
    'run_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
    'input': str(SRC.relative_to(ROOT)),
    'license': 'CC BY 4.0',
    'counts': {
        'rows': len(rows),
        'tokens': sum(freq.values()),
        'unique_tokens': len(freq),
        'roots_with_forms': len(by_root),
        'form_rows': sum(len(v) for v in by_root.values()),
        'candidate_headwords': len(candidates),
    },
}
LOG.write_text(json.dumps(log, ensure_ascii=False, indent=1), encoding='utf-8')
print(json.dumps(log, ensure_ascii=False, indent=1))
