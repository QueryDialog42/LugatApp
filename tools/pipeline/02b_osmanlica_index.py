"""Adds the public-domain Ottoman dictionary headwords to the merged entries.

Reads the osmanlica.github.io index of Kâmûs-ı Türkî, Kâmûs-ı Osmânî,
Kâmûsü'l-A'lâm, Lugat-ı Remzi and the English-Ottoman lexicon, and appends one
entry per (Arabic spelling, Latin transliteration) pair that the existing
entries do not already cover. Keys come from lugat_core, never from Python.
"""
import collections
import datetime
import json
import re
import subprocess
import tempfile
from pathlib import Path

from lugat_db import is_broken_arabic

ROOT = Path(__file__).resolve().parents[2]
CORE = ROOT / 'packages/lugat_core'
SRC = ROOT / 'data/raw/osmanlica_index/words.js'
MERGED = ROOT / 'data/staging/merged.jsonl'
OUT = ROOT / 'data/staging/osmanlica_index.jsonl'
LOG = ROOT / 'data/staging/osmanlica_index.log.json'

SOURCE_ID = 'osmanlica_index'
ARABIC = re.compile('[\u0600-\u06ff\u0750-\u077f\ufb50-\ufdff\ufe70-\ufeff]')
MARKS = re.compile('[\u200e\u200f\u202a-\u202e\u200a]')

LICENSES = {
    'Kamus-ı Turki': ('Kâmûs-ı Türkî (Şemseddin Sâmi, 1899-1900)',
                      'public domain'),
    'Kamus-ı Osmani': ('Kâmûs-ı Osmânî (Said Bey, 1889-1890)',
                       'public domain'),
    "Kamus-ul'Alam": ("Kâmûsü'l-A'lâm (Şemseddin Sâmi, 1889-1898)",
                      'public domain'),
    'Lugat-ı Remzi': ('Lugat-ı Remzi (1888)', 'public domain'),
    'İngilizce - Osmanlıca': ('İngilizce-Osmanlıca lügat (19th century)',
                              'public domain'),
}


def dart_keys(texts):
    """Returns {text: keys} from lugat_core's bin/keys.dart."""
    if not texts:
        return {}
    with tempfile.NamedTemporaryFile('w', encoding='utf-8', suffix='.txt',
                                     delete=False) as f:
        f.write('\n'.join(texts) + '\n')
        path = f.name
    out = subprocess.run(
        ['fvm', 'dart', 'run', 'bin/keys.dart', '--batch', path],
        cwd=CORE, check=True, capture_output=True, text=True,
    ).stdout
    keys = {}
    for line in out.splitlines():
        line = line.strip()
        if not line.startswith('{'):
            continue
        rec = json.loads(line)
        keys[rec['input']] = rec
    Path(path).unlink()
    return keys


def read_index():
    text = SRC.read_text(encoding='utf-8', errors='replace')
    rows = []
    for body in re.findall(r'var\s+\w+\s*=\s*(\[.*?\]);', text, re.S):
        rows += json.loads(body)
    return rows


rows = read_index()
stats = collections.Counter()
pairs = collections.OrderedDict()
for row in rows:
    stats['rows_read'] += 1
    arabic = MARKS.sub('', row.get('Key') or '').strip()
    latin = MARKS.sub('', row.get('Value') or '').strip()
    name = row.get('DictName') or ''
    if not ARABIC.search(arabic):
        stats['skipped_no_arabic'] += 1
        continue
    if is_broken_arabic(arabic):
        stats['skipped_latin_in_arabic'] += 1
        continue
    if not latin or not re.search(r'[A-Za-zÂâÎîÛûÇçĞğİıÖöŞşÜü]', latin):
        stats['skipped_no_latin'] += 1
        continue
    if name not in LICENSES:
        stats['skipped_unknown_dictionary'] += 1
        continue
    pairs.setdefault((arabic, latin), []).append(name)
stats['distinct_pairs'] = len(pairs)

arabic_keys = dart_keys(sorted({a for a, _ in pairs}))
latin_keys = dart_keys(sorted({l for _, l in pairs}))

existing = [json.loads(l) for l in open(MERGED, encoding='utf-8') if l.strip()]
existing = [e for e in existing if e.get('source') != SOURCE_ID]

existing_arabic = sorted({
    e['arabic_script'] for e in existing if e.get('arabic_script')
})
existing_latin = sorted({
    (e.get('latin_display') or (e.get('latin') or [None])[0])
    for e in existing
    if e.get('latin_display') or e.get('latin')
})
existing_arabic_keys = dart_keys(existing_arabic)
existing_latin_keys = dart_keys(existing_latin)

covered = set()
for e in existing:
    ar = e.get('arabic_script')
    lat = e.get('latin_display') or (e.get('latin') or [None])[0]
    if not ar or not lat:
        continue
    a = existing_arabic_keys.get(ar)
    l = existing_latin_keys.get(lat)
    if a and l:
        covered.add((a.get('root'), l.get('accentKey')))

new_entries = []
for (arabic, latin), names in pairs.items():
    a = arabic_keys[arabic]
    l = latin_keys[latin]
    key = (a.get('root'), l.get('accentKey'))
    if key in covered:
        stats['skipped_already_covered'] += 1
        continue
    covered.add(key)
    stats['added'] += 1
    stats['added_from:' + names[0]] += 1
    new_entries.append({
        'source': SOURCE_ID,
        'source_line': 0,
        'headword': arabic,
        'arabic_script': arabic,
        'latin': [latin],
        'arabic_vocalized': [],
        'pos': None,
        'senses': [],
        'etymology': [],
        'flags': ['index_headword', 'no_turkish_meaning',
                  'needs_human_verification'],
        'latin_display': latin,
        'en_index_glosses': [],
        'en_index_pos': [],
        'provenance': [
            {
                'source': LICENSES[n][0],
                'license': LICENSES[n][1],
                'used_for': 'headword and Arabic spelling; no meaning is '
                            'displayed because the index carries none',
            }
            for n in dict.fromkeys(names)
        ],
    })

with open(OUT, 'w', encoding='utf-8') as f:
    for e in new_entries:
        f.write(json.dumps(e, ensure_ascii=False) + '\n')

with open(MERGED, 'w', encoding='utf-8') as f:
    for e in existing:
        f.write(json.dumps(e, ensure_ascii=False) + '\n')
    for e in new_entries:
        f.write(json.dumps(e, ensure_ascii=False) + '\n')

log = {
    'script': '02b_osmanlica_index.py',
    'run_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
    'input': str(SRC.relative_to(ROOT)),
    'counts': dict(stats),
    'entries_out': len(existing) + len(new_entries),
}
LOG.write_text(json.dumps(log, ensure_ascii=False, indent=1), encoding='utf-8')
print(json.dumps(log['counts'], ensure_ascii=False, indent=1))
