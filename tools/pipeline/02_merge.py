import json, re, collections, datetime, unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TR = ROOT / 'data/staging/trwikt.jsonl'
EN = ROOT / 'data/raw/kaikki/ota.jsonl'
OUT = ROOT / 'data/staging/merged.jsonl'
LOG = ROOT / 'data/staging/merged.log.json'

ARABIC = re.compile('[\u0600-\u06ff\u0750-\u077f\ufb50-\ufdff\ufe70-\ufeff]')


def fold(s):
    s = s.casefold().replace('ı', 'i')
    s = unicodedata.normalize('NFD', s)
    s = ''.join(c for c in s if unicodedata.category(c) != 'Mn')
    return re.sub(r"[\s'’ʼʿʾ-]", '', s)


def exact(s):
    return s.casefold().strip()


stats = collections.Counter()
merge_log = []

tr_rows = [json.loads(l) for l in open(TR, encoding='utf-8')]

groups = collections.OrderedDict()
for r in tr_rows:
    key = (r['headword'], r['pos'], tuple(r['latin']))
    groups.setdefault(key, []).append(r)

entries = []
for key, rs in groups.items():
    base = rs[0]
    if len(rs) > 1:
        seen = {tuple(s['glosses']) for s in base['senses']}
        for extra in rs[1:]:
            for s in extra['senses']:
                if tuple(s['glosses']) not in seen:
                    base['senses'].append(s)
                    seen.add(tuple(s['glosses']))
            base['etymology'] = base['etymology'] or extra['etymology']
        base['flags'] = sorted(set(base['flags']) | {'merged_duplicates'})
        merge_log.append({
            'headword': key[0], 'pos': key[1], 'latin': list(key[2]),
            'merged_source_lines': [x['source_line'] for x in rs],
        })
        stats['duplicate_groups_merged'] += 1
        stats['duplicate_rows_absorbed'] += len(rs) - 1
    entries.append(base)

en_by_arabic = collections.defaultdict(list)
en_by_latin_exact = collections.defaultdict(list)
en_by_latin_fold = collections.defaultdict(list)
en_rows = 0
for en_line, line in enumerate(open(EN, encoding='utf-8'), 1):
    r = json.loads(line)
    en_rows += 1
    if not ARABIC.search(r['word']):
        continue
    romans = []
    for f in r.get('forms', []):
        if 'romanization' in f.get('tags', []) and f['form'] not in romans:
            romans.append(f['form'])
    glosses = []
    for s in r.get('senses', []):
        for g in s.get('glosses', []):
            if g.strip() and g.strip() not in glosses:
                glosses.append(g.strip())
    rec = {
        'arabic': r['word'], 'romans': romans, 'glosses': glosses, 'pos': r.get('pos'),
        'line': en_line,
        'form_or_alt': any(s.get('form_of') or s.get('alt_of') for s in r.get('senses', [])),
    }
    en_by_arabic[r['word']].append(rec)
    for rm in romans:
        en_by_latin_exact[exact(rm)].append(rec)
        en_by_latin_fold[fold(rm)].append(rec)
stats['en_rows_read'] = en_rows

used_en = set()
for e in entries:
    if e['arabic_script'] is None and e['latin'] == [] and e['headword']:
        pass
    if e['arabic_script'] is None:
        lat = e['headword']
        cands = {c['arabic'] for c in en_by_latin_exact.get(exact(lat), [])}
        tier = 'exact'
        if not cands:
            cands = {c['arabic'] for c in en_by_latin_fold.get(fold(lat), [])}
            tier = 'folded'
        if len(cands) == 1:
            e['arabic_script'] = next(iter(cands))
            e['flags'] = sorted(set(e['flags'] + ['arabic_filled_from_en_unique_' + tier]) - {'latin_headword_no_arabic_script'})
            stats['arabic_filled_' + tier] += 1
        elif len(cands) > 1:
            stats['arabic_fill_ambiguous'] += 1
        else:
            stats['arabic_fill_none'] += 1

    e['latin_display'] = e['latin'][0] if e['latin'] else (e['headword'] if not ARABIC.search(e['headword']) else None)
    e['en_index_glosses'] = []
    e['en_index_pos'] = []
    ar = e['arabic_script']
    if not ar:
        continue
    cands = en_by_arabic.get(ar, [])
    if not cands:
        stats['tr_no_en_candidate'] += 1
        continue
    lat_keys = [exact(x) for x in e['latin']] or ([exact(e['headword'])] if not ARABIC.search(e['headword']) else [])
    matched = [c for c in cands if any(exact(r) in lat_keys for r in c['romans'])]
    tier = 'exact_latin'
    if not matched:
        lat_f = [fold(x) for x in e['latin']] or ([fold(e['headword'])] if not ARABIC.search(e['headword']) else [])
        matched = [c for c in cands if any(fold(r) in lat_f for r in c['romans'])]
        tier = 'folded_latin'
    if not matched:
        stats['en_join_latin_mismatch_not_attached'] += 1
        continue
    for c in matched:
        used_en.add((c['arabic'], tuple(c['romans'])))
        for g in c['glosses']:
            if g not in e['en_index_glosses']:
                e['en_index_glosses'].append(g)
        if c['pos'] and c['pos'] not in e['en_index_pos']:
            e['en_index_pos'].append(c['pos'])
    e['flags'] = sorted(set(e['flags'] + ['en_index_attached_' + tier]))
    stats['en_attached_' + tier] += 1

