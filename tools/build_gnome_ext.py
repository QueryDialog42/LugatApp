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
web/splash/logo.png), helper/ (the CLI bundle) and lugat.db, and zips it as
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
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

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
