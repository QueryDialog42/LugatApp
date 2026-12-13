"""Shared steps of the build scripts (build_site_app, build_chrome_ext, build_gnome_ext)."""

import gzip
import json
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "lugatapp"
DB = APP / "assets/db/lugat.db"
MAX_FILE_BYTES = 25 * 1024 * 1024

WEB_DB = Path("assets/assets/db/lugat.db")
"""Where `flutter build web` puts the bundled DB, relative to the build folder."""

DEBUG_FILES = ("*.map", "*.symbols")
"""Source maps and wasm symbol files: never fetched by the app."""

SKWASM_FILES = ("skwasm*", "wimp*")
"""Renderer files that only a dart2wasm (skwasm) build loads."""

WEB_PARAGRAPH_FILES = ("webparagraph",)
"""The CanvasKit variant that only a `preferWebParagraph` config loads."""

ROBOTO_FALLBACK = Path("assets/fonts/fallback/roboto/v32/KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2")
"""The default font the web engine fetches from `fontFallbackBaseUrl`
(web/flutter_bootstrap.js) when no `fonts:` family is named Roboto. Files put
under lugatapp/web/ are copied to the build folder as they are."""

BUILD_CONFIG = re.compile(r"_flutter\.buildConfig = (\{.*?\});\n")


def app_version():
    """The app version from lugatapp/pubspec.yaml, without the build number."""
    for line in (APP / "pubspec.yaml").read_text(encoding="utf-8").splitlines():
        if line.startswith("version:"):
            return line.split(":", 1)[1].strip().split("+")[0]
    sys.exit("error: no version in lugatapp/pubspec.yaml")


def require_db():
    if not DB.is_file():
        sys.exit(f"error: {DB} is missing; build the DB first")


def unused_web_files(build):
    """Patterns of files in the web [build] that the browser never loads.

    The skwasm/wimp renderer files are listed only when no build in
    `_flutter.buildConfig` uses the skwasm renderer, and the webparagraph
    CanvasKit only when the loader call after it does not ask for it.
    """
    text = (build / "flutter_bootstrap.js").read_text(encoding="utf-8")
    match = BUILD_CONFIG.search(text)
    if not match:
        sys.exit(f"error: no _flutter.buildConfig in {build}/flutter_bootstrap.js")
    builds = json.loads(match.group(1))["builds"]
    if any(b.get("renderer") == "skwasm" or b.get("compileTarget") == "dart2wasm" for b in builds):
        return DEBUG_FILES
    unused = DEBUG_FILES + SKWASM_FILES
    if "preferWebParagraph" not in text[match.end():]:
        unused += WEB_PARAGRAPH_FILES
    return unused


def copy_web_build(build, target, extra_skipped=()):
    """Copies the web [build] to [target] without unused files, then replaces
    the DB with `lugat.db.gz`, which `db_open_web.dart` decompresses in the
    browser."""
    if target.exists():
        shutil.rmtree(target)
    skipped = unused_web_files(build) + tuple(extra_skipped)
    shutil.copytree(build, target, ignore=shutil.ignore_patterns(*skipped))
    compress_db(target)
    if not (target / ROBOTO_FALLBACK).is_file():
        print(f"warning: {ROBOTO_FALLBACK} is missing; the web engine's request for it fails on every start "
              f"(add Roboto, Apache-2.0, as lugatapp/web/{ROBOTO_FALLBACK})", file=sys.stderr)


def compress_db(target):
    db = target / WEB_DB
    packed = db.with_name(db.name + ".gz")
    with db.open("rb") as source, packed.open("wb") as raw:
        with gzip.GzipFile(filename="", mode="wb", fileobj=raw, compresslevel=9, mtime=0) as out:
            shutil.copyfileobj(source, out, 1024 * 1024)
    print(f"compressed {db.name}: {db.stat().st_size / 1024 / 1024:.1f} MiB -> {packed.stat().st_size / 1024 / 1024:.1f} MiB")
    db.unlink()


def check_sizes(target):
    """Prints the size of [target]; false when a file is over the 25 MiB
    Cloudflare Pages / extension store limit."""
    files = [p for p in target.rglob("*") if p.is_file()]
    too_big = [p for p in files if p.stat().st_size > MAX_FILE_BYTES]
    total = sum(p.stat().st_size for p in files)
    print(f"wrote {target}: {len(files)} files, {total / 1024 / 1024:.1f} MiB")
    for path in too_big:
        print(f"error: {path} is {path.stat().st_size / 1024 / 1024:.1f} MiB, over 25 MiB", file=sys.stderr)
    return not too_big
