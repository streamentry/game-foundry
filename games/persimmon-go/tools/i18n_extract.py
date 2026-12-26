"""Persimmon Go: list every string the scripts show, and compare with i18n/ui/en.json.

Usage: python3 tools/i18n_extract.py           report strings missing from en.json or unused
       python3 tools/i18n_extract.py --write   add the missing ones to en.json (key = English)
Strings the vendored kits show (sound, vibration, text size, contrast, statistics) are listed
in KIT because their scripts are not scanned.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
EN = GAME / "i18n" / "ui" / "en.json"
KIT = [
    "Sound", "Vibration", "Larger text", "High contrast",
    "Makes all text a quarter larger.",
    "Uses the strongest text colours for easier reading.",
    "Plays soft sounds for taps, mistakes and solved boards.",
    "Gives a light vibration for taps, mistakes and solved boards.",
    "Share anonymous usage statistics",
    "Sends anonymous counts of app opens and play time to our own server. Turn it off to stop sending and delete them from this device.",
    "Automatic", "Day", "Dusk",
]
STR = r'"((?:[^"\\]|\\.)*)"'


def used() -> list[str]:
    out: dict[str, None] = {}
    for path in sorted((GAME / "scripts").glob("*.gd")):
        text = path.read_text(encoding="utf-8")
        for pattern in (r"(?:\btr|I18n\.t)\(\s*" + STR, r"_heading\(v, " + STR, r"\bheading\(v, " + STR, r"\btext\(v, " + STR, r"_step\(v, [^,]+, " + STR,
                        r'(?:_switch|\bswitch_row)\(v, "[A-Za-z]+", ' + STR, r'"(?:place|mill|move|fly)": ' + STR):
            for m in re.finditer(pattern, text):
                out.setdefault(m.group(1))
        # Both words of a choice: tr("A" if yes else "B").
        for m in re.finditer(r"(?:\btr|I18n\.t)\(\s*" + STR + r" if [^\n]*? else " + STR + r"\)", text):
            out.setdefault(m.group(2))
        for m in re.finditer(r'_key\(v, "[a-z]+", (.*)\)\s*$', text, re.M):
            for s in re.findall(STR, m.group(1)):
                if s not in ("two", "fly"):  # dictionary keys such as data["two"]
                    out.setdefault(s)
    # Strings held in constant tables (help rows, chapter names, head-start labels).
    for path, prefix in ((GAME / "scripts" / "help_sheet.gd", "\t[\""), (GAME / "scripts" / "sheets.gd", "const HEAD_TEXT")):
        for line in path.read_text(encoding="utf-8").splitlines():
            if line.startswith(prefix):
                for s in re.findall(STR, line):
                    if not re.fullmatch(r"[a-z_]+", s):  # kind names are not text
                        out.setdefault(s)
    for line in (GAME / "scripts" / "problems.gd").read_text(encoding="utf-8").splitlines():
        if line.startswith("const CHAPTERS"):
            for s in re.findall(STR, line):
                out.setdefault(s)
    for s in KIT:
        out.setdefault(s)
    return list(out)


def main(argv: list[str]) -> int:
    table = json.loads(EN.read_text(encoding="utf-8")) if EN.exists() else {}
    want = used()
    missing = [s for s in want if s not in table]
    unused = [s for s in table if s not in want]
    print(f"{len(want)} strings in scripts, {len(missing)} missing from en.json, {len(unused)} unused")
    for s in missing:
        print("missing:", s)
    for s in unused:
        print("unused:", s)
    if "--write" in argv:
        table = {s: table.get(s, s) for s in want}
        EN.write_text(json.dumps(table, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print("wrote", EN)
        return 0
    return 1 if missing or unused else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
