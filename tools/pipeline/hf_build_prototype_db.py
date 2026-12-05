"""PROTOTYPE ONLY: builds a separate SQLite DB from the HF Ottoman2Turkish dataset.

The dataset's underlying source is unknown (docs/sources.md section 3), so this DB must never
be merged into or shipped as the production DB. Intermediates go to data/build/hf/, which is
gitignored, and nothing is written to data/staging/.
"""
import json, re, collections, subprocess
from pathlib import Path

from lugat_db import build, dumps, read_jsonl

ROOT = Path(__file__).resolve().parents[2]
CORE = ROOT / 'packages/lugat_core'
SRC = ROOT / 'data/raw/hf/data.jsonl'
WORK = ROOT / 'data/build/hf'
ENTRIES = WORK / 'hf_entries.jsonl'
KEYS = WORK / 'hf_entry_keys.jsonl'
OUT = ROOT / 'data/build/lugat_hf_prototype.db'
LOG = WORK / 'build.log.json'

ARABIC = re.compile('[؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿]')
QUESTION = re.compile(r"^'(.+)' kelimesinin anlamı nedir\?$")
LEADING_ARABIC = re.compile(r'^\s*\[\s*([^\]]+?)\s*\]+\s*')
SENSE_NUMBER = re.compile(r'(?<![^\s\];.,])(\d{1,2})\s*\.(?!\d)')
PROVENANCE = {
    'source': 'huggingface.co/datasets/TurkOpenDataOrg/Ottoman2Turkish_dictionary',
    'license': 'apache-2.0 label; underlying dictionary unknown',
    'used_for': 'PROTOTYPE ONLY; never ship',
}


def split_senses(text):
    marks = list(SENSE_NUMBER.finditer(text))
    numbered = (
        marks and marks[0].start() == 0
        and [int(m.group(1)) for m in marks] == list(range(1, len(marks) + 1))
    )
    if not numbered:
        parts = [text]
    else:
        ends = [m.start() for m in marks[1:]] + [len(text)]
        parts = [text[m.end():end] for m, end in zip(marks, ends)]
    parts = [p.strip().rstrip('.;,').strip() for p in parts]
    return [p for p in parts if p], bool(numbered)


stats = collections.Counter()
entries = []
for line_no, line in enumerate(open(SRC, encoding='utf-8'), 1):
    stats['rows_read'] += 1
    msgs = json.loads(line)['messages']
    if [m['role'] for m in msgs] != ['system', 'user', 'assistant']:
        stats['skipped_unexpected_roles'] += 1
        continue
    q = QUESTION.match(msgs[1]['content'].strip())
    if not q:
        stats['skipped_reverse_or_other_question'] += 1
        continue
    headword = q.group(1).strip()
    prefix = f"'{headword}' kelimesinin anlamı:"
    answer = msgs[2]['content'].strip()
    if not answer.startswith(prefix):
        stats['skipped_answer_prefix_mismatch'] += 1
        continue
    body = answer[len(prefix):].strip()
    flags = ['hf_prototype_unverified_source']
    arabic = None
    m = LEADING_ARABIC.match(body)
    if m and ARABIC.search(m.group(1)):
        arabic = m.group(1).strip()
        body = body[m.end():].strip()
        flags.append('arabic_from_hf_meaning_text')
    senses, numbered = split_senses(body)
    if not senses:
        stats['skipped_empty_meaning'] += 1
        continue
    if numbered:
        stats['numbered_meanings_split'] += 1
    if ARABIC.search(headword):
        flags.append('hf_headword_has_arabic_script')
    entries.append({
        'source': 'hf',
        'source_line': line_no,
        'headword': headword,
        'arabic_script': arabic,
        'latin': [headword],
        'arabic_vocalized': [],
        'pos': None,
        'senses': [
            {'glosses': [s], 'tags': [], 'raw_tags': [], 'form_of': None, 'alt_of': None}
            for s in senses
        ],
        'etymology': [],
        'flags': sorted(flags),
        'latin_display': headword,
        'en_index_glosses': [],
        'en_index_pos': [],
        'provenance': [{**PROVENANCE, 'source_lines': f'data/raw/hf/data.jsonl:{line_no}'}],
    })
stats['entries'] = len(entries)
stats['senses'] = sum(len(e['senses']) for e in entries)
stats['entries_with_arabic'] = sum(1 for e in entries if e['arabic_script'])
stats['distinct_headwords'] = len({e['headword'] for e in entries})

WORK.mkdir(parents=True, exist_ok=True)
with open(ENTRIES, 'w', encoding='utf-8') as f:
    for e in entries:
        f.write(json.dumps(e, ensure_ascii=False) + '\n')
subprocess.run(
    ['fvm', 'dart', 'run', 'bin/entry_keys.dart', str(ENTRIES), str(KEYS)],
    cwd=CORE, check=True,
)

report = build(entries, read_jsonl(KEYS), OUT, {
    'prototype_only': 'true',
    'data_license': PROVENANCE['license'],
    'sources': dumps([PROVENANCE['source']]),
}, [
    ('latin_skel_lean', 'klm'),
    ('latin_voicing', 'kalem'),
    ('latin_accent', 'ab'),
    ('latin_skel_full', 'ktb'),
])

log = {
    'script': 'hf_build_prototype_db.py',
    'output': str(OUT.relative_to(ROOT)),
    'parse_counts': dict(stats),
    **report,
}
LOG.write_text(json.dumps(log, ensure_ascii=False, indent=1), encoding='utf-8')
print(json.dumps(log, ensure_ascii=False, indent=1))
