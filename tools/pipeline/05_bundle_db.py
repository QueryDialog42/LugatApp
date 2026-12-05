import json, shutil, sqlite3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'data/build/lugat.db'
DEST = ROOT / 'lugatapp/assets/db'

db = sqlite3.connect(f'file:{SRC}?mode=ro', uri=True)
meta = dict(db.execute('SELECT key, value FROM meta').fetchall())
db.close()
assert 'prototype_only' not in meta, 'refusing to bundle a prototype DB'

DEST.mkdir(parents=True, exist_ok=True)
shutil.copyfile(SRC, DEST / 'lugat.db')
version = f"{meta['schema_version']}:{meta['built_at']}:{SRC.stat().st_size}"
(DEST / 'lugat.db.version').write_text(version + '\n', encoding='utf-8')
print(json.dumps({'copied': str((DEST / 'lugat.db').relative_to(ROOT)), 'version': version}))
