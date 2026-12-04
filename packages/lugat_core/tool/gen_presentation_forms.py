#!/usr/bin/env python3
import unicodedata
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "lib" / "src" / "presentation_forms.g.dart"

RANGES = ((0xFB50, 0xFE00), (0xFE70, 0xFF00))


def in_arabic_block(ch):
    return 0x0600 <= ord(ch) <= 0x06FF


def collect():
    entries = {}
    for start, end in RANGES:
        for cp in range(start, end):
            ch = chr(cp)
            norm = unicodedata.normalize("NFKC", ch)
            if norm == ch or not norm:
                continue
            if all(in_arabic_block(c) for c in norm):
                entries[cp] = norm
    return entries


def render(entries):
    lines = []
    for cp in sorted(entries):
        escaped = "".join("\\u%04X" % ord(c) for c in entries[cp])
        lines.append("  0x%04X: '%s'," % (cp, escaped))
    return (
        "/// NFKC presentation-form code points mapped to their Arabic-block equivalents.\n"
        "const Map<int, String> presentationForms = {\n"
        + "\n".join(lines)
        + "\n};\n"
    )


def main():
    entries = collect()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(render(entries), encoding="utf-8")
    print("presentationForms entries: %d" % len(entries))
    print("written: %s" % OUT)


if __name__ == "__main__":
    main()
