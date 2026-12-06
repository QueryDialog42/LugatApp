[SUMMARY]

**Optimization health: good core, heavy delivery.** On desktop AOT a warm search takes 0.2–0.6 ms, even a cold first query only 1.0–2.9 ms, and the SQLite lookups are indexed (`PRIMARY KEY (kind, key, entry_id)`). The waste is in what ships: a fat APK, an uncompressed 20.8 MiB DB on the web, 12.6 MB of renderer files the browser never loads, and fonts downloaded before the first frame. Plus one real CPU hot spot: Çeviri.

Measured on this machine (desktop x86_64, AOT unless noted). The phone (SM-N950F) was not profiled. Every patch in [CODE] was applied in a scratch git worktree, and `lugat_core` (312 tests), the app (119) and `lugat_helper` (9) analyze clean with all tests passing.

**Top 3 improvements**
1. **Release APK without x86_64** (phone): 62.9 MiB → 43.8 MiB (−30%). This applies to every GitHub download and every update the in-app check points to.
2. **Web/extension DB shipped as gzip, fetched in parallel with `sqlite3.wasm`** (web, browser ext): 20.8 MiB → 7.9 MiB (−62%) per first visit. Pruning unused files halves the deploy, from 65 MB to 31.5 MiB.
3. **Per-query memo in the Çeviri transliterator** (phone, web, browser ext, GNOME): a live re-run of a 63-word sentence drops from 18.9 ms to 1.5 ms (−92%), with identical output.

**Biggest risk if ignored:** the web DB is one 20.8 MiB file against Cloudflare Pages' 25 MiB per-file limit (`MAX_FILE_BYTES` in `tools/build_site_app.py`). About 4 MiB more data (−19% headroom) and the site deploy breaks. The extension stores have the same per-file limit.

[FINDINGS]

### F1. Fat release APK ships x86_64 libraries
- **Platform:** phone
- **Category:** Cost / Network
- **Severity:** High
- **Impact:** every APK download and update
- **Evidence:**
  - `unzip -v app-release.apk`: 65,998,917 B (62.9 MiB).
  - `lib/x86_64/{libapp,libflutter,libsqlite3}.so` are 20,027,504 B, *stored* (0% compression).
  - The in-app update check sends users to `releases/latest/download/lugat.apk` (`lugatapp/lib/data/update_check.dart`).
- **Why inefficient:** x86_64 is only for emulators and a few Chromebooks, yet every ARM phone downloads and installs it.
- **Fix:** `tools/build_release_apk.py` builds with `--target-platform=android-arm,android-arm64`. `--arm64-only` is optional.
- **Tradeoffs:**
  - x86_64 Android devices can no longer install the GitHub APK; they would need the Play AAB.
  - `--arm64-only` would also drop 32-bit-only phones.
- **Expected impact:**
  - Measured: 62.9 → 43.8 MiB (−30%), built from the patched worktree.
  - `--arm64-only` is estimated at ~28 MiB (43.8 MiB minus the 16.5 MB armeabi-v7a libs; not built).
- **Removal Safety:** Safe (build flag only).
- **Reuse Scope:** the GitHub release; Play should get `flutter build appbundle`, which splits by ABI on its own.

### F2. Web DB downloaded uncompressed, after the wasm instead of alongside it
- **Platform:** web, browser ext
- **Category:** IO / Network / Cost
- **Severity:** High
- **Impact:** first load of `/app/` and the extension's install size. This file is what the splash waits for.
- **Evidence:**
  - `assets/assets/db/lugat.db` is 21,848,064 B. gzip -9 brings it to 8.37 MB, xz to 4.76 MB.
  - `db_open_web.dart` awaits `WasmSqlite3.loadFromUrl` and only then `rootBundle.load` (sequential).
  - Cloudflare compresses by content type, and `.db` is served as an octet-stream, so it likely goes over the wire raw. Verify with `curl -sI -H 'Accept-Encoding: br, gzip' https://lugathome.pages.dev/app/assets/assets/db/lugat.db` and look for no `content-encoding`. Claude's shell cannot reach pages.dev.
- **Why inefficient:** about 62% of the bytes are redundant. The 744 KB wasm and the DB could download at the same time.
- **Fix:**
  - `build_common.copy_web_build` replaces the DB with `lugat.db.gz` (deterministic, `mtime=0`).
  - `db_open_web.dart` fetches it, inflates it with the browser's `DecompressionStream`, and starts the wasm load in parallel (record `.wait`).
  - With no `.gz` (debug `flutter run -d chrome`) it falls back to the plain asset, and gzip magic bytes are checked in case a server already decoded the file.
- **Tradeoffs:**
  - `DecompressionStream` needs Chrome 80+ / Firefox 113+ / Safari 16.4+.
  - Decompressing costs a short CPU burst on the main thread (native code, streaming).
  - xz would save another 3.6 MB but needs a JS/wasm decoder, which is a new dependency. Not proposed.
- **Expected impact:**
  - 20.8 → 7.9 MiB transferred (−62%), and 25 MiB-limit headroom grows from 4 to 17 MiB.
  - Checked in headless Chromium against the patched build: the `.gz` path (`kitâblarımdan` → kitâb) and the fallback path (`قلم` → kalem) both search correctly.
- **Removal Safety:** Safe. Only build output changes; the native/APK DB is untouched.
- **Reuse Scope:** site `/app/` and the browser extension (both go through `copy_web_build`).

### F3. Çeviri re-searches every word of the sentence on every live pause
- **Platform:** phone, web, browser ext, GNOME
- **Category:** Algorithms / Caching
- **Severity:** High
- **Impact:** UI-thread time on every 300 ms typing pause in Çeviri
- **Evidence:**
  - `SentenceTransliterator._spellWord` calls `search.search(word)` for every word, plus its izafet, için, tenvin and word-pair forms (`sentence_transliteration.dart:591`), with no memo.
  - Measured, 467 chars / 63 words: cold 26–27 ms. Re-run after appending one word: p50 18.9 ms (AOT), 23.4 ms (JIT).
  - The 683 of 747 searches in one re-run were repeats.
  - On the phone and in dart2js this is likely several frames (16 ms budget): measure with DevTools.
- **Why inefficient:** only the last word changes while typing, yet all 63 words are searched again, on the UI isolate.
- **Fix:**
  - New `CachedDictionarySearch` in `lugat_core`: a bounded LRU of 1024 queries holding unmodifiable result lists.
  - `SqliteDictionary` hands it to the transliterator only, so the search screen is unchanged.
  - The GNOME helper gets it for free.
- **Tradeoffs:** a few hundred KB of retained `SearchResult`s at most. The cache never goes stale, because the DB is read-only.
- **Expected impact:**
  - Re-run 18.9 → 1.5 ms (−92%) and cold 27 → 19 ms, with byte-identical output in both directions.
  - New test `cached_search_test.dart` checks identical results, reuse and eviction.
- **Removal Safety:** Safe.
- **Reuse Scope:** every `SqliteDictionary` user (app, web, extension, helper).

### F4. Unused files in the site and extension output
- **Platform:** web, browser ext
- **Category:** Cost / Dead Code
- **Severity:** Medium
- **Impact:** deploy size, file count, extension package size. Browsers never download these files.
- **Evidence:**
  - `build_site_app.py` skips only `*.map`, so 8.3 MB of `*.symbols` are uploaded.
  - `_flutter.buildConfig` lists only `{"compileTarget":"dart2js","renderer":"canvaskit"}`, so `skwasm*.{js,wasm}` and `wimp.{js,wasm}` (12.6 MB) are never loaded.
  - `lugat-site/app` is 65 MB / 61 files today. The extension is 57 MB / 59 files.
- **Why inefficient:** dead weight in every deploy and install.
- **Fix:** `build_common.unused_web_files` reads `buildConfig` and prunes the skwasm/wimp files only when no build uses skwasm or dart2wasm. It always drops `*.map` and `*.symbols`.
- **Tradeoffs:** a future `--wasm` build keeps them automatically. `webparagraph/` is kept because the loader can pick it.
- **Expected impact (with F2):**
  - site 65 MB → 31.5 MiB (49 files)
  - extension 57 MB → 31.6 MiB (54 files)
- **Removal Safety:** Safe; the guard is tied to `buildConfig`.
- **Reuse Scope:** `build_site_app.py`, `build_chrome_ext.py`.

