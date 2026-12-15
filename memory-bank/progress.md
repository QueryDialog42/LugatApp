# Progress

## Works
- Source research approved (`docs/sources.md`).
- `data/staging/trwikt.jsonl` (8,424 rows) and `merged.jsonl` (8,374 entries with provenance and flags). Measured counts.
- `lugat_core`: Arabic/Latin normalizers, `latinVoicingKey`, `arabicRootKey`, skeletons, Latin and Arabic suffix strippers. `fvm dart analyze` is clean; `fvm dart test` passes 224/224 (2026-12-05, after the data expansion).
- Latin stripper coverage:
  - Nominal chain, copula (attached and separate `idi/imiş/ise/iken`), `ile`, relative -ki/-kü, conjunction ki.
  - Verbal chain: tenses, negation, potential/abilitative, voice (≥2 letters), imperative/optative, participles/verbal nouns, -(y)IcI, old -IcAk.
  - Persian/Arabic plurals and derivation, izafet at hyphen.
  - Root repairs, apostrophe boundaries.
- Arabic stripper (`arabic_suffix_stripper.dart`, `arabic_suffixes.dart`):
  - Written-orthography table derived from UD BOUN (`tool/ud_suffix_stats.dart`).
  - Written softening (د→ت, غ→ق, ج→چ, ب→پ), final ا→ه, -ات restore.
  - Spaces are ignored via `arabicRootKey`.
- Constraint (2026-12-05): a foreign suffix never wraps Turkish verbal morphology (both strippers).
- Corpus evaluation (`tool/ud_eval.dart`, measured 2026-12-05 after the constraint), root found / ranked first:
  - Latin BOUN: 97.2% / 92.9% (3,567 inflected tokens)
  - Latin DUDU: 93.2% / 87.7% (11,192)
  - Arabic BOUN: 85.7% / 82.8% (1,362); it was 85.9% / 83.0% before the constraint
- Worst-case speed (desktop JIT): 0.09–0.46 ms/word with 8–24 `exists()` calls. Measured before the constraint and not re-measured.
- `bin/export_keys.dart`: root key sets in `data/staging/keys/` (7,636 Latin, 7,858 Arabic; measured).
- `bin/strip.dart`: CLI that prints JSON candidates on real data.
- `docs/suffix_stripper.md`: full stripper documentation (Turkish).
- `docs/sources.md` §8: UD DUDU and BOUN treebanks (CC BY-SA 4.0, test/eval only; sentence/token counts measured).

## Phase 2 (2026-12-05)
- `01_extract_trwikt.py` fixes:
  - The source placeholder `alfabe çevirisi gerekiyor` is no longer kept as a Latin form (419 forms dropped). It had made 409 entries display the placeholder as their transcription.
  - Vocalized Arabic in the transliteration field (56 entries) moves to `arabic_vocalized`, flagged `source_translit_is_arabic_script`.
  - Result: 460 entries flagged `no_latin_transliteration`. Latin key set: 7,634 (was 7,636).
- `bin/entry_keys.dart` plus `tools/pipeline/03_keys.py` → `data/staging/entry_keys.jsonl` and `entry_keys.log.json`. Ten key kinds, all computed by `lugat_core`.
- `tools/pipeline/04_build_db.py` → `data/build/lugat.db` (gitignored); report in `data/staging/build_db.log.json`.
  - Tables: meta, entries, latin_forms, arabic_vocalized, senses, provenance, match_keys (kind, key, entry_id; since schema 3: key, entry_id, kinds), en_index.
  - 4.9 MB. Integrity ok, 0 FK violations.
  - Lookups hit the PK index, about 0.005 ms on desktop (lean `t`: 158 hits, 0.08 ms).
- EN-only words imported (user decision 2026-12-05):
  - Done in `02_merge.py`: 8,389 entries, `source: enwikt`, flags `en_only` and `no_turkish_meaning`, no senses. English glosses go only to the hidden `en_index`.
  - The app shows "Türkçe anlam yok" for these.
  - Flag counts: 1,139 `form_or_alt_of`; 462 `en_only_arabic_matches_tr_entry` (homograph or spelling variant of a TR entry).
  - Totals: 16,763 entries, 11.1 MB DB (superseded on 2026-12-05 by the public-domain index: 73,082 entries, 45.8 MB).
  - Key sets: 15,022 Latin, 14,637 Arabic.
  - `klm` (lean, 13 hits) now includes kalem, kelam, kilim.
  - Two entries (the hemze mark ٔ) have no keys and are unreachable.
- `tools/pipeline/lugat_db.py`: shared schema and builder.
  - `04_build_db.py` asserts that only `trwikt`/`enwikt` sources go in.
  - The refactor was verified to produce identical table contents.
- HF prototype: `tools/pipeline/hf_build_prototype_db.py` → `data/build/lugat_hf_prototype.db`, meta `prototype_only=true`.
  - Intermediates and log are in `data/build/hf/` (gitignored); nothing goes in staging.
  - 10,057 forward rows become 10,057 entries with 12,601 senses. Numbered meanings are split (2,059 entries). 5,704 reverse rows are skipped.
  - 9 Arabic spellings are taken from the meaning text.
  - OCR breaks are kept as written. 4.5 MB.

## Phase 3 acceptance (2026-12-05)
- `test/acceptance_test.dart`: 14 tests. 11 run on `data/build/lugat.db`; they are skipped when the DB is missing.
  - Covered: klm → kalem/kelam/kilim/kelime (skeleton); ktb → kitâb; kalem exact; kalemden and kalemlerimizden → kalem (stripped); kitabı → both kitâb entries; kitap → kitâb (voicing); cuzdan → cüzdan (ASCII); ağzı → ağız; yazdım → yazmak; قلم exact, قلمدن stripped; Arabic variants (ك/ک, presentation forms, harakat, spaces) give identical exact hits.
  - Checked by deliberately breaking two assertions: both failed as expected.
- `sqlite3` 3.9.2 is a regular lugat_core dependency (since the ranking step). Its build hook downloads a prebuilt libsqlite3 at build time (not at runtime). Revisit when picking the Phase 4 setup.
- `bin/search.dart [--db path] <query>...` prints the hits per lookup (dev tool).
- Full suite: 168 tests pass.

## Ranking implemented (2026-12-05)
- `lib/src/dictionary_search.dart`: `DictionarySearch.search(query)` returns a `List<SearchResult>` (merged `EntryFacts`, best `MatchGroup`), implementing the confirmed ranking from the decision log. The DB is reached through the `DictionaryIndex` interface.
- `lib/sqlite_index.dart` (opt-in import; the core stays pure): `SqliteDictionaryIndex(db)` gives `.search()`, `.keys(kind)` and cached `entry(id)`. Intended for reuse by the Flutter app.
- `bin/search.dart` prints ranked results; `--db` also works on the HF prototype DB.
- `test/ranking_test.dart`: 8 rule tests on an in-memory index, plus 8 on the real DB (klm order, kitâb merge, stripped first, exact first, قلم → gûl last, hak → hakk, lean fallback via gklm, group order and cap). A deliberate tie-break swap failed 3 tests.
- About 1–3 ms per query on desktop JIT. 184 tests pass.

## Phase 4 unstyled scaffold (2026-12-05)
- `lugatapp/.fvmrc` pins `stable` (Flutter 3.47.9, Dart 3.13.7). Without it, `fvm flutter` fell back to the broken system Flutter ("Wrong full snapshot version").
- Dependencies: `sqlite3` ^3.9.2 (no `sqlite3_flutter_libs`, which is end-of-life; AGENTS.md updated), `path_provider`, `lugat_core` (path). Dev: `integration_test`.
- `tools/pipeline/05_bundle_db.py` copies `data/build/lugat.db` and writes `lugat.db.version` (schema:built_at:size) into `lugatapp/assets/db/` (gitignored). It refuses prototype DBs.
  - A fresh clone needs pipeline steps 03–05 before the app builds.
- Font: `assets/fonts/noto_naskh_arabic/` holds the Noto Naskh Arabic variable font (wght axis) from google/fonts, plus `OFL.txt`, registered in `LicenseRegistry`.
- `lib/data/dictionary.dart`: `SqliteDictionary.open()` copies the asset DB to the app support dir when missing or when the version file differs, then opens it read-only. Search goes through lugat_core `SqliteDictionaryIndex` / `DictionarySearch`; it returns `ResultView` / `EntryView` (Arabic, vocalized Arabic, Latin, pos, etymology, senses with bkz., sources).
- `lib/ui/search_screen.dart`: unstyled Material. Live search on every change; Arabic input switches the field to RTL with the Naskh font. Each result shows the group, the entries, `—` placeholders, "çevrilemedi", "Türkçe anlam yok", sources and ids. Info button → `showLicensePage`.
- `lib/ui/labels.dart`: Turkish word-class labels.
- A `linux/` platform was added for local testing (user decision: Linux desktop only; Android is tested by the user).
- Tests: 4 real-DB data tests and 3 widget tests (`flutter test`: 7 pass).
  - The `integration_test/app_test.dart` end-to-end test passes on Linux, including with no network: `unshare -rn`, loopback only.
  - A throwaway golden render confirmed Naskh shaping (كتاب، كاتب، كتب joined).

## Phase 5 step 1: tokens and theme (2026-12-05)
- Fonts from google/fonts (OFL, licenses registered in `LicenseRegistry`):
  - `assets/fonts/crimson_pro/` (wght 200–900, default 400)
  - `assets/fonts/commissioner/` (wght 100–900, default 100, so weights must be set explicitly)
  - Turkish letters and â/î/û are covered (checked with fonttools, now in tools/.venv).
- A render test showed `fontWeight` alone synthesizes bold. Every token style also sets `FontVariation('wght', w)`; the theme's textTheme does the same.
- `lib/ui/theme/tokens.dart`:
  - `LugatFonts`, `LugatSpacing` (+ maxContentWidth 448), `LugatRadii` and `LugatMotion`
  - `LugatType`: every Tailwind fontSize token; height = lineHeight/size; `ottoman()` helper
  - `LugatColors` ThemeExtension with light/dark. `explanation` = #B5B3B2 in dark and #5F5E5E (light-on-surface-variant) in light (user decision).
- `lib/ui/theme/app_theme.dart`: `lugatTheme(brightness)` maps the tokens to the ColorScheme, background and Commissioner textTheme. main.dart uses theme/darkTheme; themeMode follows the system until the drawer toggle exists.
- Wordings the user accepted: `—`, search placeholder `Kelime ara (kalem, klm, قلم)`, button `Ara`, no launch hint, drawer `Tema` (Sistem / Açık / Koyu) and `Lisanslar ve kaynaklar`. Superseded in step 4: the bar's placeholder is `Buradan aratın`, `Kelime ara (kalem, klm, قلم)` is the centered launch prompt, and the theme is a Dark mode switch.
- `test/theme_test.dart`: 4 tests. App total: 11 pass.

## Phase 5 step 2: search bar (2026-12-05)
- `lib/ui/components/search_bar.dart` `LugatSearchBar` (the HTML `searchbar-standard`):
  - surfaceContainerHigh, 1 px outlineVariant border, radius lg; px 16 / py 8
  - 24 px left spacer; centered body-lg input; 24 px search button (Icons.search, 16 px, primary)
  - pressed/hover color is secondary; border animates to accent on focus (120 ms ease-out)
  - placeholder in explanation color; RTL for Arabic input; Naskh fallback for Arabic glyphs
- The Tailwind forms plugin gives `input[type=search]` 8/12 px padding, which the HTML keeps, so the form is 60 px tall. This is reproduced and tested with real fonts.
  - Two Flutter-vs-CSS gaps were found and fixed:
    - A `Center` that expanded inside the button.
    - The Arabic in the placeholder grew the hint line to 29 px. Fixed with a forced 26 px strut on the input and the hint, which is what CSS line-height does.
- Screen: the bar is pinned at the bottom in the page margins (24 px sides; bottom 8 + 24), max width 448 − 48, inside a SafeArea. It rises with the keyboard (Scaffold resize).
- Search trigger as in the HTML script: live when the trimmed length is ≥ 2, and on submit at any length. Clearing keeps the last results (the HTML does the same).
- `test/support/fonts.dart` `loadAppFonts()` loads the real fonts for layout tests. `test/search_bar_test.dart` has 6 tests; the screen test adds the live-threshold test. App: 18 tests pass; integration passes on Linux.

## Phase 5 step 3: EntryHeader (2026-12-05)
- `lib/ui/components/entry_header.dart`: the HTML "Active word definition" section for the best result.
  - Headword row: Latin (Crimson display-lg, primary) and Ottoman (Noto Naskh display-lg, RTL). `BaselineWrapRow` is a custom render object for CSS `flex flex-wrap items-baseline justify-between gap-md`, because `LayoutBuilder` cannot give intrinsics under `SliverFillRemaining`.
  - Meta line `etymology • word class [• çevrilemedi]` (label-sm, explanation). Senses are numbered only when there are several. Merged entries with the same meta pool their senses; otherwise each group gets a label line.
  - No-result state from the HTML: the query as headword, "Kayıt bulunamadı", the HTML message.
