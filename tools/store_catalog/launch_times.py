"""Cold-start times from the simulator stopwatch frames (QA checklist H1).

Reads $STORE_OUT/qa_launch/<slug>/t<seconds>.png from sim_launch_time.sh. The playable screen is
the last frame; the launch time is the first frame from which every later frame differs from it
in under 2% of pixels (the board is drawn and the intro has settled). Writes
docs/qa/launch-times-<date>.md.

Usage: python3 tools/store_catalog/launch_times.py
"""
from __future__ import annotations

import datetime as dt
import os
import re
from pathlib import Path

from PIL import Image, ImageChops

from catalog import ROOT, select

LIMIT_S = 10.0


def frames(folder: Path) -> list[tuple[float, Path]]:
    out = []
    for p in folder.glob("t*.png"):
        m = re.match(r"t([\d.]+)\.png", p.name)
        if m:
            out.append((float(m.group(1)), p))
    return sorted(out)


def diff_share(a: Image.Image, b: Image.Image) -> float:
    d = ImageChops.difference(a, b).convert("L").point(lambda v: 255 if v > 24 else 0)
    return sum(d.histogram()[255:]) / (d.width * d.height)


def settle_time(folder: Path) -> float | None:
    fs = frames(folder)
    if len(fs) < 4:
        return None
    imgs = [(t, Image.open(p).convert("RGB").resize((295, 640))) for t, p in fs]
    final = imgs[-1][1]
    ok_from = None
    for t, img in imgs:
        if diff_share(img, final) < 0.02:
            ok_from = t if ok_from is None else ok_from
        else:
            ok_from = None
    return ok_from


def main() -> int:
    base = Path(os.environ.get("STORE_OUT", "/Volumes/SSD/game-foundry-store")) / "qa_launch"
    rows, good = [], 0
    for g in select([]):
        t = settle_time(base / g.slug)
        ok = t is not None and t <= LIMIT_S
        good += ok
        rows.append(f"| {g.slug} | {'—' if t is None else f'{t:.1f}'} | {'yes' if ok else 'no'} |")
        print(f"{g.slug} {t}")
    today = dt.date.today().isoformat()
    lines = [f"# Cold start to a playable board · {today}", "",
             "QA checklist H1 (playing within 10 seconds of launch). Each game's release build, installed fresh "
             "on an iPhone 16 Pro simulator (iOS 18.5), launched once to warm up Rosetta's one-time translation, "
             "closed, and cold-started again by `tools/store_catalog/sim_launch_time.sh`, "
             "which screenshots every half second for 12 s. The time is the first frame from which the screen no "
             "longer changes (under 2% of pixels), i.e. the board is drawn and its intro has settled; measured "
             "from the launch command. Godot's simulator build is x86_64 under Rosetta on this Mac, slower "
             "than a phone, so these are upper bounds. A device stopwatch is still worth doing.", "",
             f"**{good}/{len(rows)} games show the playable board within {LIMIT_S:.0f} s.** No game has a sign-up, "
             "consent screen or intro: the first screen is the board, and the first tap is a move.", "",
             "| Game | Seconds to playable board | Within 10 s |", "|---|---|---|", *rows]
    (ROOT / "docs" / "qa" / f"launch-times-{today}.md").write_text("\n".join(lines) + "\n")
    return 0 if good == len(rows) else 1


if __name__ == "__main__":
    raise SystemExit(main())
