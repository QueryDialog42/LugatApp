"""Builds the bundled fonts the app patches: Lugat Sulus, Aref Ruqaa, Noto
Nastaliq Urdu and Commissioner.

Neither Lugat Sulus nor Aref Ruqaa has U+06AD ARABIC LETTER NG (kâf-ı nûnî,
ڭ). By the user's choice, Aref Ruqaa maps it to its own kaf glyph, the one
U+0643 uses, so in Rık'a ڭ is drawn as ك in every position. Lugat Sulus gets
a ڭ built from its kaf forms and the three dots of its theh outline: new
composite glyphs, joined and positioned by the font's lookups exactly like
the kaf forms they copy.

Noto Nastaliq Urdu draws ڭ as its kaf with three dots, but in the isolated and
final forms it adds the kaf's inner stroke (`SharetKafNS`). By the user's
choice that stroke is dropped, so ڭ is the plain nastaliq kef with three dots
on top, as in its initial and medial forms.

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

Noto Nastaliq Urdu 3.009 (SIL OFL 1.1, no Reserved Font Name) keeps its name
too; version `3.009-lugat1`. Writes
`NotoNastaliqUrdu-VariableFont_wght.ttf` and `FONTLOG.txt` to
`lugatapp/assets/fonts/noto_nastaliq_urdu/`; its `OFL.txt` is kept.

Commissioner 1.012 (SIL OFL 1.1, no Reserved Font Name) is only made smaller:
its slant, flare and volume axes are fixed at their defaults, because the app
and the site vary only the weight. Version `1.012-lugat1`. Writes
`Commissioner-VariableFont.ttf` and `FONTLOG.txt` to
`lugatapp/assets/fonts/commissioner/`; its `OFL.txt` is kept.

Inputs, in `data/raw/fonts/` (gitignored):
- `layla-thuluth.zip`, from
  https://fontlibrary.org/assets/downloads/layla-thuluth/51787362b708714d8a4b97fc9eff3c1d/layla-thuluth.zip
- `ArefRuqaa-Regular.ttf`, from
  https://github.com/google/fonts/raw/main/ofl/arefruqaa/ArefRuqaa-Regular.ttf
- `NotoNastaliqUrdu-VariableFont_wght.ttf`, the unmodified font first
  committed to `lugatapp/assets/fonts/noto_nastaliq_urdu/` (google/fonts,
  `ofl/notonastaliqurdu/`)
- `Commissioner-VariableFont.ttf`, the unmodified font first committed to
  `lugatapp/assets/fonts/commissioner/` (google/fonts, `ofl/commissioner/`)

The output is reproducible.

Usage: tools/.venv/bin/python tools/build_fonts.py
"""

import hashlib
import io
import sys
import zipfile
from collections import Counter
from pathlib import Path

import uharfbuzz as hb
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables import ttProgram
from fontTools.ttLib.tables import otBase, otTables
from fontTools.ttLib.tables._g_l_y_f import (
    ROUND_XY_TO_GRID,
    USE_MY_METRICS,
    Glyph,
    GlyphComponent,
    GlyphCoordinates,
)
from fontTools.varLib import instancer

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data/raw/fonts"
ASSETS = ROOT / "lugatapp/assets/fonts"
KAF_I_NUNI = 0x06AD
KAF = 0x0643
KAF_GLYPH = "arabickaf"
KAF_I_NUNI_WORDS = ("ڭ", "ڭب", "بڭب", "بڭ", "قلملرمڭ", "یالڭز")

SULUS_SOURCE = RAW / "layla-thuluth.zip"
SULUS_SHA256 = "1c0099018515b4257136b5af4bbff99f37dec1f8d0994da3a44aa93f8328664a"
SULUS_OUT = ASSETS / "lugat_sulus"
SULUS_FAMILY = "Lugat Sulus"
SULUS_POSTSCRIPT = "LugatSulus-Regular"
SULUS_VERSION = "Version 2.0-lugat2"
YEH_FORMS = {"init": "yehinitial", "medi": "yehmedial"}
SULUS_FONTLOG_ENTRY = """\
08 December 2026 (LÜGÂT app) Lugat Sulus Version 2.0-lugat2
- Added U+06AD ARABIC LETTER NG as the kaf with three dots: a new glyph
  threedotsabove holds the three dot contours of theh, and composite glyphs
  (arabickaf, kafisolated, kafinitial, kafmedial and arabickaffinal, each
  with threedotsabove, suffixed .nuni) are added to the isol, init, medi,
  fina and mset lookups beside the glyphs they copy; no outline was changed
- Removed the hdmx, LTSH and VDMX tables, which list every glyph

05 December 2026 (LÜGÂT app) Lugat Sulus Version 2.0-lugat1, a Modified Version of LaylaThuluth Version 2.0
- Renamed to Lugat Sulus, because LaylaThuluth is a Reserved Font Name
- Added the initial and medial forms of U+06CC ARABIC LETTER FARSI YEH by
  mapping it to the existing yehinitial and yehmedial glyphs in the init and
  medi lookups; no outline was changed
- Mapped U+06AD ARABIC LETTER NG to the arabickaf glyph, so it is drawn as a
  plain kaf in every position
"""