- The other results still use the scaffold `_ResultTile` (MatchCard not built yet).

## Search: only words written like the query (2026-12-05, user request)
- The user found too many unrelated results (`klm` listed kelime, kalemi, aklâm). New rule in lugat_core:
  - `latinSameShape` / `arabicSameShape` (`skeleton.dart`): the query's letters in the same order, with only vowels (Latin) or alif (Arabic) added between them and never before the first or after the last letter. Repeated letters count once (`hak` → hakk, `ktb` → küttâb).
  - `DictionarySearch` keeps a skeleton hit only if it passes this check. The lean fallback uses the lean variant (b/p, d/t, g/k merged; v, y, h, ğ may be added; `ktp` → kitâb).
  - `MatchGroup.skeletonOther` and the consonant-only "vowel-initial last" tie-break were removed.
- Measured on the bundled DB: `klm` 10 → 4 results (kalem, kelam, kilim, kelim); `kalem` → kalem only; `ktb` → kutb, kütüb, kitâb, kâtib, küttâb; `قلم` → kalem, gûl (one-letter strip, kept).
- lugat_core: 193 tests pass.

## Phase 5 step 4: changes the user asked for after testing on the phone (2026-12-05)
- Search screen:
  - While the field is empty: no results, and the prompt `Kelime ara (kalem, klm, قلم)` alone in the middle of the screen. The search bar stays at the bottom with the placeholder `Buradan aratın`.
  - App bar: Flutter `SliverAppBar(floating: true)` (scrolls away going down, returns going up); centered bold `LÜGÂT` in primary.
  - Page padding moved inside `SliverFillRemaining` (the page used to scroll by 32 px even when empty).
