# Active Context (2026-12-15)

## GNOME extension: D-Bus instead of spawn (2026-12-15, EGO review of 0.1.3, not committed)
- The reviewer (JustPerfection, extensions.gnome.org/review/79560) asked to remove every spawn command and to talk to the app over D-Bus, and pointed to the AI rule (the developer must be able to explain the code; no unnecessary code).
- User decisions: the user installs the helper from a terminal (the "İndir ve kur" button and `installer.js` are gone; supersedes 2026-12-09); no support for the old stdin/stdout protocol, because EGO never approved a version.
- Done: helper as a D-Bus service, `helper.js` rewritten, `install.sh` registers the service, install card with a copyable command, one extension zip, docs. Details: techContext.md, progress.md.
- Clean first-time install done in the user's session (2026-12-15): activation also works on dbus-broker.
- The user confirmed the popup works after a logout. Version 0.1.6+6 (user request): files in `lugatapp/build/release-0.1.6/`: `github/` (APK, helper archive, Chrome zip, English notes, SHA256SUMS) and `gnome/` (extension zip, `review-reply.md`). Only the GNOME parts differ from 0.1.5. Checks: lugat_core 334, helper 12, app 123 tests; the card's command run on the new archive.
- Left to the user: commit and push (on request), a walk through the JS files, the GitHub release v0.1.6, then the EGO upload. Site not rebuilt. The GitHub release with the new `lugat-helper-linux-x64.tar.gz` must come before the EGO upload, because the card's command downloads `releases/latest`.

## Second optimization pass (2026-12-13, user request, applied and pushed; site deployed as `e3a26950`)
- Audit and patch: `OPTIMIZATIONS.md`. Details and numbers: progress.md, "Second optimization pass". A security audit of the pronoun diff came first and found nothing.
- Commits on `main`: `a2ede1a` pronouns, `b05e455` DB schema 3, `edf75b2` web/Android/Chrome, `dc3bd10` GNOME and `completion()`.
- All platforms rebuilt as 0.1.5+5. The DB has schema 3: never pair it with older code.
- Installed locally: the EGO build of the extension and the helper, both 0.1.5. The new popup shows after a logout.
- Release 0.1.5 files: `lugatapp/build/release-0.1.5/` (APK, helper archive, EGO zip, Chrome zip, English release notes, SHA256SUMS).
- APK fix (2026-12-13): `build.gradle.kts` leaves out the libraries of ABIs missing from `--target-platform`. The ARM-only APK had a lone `lib/x86_64/libdartjni.so`, so x86 devices would install it and crash.
- Left to the user: logout and a look at the popup, the phone test (an update from 0.1.5 or older must replace the DB), the GitHub release. `ui.js`, `metadata.json` and README give the new helper download size, about 11 MB.

## Çeviri: Latin→Ottoman alternatives only from the DB (2026-12-10/12, done, confirmed by the user in the GNOME extension, committed)
- User report: Çeviri offered spellings that do not exist ("dilbilgisi açısından mümkün olan tüm alternatifleri göstermesin"). User rule: an alternative is shown only if the DB writes the same word another way; kâf-ı nûnî alternatives stay. User choices: Latin→Ottoman only; keep the izafet `نامۀ` form.
- Done in `_spellWord` (`_sameWord`: same root by `latinAccentKey`, same suffix analysis). Details and eval numbers in progress.md, "Çeviri: Latin→Ottoman alternatives only from the DB".
- User rule (2026-12-12): `seni` is always `سنی`, never `Senî'` `سنیع`, in search and Çeviri (`DictionarySearch.alwaysTurkish`).
- The GNOME extension answers from the compiled helper: after a `lugat_core` change run `build_gnome_ext.py --helper`, `lugat-helper/install.sh`, then `pkill -x lugat_helper`; a logout alone shows nothing new. Installed locally on 2026-12-12 (VERSION 0.1.4, same code as 0.1.5).
- Version 0.1.5+5 (2026-12-12, user request): `lugat.apk`, `lugat-site/app`, `chrome_extension`, `lugat-helper-linux-x64.tar.gz` and the EGO zip rebuilt; `seni` checked in headless Chromium on the site build. Committed (`a56435f` maddah, `0f95e0a` Çeviri + version), not pushed. Site deployed (`082b1b26`). Left to the user: push, the GitHub release v0.1.5 with `lugat.apk` and `lugat-helper-linux-x64.tar.gz`, the phone test. The user confirmed the GNOME extension works.
- Fixed on 2026-12-12 (user request): `onu` → `اونی` and `سنی` → `seni` first, both directions and both screens; all platforms rebuilt as 0.1.5+5. Committed (`a2ede1a`), site not redeployed. Details: progress.md, "Pronouns `onu`, `سنی`, `sana`, `sizi`". The same day also `sana`, `bana`, `sizi`, `benden`, `sizden`.

