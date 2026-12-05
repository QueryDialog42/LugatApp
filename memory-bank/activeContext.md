# Active Context (2026-12-05)

## Current focus
Phase 5: translating the user's HTML design ("Top-Anchored with Recent") into Flutter. The user tests every change on their phone (SM-N950F, Android 9) and asks for changes. Done so far: tokens/theme, search bar, EntryHeader, search rule "written like the query", the step-4 changes (prompt, app bar, debug mode, dark mode, splash, back button, Ottoman scripts dialog with font choice), steps 5–12: the derived Ottoman spelling of an inflected query, shown in the header while the ResultTile keeps the root, and step 13: long press copies the Ottoman spelling with an accent-colored AppToast, and step 14: wide dialog samples shrink instead of wrapping, step 15: the -dık participle is written with د, step 16: a sülüs sample (Lugat Sülüs, patched Layla Thuluth) in the scripts dialog, and step 17: tapping an entry in a ResultTile searches its Latin spelling (else Arabic), waiting for the phone test. Details are in progress.md.

Between steps 15 and the next UI step, two data/search changes landed: compound verbs (`yardım etmek`) are read as noun + auxiliary, and the DB grew from 16,763 to 73,082 entries with public-domain dictionary headwords. Both are described below and in progress.md.

## Sülüs font for the scripts dialog (2026-12-05, step 16, done)
- Layla Thuluth (OFL) is the only free Thuluth font found. Its ی had no init/medi forms (8,393 entries broken). The user chose to patch it.
- `tools/build_fonts.py` builds `Lugat Sulus`: the ی forms are added and the font is renamed under the OFL. The dialog shows `Sülüs · Lugat Sülüs` as the fourth sample.
- After the phone test, the user said ڭ is the only problem in sülüs: always draw it as a plain kef. The build now maps U+06AD to the kaf glyph (final form ك). The text keeps ڭ, and AGENTS.md records the rule.
- Remaining glyph gaps fall back to Noto Naskh (3,083 entries; details in progress.md).
- The user then asked for the same ڭ → ك mapping in Rık'a. `tools/build_fonts.py` now patches Aref Ruqaa too: same name, version `1.003-lugat1`, FONTLOG on the license page. All 252 ڭ entries shape like ك.
- Waiting for the user's phone test of both ڭ changes.

