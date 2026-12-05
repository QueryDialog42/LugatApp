# HANDOFF PROMPT — "Lügat" (Ottoman Turkish → Turkish offline dictionary)

You are taking over an in-progress project. Everything below was verified on disk on 2026-12-05 unless it is marked "unverified". Read `AGENTS.md`, and every file in `memory-bank/`, before doing anything.

## 0. Working rules (from the user, strict)

- Always reply to the user in Turkish. Code identifiers and code comments are in English. Add no inline code comments unless asked; public APIs get `///` docs.
- No filler or flattery. Be blunt if the user's logic is wrong, but never invent faults.
- Work in small steps. Deliver ONE step, then stop and wait for the user's confirmation. If a step errors, stop and diagnose until it is fixed.
- For edits to files the user gives you, give exact line-level edits, never a full reprint.
- Ask all open questions up front, numbered, before assuming.
- Label anything from memory or estimated as "unverified". Never present guessed numbers as facts.
- Commit only when the user asks. Never add a git remote and never push: the user handles the GitHub repo themselves.
- Environment: CachyOS Linux, zsh, GNOME, btrfs. Swap is OFF. Cap heavy jobs with `systemd-run --user --scope -p MemoryMax=3G ...`.
- Flutter/Dart: always `fvm dart ...` / `fvm flutter ...`. Never use bare `dart`/`flutter` (`/usr/lib/flutter` is broken). Never run `fvm global` (it hangs).
- Python: only `tools/.venv/bin/python`. Install with `tools/.venv/bin/python -m pip`, because `bin/pip` has a dead shebang after the venv move.
- NEVER write dictionary content (spellings, meanings, transcriptions) from model memory into `data/`. AI-assisted data must be flagged "needs human verification". A hallucinated entry is a critical defect.
- Displayed meanings must be Turkish. English Wiktionary glosses are a hidden search index only.
- The DB stores ROOTS only. Never store generated inflected forms. Suffixed forms are recognized at query time by the rule-based strippers in `lugat_core`.
- Display spellings exactly as the source writes them (`kitâb`, `hakk`, Arabic script as written). Normalized keys are for matching only.

## 1. Product

Free, 100% offline Ottoman Turkish → Turkish dictionary for ordinary Turkish speakers. Flutter, Android first. Turkish UI. No network, analytics, ads or accounts.

- Search accepts Arabic script, Latin with vowels, and Latin consonants only (`klm` → kalem, kelâm, kilim, kelime ...). Consonant-only search is the most important feature. Limit: 50 results.
- Results are ranked by orthographic closeness. The ranking must be proposed to the user and confirmed before it is locked.
- Stack: SQLite asset with `sqlite3` 3.x only (no drift, no sqflite, no end-of-life `sqlite3_flutter_libs`). Bundle Noto Naskh Arabic (OFL) as an asset.
- The UI design will come from the user as HTML. Until then, build only an unstyled scaffold.

## 2. Repository

Root: `/home/batug/Projects/LugatApp`, local git on branch `main`, no remote.

- `AGENTS.md`: hard constraints for coding agents.
- `memory-bank/`: projectbrief, productContext, techContext, systemPatterns, activeContext, progress. Keep them updated after significant changes.
- `docs/`: `sources.md` (approved source research), `normalization.md`, `normalization_inventory.md`, `project_brief.md` (original briefing), this file.
- `data/raw/` (gitignored):
  - kaikki Turkish and English Wiktionary dumps, the HF dataset (prototype only), Zemberek, Kâmûs scans
  - NEW: `ud_ota_boun/` and `ud_ota_dudu/` (UD Ottoman Turkish treebanks, CC BY-SA 4.0, test/eval only)
- `data/staging/` (committed):
  - `trwikt.jsonl`: 8,424 rows
  - `merged.jsonl`: 8,374 entries with fields headword, arabic_script, latin[], latin_display, pos, senses, flags, en_index_glosses, provenance
  - `*.log.json`
