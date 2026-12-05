# Tech Context

## Environment
- CachyOS Linux, zsh 5.9.1, GNOME. Btrfs. Swap is OFF: `/swap/swapfile` exists but is COW, so swapon fails. Recreating it NOCOW needs sudo; that is the user's decision.
- Repo root: `/home/batug/Projects/LugatApp`, local git with branch `main`. No remote configured yet; the user is creating a private GitHub repo.
- `gh` is not installed. SSH to GitHub works.

## Dart / Flutter
- fvm 4.3.2; `stable` (Dart 3.13.7) is pinned in `packages/lugat_core/.fvmrc`.
- Always run `fvm dart ...` / `fvm flutter ...`. The system Flutter at `/usr/lib/flutter` is broken (snapshot mismatch). Never run `fvm global`, because it hangs.
- `lugatapp/` was created with `flutter create --empty` (has an `ios/` folder and no `.fvmrc` yet). It still needs `.fvmrc` before Phase 4.
- Planned app dependencies: `sqlite3`, `sqlite3_flutter_libs`. Do not use drift or sqflite. Bundle Noto Naskh Arabic (OFL) as an asset; never use `google_fonts`.

## Python
- Use only `tools/.venv/bin/python` (system Python is PEP 668 locked).
- The venv was moved from the old path, so `bin/pip` has a dead shebang. Use `tools/.venv/bin/python -m pip`.
- The pipeline scripts use only the stdlib. EasyOCR/torch are installed for research only.
- Cap heavy jobs with `systemd-run --user --scope -p MemoryMax=3G ...`.

## Licensing (not legal advice)
- Data from the Wiktionaries is CC BY-SA 4.0 / GFDL, so the DB is CC BY-SA and needs an attribution screen. Ship the DB as separately licensed data.
- Noto Naskh Arabic: SIL OFL 1.1 (include its license text).
- Zemberek: Apache 2.0 (tests only).
