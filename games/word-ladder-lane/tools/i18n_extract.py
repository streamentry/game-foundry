"""Word Ladder Lane: list every string the game shows, and compare with i18n/ui/en.json.

Usage: python3 tools/i18n_extract.py           report strings missing from en.json or unused
       python3 tools/i18n_extract.py --write   rewrite en.json (key = English text)
A string counts when a script passes it to tr(), t(), _t() or one of look.gd's builders, or
when it stands in one of the constants named in CONSTS, which are translated where shown.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
EN = GAME / "i18n" / "ui" / "en.json"
STR = r'"((?:[^"\\]|\\.)+)"'
CALLS = [
    r"\b(?:tr|t|_t|atr|translate)\(\s*" + STR,
    r"\bLook\.(?:label|title|button)\(\s*" + STR,
    r"\bround_button\([^\n]*?,\s*" + STR + r"\s*,",
    r"\btext\s*=\s*" + STR,
    r"\"(?:text|meaning)\": " + STR,
    r"\"(?:closed|open|climbed|best)\": " + STR,
    r"\b(?:_heading|_sheet)\(" + STR,
    r"\b_entry\(column, " + STR,
    r"\b_tool\(" + STR,
    r"\bround_button\(\"[^\"]*\", " + STR,
    r"\bif [^\n]*? else " + STR,
    STR + r" if [^\n]+? else ",
]
#: Constants whose strings are translated where they are shown.
CONSTS = {
    "chapters.gd": ["NAMES"], "milestones.gd": ["NAMES"], "sheets.gd": ["STEPS", "KEY"],
}
#: The shared kits build these from lists of settings rows, which the patterns above do not see.
KIT = [
    "You are here",
    "Sound", "Vibration", "Larger text", "High contrast",
    "Makes all text a quarter larger.",
    "Uses the strongest text colours for easier reading.",
    "Plays soft sounds for taps, mistakes and solved boards.",
    "Gives a light vibration for taps, mistakes and solved boards.",
    "Share anonymous usage statistics",
    "Sends anonymous counts of app opens and play time to our own server. Turn it off to stop sending and delete them from this device.",
]
#: Not text for players: marks, numbers, node names and the English board names.
SKIP = re.compile(r"^[^A-Za-z]*$|^res://|^user://|^[a-z_]+$|^(?:primary|tool|quiet)$|^= %d$|^≠ %d$|^%d$|^w%d$|^\\n$|^%s$|^%d / %d$|^[a-z]{2}_[A-Za-z]+$|^\+")


def used() -> list[str]:
    out: dict[str, None] = {}
    for path in sorted((GAME / "scripts").glob("*.gd")):
        text = re.sub(r"^\s*#.*$", "", path.read_text(encoding="utf-8"), flags=re.M)
        for pattern in CALLS:
            for m in re.finditer(pattern, text):
                out.setdefault(m.group(1).replace('\\"', '"'))
        for name in CONSTS.get(path.name, []):
            m = re.search(r"^const " + name + r"\b[^=\n]*:?=\s*(.*?)(?=^\S|\Z)", text, re.M | re.S)
            for s in re.findall(STR, m.group(1)) if m else []:
                out.setdefault(s)
    for s in KIT:
        out.setdefault(s)
    return [s for s in out if s in KIT or not SKIP.match(s)]


def main(argv: list[str]) -> int:
    table = json.loads(EN.read_text(encoding="utf-8")) if EN.exists() else {}
    want = used()
    missing = [s for s in want if s not in table]
    unused = [s for s in table if s not in want]
    print(f"{len(want)} strings in scripts, {len(missing)} missing from en.json, {len(unused)} unused")
    for kind, items in (("missing", missing), ("unused", unused)):
        for s in items:
            print(f"{kind}: {s}")
    if "--write" in argv:
        EN.write_text(json.dumps({s: s for s in want}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print("wrote", EN)
        return 0
    return 1 if missing or unused else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