- `tools/pipeline/01_extract_trwikt.py`, `02_merge.py`. `tools/research/*`.
- `packages/lugat_core/`: pure Dart, dev dependency `test` only, fvm-pinned stable.
  - `lib/src/`:
    - `arabic_normalizer.dart`: `normalizeArabicLoose`, `normalizeArabicStrict`, `arabicRootKey` (loose without spaces)
    - `latin_normalizer.dart`: `latinAccentKey`, `latinAsciiKey`, `latinVoicingKey`
    - `skeleton.dart`
    - `presentation_forms.g.dart`
    - `suffix_types.dart`: `SuffixSlot`, `PersonKind`, `RootExists`, `StripCandidate`
    - `latin_suffixes.dart`, `latin_suffix_stripper.dart`
    - `arabic_suffixes.dart`, `arabic_suffix_stripper.dart`
  - `bin/keys.dart`: prints keys as JSON.
  - `tool/`:
    - `gen_presentation_forms.py`
    - `ud_suffix_stats.dart`: derives Arabic suffix spellings from BOUN
    - `ud_eval.dart`: corpus recall evaluation
  - `test/`: normalizers, skeleton, `latin_suffix_stripper_test.dart`, `arabic_suffix_stripper_test.dart`.
- `lugatapp/`: empty `flutter create --empty` scaffold (has `ios/`, no `.fvmrc` yet).

Commits on `main`:
- 18b4c29 initial import
- 2915b5e Latin stripper core
- dfc0818 root repairs and apostrophe handling
- 9c5589d verbal chain, -ki, foreign plurals, izafet
- 49eb026 voice, imperative, -kü, -IcI, slot tie-break
- cbb9f54 AGENTS.md
- 0fdd23e voicing key, conjunction ki, Ottoman copula words, Persian derivation

