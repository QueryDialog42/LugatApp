"""Builds the Lügât GNOME Shell extension.

The extension (gnome_extension/lugat@querydialog42.github.io) puts the Lügât logo in the top
panel. Clicking it opens a popup menu, like other panel menus: it stays in
place, keeps its size and closes on a click outside. The menu holds the
phone app's search, Çeviri and license pages and a dark mode switch, drawn
with St. Searches go to the bundled helper (packages/lugat_helper), which
answers from the dictionary DB with the same lugat_core code as the app, so
everything works offline.

The extension looks for the helper first in its own folder, then in
~/.local/share/lugat/ (where install.sh puts it). While neither has it, the
popup offers an "İndir ve kur" button that downloads --helper's archive from
the GitHub releases/latest page and runs its install.sh. Every output goes to lugatapp/build/gnome/:

  (no flag)  A local full build: the extension's files, metadata.json (with
             version-name from lugatapp/pubspec.yaml), icon.png (from
             web/splash/logo.png), icons/translate-symbolic.svg (the phone
             app's Icons.translate glyph, drawn from the Flutter SDK's
             Material Icons font, with its license), LICENSE (GPL-3.0-or-later,
             from gnome_extension/LICENSE), helper/ (the CLI bundle
             compiled with `fvm dart build cli`), lugat.db and fonts/, zipped as
             lugat@querydialog42.github.io.shell-extension.zip. It holds a
             binary, so it is for local installs only:
                 gnome-extensions install --force lugatapp/build/gnome/lugat@querydialog42.github.io.shell-extension.zip
  --ego      The same without helper/ and lugat.db, for extensions.gnome.org,
             which accepts no binaries:
             lugat@querydialog42.github.io.ego.shell-extension.zip.
             The zip is checked for ELF files, helper/ and lugat.db.
  --helper   The helper and the DB for users of the extensions.gnome.org
             build: lugat-helper-linux-x64.tar.gz, one lugat-helper/ folder
             with helper/, lugat.db, fonts/ (the Ottoman fonts of the
             phone app's scripts dialog and DejaVu Sans, chosen on the
             extension's Lisanslar page, each with its license file),
             install.sh, VERSION,
             README.txt and third_party_notices.txt (the licenses of the
             Dart SDK and the helper's packages). Attach it to every
             GitHub release under this exact name: the extension's
             install button downloads releases/latest/download/<name>.
             Users can also unpack it and run `sh lugat-helper/install.sh`.

On Wayland, log out and back in after installing so GNOME Shell loads the
extension. Nothing is published by this script.

The DB (lugatapp/assets/db/lugat.db) is gitignored and must be built first
for the full build and --helper.

Usage: tools/.venv/bin/python tools/build_gnome_ext.py [--ego | --helper] [--skip-build]
"""

import argparse
import json
import re
import shutil
import subprocess
import sys
import tarfile
import zipfile
from pathlib import Path

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from PIL import Image

from build_common import APP, DB, ROOT, app_version, require_db

HELPER = ROOT / "packages/lugat_helper"
BUNDLE = HELPER / "build/cli/linux_x64/bundle"
UUID = "lugat@querydialog42.github.io"
SOURCE = ROOT / "gnome_extension" / UUID
LICENSE = ROOT / "gnome_extension/LICENSE"
BUILD = APP / "build/gnome"
OUT = BUILD / UUID
ZIP = BUILD / f"{UUID}.shell-extension.zip"
EGO_OUT = BUILD / "ego" / UUID
EGO_ZIP = BUILD / f"{UUID}.ego.shell-extension.zip"
HELPER_NAME = "lugat-helper"
HELPER_OUT = BUILD / HELPER_NAME
HELPER_TAR = BUILD / f"{HELPER_NAME}-linux-x64.tar.gz"
INSTALL_SH = ROOT / "gnome_extension/install.sh"
SITE_LICENSES = "https://lugathome.pages.dev/licenses-tur.html"
SOURCE_URL = "https://github.com/QueryDialog42/LugatApp"
LOGO = APP / "web/splash/logo.png"
ICON_SIZE = 64
FONTS = APP / "assets/fonts"
OTTOMAN_FONT_DIRS = ["dejavu_sans", "noto_naskh_arabic", "amiri", "aref_ruqaa", "noto_nastaliq_urdu", "lugat_sulus"]
TRANSLATE_ICON = "translate"


def _build():
    command = [
        "systemd-run", "--user", "--scope", "-p", "MemoryMax=3G",
        "fvm", "dart", "build", "cli",
    ]
    print(" ".join(command))
    subprocess.run(command, cwd=HELPER, check=True)


def _flutter_root():
    result = subprocess.run(
        ["fvm", "flutter", "--version", "--machine"],
        cwd=APP, check=True, capture_output=True, text=True,
    )
    return Path(json.loads(result.stdout)["flutterRoot"])