### F5. Web downloads all 7 font families before the first frame
- **Platform:** web, browser ext
- **Category:** Frontend / Network
- **Severity:** Medium
- **Impact:** time to first frame
- **Evidence:**
  - Flutter 3.50.2 `initialization.dart` `_downloadAssetFonts()` → `loadAssetFonts(manifest)` fetches every `fonts:` family before startup completes.
  - Amiri, Aref Ruqaa, Noto Nastaliq Urdu and Lugat Sülüs (1,419,724 B) are only drawn in the scripts dialog, or in the header when the user picked one.
- **Why inefficient:** 53% of startup font bytes (2.70 → 1.28 MB) serve one dialog.
- **Fix:**
  - The 4 families move from `fonts:` to `assets:`.
  - `LazyFonts` loads them with `FontLoader`: the saved `ottomanFont` at startup (not awaited) and all of them when the dialog opens.
  - `RenderParagraph` relayouts by itself when a font arrives (`RelayoutWhenSystemFontsChangeMixin`).
- **Tradeoffs:** for a moment the samples show in Noto Naskh until their font arrives (first dialog open per session on the web). On native the bytes stay in the APK either way.
- **Expected impact:**
  - −1.35 MiB before the first frame on the web.
  - Checked in headless Chromium: the manifest has 3 families + MaterialIcons, and all four dialog samples render in their own scripts.
  - Tests updated: `test/support/fonts.dart` preloads through `LazyFonts`.
- **Removal Safety:** Likely safe; the phone needs a look at the dialog and at a saved non-default font.
- **Reuse Scope:** app (all platforms).

### F6. The bundled DB carries data no app reads
- **Platform:** phone, web, browser ext, GNOME
- **Category:** Database / Cost
- **Severity:** Medium
- **Impact:** APK, web download, on-device copy (the APK asset plus the copy in app support), GNOME zip
- **Evidence:**
  - `dbstat`: `corpus_forms` 143 KB, never queried.
  - `provenance.source_lines` holds 970 KB of text that is never selected; only `source`/`license` are shown.
  - `entries.headword` holds 400 KB, never selected (grep of `packages/*/lib`, `lugatapp/lib`).
  - `en_index` (856 KB) is also unread today, but it **stays** (user decision 2026-12-07): it is the hidden English search index of AGENTS.md.
- **Why inefficient:** 9% of the file is never read and has no planned use.
- **Fix:** `05_bundle_db.py --slim` drops it from the *bundled copy* only, then runs `VACUUM` and `integrity_check`. `data/build/lugat.db` keeps everything.
- **Tradeoffs:** `source_lines` is provenance; it stays in `data/build` and staging.
- **Expected impact:**
  - 21,848,064 → 19,828,736 B (−9.2%); gzip 8.37 → 8.03 MB.
  - Measured on a scratch copy, with `en_index` intact (15,289 rows).
  - With every table dropped, 14 searches and a mixed sentence gave identical output on the full and slim DBs; keeping `en_index` cannot change that.
- **Removal Safety:** Safe for the current code. It is opt-in (`--slim`), so the default bundle is unchanged.
- **Reuse Scope:** all platforms (one bundled DB).

### F7. GNOME helper respawns without backoff
- **Platform:** GNOME
- **Category:** Reliability
- **Severity:** Medium
- **Impact:** process churn on the Shell's host when the helper binary or DB is broken
- **Evidence:** `HelperClient.request` starts a process whenever none runs. A helper that exits at once was spawned 100 times in 2 s (one per keystroke-rate request, `gjs -m` harness).
- **Why inefficient:** one fork+exec per request in a crash loop.
- **Fix:** an exit before `ready` sets a retry time of 0.5 s × 2ⁿ, at most 30 s. Requests inside that window answer `Sözlük kapandı` at once, and `ready` resets the backoff.
- **Tradeoffs:** after a crash, a fix takes effect within ≤30 s instead of immediately.
- **Expected impact:** 100 → 3 spawns in the same 2 s test. The normal path is unchanged (1 spawn, 24 requests answered).
- **Removal Safety:** Safe.
- **Reuse Scope:** GNOME extension.

### F8. Web asks for a Roboto fallback that is not bundled
- **Platform:** web, browser ext
- **Category:** Reliability / Network
- **Severity:** Low
- **Impact:** one failed request and a console error on every start. Characters in none of the bundled fonts fall back to the same missing base URL.
- **Evidence:**
  - Chromium console on the extension: `Failed to load font Roboto at assets/fonts/fallback/roboto/v32/KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2`.
  - `flutter_bootstrap.js` points `fontFallbackBaseUrl` there, but no `fallback/` folder exists in `web/` or the build.
- **Why inefficient:** a wasted request, and a latent tofu risk for uncovered glyphs.
- **Fix:**
  - `build_common` warns when the file is missing.
  - The real fix is a user action: add Roboto (Apache-2.0) as `lugatapp/web/assets/fonts/fallback/roboto/v32/KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2` and credit it on the licenses page. It is not downloaded here, under the offline/no-fetch rules.
- **Tradeoffs:** about 15–20 KB more on the site, and one more attribution.
- **Expected impact:** the 404 disappears once the file is added.
- **Removal Safety:** Safe.
- **Reuse Scope:** web, browser ext.

### F9. Live search runs on every keystroke on the web
- **Platform:** web, browser ext
- **Category:** Frontend / Concurrency
- **Severity:** Low (likely)
- **Impact:** typing smoothness in dart2js, where search and layout share one JS thread with no isolates
- **Evidence:**
  - `main.dart` never passes `liveSearchDelay`, so it stays `Duration.zero` (`search_screen.dart:42,197`).
  - Native search is cheap (0.2–3 ms), but one keystroke frame (search + build + layout of up to 49 tiles) measured 30–38 ms p50 in a debug widget test.
  - dart2js plus wasm SQLite was not measured.
- **Why inefficient:** fast typing renders result lists that are replaced right away.
- **Fix:** a 120 ms debounce on the web only (`webLiveSearchDelay`). Native keeps instant search, and submit always searches at once.
- **Tradeoffs:** web results appear 120 ms after typing pauses.
- **Expected impact:** fewer wasted frames while typing on the web. Measure with the DevTools performance panel.
- **Removal Safety:** Safe.
- **Reuse Scope:** web, browser ext.

### F10. Duplicated display and build logic
- **Platform:** phone, GNOME, tooling
- **Category:** Maintainability / Duplication
- **Severity:** Low
- **Impact:** drift risk between the app and the GNOME popup, and three copies of the build plumbing
- **Evidence:**
  - `_EntryBlock` (`search_screen.dart`) and `HelperProtocol._entry` (`lugat_helper.dart`) both build the Latin line, the etymology/POS meta line, the numbered senses and the pivot-note test.
  - `_version()` appears in 3 build scripts, `_check()` in 2, and the DB-missing guard in 3.
- **Why inefficient:** the same rule lives in 2 or 3 places.
- **Fix:**
  - `EntryView.latinLine/metaLine/senseLines/hasPivotMeaning` in `lugat_core`.
  - `tools/build_common.py` (`app_version`, `require_db`, `check_sizes`, `copy_web_build`).
- **Tradeoffs:** none.
- **Expected impact:** −40 lines in the build scripts, and a single source for entry text. The existing app and helper tests pass unchanged.
- **Removal Safety:** Safe.
- **Reuse Scope:** app, GNOME helper, all build scripts.

### F11. Unused `--panel` mode in the Linux runner (done)
- **Platform:** desktop Linux runner
- **Category:** Dead Code
- **Severity:** Low
- **Impact:** maintenance only
- **Evidence:**
  - `my_application.cc` parsed `--panel` for the dropped Flutter-window GNOME approach.
  - Nothing in the repo passed it; the GNOME extension uses St + `lugat_helper`.
- **Why inefficient:** an unreachable branch and custom argv parsing.
- **Fix:** **applied 2026-12-07 on the user's request.** The runner is reverted to the Flutter template, byte-identical to its state before `5587f6b`.
- **Tradeoffs:** none; the Flutter-window approach stays dropped.
- **Expected impact:** −21/+3 lines. `fvm flutter build linux --release` succeeds.
- **Removal Safety:** Done.
- **Reuse Scope:** Linux runner.