SULUS_DOTS = "threedotsabove"
SULUS_DOTS_SOURCE = "theh"
SULUS_KAF_I_NUNI = "arabickaf.nuni"
SULUS_KAF_FORMS = {
    "arabickaf": (470, 620),
    "kafisolated": (470, 620),
    "kafinitial": (430, 1280),
    "kafmedial": (430, 1280),
    "arabickaffinal": (330, 740),
}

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


NASTALIQ_SOURCE = RAW / "NotoNastaliqUrdu-VariableFont_wght.ttf"
NASTALIQ_SHA256 = "98a4787f34eb6fde57fb9a1121a8f216301196ab0da98ea110cad581be8abbcd"
NASTALIQ_OUT = ASSETS / "noto_nastaliq_urdu"
NASTALIQ_VERSION = "3.009-lugat1"
NASTALIQ_FONTLOG = """\
FONTLOG for the Noto Nastaliq Urdu font bundled with the LÜGÂT app

This is a Modified Version of Noto Nastaliq Urdu Version 3.009 by The Noto
Project Authors (https://github.com/notofonts/nastaliq), taken from
https://github.com/google/fonts/tree/main/ofl/notonastaliqurdu
It is licensed under the SIL Open Font License, Version 1.1 (OFL.txt).

ChangeLog

08 December 2026 (LÜGÂT app) Noto Nastaliq Urdu Version 3.009-lugat1
- Removed SharetKafNS from the isolated and final decompositions of U+06AD
  ARABIC LETTER NG, so it is drawn as the kaf with three dots on top in
  every position; no outline was changed
"""
COMMISSIONER_SOURCE = RAW / "Commissioner-VariableFont.ttf"
COMMISSIONER_SHA256 = "866b403dd8ab4168858e1e8fca6485eea5c3ea7b99f7342039d083f28d561912"
COMMISSIONER_OUT = ASSETS / "commissioner"
COMMISSIONER_VERSION = "1.012-lugat1"
COMMISSIONER_FIXED_AXES = {"slnt": 0, "FLAR": 0, "VOLM": 0}
COMMISSIONER_FONTLOG = """\
FONTLOG for the Commissioner font bundled with the LÜGÂT app

This is a Modified Version of Commissioner Version 1.012 by The Commissioner
Project Authors (https://github.com/kosbarts/Commissioner), taken from
https://github.com/google/fonts/tree/main/ofl/commissioner
It is licensed under the SIL Open Font License, Version 1.1 (OFL.txt).

ChangeLog

13 December 2026 (LÜGÂT app) Commissioner Version 1.012-lugat1
- Fixed the slant, flare and volume axes at their defaults to make the file
  smaller; the weight axis and every character are kept, and the upright
  shapes are unchanged
"""

SHARET = "SharetKafNS"
KAF_I_NUNI_DOTS = {"ThreeDotsUpEnclNS", "ThreeDotsUpAboveNS"}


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


def _sulus_dots(glyf):
    """A glyph of the three dot contours of theh: its 4-point contours,
    centered on x = 0 with their lowest point on y = 0."""
    source = glyf[SULUS_DOTS_SOURCE]
    coords, ends, flags = source.getCoordinates(glyf)
    points, new_ends, new_flags, start = [], [], [], 0
    for end in ends:
        if end - start == 3:
            points += list(coords[start : end + 1])
            new_flags += list(flags[start : end + 1])
            new_ends.append(len(points) - 1)
        start = end + 1
    if len(new_ends) != 3:
        sys.exit(f"{SULUS_DOTS_SOURCE} has {len(new_ends)} dot contours, expected 3")
    center = (min(x for x, _ in points) + max(x for x, _ in points)) / 2
    bottom = min(y for _, y in points)
    dots = Glyph()
    dots.coordinates = GlyphCoordinates(
        [(round(x - center), round(y - bottom)) for x, y in points]
    )
    dots.endPtsOfContours = new_ends
    dots.flags = bytearray(new_flags)
    dots.numberOfContours = len(new_ends)
    dots.program = ttProgram.Program()
    dots.program.fromBytecode(b"")
    return dots