## GNOME "İndir ve kur" button (2026-12-09, done, confirmed by the user, committed)
- Question from the user: must users really unpack the helper tarball by hand? Answer: EGO bans binaries inside the zip but allows downloads on an explicit user action; only AGENTS.md's offline rule required the manual step. User decision: the extension downloads it itself. This reverses the 2026-12-08 "no download button" decision. AGENTS.md now lists this as the second allowed network call.
- New `installer.js` (`HelperInstaller`, `HELPER_ARCHIVE`, `HELPER_URL`): only on a tap of "İndir ve kur", Soup 3 streams `releases/latest/download/lugat-helper-linux-x64.tar.gz` into `~/.cache/lugat/download/` (progress from Content-Length), `tar xzf`, `sh lugat-helper/install.sh`, and always deletes the folder. States `idle/downloading/installing/done/failed`; Turkish errors (`İndirilemedi (HTTP …)`, `İndirilen dosya açılamadı`, install.sh's own `Hata: …`). `destroy()` cancels it in `disable()`.
- `ui.js` install card: the copyable terminal command is gone. The button shows "İndir ve kur (yaklaşık 13 MB)" / "İndiriliyor… %N" / "Kuruluyor…" / "Tekrar dene" with the error above it, plus the Shell `Spinner` (`ui/animation.js`) while busy, when it is not clickable. The "İndirme sayfası" link stays for a manual install. On success: `refreshFonts()`, both stored queries re-sent (`_retryQueries`), and the in-panel toast "Sözlük kuruldu", or on the next popup open if the popup was closed (`_pendingToast`, `notify::mapped`).
- User feedback during the work: a system notification (`Main.notify`) was rejected ("extension içinden"), so it was removed; the user asked for the spinner. Final user verdict: "işte şimdi istediğim gibi oldu".
- Docs: `metadata.json` description (button, ~13 MB, the only network use; the clipboard sentence no longer mentions the install command), README install steps (button first, manual command as an alternative) and privacy paragraph, `install.sh` header, `build_gnome_ext.py` docstring (every release must attach the asset under this exact name).
- Checks: gjs tests of `installer.js` with temporary XDG dirs (local server: success with progress, 404, broken archive; real GitHub asset 0.1.3), EGO zip rebuilt (12 files), `node --check`, lugat_core analyze clean and 324 tests pass. User tested in the Shell after re-logins.
- Local state: the EGO build is installed; `~/.local/share/lugat` is the button-installed release 0.1.3. Backups: `~/.local/share/lugat.bak` (the user's own newer local helper build with the kâf-ı nûnî fixes and fonts) and `~/.local/share/lugat.release` (copy of 0.1.3). Restore with `rm -rf ~/.local/share/lugat ~/.local/share/lugat.release && mv ~/.local/share/lugat.bak ~/.local/share/lugat`.
- Release 0.1.4 built on 2026-12-09 (user request): `lugatapp/build/gnome/lugat@querydialog42.github.io.ego.shell-extension.zip` (12 files), `lugatapp/build/gnome/lugat-helper-linux-x64.tar.gz` (13.2 MiB, VERSION 0.1.4, tested through the installer), `lugatapp/build/lugat.apk` (44.2 MiB, versionCode 4, release-signed). Left for the user: attach `lugat.apk` and the helper tarball under these exact names to a GitHub release marked latest, and upload the EGO zip. An EGO reviewer may still question downloading a binary; the manual install is the fallback.

## Current focus
Phase 5: translating the user's HTML design ("Top-Anchored with Recent") into Flutter. The user tests every change on their phone (SM-N950F, Android 9) and asks for changes. Done so far: tokens/theme, search bar, EntryHeader, search rule "written like the query", the step-4 changes (prompt, app bar, debug mode, dark mode, splash, back button, Ottoman scripts dialog with font choice), steps 5–12: the derived Ottoman spelling of an inflected query, shown in the header while the ResultTile keeps the root, and step 13: long press copies the Ottoman spelling with an accent-colored AppToast, and step 14: wide dialog samples shrink instead of wrapping, step 15: the -dık participle is written with د, step 16: a sülüs sample (Lugat Sülüs, patched Layla Thuluth) in the scripts dialog, step 17: tapping an entry in a ResultTile searches its Latin spelling (else Arabic), and step 18 (2026-12-06): the empty-screen prompt rotates through six texts every 5 s, the old one fading out before the next fades in (examples in parentheses on their own line), and the search bar accepts at most 100 characters (waiting for the phone test), and step 19 (2026-12-06): an inflected Ottoman query shows its derived Latin form in `EntryHeader.Latin` (`كتابلرمدن` → `kitâblarımdan`; the root's Latin spelling when a suffix has no Latin form), confirmed working on the phone by the user (2026-12-06). Details are in progress.md.

Version 0.1.5+5 since 2026-12-12; before that 0.1.4+4 (2026-12-08, user request "bütün platformlarda version numarasını 0.1.4 yap"): only `lugatapp/pubspec.yaml` holds it; the Chrome extension manifest, GNOME `metadata.json` `version-name`, helper `VERSION`/README take it from there at build time (`tools/build_common.py` `app_version`). Builds not rerun yet. Latest work (2026-12-09): the GNOME extension's "İndir ve kur" button; done, confirmed by the user, committed; see "GNOME \"İndir ve kur\" button". Before that (2026-12-08, late night): kâf-ı nûnî shown as a kef everywhere with its ڭ spelling in Çeviri `Yazımlar` (none in Rık'a), ڭ built for Sülüs and fixed for Ta'lik, and GNOME extension size/spacing changes; confirmed by the user, uncommitted; see "Kâf-ı nûnî, Ottoman fonts and GNOME extension sizes". Before that (2026-12-08, evening): the GNOME extension's Ottoman text now starts from the right (RTL fix); done, confirmed by the user ("Tamam, çalışıyor"), uncommitted; see "GNOME extension: RTL Ottoman text". Before that (2026-12-08): GNOME extension Ottoman font choice on the Lisanslar page, and DejaVu Sans as a font on every platform; confirmed by the user and committed (`a5cb1da`), site not deployed; see "GNOME extension: Ottoman font choice". Before that (2026-12-07, later): the GNOME extension prepared for extensions.gnome.org; see "GNOME extension on extensions.gnome.org". Before that (2026-12-07): optimization pass applied (see "Optimization pass" below and progress.md), `--panel` runner mode removed, version 0.1.3+3, site deployed (`8ea13bc1`), all uncommitted. Before that (2026-12-06, late evening): security audit of the `material_ui` migration (Secure), Flutter pinned to 3.50.2 in the three `.fvmrc` files, `third_party_notices.txt` regenerated, and the site deployed (`5d847bd2`), all uncommitted; see "Browser and GNOME Shell extensions". Before that: a browser extension and a GNOME Shell extension; see the next section. Before that the Çeviri screen learned Arabic/Persian grammar (terkîbler); see "Çeviri: Arabic and Persian grammar".

## Kâf-ı nûnî, Ottoman fonts and GNOME extension sizes (2026-12-08, done, confirmed by the user, uncommitted)
Current state after a run of user requests in one session (the user confirmed the end result: "Tamam oldu", "Güzel!"):
- Display rule (`lugat_core`): `ottomanDisplay` writes ڭ as keheh before the final-kef rule, so ڭ shows as a plain kef everywhere (medial ک, final ك); copying gives the shown kef form. `ottomanDisplayKeepingKafINuni`, `hasKafINuni`. `SqliteDictionary.transliterate` puts each ڭ spelling right after its kef form in `WordView.options`, same reading, de-duplicated. User choice: the ڭ alternative appears only in Çeviri `Yazımlar`, not on dictionary cards.
- Per font: the ڭ spelling is drawn in the chosen font. Rık'a: no ڭ option at all ("rikada kafınuni yalnızca kef ile gösterilir") — `WordView/SentenceView.withoutKafINuni()`; app `chosenFontHidesKafINuni` + `_shown`; extension `_shownAnswer()` (a font change clears `_chosen`). An earlier Noto Naskh fallback for ڭ was removed.
- Fonts (`tools/build_fonts.py`): Aref Ruqaa maps U+06AD to kaf (unchanged). Noto Nastaliq Urdu keeps its own ڭ (kef + three dots) with the inner stroke `SharetKafNS` dropped from its isolated/final decompositions (GSUB lookups 187/191) — the user had called the stroked shape wrong; version `3.009-lugat1`, FONTLOG, source in `data/raw/fonts/` (sha256 `98a4787f…`). Lugat Sülüs gets a built ڭ: `threedotsabove` (theh's three 4-point contours) + `.nuni` composites of its five kaf glyphs (offsets in `SULUS_KAF_FORMS`; initial and medial dots above the upper stroke, final/isolated dots above the inner mark), added to isol/init/medi/fina and to every Coverage/ClassDef of the mset lookups; hdmx/LTSH/VDMX dropped; version `2.0-lugat2`. Checks: build checks per font; all 414 Arabic-script DB values with ڭ shape as their ك word plus dots (Ta'lik) or with `.nuni` kaf (Sülüs); renders were looked at. Site license pages, `lugat-site/licenses/` FONTLOGs, pubspec FONTLOG asset, `tokens.dart` docs and AGENTS.md updated.
- GNOME extension sizes and spacing: all `font-size`s about +15% and popup 460×680 ("Font size çok küçük"). Sülüs +10px via root class `lugat-thuluth` (`_applyFontClass`) and `lugat-font-sample-thuluth`. Ottoman Çeviri output +15px (`.lugat-translate-ottoman` 47px, Sülüs 57px). Leading spaces so the first kef's stroke is not cut off: `_ottomanLead()` = three spaces before Ottoman labels in Ta'lik; the Ottoman Çeviri output starts with `RLM + TRANSLATE_LEAD` (three spaces) in every font. Copied text has no spaces. Not done in the Flutter app; the Latin Çeviri output is unchanged.
- Tests: lugat_core 324 (`ottoman_display_test`, new `word_view_test`), app 122 (real-DB `kalemin` test, Ta'lik/Rık'a widget tests), helper 9. Installed locally: helper rebuilt with `build_gnome_ext.py --helper` + `install.sh`, fonts copied to `~/.local/share/lugat/fonts/`, `ui.js`/`stylesheet.css` copied to the installed extension. Not committed; site not deployed; EGO zip and helper tarball must be rebuilt before a release.
- Known data quirk, unchanged: the transliterator reads `سنك` as `seniñ` and `سنڭ` as `senin`.

