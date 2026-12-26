"""Chess Puzzles Table: list every string the game shows, and compare with i18n/ui/en.json.

Usage: python3 tools/i18n_extract.py           report strings missing from en.json or unused
       python3 tools/i18n_extract.py --write   rewrite en.json (key = English text)

A string counts when it is:
  - an argument of I18n.t(...) or of the game's _t(...) (including both branches of
    `x if c else y` inside the call);
  - a literal given to _heading(...) or _say(...), or assigned to note or why_text;
  - a value of a constant that is shown where it is used: the puzzle goals and groups, the
    why sentences, the to-move lines, the coach lines, the piece names, the milestone names;
  - a sentence of endings.gd (why, slip, refute) or of session.gd (notes and results);
  - a line of the kit's switch rows (KIT below).
Strings are found in the source; tests/test_strings.gd checks the same thing at run time.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
EN = GAME / "i18n" / "ui" / "en.json"
SCRIPTS = GAME / "scripts"
LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')
#: The shared kits build these from lists of settings rows, which the rules below do not see.
KIT = [
    "Sound", "Vibration", "Larger text", "High contrast",
    "Plays soft sounds for taps, mistakes and solved boards.",
    "Gives a light vibration for taps, mistakes and solved boards.",
    "Makes all text a quarter larger.",
    "Uses the strongest text colours for easier reading.",
    "Share anonymous usage statistics",
    "Sends anonymous counts of app opens and play time to our own server. Turn it off to stop sending and delete them from this device.",
]
#: Not text for players: identifiers, marks, move codes and single words the code compares.
PLAIN = re.compile(r"^[a-z0-9_]+$")


def strip_comments(text: str) -> str:
    """Removes # comments outside string literals (a quoted word in a comment is no string)."""
    out = []
    in_str = False
    i = 0
    while i < len(text):
        c = text[i]
        if in_str:
            out.append(c)
            if c == "\\" and i + 1 < len(text):
                out.append(text[i + 1])
                i += 2
                continue
            if c == '"':
                in_str = False
        elif c == '"':
            in_str = True
            out.append(c)
        elif c == "#":
            while i < len(text) and text[i] != "\n":
                i += 1
            continue
        else:
            out.append(c)
        i += 1
    return "".join(out)


def literals(text: str) -> list[str]:
    """Every string literal, except dictionary keys (x["key"]) and property names (get("name"))."""
    out = []
    for m in LIT.finditer(text):
        before = text[:m.start()].rstrip()
        after = text[m.end():].lstrip()
        if (before.endswith("[") and after.startswith("]")) or before.endswith(("get(", "set(")):
            continue
        out.append(m.group(1).replace('\\"', '"'))
    return out


def call_body(text: str, start: int) -> str:
    """The text inside the parentheses that open just before `start`."""
    depth = 1
    i = start
    in_str = False
    while i < len(text) and depth > 0:
        c = text[i]
        if in_str:
            if c == "\\":
                i += 2
                continue
            if c == '"':
                in_str = False
        elif c == '"':
            in_str = True
        elif c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
        i += 1
    return text[start:i - 1]


def func_body(text: str, name: str) -> str:
    """The body of `func name(` up to the next top-level declaration."""
    m = re.search(r"^(?:static )?func " + re.escape(name) + r"\(.*?$(.*?)(?=^\S|\Z)", text, re.M | re.S)
    return m.group(1) if m else ""


def const_body(text: str, name: str) -> str:
    """The text of `const name` up to the next top-level declaration."""
    m = re.search(r"^const " + re.escape(name) + r"\b.*?$(.*?)(?=^\S|\Z)", text, re.M | re.S)
    if not m:
        return ""
    first = re.search(r"^const " + re.escape(name) + r"\b[^\n]*", text, re.M)
    return first.group(0) + m.group(1) if first else ""


def const_values(text: str, name: str) -> list[str]:
    """The text values of a dictionary, array or string constant, as the game shows them."""
    body = const_body(text, name)
    return [s for s in re.findall(r'[:=,\[]\s*"((?:[^"\\]|\\.)*)"', body) if not PLAIN.match(s)] if body else []


def used() -> list[str]:
    out: dict[str, None] = {}

    def add(s: str) -> None:
        if s and re.search(r"[A-Za-z]", s):
            out.setdefault(s)

    for path in sorted(SCRIPTS.rglob("*.gd")):
        raw = path.read_text(encoding="utf-8")
        text = strip_comments(raw)
        name = path.name
        if path.name != "i18n.gd":
            for m in re.finditer(r"\bI18n\.t\(", text):
                for s in literals(call_body(text, m.end())):
                    add(s)
        for m in re.finditer(r"(?<![\w.])_t\(", text):
            for s in literals(call_body(text, m.end())):
                add(s)
        for m in re.finditer(r"\b_heading\(\s*\w+,\s*", text):
            for s in literals(text[m.end():m.end() + 300].split("\n")[0])[:1]:
                add(s)
        for m in re.finditer(r"\b_say\(", text):
            for s in literals(call_body(text, m.end()))[:1]:
                add(s)
        for m in re.finditer(r"\b(?:note|why_text)\s*=\s*\"((?:[^\"\\]|\\.)*)\"", text):
            add(m.group(1))
        if name == "puzzles.gd":
            for s in const_values(text, "GOALS"):
                add(s)
            for s in re.findall(r'"name":\s*"((?:[^"\\]|\\.)*)"', const_body(text, "GROUPS")):
                add(s)
            for c in ["MATE_WHY", "CHECK_WHY", "QUIET_WHY", "FORK_WHY", "TWO_WHY"]:
                for s in const_values(text, c):
                    add(s)
            for fn in ["to_move", "replies"]:
                for s in literals(func_body(text, fn)):
                    add(s)
        if name == "endings.gd":
            for fn in ["why", "slip", "refute"]:
                for s in literals(func_body(text, fn)):
                    if not PLAIN.match(s):
                        add(s)
        if name == "session.gd":
            for s in literals(text):
                if " " in s or s.endswith((".", "!", "?")):
                    add(s)
        if name == "board_view.gd":
            for s in const_values(text, "PIECE_NAMES"):
                add(s)
        if name == "milestones.gd":
            for s in const_values(text, "NAMES"):
                add(s)
        if name == "main.gd":
            for s in const_values(text, "COACH"):
                add(s)
        if name == "sheets.gd":
            for s in const_values(text, "NO_HINT"):
                add(s)
    for s in KIT:
        add(s)
    return list(out)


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
        EN.parent.mkdir(parents=True, exist_ok=True)
        EN.write_text(json.dumps({s: s for s in want}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print("wrote", EN)
        return 0
    return 1 if missing or unused else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
