import argparse, json, shutil, sqlite3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'data/build/lugat.db'
DEST = ROOT / 'lugatapp/assets/db'

SLIM = [
    'DROP TABLE corpus_forms',
    'UPDATE provenance SET source_lines = NULL',
    'ALTER TABLE entries DROP COLUMN headword',
]
"""Data the apps never read; --slim leaves it in data/build/lugat.db only.
en_index stays: it is the hidden English search index (AGENTS.md)."""

parser = argparse.ArgumentParser()
parser.add_argument('--slim', action='store_true', help='drop the data the apps never read from the bundled copy')
args = parser.parse_args()

db = sqlite3.connect(f'file:{SRC}?mode=ro', uri=True)
meta = dict(db.execute('SELECT key, value FROM meta').fetchall())
db.close()
assert 'prototype_only' not in meta, 'refusing to bundle a prototype DB'

DEST.mkdir(parents=True, exist_ok=True)
target = DEST / 'lugat.db'
shutil.copyfile(SRC, target)
if args.slim:
    db = sqlite3.connect(target)
    for statement in SLIM:
        db.execute(statement)
    db.commit()
    db.execute('VACUUM')
    assert db.execute('PRAGMA integrity_check').fetchone()[0] == 'ok'
    db.close()
version = f"{meta['schema_version']}:{meta['built_at']}:{target.stat().st_size}"
(DEST / 'lugat.db.version').write_text(version + '\n', encoding='utf-8')
print(json.dumps({'copied': str(target.relative_to(ROOT)), 'version': version, 'slim': args.slim}))