## GNOME extension: RTL Ottoman text (2026-12-08, done, confirmed by the user, uncommitted)
- User report: "osmanlıca olan Translation sağdan başlamalı ama soldan başlıyor". Every `label(..., {rtl: true})` was left-aligned (Çeviri output, tile Arabic/vocalized lines, `Yazımlar` options, font previews); the header looked right only because its button is `x_align END`.
- Cause, measured in a headless GNOME Shell: St re-reads `text-align` from CSS on every style change and resets `ClutterText.line_alignment` (default LEFT), so the `Pango.Alignment.RIGHT` set in JS never held. Claude's first fix (RTL text direction + RLM, still JS alignment) failed the user's test for this reason.
- Fix in `ui.js` / `stylesheet.css`: RTL labels get the class `lugat-rtl` (`.lugat-rtl { text-align: right; }`), `set_text_direction(RTL)` and a leading U+200F RLM, so a Çeviri output that starts with an unfound Latin word stays an RTL paragraph. `_renderTranslate` starts the markup with the RLM and the tap ranges at its 3 UTF-8 bytes. Copied text has no RLM (`_copy` reads `h.ottoman` / `_resultText()`).
- Installed by copying `ui.js` and `stylesheet.css` into `~/.local/share/gnome-shell/extensions/lugat@querydialog42.github.io/`; the user tested after a re-login: "Tamam, çalışıyor". The EGO zip must be rebuilt (`build_gnome_ext.py --ego`) before the next upload.
- EGO-A-005 (`St.Clipboard` at `ui.js:413` of the uploaded zip) is a manual-review notice, not a rejection: the clipboard is write-only, only on user taps, and declared in the description. Advice given: change nothing, optionally explain it in a reviewer note; never route around it (e.g. `Meta.Selection`).

