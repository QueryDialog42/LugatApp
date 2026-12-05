"""Measures how many EN-only entries reach a Turkish equivalent through the
Wiktionary en<->tr translation tables. Writes nothing into data/.

Usage: measure_en_pivot.py [--sample N] [--seed S] [--out path]
"""
import argparse
import collections
import json
import random
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MERGED = ROOT / 'data/staging/merged.jsonl'
EN_TR = ROOT / 'data/raw/wikt_pivot/en_tr.jsonl'
TR_EN = ROOT / 'data/raw/wikt_pivot/tr_en.jsonl'

STOP = set('''a an the of to in on or and for by with from as at into is be
that which who one ones any some something someone thing person its it his her
their this these those being used especially esp etc also usually often kind
type sort form act state quality'''.split())
POS_GROUP = {'name': 'name', 'noun': 'noun', 'verb': 'verb', 'adj': 'adj',
             'adv': 'adv', 'pron': 'pron', 'num': 'num', 'intj': 'intj',
             'postp': 'adp', 'prep': 'adp', 'conj': 'conj', 'particle': 'particle'}


def pos_group(pos):
    return POS_GROUP.get(pos, pos)


def words(text):
    return {w for w in re.findall(r"[a-z]+", (text or '').lower()) if w not in STOP and len(w) > 2}


def head_terms(gloss, pos):
    text = re.sub(r'\([^)]*\)', '', gloss)
    terms = []
    for part in re.split(r'[;,]', text):
        part = part.strip().rstrip('.').strip()
        if pos == 'verb' and part.lower().startswith('to '):
            part = part[3:].strip()
        if not part or len(part.split()) > 3:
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
            index[(t['word'].lower(), pos_group(r['pos']))].append(r['word'])
    return index


def en_candidates(en_tr, term, group):
    rows = en_tr.get((term, group)) or en_tr.get((term.lower(), group)) or []
    by_sense = collections.defaultdict(set)
    for r in rows:
        for t in r['translations']:
            sense = t.get('sense') or ''
            by_sense[(r['line'], sense)].add(t['word'])
    return by_sense


def pivot_gloss(gloss, pos, en_tr, tr_en):
    group = pos_group(pos)
    terms = head_terms(gloss, pos)
    if not terms:
        return None, 'no_head_term', []
    context = words(gloss)
    accepted = {}
    reasons = set()
    for term in terms:
        by_sense = en_candidates(en_tr, term, group)
        reverse = set(tr_en.get((term.lower(), group), []))
        all_en = set().union(*by_sense.values()) if by_sense else set()
        agree = all_en & reverse
        if agree:
            for w in agree:
                accepted.setdefault(w, 'both_indexes_agree')
            reasons.add('both_indexes_agree')
            continue
        if len(by_sense) == 1:
            for w in all_en:
                accepted.setdefault(w, 'single_sense_table')
            reasons.add('single_sense_table')
            continue
        overlapping = [ws for (_, sense), ws in by_sense.items()
                       if words(sense) & (context - words(term))]
        if len(overlapping) == 1:
            for w in overlapping[0]:
                accepted.setdefault(w, 'sense_overlap')
            reasons.add('sense_overlap')
            continue
        if by_sense or reverse:
            reasons.add('ambiguous')
    if accepted:
        return sorted(accepted), '+'.join(sorted({v for v in accepted.values()})), terms
    if 'ambiguous' in reasons:
        return None, 'ambiguous', terms
    return None, 'no_translation', terms


DETERMINERS = ('a ', 'an ', 'the ', 'any ', 'one ', 'someone', 'something', 'of ')


def head_terms_strict(gloss, pos):
    terms = []
    for term in head_terms(gloss, pos):
        if term.lower().startswith(DETERMINERS):
            break
        terms.append(term)
    return terms


def english_sense_count(en_tr, term, group):
    rows = en_tr.get((term, group)) or en_tr.get((term.lower(), group)) or []
    return sum(len(r['glosses']) for r in rows)


def pivot_gloss_strict(gloss, pos, en_tr, tr_en):
    group = pos_group(pos)
    terms = head_terms_strict(gloss, pos)
    if not terms:
        return None, 'no_head_term', []
    context = words(gloss)
    accepted = {}
    votes = collections.defaultdict(set)
    seen_any = False
    for term in terms:
        by_sense = en_candidates(en_tr, term, group)
        reverse = set(tr_en.get((term.lower(), group), []))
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
            elif english_sense_count(en_tr, term, group) <= 1:
                chosen, rule = only, 'monosemous'
        elif by_sense:
            overlapping = [ws for (_, sense), ws in by_sense.items()
                           if words(sense) & (context - words(term))]
            if len(overlapping) == 1:
                g = overlapping[0]
                chosen, rule = (g & reverse or g), 'sense_overlap'
        if chosen:
            for w in chosen:
                accepted.setdefault(w, rule)
    if len(terms) > 1:
        for w, ts in votes.items():
            if len(ts) >= 2:
                accepted.setdefault(w, 'synonym_consensus')
    if accepted:
        return sorted(accepted), '+'.join(sorted(set(accepted.values()))), terms
    return None, 'ambiguous' if seen_any else 'no_translation', terms


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--sample', type=int, default=50)
    ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('--strict', action='store_true')
    ap.add_argument('--out')
    args = ap.parse_args()
    pivot = pivot_gloss_strict if args.strict else pivot_gloss
    en_tr, tr_en = load_en_tr(), load_tr_en()
    stats = collections.Counter()
    covered = []
    uncovered = []
    for line in open(MERGED, encoding='utf-8'):
        e = json.loads(line)
        if e['source'] != 'enwikt':
            continue
        stats['entries'] += 1
        if 'form_or_alt_of' in e['flags']:
            stats['entries_form_or_alt_of'] += 1
            continue
        results = []
        for gloss in e['en_index_glosses']:
            stats['glosses'] += 1
            tr, rule, terms = pivot(gloss, e['pos'], en_tr, tr_en)
            stats['gloss:' + rule.split('+')[0] if not tr else 'gloss:accepted'] += 1
            if tr:
                for part in rule.split('+'):
                    stats['rule:' + part] += 1
            results.append({'gloss': gloss, 'terms': terms, 'tr': tr, 'rule': rule})
        item = {'id_line': e['source_line'], 'latin': e['latin_display'],
                'arabic': e['arabic_script'], 'pos': e['pos'], 'results': results}
        if any(r['tr'] for r in results):
            stats['entries_covered'] += 1
            covered.append(item)
        else:
            stats['entries_uncovered'] += 1
            uncovered.append(item)
    print(json.dumps(dict(sorted(stats.items())), indent=2))
    random.seed(args.seed)
    sample = random.sample(covered, min(args.sample, len(covered)))
    if args.out:
        Path(args.out).write_text(json.dumps(
            {'stats': stats, 'sample': sample,
             'uncovered_sample': random.sample(uncovered, min(30, len(uncovered)))},
            ensure_ascii=False, indent=1))
    for item in sample:
        for r in item['results']:
            if r['tr']:
                print(f"{item['latin']} ({item['pos']}) | {r['gloss'][:60]} → {', '.join(r['tr'])} [{r['rule']}]")


if __name__ == '__main__':
    main()
