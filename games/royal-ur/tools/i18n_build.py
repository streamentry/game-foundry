"""Royal Game of Ur: Open Dice: check every language table against the English one and build Godot's table.

Source: i18n/ui/en.json (key = the English text) and i18n/ui/<godot-locale>.json with the same
keys. Output: i18n/strings.csv, which Godot imports into one .translation per column, and the
list of those translations in project.godot. Every language file found is built: adding a
language is adding its file (the picker offers every table that is loaded).

Checks per string: present and not empty, the same %d / %s marks in the same order, the same
marks in braces ({suit}, {mine}, {card} ...), the same number of line breaks.

Usage: python tools/i18n_build.py --check [locale ...]   check only
       python tools/i18n_build.py                        check everything, then build
"""
from __future__ import annotations

import csv
import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
UI = GAME / "i18n" / "ui"
PERCENT = re.compile(r"%0?\d*[ds]")
BRACES = re.compile(r"\{[a-z_]+\}")


def problems(code: str, english: dict) -> list[str]:
    try:
        table = json.loads((UI / f"{code}.json").read_text(encoding="utf-8"))
    except (OSError, ValueError) as err:
        return [f"{code}: cannot read ({err})"]
    out = []
    for key, source in english.items():
        value = table.get(key)
        if not isinstance(value, str) or not value.strip():
            out.append(f"{code}: missing {key!r}")
            continue
        if PERCENT.findall(value) != PERCENT.findall(source):
            out.append(f"{code}: the % marks differ or changed order in {key!r}: {value!r}")
        if sorted(BRACES.findall(value)) != sorted(BRACES.findall(source)):
            out.append(f"{code}: the marks in braces differ in {key!r}: {value!r}")
        if value.count("\n") != source.count("\n"):
            out.append(f"{code}: line breaks differ in {key!r}")
        if len(value) > max(3 * len(source), len(source) + 30):
            out.append(f"{code}: far longer than the English in {key!r} ({len(value)} characters)")
    extra = sorted(set(table) - set(english))
    if extra:
        out.append(f"{code}: keys that English does not have: {extra[:3]}")
    return out


def main(argv: list[str]) -> int:
    english = json.loads((UI / "en.json").read_text(encoding="utf-8"))
    check_only = bool(argv) and argv[0] == "--check"
    codes = argv[1:] if check_only else []
    if not codes:
        codes = sorted(p.stem for p in UI.glob("*.json") if p.stem != "en")
    if any(c.lower().startswith("vi") for c in codes):
        print("Vietnamese is not supported (AGENTS.md): remove that file")
        return 1
    bad = [p for code in codes for p in problems(code, english)]
    print(f"checked {len(codes)} languages, {len(bad)} problems")
    for line in bad[:80]:
        print(line)
    if bad or check_only:
        return 1 if bad else 0
    tables = {code: json.loads((UI / f"{code}.json").read_text(encoding="utf-8")) for code in codes}
    columns = ["en"] + codes
    with open(GAME / "i18n" / "strings.csv", "w", newline="", encoding="utf-8") as fh:
        writer = csv.writer(fh, lineterminator="\n")
        writer.writerow(["keys"] + columns)
        for key, source in english.items():
            writer.writerow([key, source] + [tables[code][key] for code in codes])
    listed = ", ".join(f'"res://i18n/strings.{c}.translation"' for c in columns)
    line = f"locale/translations=PackedStringArray({listed})"
    project = GAME / "project.godot"
    text = project.read_text(encoding="utf-8")
    if "locale/translations=" in text:
        text = re.sub(r"locale/translations=PackedStringArray\([^)]*\)", lambda _m: line, text)
    else:
        text = text.rstrip() + f"\n\n[internationalization]\n\n{line}\n"
    project.write_text(text, encoding="utf-8", newline="\n")
    print(f"built i18n/strings.csv: {len(columns)} languages, {len(english)} strings")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
