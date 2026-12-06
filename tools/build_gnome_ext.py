"""Builds the Lügât GNOME Shell extension.

The extension (gnome_extension/lugat@lugatapp) puts the Lügât logo in the top
panel. Clicking it opens a popup menu, like other panel menus: it stays in
place, keeps its size and closes on a click outside. The menu holds the
phone app's search, Çeviri and license pages and a dark mode switch, drawn
with St. Searches go to the bundled helper (packages/lugat_helper), which
answers from the dictionary DB with the same lugat_core code as the app, so
everything works offline.

This script compiles the helper with `fvm dart build cli`, then assembles
lugatapp/build/gnome/lugat@lugatapp/ with the extension's files, metadata.json
(with version-name from lugatapp/pubspec.yaml), icon.png (from
web/splash/logo.png), icons/translate-symbolic.svg (the phone app's
Icons.translate glyph, drawn from the Flutter SDK's Material Icons font, with
its license), helper/ (the CLI bundle) and lugat.db, and zips it as
lugatapp/build/gnome/lugat@lugatapp.shell-extension.zip.

The zip holds a binary, so extensions.gnome.org would reject it; it is meant
for local installs only. Nothing is published:

    gnome-extensions install --force lugatapp/build/gnome/lugat@lugatapp.shell-extension.zip
    gnome-extensions enable lugat@lugatapp

On Wayland, log out and back in after installing so GNOME Shell loads it.

The DB (lugatapp/assets/db/lugat.db) is gitignored and must be built first.

Usage: tools/.venv/bin/python tools/build_gnome_ext.py [--skip-build]
"""

import argparse
import json
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "lugatapp"
DB = APP / "assets/db/lugat.db"
HELPER = ROOT / "packages/lugat_helper"
BUNDLE = HELPER / "build/cli/linux_x64/bundle"
SOURCE = ROOT / "gnome_extension/lugat@lugatapp"
UUID = "lugat@lugatapp"
OUT = APP / "build/gnome" / UUID
ZIP = APP / "build/gnome" / f"{UUID}.shell-extension.zip"
LOGO = APP / "web/splash/logo.png"
ICON_SIZE = 64
TRANSLATE_ICON = "translate"


def _build():
    command = [
        "systemd-run", "--user", "--scope", "-p", "MemoryMax=3G",
        "fvm", "dart", "build", "cli",
    ]
    print(" ".join(command))
    subprocess.run(command, cwd=HELPER, check=True)


def _version():
    for line in (APP / "pubspec.yaml").read_text(encoding="utf-8").splitlines():
        if line.startswith("version:"):
            return line.split(":", 1)[1].strip().split("+")[0]
    sys.exit("error: no version in lugatapp/pubspec.yaml")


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


def _assemble():
    if OUT.exists():
        shutil.rmtree(OUT)
    shutil.copytree(SOURCE, OUT)
    metadata = json.loads((OUT / "metadata.json").read_text(encoding="utf-8"))
    metadata["version-name"] = _version()
    (OUT / "metadata.json").write_text(
        json.dumps(metadata, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    shutil.copytree(BUNDLE, OUT / "helper")
    shutil.copy(DB, OUT / "lugat.db")
    with Image.open(LOGO) as logo:
        logo.resize((ICON_SIZE, ICON_SIZE), Image.Resampling.LANCZOS).save(OUT / "icon.png")
    _write_material_icon(TRANSLATE_ICON, OUT / f"icons/{TRANSLATE_ICON}-symbolic.svg")


def _zip():
    ZIP.unlink(missing_ok=True)
    with zipfile.ZipFile(ZIP, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(OUT.rglob("*")):
            if path.is_file():
                archive.write(path, path.relative_to(OUT))
    files = sum(1 for p in OUT.rglob("*") if p.is_file())
    print(f"wrote {ZIP}: {files} files, {ZIP.stat().st_size / 1024 / 1024:.1f} MiB")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--skip-build", action="store_true", help="reuse the existing helper bundle")
    args = parser.parse_args()

    if not DB.is_file():
        sys.exit(f"error: {DB} is missing; build the DB first")
    if not args.skip_build:
        _build()
    if not (BUNDLE / "bin/lugat_helper").is_file():
        sys.exit(f"error: {BUNDLE} has no lugat_helper binary")
    _assemble()
    _zip()


if __name__ == "__main__":
    main()
