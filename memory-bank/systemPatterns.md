# System Patterns

## Layout
- `data/raw/` (gitignored) → `tools/pipeline/*.py` → `data/staging/*.jsonl` (committed) → SQLite (Phase 2, not built yet).
- `packages/lugat_core/`: pure Dart; the single source of all normalization, keys and stemming.
- `packages/lugat_core/lib/dictionary_view.dart` (2026-12-06): the display code that used to be in `lugatapp/lib/data/dictionary.dart` and `entry_header.dart`, moved so the GNOME helper shares it: `SqliteDictionary` and its views (`src/dictionary_views.dart`), `EntryHeaderData` / `EntryLine` (`src/entry_header_data.dart`), `posLabel` / `missing` (`src/labels.dart`). The app's `lib/data/dictionary.dart` re-exports it and keeps only `openSqliteDictionary([dir])` (the bundled-DB opener depends on Flutter); `entry_header.dart` re-exports `EntryHeaderData` and `EntryLine`; `lib/ui/labels.dart` is gone.
- `packages/lugat_helper/`: D-Bus service for the GNOME Shell extension (`LugatService`, `HelperProtocol` in `lib/lugat_helper.dart`).
- `gnome_extension/lugat@querydialog42.github.io/`: the GNOME Shell extension (St popup; `helper.js` calls the helper over D-Bus; no programs started, no network); `gnome_extension/LICENSE` (GPL-3.0-or-later) and `gnome_extension/install.sh` (installs the helper archive and registers the D-Bus service). `chrome_extension/background.js`: the browser extension's background script.
- `lugatapp/`: Flutter app. `lib/data/` (dictionary, settings), `lib/ui/` (search screen, license screen, debug mode, settings scope), `lib/ui/components/` (search bar, entry header, Ottoman scripts dialog), `lib/ui/theme/` (tokens, theme).
- `docs/`: `sources.md`, `normalization.md`, `normalization_inventory.md`, `project_brief.md`, `suffix_stripper.md` (full stripper reference), `handoff_prompt.md`.
- `packages/lugat_core/bin/`:
  - `keys.dart`: per-word keys
  - `export_keys.dart`: `merged.jsonl` → `data/staging/keys/*.txt` root sets
  - `strip.dart`: stripper CLI over those sets
  - `search.dart`: ranked results from the DB, with `→ derived Ottoman form`
  - `translit.dart`: a sentence written in the other script, with each word's options and readings
- `packages/lugat_core/tool/translit_eval.dart`: word transliteration accuracy on UD BOUN, both directions (test/reference use only)

## Key rule: one implementation of keys
DB keys and query keys must both come from `lugat_core`. The Python pipeline must call Dart via `fvm dart run`. Never reimplement normalization in Python.
- `lib/src/search_keys.dart` is the single source of truth:
  - `KeyKind` enum: the DB `key_kinds` names; a kind's id is its bit in `match_keys.kinds` (schema 3).
  - `indexKeys(text)`: the keys of one spelling.
  - `containsArabicScript`.
  - `QueryPlanner.plan(query)`: lookups ordered exact → stripped → skeleton, deduplicated; each carries a `MatchSource`.
- `bin/entry_keys.dart` (via `tools/pipeline/03_keys.py`) indexes entries with `indexKeys`. The app and `bin/search.dart` query with `QueryPlanner`, with stripper root sets loaded from `match_keys` (`latin_voicing`, `arabic_root`).
- `bin/export_keys.dart` still writes the root-set text files for `bin/strip.dart`.
- Skeleton hits are filtered by `latinSameShape` / `arabicSameShape` (`skeleton.dart`): only spellings written like the query pass.
- Search: `DictionarySearch` (pure, `lib/src/dictionary_search.dart`) over the `DictionaryIndex` interface. The SQLite implementation is `SqliteDictionaryIndex` in `lib/sqlite_index.dart`, a separate library so `lugat_core.dart` stays pure. Ranking rules are in the progress.md decision log.

## Keys (lugat_core)
- `normalizeArabicLoose` / `normalizeArabicStrict`. Strict keeps گ ڭ and hamza/madda, so exact orthography ranks higher.
- `latinAccentKey`: Turkish lowercase, circumflex and IJMES folding. It deletes spaces, hyphens, apostrophes and punctuation.
- `latinAsciiKey`: additionally folds ç ş ğ ö ü ı.
- `latinVoicingKey`: accent key with syllable-final b c d g → p ç t k (`kitâb`→`kitap`, `reng`→`renk`, `kütübhâne`→`kütüphane`; `dal` stays). Used for root lookup.
- Skeletons `full` and `lean` (both stored):
  - Latin lean drops v, y, h, ğ and merges b→p, d→t, g→k. ç→c is in both variants. `ş` is never folded to `s` (user rule).
  - Arabic lean drops ا و ی ه ع.

