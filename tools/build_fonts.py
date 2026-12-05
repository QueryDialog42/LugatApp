"""Builds the bundled fonts the app patches: Lugat Sulus and Aref Ruqaa.

Neither font has U+06AD ARABIC LETTER NG (kâf-ı nûnî, ڭ). By the user's choice
it is mapped to the font's own kaf glyph, the one U+0643 uses, so in these
fonts ڭ is drawn as ك in every position. The text keeps ڭ; only these fonts
draw it undotted.

Lugat Sulus is built from Layla Thuluth 2.0 (Mohammed Isam, SIL OFL 1.1).
That font also has no initial or medial form of U+06CC ARABIC LETTER FARSI
YEH, so a ی inside a word is drawn isolated. The script adds those forms to
the `init` and `medi` lookups, reusing the font's own `yehinitial` and
`yehmedial` glyphs, which have the same shape. Because LaylaThuluth is a
Reserved Font Name, the modified font is renamed. Writes
`LugatSulus-Regular.ttf`, `OFL.txt` (the license text from the font's name
table) and `FONTLOG.txt` (the original log plus these changes) to
`lugatapp/assets/fonts/lugat_sulus/`.

Aref Ruqaa 1.003 (SIL OFL 1.1, Reserved Font Name EURM10) keeps its name; only
its version marks the change. Writes `ArefRuqaa-Regular.ttf` and
`FONTLOG.txt` to `lugatapp/assets/fonts/aref_ruqaa/`; its `OFL.txt` is kept.

Inputs, in `data/raw/fonts/` (gitignored):
- `layla-thuluth.zip`, from
  https://fontlibrary.org/assets/downloads/layla-thuluth/51787362b708714d8a4b97fc9eff3c1d/layla-thuluth.zip
- `ArefRuqaa-Regular.ttf`, from
  https://github.com/google/fonts/raw/main/ofl/arefruqaa/ArefRuqaa-Regular.ttf

The output is reproducible.

Usage: tools/.venv/bin/python tools/build_fonts.py
"""

import hashlib
import io
import sys
import zipfile
from pathlib import Path

import uharfbuzz as hb
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data/raw/fonts"
ASSETS = ROOT / "lugatapp/assets/fonts"
KAF_I_NUNI = 0x06AD
KAF = 0x0643
KAF_I_NUNI_WORDS = ("ڭ", "ڭب", "بڭب", "بڭ", "قلملرمڭ", "یالڭز")

SULUS_SOURCE = RAW / "layla-thuluth.zip"
SULUS_SHA256 = "1c0099018515b4257136b5af4bbff99f37dec1f8d0994da3a44aa93f8328664a"
SULUS_OUT = ASSETS / "lugat_sulus"
SULUS_FAMILY = "Lugat Sulus"
SULUS_POSTSCRIPT = "LugatSulus-Regular"
SULUS_VERSION = "Version 2.0-lugat1"
YEH_FORMS = {"init": "yehinitial", "medi": "yehmedial"}
SULUS_FONTLOG_ENTRY = """\
05 December 2026 (LÜGÂT app) Lugat Sulus Version 2.0-lugat1, a Modified Version of LaylaThuluth Version 2.0
- Renamed to Lugat Sulus, because LaylaThuluth is a Reserved Font Name
- Added the initial and medial forms of U+06CC ARABIC LETTER FARSI YEH by
  mapping it to the existing yehinitial and yehmedial glyphs in the init and
  medi lookups; no outline was changed
- Mapped U+06AD ARABIC LETTER NG to the arabickaf glyph, so it is drawn as a
  plain kaf in every position
"""

RUQAA_SOURCE = RAW / "ArefRuqaa-Regular.ttf"
RUQAA_SHA256 = "ceb786d83ba92f35e96efcd8623c2858d288e0c543c8761ba35b1020989464f9"
RUQAA_OUT = ASSETS / "aref_ruqaa"
RUQAA_VERSION = "1.003-lugat1"
RUQAA_FONTLOG = """\
FONTLOG for the Aref Ruqaa font bundled with the LÜGÂT app

This is a Modified Version of Aref Ruqaa Version 1.003 by The Aref Ruqaa
Project Authors (https://github.com/alif-type/aref-ruqaa), taken from
https://github.com/google/fonts/raw/main/ofl/arefruqaa/ArefRuqaa-Regular.ttf
It is licensed under the SIL Open Font License, Version 1.1 (OFL.txt).

ChangeLog

05 December 2026 (LÜGÂT app) Aref Ruqaa Version 1.003-lugat1
- Mapped U+06AD ARABIC LETTER NG to the glyph of U+0643 ARABIC LETTER KAF, so
  it is drawn as a plain kaf in every position; no outline was changed
"""


def _read(path, sha256):
    data = path.read_bytes()
    if hashlib.sha256(data).hexdigest() != sha256:
        sys.exit(f"{path} does not match the expected sha256")
    return data


def _lookups(gsub, tag):
    """The lookup indexes of the GSUB feature [tag]."""
    found = [
        i
        for r in gsub.FeatureList.FeatureRecord
        if r.FeatureTag == tag
        for i in r.Feature.LookupListIndex
    ]
    if not found:
        sys.exit(f"no {tag} feature")
    return found


