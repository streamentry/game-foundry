"""Reversi Table: list every string the scripts show, and compare with i18n/ui/en.json.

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
]
STR = r'"((?:[^"\\]|\\.)*)"'


# Constants whose text is translated where it is shown.
CONSTS = {
    "palette.gd": ["TEMPERAMENTS", "COACH", "YOUR_MOVE", "THINKING", "TAKEN", "NO_FLIP", "TURN", "HINT_NEIGHBOUR", "HINT_TWO",
                   "PASS_COMPUTER", "PASS_YOU", "PASS_TWO", "CHAIN", "CHAIN_TWO", "AGAIN_LINE", "AGAIN_TWO", "CORNER_YOU",
                   "CORNER_COMPUTER", "VARIANT", "NEW_GAME_CONFIRM", "HOW_TO", "NO_ADS"],
    "help_sheet.gd": ["NO_HINT", "STEPS"],
    "hint_reason.gd": None,  # every TEXT_ constant but the one for an illegal square, which no hint can reach
}


def used() -> list[str]:
    out: dict[str, None] = {}
    for path in sorted((GAME / "scripts").glob("*.gd")):
        text = path.read_text(encoding="utf-8")
        for call in re.finditer(r"\bT\.t\(([^\n]*)", text):
            head = call.group(1).split(")")[0] if call.group(1).startswith("P.") else call.group(1)
            m = re.match(STR, head)
            if m:
                out.setdefault(m.group(1))
        for pattern in (r"_caps\([^\n]*?, " + STR + r"\)", r'_switch\(\w+, "[A-Za-z]+", ' + STR):
            for m in re.finditer(pattern, text):
                out.setdefault(m.group(1))
        if path.name in CONSTS:
            for m in re.finditer(r"^const (\w+) := (\[.*?\n?\]|\"[^\n]*\")$", text, re.M | re.S):
                names = CONSTS[path.name]
                if (names is None and m.group(1).startswith("TEXT_") and m.group(1) != "TEXT_ILLEGAL") or (names and m.group(1) in names):
                    for s in re.findall(STR, m.group(2)):
                        out.setdefault(s)
        if path.name == "help_sheet.gd":
            for m in re.finditer(r'^\t\["\w+", ' + STR + r"\],$", text, re.M):
                out.setdefault(m.group(1))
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
