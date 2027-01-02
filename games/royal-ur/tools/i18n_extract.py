"""Royal Game of Ur: Open Dice: collect every string the game shows and keep i18n/ui/en.json in step.

English is the master and a key is the English text itself. A string counts as shown when
  - it is the argument of I18n.t("..."), I18n.k("...") or tr("..."), or
  - it stands between the comment lines  #i18n>  and  #<i18n.
The vendored kits are not scanned; the strings they show are listed in KIT. scripts/nudges.gd is
not scanned: its return notes are English only and this build never sends them.

Usage: python tools/i18n_extract.py            report what is missing from en.json or unused
       python tools/i18n_extract.py --write    rewrite en.json, and give every language file that
                                               already exists the keys it lacks (in English)
After --write run, from the repository root,  python tools/sync_foundry_telemetry.py royal-ur
(it fills in the statistics kit's three strings in every language), then tools/i18n_build.py.
Adding a language: add i18n/ui/<code>.json (copy en.json and translate it), run this with
--write, then run tools/i18n_build.py.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
UI = GAME / "i18n" / "ui"
EN = UI / "en.json"
KIT = [
    "Share anonymous usage statistics",
    "Sends anonymous counts of app opens and play time to our own server. Turn it off to stop sending and delete them from this device.",
    "Privacy policy",
]
STR = r'"((?:[^"\\]|\\.)*)"'
CALLS = [
    r"(?:\btr|I18n\.t|I18n\.k)\(\s*" + STR,
]
IDS = re.compile(r"^[a-z0-9_]+$")           # table keys such as "claim_me", not text
WORDS: set[str] = set()


def unescape(s: str) -> str:
    return s.replace('\\"', '"').replace("\\n", "\n")


def is_text(s: str) -> bool:
    bare = re.sub(r"%0?\d*[ds]", "", s)
    return any(ch.isalpha() for ch in bare) and (s in WORDS or not IDS.match(s))


def used() -> list[str]:
    out: dict[str, None] = {}
    for path in sorted((GAME / "scripts").glob("*.gd")):
        text = path.read_text(encoding="utf-8")
        for pattern in CALLS:
            for m in re.finditer(pattern, text):
                s = unescape(m.group(1))
                if is_text(s):
                    out.setdefault(s)
        for block in re.findall(r"#i18n>(.*?)#<i18n", text, re.S):
            for line in block.splitlines():
                if line.strip().startswith("#"):
                    continue
                for s in re.findall(STR, line):
                    s = unescape(s)
                    if is_text(s):
                        out.setdefault(s)
    for s in KIT:
        out.setdefault(s)
    return list(out)


def main(argv: list[str]) -> int:
    table = json.loads(EN.read_text(encoding="utf-8")) if EN.exists() else {}
    want = used()
    missing = [s for s in want if s not in table]
    unused = [s for s in table if s not in want]
    print(f"{len(want)} strings in the scripts, {len(missing)} missing from en.json, {len(unused)} unused")
    for s in missing:
        print("missing:", s)
    for s in unused:
        print("unused:", s)
    if "--write" not in argv:
        return 1 if missing or unused else 0
    UI.mkdir(parents=True, exist_ok=True)
    english = {s: s for s in want}
    EN.write_text(json.dumps(english, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    others = sorted(p for p in UI.glob("*.json") if p.stem != "en")
    for path in others:
        old = json.loads(path.read_text(encoding="utf-8"))
        # The kit's own strings come translated from tools/sync_foundry_telemetry.py: no English stand-in.
        new = {s: old.get(s, s) for s in want if s in old or s not in KIT}
        path.write_text(json.dumps(new, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(f"wrote en.json and {len(others)} other language files ({len(want)} strings)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
