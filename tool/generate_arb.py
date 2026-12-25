#!/usr/bin/env python3
"""Generate ARB files from the hand-written localization map.

Bridge step toward official gen-l10n (flutter_official_practices): the map
in lib/l10n/app_localizations.dart stays the runtime source for now, and
these ARB files are generated from it so the migration can happen without
re-typing 1,100+ strings. test/arb_bridge_test.dart fails if they drift.
Run: python3 tool/generate_arb.py
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "lib/l10n/app_localizations.dart"


def parse(src: str, start_marker: str, end_marker: str) -> dict:
    s = src.index(start_marker)
    e = src.index(end_marker, s)
    body = src[s:e]
    out = {}
    pattern = re.compile(
        r"^\s*'([A-Za-z0-9_]+)':\s*(?:'((?:[^'\\]|\\.)*)'|\"((?:[^\"\\]|\\.)*)\")\s*,",
        re.M,
    )
    for m in pattern.finditer(body):
        key = m.group(1)
        value = m.group(2) if m.group(2) is not None else m.group(3)
        value = (
            value.replace("\\'", "'")
            .replace('\\"', '"')
            .replace("\\n", "\n")
            .replace("\\\\", "\\")
        )
        out[key] = value
    return out


def main() -> int:
    src = SRC.read_text(encoding="utf-8")
    en = parse(src, "'en': {", "'ar': {")
    ar = parse(src, "'ar': {", "  };\n")
    if set(en) != set(ar):
        print("key parity broken:", sorted(set(en) ^ set(ar)), file=sys.stderr)
        return 1
    for name, data in [("app_en.arb", en), ("app_ar.arb", ar)]:
        arb = {"@@locale": name[4:6]}
        arb.update(data)
        (ROOT / "lib/l10n" / name).write_text(
            json.dumps(arb, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
    print(f"wrote app_en.arb + app_ar.arb ({len(en)} keys each)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
