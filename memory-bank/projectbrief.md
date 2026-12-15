# Project Brief — Lügât

Free, fully offline Ottoman Turkish → Turkish dictionary app for ordinary Turkish speakers.

## Scope
- Flutter/Dart; Android first (min SDK as low as Flutter allows); iOS optional later. A Flutter web build is served at `lugathome.pages.dev/app/` (added 2026-12-06, user request). The same web build also ships as a browser extension (Chrome and Firefox/Zen, MV3), and a GNOME Shell extension shows the dictionary in a top-panel popup menu (both 2026-12-06, user request). The browser extension is local only. The GNOME extension is being prepared for extensions.gnome.org (2026-12-07, user request): the EGO zip holds only JS/CSS/icons, and the helper + DB ship separately as a GitHub release asset with `install.sh`, which the user installs with a command shown in the popup (2026-12-15, user decision after the EGO review; the "İndir ve kur" button is gone).
- UI language: Turkish only. UI design comes from the user as HTML later. Until then, build only an unstyled scaffold.
- Offline search: no server, no runtime AI, no analytics, ads, accounts or IAP. The only runtime network call is the startup update check against the GitHub releases API (user decision 2026-12-06).
- Distribution: private GitHub repo, GitHub releases / F-Droid APK, optionally Google Play (personal dev account).

## Core requirements
1. Search accepts Arabic-script Ottoman, Latin with vowels (`kalem`), and Latin consonants only (`klm`). Consonant-only search is the most important feature. Limit: 50 results.
2. Each result shows: Arabic-script spelling, Latin transcription with diacritics, Turkish meanings, word class/etymology if available, and source attribution. (User decision 2026-12-05: source attribution is shown on the license screen reached from the drawer, not per result.) Entries without a Latin form get a "çevrilemedi" warning.
3. Accent-insensitive (`lazım` finds `lâzım`); voicing-insensitive at syllable ends (`kitap` finds `kitâb`). Display always keeps the source spelling.
4. Suffix-aware search: rule-based, validated against DB roots, never blind truncation.
5. SQLite asset, copied to the documents directory on first run; `sqlite3` + `sqlite3_flutter_libs`.
6. Ranking by orthographic closeness, not meaning. The exact order must be confirmed with the user before it is locked.

## Delivery phases
0 questions ✅ · 1 source research ✅ · 2 data pipeline (in progress) · 3 Dart core package (3a ✅, 3b in progress) · 4 Flutter scaffold + DB + search · 5 HTML design → Flutter · 6 performance, APK size, offline check, license screen, release docs.
