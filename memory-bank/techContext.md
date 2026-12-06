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
- Material comes from `material_ui` ^1.12.0 (2026-12-06), the official package that Flutter 3.50 splits out of the SDK. Import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`: mixing the two makes `ThemeMode`/`ThemeData` clash. It pulls in `cupertino_ui`, `intl` and `flutter_localizations`, and needs Flutter ≥ 3.47.0. It has no network code and no build hooks.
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
- Testing: `fvm flutter run -d web-server --web-port 8080` and the user's Zen browser, or headless `zen-browser --screenshot` (captures the splash only). `/usr/bin/chromium` (158) is installed since 2026-12-06; headless Chromium with `--virtual-time-budget` shows the app after the DB opens.

## Browser extension (2026-12-06, user request)
- `tools/build_chrome_ext.py` builds the web app with `--csp --base-href=/` into its own folder `lugatapp/build/chrome_web` (so `build/web` for the site is untouched) and copies it to `lugatapp/build/chrome_extension/`. Only the copy is changed: the inline theme script of `index.html` moves to `theme.js` (MV3 forbids inline scripts), the PWA manifest link, `manifest.json`, the service worker, `*.map` and `*.symbols` are dropped, every icon (toolbar, favicon, `icons/Icon-*.png`) is drawn from `web/splash/logo.png`, and an MV3 `manifest.json` is written (CSP `script-src 'self' 'wasm-unsafe-eval'`, version from pubspec, `permissions: ["storage"]`). `--zip` also writes a zip. About 56 MiB.
- User conditions: no change to `lugatapp/lib`, `lugatapp/web` or the site build, and no test release (nothing is published).
- `chrome_extension/background.js`: the toolbar icon opens a separate phone-sized popup window (`windows.create`, type `popup`, 420×760) so the current page stays open; a later click focuses that window (id kept in `storage.session`, cleared on `windows.onRemoved`). The user chose this over the action popup, which would reload Flutter and the DB on every open.
- The manifest has both `background.service_worker` (Chrome) and `background.scripts` (Firefox), and a gecko id `lugat@lugatapp`. The user uses Zen (Firefox-based): `about:debugging#/runtime/this-firefox` → Load Temporary Add-on → `manifest.json` (removed when the browser restarts). Chrome: `chrome://extensions` → Developer mode → Load unpacked.
- Headless checks: Chromium `--load-extension`; Zen through WebDriver BiDi (`MOZ_REMOTE_ALLOW_SYSTEM_ACCESS=1`, `webExtension.install`). BiDi cannot navigate to `moz-extension://`, so the test uses a scratch copy whose background opens the page on install, and it types into Flutter's hidden `flt-text-editing-host input`.
- The site's own `web/favicon.png` and `web/icons/Icon-*.png` are still Flutter's default logo; not changed (web folder rule), the user has not decided.

## GNOME Shell extension (2026-12-06, user request)
- GNOME Shell 51.2 on Wayland. A new or changed extension loads only after logging out and back in (no `mutter-devkit` for a nested shell), so Claude cannot see the popup; the user tests it.
- `gnome_extension/lugat@lugatapp/`: `metadata.json` (`shell-version: ["51"]`), `extension.js` (a `PanelMenu.Button` with the logo; its menu gets the `lugat-menu` style classes), `ui.js` (`LugatPanel`: search, Çeviri and license pages drawn with St), `helper.js` (`HelperClient`), `stylesheet.css` (colors, sizes and spacing copied from `tokens.dart`, `.lugat-light` / `.lugat-dark`).
- `packages/lugat_helper/`: a Dart CLI over `lugat_core` (`bin/lugat_helper.dart --db <path>`). It prints `{"ready":true}`, then answers one JSON line per request: `search` (state `empty` / `found` / `awaitingSuffix` / `notFound`, the header from `EntryHeaderData`, the other results as display-ready tiles) and `translate` (`SentenceView` words with options and readings). Only Turkish senses go out. Built with `fvm dart build cli` (bundle: `bin/lugat_helper`, `lib/libsqlite3.so`, `lib/libdartaotlugat_helper.so`, about 9 MB). `sqlite3` is pinned at 3.9.2 by copying `lugat_core`'s lock file.
- `HelperClient` starts the helper on the first request, restarts it after it exits, writes requests one at a time (parallel `write_all_async` calls fail with "Stream has outstanding operation"), and answers only the newest request per op.
- The popup: 420×640, fixed, closes on an outside click or Esc. Search runs on every change from 2 characters, Enter searches at once; a tap on the Ottoman spelling copies it (the scripts dialog is out of scope); a tap on another result searches it. Çeviri runs 300 ms after typing stops; a tap on an underlined word opens `Yazımlar`; a long press on the output copies it. Licenses: LÜGÂT, version, the site link (opens the browser), a `Dark mode` switch. Dark mode follows the system `color-scheme` until changed, then is stored in `~/.config/lugat/gnome-extension.json`.
- Ottoman text uses the system's Arabic font (CSS prefers `Noto Naskh Arabic`, `Amiri`); nothing is installed into the user's fonts (user choice). The look is close to the app, not identical (user accepted).
- `tools/build_gnome_ext.py` compiles the helper, assembles `lugatapp/build/gnome/lugat@lugatapp/` (extension files, `version-name` from pubspec, `icon.png` from the splash logo, `icons/translate-symbolic.svg` from the Flutter SDK's Material Icons font, `helper/`, `lugat.db`) and zips it (about 12 MiB). Install: `gnome-extensions install --force lugatapp/build/gnome/lugat@lugatapp.shell-extension.zip`, then log out and in; it is in `enabled-extensions`. extensions.gnome.org would reject the zip because it contains a binary, so distribution is local only.
- `helper.js` can be tested outside the Shell with `gjs -m` (it imports only Gio/GLib); `ui.js` and `extension.js` only run inside GNOME Shell (`node --check --input-type=module` checks syntax).
- Shell gotchas: `ClutterText.coords_to_position` returns a UTF-8 byte index plus trailing, not a character offset. `PopupMenu.Switch` handles its own clicks; inside a button, make it non-reactive. GNOME Shell's JS (e.g. `popupMenu.js`) can be read from `/usr/lib/gnome-shell/libshell-51.so` with `strings -n 1` (`gresource` is not installed); mutter sources: the GitHub mirror `raw.githubusercontent.com/GNOME/mutter/<branch>/...` (gitlab.gnome.org raw returns 406).

## Website hosting
- `lugat-site/` is deployed to Cloudflare Pages (`lugathome`) with `wrangler pages deploy lugat-site --project-name lugathome --branch main --commit-dirty=true`. Direct upload, no git integration. Claude deploys only when the user says "deploy et".
- The Flutter web app is served at `/app/` (`lugathome.pages.dev/app/`, user decision 2026-12-06). `tools/build_site_app.py` builds it with `--base-href /app/` (memory-capped) and copies `lugatapp/build/web` to `lugat-site/app/` without source maps. That folder is gitignored, so run the script before a deploy that should ship app or DB changes. It fails if a file exceeds Cloudflare Pages' 25 MiB limit (`lugat.db` is about 21 MB). Pages itself redirects `/app` to `/app/`, so `_redirects` has no rule for it.
- The site nav links to the app (`Web'de kullan` / `Use on the web`), and the privacy pages have a "Web sürümü" / "Web version" section.
