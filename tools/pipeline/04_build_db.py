import json, collections
from pathlib import Path

from lugat_db import build, dumps, read_jsonl

ROOT = Path(__file__).resolve().parents[2]
MERGED = ROOT / 'data/staging/merged.jsonl'
KEYS = ROOT / 'data/staging/entry_keys.jsonl'
OUT = ROOT / 'data/build/lugat.db'
LOG = ROOT / 'data/staging/build_db.log.json'

PRODUCTION_SOURCES = {'trwikt', 'enwikt'}
SAMPLE_QUERIES = [
    ('latin_skel_lean', 'klm'),
    ('latin_skel_full', 'klm'),
    ('latin_voicing', 'kalem'),
    ('latin_accent', 'kitab'),
    ('arabic_root', 'قلم'),
    ('arabic_skel_lean', 'قلم'),
    ('latin_skel_lean', 't'),
]

entries = read_jsonl(MERGED)
keys = read_jsonl(KEYS)
sources = collections.Counter(e['source'] for e in entries)
assert set(sources) <= PRODUCTION_SOURCES, sources

report = build(entries, keys, OUT, {
    'data_license': 'CC BY-SA 4.0 / GFDL',
    'sources': dumps([
        'tr.wiktionary.org via kaikki.org (wiktextract)',
        'en.wiktionary.org via kaikki.org (wiktextract): headword, Arabic script, transliteration and word class; English glosses are a hidden search index only',
    ]),
}, SAMPLE_QUERIES)

log = {
    'script': '04_build_db.py',
    'output': str(OUT.relative_to(ROOT)),
    'entries_by_source': dict(sources),
    'entries_no_turkish_meaning': sum(1 for e in entries if 'no_turkish_meaning' in e['flags']),
    **report,
}
LOG.write_text(json.dumps(log, ensure_ascii=False, indent=1), encoding='utf-8')
print(json.dumps(log, ensure_ascii=False, indent=1))