tr_arabic = {e['arabic_script'] for e in entries if e['arabic_script']}
en_only_groups = collections.OrderedDict()
for ar, cs in en_by_arabic.items():
    for c in cs:
        if (c['arabic'], tuple(c['romans'])) in used_en:
            continue
        en_only_groups.setdefault((c['arabic'], tuple(c['romans']), c['pos']), []).append(c)
for (ar, romans, pos), cs in en_only_groups.items():
    glosses = []
    for c in cs:
        glosses += [g for g in c['glosses'] if g not in glosses]
    flags = ['en_only', 'no_turkish_meaning']
    if not romans:
        flags.append('no_latin_transliteration')
    if len(romans) > 1:
        flags.append('multiple_transliterations')
    if any(c['form_or_alt'] for c in cs):
        flags.append('form_or_alt_of')
    if ar in tr_arabic:
        flags.append('en_only_arabic_matches_tr_entry')
    if len(cs) > 1:
        flags.append('merged_duplicates')
    for f in flags:
        stats['en_only_flag:' + f] += 1
    entries.append({
        'source': 'enwikt',
        'source_line': cs[0]['line'],
        'source_lines': [c['line'] for c in cs],
        'headword': ar,
        'arabic_script': ar,
        'latin': list(romans),
        'arabic_vocalized': [],
        'pos': pos,
        'senses': [],
        'etymology': [],
        'flags': sorted(flags),
        'latin_display': romans[0] if romans else None,
        'en_index_glosses': glosses,
        'en_index_pos': [pos] if pos else [],
    })
stats['en_only_entries_imported'] = len(en_only_groups)
stats['en_only_rows_imported'] = sum(len(cs) for cs in en_only_groups.values())
stats['entries_out'] = len(entries)
stats['entries_with_en_index'] = sum(1 for e in entries if e['en_index_glosses'])

with open(OUT, 'w', encoding='utf-8') as f:
    for e in entries:
        if e['source'] == 'enwikt':
            e['provenance'] = [{
                'source': 'en.wiktionary.org via kaikki.org (wiktextract)',
                'license': 'CC BY-SA 4.0 / GFDL',
                'source_lines': ', '.join('data/raw/kaikki/ota.jsonl:' + str(n) for n in e.pop('source_lines')),
                'used_for': 'headword, Arabic script, transliteration and word class; English glosses are a hidden search index only and are never displayed',
            }]
            f.write(json.dumps(e, ensure_ascii=False) + '\n')
            continue
        e['provenance'] = [{
            'source': 'tr.wiktionary.org via kaikki.org (wiktextract)',
            'license': 'CC BY-SA 4.0 / GFDL',
            'source_lines': 'data/raw/kaikki_tr/ota_tr.jsonl:' + str(e['source_line']),
        }]
        if e['en_index_glosses'] or any(x.startswith('arabic_filled') for x in e['flags']):
            e['provenance'].append({
                'source': 'en.wiktionary.org via kaikki.org (wiktextract)',
                'license': 'CC BY-SA 4.0 / GFDL',
                'used_for': 'hidden search index and/or Arabic-script fill only; English text is never displayed',
            })
        f.write(json.dumps(e, ensure_ascii=False) + '\n')

log = {
    'script': '02_merge.py',
    'run_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
    'counts': dict(stats),
    'merged_duplicate_groups': merge_log,
}
LOG.write_text(json.dumps(log, ensure_ascii=False, indent=1), encoding='utf-8')
print(json.dumps(log['counts'], ensure_ascii=False, indent=1))
