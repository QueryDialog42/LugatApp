"""Inspects candidate Ottoman word sources before any of them is trusted."""
import collections
import random
import re
import sqlite3
import sys

IMLA = '/tmp/imla.db'
WORDS_JS = '/tmp/words.js'


def imla():
    db = sqlite3.connect(IMLA)
    rows = db.execute('SELECT Latince, Osmanlica, Aciklama FROM Kelime').fetchall()
    tags = collections.Counter()
    for _, _, aciklama in rows:
        found = re.findall(r'\((\w+)\)\s*$', aciklama.strip())
        if found:
            tags[found[-1]] += 1
    print('rows', len(rows))
    print('etymology tags', tags.most_common(12))
    random.seed(3)
    for latin, arabic, aciklama in random.sample(rows, 20):
        print(repr(latin), repr(arabic), repr(aciklama))


def words_js():
    text = open(WORDS_JS, encoding='utf-8', errors='replace').read()
    print('len', len(text))
    print('arabic chars', len(re.findall(r'[\u0600-\u06ff]', text)))
    print(text[:300])


if __name__ == '__main__':
    {'imla': imla, 'words': words_js}[sys.argv[1]]()