[QUICK WINS]
1. F1: `tools/.venv/bin/python tools/build_release_apk.py` for the next GitHub release: −19.1 MiB per download, a build flag only.
2. F4 + F2: `build_common.py` + `db_open_web.dart` + the two web build scripts, then `build_site_app.py` and deploy. The site goes from 65 MB to 31.5 MiB, and the DB download drops by 62%.
3. F3: `CachedDictionarySearch`, 29 lines in `lugat_core`: Çeviri re-runs −92%.
4. F7: helper backoff, 24 lines.
5. F9: web-only debounce, 6 lines.

[DEEPER]
1. **Search and Çeviri off the UI thread.** Native: one long-lived background isolate that owns the `SqliteDictionary`, queried via `SendPort` with a generation id so stale answers are dropped. Web: a Web Worker running the same Dart compiled to JS, with the DB loaded in the worker. It removes the remaining jank risk on slow phones, but it is a real architecture change (async `Dictionary` API, test fakes). Do it only if DevTools shows frames over 16 ms after F3 and F9.
2. **Offline web.** `/app/` has no service worker, so after the first visit it still needs the network, which goes against the spirit of the 100% offline rule. A small hand-written service worker (cache-first for `lugat.db.gz`, `canvaskit/`, `main.dart.js`, versioned by `lugat.db.version`) would make it installable and offline. It needs a privacy-page note ("files are cached in your browser").
3. **Precomputed ranking facts** (`entries.sense_count`, `entries.form_or_alt_of` in `04_build_db.py`) would replace the correlated subqueries in `SqliteDictionaryIndex._facts`. Measured at 0.3 ms for 111 rows today, so only worth it alongside other schema work.
4. **Play delivery:** `flutter build appbundle`, so Play serves per-ABI and per-density splits, about 25 MiB on arm64.
5. **Stronger web DB compression:** xz/zstd gives 4.8 MB versus 7.9 MiB for gzip, but needs a wasm decoder (a new dependency, and an audit under AGENTS.md). Revisit if the DB keeps growing.

[VALIDATION]
**Benchmarks (scratch package, `fvm dart build cli`, AOT, desktop x86_64):**

| Metric | Before | After |
|---|---|---|
| Çeviri re-run, 63 words + 1 (p50) | 18.9 ms | 1.5 ms |
| Çeviri cold, 467 chars | 27.0 ms | 18.9 ms |
| Search cold, first query (`kalem`/`kl`/`kr`) | 1.4 / 2.9 / 1.0 ms | unchanged |
| Search warm p50 (`kl`, `kr`, `klm`, `kalem`) | 0.19–0.58 ms | unchanged |
| GNOME broken-helper spawns in 2 s | 100 | 3 |

**Sizes:**

| Artifact | Before | After |
|---|---|---|
| Release APK | 62.9 MiB | 43.8 MiB |
| Web DB download | 20.8 MiB | 7.9 MiB |
| Site `/app/` | 65 MB, 61 files | 31.5 MiB, 49 files |
| Extension | 57 MB, 59 files | 31.6 MiB, 54 files |
| Web startup fonts | 2.70 MB | 1.28 MB |
| Bundled DB `--slim` (`en_index` kept) | 21.8 MB | 19.8 MB |

**Measured and rejected** (no change proposed):
- Replacing `SliverFillRemaining(hasScrollBody: false)` with a sliver layout to skip its intrinsic pass: keystroke-frame p50 was 30.5/37.9 ms before and 35.1/33.1 ms after (noise), because `TextPainter` caches the intrinsic layout.
- `contains()` cache: at most 22 root checks per query.
- Batched `EntryView` loading: warm full search minus core search is under 0.05 ms, cold 0.2–0.4 ms.
- GNOME request coalescing: the helper answers in milliseconds and the client already drops superseded answers, so the helper saw 24 requests either way.
- Helper idle-exit: 16 MB RSS.
- `Uint8Buffer.addAll` is already a single `setRange` copy.
- `RotatingPrompt`'s off-screen 5 s timer and `TranslateScreen` recognizer rebuilds: negligible.

