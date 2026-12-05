"""Gives EN-only entries Turkish senses through the Wiktionary en<->tr
translation tables, and turns their form-of/alt-of senses into `bkz.` links.

Inputs:
- data/staging/merged.jsonl (EN-only entries, `source == enwikt`)
- data/raw/kaikki/ota.jsonl (the entries' English senses, by source line)
- data/raw/wikt_pivot/en_tr.jsonl, tr_en.jsonl
  (tools/research/fetch_wikt_translations.py)

An English gloss is mapped only when the choice is unambiguous (strict rule,
measured in tools/research/measure_en_pivot.py --strict):
- a head term's Turkish translations form one sense group and the tr->en
  index confirms some of them, or the English word has a single sense;
- or exactly one translation sense overlaps the gloss text;
- or two or more head terms (synonyms) lead to the same Turkish word.
Otherwise the gloss is skipped. English text never enters a sense.

Idempotent: earlier `en-pivot` senses, flags and provenance are removed first.
Writes data/staging/en_pivot.jsonl (evidence) and en_pivot.log.json.
"""
import collections
import datetime
import json
import re
from pathlib import Path

from lugat_db import is_arabic_target

ROOT = Path(__file__).resolve().parents[2]
MERGED = ROOT / 'data/staging/merged.jsonl'
OTA = ROOT / 'data/raw/kaikki/ota.jsonl'
PIVOT = ROOT / 'data/raw/wikt_pivot'
EN_TR = PIVOT / 'en_tr.jsonl'
TR_EN = PIVOT / 'tr_en.jsonl'
OUT = ROOT / 'data/staging/en_pivot.jsonl'
LOG = ROOT / 'data/staging/en_pivot.log.json'

TAG = 'en-pivot'
FLAGS = {'en_pivot_meaning', 'en_pivot_see_also', 'needs_human_verification'}
PROVENANCE_USE = 'Turkish equivalents of English glosses via Wiktionary translation tables'
PROVENANCE = [
    ('en.wiktionary.org translation tables via kaikki.org (wiktextract)',
     'en_tr:', 'kaikki.org-dictionary-English.jsonl'),
    ('tr.wiktionary.org translation tables via kaikki.org (wiktextract)',
     'tr_en:', 'kaikki.org-dictionary-Türkçe.jsonl'),
]

STOP = set('''a an the of to in on or and for by with from as at into is be
that which who one ones any some something someone thing person its it his her
their this these those being used especially esp etc also usually often kind
type sort form act state quality'''.split())
DETERMINERS = ('a ', 'an ', 'the ', 'any ', 'one ', 'someone', 'something', 'of ')
POS_GROUP = {'postp': 'adp', 'prep': 'adp'}


def pos_group(pos):
    return POS_GROUP.get(pos, pos)


def words(text):
    return {w for w in re.findall(r'[a-z]+', (text or '').lower())
            if w not in STOP and len(w) > 2}


def head_terms(gloss, pos):
    text = re.sub(r'\([^)]*\)', '', gloss)
    terms = []
    for part in re.split(r'[;,]', text):
        part = part.strip().rstrip('.').strip()
        if pos == 'verb' and part.lower().startswith('to '):
            part = part[3:].strip()
        if not part or len(part.split()) > 3 or part.lower().startswith(DETERMINERS):
            break
        terms.append(part)
    return terms


def load_en_tr():
    index = collections.defaultdict(list)
    for line in open(EN_TR, encoding='utf-8'):
        r = json.loads(line)
        index[(r['word'], pos_group(r['pos']))].append(r)
    return index


def load_tr_en():
    index = collections.defaultdict(list)
    for line in open(TR_EN, encoding='utf-8'):
        r = json.loads(line)
        for t in r['translations']:
            index[(t['word'].lower(), pos_group(r['pos']))].append((r['word'], r['line']))
    return index


def en_rows(en_tr, term, group):
    return en_tr.get((term, group)) or en_tr.get((term.lower(), group)) or []


def pivot_gloss(gloss, pos, en_tr, tr_en):
    """Returns (accepted {turkish: rule}, evidence {turkish: lines}, outcome)."""
    group = pos_group(pos)
    terms = head_terms(gloss, pos)
    if not terms:
        return {}, {}, 'no_head_term'
    context = words(gloss)
    accepted = {}
    evidence = collections.defaultdict(set)
    votes = collections.defaultdict(set)
    seen_any = False
    for term in terms:
        rows = en_rows(en_tr, term, group)
        by_sense = collections.defaultdict(set)
        for r in rows:
            for t in r['translations']:
                by_sense[(r['line'], t.get('sense') or '')].add(t['word'])
                evidence[t['word']].add(f"en_tr:{r['line']}")
        reverse = set()
        for word, line in tr_en.get((term.lower(), group), []):
            reverse.add(word)
            evidence[word].add(f'tr_en:{line}')
        seen_any = seen_any or bool(by_sense or reverse)
        for ws in by_sense.values():
            for w in ws:
                votes[w].add(term)
        for w in reverse:
            votes[w].add(term)
        chosen, rule = None, None
        if len(by_sense) == 1:
            only = next(iter(by_sense.values()))
            if only & reverse:
                chosen, rule = only & reverse, 'single_sense_confirmed'
            elif sum(len(r['glosses']) for r in rows) <= 1:
                chosen, rule = only, 'monosemous'
        elif by_sense:
            overlapping = [ws for (_, sense), ws in by_sense.items()
                           if words(sense) & (context - words(term))]
            if len(overlapping) == 1:
                g = overlapping[0]
                chosen, rule = (g & reverse or g), 'sense_overlap'
        for w in chosen or ():
            accepted.setdefault(w, rule)
    if len(terms) > 1:
        for w, ts in votes.items():
            if len(ts) >= 2:
                accepted.setdefault(w, 'synonym_consensus')
    if accepted:
        return accepted, {w: sorted(evidence[w]) for w in accepted}, 'accepted'
    return {}, {}, 'ambiguous' if seen_any else 'no_translation'