## GNOME extension: Ottoman font choice (2026-12-08, done, confirmed by the user, committed `a5cb1da`)
- User request: offer the Ottoman fonts in the GNOME extension, chosen on the Lisanslar page. Plan: `/home/batug/.claude/plans/memory-bank-gnome-extension-i-jaunty-gem-of-01763909-139b-4bba-90e4-3023d518998f.md`.
- User decisions: no network (no download button; superseded on 2026-12-09 by the "İndir ve kur" button); the fonts ship in the helper package and `install.sh` installs them. The chosen font applies where the app's `ottomanTextStyle` does.
- Step 1 (verified by Claude): `build_gnome_ext.py` puts `fonts/` into the helper package and the local full build; `install.sh` copies it. Step 2: `fonts.js`, the `ottoman-font` key, the Lisanslar font list, the inline font style. gjs tests: all 5 fonts register and Pango draws with them; ڭ stays in Aref Ruqaa (drawn as ك).
- First user test (2026-12-08): every font looked the same and choosing did nothing. Cause: St rejects a `font-family` list with more than one quoted name, so the inline style and the stylesheet's Ottoman lines were ignored. Fixed by writing the names unquoted (checked with St outside the Shell); reinstalled.
- Second user test (2026-12-08): the fonts work, but "default font geri getirilmiyor". The user asked to add the font used before the font choice to every platform. That font was DejaVu Sans: the broken CSS fell back to the system font Adwaita Sans, and fontconfig drew Arabic with DejaVu Sans (Bold in the 600-weight header). User decision: the GNOME default is DejaVu Sans; the app, web and browser extension keep Noto Naskh as default; DejaVu Sans becomes an option everywhere.
  - Step A (GNOME, done): DejaVu Sans 2.37 (official release zip; `DejaVuSans.ttf`, `DejaVuSans-Bold.ttf`, `LICENSE.txt` = Bitstream Vera/Arev license, DejaVu changes public domain) in `lugatapp/assets/fonts/dejavu_sans/`; `fonts.js` lists it first as `dejavu` (default, "Nesih · DejaVu Sans", both faces registered); schema default `dejavu`; stylesheet Ottoman lines `DejaVu Sans, Noto Naskh Arabic, Amiri, serif`; helper package 13.2 MiB. The user's saved `ottoman-font` was reset to the default by Claude.
  - Step B (app, web, browser extension, site license pages; done): `LugatFonts.dejavuSample` (`DejaVuSans`, Regular only, lazy via `LazyFonts`), `ScriptSample('Nesih', dejavuSample, 'DejaVu Sans', 'dejavu')` after Amiri in `OttomanScriptsDialog.samples`, pubspec assets (`DejaVuSans.ttf`, `LICENSE.txt`); tests updated (Rık'a is now sample index 2; 5 samples); app analyze clean, 119 tests pass. Site license pages (tr/en): the intro now says all fonts except DejaVu Sans are OFL, plus a DejaVu Sans card; `build_site_assets.py` also copies `LICENSE.txt` (`lugat-site/licenses/dejavu_sans/LICENSE.txt`). `lugat-site/app` rebuilt (51 files, 32.2 MiB) and the browser extension rebuilt; NOT deployed (deploy only on "deploy et"). The integration test `font_persist_test.dart` (now `.at(2)`) was not run (needs a device).
- User test (2026-12-08): GNOME after a re-login, phone, local web (`tools/.venv/bin/python -m http.server 8000 --directory lugat-site`, `/app/`), the browser extension in Zen and the license pages: "tamam, bir sorun yok".
- Installed locally (EGO zip + helper with fonts in `~/.local/share/lugat/`).
- Left: commit (only when the user asks); deploy the site (only on "deploy et": `lugat-site/app` and the license pages are rebuilt but not live); for the next release, attach the new `lugat-helper-linux-x64.tar.gz` (13.2 MiB, now with `fonts/`) to the GitHub release and re-upload the EGO zip.

## GNOME extension on extensions.gnome.org (2026-12-07, steps 1–3 done, uncommitted)
- User request: publish the GNOME extension so users can install it from extensions.gnome.org (EGO). Plan: `/home/batug/.claude/plans/memory-bank-bu-projeyi-nas-l-federated-willow-of-aded9ba8-08fc-42af-ab37-6a93f68d1273.md`.
- User decisions: the EGO zip carries only JS/CSS/icons; the helper + DB ship as a GitHub release tarball with `install.sh` (not an AUR package, not a JS port). UUID chosen by Claude on the user's request: `lugat@querydialog42.github.io`. License: GPL-3.0-or-later for `gnome_extension/` only.
- Done: helper lookup + "kurulu değil" card (step 1), `build_gnome_ext.py --ego/--helper` + `install.sh` (step 2), UUID/LICENSE/SPDX/description (step 3), README section "GNOME masaüstünde kullan" + privacy sentence (step 4). The user tested after a re-login: the card, copying, the download link, installing the helper without a re-login, dark mode: all fine.
- shexli fixes (GSettings dark mode, signal disconnect, clipboard declared in the description): the user tested after a re-login and confirmed they work (2026-12-07). The EGO zip is ready to upload.
- Left for the user: attach `lugat-helper-linux-x64.tar.gz` to the GitHub release (every later release too, since the card links `releases/latest`), create an EGO account, upload the `.ego.shell-extension.zip` at extensions.gnome.org/upload/, wait for review. Commit README only once EGO has approved, because it tells users to search EGO.

## Optimization pass (2026-12-07, applied, uncommitted)
- User request: an optimization audit for phone, web and the extensions, written to `OPTIMIZATIONS.md` (repo root), then "apply all". Decisions: keep `en_index` in the bundled DB; remove the unused `--panel` runner mode (done).
- Applied:
  - `CachedDictionarySearch` (LRU 1024) for Çeviri only: a live re-run went 18.9 → 1.5 ms (AOT, desktop).
  - The web/extension DB ships as `lugat.db.gz`. `db_open_web.dart` inflates it with `DecompressionStream`, falls back to the plain asset in debug, and loads it in parallel with `sqlite3.wasm`.
  - `tools/build_common.py` prunes `*.map`/`*.symbols` and the unused skwasm/wimp files (guarded by `_flutter.buildConfig`).
  - The 4 scripts-dialog fonts load on demand (`LazyFonts`).
  - A web-only 120 ms live-search debounce.
  - Spawn backoff in the GNOME `helper.js`.
  - `EntryView` display getters shared by the app and `lugat_helper`.
  - `tools/build_release_apk.py` (ARM only, 62.9 → 43.8 MiB).
  - `05_bundle_db.py --slim` (opt-in; keeps `en_index`).
- Checks: lugat_core 312, app 119, helper 9 pass; analyze clean everywhere.
- Version bumped to `0.1.3+3` (user request "sürümleri v0.1.3", 2026-12-07, uncommitted). The pubspec is the only source; the extensions take it at build time. The site's `/app/` was rebuilt and deployed with it (`8ea13bc1`, 2026-12-07; `version.json` says 0.1.3, build 3). The static pages show no version, per the user's rule. The GitHub release tag for the update check should be `v0.1.3`.
- Site rebuilt with `build_site_app.py` (49 files, 31.5 MiB, DB as `lugat.db.gz`) and deployed by Claude on 2026-12-07 (`6cf34efb`). A local search on `/app/` was checked first; the live site was not checked from Claude's shell.
- Not done yet:
  - the phone test (scripts dialog fonts, Çeviri typing)
  - the Roboto fallback font the web engine requests (the user must add it, Apache-2.0, under `lugatapp/web/assets/fonts/fallback/roboto/v32/`)

## Browser and GNOME Shell extensions (2026-12-06)
- User question: can the project also be a Linux/GNOME or Chrome extension? The user meant a GNOME Shell extension, not a desktop app. Chrome only on two conditions: no harm to the app or the web support, and no test release.
- Browser extension: done and committed by the user (`5246719` "browser extension support added"). The user tested it in Zen and was happy with it. It is the web build in a separate phone-sized popup window, with the Lügât logo as icon. Details in techContext.md, "Browser extension".
- GNOME: the user first chose a real panel menu with an approximate look (St). Then, because the browser extension and GNOME should share one design, they chose the Flutter Linux app in a borderless panel window (`--panel` mode in `lugatapp/linux/runner/my_application.cc`). After trying it, they wanted a real popup like clipboard-indicator instead: fixed in place, not resizable, closing on an outside click. So it was rebuilt with St, accepting a look close to, not identical with, the app.
  - Steps done, one at a time with confirmation:
    1. Display code moved from the app into `lugat_core/dictionary_view.dart` (user choice over copying it). App behavior unchanged.
    2. `packages/lugat_helper` JSON-lines CLI (9 tests pass on the real DB).
    3. St popup (`gnome_extension/lugat@lugatapp/`) and `tools/build_gnome_ext.py`.
  - Installed locally and in `enabled-extensions`. Committed by the user (`5587f6b` "GNOME extension support added", `cfe46de` memory bank).
  - First user test: "güzel çalışıyor ama bazı sorunları var". The 4 problems were fixed (uncommitted) and the user confirmed after a re-login: "Sorun çıkmadı". Details in progress.md, "GNOME Shell extension".
  - Scope chosen by the user: search, Çeviri, licenses and a dark mode switch; no Ottoman scripts dialog; the system Arabic font, nothing installed. Details in techContext.md, "GNOME Shell extension".
- First IDE auto-fix (the user's accident), reverted on the user's request: it was committed in `5587f6b`/`cfe46de` and reverted in `2df549d`. It was partial (`material_ui: any`, `main.dart` left on Flutter's Material, so `ThemeMode`/`ThemeData` clashed; three tests back on the pre-move API).
- Material → `material_ui` migration, second time (2026-12-06, uncommitted): all 25 files that imported `package:flutter/material.dart` (lib, test, integration_test, `main.dart` included) now import `package:material_ui/material_ui.dart`. `pubspec.yaml` has `material_ui: ^1.12.0`. The lock adds `material_ui 1.12.0`, `cupertino_ui 1.1.7`, `intl 0.20.3` and `flutter_localizations`, and raises the Flutter floor to 3.47.0. This removes the 25 `deprecated_member_use` infos (Flutter 3.50 deprecates `material.dart`).
  - Security audit by Claude (user request, 2026-12-06), result Secure. The packages are official (`flutter/packages` repo), with their sha256 pinned in the lock. They have no build hooks and no network code: `dart:io` appears only for `Platform`, so the offline rule holds.
  - Verified by the user: `fvm flutter analyze` "No issues found!", `fvm flutter test` 116 pass.
  - Flutter pinned (user request, 2026-12-06, uncommitted): the `.fvmrc` of `lugatapp`, `packages/lugat_core` and `packages/lugat_helper` now say `3.50.2` instead of `stable`. Details in techContext.md. Afterwards lugat_core analyze was clean with 309 tests passing, and the app analyze was clean with 116 tests passing.
  - `third_party_notices.txt` regenerated (user request, 2026-12-06, uncommitted; deployed in `5d847bd2`): a release APK was built on 3.50.2 (`fvm flutter build apk --release`, 3 GB cap), then `tools/build_site_assets.py` was run. Added: `material_ui`, `cupertino_ui`, `intl`, `vector_math`. `flutter_localizations` falls under the Flutter SDK license. Only the notices file changed; fonts and logos are byte-identical. `REQUIRED_PACKAGES` in the script now includes `material_ui`, so NOTICES from a build before the migration are rejected as stale.
- Open:
  - The unused `--panel` mode in `my_application.cc`: removed on the user's request (2026-12-07, uncommitted); the runner is byte-identical to its state before `5587f6b`, and `fvm flutter build linux --release` succeeds.
  - Not committed: the `material_ui` migration (25 files, `pubspec.yaml`, `pubspec.lock`). Commit only when the user asks. The 4 GNOME fixes and the first auto-fix revert were committed in `2df549d`.

## Çeviri: Arabic and Persian grammar (2026-12-06, steps 1–2 done, step 2 waiting for the phone test)
- User request: the Çeviri screen must handle Arabic grammar such as `Sahibü'l-Hayrât ve'l-hasenât.`, Ottoman ⇄ Latin. Plan: `/home/batug/.claude/plans/memory-bank-the-translation-m-atomic-kahan-of-808484a5-2be8-4768-9b09-bd66c93d2592.md`. Four steps, one at a time, stopping for the phone test after each:
  1. Arabic article (`'l-`, `ve'l-`, `bi'l-`, `li'l-`, sun letters): done, confirmed on the phone by the user.
  2. Persian izafet: done, waiting for the phone test.
  3. Persian conjunction ü/u: next.
  4. Arabic tenvin -en (`tesadüfen` ⇄ `تصادفاً`): needs the user's choice on writing the tenvin mark ً.
- User decisions:
  - Article: the Latin connecting vowel follows vowel harmony (back → u, front → ü: `Sâhibü'l-`, `Dâru's-`); the DB sources are split 50/50.
  - A lone `و` is the conjunction `ve` (first option; `vav`, `u` follow). Step 3 keeps `ve` first.
  - Izafet: Latin two-way `-ı/-i` (`-i` after a silent h, `-yı/-yi` after ا/و); Ottoman silent ه unchanged first, `ۀ` second; after a consonant the izafet is never added in Ottoman → Latin. An unwritten izafet on ه/ة is offered only as the last option (`نامه همایون` → `Nâme` … `Nâme-i`) when another word follows.
  - Ranking (after the phone report `نامه همایون` → `nâma hümâyûn`): exact hits rank first in Çeviri, even without senses. Accepted cost: `كتابى` → `Kitâbî` first, `kitâbı` second.
- Eval, BOUN test split, first right: Latin → Ottoman 63.9% (before) → 69.4%, Ottoman → Latin 58.1% → 64.1%.
- Phone test for step 2: `cd lugatapp && fvm flutter run --release`, then `edebiyât-ı cedîde`, `nâme-i hümâyûn` (tap: نامه / نامۀ), `ma'nâ-yı`, `نامۀ همایون`, and `نامه همایون` (tap: `Nâme-i` last).
- Uncommitted at this update: all of steps 1–2 (`arabic_article.dart`, `izafet.dart`, `sentence_transliteration.dart`, tests, memory bank). Details: progress.md, "Çeviri: Arabic article constructions" and "Çeviri: Persian izafet".

## Çeviri screen and "Ek bekleniyor" (2026-12-06, done; the user has used the screen on the phone)
- User request: a section where a whole sentence is typed in Ottoman or Latin letters and written in the other script. It shows spelling only, never meanings; spelling accuracy comes first. Plan: `/home/batug/.claude/plans/let-s-put-a-translation-prancy-lantern-of-ef8abcac-134e-4698-bbfb-05461aa54f84.md`.
- User decisions:
  - The screen opens from an app-bar icon (`Icons.translate`, tooltip `Çeviri`) on the search screen, in the current style.
  - Ambiguous words show the best spelling, dotted-underlined; a tap lists the others.
  - Unknown words are kept as typed, in red. Nothing is guessed letter by letter.
  - No frequency ranking for now (CHURRO made it worse; LATOC and the UD Latin side were declined).
  - All six UD BOUN suffix-spelling fixes were applied.
- Later the same day, in the user's words:
  - "Normal kelime aramada" a query cut off inside a suffix (`yapd`) must not say "bulunamadı". It now shows `yapd-` with the meta `Ek bekleniyor` (wording accepted by the user).
  - The Çeviri result is drawn in the highlight color. `accent` (#4B3621) is unreadable on the dark background, so `primary` is used; the user agreed to keep `primary`.
  - Every Ottoman option in the spellings sheet shows its Latin reading.
- Commits on `main`: `3b67766` (Çeviri, suffix fixes, Ek bekleniyor), `9bc58fb` (translator added: color and readings).
- Details: progress.md, "Çeviri" sections.

On 2026-12-05/06 the app was prepared for Google Play (name, package id, icons, splash logo, store listing, version on the license page); see "Play preparation" below.

Between steps 15 and the next UI step, two data/search changes landed: compound verbs (`yardım etmek`) are read as noun + auxiliary, and the DB grew from 16,763 to 73,082 entries with public-domain dictionary headwords. Both are described below and in progress.md.

## Startup speed (2026-12-06, done, waiting for the phone test)
- The `Sözlük hazırlanıyor…` screen is gone: the search screen is the first frame and the DB opens behind it (a query typed meanwhile runs when it is ready). Details in progress.md.
- Phone test: `cd lugatapp && fvm flutter run --release` (debug builds start slowly). Optional numbers: `fvm flutter run --profile --trace-startup` → `build/start_up_info.json`.
- Open: the Linux integration test `app_test` fails at `قلمدن` → `kalem` (pre-existing).

## Play preparation (2026-12-05, done, waiting for the phone test)
- The user asked for: app name `Lügât`, a Play-compliant description, `lugatapp/assets/app_logo.jpeg` as the app icon. While planning, the user chose to change the package id to `com.gencoproducts.lugatapp` and store listings in Turkish + English.
- Done: display name on every platform, package id, `tools/build_icons.py` (Android legacy + adaptive, iOS, 512 px Play icon), fastlane listings `lugatapp/android/fastlane/metadata/android/{tr-TR,en-US}/`. Details in progress.md.
- Follow-up (2026-12-05): the logo source is now `lugatapp/assets/app_logo_duz.png`; the splash shows the logo's circle (transparent outside) centered above the LÜGÂT title, 20 dp gap, both themes. Generated by `tools/build_icons.py`.
- Follow-up (2026-12-06): the license page shows `LÜGÂT` in the app bar title's color and weight (primary, bold), with `Sürüm 0.1.0 (1)` under it (`package_info_plus`). The version cannot go under "Powered by Flutter" without a custom license page; the user chose under the name.
- Phone test: uninstall the old `com.example.lugatapp` first (the new id installs as a separate app; settings reset), then `cd lugatapp && fvm flutter run`. Check the launcher name `Lügât`, the new icon, the recents title, the splash logo in both themes, and `LÜGÂT` + version on the license page.
- Description (2026-12-06, user request): the app is described as "Osmanlı Türkçesi imlâ kılavuzu" (EN "Ottoman Turkish spelling guide"), not "sözlük", in the site's licenses lead (TR/EN), pubspec `description` and the fastlane listing. New titles: `Lügât: Osmanlıca İmlâ Kılavuzu` (30 chars, Play limit) and `Lügât: Ottoman Spelling Guide`. The listing's sources paragraph now points to lugathome.pages.dev instead of the in-app license page. Not changed (the user did not pick them): the site meta descriptions and the privacy pages' "sözlük uygulaması" wording.
- Version: the user bumped pubspec to `0.1.1+1` (2026-12-06, uncommitted); the license page reads it at runtime, so it shows `Sürüm 0.1.1 (1)`.
- Still missing for Play: feature graphic, screenshots, privacy policy URL, Data safety form, release signing key, AAB.

## License and privacy website (2026-12-06, step 1 done, waiting for the user's review)
- User request: move all licenses to a website, now `lugat-site/` in the repo root (the user moved it there from `../lugat-site` on 2026-12-06), same colors, two pages: licenses and privacy. Answers: TR + EN; the in-app license page is later replaced by a link to the site (step 2, done the same day, see below); no developer name or contact on the pages (the user enters them in Play Console).
- Plan: `/home/batug/.claude/plans/memory-bank-t-m-lisanslar-bul-smooth-minsky-of-1769b194-7870-4d31-ae0a-312228e9bd76.md`.
- Site: static HTML/CSS, no JS, no external resources (the web app under `/app/`, added later the same day, is the only part with scripts; see "Web version on the site"). Turkish `licenses-tur.html` and `privacy.html`, English `en/licenses.html` and `en/privacy.html`, `index.html` (redirect to licenses-tur.html). Colors are the `LugatColors` light/dark tokens via `prefers-color-scheme`.
- User rule (2026-12-06): site file names are English. The Turkish pages were renamed from `lisanslar.html`/`gizlilik.html`; `_redirects` sends the old URLs (with and without `.html`) to the new ones with 301.
- Generated assets: `tools/build_site_assets.py` (subset Commissioner/Crimson Pro WOFF, logo/favicons via `build_icons.py`, font OFL/FONTLOG copies, Flutter NOTICES from the release build as `licenses/third_party_notices.txt`). Needs a fresh `fvm flutter build apk --release` first; two runs give identical files.
- The site adds the data attribution the app never showed (Wiktionary CC BY-SA, public-domain headwords, CHURRO CC BY 4.0 with the EMNLP 2025 citation from the HF card) and states the DB is CC BY-SA 4.0.
- Privacy claims rest on: the release manifest requests only INTERNET, used solely by the startup update check (`UpdateCheck`, one GET to api.github.com, Android only; user decision 2026-12-06, always on, no opt-out), settings.json holds only themeMode/ottomanFont, no search history, clipboard only on long press.
- User rule (2026-12-06): the site shows no app version anywhere (removed from all four pages); the privacy pages keep only the last-updated date.
- Step 2 needs the hosting URL (GitHub Pages under the user's account is likely, unconfirmed). Keep OFL/FONTLOG files in the APK when the page becomes a link.

## License page → site link (2026-12-06, step 2 done, waiting for the phone test)
- The site is live at `https://lugathome.pages.dev` (a Cloudflare Pages domain; the user set up the hosting).
- User request: delete the licenses from LicensesScreen and put the site link under "Powered by Flutter". User choice: the tap opens the phone's browser (url_launcher), not copy or plain text.
- `LicensesScreen` no longer uses Flutter's `LicensePage`: an empty AppBar (back arrow), then `LÜGÂT`, `Sürüm …`, `Powered by Flutter`, the underlined primary-colored link `lugathome.pages.dev` (`LicensesScreen.siteLink`), then the Debug/Dark mode switches. `openUrl` is injectable for tests.
- `main.dart` no longer registers the font OFL/FONTLOG texts; the files stay bundled as assets (OFL needs the license with each copy).
- Release manifest still requests no permissions (checked after adding url_launcher); the `https` VIEW intent is in `<queries>`. The site's privacy pages mention the link; `third_party_notices.txt` was regenerated with url_launcher.

## Web version on the site (2026-12-06, deployed)
- User request: move the web build of the app into lugat-site. Plan: `/home/batug/.claude/plans/bu-uygulaman-n-weble-al-an-humble-liskov-of-b3a361ad-bac8-4d90-8bd4-909006f4881e.md`.
- User choices: served at `/app/` (`lugathome.pages.dev/app/`), existing page URLs unchanged; the build output is not committed (`lugat-site/app/` is gitignored, generated by `tools/build_site_app.py`); a menu link and a privacy update.
- Done: `tools/build_site_app.py` (memory-capped `fvm flutter build web --release --base-href=/app/`, copy without `.map`, 25 MiB per-file check: 60 files, 64.6 MiB, `lugat.db` 21.8 MB); nav link `Web'de kullan` / `Use on the web` on the four pages and in `index.html`; privacy TR/EN: intro covers the web version, new "Web sürümü" / "Web version" section (search in the browser, settings only in localStorage, no update check, no external requests, how to clear), "Bu web sitesi" now says only `/app/` runs scripts. README: new "Web'de kullan" section and a web paragraph under Gizlilik.
- No `_redirects` rule for `/app`: Pages already redirects `/app` → `/app/` for a folder with index.html, and a manual rule risks a loop.
- Checked locally (`http.server` on lugat-site): `/app/` 200 with base href `/app/`, DB/wasm/CanvasKit 200, splash screenshot OK, privacy page shows the new nav and text. A search in the browser has not been checked yet (headless capture shows only the splash).
- Deployed in `5d847bd2` (2026-12-06, rebuilt after the `material_ui` migration). Claude cannot reach pages.dev from its shell, so the user should check a search at `lugathome.pages.dev/app/` and the new `licenses/third_party_notices.txt`.

## Site deploy (user rule, 2026-12-06)
- Hosting: Cloudflare Pages project `lugathome` (`https://lugathome.pages.dev`), direct upload, not connected to git. A commit or push does not update the site.
- Deploy command, run from the repo root: `wrangler pages deploy lugat-site --project-name lugathome --branch main --commit-dirty=true` (`--branch main` is production). Wrangler is installed and logged in on this machine.
- When the user says "deploy et", Claude runs the deploy itself. Do not deploy without that instruction. If the app version or the bundled packages changed, run `tools/build_site_assets.py` first (after a fresh release APK build). If the app code or DB changed, run `tools/build_site_app.py` first.
- Deploys by Claude: 2026-12-06 `59587952` (old Turkish file names), then `6816235d` (English file names + `_redirects`), then `2477ec42` (imlâ kılavuzu lead), then `5d847bd2` (2026-12-06: new `third_party_notices.txt` and `/app/` rebuilt with `tools/build_site_app.py` after the `material_ui` migration; wrangler: 5 new files, 79 already uploaded), then `6cf34efb` (2026-12-07: optimization pass; `/app/` with the gzip DB and pruned files; wrangler: 3 new files, 69 already uploaded), then `8ea13bc1` (2026-12-07: `/app/` rebuilt for version 0.1.3+3).
- curl from Claude's shell to pages.dev gets "connection reset", so the live site cannot be checked from here.

## Sülüs font for the scripts dialog (2026-12-05, step 16, done)
- Layla Thuluth (OFL) is the only free Thuluth font found. Its ی had no init/medi forms (8,393 entries broken). The user chose to patch it.
- `tools/build_fonts.py` builds `Lugat Sulus`: the ی forms are added and the font is renamed under the OFL. The dialog shows `Sülüs · Lugat Sülüs` as the fourth sample.
- After the phone test, the user said ڭ is the only problem in sülüs: always draw it as a plain kef. The build now maps U+06AD to the kaf glyph (final form ك). The text keeps ڭ, and AGENTS.md records the rule.
- Remaining glyph gaps fall back to Noto Naskh (3,083 entries; details in progress.md).
- The user then asked for the same ڭ → ك mapping in Rık'a. `tools/build_fonts.py` now patches Aref Ruqaa too: same name, version `1.003-lugat1`, FONTLOG on the license page. All 252 ڭ entries shape like ك.
- Waiting for the user's phone test of both ڭ changes.

## Meanings for EN-only entries (2026-12-05, in progress)
- User: archaic words must have Turkish meanings; elsewhere do not say "Türkçe anlam yok". Plan: `/home/batug/.claude/plans/memory-bank-kelimelerin-o-unu-steady-reddy-of-890e5626-4679-484d-bc38-3f925b1092fd.md`.
- Decisions: meanings come from Wiktionary en↔tr translation tables (no AI translation), for all 8,389 EN-only entries; form-of entries become `bkz.`; mapped senses carry `needs_human_verification`. Source-tag "archaic" was rejected: only 125 meaning-less entries carry such tags, mostly on spellings.
- Step 1: entries without senses first showed `Kaynak: <name>`; superseded by the user the same day: an entry without a translation shows no meaning line at all (no "Türkçe anlam yok", no source line). `EntryHeaderData.lines` is empty and the header omits the `EntryHeader.senses` section; the result tile shows nothing. Attribution stays on the license screen only.
- Correction: `kalem` (#8480) is an `enwikt` entry, not an index headword, so the pivot step can give it a meaning.
- Step 2 done (measured 2026-12-05): `tools/research/fetch_wikt_translations.py` streamed kaikki English (3,431,211,190 B, 1,499,161 rows → 28,997 rows with tr translations) and kaikki tr.wiktionary Türkçe (334,752,130 B, 323,796 rows → 15,515 with en translations) into `data/raw/wikt_pivot/` (sha256 in `fetch.log.json`). `tools/research/measure_en_pivot.py` measures coverage on the 7,250 non-form-of EN-only entries:
  - loose rules: 4,860 covered, but visibly wrong picks across senses (semere crop → kursak, hâl state → devlet, rabıta tie → senet).
  - `--strict` (head terms stop at determiners; a sense is chosen only if monosemous, confirmed by the tr→en index, or the translation-sense text overlaps the gloss; synonym consensus across ≥2 head terms): 3,437 covered (47%), 4,314 of 11,497 glosses. Remaining errors seen in a 50-entry sample: iğne style → biçem/üslup, dalgınlık abstraction → soyutlama.
  - `kalem` stays uncovered (pen/pencil/reed are ambiguous); mervarid → inci, mahi → balık, çerağ → kandil, ışık.
- User picked the strict rule (2026-12-05).
- Step 3 done: `tools/pipeline/02c_en_pivot.py` (run after 02/02a/02b) rewrites EN-only rows of `merged.jsonl` in place; idempotent (two runs give identical sha256 for `merged.jsonl` and `en_pivot.jsonl`).
  - 3,479 entries got Turkish senses (4,283 senses, tag `en-pivot`, flags `en_pivot_meaning` + `needs_human_verification`, `no_turkish_meaning` removed). Rules: single_sense_confirmed 2,240, sense_overlap 1,127, monosemous 921, synonym_consensus 745.
  - 1,139 form-of/alt-of entries got `bkz.` senses (1,142; empty glosses, `form_of`/`alt_of` = Arabic word only; kaikki `extra` is English and is dropped). Flag `en_pivot_see_also`.
  - 3,813 entries unchanged (still `no_turkish_meaning`, e.g. `kalem`).
  - Provenance adds the en/tr translation tables with line numbers of the original kaikki extracts. Evidence per gloss in `data/staging/en_pivot.jsonl` (contains English glosses; staging only, never displayed). Counts in `en_pivot.log.json`.
  - Checked: the 153 English-looking mapped words are Turkish homographs (kale, hat, yurt).
- Step 4 done (2026-12-05):
  - `04_build_db.py` `meta.sources` lists the translation tables. DB rebuilt and bundled: 47,755,264 B, integrity ok, 0 FK violations, 16,494 senses (5,425 `en-pivot`), 60,132 entries still `no_turkish_meaning`. Run our own pipeline scripts without `python -I` (it drops the script dir, so `04` cannot import `lugat_db`).
  - Checked in the DB: the 20 mapped senses equal to an English gloss are Turkish homographs/loanwords (park, opera, bulgur, Madrid).
  - App: `SenseView.tags`, `isPivotMeaning`, `text` (a reference-only sense reads `bkz. X`). Header and result tiles add `Vikisözlük çevirisinden eşlendi, doğrulanmadı` (`EntryHeaderData.pivotNote`, label style) after the senses when any sense is mapped.
  - User decision: mapped senses do not count in ranking. `SqliteDictionaryIndex` counts only senses whose tags lack `"en-pivot"`, so `klm` stays kalem, kelam, kilim, kelim (kilim would otherwise jump first with its mapped `halı`).
  - Tests: lugat_core 224 pass; app 53 pass (new: pivot note, bkz-only sense, real-DB mervarid → inci and من → bkz. بن). Linux integration test not re-run.
- Step 5 done: `docs/sources.md` §13 and progress.md. The plan is complete; waiting for the user's phone test.
- Test finding (2026-12-05, resolved: the user confirmed the app bar comes back on the phone, so it is a test artifact): `search_screen_test` "scrolling long results down hides the app bar, up shows it" never exercised `floating`: its fixture scrolls at most 68 px, so the 56 px app bar is back without floating. With 8 results the app bar did not return after scrolling up 60 or 120 px in the test. Not checked whether this is a test artifact or a real bug; ask the user what they see on the phone. The test now uses `_ScrollDictionary` (old layout height).

## Data expansion (2026-12-05)
- `osmanlica.github.io` `words.js` indexes four public-domain dictionaries: Kâmûs-ı Türkî (1899-1900), Kâmûs-ı Osmânî (1889-1890), Kâmûsü'l-A'lâm (1889-1898), Lugat-ı Remzi (1888), plus an English-Ottoman lexicon.
- `tools/research/fetch_osmanlica_index.py` → `data/raw/osmanlica_index/words.js` (13,152,297 bytes, sha256 `be6b2e13…`).
- `tools/pipeline/02b_osmanlica_index.py` → `data/staging/osmanlica_index.jsonl`, then appends to `merged.jsonl`. Idempotent: rows with `source == osmanlica_index` are dropped first.
- 56,319 new entries; 19,752 pairs skipped because an existing entry already had the same Arabic root + Latin key. DB 16,763 → 73,082 entries, 733,280 match keys, 45.8 MB.
- These entries carry no meaning (`index_headword`, `no_turkish_meaning`, `needs_human_verification`); only the spelling is shown.
- Dedup keys come from `lugat_core` via `bin/keys.dart --batch` (new `--batch` flag, one JSON line per input). No normalization in Python.
- `04_build_db.py` now accepts `osmanlica_index` in `PRODUCTION_SOURCES` and lists all four sources in `meta.sources`.
- Rejected with reasons in `docs/sources.md` §12: `osmanlica-imla` (no license), `0xdolan` (scraped), Kaggle luggat/Kubbealtı dumps, `apertium-ota` (GPL), az.wiktionary (86 entries), `XyperAI` (not a dictionary). Anadil is pending a license conflict (Kaggle says CC BY 4.0, the site says all rights reserved).

## Compound verbs (2026-12-05)
- User report: `yardım etmek` returned nothing. Cause: the whole query was stripped as one word, so `etmek` became suffixes and produced `یاردمتیمق`.
- `dictionary_search.dart`: `auxiliaryVerbs` = etmek, eylemek, edilmek, olmak, olunmak, kılmak, buyurmak. A multi-word query whose last word strips to one of them is read as noun + auxiliary; the noun is searched alone and `SearchResult.auxiliaryOttoman` carries the auxiliary's spelling.
- Order: exact hits of the whole query, then compound results, then stripped multi-word headwords. `derivedOttoman` is `"<noun spelling> <aux spelling>"`.
- `search_keys.dart`: the Latin skeleton strip is skipped for queries containing a space (it produced `آغزلقتیوب` for `güzel kitap`).
- Verified: `yardım etmek` → `یاردم ایتمك`, `yardım etti` → `یاردم ایتی`, `kabul etmek` → `قبول ایتمك`, `namaz kılmak` → `نماز قیلمق`, `memnun olmak` → the entry first.
- Open: `ediyorum` is spelled `ایتیورم`; the t/d alternation of etmek before a vowel is not handled.

## Latest user decisions (2026-12-05)
- `manyak` was shown as `امنيهکه` (Ümniye + -k, a skeleton strip that ignored vowels). Skeleton stripping now runs only for consonant-only queries; `manyak` returns nothing because no source attests it. Details in progress.md.
- Arabic spellings must never contain Latin letters (`كلمh` for kelime was reported). Broken source rows are dropped, never repaired by guessing; `04_build_db.py` fails if one slips through. Details in progress.md. Waiting for the user's phone check of `kelime`.
- A word-final kef is always shown as `ك` (U+0643). Reported with `semek`: the DB spells it `سمک` (keheh U+06A9), which the font draws like a joining form. `ottomanDisplay` (`packages/lugat_core/lib/src/ottoman_display.dart`) rewrites word-final keheh at display time; `SqliteDictionary` applies it to the spelling, vocalized forms, glosses, `bkz.` targets and the derived form, so copying gives the displayed spelling. DB and keys unchanged. 106 entries end in keheh (3,780 already end in ك). AGENTS.md records the exception. `bin/search.dart` still prints the stored spelling.
- `ş` and `s` are never the same: `mahser` must not return `mûhiş`. The `ş`→`s` fold is gone and the DB keys were rebuilt.
- `maxSuffixes` is 15 in both strippers, the suffix count of `muvaffakiyetsizleştiricileştireveremeyeceklerimizdenmişcesine`.
- Verb derivation uses the stem without the infinitive.
- The infinitive is always written with the kaf of its vowel: `-mak` → `مق`, `-mek` → `مك`.
- A word-final n of the genitive and the personal endings is written ڭ.
- `klm` must not list kelime / kalemi / aklâm: skeleton hits must be written like the query.
- The search bar placeholder is `Buradan aratın`. While the field is empty, `Kelime ara (kalem, klm, قلم)` shows alone in the middle of the screen and no results are shown.
- App bar: `LÜGÂT` (renamed from `LÜGAT` on 2026-12-05 by the user), centered, bold, primary; scrolls away (`SliverAppBar(floating: true)`).
- Debug mode switch on the license page; each part gets a reference name in debug mode. The user uses these names to point at parts of the screen.
- Dark mode switch under it, persisted; it replaces the drawer theme toggle.
- Back on the root screen must not close the app.
- Splash: theme background, following the app's saved theme; the logo's circle centered above a bold LÜGÂT (since 2026-12-05, `tools/build_icons.py`).
- Ottoman scripts dialog: shows every font except the one in use (Noto Naskh, Amiri, Aref Ruqaa, Noto Nastaliq Urdu); long press chooses the header font; no close button; ⓘ notice. The current choice does not need a marker.

## Open questions for the user
- Is a hamburger drawer still wanted now that the theme switch lives on the license page?
- Should meaning-less index headwords outrank entries with Turkish senses? `hak` now returns Hâk/hak (no senses) before hakk (15 senses); group order is unchanged.
- The MatchCard ("öneriler") step is next in the plan.
- Earlier, unanswered: the meta line shows the full etymology text (e.g. "Arapça كتاب (kitâb)…"), while the HTML shows only the language (`Arapça`).
- `-cesine` is not in the suffix table and is not attested in the UD BOUN treebank; adding it would let the longest word strip fully. Awaiting the user's decision.
- poss1sg `-im` is written `م`, so `kalemlerimin` gives `قلملرمڭ`, not `قلملریمڭ`. Choosing `یم` needs a vowel/consonant rule for the variant; a length tie-break was tried and reverted because it broke `کتابمدن`.

## Done in step 5 (2026-12-05)
- `bin/export_keys.dart`: `merged.jsonl` → `data/staging/keys/latin_voicing.txt` (7,636 keys) and `arabic_root.txt` (7,858 keys). Measured.
  - 36 Arabic keys come from entries filled from English Wiktionary. They are included by user decision and counted separately. (37 entries; `zâl`/`zel` share ذ.)
  - 187 entries have no Arabic key: the 186 flagged entries plus `ء`, whose loose key is empty.
- `bin/strip.dart` CLI: `fvm dart run bin/strip.dart [--keys <dir>] <word>...`. Prints `key`, `exactRoot`, `existsCalls` and `candidates` as JSON.
- New constraint in both strippers: a foreign (Persian/Arabic) suffix never wraps Turkish verbal morphology (slot ≥ nominalizer). It removed the `كلمات` → `كلمک` (-mA + -ات) noise. Cost: Arabic BOUN 85.9/83.0 → 85.7/82.8. The lost tokens were wrong parses, e.g. `اولنان` read as ol-an + -ân.
- `docs/suffix_stripper.md` written (Turkish): rules, slots, constraints, repairs, ranking, CLI, corpus numbers, limits.
- Tests: 154/154 pass at that step (224/224 after the 2026-12-05 data expansion); `fvm dart analyze` is clean.

## Recent user decisions (2026-12-05)
- Keep `export_keys.dart` (Dart). The DB build stays in Python (`03_keys`, `04_build_db`), but keys come from `lugat_core` via `fvm dart run`.
- The Arabic single-letter participle ن (-en) is KEPT (confirmed).
- The root `prompt.md` deletion is intentional. Include it in the next commit.
- Git (2026-12-06): the user commits on their own. Everything through the license-page version is committed (`241cdcb` logo added: the MainActivity move; `91068f5` logo added and other packages added: the rest of the Play preparation, including memory-bank). Uncommitted: the pubspec version bump and this memory-bank update.
- Earlier decisions still in force:
  - kitab/kitap (t/d, g/k, c/ç) match each other; display keeps the source spelling
  - no single-letter voice suffixes
  - `kalemki` → `kalem` via `conj-ki`
  - roots only in the DB
  - Arabic lean merges پ/ب and چ/ج, not ژ/ز
  - no remote and no push

## Observations from real data
- Latin stripping works where the root exists: kitâbı/kitabı/kitapta/Kitâb'dan → kitap, ağzı → ağız, rengi → renk, hakkı → hakk.
- `kalem` used to be absent; it is EN-only entry #8480 (`قلم`, no Turkish senses; corrected 2026-12-05). `قلمدن` still gives a wrong but grammatical parse (`قل` gûl + م + دن) because the stripper prefers the longer root; skeleton search covers the rest.
- `hak` now returns Hâk/hak (index headwords, no senses) before hakk (15 senses): meaning-less exact matches outrank meaningful skeleton matches. Group order is unchanged; whether this is wanted is an open question.
- `ktbdn` now ranks İktibâd above kitâb, because the stripper prefers the longer root and İktibâd now exists.
- Data error in the source: the entry `م` has transliteration `lam`, but it should be "mim" (unverified from memory). Put it on the human verification list. Do not fix it from memory.

## Next steps
0. GNOME extension: done, confirmed by the user and committed (`2df549d`). EGO preparation (2026-12-07) done and tested, uncommitted; next: the user's GitHub release upload and EGO submission. The `--panel` mode was removed (2026-12-07, uncommitted). The `material_ui` migration is uncommitted (analyze clean, 116 tests pass).
1. Wait for the user's feedback from the phone (Çeviri screen, Ek bekleniyor, Play preparation, splash, license page).
   - Web version on the site: deployed (`5d847bd2`); waiting for the user's check of a search at `/app/` and of the new notices.
   - Commit when the user asks: the `material_ui` migration, the three `.fvmrc` pins, `lugatapp/.vscode/settings.json`, `tools/build_site_assets.py`, `lugat-site/licenses/third_party_notices.txt` and the memory bank.
   - Commit the Çeviri color + readings change when the user asks.
   - Remaining transliteration errors on UD BOUN, offered to the user as a later round:
     - root spelling ranked second (`doğru` → `طوغری`);
     - the accusative after a vowel loses a `ی` (`manzarayı` → `منظرهی`);
     - the `etmek` stem `ایت` before a vowel (treebank: `اید`).
   - Play still needs: 1024×500 feature graphic, screenshots, privacy policy URL, Data safety form, release signing key, AAB, and the Debug mode switch hidden or removed.
2. Decide whether meaning-less index headwords should outrank entries with Turkish senses (`hak` now returns Hâk/hak before hakk).
3. Review `data/staging/corpus_candidates.jsonl` (144 CHURRO headwords) before any of them enter the DB.
4. Then the next Phase 5 component: MatchCard for the other results (still the scaffold `_ResultTile`), then layout polish and the license/sources screen.

## Working style
- Every Flutter/Dart command starts with `fvm` (`fvm flutter`, `fvm dart`), including commands given to the user. Details in techContext.md.
- Do not run or install the app on the phone; give the user the commands. No PNG screenshots.
- Reply in Turkish. Deliver one step, then stop for confirmation. Commit/push only when asked.
- Label anything from memory as unverified.
- Use `tools/.venv/bin/python` only, never the system `python3`; once slipped, even for output formatting.
