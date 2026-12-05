# Progress

## Works
- Source research approved (`docs/sources.md`).
- `data/staging/trwikt.jsonl` (8,424 rows) and `merged.jsonl` (8,374 entries with provenance and flags). Measured counts.
- `lugat_core`: Arabic/Latin normalizers, `latinVoicingKey`, `arabicRootKey`, skeletons, Latin and Arabic suffix strippers. `fvm dart analyze` is clean; `fvm dart test` passes 154/154.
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

## Left to build
- Add the UD treebanks to `docs/sources.md`: `data/raw/ud_ota_boun` and `ud_ota_dudu`, CC BY-SA 4.0, used for test/eval only.
- Phase 2:
  - Compute key columns via `fvm dart run`, compile SQLite with indexes and provenance.
  - Add `latinVoicingKey` and `arabicRootKey` columns.
  - Produce a validation report with measured counts.
  - Build a separate HF prototype DB.
- Phase 3 acceptance tests on real data; ranking proposal.
- Commit of everything since 0fdd23e (awaiting the user's go-ahead; includes the `prompt.md` deletion).
- Phases 4–6.

## Known issues / limits
- Real data lacks many modern headwords (`kalem`, `kitap`, `hak` are absent; `kitâb`, `hakk` are present). The realistic dataset is ~8.4k entries.
- 186 entries lack Arabic script. 37 Arabic fills from English Wiktionary await human verification.
- Remaining corpus misses:
  - Arabic broken plurals (küffâr → kâfir).
  - Plene/defective spelling variants (شمدی / شیمدی). Skeleton search covers these.
  - Treebank noise.
  - Words with more than 3 (Arabic) or 4 (Latin) suffixes.
  - Passive -n after vowel stems (`yuvarlandı`), excluded on purpose.
- Stripper does not handle Persian prefixes (bî-, nâ-), the Arabic article el-/'l-, `sabahki`, or `benimki`.
- Persian suffixes -nâk, -zâde, -vâr, -bâz, -keş, -perest, -şinâs were added from memory (unverified).
- Missing roots can yield wrong but grammatical parses (`قلمدن` → `قل` + م + دن because `قلم` is absent).
- Source data error: entry `م` is transliterated `lam`. Needs human verification.

## Decision log
- Code language English, UI Turkish; sqlite3 without drift; both skeleton variants stored.
- p/b, t/d were originally not merged. Revised 2026-12-05:
  - merged at syllable ends in `latinVoicingKey`
  - merged everywhere in the Latin lean skeleton (b/p, d/t, g/k)
  - Arabic lean merges پ/ب, چ/ج
- HF dataset is prototype-only; English glosses are a hidden index only.
- 2026-12-05:
  - Arabic single-letter participle ن kept (user confirmed).
  - The 37 English-Wiktionary Arabic fills are included in the key sets and counted separately.
  - Key export stays in Dart; the DB build stays in Python.