**Profiling strategy:**
- Phone: `cd lugatapp && fvm flutter run --profile` on the SM-N950F, DevTools → Performance. Type `kitâblarımdan` in search and a 60-word sentence in Çeviri, and compare UI-thread frame times before and after F3.
- Web: Network panel with "Disable cache": total transfer and `lugat.db*` size, and the time to splash hide.
- Live site: `curl -sI -H 'Accept-Encoding: br, gzip'` on `lugat.db` / `lugat.db.gz` (the user runs this; pages.dev is unreachable from Claude's shell).

**Correctness:**
- All green in the scratch worktree with the patch applied:
  - `cd packages/lugat_core && fvm dart analyze && fvm dart test` → clean, 312 pass (3 new)
  - `cd lugatapp && fvm flutter analyze && fvm flutter test` → clean, 119 pass (3 new)
  - `cd packages/lugat_helper && fvm dart analyze && fvm dart test` → clean, 9 pass
- Headless Chromium: search via the gzip DB, via the fallback, and the scripts dialog.
- `gjs -m` harness for the helper client.
- Not run here:
  - the integration tests (the Linux `app_test` failure at `قلمدن` predates this work)
  - the BOUN transliteration eval (memo output was byte-identical on the test sentences; rerun `tool/translit_eval.dart` and expect 69.4% / 64.1%)
  - the phone check of F5

[CODE]

One patch covers F1–F10. It applies cleanly to `50c1870` plus the F11 change already in the tree (`git apply --check`). Apply it from the repo root with `git apply`. New files are included. F11 is already applied, so it has no patch here.

```diff
diff --git a/gnome_extension/lugat@lugatapp/helper.js b/gnome_extension/lugat@lugatapp/helper.js
index eb1ef0b..c6be96f 100644
--- a/gnome_extension/lugat@lugatapp/helper.js
+++ b/gnome_extension/lugat@lugatapp/helper.js
@@ -1,10 +1,15 @@
 import Gio from 'gi://Gio';
 import GLib from 'gi://GLib';
 
+const RETRY_MIN_MS = 500;
+const RETRY_MAX_MS = 30000;
+
 /**
  * Talks to the bundled `lugat_helper` over JSON lines. The process starts on
- * the first request and restarts after it exits. For each op only the newest
- * request is answered; older answers are dropped.
+ * the first request and restarts after it exits; after an exit before it was
+ * ready, it waits 0.5 s, then twice as long after each further one, up to
+ * 30 s. For each op only the newest request is answered; older answers are
+ * dropped.
  */
 export class HelperClient {
     constructor(dir) {
@@ -20,10 +25,16 @@ export class HelperClient {
         this._nextId = 1;
         this._latest = new Map();
         this._callbacks = new Map();
+        this._failures = 0;
+        this._retryAt = 0;
     }
 
     /** Sends `{op, ...params}` and calls `callback(answer)` unless outdated. */
     request(op, params, callback) {
+        if (!this._proc && GLib.get_monotonic_time() < this._retryAt) {
+            callback({error: 'Sözlük kapandı'});
+            return;
+        }
         const id = this._nextId++;
         this._latest.set(op, id);
         this._callbacks.set(id, {op, callback});
@@ -54,6 +65,7 @@ export class HelperClient {
                 Gio.SubprocessFlags.STDIN_PIPE | Gio.SubprocessFlags.STDOUT_PIPE);
         } catch (e) {
             this._proc = null;
+            this._backOff();
             this._fail(`Sözlük açılamadı: ${e.message}`);
             return;
         }
@@ -67,12 +79,20 @@ export class HelperClient {
         proc.wait_async(null, () => {
             if (this._proc !== proc)
                 return;
+            if (!this._ready)
+                this._backOff();
             this._proc = null;
             this._ready = false;
             this._fail('Sözlük kapandı');
         });
     }
 
+    _backOff() {
+        const delay = Math.min(RETRY_MAX_MS, RETRY_MIN_MS * 2 ** this._failures);
+        this._failures++;
+        this._retryAt = GLib.get_monotonic_time() + delay * 1000;
+    }
+
     _readLine(proc) {
         this._stdout.read_line_async(GLib.PRIORITY_DEFAULT, this._cancellable, (stream, res) => {
             let line;
@@ -97,6 +117,8 @@ export class HelperClient {
         }
         if (answer.ready) {
             this._ready = true;
+            this._failures = 0;
+            this._retryAt = 0;
             for (const queued of this._queue)
                 this._write(queued);
             this._queue = [];
diff --git a/lugatapp/lib/data/db_open_web.dart b/lugatapp/lib/data/db_open_web.dart
index 9a93aa6..9ee42e4 100644
--- a/lugatapp/lib/data/db_open_web.dart
+++ b/lugatapp/lib/data/db_open_web.dart
@@ -1,22 +1,54 @@
 import 'dart:io';
+import 'dart:js_interop';
+import 'dart:ui_web' as ui_web;
 
 import 'package:flutter/services.dart';
 import 'package:sqlite3/wasm.dart';
 import 'package:typed_data/typed_buffers.dart';
+import 'package:web/web.dart' as web;
 
 const _dbAsset = 'assets/db/lugat.db';
 const _dbPath = '/lugat.db';
 
+/// The gzip copy that `tools/build_common.py` puts in place of [_dbAsset] in
+/// the site and extension builds.
+const _gzipAsset = '$_dbAsset.gz';
+
 /// Loads SQLite from the bundled `sqlite3.wasm` and opens the bundled DB
-/// read-only from memory. [dir] is ignored on the web.
+/// read-only from memory, fetching both at the same time. [dir] is ignored
+/// on the web.
 Future<CommonDatabase> openBundledDb([Directory? dir]) async {
-  final sqlite = await WasmSqlite3.loadFromUrl(
-    Uri.base.resolve('sqlite3.wasm'),
-  );
-  final data = await rootBundle.load(_dbAsset);
+  final (sqlite, bytes) = await (
+    WasmSqlite3.loadFromUrl(Uri.base.resolve('sqlite3.wasm')),
+    _loadDb(),
+  ).wait;
   final fs = InMemoryFileSystem();
-  fs.fileData[_dbPath] = Uint8Buffer()
-    ..addAll(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
+  fs.fileData[_dbPath] = Uint8Buffer()..addAll(bytes);
   sqlite.registerVirtualFileSystem(fs, makeDefault: true);
   return sqlite.open(_dbPath, mode: OpenMode.readOnly);
 }
+
+/// The DB bytes: [_gzipAsset] decompressed with the browser's
+/// `DecompressionStream`, or [_dbAsset] when there is no gzip copy (debug
+/// builds).
+Future<Uint8List> _loadDb() async {
+  final url = ui_web.assetManager.getAssetUrl(_gzipAsset);
+  final response = await web.window.fetch(url.toJS).toDart;
+  if (!response.ok) {
+    final data = await rootBundle.load(_dbAsset);
+    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
+  }
+  final packed = (await response.arrayBuffer().toDart).toDart.asUint8List();
+  if (packed.length < 2 || packed[0] != 0x1f || packed[1] != 0x8b) {
+    return packed;
+  }
+  final gunzip = web.DecompressionStream('gzip');
+  final plain = web.Response(packed.toJS).body!.pipeThrough(
+    web.ReadableWritablePair(
+      readable: gunzip.readable,
+      writable: gunzip.writable,
+    ),
+  );
+  return (await web.Response(plain).arrayBuffer().toDart).toDart
+      .asUint8List();
+}
diff --git a/lugatapp/lib/main.dart b/lugatapp/lib/main.dart
index 89804a2..2a33c68 100644
--- a/lugatapp/lib/main.dart
+++ b/lugatapp/lib/main.dart
@@ -6,6 +6,7 @@ import 'data/settings.dart';
 import 'data/update_check.dart';
 import 'splash.dart';
 import 'ui/debug_mode.dart';
+import 'ui/lazy_fonts.dart';
 import 'ui/search_screen.dart';
 import 'ui/theme/app_theme.dart';
 import 'ui/settings_scope.dart';
@@ -14,9 +15,16 @@ Future<void> main() async {
   WidgetsFlutterBinding.ensureInitialized();
   final dictionary = openSqliteDictionary()..ignore();
   dictionary.whenComplete(hideSplash).ignore();
-  runApp(LugatApp(settings: await AppSettings.load(), dictionary: dictionary));
+  final settings = await AppSettings.load();
+  LazyFonts.ensure(settings.ottomanFont).ignore();
+  runApp(LugatApp(settings: settings, dictionary: dictionary));
 }
 
+/// How long typing must pause before a live search runs on the web, where
+/// search runs in dart2js over the wasm SQLite build; native platforms
+/// search on every change.
+const Duration webLiveSearchDelay = Duration(milliseconds: 120);
+
 /// The app root: shows the search screen at once while the dictionary
 /// opens.
 class LugatApp extends StatefulWidget {
@@ -68,6 +76,7 @@ class _LugatAppState extends State<LugatApp> {
       home: SearchScreen(
         dictionary: _dictionary,
         translator: _dictionary,
+        liveSearchDelay: kIsWeb ? webLiveSearchDelay : Duration.zero,
         checkForUpdate:
             !kIsWeb && defaultTargetPlatform == TargetPlatform.android
             ? UpdateCheck.isUpdateAvailable
diff --git a/lugatapp/lib/ui/components/ottoman_scripts_dialog.dart b/lugatapp/lib/ui/components/ottoman_scripts_dialog.dart
index 76b9967..36939ae 100644
--- a/lugatapp/lib/ui/components/ottoman_scripts_dialog.dart
+++ b/lugatapp/lib/ui/components/ottoman_scripts_dialog.dart
@@ -1,6 +1,7 @@
 import 'package:material_ui/material_ui.dart';
 
 import '../debug_mode.dart';
+import '../lazy_fonts.dart';
 import '../settings_scope.dart';
 import '../theme/tokens.dart';
 
@@ -28,11 +29,16 @@ class ScriptSample {
 }
 
 /// Shows [text] in [OttomanScriptsDialog].
-Future<void> showOttomanScriptsDialog(BuildContext context, String text) =>
-    showDialog<void>(
-      context: context,
-      builder: (_) => OttomanScriptsDialog(text: text),
-    );
+///
+/// The sample fonts start loading as the dialog opens; each sample is drawn
+/// in [LugatFonts.ottoman] until its font arrives.
+Future<void> showOttomanScriptsDialog(BuildContext context, String text) {
+  LazyFonts.ensureAll().ignore();
+  return showDialog<void>(
+    context: context,
+    builder: (_) => OttomanScriptsDialog(text: text),
+  );
+}
 
 /// An Ottoman spelling shown large in every [samples] font except the one
 /// the entry header uses.
diff --git a/lugatapp/lib/ui/lazy_fonts.dart b/lugatapp/lib/ui/lazy_fonts.dart
new file mode 100644
index 0000000..5764e1c
--- /dev/null
+++ b/lugatapp/lib/ui/lazy_fonts.dart
@@ -0,0 +1,33 @@
+import 'package:flutter/services.dart';
+
+import 'theme/tokens.dart';
+
+/// The scripts dialog's sample fonts. They are bundled as plain assets, not
+/// under `fonts:` in pubspec.yaml, because the web engine downloads every
+/// `fonts:` family before the first frame; these load on first use instead.
+/// Text laid out before a font arrives is laid out again when it does.
+abstract final class LazyFonts {
+  /// Asset path of each lazily loaded font family.
+  static const Map<String, String> assets = {
+    LugatFonts.naskhSample: 'assets/fonts/amiri/Amiri-Regular.ttf',
+    LugatFonts.ruqaaSample: 'assets/fonts/aref_ruqaa/ArefRuqaa-Regular.ttf',
+    LugatFonts.nastaliqSample:
+        'assets/fonts/noto_nastaliq_urdu/NotoNastaliqUrdu-VariableFont_wght.ttf',
+    LugatFonts.thuluthSample: 'assets/fonts/lugat_sulus/LugatSulus-Regular.ttf',
+  };
+
+  static final Map<String, Future<void>> _loads = {};
+
+  /// Loads [family] once if it is one of [assets]; other families, and null,
+  /// complete at once.
+  static Future<void> ensure(String? family) {
+    final asset = assets[family];
+    if (family == null || asset == null) return Future.value();
+    return _loads[family] ??= (FontLoader(
+      family,
+    )..addFont(rootBundle.load(asset))).load();
+  }
+
+  /// Loads every family of [assets].
+  static Future<void> ensureAll() => Future.wait(assets.keys.map(ensure));
+}
diff --git a/lugatapp/lib/ui/search_screen.dart b/lugatapp/lib/ui/search_screen.dart
index 5b9ed9c..5850bdd 100644
--- a/lugatapp/lib/ui/search_screen.dart
+++ b/lugatapp/lib/ui/search_screen.dart
@@ -395,7 +395,6 @@ class _EntryBlock extends StatelessWidget {
   @override
   Widget build(BuildContext context) {
     final e = entry;
-    final etymology = e.etymology.isEmpty ? missing : e.etymology.join(', ');
     final arabicStyle = ottomanTextStyle(
       context,
       const TextStyle(fontSize: 24),
@@ -414,11 +413,10 @@ class _EntryBlock extends StatelessWidget {
         ),
         for (final v in e.arabicVocalized)
           Text(v, textDirection: TextDirection.rtl, style: vocalizedStyle),
-        Text(e.latin ?? '$missing (çevrilemedi)'),
-        Text('$etymology • ${posLabel(e.pos)}'),
-        for (final (i, s) in e.senses.indexed) Text('${i + 1}. ${s.text}'),
-        if (e.senses.any((s) => s.isPivotMeaning))
-          const Text(EntryHeaderData.pivotNote),
+        Text(e.latinLine),
+        Text(e.metaLine),
+        for (final line in e.senseLines) Text(line),
+        if (e.hasPivotMeaning) const Text(EntryHeaderData.pivotNote),
         if (e.sources.isNotEmpty)
           DebugTag(name: 'Entry.sources', child: _Sources(e.sources)),
       ],
diff --git a/lugatapp/pubspec.yaml b/lugatapp/pubspec.yaml
index 753c1b6..3e3dec6 100644
--- a/lugatapp/pubspec.yaml
+++ b/lugatapp/pubspec.yaml
@@ -40,6 +40,10 @@ flutter:
     - assets/fonts/noto_nastaliq_urdu/OFL.txt
     - assets/fonts/lugat_sulus/OFL.txt
     - assets/fonts/lugat_sulus/FONTLOG.txt
+    - assets/fonts/amiri/Amiri-Regular.ttf
+    - assets/fonts/aref_ruqaa/ArefRuqaa-Regular.ttf
+    - assets/fonts/noto_nastaliq_urdu/NotoNastaliqUrdu-VariableFont_wght.ttf
+    - assets/fonts/lugat_sulus/LugatSulus-Regular.ttf
   fonts:
     - family: NotoNaskhArabic
       fonts:
@@ -50,15 +54,3 @@ flutter:
     - family: Commissioner
       fonts:
         - asset: assets/fonts/commissioner/Commissioner-VariableFont.ttf
-    - family: Amiri
-      fonts:
-        - asset: assets/fonts/amiri/Amiri-Regular.ttf
-    - family: ArefRuqaa
-      fonts:
-        - asset: assets/fonts/aref_ruqaa/ArefRuqaa-Regular.ttf
-    - family: NotoNastaliqUrdu
-      fonts:
-        - asset: assets/fonts/noto_nastaliq_urdu/NotoNastaliqUrdu-VariableFont_wght.ttf
-    - family: LugatSulus
-      fonts:
-        - asset: assets/fonts/lugat_sulus/LugatSulus-Regular.ttf
diff --git a/lugatapp/test/lazy_fonts_test.dart b/lugatapp/test/lazy_fonts_test.dart
new file mode 100644
index 0000000..e9ef85a
--- /dev/null
+++ b/lugatapp/test/lazy_fonts_test.dart
@@ -0,0 +1,22 @@
+import 'package:flutter_test/flutter_test.dart';
+import 'package:lugatapp/ui/lazy_fonts.dart';
+import 'package:lugatapp/ui/theme/tokens.dart';
+
+void main() {
+  TestWidgetsFlutterBinding.ensureInitialized();
+
+  test('loads each sample font once', () async {
+    final first = LazyFonts.ensure(LugatFonts.naskhSample);
+    expect(identical(LazyFonts.ensure(LugatFonts.naskhSample), first), isTrue);
+    await first;
+  });
+
+  test('ignores fonts that are not lazy', () async {
+    await LazyFonts.ensure(null);
+    await LazyFonts.ensure(LugatFonts.ottoman);
+  });
+
+  test('every lazy font is a bundled asset', () async {
+    await LazyFonts.ensureAll();
+  });
+}
diff --git a/lugatapp/test/support/fonts.dart b/lugatapp/test/support/fonts.dart
index 86ca0e1..a0a8852 100644
--- a/lugatapp/test/support/fonts.dart
+++ b/lugatapp/test/support/fonts.dart
@@ -1,10 +1,11 @@
 import 'dart:io';
 
 import 'package:flutter/services.dart';
+import 'package:lugatapp/ui/lazy_fonts.dart';
 
 Future<void>? _loaded;
 
-/// Loads the bundled app fonts once per test file so tests lay text out with
+/// Loads the bundled app fonts, the [LazyFonts] included, once per test file so tests lay text out with
 /// real metrics.
 ///
 /// Call it from `setUpAll`: loading a font schedules a frame callback that
@@ -17,10 +18,6 @@ Future<void> _load() async {
     'CrimsonPro': 'assets/fonts/crimson_pro/CrimsonPro-VariableFont_wght.ttf',
     'NotoNaskhArabic':
         'assets/fonts/noto_naskh_arabic/NotoNaskhArabic-VariableFont_wght.ttf',
-    'Amiri': 'assets/fonts/amiri/Amiri-Regular.ttf',
-    'ArefRuqaa': 'assets/fonts/aref_ruqaa/ArefRuqaa-Regular.ttf',
-    'NotoNastaliqUrdu': 'assets/fonts/noto_nastaliq_urdu/NotoNastaliqUrdu-VariableFont_wght.ttf',
-    'LugatSulus': 'assets/fonts/lugat_sulus/LugatSulus-Regular.ttf',
   };
   for (final MapEntry(key: family, value: path) in fonts.entries) {
     final bytes = File(path).readAsBytesSync();
@@ -28,4 +25,5 @@ Future<void> _load() async {
       family,
     )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
   }
+  await LazyFonts.ensureAll();
 }
diff --git a/packages/lugat_core/lib/src/dictionary_search.dart b/packages/lugat_core/lib/src/dictionary_search.dart
index 49dcfff..9349670 100644
--- a/packages/lugat_core/lib/src/dictionary_search.dart
+++ b/packages/lugat_core/lib/src/dictionary_search.dart
@@ -1,3 +1,5 @@
+import 'dart:collection';
+
 import 'arabic_normalizer.dart';
 import 'latin_form.dart';
 import 'latin_normalizer.dart';
@@ -394,3 +396,30 @@ class _Hit {
   _Hit(this.facts, this.group, this.strippedOrder,
       [this.candidate, this.skeletonRoot = false]);
 }
+
+/// A [DictionarySearch] that remembers the results of its last [cacheSize]
+/// queries.
+///
+/// [SentenceTransliterator] searches every word of a sentence, and its
+/// izafet, için, tenvin and word-pair forms, again on every live re-run; with
+/// this cache only the words that changed are searched.
+class CachedDictionarySearch extends DictionarySearch {
+  /// Maximum number of queries whose results are kept.
+  final int cacheSize;
+
+  final LinkedHashMap<String, List<SearchResult>> _results = LinkedHashMap();
+
+  /// Wraps [search], sharing its index, planner and [maxResults].
+  CachedDictionarySearch(DictionarySearch search, {this.cacheSize = 1024})
+      : super(search.index, search.planner, maxResults: search.maxResults);
+
+  @override
+  List<SearchResult> search(String query) {
+    final cached = _results.remove(query);
+    if (cached != null) return _results[query] = cached;
+    final results = List<SearchResult>.unmodifiable(super.search(query));
+    _results[query] = results;
+    if (_results.length > cacheSize) _results.remove(_results.keys.first);
+    return results;
+  }
+}
diff --git a/packages/lugat_core/lib/src/dictionary_views.dart b/packages/lugat_core/lib/src/dictionary_views.dart
index 997b28e..9903da4 100644
--- a/packages/lugat_core/lib/src/dictionary_views.dart
+++ b/packages/lugat_core/lib/src/dictionary_views.dart
@@ -5,6 +5,8 @@ import 'package:sqlite3/common.dart';
 
 import '../lugat_core.dart';
 import '../sqlite_index.dart';
+import 'entry_header_data.dart';
+import 'labels.dart';
 
 /// One sense of an entry, as displayed.
 class SenseView {
@@ -86,6 +88,25 @@ class EntryView {
     required this.senses,
     required this.sources,
   });
+
+  /// The displayed Latin spelling, or [missing] with a note when the source
+  /// gives none.
+  String get latinLine =>
+      latin ?? '$missing (${EntryHeaderData.notTransliterated})';
+
+  /// Etymology and word class, e.g. `Arapça • İsim`.
+  String get metaLine {
+    final origin = etymology.isEmpty ? missing : etymology.join(', ');
+    return '$origin • ${posLabel(pos)}';
+  }
+
+  /// The numbered sense texts, e.g. `1. kalem`.
+  List<String> get senseLines =>
+      [for (final (i, s) in senses.indexed) '${i + 1}. ${s.text}'];
+
+  /// Whether a sense was mapped through the translation tables and still
+  /// needs [EntryHeaderData.pivotNote].
+  bool get hasPivotMeaning => senses.any((s) => s.isPivotMeaning);
 }
 
 /// One ranked result: merged entries and how they matched.
@@ -227,7 +248,7 @@ class SqliteDictionary implements Dictionary, SentenceTranslator {
   bool awaitsSuffix(String query) => _search.awaitsSuffix(query);
 
   late final SentenceTransliterator _transliterator = SentenceTransliterator(
-    _search,
+    CachedDictionarySearch(_search),
   );
 
   @override
diff --git a/packages/lugat_core/test/cached_search_test.dart b/packages/lugat_core/test/cached_search_test.dart
new file mode 100644
index 0000000..0c459a1
--- /dev/null
+++ b/packages/lugat_core/test/cached_search_test.dart
@@ -0,0 +1,68 @@
+import 'dart:io';
+
+import 'package:lugat_core/lugat_core.dart';
+import 'package:lugat_core/sqlite_index.dart';
+import 'package:sqlite3/sqlite3.dart';
+import 'package:test/test.dart';
+
+const _dbPath = '../../data/build/lugat.db';
+
+String _render(SentenceTransliteration t) => [
+      for (final w in t.tokens)
+        '${w.source}=${w.options.join('|')}/${w.readings.join('|')}',
+    ].join(' ');
+
+void main() {
+  final skip = File(_dbPath).existsSync() ? null : 'no $_dbPath';
+
+  group('CachedDictionarySearch on the real DB', () {
+    late Database db;
+    late DictionarySearch plain;
+
+    setUpAll(() {
+      db = sqlite3.open(_dbPath, mode: OpenMode.readOnly);
+      plain = SqliteDictionaryIndex(db).search();
+    });
+
+    tearDownAll(() => db.close());
+
+    test('returns the same results and reuses them', () {
+      final cached = CachedDictionarySearch(plain);
+      for (final q in ['kalem', 'klm', 'kitâblarımdan', 'كتابلرمدن']) {
+        final first = cached.search(q);
+        expect(identical(cached.search(q), first), isTrue);
+        expect([for (final r in first) r.primary.id],
+            [for (final r in plain.search(q)) r.primary.id]);
+      }
+    });
+
+    test('evicts the oldest query beyond cacheSize', () {
+      final cached = CachedDictionarySearch(plain, cacheSize: 1);
+      final kalem = cached.search('kalem');
+      cached.search('klm');
+      expect(identical(cached.search('kalem'), kalem), isFalse);
+    });
+
+    test('leaves transliteration unchanged', () {
+      const sentences = [
+        'Kitâbı buraya bırakmıştım ama sonra kalemlerimi de aldım.',
+        "Sâhibü'l-hayrât ve'l-hasenât olan zât câmi'i yaptırdı.",
+        'Nâme-i hümâyûn okundu; edebiyât-ı cedîde hakkında konuştu.',
+        'Ertesi gün yardım etmek için erkenden kalktım.',
+      ];
+      final a = SentenceTransliterator(plain);
+      final b = SentenceTransliterator(CachedDictionarySearch(plain));
+      for (final s in sentences) {
+        final latin = a.transliterate(s);
+        expect(_render(b.transliterate(s)), _render(latin));
+        expect(_render(b.transliterate(s)), _render(latin));
+        final ottoman = [
+          for (final w in latin.tokens)
+            w.options.isEmpty ? w.source : w.options.first,
+        ].join();
+        expect(_render(b.transliterate(ottoman)),
+            _render(a.transliterate(ottoman)));
+      }
+    });
+  }, skip: skip);
+}
diff --git a/packages/lugat_helper/lib/lugat_helper.dart b/packages/lugat_helper/lib/lugat_helper.dart
index ad52d6a..9fe3b51 100644
--- a/packages/lugat_helper/lib/lugat_helper.dart
+++ b/packages/lugat_helper/lib/lugat_helper.dart
@@ -102,24 +102,17 @@ class HelperProtocol {
         ],
       };
 
-  static Map<String, Object?> _entry(EntryView e) {
-    final etymology = e.etymology.isEmpty ? missing : e.etymology.join(', ');
-    return {
-      'id': e.id,
-      'arabic': e.arabic ?? missing,
-      'vocalized': e.arabicVocalized,
-      'latin': e.latin ?? '$missing (${EntryHeaderData.notTransliterated})',
-      'meta': '$etymology • ${posLabel(e.pos)}',
-      'senses': [
-        for (final (i, s) in e.senses.indexed) '${i + 1}. ${s.text}',
-      ],
-      'pivotNote': e.senses.any((s) => s.isPivotMeaning)
-          ? EntryHeaderData.pivotNote
-          : null,
-      'sources': [for (final s in e.sources) '${s.source} · ${s.license}'],
-      'term': e.latin ?? e.arabic,
-    };
-  }
+  static Map<String, Object?> _entry(EntryView e) => {
+        'id': e.id,
+        'arabic': e.arabic ?? missing,
+        'vocalized': e.arabicVocalized,
+        'latin': e.latinLine,
+        'meta': e.metaLine,
+        'senses': e.senseLines,
+        'pivotNote': e.hasPivotMeaning ? EntryHeaderData.pivotNote : null,
+        'sources': [for (final s in e.sources) '${s.source} · ${s.license}'],
+        'term': e.latin ?? e.arabic,
+      };
 
   static String _string(Map<Object?, Object?> request, String key) {
     final value = request[key];
diff --git a/tools/build_chrome_ext.py b/tools/build_chrome_ext.py
index 5401b45..4dd9ede 100644
--- a/tools/build_chrome_ext.py
+++ b/tools/build_chrome_ext.py
@@ -7,7 +7,9 @@ Only that copy is adapted to the extension rules:
 
 - the inline theme script of index.html moves to theme.js (MV3 forbids inline
   scripts), and the PWA manifest link is dropped;
-- the PWA manifest.json, the service worker and source maps are left out;
+- the PWA manifest.json, the service worker, source maps, wasm symbols and the
+  renderer files the build never loads are left out, and the DB is shipped as
+  lugat.db.gz (see build_common.py);
 - an extension manifest.json and background.js are added, and every icon
   (toolbar, favicon, icons/Icon-*.png) is drawn from the Lügât logo
   (web/splash/logo.png) instead of Flutter's default.
@@ -33,20 +35,17 @@ import re
 import shutil
 import subprocess
 import sys
-from pathlib import Path
 
 from PIL import Image
 
-ROOT = Path(__file__).resolve().parent.parent
-APP = ROOT / "lugatapp"
+from build_common import APP, ROOT, app_version, check_sizes, copy_web_build, require_db
+
 BUILD = APP / "build/chrome_web"
 OUT = APP / "build/chrome_extension"
-DB = APP / "assets/db/lugat.db"
 BACKGROUND = ROOT / "chrome_extension/background.js"
 ICON_SOURCE = APP / "web/splash/logo.png"
 ICON_SIZES = (16, 32, 48, 128)
-MAX_FILE_BYTES = 25 * 1024 * 1024
-SKIPPED = ("*.map", "*.symbols", "flutter_service_worker.js", "manifest.json")
+SKIPPED = ("flutter_service_worker.js", "manifest.json")
 
 INLINE_SCRIPT = re.compile(r"<script>(.*?)</script>", re.S)
 MANIFEST_LINK = re.compile(r'[ \t]*<link rel="manifest"[^>]*>\n?')
@@ -63,13 +62,6 @@ def _build():
     subprocess.run(command, cwd=APP, check=True)
 
 
-def _version():
-    for line in (APP / "pubspec.yaml").read_text(encoding="utf-8").splitlines():
-        if line.startswith("version:"):
-            return line.split(":", 1)[1].strip().split("+")[0]
-    sys.exit("error: no version in lugatapp/pubspec.yaml")
-
-
 def _rewrite_index():
     index = OUT / "index.html"
     html = index.read_text(encoding="utf-8")
@@ -104,7 +96,7 @@ def _write_manifest():
         "manifest_version": 3,
         "name": "Lügât",
         "description": "Osmanlıca–Türkçe sözlük",
-        "version": _version(),
+        "version": app_version(),
         "icons": icons,
         "permissions": ["storage"],
         "action": {"default_title": "Lügât", "default_icon": icons},
@@ -120,34 +112,21 @@ def _write_manifest():
     shutil.copy(BACKGROUND, OUT / "background.js")
 
 
-def _check():
-    files = [p for p in OUT.rglob("*") if p.is_file()]
-    too_big = [p for p in files if p.stat().st_size > MAX_FILE_BYTES]
-    total = sum(p.stat().st_size for p in files)
-    print(f"wrote {OUT}: {len(files)} files, {total / 1024 / 1024:.1f} MiB")
-    for path in too_big:
-        print(f"error: {path} is {path.stat().st_size / 1024 / 1024:.1f} MiB, over 25 MiB", file=sys.stderr)
-    return not too_big
-
-
 def main():
     parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
     parser.add_argument("--skip-build", action="store_true", help="reuse the existing lugatapp/build/chrome_web")
     parser.add_argument("--zip", action="store_true", help="also write lugatapp/build/chrome_extension.zip")
     args = parser.parse_args()
 
-    if not DB.is_file():
-        sys.exit(f"error: {DB} is missing; build the DB first")
+    require_db()
     if not args.skip_build:
         _build()
     if '<base href="/">' not in (BUILD / "index.html").read_text(encoding="utf-8"):
         sys.exit(f"error: {BUILD} was not built with --base-href /")
-    if OUT.exists():
-        shutil.rmtree(OUT)
-    shutil.copytree(BUILD, OUT, ignore=shutil.ignore_patterns(*SKIPPED))
+    copy_web_build(BUILD, OUT, SKIPPED)
     _rewrite_index()
     _write_manifest()
-    if not _check():
+    if not check_sizes(OUT):
         sys.exit(1)
     if args.zip:
         archive = shutil.make_archive(str(OUT), "zip", OUT)
diff --git a/tools/build_common.py b/tools/build_common.py
new file mode 100644
index 0000000..e55e16f
--- /dev/null
+++ b/tools/build_common.py
@@ -0,0 +1,94 @@
+"""Shared steps of the build scripts (build_site_app, build_chrome_ext, build_gnome_ext)."""
+
+import gzip
+import json
+import re
+import shutil
+import sys
+from pathlib import Path
+
+ROOT = Path(__file__).resolve().parent.parent
+APP = ROOT / "lugatapp"
+DB = APP / "assets/db/lugat.db"
+MAX_FILE_BYTES = 25 * 1024 * 1024
+
+WEB_DB = Path("assets/assets/db/lugat.db")
+"""Where `flutter build web` puts the bundled DB, relative to the build folder."""
+
+DEBUG_FILES = ("*.map", "*.symbols")
+"""Source maps and wasm symbol files: never fetched by the app."""
+
+SKWASM_FILES = ("skwasm*", "wimp*")
+"""Renderer files that only a dart2wasm (skwasm) build loads."""
+
+ROBOTO_FALLBACK = Path("assets/fonts/fallback/roboto/v32/KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2")
+"""The default font the web engine fetches from `fontFallbackBaseUrl`
+(web/flutter_bootstrap.js) when no `fonts:` family is named Roboto. Files put
+under lugatapp/web/ are copied to the build folder as they are."""
+
+BUILD_CONFIG = re.compile(r"_flutter\.buildConfig = (\{.*?\});\n")
+
+
+def app_version():
+    """The app version from lugatapp/pubspec.yaml, without the build number."""
+    for line in (APP / "pubspec.yaml").read_text(encoding="utf-8").splitlines():
+        if line.startswith("version:"):
+            return line.split(":", 1)[1].strip().split("+")[0]
+    sys.exit("error: no version in lugatapp/pubspec.yaml")
+
+
+def require_db():
+    if not DB.is_file():
+        sys.exit(f"error: {DB} is missing; build the DB first")
+
+
+def unused_web_files(build):
+    """Patterns of files in the web [build] that the browser never loads.
+
+    The skwasm/wimp renderer files are listed only when no build in
+    `_flutter.buildConfig` uses the skwasm renderer.
+    """
+    text = (build / "flutter_bootstrap.js").read_text(encoding="utf-8")
+    match = BUILD_CONFIG.search(text)
+    if not match:
+        sys.exit(f"error: no _flutter.buildConfig in {build}/flutter_bootstrap.js")
+    builds = json.loads(match.group(1))["builds"]
+    if any(b.get("renderer") == "skwasm" or b.get("compileTarget") == "dart2wasm" for b in builds):
+        return DEBUG_FILES
+    return DEBUG_FILES + SKWASM_FILES
+
+
+def copy_web_build(build, target, extra_skipped=()):
+    """Copies the web [build] to [target] without unused files, then replaces
+    the DB with `lugat.db.gz`, which `db_open_web.dart` decompresses in the
+    browser."""
+    if target.exists():
+        shutil.rmtree(target)
+    skipped = unused_web_files(build) + tuple(extra_skipped)
+    shutil.copytree(build, target, ignore=shutil.ignore_patterns(*skipped))
+    compress_db(target)
+    if not (target / ROBOTO_FALLBACK).is_file():
+        print(f"warning: {ROBOTO_FALLBACK} is missing; the web engine's request for it fails on every start "
+              f"(add Roboto, Apache-2.0, as lugatapp/web/{ROBOTO_FALLBACK})", file=sys.stderr)
+
+
+def compress_db(target):
+    db = target / WEB_DB
+    packed = db.with_name(db.name + ".gz")
+    with db.open("rb") as source, packed.open("wb") as raw:
+        with gzip.GzipFile(filename="", mode="wb", fileobj=raw, compresslevel=9, mtime=0) as out:
+            shutil.copyfileobj(source, out, 1024 * 1024)
+    print(f"compressed {db.name}: {db.stat().st_size / 1024 / 1024:.1f} MiB -> {packed.stat().st_size / 1024 / 1024:.1f} MiB")
+    db.unlink()
+
+
+def check_sizes(target):
+    """Prints the size of [target]; false when a file is over the 25 MiB
+    Cloudflare Pages / extension store limit."""
+    files = [p for p in target.rglob("*") if p.is_file()]
+    too_big = [p for p in files if p.stat().st_size > MAX_FILE_BYTES]
+    total = sum(p.stat().st_size for p in files)
+    print(f"wrote {target}: {len(files)} files, {total / 1024 / 1024:.1f} MiB")
+    for path in too_big:
+        print(f"error: {path} is {path.stat().st_size / 1024 / 1024:.1f} MiB, over 25 MiB", file=sys.stderr)
+    return not too_big
diff --git a/tools/build_gnome_ext.py b/tools/build_gnome_ext.py
index 0db0739..5dd5227 100644
--- a/tools/build_gnome_ext.py
+++ b/tools/build_gnome_ext.py
@@ -43,9 +43,8 @@ from fontTools.pens.transformPen import TransformPen
 from fontTools.ttLib import TTFont
 from PIL import Image
 
-ROOT = Path(__file__).resolve().parent.parent
-APP = ROOT / "lugatapp"
-DB = APP / "assets/db/lugat.db"
+from build_common import APP, DB, ROOT, app_version, require_db
+
 HELPER = ROOT / "packages/lugat_helper"
 BUNDLE = HELPER / "build/cli/linux_x64/bundle"
 SOURCE = ROOT / "gnome_extension/lugat@lugatapp"
@@ -66,13 +65,6 @@ def _build():
     subprocess.run(command, cwd=HELPER, check=True)
 
 
-def _version():
-    for line in (APP / "pubspec.yaml").read_text(encoding="utf-8").splitlines():
-        if line.startswith("version:"):
-            return line.split(":", 1)[1].strip().split("+")[0]
-    sys.exit("error: no version in lugatapp/pubspec.yaml")
-
-
 def _flutter_root():
     result = subprocess.run(
         ["fvm", "flutter", "--version", "--machine"],
@@ -110,7 +102,7 @@ def _assemble():
         shutil.rmtree(OUT)
     shutil.copytree(SOURCE, OUT)
     metadata = json.loads((OUT / "metadata.json").read_text(encoding="utf-8"))
-    metadata["version-name"] = _version()
+    metadata["version-name"] = app_version()
     (OUT / "metadata.json").write_text(
         json.dumps(metadata, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
     )
@@ -136,8 +128,7 @@ def main():
     parser.add_argument("--skip-build", action="store_true", help="reuse the existing helper bundle")
     args = parser.parse_args()
 
-    if not DB.is_file():
-        sys.exit(f"error: {DB} is missing; build the DB first")
+    require_db()
     if not args.skip_build:
         _build()
     if not (BUNDLE / "bin/lugat_helper").is_file():
diff --git a/tools/build_release_apk.py b/tools/build_release_apk.py
new file mode 100644
index 0000000..6a89557
--- /dev/null
+++ b/tools/build_release_apk.py
@@ -0,0 +1,40 @@
+"""Builds the release APK published as `lugat.apk` on GitHub releases.
+
+Only ARM phones are targeted: `flutter build apk` alone also packs the x86_64
+libraries (about 20 MB, stored uncompressed), which only emulators and a few
+Chromebooks use. Play gets an app bundle instead, which splits by ABI itself.
+
+The DB (lugatapp/assets/db/lugat.db) is gitignored and must be built first.
+
+Usage: tools/.venv/bin/python tools/build_release_apk.py [--arm64-only]
+"""
+
+import argparse
+import shutil
+import subprocess
+
+from build_common import APP, require_db
+
+APK = APP / "build/app/outputs/flutter-apk/app-release.apk"
+OUT = APP / "build/lugat.apk"
+
+
+def main():
+    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
+    parser.add_argument("--arm64-only", action="store_true", help="drop 32-bit ARM phones too")
+    args = parser.parse_args()
+
+    require_db()
+    platforms = "android-arm64" if args.arm64_only else "android-arm,android-arm64"
+    command = [
+        "systemd-run", "--user", "--scope", "-p", "MemoryMax=3G",
+        "fvm", "flutter", "build", "apk", "--release", f"--target-platform={platforms}",
+    ]
+    print(" ".join(command))
+    subprocess.run(command, cwd=APP, check=True)
+    shutil.copy(APK, OUT)
+    print(f"wrote {OUT}: {OUT.stat().st_size / 1024 / 1024:.1f} MiB")
+
+
+if __name__ == "__main__":
+    main()
diff --git a/tools/build_site_app.py b/tools/build_site_app.py
index 21c56b0..0efa2ee 100644
--- a/tools/build_site_app.py
+++ b/tools/build_site_app.py
@@ -4,8 +4,9 @@ The app is served at /app/ (e.g. lugathome.pages.dev/app/), so it is built
 with --base-href /app/ and copied to <out>/app/. That folder is generated and
 gitignored; run this script before every deploy that should ship app changes.
 
-Source maps are not copied. Every file is checked against the Cloudflare Pages
-limit of 25 MiB per file, because the dictionary DB is close to it.
+Source maps, wasm symbols and the renderer files the build never loads are
+not copied, and the DB is shipped as lugat.db.gz (see build_common.py). Every
+file is checked against the Cloudflare Pages limit of 25 MiB per file.
 
 The DB (lugatapp/assets/db/lugat.db) is gitignored and must be built first.
 
@@ -13,17 +14,14 @@ Usage: tools/.venv/bin/python tools/build_site_app.py [--out lugat-site] [--skip
 """
 
 import argparse
-import shutil
 import subprocess
 import sys
 from pathlib import Path
 
-ROOT = Path(__file__).resolve().parent.parent
-APP = ROOT / "lugatapp"
+from build_common import APP, ROOT, check_sizes, copy_web_build, require_db
+
 BUILD = APP / "build/web"
-DB = APP / "assets/db/lugat.db"
 BASE_HREF = "/app/"
-MAX_FILE_BYTES = 25 * 1024 * 1024
 
 
 def _build():
@@ -35,38 +33,21 @@ def _build():
     subprocess.run(command, cwd=APP, check=True)
 
 
-def _copy(target):
-    if target.exists():
-        shutil.rmtree(target)
-    shutil.copytree(BUILD, target, ignore=shutil.ignore_patterns("*.map"))
-
-
-def _check(target):
-    files = [p for p in target.rglob("*") if p.is_file()]
-    too_big = [p for p in files if p.stat().st_size > MAX_FILE_BYTES]
-    total = sum(p.stat().st_size for p in files)
-    print(f"wrote {target}: {len(files)} files, {total / 1024 / 1024:.1f} MiB")
-    for path in too_big:
-        print(f"error: {path} is {path.stat().st_size / 1024 / 1024:.1f} MiB, over 25 MiB", file=sys.stderr)
-    return not too_big
-
-
 def main():
     parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
     parser.add_argument("--out", type=Path, default=ROOT / "lugat-site")
     parser.add_argument("--skip-build", action="store_true", help="copy the existing lugatapp/build/web")
     args = parser.parse_args()
 
-    if not DB.is_file():
-        sys.exit(f"error: {DB} is missing; build the DB first")
+    require_db()
     if not args.skip_build:
         _build()
     index = BUILD / "index.html"
     if f'<base href="{BASE_HREF}">' not in index.read_text(encoding="utf-8"):
         sys.exit(f"error: {index} was not built with --base-href {BASE_HREF}")
     target = args.out.resolve() / "app"
-    _copy(target)
-    if not _check(target):
+    copy_web_build(BUILD, target)
+    if not check_sizes(target):
         sys.exit(1)
 
 
diff --git a/tools/pipeline/05_bundle_db.py b/tools/pipeline/05_bundle_db.py
index 5308a0c..7bf8d5d 100644
--- a/tools/pipeline/05_bundle_db.py
+++ b/tools/pipeline/05_bundle_db.py
@@ -1,17 +1,38 @@
-import json, shutil, sqlite3
+import argparse, json, shutil, sqlite3
 from pathlib import Path
 
 ROOT = Path(__file__).resolve().parents[2]
 SRC = ROOT / 'data/build/lugat.db'
 DEST = ROOT / 'lugatapp/assets/db'
 
+SLIM = [
+    'DROP TABLE corpus_forms',
+    'UPDATE provenance SET source_lines = NULL',
+    'ALTER TABLE entries DROP COLUMN headword',
+]
+"""Data the apps never read; --slim leaves it in data/build/lugat.db only.
+en_index stays: it is the hidden English search index (AGENTS.md)."""
+
+parser = argparse.ArgumentParser()
+parser.add_argument('--slim', action='store_true', help='drop the data the apps never read from the bundled copy')
+args = parser.parse_args()
+
 db = sqlite3.connect(f'file:{SRC}?mode=ro', uri=True)
 meta = dict(db.execute('SELECT key, value FROM meta').fetchall())
 db.close()
 assert 'prototype_only' not in meta, 'refusing to bundle a prototype DB'
 
 DEST.mkdir(parents=True, exist_ok=True)
-shutil.copyfile(SRC, DEST / 'lugat.db')
-version = f"{meta['schema_version']}:{meta['built_at']}:{SRC.stat().st_size}"
+target = DEST / 'lugat.db'
+shutil.copyfile(SRC, target)
+if args.slim:
+    db = sqlite3.connect(target)
+    for statement in SLIM:
+        db.execute(statement)
+    db.commit()
+    db.execute('VACUUM')
+    assert db.execute('PRAGMA integrity_check').fetchone()[0] == 'ok'
+    db.close()
+version = f"{meta['schema_version']}:{meta['built_at']}:{target.stat().st_size}"
 (DEST / 'lugat.db.version').write_text(version + '\n', encoding='utf-8')
-print(json.dumps({'copied': str((DEST / 'lugat.db').relative_to(ROOT)), 'version': version}))
+print(json.dumps({'copied': str(target.relative_to(ROOT)), 'version': version, 'slim': args.slim}))
```
