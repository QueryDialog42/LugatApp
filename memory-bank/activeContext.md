# Active Context (2026-12-05)

## Current focus
Phase 5: translating the user's HTML design ("Top-Anchored with Recent") into Flutter. The user tests every change on their phone (SM-N950F, Android 9) and asks for changes. Done so far: tokens/theme, search bar, EntryHeader, search rule "written like the query", and the step-4 changes (prompt, app bar, debug mode, dark mode, splash, back button, Ottoman scripts dialog with font choice). Details are in progress.md.

## Latest user decisions (2026-12-05)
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
- The MatchCard ("öneriler") step is next in the plan.
- Earlier, unanswered: the meta line shows the full etymology text (e.g. "Arapça كتاب (kitâb)…"), while the HTML shows only the language (`Arapça`).

## Done in step 5 (2026-12-05)
- `bin/export_keys.dart`: `merged.jsonl` → `data/staging/keys/latin_voicing.txt` (7,636 keys) and `arabic_root.txt` (7,858 keys). Measured.
  - 36 Arabic keys come from entries filled from English Wiktionary. They are included by user decision and counted separately. (37 entries; `zâl`/`zel` share ذ.)
  - 187 entries have no Arabic key: the 186 flagged entries plus `ء`, whose loose key is empty.
- `bin/strip.dart` CLI: `fvm dart run bin/strip.dart [--keys <dir>] <word>...`. Prints `key`, `exactRoot`, `existsCalls` and `candidates` as JSON.
- New constraint in both strippers: a foreign (Persian/Arabic) suffix never wraps Turkish verbal morphology (slot ≥ nominalizer). It removed the `كلمات` → `كلمک` (-mA + -ات) noise. Cost: Arabic BOUN 85.9/83.0 → 85.7/82.8. The lost tokens were wrong parses, e.g. `اولنان` read as ol-an + -ân.
- `docs/suffix_stripper.md` written (Turkish): rules, slots, constraints, repairs, ranking, CLI, corpus numbers, limits.
- Tests: 154/154 pass; `fvm dart analyze` is clean.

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
- `kalem` and `قلم` are absent from the data, so:
  - `kalemlerimizden` and `kalemki` give no candidate
  - `قلمدن` gives a wrong but grammatical parse: `قل` (gûl) + م + دن. Skeleton search must cover these cases.
- Data error in the source: the entry `م` has transliteration `lam`, but it should be "mim" (unverified from memory). Put it on the human verification list. Do not fix it from memory.

## Next steps
1. Wait for the user's feedback from the phone.
2. Then the next Phase 5 component: MatchCard for the other results (still the scaffold `_ResultTile`), then layout polish and the license/sources screen.

## Working style
- Do not run or install the app on the phone; give the user the commands. No PNG screenshots.
- Reply in Turkish. Deliver one step, then stop for confirmation. Commit/push only when asked.
- Label anything from memory as unverified.
- Use `tools/.venv/bin/python` only, never the system `python3`; once slipped, even for output formatting.
