"""Difficulty ramp and first new idea for every catalog game (QA checklist L4, H4).

Runs each game's tests/test_breathers.gd and tests/test_level_plan.gd headless, reads the
per-board effort scores and the idea schedule they print, and writes
docs/qa/level-ramp-<date>.md.

L4: board i is a spike when score[i] > max(1.25 x next, next + 1), where next is the hardest of
the five boards after it (each game's own documented effort score). H4: the first new idea
after board 1 arrives on board 2 or 3.

Usage: python3 tools/store_catalog/ramp_report.py [slug ...]
"""
from __future__ import annotations

import datetime as dt
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

from catalog import ROOT, select

GODOT = os.environ.get("GODOT", "/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot")


def run(slug: str, test: str) -> str:
    p = subprocess.run([GODOT, "--headless", "--path", ".", "--script", f"res://tests/{test}"],
                       cwd=ROOT / "games" / slug, capture_output=True, text=True, timeout=1800)
    return p.stdout + p.stderr


def scores(text: str) -> list[float]:
    """The longest per-board score list the breather test printed, in any of its formats."""
    cands = []
    per = {}
    for line in text.splitlines():
        m = re.match(r"\s*board\s+(\d+)\b.*?\b(?:score|effort)[ =]+\s*([\d.]+)", line)
        if m:
            per.setdefault(int(m.group(1)), float(m.group(2)))
    if per and sorted(per) == list(range(1, len(per) + 1)):
        cands.append([per[k] for k in sorted(per)])
    lines = text.splitlines()
    for i, line in enumerate(lines):
        if re.search(r"score|effort", line, re.I) or (i and re.search(r"score|effort", lines[i - 1], re.I)):
            pairs = re.findall(r"(\d+):\s*([\d.]+)", line)
            if len(pairs) > 20 and [int(k) for k, _ in pairs] == list(range(1, len(pairs) + 1)):
                cands.append([float(v) for _, v in pairs])
            m = re.search(r"\[([\d., ]+)\]", line)
            if m and m.group(1).count(",") > 20:
                cands.append([float(x) for x in m.group(1).split(",")])
    return max(cands, key=len) if cands else []


def spikes(s: list[float]) -> list[int]:
    out = []
    for i in range(len(s) - 5):
        nxt = max(s[i + 1:i + 6])
        if s[i] > max(1.25 * nxt, nxt + 1):
            out.append(i + 1)
    return out


def first_idea(text: str) -> int | None:
    """The first board after board 1 that introduces an idea, from any schedule format the
    level-plan tests print ("2: name", "2 name, 14 name", "board 2 introduces name", "  2  name")."""
    ident = r"[a-z][a-z0-9_]*(?::[a-z0-9_]+)?"
    nums = set()
    for m in re.finditer(r"(?:^|[\s,(])(\d{1,3})\s*:\s*" + ident, text, re.M):
        nums.add(int(m.group(1)))
    for m in re.finditer(r"(?:\):|,)\s*(\d{1,3})\s+" + ident, text):
        nums.add(int(m.group(1)))
    for m in re.finditer(r"^\s*(?:board\s+)?(\d{1,3})\s+(?:introduces\s+|new idea:\s*)?" + ident + r"\b", text, re.M):
        nums.add(int(m.group(1)))
    later = sorted(n for n in nums if 1 < n <= 250)
    return later[0] if later else None


def check(slug: str) -> dict:
    breathers = run(slug, "test_breathers.gd")
    plan = run(slug, "test_level_plan.gd")
    s = scores(breathers)
    sp = spikes(s)
    worst = max((s[i] / max(s[i + 1:i + 6]) for i in range(len(s) - 5) if max(s[i + 1:i + 6]) > 0), default=0.0)
    return {"slug": slug, "boards": len(s), "spikes": sp, "worst": worst, "first": first_idea(plan)}


def main(argv: list[str]) -> int:
    # Only games that have both level tests this report reads.
    slugs = [g.slug for g in select(argv)
             if all((ROOT / "games" / g.slug / "tests" / t).exists()
                    for t in ("test_breathers.gd", "test_level_plan.gd"))]
    with ThreadPoolExecutor(max_workers=4) as pool:
        results = list(pool.map(check, slugs))
    l4 = sum(1 for r in results if r["boards"] and not r["spikes"])
    h4 = sum(1 for r in results if r["first"] in (2, 3))
    rows = []
    for r in results:
        rows.append(f"| {r['slug']} | {r['boards']} | {len(r['spikes'])} | {r['worst']:.2f} | "
                    f"{'yes' if r['boards'] and not r['spikes'] else 'no'} | {r['first']} | "
                    f"{'yes' if r['first'] in (2, 3) else 'no'} |")
        print(r["slug"], r["boards"], r["spikes"], f"{r['worst']:.2f}", r["first"])
    today = dt.date.today().isoformat()
    lines = [f"# Difficulty ramp and first new idea · {today}", "",
             "QA checklist L4 (smooth difficulty ramp: no board much harder than the next five) and H4 (an "
             "\"aha\" in the first three boards). Each game's `tests/test_breathers.gd` prints its own "
             "documented effort score per board (solver steps, search nodes or a weighted clue count, "
             "described in its DESIGN.md § Level plan); `tests/test_level_plan.gd` prints the idea "
             "schedule. A board is a spike when its score is above max(1.25 x next, next + 1), where next "
             "is the hardest of the five boards after it; breathers dip below their neighbours by design "
             "and are allowed. Board sizes only grow, except where a game's plan uses a smaller breather "
             "board. Run by `tools/store_catalog/ramp_report.py`; each game's own tests assert the same rules.",
             "", f"**L4: {l4}/{len(results)} games without a spike. H4: {h4}/{len(results)} games introduce "
             "their first new idea on board 2 or 3.**", "",
             "| Game | Boards | Spikes | Worst ratio to next five | L4 | First new idea (board) | H4 |",
             "|---|---|---|---|---|---|---|", *rows]
    (ROOT / "docs" / "qa" / f"level-ramp-{today}.md").write_text("\n".join(lines) + "\n")
    return 0 if l4 == h4 == len(results) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
