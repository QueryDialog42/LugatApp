# PROJECT BRIEFING: "Lügat" — offline Ottoman Turkish → Turkish dictionary app

Bu dosya, projeyi devralacak bir asistana verilecek tam bağlam metnidir. Durum bilgisi 2026-12-04 tarihli disk incelemesine dayanır.

## 0. How to work with me (strict rules)

- Always reply to me in Turkish. Code identifiers and code comments in English. No inline code comments unless asked.
- No filler or flattery. Be blunt if my logic or code is wrong, but never invent faults.
- Work in small steps: deliver ONE step, wait for me to run it and report back. If a step errors, STOP and diagnose until fixed.
- When I give a file and ask for changes, do not reprint the whole file; give sed/awk commands or exact line-level edits.
- Ask all open questions up front (numbered, grouped) before assuming anything.
- Label anything from memory or estimated as "unverified". Never present guessed numbers (row counts, licenses, dates) as facts.
- Environment: CachyOS Linux, zsh 5.9.1, GNOME. Commands and paths must fit it.
- ALWAYS prefix Flutter/Dart commands with fvm: `fvm dart ...`, `fvm flutter ...`. Never run bare `dart`/`flutter` (the system Flutter at /usr/lib/flutter is broken: snapshot version mismatch). Never run `fvm global` (interactive, hangs). fvm 4.3.2 is installed; stable (Dart 3.13.7) is pinned inside packages/lugat_core.
- Python: always use the venv at tools/.venv (system Python is PEP 668 locked).
- Keep database/data files and application code in separate folders (data/ vs packages/ and later app/).
- Large downloads are always allowed (data goes under data/raw/).
- Memory safety: heavy jobs must be capped, e.g. `systemd-run --user --scope -p MemoryMax=3G ...`. A full-page EasyOCR run once exhausted RAM and crashed the session. Swap is currently OFF: /swap/swapfile exists (16 GiB) but has the COW attribute on btrfs, so swapon fails; it must be recreated NOCOW (needs sudo, user's decision).
- AI must NEVER generate dictionary content (spellings, meanings, transcriptions) from its own memory into the dataset. Anything AI-assisted is flagged "needs human verification". A hallucinated entry is a critical defect.
- Meanings must be Turkish. English Wiktionary glosses may only be a hidden search index; they are never displayed.

## 1. What the app is

A free, fully offline Ottoman Turkish → Turkish dictionary for ordinary Turkish speakers (not only scholars). Flutter, Dart only. Android first (iOS is optional/later), minimum Android version as low as Flutter allows. UI language: Turkish only for now. 100% offline: no server, no network calls at runtime, no runtime AI, no analytics, no ads, no accounts, no in-app purchases. Distribution: private GitHub repo, GitHub releases / F-Droid APK, optionally Google Play (user already has a personal developer account). UI design will be supplied later by me as HTML; do NOT design UI yourself. Until then build only a minimal unstyled functional scaffold. Fonts: bundle Noto Naskh Arabic (OFL) as an asset; never use google_fonts runtime download.

## 2. Core product features

1. Search input accepts: (a) Ottoman Arabic-script text, (b) Latin transliteration with vowels ("kalem"), (c) Latin consonants only ("klm"). Consonant-only search is THE most important feature: "klm" must return kalem, kelam, kilim, kelime and any other matching entries. Many results per query are expected. Result limit: 50.
2. Each result shows: Ottoman Arabic-script spelling, Latin transcription with diacritics (e.g. "lâzım"), Turkish meanings, word class/etymology if available, source attribution. (User decision 2026-12-05: source attribution is shown on the license screen reached from the drawer, not per result.) Entries lacking a Latin transcription are stored with a "çevrilemedi" (could not be transcribed) warning.
3. Accent-insensitive: typing "lazım" must find "lâzım"; display keeps "lâzım".
4. Suffix-aware search: "kalemden", "kitabı", "kalemlerimizden" must find the headword. Rule-based pure-Dart stripper that generates candidate roots and validates each against the dictionary (app DB headwords, NOT Zemberek). Pure truncation is not acceptable. Must handle vowel harmony, consonant softening and reversal (p→b, ç→c, t→d, k→ğ/g, nk→ng), vowel drop (ağız→ağzı), inverse-harmony/long-vowel loanwords (hâl→hâli, saat→saati), buffer consonants (y, n, s, ş), possessive/case/plural/derivational/verbal suffixes, apostrophe forms, Ottoman/Persian/Arabic plurals and izafet (-ı/-i, -ân, -ât, -ûn/-în), and suffixes on Arabic-script words (written orthography: no softening/harmony there).
5. Arabic-script normalization before indexing and querying (details in section 5).
6. Offline storage: SQLite bundled as an asset, copied to the documents directory on first run. Chosen stack: `sqlite3` + `sqlite3_flutter_libs` directly (NO drift, NO sqflite) for a pinned SQLite version and raw SQL/FTS control. Must work in airplane mode.
7. Schema/indexes must scale to hundreds of thousands to millions of rows (B-tree or FTS on skeleton/normalized columns; measure query time and DB size per row, do not guess). Never inflate rows by generating inflected forms; never invent entries. Legitimate growth only from real sources (compounds, idioms, izafet phrases, separate senses as rows).
8. Ranking: by ORTHOGRAPHIC closeness to what the user typed, not by meaning. Planned order: exact headword > exact full form after suffix stripping > skeleton match with compatible vowel pattern > skeleton-only match > prefix/fuzzy; word frequency (LATOC) only as a tie-breaker if legally usable. The ranking must be proposed and confirmed with me before being locked.

## 3. Delivery phases (one at a time, wait for my confirmation)

0. Questions + environment confirmation — DONE (answers recorded below).
1. Source research report — DONE and approved (docs/sources.md).
2. Data pipeline (Python): download, clean, normalize, compile SQLite with provenance, validation report with measured counts — IN PROGRESS: extraction and merge steps done; skeleton columns + SQLite compile + validation report remain; the HF prototype DB is a separate step.
3. Standalone unit-tested Dart package (normalization, skeleton, suffix stripper) — 3a DONE, 3b NOT yet written.
4. Flutter app scaffold + DB integration + search wiring, unstyled.
5. Translate my HTML design into Flutter faithfully.
6. Performance measurement on a large DB, APK size, offline verification, attribution/license screen, release build instructions for GitHub/F-Droid.

## 4. Data sources and verdicts

Details: docs/sources.md. Counts were MEASURED by us unless marked.

- USE: Turkish Wiktionary "Osmanlı Türkçesi" via kaikki.org (data/raw/kaikki_tr/ota_tr.jsonl): 8,464 lines, 8,238 distinct headwords, 8,235 with Arabic script, glosses are Turkish. Latin transcription sits in forms[] tagged "transliteration" (absent on 233 rows). License CC BY-SA / GFDL (read from kaikki page, not independently verified). Main source.
- USE (index only): English Wiktionary Ottoman Turkish via kaikki.org (data/raw/kaikki/ota.jsonl): 10,016 lines, 8,848 distinct headwords; Latin in forms[] tagged "romanization". English glosses are NEVER displayed; they are attached only as a hidden search index (en_index_glosses) and used to fill missing Arabic script for Latin-only Turkish rows when exactly one candidate matches. CC BY-SA / GFDL.
- PROTOTYPE ONLY: Hugging Face TurkOpenDataOrg/Ottoman2Turkish_dictionary (15,761 chat-format rows; 9,964 distinct Latin headwords; 5,704 rows are reversed duplicates; only ~10 rows contain Arabic script; labeled Apache-2.0 but provenance unknown, OCR artifacts suggest a scanned printed dictionary, rights chain unproven). Must never enter the production DB; goes to a separate prototype DB via a separate build script.
- REJECTED: TDK data (not shared, no open license), ottomanlexicons.com/LexiQamus (usage permission, no redistribution license), Kubbealtı dump (copyrighted), OpenITI OCR_GS_Data (CC BY-NC-SA).
- TEST/REFERENCE ONLY: Zemberek master-dictionary.dict (Apache 2.0, 29,245 lines; has root tags like LastVowelDrop, InverseHarmony, NoVoicing) for validating suffix rules in tests, not shipped as DB content; UD Ottoman DUDU treebank (CC BY-SA 4.0) for lemma tests; LATOC (CC BY 4.0, frequency only; legality of distributing derived counts unclear).
- Public-domain scans (Kâmûs-ı Türkî 1899, Redhouse 1890): archive.org's own OCR text has 0 Arabic-script characters (unusable). EasyOCR (ar+fa) on a cropped page scored mean confidence 0.49 with garbled output, so general OCR cannot produce dictionary-quality data; any OCR path would need full human verification and is a separate long project.
- Realistic clean dataset today: ~8.4k merged entries (~15k distinct Arabic-script headwords across both Wiktionaries, but English-only ones are not imported). Far below 100k; growth would need real new sources.
- Legal (we are not lawyers): CC BY-SA source data implies the DB is CC BY-SA (share-alike) and needs an attribution screen; ship the DB as separately licensed data; Noto Naskh Arabic is SIL OFL 1.1 (include license text); Zemberek is Apache 2.0 (attribution if used).

## 5. Normalization and skeleton rules

Implemented in packages/lugat_core; full tables in docs/normalization.md.

Data inventory (docs/normalization_inventory.md): data is in logical order (not reversed); no bidi control chars; ZWNJ appears ~72 times, soft hyphen 5; 74 distinct Arabic-script characters including presentation forms (U+FB50–FEFF) and a few Latin letters wrongly inside Arabic fields; Latin fields contain IJMES marks (ā ṣ ṭ ḥ ẓ ḳ ŋ ʿ ʾ ...) and some Arabic letters (flag, don't silently fix).

Arabic normalization (order): presentation forms → NFKC-derived map (generated from Python unicodedata, 715 entries); delete ZWNJ/ZWJ/bidi marks/soft hyphen/tatweel/harakat/shadda/sukun/superscript alef/Quranic marks; Arabic-Indic and Persian digits → ASCII; yeh family (ي ى ی ے ۓ) → ی; teh marbuta/heh variants (ة ۀ ہ ھ ە) → ه; alef wasla → ا; kaf ك/ڪ → ک in BOTH modes. LOOSE key additionally: گ ڭ and related → ک; آ أ إ → ا; standalone hamza letters ء ئ ؤ deleted. STRICT key keeps گ ڭ and all hamza/alef-madda forms (so exact orthography ranks higher). Whitespace collapsed. Display always keeps the original.

Latin: latinAccentKey = precompose, Turkish-aware lowercase (İ→i, I→ı), â î û ê ô ā ī ū → plain vowels, IJMES consonants → Turkish equivalents (ṣ→s, ṭ→t, ḳ→k, ġ→ğ, ŋ→ng ...), delete apostrophes/hyphens/spaces/punctuation/Arabic letters, keeps ç ş ğ ö ü ı. latinAsciiKey further folds ç ş ğ ö ü ı to c s g o u i.

Skeleton (two variants stored per entry, "full" and "lean", because و ا ى ه can be vowel or consonant): Latin: remove vowels a e ı i o ö u ü; q→k, w→v, x→ks, ç→c, ş→s; ğ→g in full, removed in lean; lean also removes v, y, h; collapse doubled consonants. Arabic (from the loose key, letters only): full drops only alef; lean drops alef, و, ی, ه, ع; collapse doubles. p/b and t/d are deliberately NOT merged in skeletons (revisit later). Verified: kalem/kelam/kelâm/kilim/kelime → klm; kitap → ktp; ağız → full "gz" / lean "z"; Arabic spelling variants of one word produce identical keys. Mapping judgment calls (kef unification, hamza deletion, he/te-marbuta, yeh unification, ŋ→ng, w→v, q→k, x→ks, dropping v/y/h/ğ/ع in lean) are documented in docs/normalization.md.

## 6. Current repository state

/home/batug/Projects/LugatApp (git, private); Flutter app in lugatapp/.

- docs/: sources.md (research report), normalization_inventory.md, normalization.md.
- data/raw/: kaikki/ota.jsonl, kaikki_tr/ota_tr.jsonl, hf/ (data.jsonl, README, api.json), zemberek/, hunspell/README.md, kamus/ (djvu.txt, sample page images).
- data/staging/: trwikt.jsonl (8,424 rows after dropping 40 gloss-less; flags like latin_headword_no_arabic_script, source_marks_alphabet_needs_fix, form_or_alt_of, duplicate_key), merged.jsonl (8,374 entries; 49 duplicate groups merged absorbing 50 rows; 1,316 entries got hidden English index glosses; 37 Latin-only rows had Arabic script filled from a unique English-Wiktionary match and are flagged for human verification; 186 rows still lack Arabic script; per-entry provenance with source/license), plus .log.json transformation logs.
- tools/pipeline/01_extract_trwikt.py, 02_merge.py; tools/research/analyze1.py, analyze2.py, ocr_trial.py; tools/.venv (easyocr installed).
- packages/lugat_core/ (pure Dart, only dev-dep `test`; fvm-pinned stable): lib/src/{arabic_normalizer,latin_normalizer,skeleton,presentation_forms.g}.dart, bin/keys.dart (prints keys as JSON), tool/gen_presentation_forms.py, three test files. Last verified by us: `fvm dart analyze` clean, `fvm dart test` 39/39 passing.
- Agent memory notes live in ~/.abacusai/projects/-home-batug-Projects-OttomanDict/memory/.

## 7. What is being worked on right now (Phase 3b — NOT yet implemented)

I delegated a spec for the suffix stripper to an implementation worker, but the run hit a compute-budget warning and, per the file listing, produced no stripper files. Treat 3b as unstarted; verify the disk before assuming anything. The spec:

- API: `typedef RootExists = bool Function(String key);` `class StripCandidate {root, suffixes, rules, harmonyViolation, apostrophe}`; `LatinSuffixStripper(exists, {maxSuffixes=4, minRootLength=2}).analyze(word)`; `ArabicSuffixStripper(exists, {maxSuffixes=3, minRootLength=2}).analyze(word)`. Latin candidates live in accent-key space and are validated via exists(); Arabic in loose-key space. Never return the input itself with zero suffixes; de-duplicate by root; deterministic ordering: no harmony violation first, fewer suffixes, longer root, alphabetical, Persian/Arabic-rule candidates ranked after Turkish ones.
- Design: data tables + a right-to-left slot engine (copula/personal ← case ← possessive ← plural ← derivational; verbal chain: personal ← tense/mood ← negation ← stem); archiphonemes A, I, D, C and buffer y/n/s; rule ids such as abl, poss1pl, plural, softening-reversal, vowel-drop-reinsert, inverse-harmony, buffer-y, geminate-reduction, apostrophe, arabic-plural-at. Strict harmony first, relaxed harmony marks harmonyViolation=true. Arabic -ât restoration (kelimât → kelime / كلمات → كلمه).
- Required tests (examples): kalemden → kalem; kalemlerimizden → kalem (suffixes ler, imiz, den); kitabı → kitap; ağzı → ağız; şehri → şehir; hâli → hal (violation true); saati → saat; rengi → renk; çocuğu → çocuk; kapıyı → kapı; hakkı → hak; "Kalem'den" → kalem with apostrophe; exact word → empty list; nonsense → empty; a negative test proving no blind truncation; Arabic: قلمدن → قلم, كلمات → كلمه, spelling variants give identical candidates.
- Helpers: bin/export_keys.dart (reads data/staging/merged.jsonl, writes data/staging/keys/latin_accent.txt and arabic_loose.txt) and bin/strip.dart (CLI that loads those key files and prints candidates as JSON); docs/suffix_stripper.md documenting rules and limits.
- Verification required: fvm dart pub get, fvm dart analyze (clean), fvm dart test (old 39 + new all pass), export_keys counts, strip.dart sample output with honest empty results where words aren't in the real data.

## 8. Decisions already made by me (do not re-ask)

Name Lügat; Android only for now; Turkish UI only; private GitHub repo; own Google developer account; min SDK as low as possible; license for code: no preference (pick what the sources require; keep code and data licenses separate); sqlite3 without drift; Python pipeline with venv; limit 50 results; both skeleton variants stored; "use your recommendation" on all 10 normalization questions; p/b, t/d not merged for now; suffix stripper validates against the app DB; Turkish-only meanings with English glosses as hidden index; HF dataset prototype-only in a separate DB; Latin-only rows keep a warning flag; ambiguous Arabic fills and form-of rows stay flagged for my verification.

## 9. Next steps after 3b

Finish Phase 2: compute skeleton/normalized columns with the SAME Dart rules (pipeline should call the Dart package via `fvm dart run` so DB keys and query keys never diverge), compile SQLite with indexes and provenance, produce a validation report with measured counts, build the separate HF prototype DB. Then Phase 3 acceptance tests (klm → kalem/kelam/kilim; kalemden → kalem; kitabı → kitap; kalemlerimizden → kalem; Arabic variants normalize identically), propose and confirm the ranking with me, then Phase 4 (unstyled Flutter scaffold with sqlite3 + sqlite3_flutter_libs, RTL rendering for Arabic-script text with TextDirection.rtl).
