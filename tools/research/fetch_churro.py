"""Downloads the CHURRO Ottoman Turkish subset transcriptions from the Hugging Face datasets server."""
import json, collections, datetime, time, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'data/raw/churro/churro_ota.jsonl'
LOG = ROOT / 'data/raw/churro/fetch.log.json'
DATASET = 'OttomanNLP%2FCHURRO-Ottoman-Turkish-Subset'
BASE = ('https://datasets-server.huggingface.co/rows?dataset=' + DATASET +
        '&config=default&split=train')
STEP = 50

OUT.parent.mkdir(parents=True, exist_ok=True)
rows = []
offset = 0
while True:
    url = f'{BASE}&offset={offset}&length={STEP}'
    payload = None
    for attempt in range(4):
        try:
            with urllib.request.urlopen(url, timeout=120) as r:
                payload = json.load(r)
            break
        except Exception as exc:
            if attempt == 3:
                raise
            time.sleep(2 + attempt * 2)
    batch = payload.get('rows', [])
    if not batch:
        break
    for item in batch:
        rows.append({
            'row_idx': item['row_idx'],
            'text': item['row']['original_transcription'],
        })
    offset += STEP

with open(OUT, 'w', encoding='utf-8') as f:
    for row in rows:
        f.write(json.dumps(row, ensure_ascii=False) + '\n')

log = {
    'script': 'fetch_churro.py',
    'run_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
    'dataset': 'OttomanNLP/CHURRO-Ottoman-Turkish-Subset',
    'license': 'CC BY 4.0',
    'output': str(OUT.relative_to(ROOT)),
    'rows': len(rows),
    'chars': sum(len(r['text']) for r in rows),
}
LOG.write_text(json.dumps(log, ensure_ascii=False, indent=1), encoding='utf-8')
print(json.dumps(log, ensure_ascii=False, indent=1))