## Meanings for EN-only entries (2026-12-05, in progress)
- User: archaic words must have Turkish meanings; elsewhere do not say "Türkçe anlam yok". Plan: `/home/batug/.claude/plans/memory-bank-kelimelerin-o-unu-steady-reddy-of-890e5626-4679-484d-bc38-3f925b1092fd.md`.
- Decisions: meanings come from Wiktionary en↔tr translation tables (no AI translation), for all 8,389 EN-only entries; form-of entries become `bkz.`; mapped senses carry `needs_human_verification`. Source-tag "archaic" was rejected: only 125 meaning-less entries carry such tags, mostly on spellings.
- Step 1: entries without senses first showed `Kaynak: <name>`; superseded by the user the same day: an entry without a translation shows no meaning line at all (no "Türkçe anlam yok", no source line). `EntryHeaderData.lines` is empty and the header omits the `EntryHeader.senses` section; the result tile shows nothing. Attribution stays on the license screen only.
- Correction: `kalem` (#8480) is an `enwikt` entry, not an index headword, so the pivot step can give it a meaning.
- Step 2 done (measured 2026-12-05): `tools/research/fetch_wikt_translations.py` streamed kaikki English (3,431,211,190 B, 1,499,161 rows → 28,997 rows with tr translations) and kaikki tr.wiktionary Türkçe (334,752,130 B, 323,796 rows → 15,515 with en translations) into `data/raw/wikt_pivot/` (sha256 in `fetch.log.json`). `tools/research/measure_en_pivot.py` measures coverage on the 7,250 non-form-of EN-only entries:
  - loose rules: 4,860 covered, but visibly wrong picks across senses (semere crop → kursak, hâl state → devlet, rabıta tie → senet).
  - `--strict` (head terms stop at determiners; a sense is chosen only if monosemous, confirmed by the tr→en index, or the translation-sense text overlaps the gloss; synonym consensus across ≥2 head terms): 3,437 covered (47%), 4,314 of 11,497 glosses. Remaining errors seen in a 50-entry sample: iğne style → biçem/üslup, dalgınlık abstraction → soyutlama.
  - `kalem` stays uncovered (pen/pencil/reed are ambiguous); mervarid → inci, mahi → balık, çerağ → kandil, ışık.
- User picked the strict rule (2026-12-05).
- Step 3 done: `tools/pipeline/02c_en_pivot.py` (run after 02/02a/02b) rewrites EN-only rows of `merged.jsonl` in place; idempotent (two runs give identical sha256 for `merged.jsonl` and `en_pivot.jsonl`).
  - 3,479 entries got Turkish senses (4,283 senses, tag `en-pivot`, flags `en_pivot_meaning` + `needs_human_verification`, `no_turkish_meaning` removed). Rules: single_sense_confirmed 2,240, sense_overlap 1,127, monosemous 921, synonym_consensus 745.
  - 1,139 form-of/alt-of entries got `bkz.` senses (1,142; empty glosses, `form_of`/`alt_of` = Arabic word only; kaikki `extra` is English and is dropped). Flag `en_pivot_see_also`.
  - 3,813 entries unchanged (still `no_turkish_meaning`, e.g. `kalem`).
  - Provenance adds the en/tr translation tables with line numbers of the original kaikki extracts. Evidence per gloss in `data/staging/en_pivot.jsonl` (contains English glosses; staging only, never displayed). Counts in `en_pivot.log.json`.
  - Checked: the 153 English-looking mapped words are Turkish homographs (kale, hat, yurt).
- Step 4 done (2026-12-05):
  - `04_build_db.py` `meta.sources` lists the translation tables. DB rebuilt and bundled: 47,755,264 B, integrity ok, 0 FK violations, 16,494 senses (5,425 `en-pivot`), 60,132 entries still `no_turkish_meaning`. Run our own pipeline scripts without `python -I` (it drops the script dir, so `04` cannot import `lugat_db`).
  - Checked in the DB: the 20 mapped senses equal to an English gloss are Turkish homographs/loanwords (park, opera, bulgur, Madrid).
  - App: `SenseView.tags`, `isPivotMeaning`, `text` (a reference-only sense reads `bkz. X`). Header and result tiles add `Vikisözlük çevirisinden eşlendi, doğrulanmadı` (`EntryHeaderData.pivotNote`, label style) after the senses when any sense is mapped.
  - User decision: mapped senses do not count in ranking. `SqliteDictionaryIndex` counts only senses whose tags lack `"en-pivot"`, so `klm` stays kalem, kelam, kilim, kelim (kilim would otherwise jump first with its mapped `halı`).
  - Tests: lugat_core 224 pass; app 53 pass (new: pivot note, bkz-only sense, real-DB mervarid → inci and من → bkz. بن). Linux integration test not re-run.
- Step 5 done: `docs/sources.md` §13 and progress.md. The plan is complete; waiting for the user's phone test.
- Test finding (2026-12-05, resolved: the user confirmed the app bar comes back on the phone, so it is a test artifact): `search_screen_test` "scrolling long results down hides the app bar, up shows it" never exercised `floating`: its fixture scrolls at most 68 px, so the 56 px app bar is back without floating. With 8 results the app bar did not return after scrolling up 60 or 120 px in the test. Not checked whether this is a test artifact or a real bug; ask the user what they see on the phone. The test now uses `_ScrollDictionary` (old layout height).

## Data expansion (2026-12-05)
- `osmanlica.github.io` `words.js` indexes four public-domain dictionaries: Kâmûs-ı Türkî (1899-1900), Kâmûs-ı Osmânî (1889-1890), Kâmûsü'l-A'lâm (1889-1898), Lugat-ı Remzi (1888), plus an English-Ottoman lexicon.
- `tools/research/fetch_osmanlica_index.py` → `data/raw/osmanlica_index/words.js` (13,152,297 bytes, sha256 `be6b2e13…`).
- `tools/pipeline/02b_osmanlica_index.py` → `data/staging/osmanlica_index.jsonl`, then appends to `merged.jsonl`. Idempotent: rows with `source == osmanlica_index` are dropped first.
- 56,319 new entries; 19,752 pairs skipped because an existing entry already had the same Arabic root + Latin key. DB 16,763 → 73,082 entries, 733,280 match keys, 45.8 MB.
- These entries carry no meaning (`index_headword`, `no_turkish_meaning`, `needs_human_verification`); only the spelling is shown.
- Dedup keys come from `lugat_core` via `bin/keys.dart --batch` (new `--batch` flag, one JSON line per input). No normalization in Python.
- `04_build_db.py` now accepts `osmanlica_index` in `PRODUCTION_SOURCES` and lists all four sources in `meta.sources`.
- Rejected with reasons in `docs/sources.md` §12: `osmanlica-imla` (no license), `0xdolan` (scraped), Kaggle luggat/Kubbealtı dumps, `apertium-ota` (GPL), az.wiktionary (86 entries), `XyperAI` (not a dictionary). Anadil is pending a license conflict (Kaggle says CC BY 4.0, the site says all rights reserved).

## Compound verbs (2026-12-05)
- User report: `yardım etmek` returned nothing. Cause: the whole query was stripped as one word, so `etmek` became suffixes and produced `یاردمتیمق`.
- `dictionary_search.dart`: `auxiliaryVerbs` = etmek, eylemek, edilmek, olmak, olunmak, kılmak, buyurmak. A multi-word query whose last word strips to one of them is read as noun + auxiliary; the noun is searched alone and `SearchResult.auxiliaryOttoman` carries the auxiliary's spelling.
- Order: exact hits of the whole query, then compound results, then stripped multi-word headwords. `derivedOttoman` is `"<noun spelling> <aux spelling>"`.
- `search_keys.dart`: the Latin skeleton strip is skipped for queries containing a space (it produced `آغزلقتیوب` for `güzel kitap`).
- Verified: `yardım etmek` → `یاردم ایتمك`, `yardım etti` → `یاردم ایتی`, `kabul etmek` → `قبول ایتمك`, `namaz kılmak` → `نماز قیلمق`, `memnun olmak` → the entry first.
- Open: `ediyorum` is spelled `ایتیورم`; the t/d alternation of etmek before a vowel is not handled.

## Latest user decisions (2026-12-05)
- `manyak` was shown as `امنيهکه` (Ümniye + -k, a skeleton strip that ignored vowels). Skeleton stripping now runs only for consonant-only queries; `manyak` returns nothing because no source attests it. Details in progress.md.
- Arabic spellings must never contain Latin letters (`كلمh` for kelime was reported). Broken source rows are dropped, never repaired by guessing; `04_build_db.py` fails if one slips through. Details in progress.md. Waiting for the user's phone check of `kelime`.
- A word-final kef is always shown as `ك` (U+0643). Reported with `semek`: the DB spells it `سمک` (keheh U+06A9), which the font draws like a joining form. `ottomanDisplay` (`packages/lugat_core/lib/src/ottoman_display.dart`) rewrites word-final keheh at display time; `SqliteDictionary` applies it to the spelling, vocalized forms, glosses, `bkz.` targets and the derived form, so copying gives the displayed spelling. DB and keys unchanged. 106 entries end in keheh (3,780 already end in ك). AGENTS.md records the exception. `bin/search.dart` still prints the stored spelling.
- `ş` and `s` are never the same: `mahser` must not return `mûhiş`. The `ş`→`s` fold is gone and the DB keys were rebuilt.
- `maxSuffixes` is 15 in both strippers, the suffix count of `muvaffakiyetsizleştiricileştireveremeyeceklerimizdenmişcesine`.
- Verb derivation uses the stem without the infinitive.
- The infinitive is always written with the kaf of its vowel: `-mak` → `مق`, `-mek` → `مك`.
- A word-final n of the genitive and the personal endings is written ڭ.
- `klm` must not list kelime / kalemi / aklâm: skeleton hits must be written like the query.
- The search bar placeholder is `Buradan aratın`. While the field is empty, `Kelime ara (kalem, klm, قلم)` shows alone in the middle of the screen and no results are shown.
- App bar: `LÜGÂT` (renamed from `LÜGAT` on 2026-12-05 by the user), centered, bold, primary; scrolls away (`SliverAppBar(floating: true)`).
- Debug mode switch on the license page; each part gets a reference name in debug mode. The user uses these names to point at parts of the screen.
- Dark mode switch under it, persisted; it replaces the drawer theme toggle.
- Back on the root screen must not close the app.
- Splash: theme background with a centered bold LÜGÂT, following the app's saved theme.
- Ottoman scripts dialog: shows every font except the one in use (Noto Naskh, Amiri, Aref Ruqaa, Noto Nastaliq Urdu); long press chooses the header font; no close button; ⓘ notice. The current choice does not need a marker.

## Open questions for the user
- Is a hamburger drawer still wanted now that the theme switch lives on the license page?
- Should meaning-less index headwords outrank entries with Turkish senses? `hak` now returns Hâk/hak (no senses) before hakk (15 senses); group order is unchanged.
- The MatchCard ("öneriler") step is next in the plan.
- Earlier, unanswered: the meta line shows the full etymology text (e.g. "Arapça كتاب (kitâb)…"), while the HTML shows only the language (`Arapça`).
- `-cesine` is not in the suffix table and is not attested in the UD BOUN treebank; adding it would let the longest word strip fully. Awaiting the user's decision.
- poss1sg `-im` is written `م`, so `kalemlerimin` gives `قلملرمڭ`, not `قلملریمڭ`. Choosing `یم` needs a vowel/consonant rule for the variant; a length tie-break was tried and reverted because it broke `کتابمدن`.

## Done in step 5 (2026-12-05)
- `bin/export_keys.dart`: `merged.jsonl` → `data/staging/keys/latin_voicing.txt` (7,636 keys) and `arabic_root.txt` (7,858 keys). Measured.
  - 36 Arabic keys come from entries filled from English Wiktionary. They are included by user decision and counted separately. (37 entries; `zâl`/`zel` share ذ.)
  - 187 entries have no Arabic key: the 186 flagged entries plus `ء`, whose loose key is empty.
- `bin/strip.dart` CLI: `fvm dart run bin/strip.dart [--keys <dir>] <word>...`. Prints `key`, `exactRoot`, `existsCalls` and `candidates` as JSON.
- New constraint in both strippers: a foreign (Persian/Arabic) suffix never wraps Turkish verbal morphology (slot ≥ nominalizer). It removed the `كلمات` → `كلمک` (-mA + -ات) noise. Cost: Arabic BOUN 85.9/83.0 → 85.7/82.8. The lost tokens were wrong parses, e.g. `اولنان` read as ol-an + -ân.
- `docs/suffix_stripper.md` written (Turkish): rules, slots, constraints, repairs, ranking, CLI, corpus numbers, limits.
- Tests: 154/154 pass at that step (224/224 after the 2026-12-05 data expansion); `fvm dart analyze` is clean.

## Recent user decisions (2026-12-05)
- Keep `export_keys.dart` (Dart). The DB build stays in Python (`03_keys`, `04_build_db`), but keys come from `lugat_core` via `fvm dart run`.
- The Arabic single-letter participle ن (-en) is KEPT (confirmed).
- The root `prompt.md` deletion is intentional. Include it in the next commit.
- No commit yet. Everything since 0fdd23e is uncommitted: the Arabic stripper, keys tools, the constraint, docs and memory-bank.
- Earlier decisions still in force:
  - kitab/kitap (t/d, g/k, c/ç) match each other; display keeps the source spelling
  - no single-letter voice suffixes
  - `kalemki` → `kalem` via `conj-ki`
  - roots only in the DB
  - Arabic lean merges پ/ب and چ/ج, not ژ/ز
  - no remote and no push

## Observations from real data
- Latin stripping works where the root exists: kitâbı/kitabı/kitapta/Kitâb'dan → kitap, ağzı → ağız, rengi → renk, hakkı → hakk.
- `kalem` used to be absent; it is EN-only entry #8480 (`قلم`, no Turkish senses; corrected 2026-12-05). `قلمدن` still gives a wrong but grammatical parse (`قل` gûl + م + دن) because the stripper prefers the longer root; skeleton search covers the rest.
- `hak` now returns Hâk/hak (index headwords, no senses) before hakk (15 senses): meaning-less exact matches outrank meaningful skeleton matches. Group order is unchanged; whether this is wanted is an open question.
- `ktbdn` now ranks İktibâd above kitâb, because the stripper prefers the longer root and İktibâd now exists.
- Data error in the source: the entry `م` has transliteration `lam`, but it should be "mim" (unverified from memory). Put it on the human verification list. Do not fix it from memory.

## Next steps
1. Wait for the user's feedback from the phone.
2. Decide whether meaning-less index headwords should outrank entries with Turkish senses (`hak` now returns Hâk/hak before hakk).
3. Review `data/staging/corpus_candidates.jsonl` (144 CHURRO headwords) before any of them enter the DB.
4. Then the next Phase 5 component: MatchCard for the other results (still the scaffold `_ResultTile`), then layout polish and the license/sources screen.

## Working style
- Do not run or install the app on the phone; give the user the commands. No PNG screenshots.
- Reply in Turkish. Deliver one step, then stop for confirmation. Commit/push only when asked.
- Label anything from memory as unverified.
- Use `tools/.venv/bin/python` only, never the system `python3`; once slipped, even for output formatting.
