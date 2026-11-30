"""Find UI-looking string literals in a game's scripts that are missing from its string table (QA Z4).

A literal counts as UI-looking when it has a word of two or more letters and either starts
with a capital letter or contains a space. Skipped: comments, shared helpers, level data,
log calls, paths, node names, StringNames, colour codes, and lines ending in `# z4: not ui`.
The table is games/<slug>/i18n/strings.csv (header keys,en).

Usage: python3 tools/store_catalog/z4_scan.py [slug ...]   (exit 1 when anything is missing)
"""
from __future__ import annotations

import csv
import re
import sys
from pathlib import Path

from catalog import ROOT, select

SHARED = {"daily.gd", "daily_board.gd", "milestones.gd", "display.gd", "feedback.gd",
          "motion.gd", "safe_area.gd", "hint_log.gd"}
DATA = re.compile(r"(level_factory|level_data|board_factory|pattern_factory|accept_words|word|pool|fixtures)", re.I)
LITERAL = re.compile(r'(?<![&\w])"((?:[^"\\]|\\.)*)"')
SKIP_LINE = re.compile(r"push_(warning|error)|\bprint(err)?\(|preload\(|\bload\(|res://|user://|"
                       r"\.name\s*=|get_node|has_method|\bcall\(|connect\(|z4: not ui|Color\(|"
                       r"set_meta|get_meta|add_theme_|has_theme|get_theme|\bgroup|is_action|"
                       r"JavaScriptBridge|OS\.|ProjectSettings|FileAccess|DirAccess")


def table_keys(game: Path) -> set[str]:
    path = game / "i18n" / "strings.csv"
    if not path.exists():
        return set()
    with path.open(newline="", encoding="utf-8") as fh:
        rows = list(csv.reader(fh))
    return {row[0] for row in rows[1:] if row}


def ui_like(text: str) -> bool:
    if not re.search(r"[A-Za-z]{2,}", text):
        return False
    if re.fullmatch(r"[A-Za-z0-9_]+", text) and not text[:1].isupper():
        return False  # identifiers and dictionary keys
    if re.fullmatch(r"[A-Z][A-Za-z0-9]+(Toggle|Button|Label|Audio|Panel|Box|Row|Grid)", text):
        return False  # node names
    return text[:1].isupper() or " " in text


def scan(slug: str) -> list[str]:
    game = ROOT / "games" / slug
    keys = table_keys(game)
    missing: list[str] = []
    for script in sorted((game / "scripts").glob("*.gd")):
        if script.name in SHARED or DATA.search(script.stem):
            continue
        for number, line in enumerate(script.read_text(encoding="utf-8").splitlines(), 1):
            code = line.split("#", 1)[0] if not line.strip().startswith("#") else ""
            if not code.strip() or SKIP_LINE.search(line):
                continue
            for raw in LITERAL.findall(code):
                text = bytes(raw, "utf-8").decode("unicode_escape") if "\\" in raw else raw
                if ui_like(text) and text not in keys:
                    missing.append(f"{script.name}:{number}: {text[:70]}")
    return missing


def main(argv: list[str]) -> int:
    bad = 0
    for game in select(argv):
        if not (ROOT / "games" / game.slug / "i18n" / "strings.csv").exists():
            print(f"z4 {game.slug}: no string table")
            bad += 1
            continue
        missing = scan(game.slug)
        for item in missing:
            print("  " + item)
        print(f"z4 {game.slug}: {len(missing)} missing")
        bad += bool(missing)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
