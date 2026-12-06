"""Builds the Flutter web app and copies it into the lugat-site website.

The app is served at /app/ (e.g. lugathome.pages.dev/app/), so it is built
with --base-href /app/ and copied to <out>/app/. That folder is generated and
gitignored; run this script before every deploy that should ship app changes.

Source maps are not copied. Every file is checked against the Cloudflare Pages
limit of 25 MiB per file, because the dictionary DB is close to it.

The DB (lugatapp/assets/db/lugat.db) is gitignored and must be built first.

Usage: tools/.venv/bin/python tools/build_site_app.py [--out lugat-site] [--skip-build]
"""

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "lugatapp"
BUILD = APP / "build/web"
DB = APP / "assets/db/lugat.db"
BASE_HREF = "/app/"
MAX_FILE_BYTES = 25 * 1024 * 1024


def _build():
    command = [
        "systemd-run", "--user", "--scope", "-p", "MemoryMax=3G",
        "fvm", "flutter", "build", "web", "--release", f"--base-href={BASE_HREF}",
    ]
    print(" ".join(command))
    subprocess.run(command, cwd=APP, check=True)


def _copy(target):
    if target.exists():
        shutil.rmtree(target)
    shutil.copytree(BUILD, target, ignore=shutil.ignore_patterns("*.map"))


def _check(target):
    files = [p for p in target.rglob("*") if p.is_file()]
    too_big = [p for p in files if p.stat().st_size > MAX_FILE_BYTES]
    total = sum(p.stat().st_size for p in files)
    print(f"wrote {target}: {len(files)} files, {total / 1024 / 1024:.1f} MiB")
    for path in too_big:
        print(f"error: {path} is {path.stat().st_size / 1024 / 1024:.1f} MiB, over 25 MiB", file=sys.stderr)
    return not too_big


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", type=Path, default=ROOT / "lugat-site")
    parser.add_argument("--skip-build", action="store_true", help="copy the existing lugatapp/build/web")
    args = parser.parse_args()

    if not DB.is_file():
        sys.exit(f"error: {DB} is missing; build the DB first")
    if not args.skip_build:
        _build()
    index = BUILD / "index.html"
    if f'<base href="{BASE_HREF}">' not in index.read_text(encoding="utf-8"):
        sys.exit(f"error: {index} was not built with --base-href {BASE_HREF}")
    target = args.out.resolve() / "app"
    _copy(target)
    if not _check(target):
        sys.exit(1)


if __name__ == "__main__":
    main()