def _add_yeh_forms(font):
    gsub = font["GSUB"].table
    for tag, glyph in YEH_FORMS.items():
        if glyph not in font.getGlyphOrder():
            sys.exit(f"missing glyph {glyph}")
        subtables = [
            s
            for i in _lookups(gsub, tag)
            for s in gsub.LookupList.Lookup[i].SubTable
            if gsub.LookupList.Lookup[i].LookupType == 1
        ]
        if not subtables:
            sys.exit(f"no single substitution in {tag}")
        if any("farsiyeh" in s.mapping for s in subtables):
            sys.exit(f"{tag} already maps farsiyeh")
        subtables[0].mapping["farsiyeh"] = glyph


def _map_kaf_i_nuni(font):
    """Maps U+06AD to the glyph of U+0643 in every Unicode cmap."""
    kaf = font.getBestCmap().get(KAF)
    if kaf is None:
        sys.exit(f"no glyph for U+{KAF:04X}")
    tables = [t for t in font["cmap"].tables if t.isUnicode()]
    if not tables:
        sys.exit("no Unicode cmap")
    for table in tables:
        if KAF_I_NUNI in table.cmap:
            sys.exit(f"U+{KAF_I_NUNI:04X} is already mapped")
        table.cmap[KAF_I_NUNI] = kaf


def _set_names(font, values):
    names = font["name"]
    for platform in {(r.platformID, r.platEncID, r.langID) for r in names.names}:
        for name_id, value in values.items():
            names.setName(value, name_id, *platform)


def _save(font):
    if "CFF " in font:
        sys.exit("unexpected CFF outlines")
    buf = io.BytesIO()
    font.save(buf)
    return buf.getvalue()


def _shaper(data):
    """Shapes a word in the font [data] and returns its glyph names."""
    font = hb.Font(hb.Face(hb.Blob(data)))
    order = TTFont(io.BytesIO(data)).getGlyphOrder()

    def shape(word):
        buf = hb.Buffer()
        buf.add_str(word)
        buf.guess_segment_properties()
        hb.shape(font, buf, {})
        return [order[i.codepoint] for i in buf.glyph_infos]

    return shape


def _check_kaf_i_nuni(shape):
    """Fails unless every ڭ word shapes exactly like the same word with ك."""
    for word in KAF_I_NUNI_WORDS:
        got, want = shape(word), shape(word.replace("ڭ", "ك"))
        if got != want:
            sys.exit(f"{word}: got {got}, expected {want}")


def _check_yeh(shape):
    """Fails unless ی takes its joined forms."""
    for word, index, glyph in (
        ("یک", 1, "yehinitial"),
        ("بیت", 1, "yehmedial"),
        ("سی", 0, "farsiyehfinal"),
        ("ی", 0, "farsiyehisolated"),
    ):
        got = shape(word)
        if got[index] != glyph:
            sys.exit(f"{word}: expected {glyph} at {index}, got {got}")


def _report(path, data):
    print(f"wrote {path} ({len(data)} bytes, sha256 {hashlib.sha256(data).hexdigest()})")


def build_sulus():
    with zipfile.ZipFile(io.BytesIO(_read(SULUS_SOURCE, SULUS_SHA256))) as archive:
        ttf = archive.read("LaylaThuluth/LaylaThuluth.ttf")
        fontlog = archive.read("LaylaThuluth/FONTLOG.txt").decode("utf-8")

    font = TTFont(io.BytesIO(ttf), recalcTimestamp=False)
    _add_yeh_forms(font)
    _map_kaf_i_nuni(font)
    license_text = font["name"].getDebugName(13)
    for name_id in (16, 17, 21, 22):
        font["name"].removeNames(nameID=name_id)
    _set_names(
        font,
        {
            1: SULUS_FAMILY,
            3: f"{SULUS_POSTSCRIPT}: {SULUS_VERSION}",
            4: SULUS_FAMILY,
            5: SULUS_VERSION,
            6: SULUS_POSTSCRIPT,
        },
    )
    data = _save(font)
    shape = _shaper(data)
    _check_yeh(shape)
    _check_kaf_i_nuni(shape)

    marker = "ChangeLog\n\n"
    fontlog = fontlog.replace("\r\n", "\n")
    if marker not in fontlog:
        sys.exit("FONTLOG has no ChangeLog section")
    fontlog = fontlog.replace(marker, marker + SULUS_FONTLOG_ENTRY + "\n", 1)

    SULUS_OUT.mkdir(parents=True, exist_ok=True)
    path = SULUS_OUT / f"{SULUS_POSTSCRIPT}.ttf"
    path.write_bytes(data)
    (SULUS_OUT / "OFL.txt").write_text(license_text.replace("\r\n", "\n") + "\n")
    (SULUS_OUT / "FONTLOG.txt").write_text(fontlog)
    _report(path, data)


def build_ruqaa():
    font = TTFont(
        io.BytesIO(_read(RUQAA_SOURCE, RUQAA_SHA256)), recalcTimestamp=False
    )
    _map_kaf_i_nuni(font)
    unique = font["name"].getDebugName(3)
    if not unique.startswith("1.003;"):
        sys.exit(f"unexpected unique ID {unique}")
    _set_names(
        font,
        {
            3: unique.replace("1.003;", f"{RUQAA_VERSION};", 1),
            5: f"Version {RUQAA_VERSION}",
        },
    )
    data = _save(font)
    _check_kaf_i_nuni(_shaper(data))

    path = RUQAA_OUT / "ArefRuqaa-Regular.ttf"
    path.write_bytes(data)
    (RUQAA_OUT / "FONTLOG.txt").write_text(RUQAA_FONTLOG)
    _report(path, data)


def main():
    build_sulus()
    build_ruqaa()


if __name__ == "__main__":
    main()
