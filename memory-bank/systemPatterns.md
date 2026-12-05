# System Patterns

## Layout
- `data/raw/` (gitignored) → `tools/pipeline/*.py` → `data/staging/*.jsonl` (committed) → SQLite (Phase 2, not built yet).
- `packages/lugat_core/`: pure Dart; the single source of all normalization, keys and stemming.
- `lugatapp/`: Flutter app. `lib/data/` (dictionary, settings), `lib/ui/` (search screen, license screen, debug mode, settings scope), `lib/ui/components/` (search bar, entry header, Ottoman scripts dialog), `lib/ui/theme/` (tokens, theme).
- `docs/`: `sources.md`, `normalization.md`, `normalization_inventory.md`, `project_brief.md`, `suffix_stripper.md` (full stripper reference), `handoff_prompt.md`.
- `packages/lugat_core/bin/`:
  - `keys.dart`: per-word keys
  - `export_keys.dart`: `merged.jsonl` → `data/staging/keys/*.txt` root sets
  - `strip.dart`: stripper CLI over those sets

## Key rule: one implementation of keys
DB keys and query keys must both come from `lugat_core`. The Python pipeline must call Dart via `fvm dart run`. Never reimplement normalization in Python.
- `lib/src/search_keys.dart` is the single source of truth:
  - `KeyKind` enum: the DB `match_keys.kind` ids.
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
  - Latin lean drops v, y, h, ğ and merges b→p, d→t, g→k. ç→c is in both variants.
  - Arabic lean drops ا و ی ه ع.

## Suffix stripper (Latin, `lib/src/latin_suffix_stripper.dart` + `latin_suffixes.dart`)
- Data-driven templates with archiphonemes A I D C. A parenthesized consonant is a buffer present only after a vowel; a parenthesized vowel is a connective present only after a consonant.
- Right-to-left slot engine, outermost first:
  conj ← person ← copTense ← innerPerson ← case ← possessive ← plural ← ki ← derivational ← nominalizer ← tense ← negation ← voice.
  Constraints are enforced in `_State.allows`. Among them: a foreign suffix never wraps verbal morphology (`foreign` state flag).
- Strict harmony/voicing first. Relaxed matches set `harmonyViolation`, with rules `harmony-relaxed`, `inverse-harmony` or `voicing-relaxed`. Buffers and connectives are never relaxed.
- Root repairs apply only before a vowel-initial suffix: `softening-reversal`, `vowel-drop-reinsert`, `geminate-reduction`. Also `singular-restore` for -ât, and `progressive-narrowing` for -Iyor.
- Verb roots are validated and returned as infinitives (`stem + mak/mek`).
- Roots are mapped through `rootKey` (default `latinVoicingKey`), validated with `exists()` and deduplicated by key.
- Apostrophe/hyphen boundaries are read from the raw input. Izafet is stripped only at a hyphen.
- Ranking: boundary-aligned > no violation > Turkish before foreign > fewer suffixes > longer root > alphabetical > fewer repairs > innermost slot > suffix/rule text.

## Suffix stripper (Arabic, `lib/src/arabic_suffix_stripper.dart` + `arabic_suffixes.dart`)
- Same slot engine and constraints. Suffixes are literal written spellings (from UD BOUN), in `arabicRootKey` space.
- Repairs: `softening-reversal` (د→ت غ→ق ج→چ ب→پ), `final-he-restore` (ا→ه), `singular-restore` (-ات → +ه/+ت), `progressive-narrowing` (+ه/ا before -یور).
- Ranking: Turkish before foreign > fewer suffixes > longer root > alphabetical > fewer repairs > innermost slot > text.
- Details and limits: `docs/suffix_stripper.md`.