def _component(name, x, y, flags):
    component = GlyphComponent()
    component.glyphName = name
    component.x, component.y = x, y
    component.flags = flags
    return component


def _add_to_classes(table, copies):
    """Puts each copy into every Coverage and ClassDef that holds its source
    glyph, in the same class, anywhere under [table]."""
    seen = set()

    def walk(node):
        if id(node) in seen:
            return
        seen.add(id(node))
        if isinstance(node, otTables.Coverage):
            for source, copy in copies.items():
                if source in node.glyphs and copy not in node.glyphs:
                    node.glyphs.append(copy)
        elif isinstance(node, otTables.ClassDef):
            for source, copy in copies.items():
                if source in node.classDefs:
                    node.classDefs[copy] = node.classDefs[source]
        if isinstance(node, list):
            for item in node:
                walk(item)
        elif hasattr(node, "__dict__"):
            for value in vars(node).values():
                if isinstance(value, (list, otBase.BaseTable)):
                    walk(value)

    walk(table)


def _add_sulus_kaf_i_nuni(font):
    """Adds ڭ to Lugat Sulus as its kaf forms with three dots on top."""
    glyf, hmtx = font["glyf"], font["hmtx"]
    order = list(font.getGlyphOrder())
    glyf.glyphs[SULUS_DOTS] = _sulus_dots(glyf)
    hmtx.metrics[SULUS_DOTS] = (0, 0)
    order.append(SULUS_DOTS)
    copies = {}
    for name, (x, y) in SULUS_KAF_FORMS.items():
        if name not in glyf.keys():
            sys.exit(f"missing glyph {name}")
        copy = f"{name}.nuni"
        glyph = Glyph()
        glyph.numberOfContours = -1
        glyph.components = [
            _component(name, 0, 0, ROUND_XY_TO_GRID | USE_MY_METRICS),
            _component(SULUS_DOTS, x, y, ROUND_XY_TO_GRID),
        ]
        glyf.glyphs[copy] = glyph
        hmtx.metrics[copy] = hmtx.metrics[name]
        order.append(copy)
        copies[name] = copy
    font.setGlyphOrder(order)
    glyf.glyphOrder = order
    for tag in ("hdmx", "LTSH", "VDMX"):
        if tag in font:
            del font[tag]

    gsub = font["GSUB"].table
    for tag in ("isol", "init", "medi", "fina"):
        for i in _lookups(gsub, tag):
            for sub in gsub.LookupList.Lookup[i].SubTable:
                target = sub.mapping.get(KAF_GLYPH)
                if target is None:
                    sys.exit(f"{tag} has no mapping for {KAF_GLYPH}")
                sub.mapping[SULUS_KAF_I_NUNI] = copies[target]
    _add_to_classes(gsub, copies)

    for table in font["cmap"].tables:
        if table.isUnicode():
            if KAF_I_NUNI in table.cmap:
                sys.exit(f"U+{KAF_I_NUNI:04X} is already mapped")
            table.cmap[KAF_I_NUNI] = SULUS_KAF_I_NUNI


def _check_sulus_kaf_i_nuni(shape):
    """Fails unless every ڭ word shapes like the ك word with each ڭ's kaf
    form replaced by its .nuni copy."""
    for word in KAF_I_NUNI_WORDS:
        got, plain = shape(word), shape(word.replace("ڭ", "ك"))
        want = [g if g not in SULUS_KAF_FORMS else f"{g}.nuni" for g in plain]
        kafs = sum(1 for g in got if g.endswith(".nuni"))
        if kafs != word.count("ڭ") or [g.removesuffix(".nuni") for g in got] != plain:
            sys.exit(f"{word}: got {got}, expected {want}")


def build_sulus():
    with zipfile.ZipFile(io.BytesIO(_read(SULUS_SOURCE, SULUS_SHA256))) as archive:
        ttf = archive.read("LaylaThuluth/LaylaThuluth.ttf")
        fontlog = archive.read("LaylaThuluth/FONTLOG.txt").decode("utf-8")

    font = TTFont(io.BytesIO(ttf), recalcTimestamp=False)
    _add_yeh_forms(font)
    _add_sulus_kaf_i_nuni(font)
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
    _check_sulus_kaf_i_nuni(shape)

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