def ota_lines(entry):
    lines = []
    for p in entry.get('provenance', []):
        lines += [int(n) for n in re.findall(r'ota\.jsonl:(\d+)', p.get('source_lines') or '')]
    return lines


def strip_previous(entry):
    entry['senses'] = [s for s in entry['senses'] if TAG not in s.get('tags', [])]
    entry['provenance'] = [p for p in entry['provenance'] if p.get('used_for') != PROVENANCE_USE]
    flags = set(entry['flags']) - FLAGS
    if not entry['senses']:
        flags.add('no_turkish_meaning')
    entry['flags'] = sorted(flags)


def main():
    en_tr, tr_en = load_en_tr(), load_tr_en()
    ota = {n: json.loads(l) for n, l in enumerate(open(OTA, encoding='utf-8'), 1)}
    entries = [json.loads(l) for l in open(MERGED, encoding='utf-8') if l.strip()]
    stats = collections.Counter()
    evidence_rows = []
    for e in entries:
        if e['source'] != 'enwikt':
            continue
        strip_previous(e)
        stats['entries'] += 1
        senses, seen, pivot_lines = [], set(), set()
        for line in ota_lines(e):
            for s in ota[line].get('senses', []):
                for kind in ('form_of', 'alt_of'):
                    words = [t['word'] for t in s.get(kind) or [] if t.get('word')]
                    targets = [w for w in words if is_arabic_target(w)]
                    if words and not targets:
                        stats['see_also_dropped_non_arabic'] += 1
                    elif len(targets) < len(words):
                        stats['see_also_targets_dropped_non_arabic'] += len(words) - len(targets)
                    key = (kind, tuple(targets))
                    if targets and key not in seen:
                        seen.add(key)
                        senses.append({
                            'glosses': [], 'tags': [TAG, kind.replace('_', '-')],
                            'raw_tags': [],
                            'form_of': [{'word': w} for w in targets] if kind == 'form_of' else None,
                            'alt_of': [{'word': w} for w in targets] if kind == 'alt_of' else None,
                        })
                        stats['see_also_senses'] += 1
                if s.get('form_of') or s.get('alt_of'):
                    continue
                for gloss in s.get('glosses', []):
                    gloss = gloss.strip()
                    if not gloss or ('gloss', gloss) in seen:
                        continue
                    seen.add(('gloss', gloss))
                    stats['glosses'] += 1
                    accepted, evidence, outcome = pivot_gloss(gloss, ota[line].get('pos'), en_tr, tr_en)
                    stats['gloss:' + outcome] += 1
                    if not accepted:
                        continue
                    turkish = sorted(accepted)
                    for rule in set(accepted.values()):
                        stats['rule:' + rule] += 1
                    evidence_rows.append({
                        'ota_line': line, 'arabic': e['arabic_script'], 'latin': e['latin_display'],
                        'english_gloss': gloss, 'turkish': turkish, 'rules': dict(sorted(accepted.items())),
                        'evidence': dict(sorted(evidence.items())),
                    })
                    for ev in evidence.values():
                        pivot_lines.update(ev)
                    if ('tr', tuple(turkish)) in seen:
                        continue
                    seen.add(('tr', tuple(turkish)))
                    senses.append({'glosses': turkish, 'tags': [TAG], 'raw_tags': [],
                                   'form_of': None, 'alt_of': None})
                    stats['meaning_senses'] += 1
        if not senses:
            stats['entries_unchanged'] += 1
            continue
        e['senses'] += senses
        flags = set(e['flags']) | {'needs_human_verification'}
        if any(not (s['form_of'] or s['alt_of']) for s in senses):
            flags.add('en_pivot_meaning')
            flags.discard('no_turkish_meaning')
            stats['entries_with_meaning'] += 1
        if any(s['form_of'] or s['alt_of'] for s in senses):
            flags.add('en_pivot_see_also')
            flags.discard('no_turkish_meaning')
            stats['entries_with_see_also'] += 1
        e['flags'] = sorted(flags)
        for name, prefix, extract in PROVENANCE:
            lines = sorted(int(x[len(prefix):]) for x in pivot_lines if x.startswith(prefix))
            if lines:
                e['provenance'].append({
                    'source': name, 'license': 'CC BY-SA 4.0 / GFDL',
                    'source_lines': ', '.join(f'{extract}:{n}' for n in lines),
                    'used_for': PROVENANCE_USE,
                })

    with open(MERGED, 'w', encoding='utf-8') as f:
        for e in entries:
            f.write(json.dumps(e, ensure_ascii=False) + '\n')
    with open(OUT, 'w', encoding='utf-8') as f:
        for r in evidence_rows:
            f.write(json.dumps(r, ensure_ascii=False) + '\n')
    fetch_log = json.loads((PIVOT / 'fetch.log.json').read_text())
    log = {
        'script': '02c_en_pivot.py',
        'run_at': datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds'),
        'inputs': {k: {'sha256': v['sha256'], 'url': v['url']} for k, v in fetch_log.items()},
        'counts': dict(sorted(stats.items())),
    }
    LOG.write_text(json.dumps(log, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(json.dumps(log['counts'], ensure_ascii=False, indent=1))


if __name__ == '__main__':
    main()
