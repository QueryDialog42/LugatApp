import json, re, collections, random
base = '/home/batug/Projects/LugatApp/data/raw/'
rows = [json.loads(l) for l in open(base + 'kaikki/ota.jsonl')]
for r in rows[100:103]:
    print(r['word'], [s.get('glosses') for s in r['senses']][:2], r.get('lang_code'))
tr = sum(1 for r in rows for s in r['senses'] for g in s.get('glosses', []) if re.search('[ğşıİ]', g))
print("glosses w/ tr-specific letters", tr)
q = []; m = []
for l in open(base + 'hf/data.jsonl'):
    d = json.loads(l)['messages']
    q.append(d[1]['content']); m.append(d[2]['content'])
print(len(q))
words = [re.match(r"'(.*)' kelimesinin", x) for x in q]
print("pattern match", sum(1 for w in words if w))
ws = set(w.group(1) for w in words if w)
print("distinct headwords", len(ws))
print("arabic script in any row", sum(1 for x in q + m if re.search('[\u0600-\u06ff]', x)))
random.seed(1)
for i in random.sample(range(len(q)), 8):
    print(q[i], '=>', m[i][:140])