def _drop_kaf_i_nuni_sharet(font):
    """Removes the sharet from every multiple substitution of U+06AD."""
    name = font.getBestCmap().get(KAF_I_NUNI)
    if name is None:
        sys.exit(f"no glyph for U+{KAF_I_NUNI:04X}")
    changed = 0
    for lookup in font["GSUB"].table.LookupList.Lookup:
        for sub in lookup.SubTable:
            if lookup.LookupType == 7:
                sub = sub.ExtSubTable
            if getattr(sub, "LookupType", lookup.LookupType) != 2:
                continue
            sequence = sub.mapping.get(name)
            if sequence and SHARET in sequence:
                sub.mapping[name] = [g for g in sequence if g != SHARET]
                changed += 1
    if changed != 2:
        sys.exit(f"expected 2 decompositions of {name} with {SHARET}, found {changed}")


def _check_nastaliq_kaf_i_nuni(shape):
    """Fails unless every ڭ word shapes like the ك word plus one three-dot
    mark per ڭ."""
    for word in KAF_I_NUNI_WORDS:
        got = Counter(g for g in shape(word) if not _spacer(g))
        want = Counter(g for g in shape(word.replace("ڭ", "ك")) if not _spacer(g))
        extra, missing = got - want, want - got
        if missing or sum(extra.values()) != word.count("ڭ") or set(extra) - KAF_I_NUNI_DOTS:
            sys.exit(f"{word}: got {dict(got)}, expected {dict(want)} plus the dots")


def _spacer(glyph):
    """Whether [glyph] is one of Noto Nastaliq Urdu's empty spacing glyphs."""
    return glyph.startswith("sp") and glyph[2:].isdigit()


def build_nastaliq():
    font = TTFont(
        io.BytesIO(_read(NASTALIQ_SOURCE, NASTALIQ_SHA256)), recalcTimestamp=False
    )
    _drop_kaf_i_nuni_sharet(font)
    unique = font["name"].getDebugName(3)
    if not unique.startswith("3.009;"):
        sys.exit(f"unexpected unique ID {unique}")
    _set_names(
        font,
        {
            3: unique.replace("3.009;", f"{NASTALIQ_VERSION};", 1),
            5: f"Version {NASTALIQ_VERSION}",
        },
    )
    data = _save(font)
    _check_nastaliq_kaf_i_nuni(_shaper(data))

    path = NASTALIQ_OUT / "NotoNastaliqUrdu-VariableFont_wght.ttf"
    path.write_bytes(data)
    (NASTALIQ_OUT / "FONTLOG.txt").write_text(NASTALIQ_FONTLOG)
    _report(path, data)


def _check_weight_only(before, after):
    """Fails unless [after] has only the weight axis of [before], and the same
    characters."""
    axes = [a.axisTag for a in after["fvar"].axes]
    if axes != ["wght"]:
        sys.exit(f"unexpected axes {axes}")
    if after.getBestCmap() != before.getBestCmap():
        sys.exit("the characters of the font changed")


def build_commissioner():
    source = _read(COMMISSIONER_SOURCE, COMMISSIONER_SHA256)
    font = instancer.instantiateVariableFont(
        TTFont(io.BytesIO(source), recalcTimestamp=False), COMMISSIONER_FIXED_AXES
    )
    unique = font["name"].getDebugName(3)
    if not unique.startswith("1.012;"):
        sys.exit(f"unexpected unique ID {unique}")
    _set_names(
        font,
        {
            3: unique.replace("1.012;", f"{COMMISSIONER_VERSION};", 1),
            5: f"Version {COMMISSIONER_VERSION}",
        },
    )
    data = _save(font)
    _check_weight_only(TTFont(io.BytesIO(source)), TTFont(io.BytesIO(data)))

    path = COMMISSIONER_OUT / "Commissioner-VariableFont.ttf"
    path.write_bytes(data)
    (COMMISSIONER_OUT / "FONTLOG.txt").write_text(COMMISSIONER_FONTLOG, encoding="utf-8")
    _report(path, data)


def main():
    build_sulus()
    build_ruqaa()
    build_nastaliq()
    build_commissioner()


if __name__ == "__main__":
    main()
