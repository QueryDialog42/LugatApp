"""Builds the generated assets of the lugat-site license and privacy website.

Writes into the site folder (default lugat-site/ in the repo root):
  assets/fonts/   Commissioner and Crimson Pro subset to Latin and Turkish
                  letters as WOFF, with their OFL.txt
  assets/         logo circle and favicons from lugatapp/assets/app_logo_duz.png
  licenses/       OFL.txt, FONTLOG.txt or LICENSE.txt of every bundled app font, and the
                  Flutter NOTICES of the latest release build as plain text

The HTML pages and site.css are written by hand and are not touched. Every
output is deterministic, so repeated runs give identical files.

Build the release first so the NOTICES are current:
  cd lugatapp && systemd-run --user --scope -p MemoryMax=3G fvm flutter build apk --release

Usage: tools/.venv/bin/python tools/build_site_assets.py [--out lugat-site]
"""

import argparse
import gzip
import shutil
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

import build_icons

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "lugatapp"
FONTS = APP / "assets/fonts"
NOTICES = APP / "build/app/intermediates/flutter/release/flutter_assets/NOTICES.Z"
REQUIRED_PACKAGES = ("package_info_plus", "sqlite3", "path_provider", "url_launcher", "material_ui")

WEB_FONTS = {
    "commissioner": ("Commissioner-VariableFont.ttf", "commissioner.woff"),
    "crimson_pro": ("CrimsonPro-VariableFont_wght.ttf", "crimson-pro.woff"),
}
UNICODES = [
    *range(0x20, 0x7F),
    *range(0xA0, 0x180),
    0x11E, 0x11F, 0x130, 0x131, 0x15E, 0x15F,
    0x2BB, 0x2BC, 0x2BE, 0x2BF,
    0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2026, 0x2192, 0x21C4,
]
LOGO_PX = 192
FAVICON_PX = (32, 180)


def _subset_font(source, target):
    options = subset.Options()
    options.flavor = "woff"
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.name_languages = ["*"]
    options.notdef_outline = True
    font = TTFont(source, recalcTimestamp=False)
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=UNICODES)
    subsetter.subset(font)
    font.flavor = "woff"
    target.parent.mkdir(parents=True, exist_ok=True)
    font.save(target, reorderTables=True)
    print(f"wrote {target}")


def _copy(source, target):
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, target)
    print(f"wrote {target}")


def _web_fonts(out):
    for directory, (ttf, woff) in WEB_FONTS.items():
        _subset_font(FONTS / directory / ttf, out / "assets/fonts" / woff)
        _copy(FONTS / directory / "OFL.txt", out / "assets/fonts" / f"{directory}-OFL.txt")


def _font_licenses(out):
    for directory in sorted(p for p in FONTS.iterdir() if p.is_dir()):
        for name in ("OFL.txt", "FONTLOG.txt", "LICENSE.txt"):
            if (directory / name).exists():
                _copy(directory / name, out / "licenses" / directory.name / name)


def _notices(out):
    if not NOTICES.exists():
        raise SystemExit(f"missing {NOTICES}: build the release APK first")
    text = gzip.decompress(NOTICES.read_bytes()).decode("utf-8")
    missing = [p for p in REQUIRED_PACKAGES if f"\n{p}\n" not in f"\n{text}"]
    if missing:
        raise SystemExit(f"stale NOTICES, missing {missing}: rebuild the release APK")
    target = out / "licenses/third_party_notices.txt"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text, encoding="utf-8")
    print(f"wrote {target}")


def _logos(out):
    logo = build_icons._logo()
    circle = build_icons._circle(logo, build_icons._background(logo))
    for px, name in ((LOGO_PX, "logo.png"), *((p, f"favicon-{p}.png") for p in FAVICON_PX)):
        target = out / "assets" / name
        target.parent.mkdir(parents=True, exist_ok=True)
        build_icons._splash_logo(logo, circle, px).save(target, format="PNG", optimize=True)
        print(f"wrote {target}")


def main():
    parser = argparse.ArgumentParser(description="Builds the lugat-site assets.")
    parser.add_argument("--out", type=Path, default=ROOT / "lugat-site")
    out = parser.parse_args().out.resolve()
    _web_fonts(out)
    _font_licenses(out)
    _logos(out)
    _notices(out)


if __name__ == "__main__":
    main()
