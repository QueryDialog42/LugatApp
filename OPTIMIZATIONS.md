[SUMMARY]

**Optimization health: good. The search core is fast; the remaining waste is in stored data, shipped files and one slow path.** This is the second pass. It leaves out what the 2026-12-07 audit already fixed or rejected (that version is in git, `d3fc3e2`). Measured on 2026-12-13, desktop x86_64, AOT. Nothing was measured on a phone or in a browser.

**Top 3 improvements**
1. F1: store each match key once. Bundled DB 21.8 → 14.1 MB, gzip 8.3 → 5.7 MB, on every platform.
2. F2: limit the GNOME input. One 10,000-letter word holds the helper for 3.3 s.
3. F3: skip completions that cannot match. "Not found" p99 15.4 → 4.6 ms.

**Biggest risk if ignored:** F2. The helper answers one request at a time, so a single long paste stops the popup's search and Çeviri for seconds.

[FINDINGS]

### F1. `match_keys` stores the same key once per kind
- **Category:** Database · **Severity:** High · **Platforms:** all
- **Impact:** download size, install size, web memory
- **Evidence:** 724,595 rows hold 411,482 distinct (key, entry) pairs. The table is 13.3 of the DB's 21.8 MB. `05_bundle_db.py --slim` from the first pass was never run.
- **Why inefficient:** accent, voicing and ASCII keys of a word are usually the same text, and the primary key repeats that text for each kind.
- **Fix:** schema 3, `match_keys(key, entry_id, kinds)` with one bit per kind; bundle with `--slim`.
- **Tradeoffs:** code and DB must change together. Very short skeleton keys scan more rows (`t`: 945 instead of one kind's share).
- **Expected impact:** DB 21,848,064 → 14,102,528 bytes; gzip 8,312,135 → 5,665,555. `--slim` alone gives 19.8 MB. Search speed is unchanged (p50 0.17 ms, p99 2.3–2.4 ms).
- **Removal Safety:** safe. A rebuild gave the same keys, entries, senses, sources and `en_index`, and 6,346 queries plus 88 sentences gave byte-identical results.
- **Reuse Scope:** app, web, both extensions, helper, HF prototype (shared `lugat_db.py`, separate DB).

### F2. GNOME inputs have no length limit
- **Category:** Reliability · **Severity:** High · **Platforms:** GNOME
- **Impact:** the popup stops answering
- **Evidence:** a 10,000-letter word takes 3,322 ms, a 50,000-character Çeviri 1,996 ms. The phone app allows 100 and 500 characters.
- **Why inefficient:** stripping grows faster than the word length, and the helper is serial.
- **Fix:** the same limits in `ui.js`, checked again in the helper.
- **Tradeoffs:** longer pastes are cut, as on the phone. An older `ui.js` with a newer helper shows an error text instead.
- **Expected impact:** over-long text is refused in about 1 ms. The worst 100-letter word tried takes 12.6 ms (38.7 before F3).
- **Removal Safety:** safe; the longest headword has 57 characters.
- **Reuse Scope:** `HelperProtocol`.

### F3. `completion()` fully analyses words that cannot match
- **Category:** Algorithms · **Severity:** Medium · **Platforms:** all
- **Impact:** UI thread time on each keystroke without results
- **Evidence:** over 2,267 queries without results, `completion()` has p99 15.4 ms and max 24 ms; searching the same words has p99 2.8 ms.
- **Why inefficient:** every possible suffix ending gets a full analysis, and almost all are then thrown away because their last suffix is too short.
- **Fix:** first search only for roots whose last suffix is long enough; run the full analysis only if one exists.
- **Tradeoffs:** words that do complete pay for one extra short search.
- **Expected impact:** p95 6.4 → 1.9 ms, p99 15.4 → 4.6 ms, max 24 → 13 ms, total time −53%. Phones and browsers are slower, so they *likely* gain more; measure with a profile build.
- **Removal Safety:** safe. Any result the full analysis could return is also found by the filter; output was byte-identical.
- **Reuse Scope:** Latin and Arabic strippers.

### F4. Commissioner ships three axes nobody uses
- **Category:** Frontend · **Severity:** Medium · **Platforms:** web, Chrome extension, Android, site
- **Impact:** bytes before the web's first frame
- **Evidence:** axes `wght`, `slnt`, `FLAR`, `VOLM`; the app and the site set only the weight.
- **Why inefficient:** the variation data of the unused axes is more than half of the file.
- **Fix:** fix the three axes at their defaults in `tools/build_fonts.py`.
- **Tradeoffs:** a slanted or flared style would need the original font again.
- **Expected impact:** 728,952 → 333,036 bytes; gzip 360 → 139 KB.
- **Removal Safety:** safe. 3,980 outlines at weights 400–700 differ by at most 0.31 of 2,000 units (rounding); advances and characters are equal.
- **Reuse Scope:** app, site.

### F5. `canvaskit/webparagraph/` is shipped but never loaded
- **Category:** Dead code · **Severity:** Medium · **Platforms:** site, Chrome extension
- **Impact:** package and deploy size, not load time
- **Evidence:** `flutter.js` picks it only with `preferWebParagraph`, which `web/flutter_bootstrap.js` does not set.
- **Why inefficient:** 3.83 MB of renderer files with no caller.
- **Fix:** leave it out unless the loader call asks for it.
- **Tradeoffs:** none now; the check keeps the files if the option is set later.
- **Expected impact:** −3.83 MB in each output.
- **Removal Safety:** safe; search and Çeviri work without it in Chromium.
- **Reuse Scope:** `build_common.py`, both web builds.

### F6. Android backs up the copied dictionary
- **Category:** IO/Network, Cost · **Severity:** Medium · **Platforms:** Android
- **Impact:** the user's data, backup space and settings
- **Evidence:** the merged release manifest has no backup rules, so auto-backup is on. The DB is in `filesDir`. Android's limit is 25 MB per app.
- **Why inefficient:** the DB comes from the APK again on first start. Above the limit the backup stops, and the settings with it.
- **Fix:** exclude `lugat.db*` in both rule formats.
- **Tradeoffs:** none; `openBundledDb` copies a missing DB.
- **Expected impact:** 21.8 MB less per backup. *Likely*; confirm with `adb shell bmgr`.
- **Removal Safety:** safe.
- **Reuse Scope:** Android only. iOS would need its own exclusion if it ships.

### F7. The GNOME prompt timer runs while the popup is closed
- **Category:** Cost · **Severity:** Low · **Platforms:** GNOME
- **Impact:** 12 wakeups a minute in `gnome-shell` for the whole session
- **Evidence:** the constructor calls `_showPage('search')`, which starts a 5 s timer; nothing stops it when the popup closes.
- **Why inefficient:** it animates text nobody can see.
- **Fix:** start it when the popup is mapped, stop it when unmapped.
- **Tradeoffs:** the current prompt stays until 5 s after reopening.
- **Expected impact:** no timer while closed.
- **Removal Safety:** safe; tested in an isolated GNOME Shell.
- **Reuse Scope:** `ui.js`.

### F8. A double click opens two extension windows
- **Category:** Concurrency · **Severity:** Low · **Platforms:** Chrome extension
- **Impact:** the app and its DB load twice
- **Evidence:** with a mocked `chrome` API, two quick clicks made 2 windows.
- **Why inefficient:** the second click checks before the first has saved its window id.
- **Fix:** clicks during a running call share it.
- **Tradeoffs:** none.
- **Expected impact:** 1 window in the same test; a later click still focuses it.
- **Removal Safety:** safe.
- **Reuse Scope:** `background.js`.

[QUICK WINS]

1. F5, F8, F6: small edits with no data change.
2. F2: two limits.
3. F4: one font build.
4. F1: the largest gain; needs a DB rebuild (about 3 s).

[DEEPER]

- **Off the UI thread:** moving Çeviri to an isolate would remove up to about 50 ms of UI work for a cold 500-character sentence. Measure on a phone first.
- **Versioned web file names:** hashed names would allow long cache times. Today's fixed names would risk mixing an old engine with new app code.
- **Duplicate GNOME font:** `DejaVuSans-Bold.ttf` (706 KB) ships only in the helper archive. Check whether bold Ottoman text is still drawn before removing it.

[VALIDATION]

| Metric | Before | After |
|---|---|---|
| Bundled DB | 21.8 MB | 14.1 MB |
| DB, gzip | 8.3 MB | 5.7 MB |
| Search p50 / p99 | 0.17 / 2.3 ms | 0.17 / 2.4 ms |
| `completion()` p95 / p99 / max | 6.4 / 15.4 / 24 ms | 1.9 / 4.6 / 13 ms |
| 10,000-letter GNOME search | 3,322 ms | refused, 0.3 ms |
| Commissioner, gzip | 360 KB | 139 KB |

**Correctness, run on a scratch copy with the patch below:** `lugat_core` 334 tests and `lugat_helper` 10 tests pass, analyzer clean; 6,346 queries and 88 sentences byte-identical; the other rebuilt fonts are byte-identical.

**After applying (2026-12-13):**

| Build | Before | After |
|---|---|---|
| Android APK | 46.3 MB | 43.4 MB |
| Site app | 33.8 MB | 26.9 MB |
| Chrome extension | 33.9 MB | 27.0 MB |
| GNOME helper archive | 13.9 MB | 11.2 MB |
| Site's Commissioner WOFF | 126 KB | 50 KB |

- **App:** 123 tests pass, analyzer clean.
- **Web:** search and Çeviri screenshots in headless Chromium are pixel-identical to the old build.
- **Android:** the backup rules are in the APK.
- **GNOME:** limits and timer (F2, F7) confirmed in an isolated headless GNOME Shell 51.2, old and new side by side.

**Not tested:** a phone, a real Android backup, the toolbar click in a real Chrome.

**Profiling strategy:** `fvm flutter run --profile` on a phone, typing a word that is not in the dictionary (F3); the browser's network panel on a cold `/app/` load (F1, F4, F5).

**Measured and rejected**
- Building GNOME source rows on first expand: saves only 9% of the actors.
- Remembering `exists()` answers in `completion()`: about 15%; the filter in F3 gains far more.

[CODE]

Applied in `b05e455`, `edf75b2` and `dc3bd10`. One patch for F1–F8, against `a2ede1a`. To repeat it, save it as `second_pass.patch`, then:

```sh
git apply second_pass.patch
cp lugatapp/assets/fonts/commissioner/Commissioner-VariableFont.ttf data/raw/fonts/
tools/.venv/bin/python tools/build_fonts.py
tools/.venv/bin/python tools/pipeline/04_build_db.py
tools/.venv/bin/python tools/pipeline/05_bundle_db.py --slim
```

The code and the DB must change together: the patched code cannot read a schema 2 DB.

```diff
diff --git a/tools/pipeline/lugat_db.py b/tools/pipeline/lugat_db.py
--- a/tools/pipeline/lugat_db.py
+++ b/tools/pipeline/lugat_db.py
@@ -2,7 +2,7 @@
 import json, collections, datetime, re, sqlite3, time
 from pathlib import Path
 
-SCHEMA_VERSION = 2
+SCHEMA_VERSION = 3
 
 ARABIC_CHAR = re.compile('[\u0600-\u06ff\u0750-\u077f\ufb50-\ufdff\ufe70-\ufeff]')
 ARABIC_LETTER = re.compile(
@@ -90,10 +90,10 @@
 ) WITHOUT ROWID;
 CREATE TABLE key_kinds (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE);
 CREATE TABLE match_keys (
-  kind INTEGER NOT NULL REFERENCES key_kinds(id),
   key TEXT NOT NULL,
   entry_id INTEGER NOT NULL REFERENCES entries(id),
-  PRIMARY KEY (kind, key, entry_id)
+  kinds INTEGER NOT NULL,
+  PRIMARY KEY (key, entry_id)
 ) WITHOUT ROWID;
 CREATE TABLE en_index (
   entry_id INTEGER NOT NULL REFERENCES entries(id),
@@ -114,8 +114,10 @@
 LOOKUP = """
 SELECT e.id, e.headword, e.latin_display, e.pos
 FROM match_keys m JOIN entries e ON e.id = m.entry_id
-WHERE m.kind = (SELECT id FROM key_kinds WHERE name = ?) AND m.key = ?
+WHERE m.kinds & (SELECT 1 << id FROM key_kinds WHERE name = ?) AND m.key = ?
 """
+"""`match_keys.kinds` is a bitmask: bit `key_kinds.id` is set for every kind
+under which the entry has the key."""
 
 
 def dumps(x):
@@ -175,9 +177,11 @@
                 'INSERT INTO corpus_forms VALUES (?,?,?,?,?)',
                 (i, o, f['form'], f['count'], 'churro'))
             stats['corpus_form_rows'] += 1
-        rows = {(kinds[kind], key, i)
-                for t in k['texts'] for kind, key in t['keys'].items() if key}
-        db.executemany('INSERT INTO match_keys VALUES (?,?,?)', sorted(rows))
+        rows = collections.Counter()
+        for kind, key in {(kind, key) for t in k['texts'] for kind, key in t['keys'].items() if key}:
+            rows[key] |= 1 << kinds[kind]
+        db.executemany('INSERT INTO match_keys VALUES (?,?,?)',
+                       [(key, i, mask) for key, mask in sorted(rows.items())])
         stats['match_key_rows'] += len(rows)
         if not rows:
             stats['entries_without_any_key'] += 1
@@ -203,7 +207,7 @@
         'corpus_forms')}
     per_kind = dict(db.execute(
         'SELECT k.name, COUNT(DISTINCT m.key) FROM match_keys m '
-        'JOIN key_kinds k ON k.id = m.kind GROUP BY k.name').fetchall())
+        'JOIN key_kinds k ON m.kinds & (1 << k.id) GROUP BY k.name').fetchall())
     integrity = db.execute('PRAGMA integrity_check').fetchone()[0]
     fk = db.execute('PRAGMA foreign_key_check').fetchall()
     db.execute('VACUUM')
diff --git a/packages/lugat_core/lib/sqlite_index.dart b/packages/lugat_core/lib/sqlite_index.dart
--- a/packages/lugat_core/lib/sqlite_index.dart
+++ b/packages/lugat_core/lib/sqlite_index.dart
@@ -16,7 +16,8 @@
   /// Maximum number of entries whose facts are kept between queries.
   final int cacheSize;
 
-  final Map<String, int> _kinds;
+  /// The bit of each key kind in `match_keys.kinds`.
+  final Map<String, int> _kindBits;
   final CommonPreparedStatement _lookup;
   final CommonPreparedStatement _entry;
   final CommonPreparedStatement _exists;
@@ -33,28 +34,28 @@
   /// Prepares statements on [db]; keeps the facts of at most [cacheSize]
   /// entries.
   SqliteDictionaryIndex(this.db, {this.cacheSize = 4096})
-      : _kinds = {
+      : _kindBits = {
           for (final r in db.select('SELECT id, name FROM key_kinds'))
-            r['name'] as String: r['id'] as int,
+            r['name'] as String: 1 << (r['id'] as int),
         },
         _lookup = db.prepare('SELECT $_facts FROM match_keys m '
             'JOIN entries e ON e.id = m.entry_id '
-            'WHERE m.kind = ? AND m.key = ?'),
+            'WHERE m.key = ? AND m.kinds & ? ORDER BY m.entry_id'),
         _entry = db.prepare('SELECT $_facts FROM entries e WHERE e.id = ?'),
         _exists = db.prepare(
-            'SELECT 1 FROM match_keys WHERE kind = ? AND key = ? LIMIT 1');
+            'SELECT 1 FROM match_keys WHERE key = ? AND kinds & ? LIMIT 1');
 
   /// Returns every distinct key of [kind], e.g. a stripper's root set.
   Set<String> keys(KeyKind kind) => {
         for (final r in db.select(
-            'SELECT DISTINCT key FROM match_keys WHERE kind = ?',
-            [_kinds[kind.id]]))
+            'SELECT DISTINCT key FROM match_keys WHERE kinds & ?',
+            [_kindBits[kind.id]]))
           r['key'] as String,
       };
 
   /// Whether [key] of [kind] is in the DB.
   bool contains(KeyKind kind, String key) =>
-      _exists.select([_kinds[kind.id], key]).isNotEmpty;
+      _exists.select([key, _kindBits[kind.id]]).isNotEmpty;
 
   /// Creates a [DictionarySearch] whose strippers validate roots against
   /// this DB's [KeyKind.latinVoicing], [KeyKind.arabicRoot] and
@@ -74,7 +75,8 @@
   /// facts from the same query.
   @override
   Iterable<int> lookup(KeyKind kind, String key) => [
-        for (final r in _lookup.select([_kinds[kind.id], key])) _remember(r).id,
+        for (final r in _lookup.select([key, _kindBits[kind.id]]))
+          _remember(r).id,
       ];
 
   @override
diff --git a/packages/lugat_core/lib/src/search_keys.dart b/packages/lugat_core/lib/src/search_keys.dart
--- a/packages/lugat_core/lib/src/search_keys.dart
+++ b/packages/lugat_core/lib/src/search_keys.dart
@@ -45,7 +45,8 @@
 
   const KeyKind(this.id, {required this.skeleton});
 
-  /// The id stored in the DB's `match_keys.kind` column.
+  /// The name in the DB's `key_kinds` table, whose id is this kind's bit in
+  /// `match_keys.kinds`.
   final String id;
 
   /// Whether this kind is a consonant skeleton.
diff --git a/packages/lugat_core/test/acceptance_test.dart b/packages/lugat_core/test/acceptance_test.dart
--- a/packages/lugat_core/test/acceptance_test.dart
+++ b/packages/lugat_core/test/acceptance_test.dart
@@ -46,7 +46,7 @@
       final rows = db.select(
         'SELECT e.id, e.headword, e.latin_display FROM match_keys m '
         'JOIN entries e ON e.id = m.entry_id '
-        'JOIN key_kinds k ON k.id = m.kind '
+        'JOIN key_kinds k ON m.kinds & (1 << k.id) '
         'WHERE k.name = ? AND m.key = ? ORDER BY e.id',
         [l.kind.id, l.key],
       );
diff --git a/packages/lugat_core/lib/src/latin_suffix_stripper.dart b/packages/lugat_core/lib/src/latin_suffix_stripper.dart
--- a/packages/lugat_core/lib/src/latin_suffix_stripper.dart
+++ b/packages/lugat_core/lib/src/latin_suffix_stripper.dart
@@ -94,6 +94,7 @@
         final completed = head + surface;
         if (!tried.add(completed)) continue;
         final added = surface.length - t;
+        if (!_mayStrip(completed, added + 1)) continue;
         for (final c in analyze(completed)) {
           if (c.suffixes.isNotEmpty && c.suffixes.last.length > added) {
             return c;
@@ -104,12 +105,24 @@
     return null;
   }
 
+  /// Whether [analyze] can give [word] a root with an outermost suffix of at
+  /// least [minOuter] letters. False is certain; true still needs [analyze].
+  /// [completion] asks this first, because almost every completed word of a
+  /// query without results has no such root.
+  bool _mayStrip(String word, int minOuter) {
+    final key = latinAccentKey(word);
+    final ctx = _Context(rootKey(key), _findBoundary(word, key));
+    if (latinPronounForm(key) != null) return true;
+    _search(ctx, _State.initial(key), minOuter: minOuter);
+    return ctx.best.isNotEmpty;
+  }
+
   late final List<String> _completions = {
     for (final list in _surfaces.values) ...list,
   }.where((s) => s.isNotEmpty).toList()
     ..sort((a, b) => a.length.compareTo(b.length));
 
-  void _search(_Context ctx, _State st) {
+  void _search(_Context ctx, _State st, {int minOuter = 0}) {
     if (st.steps.length >= maxSuffixes) return;
     final hyphenAt = ctx.boundary?.hyphen == true ? ctx.boundary!.at : null;
     for (final suffix in latinSuffixes) {
@@ -117,6 +130,7 @@
       for (final step in _match(st.form, suffix)) {
         final atHyphen = hyphenAt != null && step.stem.length == hyphenAt;
         if (atHyphen != suffix.hyphenOnly) continue;
+        if (step.surface.length < minOuter) continue;
         final next = st.after(step);
         if (_canEmit(suffix)) _emit(ctx, next);
         _search(ctx, next);
diff --git a/packages/lugat_core/lib/src/arabic_suffix_stripper.dart b/packages/lugat_core/lib/src/arabic_suffix_stripper.dart
--- a/packages/lugat_core/lib/src/arabic_suffix_stripper.dart
+++ b/packages/lugat_core/lib/src/arabic_suffix_stripper.dart
@@ -76,6 +76,7 @@
         final completed = head + surface;
         if (!tried.add(completed)) continue;
         final added = surface.length - t;
+        if (!_mayStrip(completed, added + 1)) continue;
         for (final c in analyze(completed)) {
           if (c.suffixes.isNotEmpty && c.suffixes.last.length > added) {
             return c;
@@ -86,17 +87,31 @@
     return null;
   }
 
+  /// Whether [analyze] can give [word] a root with an outermost suffix of at
+  /// least [minOuter] letters. False is certain; true still needs [analyze].
+  /// [completion] asks this first, because almost every completed word of a
+  /// query without results has no such root.
+  bool _mayStrip(String word, int minOuter) {
+    final key = arabicRootKey(word);
+    final best = <String, _Entry>{};
+    _search(key, best, _State.initial(key), minOuter: minOuter);
+    return best.isNotEmpty;
+  }
+
   late final List<String> _completions = {
     for (final list in _surfaces.values) ...list,
   }.where((s) => s.isNotEmpty).toList()
     ..sort((a, b) => a.length.compareTo(b.length));
 
-  void _search(String input, Map<String, _Entry> best, _State st) {
+  void _search(String input, Map<String, _Entry> best, _State st,
+      {int minOuter = 0}) {
     if (st.steps.length >= maxSuffixes) return;
     for (final suffix in arabicSuffixes) {
       if (!st.allows(suffix)) continue;
       for (final surface in _surfaces[suffix]!) {
-        if (st.form.length <= surface.length || !st.form.endsWith(surface)) {
+        if (surface.length < minOuter ||
+            st.form.length <= surface.length ||
+            !st.form.endsWith(surface)) {
           continue;
         }
         final stem = st.form.substring(0, st.form.length - surface.length);
diff --git a/packages/lugat_helper/lib/lugat_helper.dart b/packages/lugat_helper/lib/lugat_helper.dart
--- a/packages/lugat_helper/lib/lugat_helper.dart
+++ b/packages/lugat_helper/lib/lugat_helper.dart
@@ -20,7 +20,15 @@
   /// The line written once the dictionary is open.
   static const Map<String, Object?> ready = {'ready': true};
 
-  /// Answers one decoded [request].
+  /// Most characters of a search query, as in the phone app.
+  static const int maxQueryLength = 100;
+
+  /// Most characters of a Çeviri sentence, as in the phone app.
+  static const int maxSentenceLength = 500;
+
+  /// Answers one decoded [request]. Longer texts than [maxQueryLength] and
+  /// [maxSentenceLength] get an error: requests are answered one at a time,
+  /// and a very long word would hold up every later one for seconds.
   ///
   /// `{"op": "search", "q": …}` gives [search]; `{"op": "translate",
   /// "text": …}` gives [translate].
@@ -30,8 +38,8 @@
     final id = request['id'];
     try {
       final result = switch (request['op']) {
-        'search' => search(_string(request, 'q')),
-        'translate' => translate(_string(request, 'text')),
+        'search' => search(_string(request, 'q', maxQueryLength)),
+        'translate' => translate(_string(request, 'text', maxSentenceLength)),
         final op => throw FormatException('unknown op: $op'),
       };
       return {'id': id, ...result};
@@ -114,9 +122,12 @@
         'term': e.latin ?? e.arabic,
       };
 
-  static String _string(Map<Object?, Object?> request, String key) {
+  static String _string(Map<Object?, Object?> request, String key, int max) {
     final value = request[key];
-    if (value is String) return value;
-    throw FormatException('"$key" must be a string');
+    if (value is! String) throw FormatException('"$key" must be a string');
+    if (value.trim().runes.length > max) {
+      throw FormatException('Metin çok uzun (en fazla $max karakter)');
+    }
+    return value;
   }
 }
diff --git a/packages/lugat_helper/test/protocol_test.dart b/packages/lugat_helper/test/protocol_test.dart
--- a/packages/lugat_helper/test/protocol_test.dart
+++ b/packages/lugat_helper/test/protocol_test.dart
@@ -33,6 +33,22 @@
             for (final e in r as List) e as Map<String, Object?>,
         ];
 
+    test('a text over the limit gets an error, at the limit an answer', () {
+      for (final (op, key, max) in [
+        ('search', 'q', HelperProtocol.maxQueryLength),
+        ('translate', 'text', HelperProtocol.maxSentenceLength),
+      ]) {
+        final long = protocol.handle({'id': 7, 'op': op, key: 'a' * (max + 1)});
+        expect(long, {
+          'id': 7,
+          'error': 'Metin çok uzun (en fazla $max karakter)',
+        });
+        final full =
+            protocol.handle({'id': 8, 'op': op, key: ' ${'a' * max} '});
+        expect(full.containsKey('error'), isFalse, reason: op);
+      }
+    });
+
     test('kalem heads with its Ottoman spelling', () {
       final answer = protocol.handle({'id': 1, 'op': 'search', 'q': 'kalem'});
       expect(answer['id'], 1);
diff --git a/gnome_extension/lugat@querydialog42.github.io/ui.js b/gnome_extension/lugat@querydialog42.github.io/ui.js
--- a/gnome_extension/lugat@querydialog42.github.io/ui.js
+++ b/gnome_extension/lugat@querydialog42.github.io/ui.js
@@ -39,6 +39,8 @@
 const PROMPT_FADE_MS = 500;
 const LIVE_MIN_LENGTH = 2;
 const TRANSLATE_DELAY_MS = 300;
+/** Most characters per page; the helper refuses longer texts. */
+const MAX_LENGTH = {search: 100, translate: 500};
 const TOAST_MS = 2000;
 const LONG_PRESS_MS = 500;
 const SITE_URL = 'https://lugathome.pages.dev';
@@ -173,13 +175,20 @@
         this._applyFontClass();
         this._showPage('search');
         const removeInstallListener = installer.onChanged(state => this._onInstallChanged(state));
-        this.actor.connect('notify::mapped', () => {
-            if (this.actor.mapped && this._pendingToast) {
+        const mappedId = this.actor.connect('notify::mapped', () => {
+            if (!this.actor.mapped) {
+                this._stopPromptTimer();
+                return;
+            }
+            if (this._prompt.visible)
+                this._startPromptTimer();
+            if (this._pendingToast) {
                 this._toastMessage(this._pendingToast);
                 this._pendingToast = null;
             }
         });
         this.actor.connect('destroy', () => {
+            this.actor.disconnect(mappedId);
             this._clearTimers();
             removeInstallListener();
         });
@@ -376,6 +385,7 @@
         this._submitButton.accessible_name = page === 'search' ? 'Ara' : 'Çevir';
         this._submitButton.child.icon_name = page === 'search' ? 'system-search-symbolic' : 'go-next-symbolic';
         this._restoring = true;
+        this._entry.clutter_text.set_max_length(MAX_LENGTH[page]);
         this._entry.set_text(this._texts[page]);
         this._restoring = false;
         if (page === 'search')
@@ -459,13 +469,18 @@
         this._prompt.visible = true;
         if (this._prompts === prompts && this._promptTimer)
             return;
+        this._stopPromptTimer();
         this._prompts = prompts;
         this._promptIndex = 0;
-        this._prompt.remove_all_transitions();
-        this._prompt.opacity = 255;
         this._prompt.text = prompts[0];
+        if (this.actor.mapped)
+            this._startPromptTimer();
+    }
+
+    /** Changes the prompt in turn; runs only while the popup is open. */
+    _startPromptTimer() {
         if (this._promptTimer)
-            GLib.source_remove(this._promptTimer);
+            return;
         this._promptTimer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, PROMPT_INTERVAL_MS, () => {
             this._prompt.ease({
                 opacity: 0,
@@ -485,11 +500,16 @@
         });
     }
 
-    _hidePrompts() {
+    _stopPromptTimer() {
         if (this._promptTimer)
             GLib.source_remove(this._promptTimer);
         this._promptTimer = 0;
         this._prompt.remove_all_transitions();
+        this._prompt.opacity = 255;
+    }
+
+    _hidePrompts() {
+        this._stopPromptTimer();
         this._prompt.visible = false;
         this._scroll.visible = true;
     }
diff --git a/tools/build_fonts.py b/tools/build_fonts.py
--- a/tools/build_fonts.py
+++ b/tools/build_fonts.py
@@ -1,5 +1,5 @@
-"""Builds the bundled fonts the app patches: Lugat Sulus, Aref Ruqaa and Noto
-Nastaliq Urdu.
+"""Builds the bundled fonts the app patches: Lugat Sulus, Aref Ruqaa, Noto
+Nastaliq Urdu and Commissioner.
 
 Neither Lugat Sulus nor Aref Ruqaa has U+06AD ARABIC LETTER NG (kâf-ı nûnî,
 ڭ). By the user's choice, Aref Ruqaa maps it to its own kaf glyph, the one
@@ -32,6 +32,12 @@
 `NotoNastaliqUrdu-VariableFont_wght.ttf` and `FONTLOG.txt` to
 `lugatapp/assets/fonts/noto_nastaliq_urdu/`; its `OFL.txt` is kept.
 
+Commissioner 1.012 (SIL OFL 1.1, no Reserved Font Name) is only made smaller:
+its slant, flare and volume axes are fixed at their defaults, because the app
+and the site vary only the weight. Version `1.012-lugat1`. Writes
+`Commissioner-VariableFont.ttf` and `FONTLOG.txt` to
+`lugatapp/assets/fonts/commissioner/`; its `OFL.txt` is kept.
+
 Inputs, in `data/raw/fonts/` (gitignored):
 - `layla-thuluth.zip`, from
   https://fontlibrary.org/assets/downloads/layla-thuluth/51787362b708714d8a4b97fc9eff3c1d/layla-thuluth.zip
@@ -40,6 +46,8 @@
 - `NotoNastaliqUrdu-VariableFont_wght.ttf`, the unmodified font first
   committed to `lugatapp/assets/fonts/noto_nastaliq_urdu/` (google/fonts,
   `ofl/notonastaliqurdu/`)
+- `Commissioner-VariableFont.ttf`, the unmodified font first committed to
+  `lugatapp/assets/fonts/commissioner/` (google/fonts, `ofl/commissioner/`)
 
 The output is reproducible.
 
@@ -64,6 +72,7 @@
     GlyphComponent,
     GlyphCoordinates,
 )
+from fontTools.varLib import instancer
 
 ROOT = Path(__file__).resolve().parent.parent
 RAW = ROOT / "data/raw/fonts"
@@ -148,6 +157,27 @@
   ARABIC LETTER NG, so it is drawn as the kaf with three dots on top in
   every position; no outline was changed
 """
+COMMISSIONER_SOURCE = RAW / "Commissioner-VariableFont.ttf"
+COMMISSIONER_SHA256 = "866b403dd8ab4168858e1e8fca6485eea5c3ea7b99f7342039d083f28d561912"
+COMMISSIONER_OUT = ASSETS / "commissioner"
+COMMISSIONER_VERSION = "1.012-lugat1"
+COMMISSIONER_FIXED_AXES = {"slnt": 0, "FLAR": 0, "VOLM": 0}
+COMMISSIONER_FONTLOG = """\
+FONTLOG for the Commissioner font bundled with the LÜGÂT app
+
+This is a Modified Version of Commissioner Version 1.012 by The Commissioner
+Project Authors (https://github.com/kosbarts/Commissioner), taken from
+https://github.com/google/fonts/tree/main/ofl/commissioner
+It is licensed under the SIL Open Font License, Version 1.1 (OFL.txt).
+
+ChangeLog
+
+13 December 2026 (LÜGÂT app) Commissioner Version 1.012-lugat1
+- Fixed the slant, flare and volume axes at their defaults to make the file
+  smaller; the weight axis and every character are kept, and the upright
+  shapes are unchanged
+"""
+
 SHARET = "SharetKafNS"
 KAF_I_NUNI_DOTS = {"ThreeDotsUpEnclNS", "ThreeDotsUpAboveNS"}
 
@@ -503,10 +533,45 @@
     _report(path, data)
 
 
+def _check_weight_only(before, after):
+    """Fails unless [after] has only the weight axis of [before], and the same
+    characters."""
+    axes = [a.axisTag for a in after["fvar"].axes]
+    if axes != ["wght"]:
+        sys.exit(f"unexpected axes {axes}")
+    if after.getBestCmap() != before.getBestCmap():
+        sys.exit("the characters of the font changed")
+
+
+def build_commissioner():
+    source = _read(COMMISSIONER_SOURCE, COMMISSIONER_SHA256)
+    font = instancer.instantiateVariableFont(
+        TTFont(io.BytesIO(source), recalcTimestamp=False), COMMISSIONER_FIXED_AXES
+    )
+    unique = font["name"].getDebugName(3)
+    if not unique.startswith("1.012;"):
+        sys.exit(f"unexpected unique ID {unique}")
+    _set_names(
+        font,
+        {
+            3: unique.replace("1.012;", f"{COMMISSIONER_VERSION};", 1),
+            5: f"Version {COMMISSIONER_VERSION}",
+        },
+    )
+    data = _save(font)
+    _check_weight_only(TTFont(io.BytesIO(source)), TTFont(io.BytesIO(data)))
+
+    path = COMMISSIONER_OUT / "Commissioner-VariableFont.ttf"
+    path.write_bytes(data)
+    (COMMISSIONER_OUT / "FONTLOG.txt").write_text(COMMISSIONER_FONTLOG, encoding="utf-8")
+    _report(path, data)
+
+
 def main():
     build_sulus()
     build_ruqaa()
     build_nastaliq()
+    build_commissioner()
 
 
 if __name__ == "__main__":
diff --git a/tools/build_common.py b/tools/build_common.py
--- a/tools/build_common.py
+++ b/tools/build_common.py
@@ -21,6 +21,9 @@
 SKWASM_FILES = ("skwasm*", "wimp*")
 """Renderer files that only a dart2wasm (skwasm) build loads."""
 
+WEB_PARAGRAPH_FILES = ("webparagraph",)
+"""The CanvasKit variant that only a `preferWebParagraph` config loads."""
+
 ROBOTO_FALLBACK = Path("assets/fonts/fallback/roboto/v32/KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2")
 """The default font the web engine fetches from `fontFallbackBaseUrl`
 (web/flutter_bootstrap.js) when no `fonts:` family is named Roboto. Files put
@@ -46,7 +49,8 @@
     """Patterns of files in the web [build] that the browser never loads.
 
     The skwasm/wimp renderer files are listed only when no build in
-    `_flutter.buildConfig` uses the skwasm renderer.
+    `_flutter.buildConfig` uses the skwasm renderer, and the webparagraph
+    CanvasKit only when the loader call after it does not ask for it.
     """
     text = (build / "flutter_bootstrap.js").read_text(encoding="utf-8")
     match = BUILD_CONFIG.search(text)
@@ -55,7 +59,10 @@
     builds = json.loads(match.group(1))["builds"]
     if any(b.get("renderer") == "skwasm" or b.get("compileTarget") == "dart2wasm" for b in builds):
         return DEBUG_FILES
-    return DEBUG_FILES + SKWASM_FILES
+    unused = DEBUG_FILES + SKWASM_FILES
+    if "preferWebParagraph" not in text[match.end():]:
+        unused += WEB_PARAGRAPH_FILES
+    return unused
 
 
 def copy_web_build(build, target, extra_skipped=()):
diff --git a/lugatapp/pubspec.yaml b/lugatapp/pubspec.yaml
--- a/lugatapp/pubspec.yaml
+++ b/lugatapp/pubspec.yaml
@@ -34,6 +34,7 @@
     - assets/fonts/noto_naskh_arabic/OFL.txt
     - assets/fonts/crimson_pro/OFL.txt
     - assets/fonts/commissioner/OFL.txt
+    - assets/fonts/commissioner/FONTLOG.txt
     - assets/fonts/amiri/OFL.txt
     - assets/fonts/aref_ruqaa/OFL.txt
     - assets/fonts/aref_ruqaa/FONTLOG.txt
diff --git a/lugatapp/android/app/src/main/AndroidManifest.xml b/lugatapp/android/app/src/main/AndroidManifest.xml
--- a/lugatapp/android/app/src/main/AndroidManifest.xml
+++ b/lugatapp/android/app/src/main/AndroidManifest.xml
@@ -3,7 +3,9 @@
     <application
         android:label="Lügât"
         android:name="${applicationName}"
-        android:icon="@mipmap/ic_launcher">
+        android:icon="@mipmap/ic_launcher"
+        android:fullBackupContent="@xml/backup_rules"
+        android:dataExtractionRules="@xml/data_extraction_rules">
         <activity
             android:name=".MainActivity"
             android:exported="true"
diff --git a/lugatapp/android/app/src/main/res/xml/backup_rules.xml b/lugatapp/android/app/src/main/res/xml/backup_rules.xml
new file mode 100644
--- /dev/null
+++ b/lugatapp/android/app/src/main/res/xml/backup_rules.xml
@@ -0,0 +1,8 @@
+<?xml version="1.0" encoding="utf-8"?>
+<!-- The dictionary is copied from the APK on first start, so it is not backed up.
+     settings.json is. Android 11 and older. -->
+<full-backup-content>
+    <exclude domain="file" path="lugat.db"/>
+    <exclude domain="file" path="lugat.db.tmp"/>
+    <exclude domain="file" path="lugat.db.version"/>
+</full-backup-content>
diff --git a/lugatapp/android/app/src/main/res/xml/data_extraction_rules.xml b/lugatapp/android/app/src/main/res/xml/data_extraction_rules.xml
new file mode 100644
--- /dev/null
+++ b/lugatapp/android/app/src/main/res/xml/data_extraction_rules.xml
@@ -0,0 +1,15 @@
+<?xml version="1.0" encoding="utf-8"?>
+<!-- The dictionary is copied from the APK on first start, so it is not backed up.
+     settings.json is. Android 12 and newer. -->
+<data-extraction-rules>
+    <cloud-backup>
+        <exclude domain="file" path="lugat.db"/>
+        <exclude domain="file" path="lugat.db.tmp"/>
+        <exclude domain="file" path="lugat.db.version"/>
+    </cloud-backup>
+    <device-transfer>
+        <exclude domain="file" path="lugat.db"/>
+        <exclude domain="file" path="lugat.db.tmp"/>
+        <exclude domain="file" path="lugat.db.version"/>
+    </device-transfer>
+</data-extraction-rules>
diff --git a/chrome_extension/background.js b/chrome_extension/background.js
--- a/chrome_extension/background.js
+++ b/chrome_extension/background.js
@@ -10,7 +10,9 @@
   await chrome.storage.session.set({ [WINDOW_KEY]: window.id });
 }
 
-async function showWindow() {
+let showing = null;
+
+async function focusOrOpen() {
   const stored = await chrome.storage.session.get(WINDOW_KEY);
   const id = stored[WINDOW_KEY];
   if (id !== undefined) {
@@ -24,6 +26,14 @@
   await openWindow();
 }
 
+/** Clicks during a running call share it, so a double click opens one window. */
+function showWindow() {
+  showing ??= focusOrOpen().finally(() => {
+    showing = null;
+  });
+  return showing;
+}
+
 chrome.action.onClicked.addListener(() => {
   showWindow();
 });
```
