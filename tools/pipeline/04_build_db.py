import json, collections
from pathlib import Path

from lugat_db import broken_arabic_fields, build, dumps, read_jsonl

ROOT = Path(__file__).resolve().parents[2]
MERGED = ROOT / 'data/staging/merged.jsonl'
KEYS = ROOT / 'data/staging/entry_keys.jsonl'
OUT = ROOT / 'data/build/lugat.db'
LOG = ROOT / 'data/staging/build_db.log.json'

PRODUCTION_SOURCES = {'trwikt', 'enwikt', 'osmanlica_index'}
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
broken = [(n, field, text) for n, e in enumerate(entries, 1)
          for field, text in broken_arabic_fields(e)]
assert not broken, f'{len(broken)} broken Arabic-script fields, e.g. {broken[:10]}'

report = build(entries, keys, OUT, {
    'data_license': 'CC BY-SA 4.0 / GFDL; public-domain dictionary headwords',
    'sources': dumps([
        'tr.wiktionary.org via kaikki.org (wiktextract)',
        'en.wiktionary.org via kaikki.org (wiktextract): headword, Arabic script, transliteration and word class; English glosses are a hidden search index only',
        'en.wiktionary.org and tr.wiktionary.org translation tables via kaikki.org (wiktextract): Turkish equivalents of English glosses for EN-only entries (02c_en_pivot.py), flagged needs_human_verification',
        'Kâmûs-ı Türkî (1899-1900), Kâmûs-ı Osmânî (1889-1890), Kâmûsü\'l-A\'lâm (1889-1898) and Lugat-ı Remzi (1888) headwords via the osmanlica.github.io index: public domain, spelling only, no meaning displayed',
        'CHURRO Ottoman Turkish subset (CC BY 4.0): attested corpus spellings, search keys only',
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
