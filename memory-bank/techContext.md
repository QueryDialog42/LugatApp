# Tech Context

## Environment
- CachyOS Linux, zsh 5.9.1, GNOME. Btrfs (root mounted with compress=zstd). Swap: the user recreated `/swap` as a subvolume with a 16 GB `btrfs filesystem mkswapfile` swapfile on 2026-12-05 and enabled it (`swapon`; fstab entry is the user's choice). The old COW swapfile failed with "Invalid argument".
- Memory: 15 GB RAM. The editor's Gradle extension starts several Gradle daemons (8.14 / 9.2.0 / 9.3.1, ~5 GB together); the session crashed twice from memory pressure. Keep Android builds under `systemd-run --user --scope -p MemoryMax=3G`.
- Test phone: Samsung SM-N950F, Android 9 (API 28). The user runs and tests the app on the phone; do not run or install on it.
- Repo root: `/home/batug/Projects/LugatApp`, local git with branch `main`. No remote configured yet; the user is creating a private GitHub repo.
- `gh` is not installed. SSH to GitHub works.

## Dart / Flutter
- fvm 4.3.2; `stable` (Dart 3.13.7) is pinned in `packages/lugat_core/.fvmrc`.
- User rule (restated 2026-12-05): every Flutter/Dart command starts with `fvm`: `fvm flutter ...`, `fvm dart ...`, never bare `flutter`/`dart`, also inside scripts, `systemd-run` wrappers and commands given to the user. The system Flutter at `/usr/lib/flutter` is broken (snapshot mismatch). Never run `fvm global`, because it hangs.
- `lugatapp/` was created with `flutter create --empty` and has `.fvmrc` (stable). Android minSdk 24.
- App database dependency: `sqlite3` 3.x only; `sqlite3_flutter_libs` is end-of-life and not used (user decision 2026-12-05). Do not use drift or sqflite. Bundle Noto Naskh Arabic (OFL) as an asset; never use `google_fonts`.
- `url_launcher` ^6.3.3 (added 2026-12-06, user choice) opens `https://lugathome.pages.dev` in the phone's browser from the license page. Only on the user's tap. Also opens the latest-release APK link when the update notice is tapped.
- `package_info_plus` ^10.2.2 (added 2026-12-06, user choice) reads the app version for the license page. It pulls in `http`, used by its web implementation to read the build's own `version.json` (same origin); on Android the version comes from the PackageManager. The update check compares it with the latest GitHub release tag.

## Python
- Use only `tools/.venv/bin/python` (system Python is PEP 668 locked).
- The venv was moved from the old path, so `bin/pip` has a dead shebang. Use `tools/.venv/bin/python -m pip`.
- The pipeline scripts use only the stdlib. EasyOCR/torch are installed for research only. fonttools and uharfbuzz are installed for font checks and `tools/splash_title.py`. Pillow (13) is used by `tools/build_icons.py` (launcher icons, splash logo).
- Cap heavy jobs with `systemd-run --user --scope -p MemoryMax=3G ...`.

## Licensing (not legal advice)
- Data from the Wiktionaries is CC BY-SA 4.0 / GFDL, so the DB is CC BY-SA and needs an attribution screen. Ship the DB as separately licensed data.
- Bundled fonts, all SIL OFL 1.1 with their license text in `LicenseRegistry`: Noto Naskh Arabic, Crimson Pro, Commissioner, Amiri, Aref Ruqaa (Reserved Font Name EURM10; ڭ mapped to ك by `tools/build_fonts.py`, name kept, version `1.003-lugat1`, FONTLOG on the license page), Noto Nastaliq Urdu, Lugat Sülüs.
- Lugat Sülüs is a Modified Version of Layla Thuluth 2.0 (Mohammed Isam), built by `tools/build_fonts.py`. It is renamed because `LaylaThuluth` is a Reserved Font Name. It also draws ڭ as ك (user rule). FONTLOG ships with it and is shown on the license page.
- Zemberek: Apache 2.0 (tests only).

## Web target (2026-12-06, user request)
- Web-only code sits behind `dart.library.js_interop` conditional imports: `lib/data/db_open.dart` (io/web), `lib/data/settings_store.dart` (io/web), `lib/splash.dart` (io/web).
- DB on web: `WasmSqlite3.loadFromUrl` with `lugatapp/web/sqlite3.wasm` from the sqlite3.dart GitHub release, then `lugat.db` loaded into an `InMemoryFileSystem`. The wasm version must match `sqlite3` in `lugatapp/pubspec.lock` (3.9.2); re-download it if sqlite3 is upgraded. `flutter create --platforms=web` silently bumped the lock to 3.9.3; that bump was reverted.
- Offline rule: `web/flutter_bootstrap.js` sets `canvasKitBaseUrl: "canvaskit/"` and a local `fontFallbackBaseUrl`, so nothing is loaded from gstatic/Google. The gstatic URLs inside `main.dart.js`/`flutter.js` are Flutter defaults that this config overrides.
- Settings on web: localStorage key `lugat.settings`, the same JSON as `settings.json`.
- The update check is Android-only (`!kIsWeb && defaultTargetPlatform == TargetPlatform.android` in `main.dart`).
- Web splash: an HTML overlay `#splash` in `web/index.html` (logo, LÜGÂT title, theme colors read from `lugat.settings`, text `Sözlük başlatılıyor, birkaç dakika sürebilir`, a thin indeterminate progress bar); `splash_web.dart` fades it out when the dictionary future completes.
- No Chromium here: test with `fvm flutter run -d web-server --web-port 8080` and the user's Zen browser, or headless `zen-browser --screenshot` (captures the splash only).

## Website hosting
- `lugat-site/` is deployed to Cloudflare Pages (`lugathome`) with `wrangler pages deploy lugat-site --project-name lugathome --branch main --commit-dirty=true`. Direct upload, no git integration. Claude deploys only when the user says "deploy et".
- The Flutter web app is served at `/app/` (`lugathome.pages.dev/app/`, user decision 2026-12-06). `tools/build_site_app.py` builds it with `--base-href /app/` (memory-capped) and copies `lugatapp/build/web` to `lugat-site/app/` without source maps. That folder is gitignored, so run the script before a deploy that should ship app or DB changes. It fails if a file exceeds Cloudflare Pages' 25 MiB limit (`lugat.db` is about 21 MB). Pages itself redirects `/app` to `/app/`, so `_redirects` has no rule for it.
- The site nav links to the app (`Web'de kullan` / `Use on the web`), and the privacy pages have a "Web sürümü" / "Web version" section.
