"""Downloads the osmanlica.github.io headword index of four Ottoman dictionaries."""
import datetime
import hashlib
import json
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'data/raw/osmanlica_index/words.js'
LOG = ROOT / 'data/raw/osmanlica_index/fetch.log.json'
URL = ('https://raw.githubusercontent.com/osmanlica/osmanlica.github.io/'
       'master/words.js')

OUT.parent.mkdir(parents=True, exist_ok=True)
with urllib.request.urlopen(URL, timeout=180) as r:
    data = r.read()
OUT.write_bytes(data)

log = {
    'script': 'fetch_osmanlica_index.py',
    'run_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
    'url': URL,
    'output': str(OUT.relative_to(ROOT)),
    'bytes': len(data),
    'sha256': hashlib.sha256(data).hexdigest(),
    'dictionaries': {
        'Kamus-ı Turki': 'Şemseddin Sâmi, 1899-1900, public domain',
        'Kamus-ı Osmani': 'Said Bey, 1889-1890, public domain',
        "Kamus-ul'Alam": 'Şemseddin Sâmi, 1889-1898, public domain',
        'Lugat-ı Remzi': 'Remzi, 1888, public domain',
        'İngilizce - Osmanlıca': 'English-Ottoman lexicon, public domain',
    },
    'license': 'public domain dictionaries; index compiled by osmanlica.github.io',
}
LOG.write_text(json.dumps(log, ensure_ascii=False, indent=1), encoding='utf-8')
print(json.dumps(log, ensure_ascii=False, indent=1))
