import json, re, collections
base = '/home/batug/Projects/LugatApp/data/raw/'

def has_ar(s):
    return any('\u0600' <= c <= '\u06ff' for c in s)

en = [json.loads(l) for l in open(base + 'kaikki/ota.jsonl')]
tr = [json.loads(l) for l in open(base + 'kaikki_tr/ota_tr.jsonl')]
print("TR lines", len(tr), "distinct words", len(set(r['word'] for r in tr)))
print("TR pos", collections.Counter(r.get('pos') for r in tr).most_common(10))
print("TR arabic-script headwords", sum(1 for r in tr if has_ar(r['word'])))
print("TR with glosses", sum(1 for r in tr if any(s.get('glosses') for s in r.get('senses', []))))
print("TR with etymology_text", sum(1 for r in tr if r.get('etymology_text')))
print("TR rows with 'forms'", sum(1 for r in tr if r.get('forms')))
print("TR lang_code", collections.Counter(r.get('lang_code') for r in tr))
print("TR top-level keys", collections.Counter(k for r in tr for k in r).most_common(15))
for r in tr[:4]:
    print(json.dumps(r, ensure_ascii=False)[:700])
ten = set(r['word'] for r in en if has_ar(r['word']))
ttr = set(r['word'] for r in tr if has_ar(r['word']))
print("EN arabic headwords", len(ten), "TR arabic headwords", len(ttr), "intersection", len(ten & ttr), "union", len(ten | ttr))
tr_gloss_letters = sum(1 for r in tr for s in r.get('senses', []) for g in s.get('glosses', []) if re.search('[ğşıİöüçÖÜÇĞŞ]', g))
tr_gloss_total = sum(1 for r in tr for s in r.get('senses', []) for g in s.get('glosses', []))
print("TR glosses total", tr_gloss_total, "with Turkish letters", tr_gloss_letters)
print("TR romanization-tag forms", sum(1 for r in tr if any('romanization' in (f.get('tags') or []) for f in r.get('forms', []))))
print("TR rows w/ 'roman' in any form", sum(1 for r in tr if any(f.get('roman') for f in r.get('forms', []))))

hf_other = []
hf_head = collections.Counter()
for l in open(base + 'hf/data.jsonl'):
    d = json.loads(l)['messages']
    q, a = d[1]['content'], d[2]['content']
    m = re.match(r"'(.*)' kelimesinin anlamı nedir\?", q)
    if m:
        hf_head[m.group(1)] += 1
    else:
        hf_other.append((q, a))
print("HF other rows", len(hf_other))
pat = collections.Counter(re.sub(r"'[^']*'", "'X'", q) for q, a in hf_other)
for k, v in pat.most_common(8):
    print("  ", v, k[:120])
print("HF headwords w/ >1 rows", sum(1 for v in hf_head.values() if v > 1), "max", max(hf_head.values()))
for q, a in hf_other[:3]:
    print("HF other sample:", q, "=>", a[:100])
hfw = set(w.lower() for w in hf_head)
enlat = set()
for r in en:
    for f in r.get('forms', []):
        if 'romanization' in (f.get('tags') or []):
            enlat.add(f['form'].lower())
print("EN romanizations", len(enlat), "HF headwords", len(hfw), "overlap (case-folded, no accent fold)", len(enlat & hfw))

z = [l.strip() for l in open(base + 'zemberek/master-dictionary.dict', encoding='utf-8') if l.strip() and not l.startswith('#')]
print("Zemberek non-comment lines", len(z))
for k in ('kalem', 'kitap', 'ağız', 'hâl', 'saat', 'kelime', 'kilim', 'kelam', 'kelâm'):
    print("  zemberek", k, [x for x in z if x.split()[0] == k][:2])
