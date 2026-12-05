"""SQLite dictionary schema and builder shared by the production and HF prototype DB scripts."""
import json, collections, datetime, sqlite3, time
from pathlib import Path

SCHEMA_VERSION = 1

SCHEMA = """
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
CREATE TABLE entries (
  id INTEGER PRIMARY KEY,
  headword TEXT NOT NULL,
  arabic TEXT,
  latin_display TEXT,
  pos TEXT,
  etymology TEXT NOT NULL,
  flags TEXT NOT NULL
);
CREATE TABLE latin_forms (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  text TEXT NOT NULL,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
CREATE TABLE arabic_vocalized (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  text TEXT NOT NULL,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
CREATE TABLE senses (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  glosses TEXT NOT NULL,
  tags TEXT NOT NULL,
  form_of TEXT,
  alt_of TEXT,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
CREATE TABLE provenance (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  source TEXT NOT NULL,
  license TEXT NOT NULL,
  source_lines TEXT,
  used_for TEXT,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
CREATE TABLE match_keys (
  kind TEXT NOT NULL,
  key TEXT NOT NULL,
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  PRIMARY KEY (kind, key, entry_id)
) WITHOUT ROWID;
CREATE TABLE en_index (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  gloss TEXT NOT NULL,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
CREATE TABLE corpus_forms (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  form TEXT NOT NULL,
  count INTEGER NOT NULL,
  source TEXT NOT NULL,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
"""

LOOKUP = """
SELECT e.id, e.headword, e.latin_display, e.pos
FROM match_keys m JOIN entries e ON e.id = m.entry_id
WHERE m.kind = ? AND m.key = ?
"""


def dumps(x):
    return json.dumps(x, ensure_ascii=False)


def read_jsonl(path):
    return [json.loads(l) for l in open(path, encoding='utf-8') if l.strip()]


def build(entries, keys, out, meta, sample_queries):
    """Writes entries and their lugat_core keys to a fresh SQLite file at out; returns a report dict."""
    assert len(entries) == len(keys), (len(entries), len(keys))
    out = Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    if out.exists():
        out.unlink()
    db = sqlite3.connect(out)
    db.executescript(SCHEMA)

    stats = collections.Counter()
    for i, (e, k) in enumerate(zip(entries, keys), 1):
        assert k['entry'] == i
        db.execute(
            'INSERT INTO entries VALUES (?,?,?,?,?,?,?)',
            (i, e['headword'], e['arabic_script'], e['latin_display'], e['pos'],
             dumps(e['etymology']), dumps(e['flags'])))
        for o, t in enumerate(e['latin']):
            db.execute('INSERT INTO latin_forms VALUES (?,?,?)', (i, o, t))
        for o, t in enumerate(e.get('arabic_vocalized') or []):
            db.execute('INSERT INTO arabic_vocalized VALUES (?,?,?)', (i, o, t))
        for o, s in enumerate(e['senses']):
            db.execute(
                'INSERT INTO senses VALUES (?,?,?,?,?,?)',
                (i, o, dumps(s['glosses']), dumps(s['tags'] + s['raw_tags']),
                 dumps(s['form_of']) if s['form_of'] else None,
                 dumps(s['alt_of']) if s['alt_of'] else None))
        for o, p in enumerate(e['provenance']):
            db.execute(
                'INSERT INTO provenance VALUES (?,?,?,?,?,?)',
                (i, o, p['source'], p['license'], p.get('source_lines'), p.get('used_for')))
        for o, g in enumerate(e['en_index_glosses']):
            db.execute('INSERT INTO en_index VALUES (?,?,?)', (i, o, g))
        for o, f in enumerate(k.get('corpus_forms') or []):
            db.execute(
                'INSERT INTO corpus_forms VALUES (?,?,?,?,?)',
                (i, o, f['form'], f['count'], 'churro'))
            stats['corpus_form_rows'] += 1
        rows = {(kind, key, i) for t in k['texts'] for kind, key in t['keys'].items() if key}
        db.executemany('INSERT INTO match_keys VALUES (?,?,?)', sorted(rows))
        stats['match_key_rows'] += len(rows)
        if not rows:
            stats['entries_without_any_key'] += 1

    built_at = datetime.datetime.now(datetime.timezone.utc).isoformat()
    db.executemany('INSERT INTO meta VALUES (?,?)', [
        ('schema_version', str(SCHEMA_VERSION)),
        ('built_at', built_at),
        *sorted(meta.items()),
    ])
    db.commit()

    counts = {t: db.execute(f'SELECT COUNT(*) FROM {t}').fetchone()[0] for t in (
        'entries', 'latin_forms', 'arabic_vocalized', 'senses', 'provenance',
        'match_keys', 'en_index', 'corpus_forms')}
    per_kind = dict(db.execute(
        'SELECT kind, COUNT(DISTINCT key) FROM match_keys GROUP BY kind').fetchall())
    integrity = db.execute('PRAGMA integrity_check').fetchone()[0]
    fk = db.execute('PRAGMA foreign_key_check').fetchall()
    db.execute('VACUUM')
    db.close()

    ro = sqlite3.connect(f'file:{out}?mode=ro', uri=True)
    plan = [r[3] for r in ro.execute('EXPLAIN QUERY PLAN ' + LOOKUP, sample_queries[0])]
    samples = []
    for kind, key in sample_queries:
        reps = 200
        hits = []
        t0 = time.perf_counter()
        for _ in range(reps):
            hits = ro.execute(LOOKUP, (kind, key)).fetchall()
        ms = (time.perf_counter() - t0) / reps * 1000
        samples.append({
            'kind': kind, 'key': key, 'hits': len(hits), 'avg_ms': round(ms, 4),
            'first_hits': [[r[1], r[2], r[3]] for r in hits[:8]],
        })
    ro.close()

    return {
        'run_at': built_at,
        'size_bytes': out.stat().st_size,
        'schema_version': SCHEMA_VERSION,
        'integrity_check': integrity,
        'foreign_key_violations': len(fk),
        'table_rows': counts,
        'distinct_keys_per_kind': per_kind,
        'counts': dict(stats),
        'query_plan': plan,
        'sample_queries': samples,
    }
