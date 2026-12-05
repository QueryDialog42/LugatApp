"""Breaks down the osmanlica.github.io words.js index by dictionary and shape."""
import collections
import json
import re

PATH = '/tmp/words.js'

text = open(PATH, encoding='utf-8', errors='replace').read()
arrays = re.findall(r'var\s+(\w+)\s*=\s*(\[.*?\]);', text, re.S)
print('arrays', [(name, len(body)) for name, body in arrays])

for name, body in arrays:
    rows = json.loads(body)
    print('===', name, 'rows', len(rows))
    print('keys', sorted({k for r in rows for k in r}))
    print('dicts', collections.Counter(r.get('DictName') for r in rows).most_common(10))
    arabic = [r for r in rows if re.search(r'[\u0600-\u06ff]', r.get('Key', ''))]
    print('arabic keys', len(arabic), 'unique', len({r['Key'] for r in arabic}))
    print('sample', json.dumps(rows[:3], ensure_ascii=False)[:400])
    print('arabic sample', json.dumps(arabic[:5], ensure_ascii=False)[:500])
