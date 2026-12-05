"""Streams two kaikki.org extracts and keeps only their English<->Turkish
translation tables.

- en.wiktionary English entries -> rows with Turkish translations
  (`data/raw/wikt_pivot/en_tr.jsonl`).
- tr.wiktionary Turkish entries -> rows with English translations, plus the
  entry's Turkish glosses (`data/raw/wikt_pivot/tr_en.jsonl`).

The full extracts are not stored; each line is parsed as it arrives and the
sha256 of the whole download is logged in `fetch.log.json`.
"""
import datetime
import hashlib
import json
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'data/raw/wikt_pivot'

SOURCES = {
    'en_tr': {
        'url': 'https://kaikki.org/dictionary/English/'
               'kaikki.org-dictionary-English.jsonl',
        'want': 'tr',
        'license': 'CC BY-SA 4.0 / GFDL (en.wiktionary.org via kaikki.org)',
    },
    'tr_en': {
        'url': 'https://kaikki.org/trwiktionary/T%C3%BCrk%C3%A7e/'
               'kaikki.org-dictionary-T%C3%BCrk%C3%A7e.jsonl',
        'want': 'en',
        'license': 'CC BY-SA 4.0 / GFDL (tr.wiktionary.org via kaikki.org)',
    },
}


def translations(row, want):
    found = []
    for sense_index, items in [(None, row.get('translations', []))] + [
        (i, s.get('translations', [])) for i, s in enumerate(row.get('senses', []))
    ]:
        for t in items:
            code = t.get('lang_code') or t.get('code')
            word = (t.get('word') or '').strip()
            if code != want or not word:
                continue
            item = {'word': word, 'sense': t.get('sense')}
            if sense_index is not None:
                item['sense_index'] = sense_index
            if t.get('tags'):
                item['tags'] = t['tags']
            if t.get('roman'):
                item['roman'] = t['roman']
            found.append(item)
    return found


def fetch(name, spec):
    request = urllib.request.Request(spec['url'], headers={'User-Agent': 'lugat-research'})
    digest = hashlib.sha256()
    stats = {'bytes': 0, 'rows': 0, 'bad_rows': 0, 'kept_rows': 0, 'kept_translations': 0}
    out_path = OUT / f'{name}.jsonl'
    with urllib.request.urlopen(request) as response, open(out_path, 'w', encoding='utf-8') as out:
        buffer = b''
        while True:
            chunk = response.read(1 << 20)
            if chunk:
                digest.update(chunk)
                stats['bytes'] += len(chunk)
                buffer += chunk
            lines = buffer.split(b'\n')
            buffer = b'' if not chunk else lines.pop()
            for raw in lines:
                if not raw.strip():
                    continue
                stats['rows'] += 1
                try:
                    row = json.loads(raw)
                except json.JSONDecodeError:
                    stats['bad_rows'] += 1
                    continue
                found = translations(row, spec['want'])
                if not found:
                    continue
                kept = {
                    'line': stats['rows'],
                    'word': row.get('word'),
                    'pos': row.get('pos'),
                    'glosses': [s.get('glosses', []) for s in row.get('senses', [])],
                    'translations': found,
                }
                out.write(json.dumps(kept, ensure_ascii=False) + '\n')
                stats['kept_rows'] += 1
                stats['kept_translations'] += len(found)
            if not chunk:
                break
            if stats['rows'] % 200000 < 50:
                print(name, stats['bytes'] >> 20, 'MiB', stats['rows'], 'rows', flush=True)
    return {
        'url': spec['url'],
        'license': spec['license'],
        'sha256': digest.hexdigest(),
        'output': str(out_path.relative_to(ROOT)),
        'fetched_at': datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds'),
        **stats,
    }


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    names = sys.argv[1:] or list(SOURCES)
    log_path = OUT / 'fetch.log.json'
    log = json.loads(log_path.read_text()) if log_path.exists() else {}
    for name in names:
        log[name] = fetch(name, SOURCES[name])
        log_path.write_text(json.dumps(log, ensure_ascii=False, indent=2) + '\n')
        print(json.dumps(log[name], ensure_ascii=False))


if __name__ == '__main__':
    main()
