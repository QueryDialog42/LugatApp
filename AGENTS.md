# AGENTS.md

## Must-follow constraints
- Never write dictionary content (spellings, meanings, transcriptions) from model memory into `data/`. AI-assisted data must carry a "needs human verification" flag.
- Displayed meanings must be Turkish. English Wiktionary glosses (`en_index_glosses`) are a hidden search index only; never display them.
- The HF dataset (`data/raw/hf/`) is prototype-only: never let it reach the production DB; it gets its own build script and DB.
- Do not use TDK, ottomanlexicons/LexiQamus, Kubbealtı or OpenITI OCR_GS_Data as data sources. Zemberek, the UD treebank and LATOC are for tests and reference only.
- Never add generated inflected forms or invented entries to the DB. The DB stores roots; `lugat_core` stemmers derive inflections at query time.
- Display spellings exactly as the source writes them (Arabic script and Latin with diacritics, e.g. `kitâb`). Normalized keys are for matching only.
  - One user rule overrides this: a word-final kef is always displayed as `ك` (U+0643), never keheh `ک`. Apply it only at display time via `ottomanDisplay` in `lugat_core`; the DB and keys keep the source spelling.
  - A second user rule (2026-12-08): kâf-ı nûnî `ڭ` (U+06AD) is displayed as a plain kef in every font: `ottomanDisplay` writes it as `ک`, so a word-final one becomes `ك`. Copying gives the displayed text. Çeviri's `Yazımlar` list also offers the `ڭ` spelling (`ottomanDisplayKeepingKafINuni`), right after its kef form, in the chosen font. In Rık'a (Aref Ruqaa) no ڭ spelling is offered: Rık'a writes ڭ only as a kef, and `tools/build_fonts.py` maps its U+06AD to the kaf glyph. Lugat Sülüs gets a ڭ built by the build (its kef forms + theh's three dots as `.nuni` composites; initial and medial dots above the upper stroke). Noto Nastaliq Urdu (Ta'lik) keeps its own ڭ, built as kef + three dots; the build only drops the inner stroke (`SharetKafNS`) from its isolated and final forms. The DB and keys keep `ڭ`.
  - A third user rule (2026-12-10): a maddah above (U+0653) is not displayed unless it sits on an alef. It is Kâmûs-ı Türkî's o/ö mark on vav (`قوٓقو`). `ottomanDisplay` drops it, so Çeviri never offers a spelling that differs only by it. The DB and keys keep the source spelling.
- Search and every other feature must work 100% offline. The only network call allowed is the startup update check (`UpdateCheck` in `lugatapp/lib/data/update_check.dart`: one GET to the GitHub releases API, Android only; user decision 2026-12-06). No other network calls, analytics, ads or `google_fonts` runtime download. Bundle Noto Naskh Arabic (OFL) as an asset.
- The GNOME extension must not start programs (`Gio.Subprocess`, `GLib.spawn*`) or use the network: the extensions.gnome.org reviewer requires it (user decision 2026-12-15, which ends the "İndir ve kur" exception). It talks to `packages/lugat_helper` only over D-Bus (`io.github.querydialog42.Lugat`), and the user installs the helper with the command shown in the popup.
- Use `sqlite3` 3.x only (no drift, no sqflite). Do not add `sqlite3_flutter_libs`: it is end-of-life, and `sqlite3` 3.x bundles SQLite through build hooks.
- Do not design UI. Keep the Flutter app an unstyled scaffold until the user supplies the HTML design.

## Tooling
- Always run Flutter/Dart as `fvm flutter` / `fvm dart`. Bare `dart`/`flutter` (`/usr/lib/flutter`) is broken. Never run `fvm global`, because it is interactive and hangs.
- Run Python only as `tools/.venv/bin/python`. Install packages with `tools/.venv/bin/python -m pip`: the venv was moved, so its `bin/pip` shebang points at a dead path.
- Cap heavy jobs (OCR, large builds) with `systemd-run --user --scope -p MemoryMax=3G ...`. Swap is off, and an uncapped EasyOCR run crashed the session.

## Validation before finishing
- `cd packages/lugat_core && fvm dart analyze && fvm dart test` must be clean or passing.

## Repo-specific conventions
- Separate the layers: data goes in `data/` (`raw/` is gitignored and re-downloadable; `staging/` is committed), pipeline code in `tools/pipeline/`, the pure-Dart core in `packages/lugat_core/`, and the Flutter app in `lugatapp/`.
- DB keys and query keys must both come from `lugat_core`. The Python pipeline must call it via `fvm dart run`, so the two key sets never diverge. Do not reimplement normalization in Python.
- In code, identifiers and comments are in English. Add no inline comments unless asked; public APIs get `///` docs.
- Work one step at a time and stop for user confirmation. Commit or push only when the user asks.

## Known gotchas
- `latinAccentKey` deletes spaces, hyphens and apostrophes, and folds `â`→`a`. Boundary detection (apostrophe, izafet hyphen) must read the raw input, not the key.
- The Latin data spells many roots differently from modern Turkish (`kitâb`, `hakk`). Test fixtures must use the real data spellings, not just the modern ones.
- Verb headwords are infinitives (`yazmak`), so verb stems are validated as `stem + mAk`.
- Skeletons store two variants per entry, `full` and `lean`. Both are required.