UNCOMMITTED (awaiting the user's go-ahead):
- Arabic stripper
- shared enums moved to `suffix_types.dart`
- `arabicRootKey`
- Arabic lean پ/ب چ/ج merge
- corpus-driven fixes
- `tool/ud_*.dart`
- `memory-bank/`
- this file

Validation: `cd packages/lugat_core && fvm dart analyze && fvm dart test`. Last run: analyze clean, 152/152 tests pass.

## 3. What was built (Phase 3b: suffix strippers)

### Keys
- `latinAccentKey`: Turkish lowercase. Folds â î û and IJMES marks. Deletes spaces, hyphens, apostrophes and punctuation.
- `latinVoicingKey`: accent key with syllable-final b c d g → p ç t k (`kitâb`→`kitap`, `reng`→`renk`, `kütübhâne`→`kütüphane`; `dal` stays). The user decided kitab/kitap, t/d, g/k, c/ç must match each other while the display keeps the source spelling.
- `arabicRootKey`: loose Arabic key with spaces removed. Ottoman text often writes suffixes and the copula apart (`ويرمه دن`, `قلم ایدی`).
- Skeletons (full + lean, both stored):
  - Latin lean also merges b→p, d→t, g→k (ç→c is already in both).
  - Arabic lean merges پ→ب and چ→ج (user-approved). ژ/ز is NOT merged.

### Shared engine design
- Right-to-left slot stripping. Slots, outermost first:
  conj ← person ← copTense ← innerPerson ← case ← possessive ← plural ← ki ← derivational ← nominalizer ← tense ← negation ← voice.
- Constraints:
  - pronominal-n case after a 3rd-person possessive (Latin)
  - short person endings only after past/conditional
  - tense never after nominal suffixes
  - negation and voice only in verbal context
  - -ki needs a locative or genitive inside it
  - potential -(y)A only before a negation
- Every root candidate is validated with `exists(key)`. Never return the input itself. No blind truncation; tests prove that only morpheme boundaries are queried.
- Verb headwords are infinitives, so verb stems are validated and returned as `stem+mak/mek` (Arabic: `+مک/مق`).
- Ranking, in order:
  1. boundary-aligned (apostrophe/hyphen)
  2. no harmony violation
  3. Turkish before Persian/Arabic
  4. fewer suffixes
  5. longer root
  6. alphabetical
  7. fewer root repairs
  8. innermost slot
  9. suffix/rule text
- Deduplicated by root key.

### Latin stripper
- `LatinSuffixStripper(exists, maxSuffixes: 4, minRootLength: 2, rootKey: latinVoicingKey)`.
- Templates use archiphonemes A I D C with optional buffer/connective. Strict harmony and voicing first; relaxed matches set `harmonyViolation` (`harmony-relaxed`, `inverse-harmony`, `voicing-relaxed`).
- Repairs, applied only before a vowel-initial suffix:
  - softening reversal
  - vowel-drop reinsert (ağzı → ağız)
  - geminate reduction (hakkı → hak)
  - buffer-y root (suyu → su)
  - progressive narrowing (anlıyor, diyor, yiyor)
  - -ât singular restore (kelimât → kelime)
- Coverage:
  - full nominal chain
  - copula, attached and separate (idi, imiş, ise, iken), separate `ile`
  - relative -ki and temporal -kü; conjunction `ki` (`kalemki` → kalem with rule `conj-ki`; the user wants the ki conjunction entry shown only when they typed it)
  - verbs: tenses, negation, -(y)Abil, potential, voice ≥ 2 letters, imperative/optative, participles, verbal nouns, -(y)IcI, old -IcAk, old front ğ written as g (`itdügi`), 3pl before copula (`iderlerdi`)
  - Persian plurals -ân/-gân; Arabic -ât/-ûn/-în; nisbe -iyye/-iyet; Persian derivational suffixes
  - izafet only at a hyphen (`kelâm-ı`, `manzara-i`)
  - apostrophe boundaries (`Kalem'den`)
- Single-letter VOICE suffixes (-n, -t) were removed by user decision. Other single-letter suffixes (-m, -n, -k, -r) remain, because the grammar needs them.

### Arabic stripper
- `ArabicSuffixStripper(exists, maxSuffixes: 3, minRootLength: 2)` in `arabicRootKey` space.
- Literal written spellings per suffix, derived from the BOUN treebank (`tool/ud_suffix_stats.dart`):
  - ک for ڭ
  - unwritten possessive vowel before n-case (كوزندن)
  - defective poss3 س (آراسنده)
  - written softening (ایدن → ایتمک)
  - final ا→ه (صیراده → صیره)
  - -ات restore
  - dropped stem vowel before -یور
  - defective negation م
  - participle ن (eden): a single letter, kept; awaiting user confirmation

### Corpus evaluation (`fvm dart run tool/ud_eval.dart ../../data/raw/ud_ota_boun/*.conllu ../../data/raw/ud_ota_dudu/*.conllu`)

Measured 2026-12-05 (root found / ranked first):

| Stripper | Inflected tokens | Root found | Ranked first |
|---|---|---|---|
| Latin BOUN | 3,567 | 97.2% | 92.9% |
| Latin DUDU | 11,192 | 93.2% | 87.7% |
| Arabic BOUN | 1,362 | 85.9% | 83.0% |

Worst-case speed on desktop JIT: 0.09–0.46 ms/word with 8–24 `exists()` calls.

## 4. Remaining problems / limits

1. Arabic broken plurals (küffâr → kâfir, ulemâ → âlim) are pattern changes, not suffixes. Wiktionary has many as separate headwords. Do NOT generate them.
2. Plene/defective spelling variants (شمدی/شیمدی, چالیشیور/چالشمق) are not stripper work; skeleton search must cover them. Verify this once the DB exists.
3. Passive -n / causative -t after vowel stems (`yuvarlandı`, `denilen`, `okundu`) are missed. This was the user's explicit decision. Measured cost: about 10 BOUN tokens.
4. Words with more than 3 (Arabic) or 4 (Latin) suffixes are missed (`اولهمایهجغی`, `etrafındakilerin`). Raising the limits is an open option; measure the speed and noise first.
5. Not handled: Persian prefixes (bî-, nâ-), the Arabic article el-/'l- (fi'l-hakika), -ki on consonant-final time words (`sabahki`), pronoun forms (`benimki`).
6. Persian suffixes -nâk, -zâde, -vâr, -bâz, -keş, -perest, -şinâs were added from memory (unverified). -âne, -dâr, -gâh, -istân, -kâr, -zâr were source-confirmed.
7. On the same root, rule labels are chosen by the tie-breaker. The labels are informational only.
8. The real data is small (~8.4k entries). Many modern headwords are absent (`kalem`, `kitap` are absent; `kitâb`, `hakk` are present). 186 entries lack Arabic script. 37 Arabic fills from English Wiktionary need human verification.
9. The UD treebanks are not yet listed in `docs/sources.md`.

