"""Builds the Flutter web app and copies it into the lugat-site website.

The app is served at /app/ (e.g. lugathome.pages.dev/app/), so it is built
with --base-href /app/ and copied to <out>/app/. That folder is generated and
gitignored; run this script before every deploy that should ship app changes.

Source maps, wasm symbols and the renderer files the build never loads are
not copied, and the DB is shipped as lugat.db.gz (see build_common.py). Every
file is checked against the Cloudflare Pages limit of 25 MiB per file.

The DB (lugatapp/assets/db/lugat.db) is gitignored and must be built first.

Usage: tools/.venv/bin/python tools/build_site_app.py [--out lugat-site] [--skip-build]
"""

import argparse
import subprocess
import sys
from pathlib import Path

from build_common import APP, ROOT, check_sizes, copy_web_build, require_db

BUILD = APP / "build/web"
BASE_HREF = "/app/"


def _build():
    command = [
        "systemd-run", "--user", "--scope", "-p", "MemoryMax=3G",
        "fvm", "flutter", "build", "web", "--release", f"--base-href={BASE_HREF}",
    ]
    print(" ".join(command))
    subprocess.run(command, cwd=APP, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", type=Path, default=ROOT / "lugat-site")
    parser.add_argument("--skip-build", action="store_true", help="copy the existing lugatapp/build/web")
    args = parser.parse_args()

    require_db()
    if not args.skip_build:
        _build()
    index = BUILD / "index.html"
    if f'<base href="{BASE_HREF}">' not in index.read_text(encoding="utf-8"):
        sys.exit(f"error: {index} was not built with --base-href {BASE_HREF}")
    target = args.out.resolve() / "app"
    copy_web_build(BUILD, target)
    if not check_sizes(target):
        sys.exit(1)


if __name__ == "__main__":
    main()
