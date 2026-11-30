"""One coherent style (QA A1): every colour literal in a game's scripts is a DESIGN.md token,
and the game sets a project font instead of Godot's built-in default.

Colour literals are `Color("#RRGGBB")` / `Color("RRGGBB")` in games/<slug>/scripts/*.gd, except the
shared helpers (their colours are documented in tools/store_catalog/templates). A token is any
#RRGGBB written in the game's DESIGN.md. The font check reads gui/theme/custom_font.

Usage: python3 tools/store_catalog/a1_scan.py [slug ...]   (exit 1 when anything is off)
"""
from __future__ import annotations

import re
import sys

from catalog import ROOT, select

SHARED = {"daily.gd", "daily_board.gd", "milestones.gd", "display.gd", "feedback.gd",
          "motion.gd", "safe_area.gd", "hint_log.gd"}
COLOR = re.compile(r'Color\("#?([0-9A-Fa-f]{6})(?:[0-9A-Fa-f]{2})?"\)')


def scan(slug: str) -> list[str]:
    game = ROOT / "games" / slug
    tokens = {h.upper() for h in re.findall(r"#([0-9A-Fa-f]{6})", (game / "DESIGN.md").read_text())}
    problems = []
    for script in sorted((game / "scripts").glob("*.gd")):
        if script.name in SHARED:
            continue
        for number, line in enumerate(script.read_text(encoding="utf-8").splitlines(), 1):
            if line.strip().startswith("#"):
                continue
            for hexcode in COLOR.findall(line):
                if hexcode.upper() not in tokens:
                    problems.append(f"{script.name}:{number}: #{hexcode.upper()} is not a DESIGN.md token")
    project = (game / "project.godot").read_text()
    if "theme/custom_font" not in project:
        problems.append("project.godot: no gui/theme/custom_font (Godot default font in use)")
    return problems


def main(argv: list[str]) -> int:
    bad = 0
    for game in select(argv):
        problems = scan(game.slug)
        for item in problems:
            print("  " + item)
        print(f"a1 {game.slug}: {len(problems)} off-token")
        bad += bool(problems)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
