import json, re, collections, datetime, sys
from pathlib import Path

from lugat_db import is_broken_arabic

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'data/raw/kaikki_tr/ota_tr.jsonl'
OUT = ROOT / 'data/staging/trwikt.jsonl'
LOG = ROOT / 'data/staging/trwikt.log.json'
OUT.parent.mkdir(parents=True, exist_ok=True)

ARABIC = re.compile('[\u0600-\u06ff\u0750-\u077f\ufb50-\ufdff\ufe70-\ufeff]')
FIX_CATS = {
    'Alfabesi düzeltilmesi gereken sözcükler',
    'Osmanlı Türkçesi alfabesi düzeltilmesi gereken sözcükler',
}
MISSING_TR_CAT = 'Alfabe çevirisi eksik sözcükler'
TRANSLIT_PLACEHOLDERS = {'alfabe çevirisi gerekiyor'}

stats = collections.Counter()
seen_ids = set()

with open(SRC, encoding='utf-8') as fin, open(OUT, 'w', encoding='utf-8') as fout:
    for line_no, line in enumerate(fin, 1):
        r = json.loads(line)
        stats['read'] += 1
        word = r['word']
        if ARABIC.search(word) and is_broken_arabic(word):
            stats['skipped_latin_in_arabic_headword'] += 1
            continue
        forms = r.get('forms', [])
        latin = []
        vocalized = []
        for f in forms:
            if 'transliteration' not in f.get('tags', []):
                continue
            if f['form'].strip().casefold() in TRANSLIT_PLACEHOLDERS:
                stats['dropped_translit_placeholder'] += 1
                continue
            if ARABIC.search(f['form']):
                if is_broken_arabic(f['form']):
                    stats['dropped_latin_in_vocalized'] += 1
                    continue
                if f['form'] not in vocalized:
                    vocalized.append(f['form'])
                continue
            if f['form'] not in latin:
                latin.append(f['form'])
        senses = []
        for s in r.get('senses', []):
            g = [x.strip() for x in s.get('glosses', []) if x.strip()]
            if not g:
                continue
            senses.append({
                'glosses': g,
                'tags': s.get('tags', []),
                'raw_tags': s.get('raw_tags', []),
                'form_of': s.get('form_of'),
                'alt_of': s.get('alt_of'),
                'sense_id': s.get('id'),
            })
        if not senses:
            stats['skipped_no_gloss'] += 1
            continue
        cats = {c['name'] for c in r.get('categories', [])}
        flags = []
        head_is_arabic = bool(ARABIC.search(word))
        if not head_is_arabic:
            flags.append('latin_headword_no_arabic_script')
        if not latin and head_is_arabic:
            flags.append('no_latin_transliteration')
        if vocalized:
            flags.append('source_translit_is_arabic_script')
        if len(latin) > 1:
            flags.append('multiple_transliterations')
        if cats & FIX_CATS:
            flags.append('source_marks_alphabet_needs_fix')
        if MISSING_TR_CAT in cats:
            flags.append('source_marks_transliteration_missing')
        if any(s['form_of'] or s['alt_of'] for s in senses):
            flags.append('form_or_alt_of')
        key = (word, r.get('pos'), tuple(latin))
        rec = {
            'source': 'trwikt',
            'source_line': line_no,
            'headword': word,
            'arabic_script': word if head_is_arabic else None,
            'latin': latin,
            'arabic_vocalized': vocalized,
            'pos': r.get('pos'),
            'senses': senses,
            'etymology': r.get('etymology_texts', []),
            'flags': flags,
        }
        if key in seen_ids:
            stats['duplicate_key'] += 1
            rec['flags'].append('duplicate_key')
        seen_ids.add(key)
        for fl in flags:
            stats['flag:' + fl] += 1
        fout.write(json.dumps(rec, ensure_ascii=False) + '\n')
        stats['written'] += 1
        stats['senses'] += len(senses)

log = {
    'script': '01_extract_trwikt.py',
    'run_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
    'input': str(SRC.relative_to(ROOT)),
    'output': str(OUT.relative_to(ROOT)),
    'counts': dict(stats),
}
LOG.write_text(json.dumps(log, ensure_ascii=False, indent=1), encoding='utf-8')
print(json.dumps(log['counts'], ensure_ascii=False, indent=1))
