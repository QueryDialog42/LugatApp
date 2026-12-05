# Active Context (2026-12-05)

## Current focus
Phase 5: translating the user's HTML design ("Top-Anchored with Recent") into Flutter. The user tests every change on their phone (SM-N950F, Android 9) and asks for changes. Done so far: tokens/theme, search bar, EntryHeader, search rule "written like the query", the step-4 changes (prompt, app bar, debug mode, dark mode, splash, back button, Ottoman scripts dialog with font choice), steps 5–12: the derived Ottoman spelling of an inflected query, shown in the header while the ResultTile keeps the root, and step 13: long press copies the Ottoman spelling with an accent-colored AppToast, and step 14: wide dialog samples shrink instead of wrapping, and step 15: the -dık participle is written with د. Details are in progress.md.

Between steps 15 and the next UI step, two data/search changes landed: compound verbs (`yardım etmek`) are read as noun + auxiliary, and the DB grew from 16,763 to 73,082 entries with public-domain dictionary headwords. Both are described below and in progress.md.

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
- `ş` and `s` are never the same: `mahser` must not return `mûhiş`. The `ş`→`s` fold is gone and the DB keys were rebuilt.
- `maxSuffixes` is 15 in both strippers, the suffix count of `muvaffakiyetsizleştiricileştireveremeyeceklerimizdenmişcesine`.
- Verb derivation uses the stem without the infinitive.
- The infinitive is always written with the kaf of its vowel: `-mak` → `مق`, `-mek` → `مك`.
- A word-final n of the genitive and the personal endings is written ڭ.
- `klm` must not list kelime / kalemi / aklâm: skeleton hits must be written like the query.
- The search bar placeholder is `Buradan aratın`. While the field is empty, `Kelime ara (kalem, klm, قلم)` shows alone in the middle of the screen and no results are shown.
- App bar: `LÜGAT`, centered, bold, primary; scrolls away (`SliverAppBar(floating: true)`).
- Debug mode switch on the license page; each part gets a reference name in debug mode. The user uses these names to point at parts of the screen.
- Dark mode switch under it, persisted; it replaces the drawer theme toggle.
- Back on the root screen must not close the app.
- Splash: theme background with a centered bold LÜGAT, following the app's saved theme.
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
- `kalem` used to be absent; the public-domain index added it (#8480, `قلم`, no senses). `قلمدن` still gives a wrong but grammatical parse (`قل` gûl + م + دن) because the stripper prefers the longer root; skeleton search covers the rest.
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