## 5. Next steps (one at a time, wait for confirmation)

0. Ask the user whether to commit the pending changes (Arabic stripper + memory-bank + tools + this file). Ask them to confirm keeping the Arabic single-letter participle ن.
1. Finish 3b, step 5:
   - `packages/lugat_core/bin/export_keys.dart`: read `data/staging/merged.jsonl` and write `data/staging/keys/latin_voicing.txt` (keys of `latin[]`, `latin_display`, and Latin headwords) and `data/staging/keys/arabic_root.txt` (`arabicRootKey` of `arabic_script`). Report measured counts.
   - `packages/lugat_core/bin/strip.dart`: load those key files and print candidates as JSON for each argument (Latin or Arabic chosen by script).
   - Run it on real words (`kitâbı`, `kitapta`, `ağzı`, `rengi`, `قلمدن`, `كلمات`, ...) and report honestly when roots are absent from the data.
   - `docs/suffix_stripper.md`: rules, slots, repairs, ranking, corpus numbers, limits (section 4).
   - Add the UD treebanks to `docs/sources.md` (CC BY-SA 4.0, test/eval only).
2. Finish Phase 2:
   - Pipeline step `03_keys`: call `fvm dart run` (never reimplement normalization in Python) to compute per entry:
     - `latin_accent`, `latin_voicing`, `latin_ascii`
     - `arabic_loose`, `arabic_strict`, `arabic_root`
     - Latin and Arabic skeletons, `full` + `lean`
   - Step `04_build_db`: SQLite with entries, senses, provenance and a hidden en_index. Use B-tree indexes on key and skeleton columns; consider FTS only if measured to be needed.
   - Measure DB size and query time.
   - Validation report with measured counts.
   - Separate HF prototype DB built by its own script; it must never be mixed into production.
3. Phase 3 acceptance tests on the real DB:
   - klm → kalem/kelam/kilim
   - kalemden → kalem
   - kitabı → kitâb
   - kalemlerimizden → kalem
   - Arabic variants normalize identically
4. Propose the ranking to the user and get confirmation. Planned order: exact headword > exact form after stripping > skeleton match with compatible vowels > skeleton-only > prefix/fuzzy; frequency only as a tie-breaker if legally usable.
5. Phase 4:
   - Add `.fvmrc` to `lugatapp/`.
   - Add `sqlite3` 3.x (not `sqlite3_flutter_libs`, which is end-of-life).
   - Copy the DB asset on first run.
   - Load root key sets into memory so `exists()` does not hit SQLite per call.
   - Build an unstyled search screen.
   - Render Arabic-script text with `TextDirection.rtl` and bundled Noto Naskh Arabic.
6. Phase 5: implement the user's HTML design faithfully. Phase 6: performance, APK size, offline check, attribution/license screen, release docs.
