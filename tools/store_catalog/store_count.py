"""Keep the board count in store copy equal to the game's COUNT (QA Z2).

For each game, reads COUNT from its level script and replaces the previous count
(default 60) as a standalone number in docs/store/en-US.json and every
docs/store/i18n/*.json. Only standalone ASCII numbers are touched ("60" but not
"600" or "6x6"). Prints a per-game summary; --write applies the change.

Usage: python3 tools/store_catalog/store_count.py [--from 60] [--write] [slug ...]
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

from catalog import ROOT, select

COUNT = re.compile(r"const\s+COUNT\s*(?::\s*int)?\s*:?=\s*(\d+)")


def game_count(game_dir: Path) -> int | None:
    for script in sorted((game_dir / "scripts").glob("*.gd")):
        m = COUNT.search(script.read_text())
        if m:
            return int(m.group(1))
    return None


def main(argv: list[str]) -> int:
    write = "--write" in argv
    old = 60
    args = [a for a in argv if a != "--write"]
    if "--from" in args:
        i = args.index("--from")
        old = int(args[i + 1])
        del args[i:i + 2]
    # ASCII-only neighbours: hashes like "a60f" are skipped, CJK "60个" still matches.
    # A count right after a JSON "\\n" escape also counts as standalone.
    pattern = re.compile(rf"(?:(?<=\\n)|(?<![0-9A-Za-z.,\\])){old}(?![0-9A-Za-z.,]|\s*[x×])")
    total_files = 0
    for game in select(args):
        game_dir = ROOT / "games" / game.slug
        n = game_count(game_dir)
        if n is None:
            print(f"SKIP {game.slug}: no COUNT")
            continue
        if n == old:
            print(f"same {game.slug}: COUNT {n}")
            continue
        files = [game_dir / "docs/store/en-US.json"] + sorted((game_dir / "docs/store/i18n").glob("*.json"))
        changed = 0
        hits = 0
        for f in files:
            text = f.read_text(encoding="utf-8")
            new, k = pattern.subn(str(n), text)
            if k:
                hits += k
                changed += 1
                if write:
                    f.write_text(new, encoding="utf-8")
        total_files += changed
        print(f"{'wrote' if write else 'would change'} {game.slug}: {old} -> {n} in {changed} files ({hits} numbers)")
    print(f"{total_files} files {'changed' if write else 'to change'}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