## Suffix stripper (Latin, `lib/src/latin_suffix_stripper.dart` + `latin_suffixes.dart`)
- Data-driven templates with archiphonemes A I D C. A parenthesized consonant is a buffer present only after a vowel; a parenthesized vowel is a connective present only after a consonant.
- Right-to-left slot engine, outermost first:
  conj ← person ← copTense ← innerPerson ← case ← possessive ← plural ← ki ← derivational ← nominalizer ← tense ← negation ← voice.
  Constraints are enforced in `_State.allows`. Among them: a foreign suffix never wraps verbal morphology (`foreign` state flag).
- `maxSuffixes` is 15, the suffix count of the longest Turkish word (user rule).
- Slot continuation (`_nextMinSlot`): `tense` and `pot` continue at the derivational slot, `nominalizer` at the derivational slot, `voice-caus` at the derivational slot, `abil` at the negation slot.
- `der-lAs` derives a verb: it sets `verbal` and must not set `nominal`.
- `_emit` picks the root space from the innermost suffix: verbal morphology inward means a verb root only, otherwise both noun and verb roots are tried.
- `_realizeLoose` matches a suffix whose close vowel was written wide (`-Iver` → `ever`); it is allowed only from the tense slot inward, so nominal junk is not produced.
- Strict harmony/voicing first. Relaxed matches set `harmonyViolation`, with rules `harmony-relaxed`, `inverse-harmony` or `voicing-relaxed`. Buffers and connectives are never relaxed.
- Root repairs apply only before a vowel-initial suffix: `softening-reversal`, `vowel-drop-reinsert`, `geminate-reduction`. Also `singular-restore` for -ât, and `progressive-narrowing` for -Iyor.
- Verb roots are validated and returned as infinitives (`stem + mak/mek`).
- Roots are mapped through `rootKey` (default `latinVoicingKey`), validated with `exists()` and deduplicated by key.
- Apostrophe/hyphen boundaries are read from the raw input. Izafet is stripped only at a hyphen.
- Ranking: boundary-aligned > no violation > Turkish before foreign > fewer suffixes > longer root > alphabetical > fewer repairs > innermost slot > suffix/rule text.

## Ottoman form of an inflected query (`lib/src/ottoman_form.dart`)
- `ottomanSuffix(rule, latinSurface, beforeProg:)` picks the written variant of `arabicSuffixes` whose consonants best match the Latin surface (`dan` → `دن`, `ten` → `تن`, `ım` → `م`). No new spelling table: the surfaces are the ones measured from UD BOUN.
- `ottomanInflectedForm(rootArabic, candidate)` writes the root first, then every suffix. Arabic-script candidates are joined as written. An unmapped rule returns null, so no partial or invented word is shown.
- Verbs are written from the stem: `_verbStem` drops `مق`/`مك` when the candidate carries `verb-infinitive`.
- A word-final `gen`/`poss2sg`/`pers2sg` n is kaf-ı nuni ڭ, without dots.
- `-yor` öncesi neg is `می`; `-(y)A` is `یه` with the buffer y, otherwise `ا`/`ه`; a letter shared at the join is dropped.
- The Latin→Arabic consonant map used only for variant scoring carries a `needs human verification` flag.
- Generation conventions measured on UD BOUN (2026-12-06):
  - `_dRules` are always written with د.
  - Past before a short personal ending uses `د` (needsOuter); personal endings after past/cond are the short set.
  - `ویور` after u/ü.
  - k/ğ by harmony (ق/غ back, ک front; ğ≈k in scoring).
  - `-(y)An` is `ان`/`ن` by harmony.
  - Pronominal-n cases after poss3: poss3sg unwritten (or `س`), the case's `-n` variant.
  - A noun's softened ق before a vowel is written غ.
  - Check any change with `tool/translit_eval.dart`.

