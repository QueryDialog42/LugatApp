"""SQLite dictionary schema and builder shared by the production and HF prototype DB scripts."""
import json, collections, datetime, re, sqlite3, time
from pathlib import Path

SCHEMA_VERSION = 3

ARABIC_CHAR = re.compile('[\u0600-\u06ff\u0750-\u077f\ufb50-\ufdff\ufe70-\ufeff]')
ARABIC_LETTER = re.compile(
    '[\u0621-\u064a\u0671-\u06d3\u06fa-\u06ff\u0750-\u077f\ufb50-\ufdff\ufe70-\ufeff]')
LATIN_LETTER = re.compile('[A-Za-z\u00c0-\u024f]')
DIGIT = re.compile('[0-9\u0660-\u0669\u06f0-\u06f9]')


def is_broken_arabic(text):
    """True if an Arabic-script spelling carries a Latin letter, or a digit
    next to Arabic letters (`كلمh`, `استغاث١`). A digit-only numeral is kept."""
    return bool(LATIN_LETTER.search(text)) or bool(
        DIGIT.search(text) and ARABIC_LETTER.search(text))


def is_arabic_target(text):
    """True if a form-of/alt-of target is an Arabic-script word, not English text."""
    return bool(ARABIC_CHAR.search(text)) and not is_broken_arabic(text)


def broken_arabic_fields(entry):
    """Lists the Arabic-script fields of a merged entry that fail [is_broken_arabic]."""
    found = []
    if entry.get('arabic_script') and is_broken_arabic(entry['arabic_script']):
        found.append(('arabic_script', entry['arabic_script']))
    head = entry.get('headword') or ''
    if ARABIC_CHAR.search(head) and is_broken_arabic(head):
        found.append(('headword', head))
    for v in entry.get('arabic_vocalized') or []:
        if is_broken_arabic(v):
            found.append(('arabic_vocalized', v))
    for s in entry.get('senses') or []:
        for kind in ('form_of', 'alt_of'):
            for t in s.get(kind) or []:
                if t.get('word') and not is_arabic_target(t['word']):
                    found.append((kind, t['word']))
    return found


SCHEMA = """
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
CREATE TABLE flag_sets (id INTEGER PRIMARY KEY, flags TEXT NOT NULL UNIQUE);
CREATE TABLE entries (
  id INTEGER PRIMARY KEY,
  headword TEXT NOT NULL,
  arabic TEXT,
  latin_display TEXT,
  pos TEXT,
  etymology TEXT NOT NULL,
  flag_set INTEGER NOT NULL REFERENCES flag_sets(id)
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
CREATE TABLE sources (
  id INTEGER PRIMARY KEY,
  source TEXT NOT NULL,
  license TEXT NOT NULL,
  used_for TEXT
);
CREATE TABLE provenance (
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  ord INTEGER NOT NULL,
  source_id INTEGER NOT NULL REFERENCES sources(id),
  source_lines TEXT,
  PRIMARY KEY (entry_id, ord)
) WITHOUT ROWID;
CREATE TABLE key_kinds (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);
CREATE TABLE match_keys (
  key TEXT NOT NULL,
  entry_id INTEGER NOT NULL REFERENCES entries(id),
  kinds INTEGER NOT NULL,
  PRIMARY KEY (key, entry_id)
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
WHERE m.kinds & (SELECT 1 << id FROM key_kinds WHERE name = ?) AND m.key = ?
"""
"""`match_keys.kinds` is a bitmask: bit `key_kinds.id` is set for every kind
under which the entry has the key."""


def dumps(x):
    return json.dumps(x, ensure_ascii=False)


def read_jsonl(path):
    return [json.loads(l) for l in open(path, encoding='utf-8') if l.strip()]


class _Interned(dict):
    """Assigns ids 1, 2, ... to values in first-seen order."""

    def id(self, value):
        return self.setdefault(value, len(self) + 1)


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
    flag_sets, sources, kinds = _Interned(), _Interned(), _Interned()
    for name in sorted({kind for k in keys for t in k['texts'] for kind in t['keys']}):
        kinds.id(name)
    for i, (e, k) in enumerate(zip(entries, keys), 1):
        assert k['entry'] == i
        db.execute(
            'INSERT INTO entries VALUES (?,?,?,?,?,?,?)',
            (i, e['headword'], e['arabic_script'], e['latin_display'], e['pos'],
             dumps(e['etymology']), flag_sets.id(dumps(e['flags']))))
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
                'INSERT INTO provenance VALUES (?,?,?,?)',
                (i, o, sources.id((p['source'], p['license'], p.get('used_for'))),
                 p.get('source_lines')))
        for o, g in enumerate(e['en_index_glosses']):
            db.execute('INSERT INTO en_index VALUES (?,?,?)', (i, o, g))
        for o, f in enumerate(k.get('corpus_forms') or []):
            db.execute(
                'INSERT INTO corpus_forms VALUES (?,?,?,?,?)',
                (i, o, f['form'], f['count'], 'churro'))
            stats['corpus_form_rows'] += 1
        rows = collections.Counter()
        for kind, key in {(kind, key) for t in k['texts'] for kind, key in t['keys'].items() if key}:
            rows[key] |= 1 << kinds[kind]
        db.executemany('INSERT INTO match_keys VALUES (?,?,?)',
                       [(key, i, mask) for key, mask in sorted(rows.items())])
        stats['match_key_rows'] += len(rows)
        if not rows:
            stats['entries_without_any_key'] += 1

    db.executemany('INSERT INTO flag_sets VALUES (?,?)',
                   [(n, flags) for flags, n in flag_sets.items()])
    db.executemany('INSERT INTO sources VALUES (?,?,?,?)',
                   [(n, *source) for source, n in sources.items()])
    db.executemany('INSERT INTO key_kinds VALUES (?,?)',
                   [(n, name) for name, n in kinds.items()])

    built_at = datetime.datetime.now(datetime.timezone.utc).isoformat()
    db.executemany('INSERT INTO meta VALUES (?,?)', [
        ('schema_version', str(SCHEMA_VERSION)),
        ('built_at', built_at),
        *sorted(meta.items()),
    ])
    db.commit()

    counts = {t: db.execute(f'SELECT COUNT(*) FROM {t}').fetchone()[0] for t in (
        'entries', 'flag_sets', 'latin_forms', 'arabic_vocalized', 'senses',
        'sources', 'provenance', 'key_kinds', 'match_keys', 'en_index',
        'corpus_forms')}
    per_kind = dict(db.execute(
        'SELECT k.name, COUNT(DISTINCT m.key) FROM match_keys m '
        'JOIN key_kinds k ON m.kinds & (1 << k.id) GROUP BY k.name').fetchall())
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
