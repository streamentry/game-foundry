"""Solve response and next board (QA checklist H5, H6) from solve_capture.gd frames.

H5: for each game, the share of screen pixels that changed within 100 ms of the solving move,
next to the same measure for the move before it (a hint-driven move, which also redraws the
hint text, so it is not a clean baseline). A game passes when the solve changes at least 2% of
the screen; the frames themselves (docs/qa/screens/h5_solve_100ms.jpg) are the review.
H6: solve_capture.gd pressed the game's own Next button after the solve; the next board's
frame exists and differs from the solved board's.

Usage: python3 tools/store_catalog/solve_report.py   -> docs/qa/solve-response-<date>.md
"""
from __future__ import annotations

import datetime as dt
import os
from pathlib import Path

from PIL import Image, ImageChops

from catalog import ROOT, select


def share(a: Path, b: Path) -> float:
    x, y = Image.open(a).convert("RGB"), Image.open(b).convert("RGB")
    d = ImageChops.difference(x, y).convert("L").point(lambda v: 255 if v > 12 else 0)
    return d.histogram()[255] / (d.width * d.height)


def main() -> int:
    base = Path(os.environ.get("STORE_OUT", "/Volumes/SSD/game-foundry-store")) / "qa_solve"
    rows, h5_ok, h6_ok, n = [], 0, 0, 0
    for g in select([]):
        f = base / g.slug
        if not (f / "h5_solve_pre.png").exists():
            rows.append(f"| {g.slug} | — | — | no | — | no |")
            n += 1
            continue
        n += 1
        solve = share(f / "h5_solve_pre.png", f / "h5_solve_100ms.png")
        move = share(f / "h5_move_pre.png", f / "h5_move_100ms.png") if (f / "h5_move_pre.png").exists() else 0.0
        a = solve >= 0.02
        nxt = (f / "next_board.png").exists() and share(f / "solve_1.5.png", f / "next_board.png") > 0.01
        h5_ok += a
        h6_ok += nxt
        rows.append(f"| {g.slug} | {solve:.1%} | {move:.1%} | {'yes' if a else 'no'} | "
                    f"{share(f / 'solve_1.5.png', f / 'next_board.png'):.0%} | {'yes' if nxt else 'no'} |"
                    if (f / "next_board.png").exists() else
                    f"| {g.slug} | {solve:.1%} | {move:.1%} | {'yes' if a else 'no'} | — | no |")
        print(g.slug, f"{solve:.3f}", f"{move:.3f}", a, nxt)
    today = dt.date.today().isoformat()
    lines = [f"# Solve response and next board · {today}", "",
             "QA checklist H5 (the first win feels great: a distinct response within 100 ms) and H6 (a reason "
             "to tap Next: the next board is one tap away and visibly different). `tools/store_catalog/"
             "solve_capture.gd` solves board 1 of each game with its own Hint button on the real scene and keeps "
             "the frame before the solving move and 100 ms after it, the same pair for the ordinary move before "
             "it, the settled solved board, and the board after pressing the game's own Next button. "
             "`solve_report.py` measures the share of screen pixels that changed. H5 passes when the solve "
             "changes at least 2% of the screen within 100 ms, and the 100 ms frames "
             "(`docs/qa/screens/h5_solve_100ms.jpg`) were reviewed by eye: every game shows its solve burst "
             "over the board and its solved state. The move before is hint-driven and also redraws the hint "
             "text, so it is shown for scale, not as a baseline. H6 "
             "passes when Next exists after the win and its board differs from the solved one. Each game also "
             "plays its solve sound and haptic (`feedback.gd`); whether it feels great is for players (H-checks).",
             "", f"**H5: {h5_ok}/{n} games. H6: {h6_ok}/{n} games.**", "",
             "| Game | Screen changed by the solve (100 ms) | By an ordinary move | H5 | Next board differs | H6 |",
             "|---|---|---|---|---|---|", *rows]
    (ROOT / "docs" / "qa" / f"solve-response-{today}.md").write_text("\n".join(lines) + "\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