def _write_material_icon(name, target):
    """Writes Flutter's `Icons.<name>` glyph as a symbolic SVG at [target]."""
    sdk = _flutter_root()
    fonts = sdk / "bin/cache/artifacts/material_fonts"
    icons_dart = (sdk / "packages/flutter/lib/src/material/icons.dart").read_text(encoding="utf-8")
    match = re.search(rf"static const IconData {name} = IconData\((0x[0-9a-f]+)", icons_dart)
    if not match:
        sys.exit(f"error: Icons.{name} not found in the Flutter SDK")
    font = TTFont(fonts / "MaterialIcons-Regular.otf")
    glyph = font.getBestCmap()[int(match.group(1), 16)]
    glyphs = font.getGlyphSet()
    units = font["head"].unitsPerEm
    descent = font["hhea"].descent
    pen = SVGPathPen(glyphs)
    glyphs[glyph].draw(TransformPen(pen, (1, 0, 0, -1, 0, units + descent)))
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 {units} {units}">'
        f'<path fill="#2e3436" d="{pen.getCommands()}"/></svg>\n',
        encoding="utf-8",
    )
    shutil.copy(fonts / "MaterialIcons_LICENSE.txt", target.parent / "MaterialIcons_LICENSE.txt")


def _assemble_extension(out):
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(SOURCE, out)
    shutil.copy(LICENSE, out / "LICENSE")
    metadata = json.loads((out / "metadata.json").read_text(encoding="utf-8"))
    metadata["version-name"] = app_version()
    (out / "metadata.json").write_text(
        json.dumps(metadata, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    with Image.open(LOGO) as logo:
        logo.resize((ICON_SIZE, ICON_SIZE), Image.Resampling.LANCZOS).save(out / "icon.png")
    _write_material_icon(TRANSLATE_ICON, out / f"icons/{TRANSLATE_ICON}-symbolic.svg")


def _add_helper(out):
    shutil.copytree(BUNDLE, out / "helper")
    shutil.copy(DB, out / "lugat.db")
    _add_fonts(out / "fonts")


def _add_fonts(target):
    """Copies the Ottoman font dirs, each with its font and license files."""
    for name in OTTOMAN_FONT_DIRS:
        source = FONTS / name
        licensed = (source / "OFL.txt").is_file() or (source / "LICENSE.txt").is_file()
        if not any(source.glob("*.ttf")) or not licensed:
            sys.exit(f"error: {source} needs a .ttf and OFL.txt or LICENSE.txt")
        shutil.copytree(source, target / name)
    listed = re.findall(r"'([^']+\.ttf)'", (SOURCE / "fonts.js").read_text(encoding="utf-8"))
    missing = [p for p in listed if not (target / p).is_file()]
    if not listed or missing:
        sys.exit(f"error: fonts.js lists fonts missing from {target}: {', '.join(missing) or 'none listed'}")


def _zip(out, target):
    target.unlink(missing_ok=True)
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(out.rglob("*")):
            if path.is_file():
                archive.write(path, path.relative_to(out))
    files = sum(1 for p in out.rglob("*") if p.is_file())
    print(f"wrote {target}: {files} files, {target.stat().st_size / 1024 / 1024:.1f} MiB")


def _check_ego_zip(target):
    """Exits if [target] holds a binary, the helper or the DB."""
    problems = []
    with zipfile.ZipFile(target) as archive:
        for name in archive.namelist():
            if name.startswith("helper/") or name == "lugat.db" or name.endswith(".so"):
                problems.append(name)
            elif archive.read(name)[:4] == b"\x7fELF":
                problems.append(name)
    if problems:
        sys.exit(f"error: {target} must not contain: {', '.join(problems)}")


def _package_licenses():
    """The license texts of the packages the helper runs with, by name."""
    result = subprocess.run(
        ["fvm", "dart", "pub", "deps", "--json"],
        cwd=HELPER, check=True, capture_output=True, text=True,
    )
    packages = {p["name"]: p for p in json.loads(result.stdout)["packages"]}
    config = json.loads((HELPER / ".dart_tool/package_config.json").read_text(encoding="utf-8"))
    roots = {
        p["name"]: (HELPER / ".dart_tool" / p["rootUri"]).resolve()
        if not p["rootUri"].startswith("file://") else Path(p["rootUri"][len("file://"):])
        for p in config["packages"]
    }
    seen = set()
    todo = list(packages[HELPER.name]["directDependencies"])
    while todo:
        name = todo.pop()
        if name in seen:
            continue
        seen.add(name)
        todo.extend(packages[name]["dependencies"])
    licenses = {}
    for name in sorted(seen):
        if packages[name]["source"] in ("root", "path"):
            continue
        license_file = roots[name] / "LICENSE"
        if not license_file.is_file():
            sys.exit(f"error: no LICENSE for package {name} at {license_file}")
        licenses[name] = license_file.read_text(encoding="utf-8").strip()
    return licenses


def _write_notices(target):
    rule = "-" * 72
    parts = [
        "Third-party licenses of the Lügât helper (packages/lugat_helper).",
        f"Dart SDK\n\n{(_flutter_root() / 'bin/cache/dart-sdk/LICENSE').read_text(encoding='utf-8').strip()}",
        "SQLite\n\nThe SQLite library (lib/libsqlite3.so) is in the public domain: https://sqlite.org/copyright.html",
        "Fonts\n\nDejaVu Sans (fonts/dejavu_sans/) is under the Bitstream Vera and Arev fonts "
        "license, with the DejaVu changes in the public domain (fonts/dejavu_sans/LICENSE.txt). "
        "The other fonts in fonts/ are licensed under the SIL Open Font License 1.1; "
        "each folder holds its OFL.txt (and FONTLOG.txt where the font was changed).",
    ]
    parts += [f"{name}\n\n{text}" for name, text in _package_licenses().items()]
    target.write_text(f"\n\n{rule}\n\n".join(parts) + "\n", encoding="utf-8")


def _write_readme(target, version):
    target.write_text(f"""Lügât {version}: GNOME Shell eklentisi için sözlük verisi ve yardımcı program

Bu klasör, extensions.gnome.org'dan kurulan Lügât eklentisinin çevrimdışı
aradığı sözlüğü (lugat.db) ve onu açan yardımcı programı (helper/) içerir.

Kurulum (root yetkisi ve internet gerekmez):

    sh lugat-helper/install.sh

Dosyalar ~/.local/share/lugat/ altına kopyalanır. Kaldırmak için o klasörü
silmeniz yeterlidir.

fonts/ klasöründeki Osmanlıca fontlar eklentinin Lisanslar sayfasından
seçilir. Yalnızca GNOME Shell içinde kullanılır, sisteme font olarak
kurulmaz. DejaVu Sans, Bitstream Vera lisansıyla (fonts/dejavu_sans/LICENSE.txt);
diğerleri SIL Open Font License 1.1 ile dağıtılır (fonts/*/OFL.txt).

Sözlük verisi Creative Commons Atıf-AynıLisanslaPaylaş 4.0 (CC BY-SA 4.0)
lisansıyla dağıtılır. Kaynaklar ve atıflar: {SITE_LICENSES}
Yardımcı programın kaynak kodu: {SOURCE_URL} (packages/lugat_helper)
Yazılım bileşenlerinin lisansları: third_party_notices.txt
""", encoding="utf-8")


def _build_helper_archive():
    version = app_version()
    if HELPER_OUT.exists():
        shutil.rmtree(HELPER_OUT)
    HELPER_OUT.mkdir(parents=True)
    _add_helper(HELPER_OUT)
    shutil.copy(INSTALL_SH, HELPER_OUT / "install.sh")
    (HELPER_OUT / "install.sh").chmod(0o755)
    (HELPER_OUT / "VERSION").write_text(version + "\n", encoding="utf-8")
    _write_readme(HELPER_OUT / "README.txt", version)
    _write_notices(HELPER_OUT / "third_party_notices.txt")
    HELPER_TAR.unlink(missing_ok=True)

    def normalize(info):
        info.uid = info.gid = 0
        info.uname = info.gname = ""
        return info

    with tarfile.open(HELPER_TAR, "w:gz") as archive:
        archive.add(HELPER_OUT, arcname=HELPER_NAME, filter=normalize)
    print(f"wrote {HELPER_TAR}: {HELPER_TAR.stat().st_size / 1024 / 1024:.1f} MiB")


def _require_helper(skip_build):
    require_db()
    if not skip_build:
        _build()
    if not (BUNDLE / "bin/lugat_helper").is_file():
        sys.exit(f"error: {BUNDLE} has no lugat_helper binary")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--ego", action="store_true", help="build the extensions.gnome.org zip (no helper, no DB)")
    mode.add_argument("--helper", action="store_true", help="build the helper and DB archive with install.sh")
    parser.add_argument("--skip-build", action="store_true", help="reuse the existing helper bundle")
    args = parser.parse_args()

    if args.ego:
        _assemble_extension(EGO_OUT)
        _zip(EGO_OUT, EGO_ZIP)
        _check_ego_zip(EGO_ZIP)
    elif args.helper:
        _require_helper(args.skip_build)
        _build_helper_archive()
    else:
        _require_helper(args.skip_build)
        _assemble_extension(OUT)
        _add_helper(OUT)
        _zip(OUT, ZIP)


if __name__ == "__main__":
    main()
