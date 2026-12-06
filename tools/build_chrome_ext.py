"""Builds the Flutter web app as an unpacked Chrome (Manifest V3) extension.

The app and its web/ folder are not changed. The web app is built into its
own output folder (lugatapp/build/chrome_web, so lugatapp/build/web used by
build_site_app.py is left alone) and copied to lugatapp/build/chrome_extension.
Only that copy is adapted to the extension rules:

- the inline theme script of index.html moves to theme.js (MV3 forbids inline
  scripts), and the PWA manifest link is dropped;
- the PWA manifest.json, the service worker and source maps are left out;
- an extension manifest.json and background.js are added, and every icon
  (toolbar, favicon, icons/Icon-*.png) is drawn from the Lügât logo
  (web/splash/logo.png) instead of Flutter's default.

Clicking the toolbar icon opens the app in a small phone-sized window, so the
current page stays open; clicking again focuses that window instead of opening
another one. The manifest also loads
in Firefox-based browsers (Firefox uses background.scripts, Chrome uses
background.service_worker). Nothing is published:

- Chrome: chrome://extensions > Developer mode > Load unpacked > the folder.
- Firefox/Zen: about:debugging#/runtime/this-firefox > Load Temporary Add-on
  > the folder's manifest.json (removed when the browser restarts).

The DB (lugatapp/assets/db/lugat.db) is gitignored and must be built first.

Usage: tools/.venv/bin/python tools/build_chrome_ext.py [--skip-build] [--zip]
"""

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "lugatapp"
BUILD = APP / "build/chrome_web"
OUT = APP / "build/chrome_extension"
DB = APP / "assets/db/lugat.db"
BACKGROUND = ROOT / "chrome_extension/background.js"
ICON_SOURCE = APP / "web/splash/logo.png"
ICON_SIZES = (16, 32, 48, 128)
MAX_FILE_BYTES = 25 * 1024 * 1024
SKIPPED = ("*.map", "*.symbols", "flutter_service_worker.js", "manifest.json")

INLINE_SCRIPT = re.compile(r"<script>(.*?)</script>", re.S)
MANIFEST_LINK = re.compile(r'[ \t]*<link rel="manifest"[^>]*>\n?')
EVENT_ATTRIBUTE = re.compile(r"<[^>]*\son[a-z]+\s*=", re.I)


def _build():
    command = [
        "systemd-run", "--user", "--scope", "-p", "MemoryMax=3G",
        "fvm", "flutter", "build", "web", "--release", "--csp",
        "--base-href=/", f"--output={BUILD}",
    ]
    print(" ".join(command))
    subprocess.run(command, cwd=APP, check=True)


def _version():
    for line in (APP / "pubspec.yaml").read_text(encoding="utf-8").splitlines():
        if line.startswith("version:"):
            return line.split(":", 1)[1].strip().split("+")[0]
    sys.exit("error: no version in lugatapp/pubspec.yaml")


def _rewrite_index():
    index = OUT / "index.html"
    html = index.read_text(encoding="utf-8")
    scripts = INLINE_SCRIPT.findall(html)
    if len(scripts) != 1:
        sys.exit(f"error: expected 1 inline script in index.html, found {len(scripts)}")
    (OUT / "theme.js").write_text(scripts[0].strip() + "\n", encoding="utf-8")
    html = INLINE_SCRIPT.sub('<script src="theme.js"></script>', html)
    html = MANIFEST_LINK.sub("", html)
    if INLINE_SCRIPT.search(html) or EVENT_ATTRIBUTE.search(html):
        sys.exit("error: index.html still has inline script")
    index.write_text(html, encoding="utf-8")


def _write_icons():
    icons = {}
    with Image.open(ICON_SOURCE) as source:
        for size in ICON_SIZES:
            name = f"icons/ext-{size}.png"
            source.resize((size, size), Image.Resampling.LANCZOS).save(OUT / name)
            icons[str(size)] = name
        for path in [OUT / "favicon.png", *(OUT / "icons").glob("Icon-*.png")]:
            with Image.open(path) as old:
                size = old.size
            source.resize(size, Image.Resampling.LANCZOS).save(path)
    return icons


def _write_manifest():
    icons = _write_icons()
    manifest = {
        "manifest_version": 3,
        "name": "Lügât",
        "description": "Osmanlıca–Türkçe sözlük",
        "version": _version(),
        "icons": icons,
        "permissions": ["storage"],
        "action": {"default_title": "Lügât", "default_icon": icons},
        "background": {"service_worker": "background.js", "scripts": ["background.js"]},
        "browser_specific_settings": {"gecko": {"id": "lugat@lugatapp"}},
        "content_security_policy": {
            "extension_pages": "script-src 'self' 'wasm-unsafe-eval'; object-src 'self'",
        },
    }
    (OUT / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    shutil.copy(BACKGROUND, OUT / "background.js")


def _check():
    files = [p for p in OUT.rglob("*") if p.is_file()]
    too_big = [p for p in files if p.stat().st_size > MAX_FILE_BYTES]
    total = sum(p.stat().st_size for p in files)
    print(f"wrote {OUT}: {len(files)} files, {total / 1024 / 1024:.1f} MiB")
    for path in too_big:
        print(f"error: {path} is {path.stat().st_size / 1024 / 1024:.1f} MiB, over 25 MiB", file=sys.stderr)
    return not too_big


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--skip-build", action="store_true", help="reuse the existing lugatapp/build/chrome_web")
    parser.add_argument("--zip", action="store_true", help="also write lugatapp/build/chrome_extension.zip")
    args = parser.parse_args()

    if not DB.is_file():
        sys.exit(f"error: {DB} is missing; build the DB first")
    if not args.skip_build:
        _build()
    if '<base href="/">' not in (BUILD / "index.html").read_text(encoding="utf-8"):
        sys.exit(f"error: {BUILD} was not built with --base-href /")
    if OUT.exists():
        shutil.rmtree(OUT)
    shutil.copytree(BUILD, OUT, ignore=shutil.ignore_patterns(*SKIPPED))
    _rewrite_index()
    _write_manifest()
    if not _check():
        sys.exit(1)
    if args.zip:
        archive = shutil.make_archive(str(OUT), "zip", OUT)
        print(f"wrote {archive}")


if __name__ == "__main__":
    main()