## Sentence transliteration (`lib/src/sentence_transliteration.dart`)
- `SentenceTransliterator` tokenizes, then spells each word alone through `DictionarySearch` (exact and stripped groups only), with `ottomanInflectedForm` / `latinInflectedForm`. Unknown words keep their text. Option order below; it applies to sentences only.
- Each Ottoman option carries a Latin reading from `latinReading` (`latin_form.dart`): the root's source spelling plus the typed suffixes. Root repairs are undone; softening is taken from the typed word.
- Option order in `spell()` (user decision 2026-12-06, measured on BOUN): 0 exact with senses, 1 exact without senses, 2 stripped with only Turkish suffixes and senses, 3 stripped with a foreign suffix (`foreign` rules of `latinSuffixes`/`arabicSuffixes`) and senses, 4 the rest. So `كتابى` → Kitâbî before kitâbı, `نامه` → Nâme, `قلم` → kalem. Transliteration only; the search screen ranking is separate.
- Unwritten izafet on a silent h: `_offerUnwrittenIzafet` appends `X-i` as the LAST option of an Arabic-script word ending in ه/ة with an exact hit, when another word follows (`نامه همایون` → Nâme | … | Nâme-i). Never first (BOUN: 44 of 1,298 such words).
- Persian izafet (`lib/src/izafet.dart`) lives in `spell()`, one token: Latin `X-ı` → head's exact spellings + `ottomanIzafetForms` (ه unchanged then ۀ; +ی after ا/و; ی read â → ای; else unwritten). Arabic `ۀ`/`هٔ`/`ای`/`وی` → `latinIzafetForm` (-i after silent h, -yı/-yi after ا/و, else -ı/-i). Unwritten izafet is never added.
- A lone `و` reads `ve` first (user rule, `SentenceTransliterator.conjunctionVe`).
- Arabic article (`lib/src/arabic_article.dart`): query-time grammar, nothing in the DB.
  - Latin → Ottoman: a word that is not an exact headword and parses as `<head><vowel>'<l|sun letter>-<tail>` (raw input; the sun letter must equal the tail's first letter, so `va'z-ı` is not an article) is split into tokens `Sahibü` | `""`→`" "` | `'l-Hayrât` → `ال`+tail. Particles `ve bi li ke` join the article (`وال`, `بال`, `لل`, `كال`). The head uses exact hits of head+vowel (`fi` → `فی`), else the head without the vowel.
  - Ottoman → Latin: a `ال`/`وال`/`بال`/`لل`/`كال` word with no exact hit is read as article + word. Whole-word readings come first (Turkish `el` is `ال`: `النده` elinde). A plain `ال` word with no whole readings links to the word before when that word's best reading is an exact (uninflected) hit: separator becomes `""`, the word before takes `latinConnective` (u/ü by harmony, â/î/û shortened), the article token reads `'l-X`/`'s-X`. A phrase the DB has (`دار السلام`) is looked up first and kept as its headword.

## Unfinished suffixes (`completion` in both strippers)
- `completion(word)` completes the last 1–5 letters with every suffix surface that starts with them, and accepts when `analyze` strips the completed word with its outermost suffix covering the added letters.
- `QueryPlanner.completion` → `DictionarySearch.awaitsSuffix` → the app's `Ek bekleniyor` header.

## Skeleton stripping (`lib/src/skeleton_strip.dart`)
- `stripSkeleton(querySkeleton, exists:)` strips suffix skeletons with the same slot rules, so a consonant-only query (`ktbmdn`) reaches `ktb` and spells `کتابمدن`. `QueryPlanner` runs it only for consonant-only queries (no vowel, no space): on a query with vowels it ignored them (`manyak` → Ümniye + `-k`).
- `latinSuffixSurfaces(suffix)` exposes the realized surfaces, so the skeleton table comes from the same table the stripper uses.
- `minRootLength` is 3, so `klm` does not strip to `kl` + `-m`.
- `QueryPlanner(latinSkeletonRootExists:)` adds these as `MatchSource.stripped` on `KeyKind.latinSkeletonFull`; skeleton-stripped hits skip the length gap and the sense-count tie-break.

## Suffix stripper (Arabic, `lib/src/arabic_suffix_stripper.dart` + `arabic_suffixes.dart`)
- Same slot engine and constraints. Suffixes are literal written spellings (from UD BOUN), in `arabicRootKey` space.
- Repairs: `softening-reversal` (د→ت غ→ق ج→چ ب→پ), `final-he-restore` (ا→ه), `singular-restore` (-ات → +ه/+ت), `progressive-narrowing` (+ه/ا before -یور).
- Ranking: Turkish before foreign > fewer suffixes > longer root > alphabetical > fewer repairs > innermost slot > text.
- Details and limits: `docs/suffix_stripper.md`.

## Display rules (`lib/src/ottoman_display.dart`)
- `ottomanDisplay(text)`: a word-final keheh ک is shown as ك (user rule). A kef is word-final when no Arabic letter follows it (diacritics are skipped). It also drops every maddah above (U+0653) not on an alef: Kâmûs-ı Türkî's o/ö mark on vav, e.g. `قوٓقو` (user rule, 2026-12-10). Display only; DB spellings and keys are unchanged. The app applies it in `SqliteDictionary` to every Ottoman-script string it shows.