- Debug mode (`lib/ui/debug_mode.dart`): a `Debug mode` switch on the license page. `DebugTag` outlines each part with a reference name (e.g. `EntryHeader.ottoman`, `ResultTile 2 · skeletonCompatible`, `SearchBar.button`); match groups and entry ids show only there. Painted in the foreground, so layout and baselines do not change. Not persisted.
- License page (`lib/ui/licenses_screen.dart`): Flutter `LicensePage` with the Debug mode and Dark mode switches below it.
- Settings (`lib/data/settings.dart`, `lib/ui/settings_scope.dart`): `AppSettings` (ChangeNotifier) in `settings.json` in the app support dir (`filesDir` on Android); every change is saved. Keys: `themeMode` (system until first set), `ottomanFont`.
- Dark mode switch: on = dark, off = light; persisted. It replaces the planned drawer theme toggle (Sistem / Açık / Koyu).
- Sources in the scaffold result list are inside a closed "Kaynaklar" expansion tile.
- Android:
  - `MainActivity.popSystemNavigator` → `moveTaskToBack(true)`: back on the root screen sends the app to the background instead of finishing the activity, so it resumes where it was (Android 9 used to restart and re-open the DB).
  - Splash: design background (#FCF9F8 / #2B2C2E) with a bold LÜGÂT in primary, centered. `tools/splash_title.py` (uharfbuzz + fonttools, in tools/.venv) writes the title as vector drawables from Commissioner 700. `drawable/` and `drawable-night/launch_background.xml` follow the phone; `MainActivity.onCreate` switches to the app's saved theme. NormalTheme also uses the splash, so it stays until Flutter's first frame. Limit: the system preview window before the process starts can only follow the phone's theme.
  - `android/gradle.properties`: Gradle heap 8G → 1G and in-process Kotlin compiler, so builds fit the 3 GB cap.
- Ottoman scripts dialog (`lib/ui/components/ottoman_scripts_dialog.dart`): tapping `EntryHeader.ottoman` shows the spelling at 56 px.
  - Fonts (google/fonts, OFL, bundled, licenses registered): Noto Naskh Arabic (default), Amiri (Nesih), Aref Ruqaa (Rık'a, required by the user), Noto Nastaliq Urdu (Ta'lik). About 1.2 MB.
  - It shows every font except the one the header uses, so always three. Long-pressing a sample sets the header font (persisted; Noto Naskh is stored as null) and closes the dialog. No close button; tap outside closes. An ⓘ notice at the top: `Fontu ayarlamak için uzun basın`.
  - Aref Ruqaa lacks ڭ (13 of 16,577 entries); that letter falls back to Noto Naskh. Noto Nastaliq Urdu covers all tested Ottoman letters but is Urdu-styled.
- App: 43 tests pass; `fvm flutter analyze` is clean; the debug APK builds.

## Phase 5 step 5: result tiles follow the chosen Ottoman font (2026-12-05)
- `lib/ui/components/ottoman_text_style.dart`: `ottomanTextStyle(context, base)` resolves `OttomanScriptsDialog.chosenFont(SettingsScope.of(context)?.ottomanFont)` and returns `base` in that family, falling back to Noto Naskh.
- `EntryHeader` and the scaffold `_EntryBlock` in `search_screen.dart` both use it, so the Ottoman spelling and the vocalized forms in the result tiles match the header's font. The hardcoded `arabicFont` constant is gone.
- `search_screen_test.dart`: a result tile keeps the chosen font (Aref Ruqaa) at 24 px and 20 px. 44 tests pass; `fvm dart analyze` is clean.

## Phase 5 step 6: derived Ottoman spelling for stripped roots (2026-12-05)
- `packages/lugat_core/lib/src/ottoman_form.dart` (new, exported from `lugat_core.dart`):
  - `ottomanSuffix(rule, latinSurface)` picks the written variant of `arabicSuffixes` whose consonants best match the Latin surface (`dan` → `دن`, `ten` → `تن`, `ım` → `م`, `ları` → `لری`). No new spelling table: the surfaces are the ones measured from UD BOUN.
  - `ottomanInflectedForm(rootArabic, candidate)` writes the root first, then every suffix; Arabic-script candidates are joined as written. An unmapped rule (`opt`, `conv-icek`, …) returns null, so no partial or invented word is shown.
  - The Latin→Arabic consonant map used only for variant scoring carries a `needs human verification` flag.
- `dictionary_search.dart`: `_Hit` carries the `StripCandidate`; `SearchResult.candidate` and `SearchResult.derivedOttoman` expose it. Only stripped hits have a candidate, so exact and skeleton results are unchanged.
- App: `ResultView.derivedOttoman`; `EntryHeaderData.fromResult(result, query:)` puts the derived spelling in the header's Ottoman slot and the query as typed in its Latin slot. `_ResultTile` shows only the root entry.
- Verified on the real DB: `kitabımdan` → root `kitâb`, derived `کتابمدن`. `kitabdan` → `کتابدن`.
- Tests: `lugat_core` 201 pass, `lugatapp` 45 pass, both analyzers clean.

## Phase 5 step 7: consonant-only queries reach the root (2026-12-05)
- Reported by the user: typing `ktbmdn` showed nothing, because the Latin stripper needs vowels and the skeleton groups only match whole words.
- `packages/lugat_core/lib/src/skeleton_strip.dart` (new, exported): `stripSkeleton(querySkeleton, exists:)` strips suffix skeletons from the query skeleton with the same slot rules as the Latin stripper, and keeps the analyses whose root skeleton is a `latinSkeletonFull` key. `minRootLength` is 3 so `klm` does not strip to `kl` + `-m`.
- `latinSuffixSurfaces(suffix)` exposes the realized surfaces of a template, so the skeleton table is built from the same table the stripper uses.
- `QueryPlanner(latinSkeletonRootExists:)` adds those lookups as `MatchSource.stripped` on `KeyKind.latinSkeletonFull`; `SqliteDictionaryIndex.search` passes the key set.
- Ranking: skeleton-stripped hits skip the length gap and the sense-count tie-break, so the earliest entry wins (`kitâb` #229 before `aktâb` #797). Documented in `_compare`.
- Verified on the real DB: `ktbmdn` → `kitâb` first, derived `کتابمدن`; `ktbdn` → `کتابدن`; `klm` and `kalem` unchanged.
- Tests: `lugat_core` 204 pass, `lugatapp` 45 pass, both analyzers clean.

## Phase 5 step 8: kaf-ı nuni for a word-final n (2026-12-05)
- User rule: the final n of `kalemlerimin` must be kaf-ı nuni (ڭ), without dots.
- `ottoman_form.dart`: `_finalNunRules` (`gen`, `poss2sg`, `pers2sg`) and `_finalNunSuffix`, which strips the dotted nun or kaf the table writes and appends `kafINuni`; the pronominal n is kept when the preceding form ends with a vowel (`قلمڭ`, `کتابینڭ`).
- `bin/search.dart` now prints `→ derived form`, so the CLI shows what the app shows.
- Verified on the real DB: `kalemlerimin` → `قلملرمڭ` (final letter ڭ), `kitabımdan` → `کتابمدن` unchanged.
- Open: the poss1sg `-im` is written `م`, so the word is `قلملرمڭ`, not `قلملریمڭ`. Choosing `یم` needs a vowel/consonant rule for the variant (a length tie-break was tried and reverted: it broke `کتابمدن` into `کتابیمدن`). Awaiting the user's decision.
- Tests: `lugat_core` 206 pass, `lugatapp` 45 pass, both analyzers clean.

## Phase 5 step 9: ş is no longer folded to s (2026-12-05)
- User rule: `ş` and `s` must not be treated as the same; `mahser` must not return `mhşur`.
- Reproduced: `mahser` → `mûhiş` / `موحشور`, because `latinSkeleton` folded `ş` to `s` (`mahser` = `mhsr`, `mûhiş` = `mhş`), so the skeleton stripper read `mhs` + `-r`.
- `skeleton.dart`: the `ş`→`s` fold is gone from `latinSkeleton` and from `_latinShapeFolds`. `ğ`→`g` was restored after an edit dropped it by accident (`skeleton_test` caught it).
- `skeleton_test.dart`: `şeyh` is now `şyh`/`ş`, plus `şehr`/`seher` kept apart.
- The DB's `match_keys` are built from these functions, so `03_keys` → `04_build_db` → `05_bundle_db` were re-run and `lugatapp/assets/db/lugat.db` re-bundled.
- Verified: `mahser` → only `mahsus`; `mûhiş` gone. `şehr` → `şehr`, `şehîr`, `şehir`; `seher` → 0 results.
- Resolved 2026-12-05: `mahser` no longer reaches `mahsus`; the skeleton strip now runs only for consonant-only queries (see the `manyak` item).
- Tests: `lugat_core` 206 pass, `lugatapp` 45 pass, both analyzers clean.

## Phase 5 step 10: verbs are written from the stem (2026-12-05)
- User rule: verb derivation must use the stem without the infinitive; `bırakıyor` must not become `bırakmakıyor`.
- Reproduced: `bırakıyor` → root `bırakmak`, derived `براقمقیور`, because `StripCandidate.root` is the infinitive for verbs (`verb-infinitive`) and `ottomanInflectedForm` wrote it whole.
- `ottoman_form.dart`: `_verbStem` drops the `مق`/`مك` ending when the candidate carries `verb-infinitive`; a verb root without that ending yields null. Nouns are unchanged.
- Verified: `bırakıyor` → `براقیور`, `yazıyor` → `یازیور`, `kitabımdan` → `کتابمدن` unchanged.
- Tests: `lugat_core` 209 pass, `lugatapp` 45 pass, both analyzers clean.

## Phase 5 step 11: long verb chains and their Ottoman spelling (2026-12-05)
- User report: `okuyamıyorlardı` produced nothing. Reproduced: 0 results.
- Cause: `LatinSuffixStripper.maxSuffixes` was 4 and the word needs 5 suffixes (`dı`, `lar`, `yor`, `mı`, `ya`), so the search stopped before reaching the root. `ArabicSuffixStripper` was 3.
- `maxSuffixes` is now 6 (Latin) and 5 (Arabic); `okuyamıyorlardı` → `اوقویهمیورلردی`, `yazdırılamıyorlardı` → `یازدیریلامیورلردی`.
- `abil` now allows the negation inside it (`gel-me-yebil-iyor`), in both `latin_suffix_stripper.dart` and `skeleton_strip.dart`: `gelmeyebiliyorlardı` → `كلمهیهبیلیورلردی`.
- Spelling fixes in `ottoman_form.dart`:
  - `ottomanSuffix(beforeProg:)` restricts to the `beforeProg` variants; `arabic_suffixes.dart` gains `neg` `['می']` with `beforeProg: true`, so `-mı` before `-yor` is `می`, not `مه`.
  - `_potSurface`: `-(y)A` is `یه` when the candidate has `buffer-y`, otherwise `ا`/`ه` by vowel, so `yazamıyor` is `یازامیور` and `okuyamıyor` is `اوقویهمیور`.
  - `_join` drops a letter shared at the join, so `می` + `یور` is written `میور`.
- Still open: `okuyamıyorlardıysa` gives 0 results because the table has no `-ysa` surface for `cond` after the past copula. Not added, since a new surface would be invented rather than measured.
- Tests: `lugat_core` 214 pass, `lugatapp` 45 pass, both analyzers clean.

## Phase 5 step 12: denominal -lAş, long chains, and the 15-suffix limit (2026-12-05)
- User report: `haberleşemiyorlarmış` and `haberleşemezlerse` returned nothing; the limit must equal the suffix count of `muvaffakiyetsizleştiricileştireveremeyeceklerimizdenmişcesine`.
- Reproduced: both 0 results. Causes, in order:
  - `-lAş` (haber-leş) was missing from both suffix tables. Added as `der-lAs` (`lAş` / `لش`), measured from the UD BOUN treebank (`tembelleşmiş`, `pençeleşmiştir`, `سيركلشديرمكه`).
  - `der-lAs` derives a verb, so it must not set `nominal` (it blocked `-yor`) and must set `verbal` (it blocked `-tir`).
  - `_emit` chose the root space from `verbal`; it now uses the innermost suffix: verbal morphology inward means a verb root, otherwise both spaces are tried.
  - Slot order blocked derivational suffixes inside a tense (`haber-leş-iyor`) and inside the potential (`-e-mi-yor`): `tense` and `pot` now continue at the derivational slot.
  - `-Iver` could not match `ever`: `_realize` always narrows `I`. Added `_realizeLoose` and its surfaces, restricted to tense/negation/voice slots so nominal junk is not produced.
- `maxSuffixes` is 15 in both strippers, the suffix count of the longest Turkish word (siz, lik/leş, tir, ici, leş, tir, iver, e, me, yecek, ler, imiz, den, miş, cesine). A 15-suffix chain strips; `-cesine` is not in the table (not attested in the treebank), so that exact word still returns nothing.
- Verified: `haberleşemiyorlarmış` → `haber` / `خبرلشهمیورلرمش`; `haberleşemezlerse` → `haber` / `خبرلشهمزلرسه`; common queries stay at 1–3 ms, the long ones 7–50 ms.
- Tests: `lugat_core` 217 pass, `lugatapp` 45 pass, both analyzers clean.

## Phase 5 step 13: long press copies the Ottoman spelling (2026-12-05)
- `EntryHeader`'s Ottoman spelling now copies itself to the clipboard on long press and shows `EntryHeader.copiedMessage` ("Osmanlıca yazım kopyalandı"); tap still opens the scripts dialog.
- New `lib/ui/components/app_toast.dart`: `AppToast.show(context, message)` inserts a root-overlay toast with `LugatMotion.stateChange` fade/slide, stays `visibleFor` 2 s, dismisses on tap, and replaces any visible toast. Background is `LugatColors.accent`; the text color is white or black by `estimateBrightnessForColor(accent)` because `dark.onPrimary` is dark brown and would not contrast with the accent.
- Semantics: `onLongPressHint` is `EntryHeader.copyHint`; the toast is a live region.
- Tests: `test/app_toast_test.dart` covers the clipboard call, the accent background, the timeout and tap dismissal. `lugatapp` 47 pass, `lugat_core` 217 pass, both analyzers clean.

## Phase 5 step 14: wide dialog samples shrink instead of wrapping (2026-12-05)
- `OttomanScriptsDialog` samples are now a single-line `Text` (`maxLines: 1`, `softWrap: false`) inside `FittedBox(fit: BoxFit.scaleDown)`, so a spelling wider than the dialog gets a smaller font instead of a second line. The style keeps `sampleSize` 56; only the painted scale changes, and short words are not enlarged.
- Test `a wide spelling shrinks instead of wrapping` checks one line, the width fitting the dialog content and the painted width being smaller than the unscaled paragraph width. `lugatapp` 48 pass, analyzer clean.

## Phase 5 step 15: the -dık participle is written with د (2026-12-05)
- User report: `yaptıklarınızdan` showed the participle `tık` as `تک`; it must be `دک` (t = d).
- Cause: `part-dik` listed `تک`/`تق` (and `تیغ`) next to the `د` variants, and `ottomanSuffix` scores only consonants, so `tık` matched `تک` exactly and won.
- Fix: the `ت` variants are gone from `arabicSuffixes`; `part-dik` now has `دک`, `دق`, `دیک`, `دیق` and `دیغ`, `دغ`. Ottoman writes this participle with د even after a voiceless consonant. Arabic-script input written with `ت` no longer strips as `part-dik`.
- `yaptıklarınızdan` now spells `یابدکلرکزدن`. Still open in the same word: `ک` should be `ق` (back vowel) and `کز` should be `ڭز`; the scorer ignores vowels and the final-n rule only applies to the last suffix.
- Test `the -dık participle is written with د, never ت` in `ottoman_form_test.dart`. `lugat_core` 218 pass, `lugatapp` 48 pass, both analyzers clean.

## Compound verbs: noun + auxiliary (2026-12-05)
- User report: `yardım etmek` returned nothing. Reproduced: the query was stripped as one word, so `etmek` became suffixes (`یاردمتیمق`).
- `dictionary_search.dart`: `auxiliaryVerbs` (etmek, eylemek, edilmek, olmak, olunmak, kılmak, buyurmak) matched as stripped forms. `search()` splits a multi-word query, searches the noun alone, and sets `SearchResult.auxiliaryOttoman`; `derivedOttoman` joins the two spellings with a space.
- Order: exact hits of the whole query, then compound results, then stripped multi-word headwords. `search_keys.dart` skips the Latin skeleton strip when the query contains a space.
- Verified: `yardım etmek` → `یاردم ایتمك`, `yardım etti` → `یاردم ایتی`, `kabul etmek` → `قبول ایتمك`, `namaz kılmak` → `نماز قیلمق`, `memnun olmak` → the entry first, `güzel kitap` → no compound.
- Tests: 4 in `ranking_test.dart`. `lugat_core` 224 pass, `lugatapp` 48 pass.
- Open: `ediyorum` → `ایتیورم`; the t/d alternation of etmek before a vowel is not handled.

## Corpus spelling index: CHURRO (2026-12-05)
- `tools/research/fetch_churro.py` → `data/raw/churro/churro_ota.jsonl` (237 rows, 204,248 chars, CC BY 4.0).
- `tools/pipeline/02a_corpus.py` → `data/staging/corpus_forms.jsonl` (497 roots, 1,930 forms) and `corpus_candidates.jsonl` (144 staged headwords, not in the DB).
- Rule: a token is attached only when the analysis has exactly one root and that root appears standalone in the corpus. This removed misattachments such as `قلم → قل`.
- DB: `corpus_forms` 3,270 rows, 757 entries, `arabic_corpus` 1,705 keys. `KeyKind.arabicCorpus` is planned for Arabic queries only.
- `bin/strip.dart` gained `--batch` and `--no-validate`; `bin/entry_keys.dart` takes an optional corpus-forms file.
- Verified: `بزلردن` → biz/bez/büz with derived `بزلردن`.
- Open: the 144 candidates need human review; about half are proper nouns or OCR errors.

## Public-domain dictionary index (2026-12-05)
- `tools/research/fetch_osmanlica_index.py` → `data/raw/osmanlica_index/words.js` (13,152,297 bytes, sha256 `be6b2e13…`).
- `tools/pipeline/02b_osmanlica_index.py` → `data/staging/osmanlica_index.jsonl`, appended to `merged.jsonl` idempotently.
- Sources: Kâmûs-ı Türkî (1899-1900), Kâmûs-ı Osmânî (1889-1890), Kâmûsü'l-A'lâm (1889-1898), Lugat-ı Remzi (1888), İngilizce-Osmanlıca lügat. All public domain.
- 56,319 new entries (21,423 Kâmûs-ı Türkî, 24,196 Lugat-ı Remzi, 10,700 Kâmûs-ı Osmânî); 19,752 pairs skipped as already covered.
- DB 16,763 → 73,082 entries, 733,280 match keys, 45.8 MB. `lugatapp/assets/db/lugat.db` re-bundled and identical.
- `bin/keys.dart` gained `--batch` (one JSON line per input) so dedup runs in one Dart process.
- `04_build_db.py`: `osmanlica_index` added to `PRODUCTION_SOURCES`; `meta.sources` lists all four sources.
- Tests updated for the larger DB: `klm`/`kalem` now have extra skeleton hits, `ktbdn` ranks İktibâd first, `haberleş-` strips to the verb `haberleşmek` (`verb-infinitive` first), `hak` returns Hâk/hak before hakk, `kitabı` is `strippedWeak` behind `Kitâbî`, and `xyzq` now matches, so the no-match test uses `vvvv`.
- `lugat_core` 224 pass, `lugatapp` 48 pass, both analyzers clean, integrity ok, 0 FK violations.

## Phase 5 step 16: Sülüs in the scripts dialog (2026-12-05)
- User asked for a Thuluth (sülüs) font in `OttomanScriptsDialog`, if one exists. The only OFL Thuluth font found is Layla Thuluth (Mohammed Isam, Version 2.0, 2017). Katibeh is a Thuluth-flavoured Naskh and was not used; the other Thuluth fonts are commercial.
- Source archive: `data/raw/fonts/layla-thuluth.zip` (gitignored, sha256 `1c009901…`). Download it from `https://fontlibrary.org/assets/downloads/layla-thuluth/51787362b708714d8a4b97fc9eff3c1d/layla-thuluth.zip`. It has no OFL.txt: the OFL 1.1 text, the copyright and the Reserved Font Names (incl. `LaylaThuluth`) are in name ID 13.
- Defect, measured: U+06CC ی had no init/medi forms, so 8,393 of 72,026 Arabic spellings (11.7%) drew an isolated ی mid-word.
  - The user chose to patch the font. `tools/build_sulus_font.py` (now `tools/build_fonts.py`) maps `farsiyeh` → `yehinitial` / `yehmedial` in the `init` / `medi` lookups. No outline was changed.
  - It renames the font to `Lugat Sulus` (OFL: Reserved Font Name), keeps name ID 0 and appends the change to FONTLOG.
  - Output: `lugatapp/assets/fonts/lugat_sulus/` (`LugatSulus-Regular.ttf`, `OFL.txt`, `FONTLOG.txt`). Reproducible: two runs give sha256 `6885ad4f…`. Afterwards 0 entries draw an unjoined ی.
- ڭ, user decision after the phone test: ڭ was the only visible problem in sülüs (it fell back to Noto Naskh). The user wants it always drawn as a plain kef.
  - The build maps U+06AD to the font's `arabickaf` glyph in the Unicode cmaps, so the isol/init/medi/fina lookups give `kafisolated` / `kafinitial` / `kafmedial` / `arabickaffinal`.
  - The final form is ك, following the word-final kef rule. Initial and medial kaf and keheh have identical outlines.
  - Text, DB, keys and copying keep ڭ. AGENTS.md records the rule.
  - Measured: all 252 entries with ڭ draw it as kaf. Derived forms work too: `قلملرمڭ` ends in `arabickaffinal`.
- Still missing in the font. These fall back to Noto Naskh, in 3,083 entries (3,274 before the ڭ mapping):
  - combining marks: U+0653 maddah (1,216 entries), U+0656 (381), U+0654 (280)
  - letters: ۏ (565), ۊ (402), ۀ (340)
  - ى and ە have no joined forms; ى is joined in 3 entries and ە occurs in 10.
  - There is no GPOS, so harakat are not positioned by anchors.
- App changes:
  - `LugatFonts.thuluthSample = 'LugatSulus'`.
  - `OttomanScriptsDialog.samples` gets `Sülüs · Lugat Sülüs` (debug name `OttomanDialog.thuluth`) as the last sample, so the dialog now shows four samples.
  - pubspec registers the font and its OFL/FONTLOG; `LicenseRegistry` lists `Lugat Sülüs` (OFL, then FONTLOG).
- Rık'a ڭ, user request after the same phone test: Aref Ruqaa's ڭ also fell back to Noto Naskh and looked broken. It now gets the same treatment.
  - The script is renamed `tools/build_fonts.py` and builds both fonts. The shared `_map_kaf_i_nuni` maps U+06AD to the glyph of U+0643, found through the cmap because Aref Ruqaa's glyph names are anonymous. The shared check requires every ڭ test word to shape exactly like the same word with ك.
  - Source: `data/raw/fonts/ArefRuqaa-Regular.ttf` (gitignored). It is byte-identical to `https://github.com/google/fonts/raw/main/ofl/arefruqaa/ArefRuqaa-Regular.ttf` (sha256 `ceb786d8…`, checked 2026-12-05).
  - Output: the same asset path. The family `ArefRuqaa`, the dialog label and saved settings are unchanged.
  - Only name IDs 3 and 5 change (`1.003-lugat1`). The Reserved Font Name is `EURM10`, so the name may stay. A new `aref_ruqaa/FONTLOG.txt` documents the change and is shown on the license page.
  - Reproducible: sha256 `192504ce…`. The Sülüs output did not change in the refactor (`6885ad4f…`).
  - Measured: all 252 ڭ entries shape like their ك version. Entries with a char that falls back to Noto Naskh in Rık'a went from 2,954 to 2,719. The rest is mostly U+200C ZWNJ (2,329, not drawn) and ۊ (402).
- Tests: the dialog tests expect four fonts, and long-pressing Sülüs sets the header font. App 55 pass; lugat_core 231 pass; both analyzers are clean. The integration test is unchanged (`.at(1)` is still Rık'a) and was not re-run.

## Phase 5 step 17: tapping a result tile entry searches it (2026-12-05)
- User request: tapping an entry in a ResultTile searches it. User decision: the Latin spelling as displayed (`kitâb`), else the Arabic spelling; an entry with neither is not tappable.
- `search_screen.dart`: `_SearchScreenState` owns the search bar's `TextEditingController` and the `CustomScrollView`'s `ScrollController`. `_searchEntry` puts the term in the field (cursor at the end), closes the keyboard, searches, and jumps to the top. Each entry block is wrapped in a plain `InkWell`; the `Kaynaklar` tile inside keeps its own tap.
- Tests: two new widget tests (Latin, Arabic fallback, no-spelling entry, `Kaynaklar` does not search).
- Real-font test fix (user request): after the Flutter 3.50.2 update (uncommitted `pubspec.lock`), 6 tests in `entry_header_test` and `ottoman_scripts_dialog_test` failed with "An animation is still running even after the widget tree was disposed". Cause: `FontLoader.load` makes the engine send a system-fonts message, whose handler schedules a relayout frame callback after the test's last pump. `test/support/fonts.dart` `loadAppFonts` now loads once per isolate (memoized) and is called from `setUpAll` in the three test files that use it. Checked: with fonts not loaded, the baseline test fails, so the real fonts are in use.
- App 57 pass; `flutter analyze` reports only 22 `deprecated_member_use` infos (`material.dart` → `material_ui`, new in Flutter 3.50). lugat_core 231 pass, analyzer clean.
- Android build fix (user report, 2026-12-05): Flutter 3.50.2 refused AGP 9.1.0 (minimum 9.1.1) and warned about Gradle 9.3.1 (minimum 9.5.0 soon). `android/settings.gradle.kts` now uses AGP 9.3.1 and Kotlin 2.4.20, and the wrapper uses Gradle 9.5.0, the versions of the SDK's own template (`flutter_tools/lib/src/android/gradle_utils.dart`). `flutter build apk --debug` succeeds under the 3 GB cap (166 s).
- Waiting for the user's phone test.

## Phase 5 step 18: the empty-screen prompt rotates (2026-12-06)
- User request: while the field is empty, the prompt changes every 5 s with a fade, in this order: `Kelime ara (kalem, klm, قلم)`, `Kelimenin Osmanlıca imlâsını öğrenin`, `Kök hecelerle aratma yapabilirsiniz (klm, mlk, ktab)`, `Osmanlıca yazın, Latin sonucu görün`, `Eklerle beraber yazabilirsiniz (kalem-ler-im)`, `Hızlı, ücretsiz, çevrimdışı`; after the last it wraps to the first.
- `search_screen.dart`: `SearchScreen.prompts` (first is `SearchScreen.prompt`), `promptInterval` (5 s), `promptFade` (500 ms). `_RotatingPrompt` runs a `Timer.periodic` and cross-fades with an `AnimatedSwitcher` (children stacked centered). It exists only while the field is empty, so clearing the field starts again at `Kelime ara…`.
- Test: one new widget test (order, wrap-around, typing hides, clearing restarts). The test uses `pumpAndSettle` after each interval: with counted pumps the outgoing text stayed in the tree at opacity 0.
- App 66 pass; analyze only the 22 pre-existing `material.dart` infos; lugat_core 231 pass, analyzer clean. Waiting for the user's phone test.
- Line breaks (user request, 2026-12-06): the three prompts with an example in parentheses break the line before `(` (`'Kelime ara\n(kalem, klm, قلم)'` and the same for the `ktab` and `kalem-ler-im` prompts).
- Search bar limit (user request, 2026-12-06): `LugatSearchBar.maxLength` = 100 via `LengthLimitingTextInputFormatter` (no visible counter; longer typed or pasted text is cut). Text set by `_searchEntry` bypasses formatters, but entries are far shorter. New test in `search_bar_test`; app 67 pass.
- Sequential fade (user request, 2026-12-06): the old prompt fades out completely before the next fades in; they are never visible together. `AnimatedSwitcher` duration is `promptFade * 2` (1 s) with `switchInCurve` and `switchOutCurve` both `Interval(0.5, 1)`: the incoming child stays at opacity 0 for the first half, and the outgoing child (its controller runs in reverse) is at 0 for the second half. `promptFade` now means the length of each fade (500 ms out, then 500 ms in).
- Tests: a new widget test reads the `FadeTransition` opacities mid-change (old > 0 and new = 0 in the first half; old = 0 and new > 0 in the second). The rotation test now advances the fake clock to each timer tick (`start + promptInterval * i`) before `pumpAndSettle`: with the 1 s transition, `pump(interval)` + `pumpAndSettle` drifted 1 s per round and a timer tick fell inside a settle. A fixed `pump(transition)` does not finish the switch either, because the ticker starts one frame after the timer fires. App 68 pass; analyze shows the same 22 `material.dart` infos as before; lugat_core 231 pass, analyzer clean. Waiting for the user's phone test.

## Phase 5 step 19: Latin form of an inflected Ottoman query (2026-12-06)
- User report: an inflected Ottoman query (`كتابلرمدن`) showed Arabic script on both sides of the header, because `EntryHeader.Latin` showed the query as typed.
- Now `EntryHeader.Latin` shows the root's Latin spelling plus the Latin form of each stripped suffix: `kitâblarımdan`. Latin queries are unchanged (query as typed).
- User decisions: the root keeps its source spelling and suffixes follow its written final letter (`كتابدن` → `kitâbdan`, not `kitaptan`). If a suffix has no Latin counterpart (`conv-dikce`, `singular-restore`) or the root has no Latin spelling, the Latin side shows the root's Latin spelling.
- Code:
  - `lugat_core` `latin_form.dart` `latinInflectedForm`: the mirror of `ottomanInflectedForm`.
  - `realizeLatinSuffix` in `latin_suffix_stripper.dart`.
  - `SearchResult.derivedLatin` and `auxiliaryLatin` (for compounds: `یاردم ایتدی` → `yardım etti`).
  - `ResultView.derivedLatin` and `EntryHeaderData.fromResult`.
  - `bin/search.dart` prints `/ <derivedLatin>`.
- Template choice:
  - Person endings are short after past/conditional.
  - `غ` selects the ğ template.
  - A written ا/ه selects A and و/ی selects I (aorist `ار` → ar, `ور`/`یر` → ır/ur).
  - Otherwise the best consonant match wins.
  - A copula or `ile` written with `ای` becomes a separate word (`kitâb idi`).
  - The progressive drops a final vowel (`bekliyor`).
  - `softening-reversal` softens the Latin stem (`ایدیور` → `ediyor`).
  - A pronominal-n case without a written possessive gets the poss3 vowel (`لرندن` → `kitâblarından`).
- Checked on the real DB: kitâbdan, kalemden, yazıyor, yazmıyor, yazdım, yazarım, okunur, okudukları, kitâblığı, kitâblardır.
- Known limit: harmony exceptions (`saat`, `hâl`) get back-vowel suffixes.
- Tests: lugat_core 245 pass (new `latin_form_test.dart`, 3 real-DB tests in `ranking_test.dart`); app 71 pass. The user confirmed on the phone that it works (2026-12-06).

## Çeviri: sentence transliteration (2026-12-06, user request)
- What it does:
  - A sentence with Arabic-script letters is written in Latin, any other in Ottoman. Spelling only, never meanings.
  - Words are runs of letters and marks, with inner `'`, `-` and ZWNJ. Separators are kept; `, ; ?` ⇄ `، ؛ ؟`.
- Core: `lugat_core` `lib/src/sentence_transliteration.dart`.
  - `SentenceTransliterator(DictionarySearch).transliterate(sentence)` gives `SentenceTransliteration(toOttoman, tokens)`.
  - Each `TransliteratedToken` has `source`, `isWord`, `options` (best first) and `readings`.
  - `spell(word, toOttoman:)` gives `SpellingOption(text, result, reading)`.
- How a word is spelled:
  - Each word is searched alone (no compound path). Only `exactSpelling`, `exactNormalized`, `stripped` and `strippedWeak` hits are used; skeleton hits are never used because they guess vowels.
  - To Ottoman: `primary.arabic`, or `ottomanInflectedForm` for a stripped hit.
  - To Latin: `primary.latinDisplay`, or `latinInflectedForm`. The `derivedLatin` fallback to the bare root is NOT used, because it loses suffixes.
  - A hit that cannot be spelled is dropped. A word without spellings keeps its source text (`found` false).
  - A Latin word with an izafet hyphen (`edebiyat-ı`) is not spelled yet and is marked unknown.
  - Ranking re-rank, sentences only: hits with Turkish senses come first (`كتابى` → `kitâbı` before `Kitâbî`).
  - Options are deduplicated with ک/ك and ى/ی folded; at most 6 per word.
- CLI: `fvm dart run bin/translit.dart "<sentence>"` prints the result and each word's options with readings.
- Eval: `fvm dart run tool/translit_eval.dart [--churro] ../../data/raw/ud_ota_boun/*.conllu`.
  - It uses BOUN only, because DUDU has no Arabic. It strips the stray `TokenRange=` prefix from the Arabic column, and izafet words are skipped in the Ottoman → Latin direction.
  - It reports found / first right / right among options, and mismatches grouped by rules.
- App:
  - `lib/ui/translate_screen.dart` (`TranslateScreen`), opened from `SearchScreen(translator:)`; `main.dart` passes the dictionary.
  - `SentenceTranslator` interface with `SentenceView` and `WordView` (`readings`, `readingOf`), implemented by `SqliteDictionary`; display strings go through `ottomanDisplay`.
  - `LugatSearchBar` gained `inputLimit`, `maxLines`, `hintText` and `buttonSemantics`. The Çeviri bar takes 500 characters and 4 lines.
  - Live updates use a 300 ms debounce.
  - Notes under the result explain the underline and the red words.
  - Long press copies the result and shows a toast (`Çeviri kopyalandı`).
  - DebugTags: `AppBar.translate`, `TranslatePrompt`, `TranslateOutput`, `TranslateNotes`, `TranslateOptions`, `TranslateOptions.reading`.
- Color (user, 2026-12-06): the result is in `primary`, the same as `accent` in light mode. `accent` #4B3621 is unreadable on dark #2B2C2E (about 1.4:1). The underline and the sheet's check mark are `primary` too. Unknown words are `error`.
- Readings (user, 2026-12-06):
  - Every Ottoman option in the sheet shows its Latin reading; Latin options have none.
  - `latinReading(rootLatin, candidate, {typed})` in `latin_form.dart`: the root's source spelling, then the suffixes as typed.
  - The stripper's root repairs are undone: verb stem, `vowel-drop-reinsert` (ağzı), `geminate-reduction` (hakkı), `softening-reversal`, `buffer-y-root`, apostrophe. The progressive narrows a final vowel (bekliyor).
  - The voicing key hides softening (git/gid, ağaç/ağac), so a softened final consonant is taken from the typed word (`gidiyor`, `ağacı`). Hardening is never taken: `kitapı` still reads `kitâbı`.
  - `singular-restore` gives no reading.
- Performance: transliteration runs on the UI thread; fast on desktop. If a long sentence stutters on the phone, move it to a background worker.
- Tests: `sentence_transliteration_test.dart`; `translate_screen_test.dart`; `integration_test/translate_test.dart` (Linux desktop, bundled DB) passes. The project notes say no phone runs and no PNG screenshots, so the screen was checked by the integration test.

## Çeviri: Arabic article constructions (2026-12-06, user request, step 1 of 4)
- User: Çeviri must handle Arabic grammar, e.g. `Sahibü'l-Hayrât ve'l-hasenât.`, Ottoman ⇄ Latin. Plan: `/home/batug/.claude/plans/memory-bank-the-translation-m-atomic-kahan-of-808484a5-2be8-4768-9b09-bd66c93d2592.md`.
- User decisions: the connecting vowel follows vowel harmony (back → u, front → ü; the DB's 393 apostrophe compounds split about 50/50, so it is a convention). Scope: Arabic article (step 1), Persian izafet (2), Persian conjunction ü/u (3), Arabic tenvin -en (4), one step at a time.
- Step 1 done: `lib/src/arabic_article.dart` (`parseLatinArticle`, `parseArabicArticle`, `latinArticleForm`, `latinConnective`, `ottomanArticle`), wired in `SentenceTransliterator` (`_toOttomanWord`, `_toLatinWord`, `_joinArticles`). `ottoman_form.dart` `_isBack` became public `latinLastVowelBack`.
- Results (real DB): `Sahibü'l-Hayrât ve'l-hasenât.` → `صاحب الخيرات والحسنات.` and back → `sahibü'l-Hayrât ve'l-hasenât.`; `fi'l-hakika` → `فی الحقيقه`; `دار السلام` → `dârüsselam` (DB headword, `Dâru's-Selâm` second).
- Ranking change (needed: `hayrât` gave `حيرتات` = hayret + Arabic plural first): a stripped hit with a foreign suffix now ranks after exact hits. Eval: BOUN test L→O 63.9 → 64.0% first right, O→L 58.1 → 58.5%; train 63.4 → 63.4%, 60.2 → 60.8%. Plain exact-first scored higher (test 66.0% / 61.8%, train 65.5% / 64.1%) but put `Kitâbî` (no senses) before `kitâbı` for `كتابى`; offered to the user, not applied at first; applied later the same day by user decision (see the izafet section).
- Limits: fused spellings (`sahibülhayrat`) are split only if the DB has them. `نور الدين` → `nur âledin`: the whole word has stripped readings (âlet + -in), so it is not linked and `ed-din` is only an option. Turkish `el` inflections stay first by design.
- Tests: lugat_core 289 pass (13 new article tests, 3 real-DB); app 86 pass (real-DB construction, split tokens join and stay choosable).
- User rule (2026-12-06): a vav written on its own (`و`) is the Turkish conjunction `ve`. `spell()` moves the `ve` option first for a lone `و` (Ottoman → Latin); `vav` and `u` stay as alternatives. Before: `كتاب و قلم` → `kitâb vav gûlum`. Eval BOUN test O→L 58.5 → 60.7% first right. `و الحسنات` written apart still reads `ve'l-hasenât`.
- Confirmed working on the phone by the user (2026-12-06).

## Çeviri: Persian izafet (2026-12-06, step 2 of 4)
- Step 1 (Arabic article + lone vav = ve) confirmed working on the phone by the user (2026-12-06).
- User decisions, from UD BOUN counts (280 izafet tokens):
  - Latin is two-way: `-ı`/`-i` by the last vowel after a consonant (104/106, `-u` once); `-i` after a silent h (56 of 58: `nokta-i`, `saha-i`); `-yı`/`-yi` after ا/و (`ma'nâ-yı`).
  - Ottoman: after a consonant nothing is written; a silent ه stays unchanged first (BOUN 51 of 57), `ۀ` second (the DB's compounds use ۀ, 383 entries); after ا/و a ی is added; a final ی read â becomes `ای` (`معنی` → `معنای`, BOUN `معناى`).
  - Ottoman → Latin: an izafet after a consonant is invisible and never added (`ادبیات جدیده` → `edebiyât cedîde`). Only written ones are read: `ۀ`/`هٔ` (izafet first) and final ی after ا/و (after any exact hit of the whole word: `سرای` → serây).
- Code: `lib/src/izafet.dart` (`parseLatinIzafet`, `ottomanIzafetForms`, `arabicIzafetHead`, `izafetMarked`, `latinIzafetForm`); `SentenceTransliterator.spell()` handles izafet in both directions (the old "izafet not guessed" early return is gone). The head is spelled from exact hits only (`_spellWord(exactOnly:)`), else any hit: `nâme` has `nâm`+`-e` before the exact `Nâme` with the same spelling.
- Eval BOUN test, Latin → Ottoman: found 92.4 → 96.2%, first right 64.0 → 67.4%, among options 76.5 → 80.2% (train first right 63.4 → 65.8%). Ottoman → Latin 60.8% (izafet tokens are skipped there).
- Not handled: a separate hamza token (`نقطه ء`, 6 in BOUN).
- User phone report (2026-12-06): `نامه همایون` gave `nâma hümâyûn`: `nâm` + dative `-a` (sensed) outranked the exact `Nâme` (no senses), and the izafet is unwritten on an unchanged ه.
  - User decision: exact hits first. Tiers are now exact+senses, exact, stripped Turkish+senses, stripped foreign+senses, rest. Eval BOUN test: L→O first right 67.4 → 69.4%, O→L 60.8 → 64.1%; train 65.8 → 68.0%, 63.3 → 66.6%. Accepted cost: `كتابى` → `Kitâbî` first, `kitâbı` second; `Kitabı` → `كتابی` (same look as کتابی). Tests that pinned kitâbı were updated.
  - Only demoting `strippedWeak` was also measured (test L→O 68.2%, O→L 60.8%) and dropped: it also gave Kitâbî and gained less.
  - User decision: an unwritten izafet on ه/ة is offered as the last option only (`Nâme-i`), for a word with an exact hit followed by another word. BOUN: only 44 of 1,298 ه-final words carry an izafet.
- Tests: lugat_core 299 pass; app 86 pass. Waiting for the user's phone test.

## Ottoman suffix spellings measured on UD BOUN (2026-12-06, user approved all six)
- Evidence: counts from BOUN train + test (`/tmp/.../evidence.py`, not kept). The tables were built for stripping, not generating, so ties used to pick the first listed variant.
- Fixes in `ottoman_form.dart`:
  1. `_dRules` (loc, abl, past, cop-past, cop3, part-dik) take د also after a voiceless consonant (about 160 to 3; `-DIr` 26 to 0): `باشده`, `طوپراقدن`, `طوتدی`.
  2. Past/cop-past before a short personal ending uses the `needsOuter` variant `د` (35 to 1): `اوقودم`, `براقمشدم`. Personal endings after past/cop-past/cond use only the short set (`okudun` → `اوقودڭ`, was `اوقودیسینڭ`).
  3. Progressive: `ویور` after u/ü, `یور` otherwise.
  4. k/ğ by vowel harmony. ğ and غ count as k in consonant scoring; a harmony point picks ق (back k), غ (back ğ), or ک (front).
     - `-DIk` before a suffix is `دیغ`/`دیک` (44 to 0).
     - The gerund is `هرق`/`هرک`.
     - A noun root whose k softens before a vowel is written with غ (`یازمغه`).
     - The infinitive before a vowel is `مغ` after a back vowel.
  5. `-(y)An`: back `ان`/`یان`, front `ن`/`ین` (292 to 5).
  6. Pronominal n after the 3rd-person possessive (`buffer-n`):
     - The case becomes its `-n` variant.
     - poss3sg is unwritten after a consonant (about 280 to 36), or `س` after a vowel (about 104 to 4).
     - poss3pl stays `لری` before acc/dat and becomes `لر` before loc/abl.
     - Examples: `طرفنده`, `لقمهسنی`, `شعرلرینی`, `یاناقلرنده`.
- `ottomanSuffix` gained `outer`, `shortPerson` and `back`. `_finalNunSuffix` became `_finalNun(written, preceding)`.
- Three old tests encoded conventions the corpus contradicts, and were changed: `ten` → `دن` (was `تن`), `te` → `ده` (was `ته`), `tık` → `دق` (was `دک`).
- Eval, BOUN test split, Latin → Ottoman: first right 57.0% → 63.9%, right among options 67.6% → 76.5% (train split 56.8% → 63.4%). Ottoman → Latin is unchanged (58.1% first / 78.8% any), as expected.
- Frequency (user decision): none. CHURRO `corpus_forms` re-rank made Ottoman → Latin worse (55.0% → 54.3% right first), because its counts are copied to every homograph (بورا = bura = bora).
- Remaining top errors:
  - root spelling ranked second (about 240);
  - the accusative after a vowel loses a `ی` (`منظرهی`);
  - the `etmek` stem `ایت` before a vowel (treebank `اید`);
  - the Ottoman → Latin root ranking (`اول` → ol before evvel, `ايله` → eyle before ile).

## Search: a word cut off inside a suffix waits (2026-12-06, user request)
- User: while a suffix is being typed (`yapd`), do not say `bulunamadı`; show `yapd-`. Say `bulunamadı` only when no suffix can finish the word, or for nonsense.
- `LatinSuffixStripper.completion(word)` and `ArabicSuffixStripper.completion(word)` work the same way:
  - Every tail of 1–5 letters is completed with every suffix surface that starts with it.
  - The completed word must strip with `analyze` (same slot order and harmony), and its outermost suffix must hold every added letter and at least one typed letter.
  - Completed words are deduplicated. The check that the surface itself is the last suffix was dropped, because `gidiyor` strips `iyor`, not `yor`.
- `QueryPlanner.completion(query)` handles one word only; `DictionarySearch.awaitsSuffix(query)` wraps it.
- App:
  - `Dictionary.awaitsSuffix`, implemented by `SqliteDictionary`. The test fakes return false.
  - `SearchScreen` sets `_awaitingSuffix` only when results are empty.
  - `EntryHeaderData.awaitingSuffix(query)` shows the query + `-` (an RLM after it for Arabic, so the hyphen sits at the left) and the meta `Ek bekleniyor` (`awaitingSuffixMeta`, wording accepted by the user), with no message. DebugTag `EntryHeader · awaitingSuffix`.
- Real DB:

  | Result | Queries |
  |---|---|
  | waits | yapd, yapdıkl, kitapl, kitaplarımd, bırakmışt, gidiyo, kalemlerimizdenmi, یاپد, یاپیو, كتابلرمد |
  | not found | yapdx, kalemx, kitapx, yapdddd, qwerty, asdfgh |

  The check takes 1–40 ms.
- Known effect: a 2-letter root makes more strings wait (`abc` waits because of `âb` + `-cı`); it is a real possibility under the rules.
- Tests: `suffix_completion_test.dart`, `dictionary_test.dart` (real DB), `search_screen_test.dart`, `entry_header_test.dart`.

## Play preparation: name, package id, icons, store listing (2026-12-05)
- Display name `Lügât`: Android `android:label`, `MaterialApp.title` (recents), iOS `CFBundleDisplayName`/`CFBundleName`, Linux window titles. pubspec `name: lugatapp` stays (a Dart package name cannot contain ü/â and renaming breaks `package:lugatapp/` imports); pubspec `description` is `Lügât: çevrimdışı Osmanlı Türkçesi sözlüğü.` App bar stays `LÜGÂT`; the license page shows `LÜGÂT` too (2026-12-06, below); the splash shows the logo above `LÜGÂT`.
- Package id `com.example.lugatapp` → `com.gencoproducts.lugatapp` (user choice; Play rejects `com.example`, and the id is final after the first upload): Android `namespace`/`applicationId`, `MainActivity.kt` moved to `kotlin/com/gencoproducts/lugatapp/`, iOS `PRODUCT_BUNDLE_IDENTIFIER` (Runner, RunnerTests), Linux `APPLICATION_ID`. On the phone it installs as a new app: the old one must be uninstalled; settings reset.
- Icons from `lugatapp/assets/app_logo.jpeg` (user-supplied, 1024², not a runtime asset) via `tools/build_icons.py` (Pillow, idempotent, RGB PNG without metadata):
  - Android legacy `mipmap-*/ic_launcher.png` (48 dp); adaptive `mipmap-anydpi-v26/ic_launcher.xml` with `mipmap-*/ic_launcher_foreground.png` (108 dp canvas, logo 80 dp centered, rest filled with the background) and `values/ic_launcher_background.xml` (`#2A2E30`, mean of the logo's corners). No monochrome (themed) layer.
  - iOS `AppIcon.appiconset` PNGs at the sizes in its `Contents.json`.
  - Play store icon `lugatapp/android/fastlane/metadata/android/images/icon.png` (512², 101,076 B).
- Store listing in fastlane layout `lugatapp/android/fastlane/metadata/android/{tr-TR,en-US}/{title,short_description,full_description}.txt` (user chose tr + en). Measured chars: tr 24/75/1854, en 25/70/1828 (limits 30/80/4000). No superlatives, price, emoji or keyword lists. Counts are rounded down from the DB (72,212 entries → "70.000'den fazla"; 11,850 entries with Turkish glosses → "11.000'den fazla", of which 3,479 only from `en-pivot`); it states that mapped meanings are unverified and derived spellings are rule-based. The example queries (kitaplarımızdan, yazdım, klm, قلم, yardım etmek) were checked with `bin/search.dart`. Update the numbers if the DB changes.
- Checks: `fvm flutter test` 57 pass; `fvm flutter analyze` 22 infos, all pre-existing `material.dart` deprecations (same count before the change); lugat_core analyze clean, 231 pass; `fvm flutter build apk --debug` builds. The APK's package/label/icon were not inspected; the phone test is pending.
- Logo replaced and splash logo added (2026-12-05, user request):
  - Source is now `lugatapp/assets/app_logo_duz.png` (1024² RGB, flat background `#2A2E2F`, circle 682 px centered). `app_logo.jpeg` is no longer used (both files are committed in `91068f5`). All launcher, iOS and Play icons regenerated; adaptive background `#2A2E2F`.
  - Splash (user choices: logo above the LÜGÂT title; only the circle): `build_icons.py` finds the circle on the middle row/column, cuts it out with an antialiased mask (4× supersampled, radius ×0.995 against edge fringe) and writes `drawable-*dpi/splash_logo.png` (120 dp, RGBA). It also writes `drawable/launch_background_{light,dark}.xml`: logo with `android:bottom`, title with `android:top`, gap 20 dp, the group centered; offsets read from the title height in `splash_title_light.xml`, so run `tools/splash_title.py` first if the title changes.
  - Checked: 35 output files identical across two runs; logo edge clean on both splash backgrounds; `fvm flutter build apk --debug` builds; app 57 tests pass. Android 12+ draws its own system splash with the launcher icon; the phone (Android 9) uses these layer-lists. Phone test pending.
- Still missing for Play: 1024×500 feature graphic, screenshots, privacy policy URL, Data safety form, release signing key (release still signs with the debug key), AAB build.

## Left to build
- Phase 5: MatchCard ("öneriler" cards for the other results), overall layout polish, then the license/sources screen design. The hamburger drawer is no longer needed for the theme (the Dark mode switch replaced it); ask the user whether a drawer is still wanted.
- Remove or hide the Debug mode switch before release.
- Website `lugat-site/` (licenses + privacy, TR/EN) built 2026-12-06 (`tools/build_site_assets.py`); hosted at https://lugathome.pages.dev. The web app is served at `/app/` from the gitignored `lugat-site/app/` (`tools/build_site_app.py`, 2026-12-06; deployed in `5d847bd2`). The in-app license page now shows only the name, version, Powered by Flutter and the site link (url_launcher) (2026-12-06).
- Play release: 1024×500 feature graphic, screenshots, privacy policy URL, Data safety form, release signing key (release still signs with the debug key), AAB build.
- Phase 6: performance, APK size, release docs.
- Çeviri grammar steps 3 (Persian conjunction ü/u ⇄ و, `ve` stays first) and 4 (Arabic tenvin -en; ask about writing ً).

## Known issues / limits
- The DB now holds 72,212 entries (73,082 before the broken-spelling cleanup); 11,850 have Turkish glosses (3,479 of them only `en-pivot`), the rest are spelling-only, mostly index headwords. `kalem` exists since the index (#8480, no senses); `kitap` and `hak` still resolve through voicing/skeleton to `kitâb` and `hakk`.
- 186 entries lack Arabic script. 37 Arabic fills from English Wiktionary await human verification.
- Remaining corpus misses:
  - Arabic broken plurals (küffâr → kâfir).
  - Plene/defective spelling variants (شمدی / شیمدی). Skeleton search covers these.
  - Treebank noise.
  - Words with more than 15 suffixes (the limit is the suffix count of the longest Turkish word).
  - `-cesine` is not in the suffix table (not attested in the UD BOUN treebank), so `…denmişcesine` still returns nothing.
  - Passive -n after vowel stems (`yuvarlandı`), excluded on purpose.
- Stripper does not handle Persian prefixes (bî-, nâ-), the Arabic article el-/'l-, `sabahki`, or `benimki`. (The Çeviri screen handles the article and the izafet on its own; the search screen does not.)
- Çeviri limits: fused article spellings (`sahibülhayrat`) only via DB headwords; `نور الدين` → `nur âledin` (whole-word stripped readings block linking); a separate hamza token (`نقطه ء`) is not read as izafet; an izafet after a consonant is never added in Ottoman → Latin.
- Persian suffixes -nâk, -zâde, -vâr, -bâz, -keş, -perest, -şinâs were added from memory (unverified).
- Missing roots can yield wrong but grammatical parses (`قلمدن` → `قل` + م + دن because `قلم` is absent).
- Source data error: entry `م` is transliterated `lam`. Needs human verification.

## Decision log
- Code language English, UI Turkish; sqlite3 without drift; both skeleton variants stored.
- 2026-12-06, Çeviri (user): spelling only; app-bar entry point; best spelling + tap for others; unknown words kept and marked, never guessed; current style; no frequency signal; six UD BOUN suffix fixes approved; result in `primary` (not `accent`, unreadable in dark mode); Ottoman options show Latin readings.
- 2026-12-06, search (user): a query cut off inside a suffix shows `<query>-` / `Ek bekleniyor` instead of `Kayıt bulunamadı`.
- 2026-12-06, commit `3b67766` was made on a branch and fast-forwarded to `main` at the user's request (not pushed).
- p/b, t/d were originally not merged. Revised 2026-12-05:
  - merged at syllable ends in `latinVoicingKey`
  - merged everywhere in the Latin lean skeleton (b/p, d/t, g/k)
  - Arabic lean merges پ/ب, چ/ج
- HF dataset is prototype-only; English glosses are a hidden index only.
- 2026-12-05:
  - Arabic single-letter participle ن kept (user confirmed).
  - The 37 English-Wiktionary Arabic fills are included in the key sets and counted separately.
  - Key export stays in Dart; the DB build stays in Python.
  - `ş` and `s` are never the same (user rule): the `ş`→`s` fold was removed from `latinSkeleton` and `_latinShapeFolds`, and the DB keys were rebuilt.
  - `maxSuffixes` is 15 in both strippers, the suffix count of `muvaffakiyetsizleştiricileştireveremeyeceklerimizdenmişcesine` (user rule).
  - Verb derivation uses the stem without the infinitive (user rule): `bırakıyor` → `براقیور`.
  - A word-final genitive/personal n is written with kaf-ı nuni ڭ (user rule).
  - `-lAş` is a derivational suffix that derives a verb: it sets `verbal`, not `nominal`.
  - The infinitive is always written with the kaf that matches its vowel (user rule): `-mak` → `مق`, `-mek` → `مك`. `ottomanSuffix('inf', …)` picks it from the last vowel instead of the table order, so `yapıştırmak` → `یاپیشتیرمق`.
- Ranking (user confirmed 2026-12-05):
  - Groups, in order: (1) exact spelling (latin_accent / arabic_strict); (2) exact normalized (voicing, ascii, loose, root); (3) stripped, in stripper order; (4) full skeleton, written like the query; (5) lean skeleton, written like the query in lean terms, used only when groups 1–4 are empty.
  - Revised 2026-12-05 (user): skeleton hits must be written like the query (see "Search: only words written like the query"). The old "full skeleton, other vowels" group and the vowel-initial tie-break are gone.
  - Within a group, closest shape first (option B): length difference to the query key; then entries with a Turkish meaning before EN-only; then non-form-of; then more senses; then id.
  - Entries with the same latin_display and the same arabic_loose key merge into one result, with senses combined and word class shown per group.
  - Stripped hits whose suffixes total one letter rank below skeleton hits when the query has an exact hit (e.g. قلم → gûl).
  - Cap at 50 results. No frequency signal (none legally usable).
  - Follow-up, not decided: a degemination key so hak → hakk is an exact-normalized match.
- 2026-12-05, public-domain index: `osmanlica.github.io` `words.js` (Kâmûs-ı Türkî 1899, Kâmûs-ı Osmânî 1889, Kâmûsü'l-A'lâm, Lugat-ı Remzi 1888) added via `02b_osmanlica_index.py`; 56.319 new headwords, DB 16.763 → 73.082. No meanings (`index_headword`, `no_turkish_meaning`, `needs_human_verification`). Dedup uses `bin/keys.dart --batch`. Rejected: `osmanlica-imla` (no license), `0xdolan` (scraped), Kaggle luggat dumps, apertium-ota (GPL). Open: Anadil Kaggle listing says CC BY 4.0 while the site says all rights reserved.
- 2026-12-05, compound verbs: `DictionarySearch.search` reads `<noun> <aux>` (aux ∈ `auxiliaryVerbs`: etmek, eylemek, edilmek, olmak, olunmak, kılmak, buyurmak, matched as stripped forms) as a compound. Order: exact hits of the whole query, then compound results (`auxiliaryOttoman`, `derivedOttoman` = noun spelling + space + aux spelling), then stripped multi-word headwords. Latin skeleton strip is skipped for queries with spaces. Open: `ediyorum` is spelled `ایتیورم` (t/d alternation of etmek not handled).
- 2026-12-05, corpus index:
  - CHURRO Ottoman subset (CC BY 4.0) is the only new source that passed the license check; see `docs/sources.md` §12.
  - `corpus_forms` + `arabic_corpus` keys link attested spellings to roots: 1.705 keys, 757 entries, 3.270 rows.
  - 144 staged headwords in `data/staging/corpus_candidates.jsonl` are not in the DB; they need human review.
- 2026-12-05, meanings for EN-only entries (`docs/sources.md` §13):
  - App: entries without senses show no meaning line at all (user decision; "Türkçe anlam yok" and the short-lived `Kaynak:` line are gone).
  - `tools/research/fetch_wikt_translations.py` → `data/raw/wikt_pivot/` (en→tr 28.997 rows, tr→en 15.515 rows). `tools/pipeline/02c_en_pivot.py` (strict rule, idempotent) runs after 02/02a/02b: 3.479 entries got 4.283 Turkish senses, 1.139 form-of entries got `bkz.` senses, 3.813 unchanged.
  - Mapped senses carry tag `en-pivot` and `needs_human_verification`; the app adds `Vikisözlük çevirisinden eşlendi, doğrulanmadı`. They do not count in ranking (`SqliteDictionaryIndex` sense count skips `en-pivot`).
  - DB: 47.755.264 B, 16.494 senses, 60.132 entries without Turkish meaning. Tests: lugat_core 224, app 53 pass.
- 2026-12-05, word-final kef: `ottomanDisplay` in lugat_core shows a word-final keheh as ك (106 entries, e.g. semek سمک → سمك); applied in the app's data layer. Tests: lugat_core 230, app 53 pass.
- 2026-12-05, broken Arabic spellings (user report: `kelime` listed `كلمh`, shown as "h لمه"):
  - Cause: the osmanlica index writes 890 Arabic keys with a stray Latin letter or a digit next to letters (`كلمh` kelime, `بوw` boğ, `استغاث١`). The letters are no fixed code (`w` = ع or غ, `c` = ج or چ), so the rows are dropped, not repaired.
  - Same class elsewhere: 3 tr.wiktionary headwords (`بiنهوا`, `بiر گûنا`, `اندازه cm`; dropped by user decision; bînevâ `بينوا` and Endâze `اندازه` remain), 1 vocalized form (`ذنب` → `plural veya ذنوب`), 4 English `bkz.` targets in 02c (`ـی`, `ٔ`, `اركك` lose their sense; `سل` keeps `سیل`, drops `flood`).
  - Rule `is_broken_arabic` / `is_arabic_target` / `broken_arabic_fields` in `tools/pipeline/lugat_db.py`, used by 01, 02b, 02c; `04_build_db.py` asserts no broken field is left.
  - Kept as the source writes them: `،` variant lists (607), 3 `.`-separated pairs, `◌ِ` izafet entries, numerals `٤ ٥ ٦`.
  - Rebuilt 01 → 05: 72,212 entries (−870), 724,595 match keys, 16,488 senses, 47,243,264 B. `merged.jsonl` diff contains only these changes; row order kept, so only IDs after the dropped rows shift. Tests: lugat_core 230, app 55 pass (new: `kelime` → `كلمه`, no Latin in spellings; `sel` → `bkz. سیل`).
- 2026-12-05, `manyak` (user asked to verify its Ottoman spelling):
  - No source in the repo has `manyak`: not in tr/en Wiktionary Ottoman, not in the osmanlica index (closest: `مانيا` manya, Kâmûs-ı Türkî), and the archive.org Kâmûs-ı Türkî OCR has no Arabic text. Zemberek and the tr.wiktionary Turkish dump list it only as modern Turkish.
  - The app showed `امنيهکه`: the Latin skeleton stripper read `manyak` as `mny` (Ümniye `امنيه`) + `-k`, ignoring the query's vowels. Same cause as the open `mahser` → `mahsus` / `مخصوصور` item.
  - Fix: `QueryPlanner` runs `stripSkeleton` only for consonant-only queries (no vowel in `latinAccentKey`, no space), as its docs said. `manyak` → 0 results; `mahser` → Mahser, Mahşer only; `ktbmdn`, `klm` and inflected queries unchanged. New test in `ranking_test.dart`. Tests: lugat_core 231, app 55 pass.
  - No spelling for `manyak` was added: none is attested and AGENTS.md forbids spellings from model memory.
- 2026-12-05, title renamed `LÜGAT` → `LÜGÂT` (user): `SearchScreen.title`, the app bar test name, `tools/splash_title.py` `TITLE`; splash drawables regenerated (128.5 × 39.2 dp, was 38.2 dp tall). The window title `Lügat` (`main.dart`) and the Android label `lugatapp` are unchanged.
- 2026-12-05, Play preparation: display name `Lügât`, package id `com.gencoproducts.lugatapp`, launcher icons from `app_logo.jpeg` (`tools/build_icons.py`), tr/en store listing in `lugatapp/android/fastlane/metadata/android/`. Details in the section above.
- 2026-12-05, logo source → `app_logo_duz.png`; splash shows the logo's circle above LÜGÂT (`tools/build_icons.py`).
- 2026-12-06, license page name (user): `LicensePage` shows `Lügât` (`LicensesScreen.applicationName`, now `LÜGÂT`) in the app bar title's style: primary color, w700 with `wght` 700. Done by wrapping `LicensePage` in a `Theme` whose `headlineSmall` carries that style (the page draws the name with `headlineSmall`; size unchanged). On 2026-12-06 the user also asked for the text `LÜGÂT` (was `Lügât`); it is a literal in `licenses_screen.dart` because `search_screen.dart` already imports that file. New test for both themes; app 59 tests pass.
- 2026-12-06, version on the license page (user): `Sürüm 0.1.0 (1)` (`LicensesScreen.versionLabel`; the build number is omitted when empty) via `LicensePage.applicationVersion`, read with `package_info_plus`. The user asked for it under "Powered by Flutter", but `LicensePage` draws name → version → legalese → "Powered by Flutter" in a fixed order; the user chose "under LÜGÂT" over a custom license page. `LicensesScreen` is now a `StatefulWidget` that creates the `PackageInfo` future in its state: a static future, created in the first test's fake-async zone, never completed in later tests. Tests: app 61 pass (version shown under the name; label without build number); `fvm flutter build apk --debug` builds.
- 2026-12-06, the user committed the Play preparation (`241cdcb`, `91068f5`) and bumped the version to `0.1.1+1` (uncommitted at this update).

- 2026-12-06, Çeviri Arabic article (user): split constructions into words, connecting vowel by harmony; lone `و` = `ve` (user rule). Step 1 confirmed on the phone.
- 2026-12-06, extensions (user): browser extension only if the app and web support stay untouched and nothing is published; it opens a separate popup window (not the action popup); logo as icon; must work in Zen. GNOME: a real Shell extension (not a desktop app); after trying the Flutter-window approach, a St popup like clipboard-indicator (fixed, not resizable, closes on outside click) with an approximate look; scope search + Çeviri + licenses + dark mode; system Arabic font; display code moved into `lugat_core` rather than copied.
- 2026-12-06, Çeviri Persian izafet (user): two-way -ı/-i, silent ه unchanged then ۀ, no guessed izafet after a consonant; unwritten izafet on ه/ة only as the last option. Exact hits first in Çeviri ranking (Kitâbî before kitâbı accepted). BOUN test first right: L→O 69.4%, O→L 64.1%.

## Startup speed: no loading screen (2026-12-06, user request)
- User: the app should open instantly after the splash. Before, `LugatApp` showed `Sözlük hazırlanıyor…` in a `FutureBuilder` until `SqliteDictionary.open()` finished, so the splash was followed by a plain loading screen.
- Now the search screen is the first frame. `SearchScreen.dictionary` is `FutureOr<Dictionary>`; a query made before the DB is open is kept (latest wins, cleared on every edit) and runs when it arrives. A failed open shows `Sözlük açılamadı: …` in place of the page.
- `main()` calls `getApplicationSupportDirectory()` once and starts `SqliteDictionary.open(dir)` before reading settings (`AppSettings.load(dir)`); `runApp` waits only for the settings (theme on the first frame). The early future is `..ignore()`d so an error before the screen subscribes is not reported as uncaught; the screen still receives it.
- Tests: app 64 pass (3 new: query typed before open, cleared query dropped, open error). lugat_core 231 pass. Linux integration: font_persist passes; app_test fails at `قلمدن` → `kalem`, the same failure as before this change (known stripper parse).
- Debug builds (`fvm flutter run`) start slowly on the Note 8; judge speed with `fvm flutter run --release`, measure with `--profile --trace-startup` (`build/start_up_info.json`).

## Web version on the site (2026-12-06, user request)
- Web target (commits `5ee92a7` web support, `7b7a01e` web splash): wasm SQLite with an in-memory DB, local CanvasKit, localStorage settings, HTML splash. Details in techContext.md, "Web target".
- Committed by the user as `746e827`. The build is served at `lugathome.pages.dev/app/`. `tools/build_site_app.py` builds with `--base-href=/app/` and copies `lugatapp/build/web` to the gitignored `lugat-site/app/` (no source maps; fails if a file exceeds Cloudflare's 25 MiB limit). Run it before a deploy that should ship app or DB changes.
- Site: nav link `Web'de kullan` / `Use on the web` (four pages + index), privacy TR/EN "Web sürümü" / "Web version" section, "Bu web sitesi" wording (only `/app/` runs scripts). README: "Web'de kullan" section and a web privacy paragraph.
- Checked locally: `/app/` and its DB/wasm/CanvasKit files return 200, splash renders; lugat_core analyze clean, 309 tests pass. Not yet: a search in a real browser, deploy.

## Browser extension (2026-12-06, user request)
- `tools/build_chrome_ext.py` + `chrome_extension/background.js`. Built from its own web build (`--csp`, base `/`) and adapted only in the copy: inline theme script → `theme.js`, no PWA manifest or service worker, MV3 manifest with `'wasm-unsafe-eval'`, icons from the splash logo. Details in techContext.md.
- First version opened a full tab. The user asked for the logo instead of Flutter's default icon and a small window that leaves the current page open, so the icon now opens a 420×760 popup window and focuses it on later clicks.
- Firefox/Zen support: `background.scripts` next to `service_worker`, gecko id.
- Checked: Chromium headless loads it and the app opens (DB loaded, so `sqlite3.wasm` passes the CSP); two clicks give one popup window. Zen via WebDriver BiDi: the window is 420×760 and a `kalem` search shows kalem / قلم. `git diff` on `lugatapp/lib`, `lugatapp/web` and `build_site_app.py` stayed empty. The user loaded it in Zen and was satisfied, then committed it (`5246719`).

## GNOME Shell extension (2026-12-06, user request)
- Attempt 1 (dropped): the Flutter Linux app with a `--panel` mode (no decorations, 420×720, skip-taskbar hint; argument not passed to Dart) in `my_application.cc`, toggled by a panel button that moved its window under the icon. Linux release build works (51 MB bundle; the DB is copied to `~/.local/share/com.gencoproducts.lugatapp/`). The user confirmed it was frameless and phone-sized but wanted a real popup like clipboard-indicator.
- Step 1: `lugat_core/lib/dictionary_view.dart` now holds `SqliteDictionary` and its views, `EntryHeaderData`/`EntryLine`, `posLabel`/`missing`. App: `SqliteDictionary.open()` → `openSqliteDictionary()` (`main.dart`, three integration tests); `lib/ui/labels.dart` deleted. lugat_core analyze clean, 309 tests pass; app 116 tests pass; the analyzer shows only the 25 pre-existing `material.dart` deprecation infos; a web build into a scratch folder compiles.
- Step 2: `packages/lugat_helper` (`HelperProtocol`, `bin/lugat_helper.dart`). 9 tests on `data/build/lugat.db`: kalem/klm/قلم headers, kelam and kilim in the rest, not found, empty, Latin → Ottoman (`kalem ve kâğıt` → قلم و كاغد), Ottoman → Latin, and the compiled executable over stdin (bad JSON, unknown op, non-object request).
- Step 3: St popup + `tools/build_gnome_ext.py` (zip 12 MiB). `helper.js` tested with `gjs -m`: stale answers dropped, search and translate answered, restart after the helper is killed. That test found parallel stdin writes failing; writes are now queued. The St UI cannot run outside GNOME Shell; the user's first run: works, with 4 problems.
- Fixes for the user's 4 problems (confirmed by the user after a re-login):
  1. Dark mode switch: GNOME 51's `PopupMenu.Switch` is reactive and toggles itself through a `PanGesture` on its handle, so a click on it never reached the row button and the colors stayed. The switch is now `reactive = false`, the row button calls `toggle()`, and `notify::state` is the only place that applies the theme.
  2. Çeviri icon: Adwaita's `preferences-desktop-locale-symbolic` is a flag. The build now draws the phone's `Icons.translate` glyph from the Flutter SDK's `MaterialIcons-Regular.otf` (code point read from `material/icons.dart`, SDK from `fvm flutter --version --machine`) into `icons/translate-symbolic.svg` with fontTools, plus `MaterialIcons_LICENSE.txt` (Apache-2.0). `iconButton` accepts a `Gio.Icon`.
  3. Underlined words not opening `Yazımlar`: mutter's `clutter_text_coords_to_position` returns the Pango UTF-8 byte index plus `trailing` (checked in mutter's `clutter-text.c`), but the ranges were counted in JS characters, so taps shifted after every `â, ğ, ı` or Arabic letter. Ranges are now in UTF-8 bytes (`TextEncoder`), and a hit is `start <= at <= end`. Pango check on an 8-word sentence: the old code hit 2 of 8, the new code 8 of 8.
  4. License page: `label(..., {center: true})` now also sets `x_align = CENTER`, so LÜGÂT and the version line are centered.

## Material → material_ui migration (2026-12-06, uncommitted)
- A first, partial IDE auto-fix (`5587f6b`/`cfe46de`) was reverted in `2df549d`. The second migration is complete: 25 files (lib, test, integration_test, `main.dart`) import `package:material_ui/material_ui.dart`, and `pubspec.yaml` has `material_ui: ^1.12.0`. The lock adds `cupertino_ui 1.1.7`, `intl 0.20.3` and `flutter_localizations`. Flutter floor 3.44.0 → 3.47.0.
- Security audit (Claude, user request): Secure. Official `flutter/packages` packages, sha256 pinned, no `hook/`, no network code (`dart:io` only for `Platform`).
- `fvm flutter analyze`: no issues (the 25 `material.dart` deprecation infos are gone). `fvm flutter test`: 116 pass (run by the user).
- `third_party_notices.txt` regenerated (user request, 2026-12-06, uncommitted; deployed in `5d847bd2`): a release APK was built on 3.50.2 (`fvm flutter build apk --release`, 3 GB cap), then `tools/build_site_assets.py` was run. Added: `material_ui`, `cupertino_ui`, `intl`, `vector_math`. `flutter_localizations` falls under the Flutter SDK license. Only the notices file changed; fonts and logos are byte-identical. `REQUIRED_PACKAGES` in the script now includes `material_ui`, so NOTICES from a build before the migration are rejected as stale.
- Done on the user's request: the three `.fvmrc` files pin Flutter `3.50.2` (see techContext.md).

## Optimization pass (2026-12-07, user request, uncommitted)
- Audit written to `OPTIMIZATIONS.md` (repo root) after measuring with a scratch benchmark (AOT, desktop), then applied in full on "apply all". User decisions:
  - keep `en_index` in the bundled DB (hidden search index)
  - remove the unused `--panel` Linux runner mode (done; runner back to the template, Linux release build OK)
- Applied:
  - `CachedDictionarySearch` (lugat_core, LRU 1024), used only by the Çeviri transliterator: re-run 18.9 → 1.5 ms, cold 27 → 19 ms, output identical.
  - Web/extension DB as `lugat.db.gz` (20.8 → 7.9 MiB). `db_open_web.dart` uses `DecompressionStream`, loads in parallel with `sqlite3.wasm`, and falls back to the plain asset.
  - `tools/build_common.py`, shared by the three build scripts:
    - prunes `*.map`/`*.symbols` and skwasm/wimp (guarded by `_flutter.buildConfig`)
    - gzips the DB
    - warns about the missing Roboto fallback
  - The Lazy fonts: Amiri, Aref Ruqaa, Noto Nastaliq Urdu and Lugat Sülüs moved from pubspec `fonts:` to `assets:`, loaded by `LazyFonts` (dialog open, saved header font at startup). Saves 1.35 MiB before the web's first frame.
  - Web-only live-search debounce of 120 ms (`webLiveSearchDelay`).
  - GNOME `helper.js` spawn backoff, 0.5 s × 2ⁿ up to 30 s (100 → 3 spawns of a broken helper in 2 s).
  - `EntryView.latinLine/metaLine/senseLines/hasPivotMeaning`, shared by the app and `lugat_helper`.
  - `tools/build_release_apk.py`: ARM-only APK, 62.9 → 43.8 MiB.
  - `tools/pipeline/05_bundle_db.py --slim` (opt-in): drops `corpus_forms`, `provenance.source_lines` and `entries.headword` from the bundled copy (21.8 → 19.8 MB). Used since 2026-12-13.
- Measured and rejected:
  - a sliver results layout (no frame-time change)
  - a `contains()` cache (≤22 calls per query)
  - batched `EntryView` loading (<0.05 ms)
  - GNOME request coalescing (no backlog)
  - a helper idle exit (16 MB RSS)
- Checks: lugat_core 312, app 119, helper 9 pass; analyze clean. Headless Chromium: search via `.gz` and via the fallback, and the scripts dialog with the lazy fonts.
- Version bumped to `0.1.3+3`. Site deployed: `6cf34efb` (optimizations), then `8ea13bc1` (`/app/` at 0.1.3).
- Open:
  - the phone test
  - the Roboto fallback font (the user must add it, Apache-2.0)
  - running `--slim` and `build_release_apk.py` for the next release
  - the GitHub release tag `v0.1.3`

## GNOME extension for extensions.gnome.org (2026-12-07, user request)
- EGO rejects binaries, so the zip is split: `--ego` (JS/CSS/icons/LICENSE, ~100 KB) and `--helper` (`lugat-helper-linux-x64.tar.gz`, 11.7 MiB, with `install.sh`). The local full build stays the default.
- `helper.js` finds the helper in the extension folder, then `~/.local/share/lugat/`; otherwise `{error: 'missing'}` and `ui.js` shows the install card. `destroy()` closes stdin before `force_exit`.
- UUID `lugat@lugatapp` → `lugat@querydialog42.github.io` (folder renamed), `gnome_extension/LICENSE` (SPDX GPL-3.0-or-later text from `/usr/share/licenses/spdx/`), SPDX headers, EGO description paragraph about the separate helper.
- Checks: `gjs -m` tests (missing / installed in XDG dir / bundled), `install.sh` (install, reinstall, broken archive keeps the old install), EGO zip check, helper 9 and lugat_core 312 tests, analyze clean. User test after re-login: everything worked.
- README: "GNOME masaüstünde kullan (Linux)" section and a privacy sentence.
- shexli 0.2.1 (the EGO static checker the user found; run from a scratch venv: `shexli <zip>`) first gave 5 findings. Fixed: sync file IO for dark mode → GSettings schema `org.gnome.shell.extensions.lugat` (also fixes "uses GSettings but no .gschema.xml", which came from reading `org.gnome.desktop.interface`); the `open-state-changed` signal is disconnected in `disable()`; clipboard writes declared in the description (EGO rule "Clipboard access must be declared"). Left: EGO-A-005 (manual review of any clipboard use) and EGO-M-004, a false positive: shexli treats every `shell-version` major above 50 as a future release, but GNOME 51 is the current stable. The user's dark choice was copied into GSettings (`dark`).

## GNOME extension: Ottoman font choice (2026-12-08, user request)
- The Lisanslar page lists DejaVu Sans (default, see below), Noto Naskh Arabic, Amiri, Aref Ruqaa, Noto Nastaliq Urdu and Lugat Sülüs with a sample and a check; a tap chooses (GSettings `ottoman-font`). The header, tiles, Çeviri output and `Yazımlar` options use the font.
- No network: the fonts come in `lugat-helper-linux-x64.tar.gz` (`fonts/`, with OFL), are installed by `install.sh` and registered only in the Shell's Pango font map. The EGO zip carries no fonts (11 files, ~110 KB).
- Checks: helper package and `install.sh` in a scratch dir; `fonts.js` and Pango rendering with gjs; `node --check`; schema `--strict --dry-run`; lugat_core analyze clean, 319 tests pass. Confirmed by the user on 2026-12-08 after a re-login.
- DejaVu Sans (2026-12-08, user request "bu fontları eklemeden önce kullandığımız fontu da bütün platformlara ekle"): it is the font the GNOME extension drew Ottoman text in before the choice (system fallback). Now the GNOME default (Regular + Bold) and an option in the app's scripts dialog (Regular, lazy) on phone, web and browser extension; the app default stays Noto Naskh (user decision). License: Bitstream Vera + Arev, DejaVu changes public domain; shown on the site's license pages.
- Confirmed by the user (2026-12-08) on GNOME, phone, web and the browser extension: "tamam, bir sorun yok". Uncommitted; the site is not deployed yet.

## GNOME extension: RTL Ottoman text (2026-12-08, user request)
- Ottoman labels were left-aligned. St resets `line_alignment` from CSS `text-align` on each style change, so JS alignment is lost; the fix is the CSS class `lugat-rtl` (`text-align: right`) plus RTL text direction and a leading RLM (Latin-first Çeviri output stays RTL). Tap ranges in `_renderTranslate` start after the RLM's 3 bytes.
- Checks: measured in a headless GNOME Shell 51 with a throwaway extension (line x: old 0, fixed ≈330 of 400; `coords_to_position` returns byte indexes); `node --check`. Confirmed by the user after a re-login: "Tamam, çalışıyor". Uncommitted; the EGO zip is not rebuilt yet.

## Kâf-ı nûnî, Ottoman fonts and GNOME extension sizes (2026-12-08, user requests, confirmed)
- `ottomanDisplay` shows ڭ as a plain kef on every platform; copying gives the kef form. Çeviri `Yazımlar` offers the ڭ spelling right after its kef form, in the chosen font; in Rık'a no ڭ spelling is offered.
- Fonts: Ta'lik (Noto Nastaliq Urdu `3.009-lugat1`) keeps its ڭ without the inner stroke; Sülüs (`2.0-lugat2`) gets a ڭ built from its kef forms + theh's three dots (initial/medial dots above the upper stroke); Rık'a still maps ڭ to kaf. All 414 Arabic-script DB ڭ values verified with HarfBuzz; renders checked.
- GNOME extension: font sizes about +15%, popup 460×680; Sülüs +10px; Ottoman Çeviri output +15px (47px); three leading spaces before Ta'lik text and before every Ottoman Çeviri output.
- Uncommitted; site not deployed; EGO zip and helper tarball not rebuilt for release.

## GNOME extension: "İndir ve kur" button (2026-12-09, user request, confirmed)
- The extension downloads and installs `lugat-helper-linux-x64.tar.gz` itself when the user taps "İndir ve kur" (`installer.js`: Soup 3 stream with progress, `tar xzf`, the archive's `install.sh`, cleanup). This is the second allowed network call in AGENTS.md; reverses the 2026-12-08 "no download button" decision.
- The install card lost the copyable command; the button shows progress text and the Shell `Spinner`, errors with "Tekrar dene"; success re-sends the queries and shows the in-panel toast "Sözlük kuruldu" (deferred to the next open if closed). A `Main.notify` system notification was tried and removed at the user's request.
- metadata description, README, `install.sh` header and the build docstring updated.
- Checks: gjs tests (local success/404/broken archive, real GitHub asset), EGO zip, `node --check`, lugat_core analyze clean + 324 tests. Confirmed by the user after a re-login: "işte şimdi istediğim gibi oldu". Committed; release 0.1.4 files (EGO zip, helper tarball, APK) built.

## Çeviri: Latin→Ottoman alternatives only from the DB (2026-12-10/12, user request, version 0.1.5)
- User rule: `Yazımlar` offers an Ottoman alternative only when the DB spells the best option's word another way, never another grammatical analysis of the typed letters. Kâf-ı nûnî alternatives stay. Scope chosen by the user: Latin→Ottoman only (Ottoman→Latin readings unchanged); the izafet pair `نامه | نامۀ` stays.
- `SentenceTransliterator._spellWord` + `_sameWord`: after the best result, a result is kept only with the same root (`latinAccentKey` of `latinDisplay`: case, circumflex, ñ/n, apostrophes folded) and the same analysis (both exact, or equal `rules` and `suffixes`).
- Real DB: `denize` دكزه (was 5 options), `evde` اوده, `sevdi` سودی, `yalnız` یالكز, `gönlüm` كوكلم, `çok` چوق; `gittik` كیتدك | كتدك, `sonra` صكره | صوكره, `kaldım` قلعدم | قالدم | كلدم kept.
- UD BOUN test: L→O first right 69.7% (unchanged), right among options 79.9% → 75.5%; O→L unchanged (65.1% / 78.9%). Ranking errors now cost more: when the best option is the wrong word (`kaldım` → kal’), its other analyses are gone.
- User rule (2026-12-12): `seni` is always the Turkish word, `سنی`, never Lugat-ı Remzi's `Senî'` `سنیع`, in search and Çeviri (`DictionarySearch.alwaysTurkish`, Latin queries without an apostrophe). The DB entry stays and is found by `سنیع` or `senî'`. A general rule that drops ayn/hemze entries was tried and rejected: it also removed real words (`tabi` تابع, `kani` قانع, `arabi` اعرابی).
- lugat_core analyze clean, 330 tests pass; lugat_helper 9 and lugatapp 123 tests pass. Eval unchanged by the `seni` rule. Committed (`0f95e0a`), site deployed (`082b1b26`).

## Pronouns `onu`, `سنی`, `sana`, `sizi` (2026-12-12, user request, version 0.1.5)
- Cause of `onu` → `اوگۏ` (Önü): the strippers did not know the pronominal n on a pronoun (`o` + `nu`). New `lib/src/pronoun.dart`: `o`, `bu`, `şu` + `nu/nun/nda/ndan` (`latinPronounForm`, `isPronounForm`). Such a hit joins `MatchGroup.exactNormalized`, first in it, after exact spellings; an Arabic-script query must start with the pronoun's own letters (`شئونك` stays `şuûnun`). `latinInflectedForm` adds no possessive on these pronouns (`اونی` → `onu`, was `osunu`). The dative is left out: the DB has `Ona` `اوکا`, `buña`, `şuña`.
- User rule: `سنی` reads `seni` first, the others (`şünnî`, `Sinî`, …) stay as alternatives (`DictionarySearch.alwaysTurkish`, Arabic queries).
- Both hold in search and Çeviri. Diff over 128k words (DB + UD BOUN): only `onu`, `onun`, `ondan`, `اونی`, `اونك`, `اوندن`, `سنی` and lower options of `بو`/`شو` forms changed.
- UD BOUN test, first right: L→O 69.7 → 69.9%, O→L 65.1 → 65.4%; among options 75.5 → 75.8% and 78.9%.
- lugat_core analyze clean, 333 tests; lugat_helper 9, lugatapp 123. All platforms rebuilt as 0.1.5+5 (v0.1.5 was not released yet); GNOME helper installed locally.
- Then `sana`, `sizi` (user request) and, from the same causes, `bana`, `benden`, `sizden`:
  - `ben/sen/biz/siz` + `i/de/den` are pronoun forms too: `sizi` `سزی` (was sızı `صیزی`), `benden` `بندن` (was `بندهنك`, read as `bende` + `n`), `sizden` `سزدن`.
  - `listedPronounForms`: `seni`, `saña`, `baña` come first when typed plainly or in Arabic script: `sana` `سكا` (was `صنعا`), `bana` `بكا` (was `بانه`). `Sanâ` and `san'a` typed as such keep their entries.
  - Çeviri offers no look-alike entry beside a pronoun (`Sanâ`, `beñ` + `den`, `-siz` + `i`); search still lists them below it.
  - UD BOUN L→O first right 70.0%; the rest as above. lugat_core 334 tests. All platforms rebuilt again as 0.1.5+5.

## Second optimization pass (2026-12-13, user request, version 0.1.5)
- Only what the 2026-12-07 pass missed. Measured on the desktop (AOT) and in headless Chromium; nothing on a phone.
- DB schema 3: `match_keys(key, entry_id, kinds)`, one bit per `key_kinds.id`; 724,595 → 411,482 rows. Bundled with `05_bundle_db.py --slim`: 21.8 → 14.1 MB, gzip 8.3 → 5.7 MB. `en_index` is kept.
- `completion()` in both strippers asks `_mayStrip` first: is there a root whose outermost suffix is longer than the added letters? p99 16 → 4.7 ms.
- Commissioner: only the `wght` axis (`tools/build_fonts.py`, `1.012-lugat1`, FONTLOG, note on the license pages); 729 → 333 KB, site WOFF 126 → 50 KB. The original must be in `data/raw/fonts/`.
- `build_common.py` leaves out `canvaskit/webparagraph/` unless `preferWebParagraph` is set.
- Android: `res/xml/backup_rules.xml` and `data_extraction_rules.xml` exclude `lugat.db*`; settings are still backed up.
- Chrome extension: clicks during a running call share it, so a double click opens one window.
- GNOME: at most 100 (search) and 500 (Çeviri) characters, also checked by `HelperProtocol`; the prompt timer runs only while the popup is mapped.
- Sizes: APK 46.3 → 43.4 MB, site app 33.8 → 26.9 MB, Chrome extension 33.9 → 27.0 MB, helper archive 13.9 → 11.2 MB.
- Rejected after measuring: building the GNOME source rows on first expand (9% of the actors), remembering `exists()` answers in `completion()` (about 15%).
- Checks: 6,346 queries and 88 sentences byte-identical to before; web screenshots pixel-identical; popup tested in an isolated headless GNOME Shell 51.2; lugat_core 334, helper 10, app 123 tests; analyze clean.
- A clean APK build can hit the 3 GB cap (Gradle plus two AOT compiles). Running it again under the same cap worked.

## GNOME extension: D-Bus instead of spawn (2026-12-15, EGO review)
- `packages/lugat_helper`: `LugatService` (D-Bus object) over `HelperProtocol`; 60 s idle exit; `--check`. The JSON-lines protocol is gone.
- Extension: `helper.js` 210 → about 70 lines, `installer.js` deleted, install card with a copyable command, queries re-sent when the popup opens again.
- `build_gnome_ext.py`: one extension zip (no flag) and `--helper`; the zip check also rejects `Subprocess`, `spawn` and `Soup`.
- Checks: helper 12 tests (3 on a private bus), analyze clean; install, activation, idle exit and restart in a scratch home; popup in an isolated headless GNOME Shell 51.2: card, copying, install, search, fast typing, Çeviri, fonts, too long text, disable/enable.
