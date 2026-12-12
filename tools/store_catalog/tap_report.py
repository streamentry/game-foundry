"""Tap response report (QA checklist F1) from tap_response.gd logs.

Reads $STORE_OUT/qa_tap/<slug>.log (one "TAP <slug> controls=N answered=A silent=S busy=B" line,
plus a line per silent or busy control) and writes docs/qa/tap-response-<date>.md.

Run the probe per game first:
  Godot --path games/<slug> --windowed --resolution 414x896 --script <abs>/tap_response.gd -- 80
Usage: python3 tools/store_catalog/tap_report.py
"""
from __future__ import annotations

import datetime as dt
import os
import re
from pathlib import Path

from catalog import ROOT, select

TAP = re.compile(r"TAP \S+ controls=(\d+) answered=(\d+) silent=(\d+) busy=(\d+)")


def main() -> int:
    base = Path(os.environ.get("STORE_OUT", "/Volumes/SSD/game-foundry-store")) / "qa_tap"
    rows, total, answered, clean = [], 0, 0, 0
    for g in select([]):
        log = base / f"{g.slug}.log"
        m = TAP.search(log.read_text()) if log.exists() else None
        if not m:
            rows.append(f"| {g.slug} | — | — | — | — | no run |")
            continue
        n, a, s, b = map(int, m.groups())
        total += n
        answered += a
        ok = s == 0 and b == 0 and a == n
        clean += ok
        rows.append(f"| {g.slug} | {n} | {a} | {s} | {b} | {'yes' if ok else 'no'} |")
    today = dt.date.today().isoformat()
    lines = [f"# Every tap answers · {today}", "",
             "QA checklist F1 (visible response within 100 ms on every input). `tools/store_catalog/"
             "tap_response.gd` loads each game's real main scene in a 414x896 window and taps every visible "
             "control that takes input (buttons and drawn boards) through Input, as a touch arrives on a "
             "device: it scrolls the control into view, lets the screen settle, films 100 ms without input "
             "(so an idle animation is never mistaken for an answer), then taps (down, up 50 ms later) and "
             "checks every frame drawn in the next 100 ms for changed pixels inside the control. Every "
             "button dips on finger-down and drawn boards show a touch ring where the finger landed "
             "(`scripts/motion.gd`), so a tap answers even when its effect shows elsewhere.", "",
             f"**{clean}/{len(rows)} games: every control answered. {answered} of {total} controls in all.**", "",
             "| Game | Controls tapped | Answered within 100 ms | Silent | Still animating without input | Pass |",
             "|---|---|---|---|---|---|", *rows]
    (ROOT / "docs" / "qa" / f"tap-response-{today}.md").write_text("\n".join(lines) + "\n")
    print(f"{clean}/{len(rows)} games; {answered}/{total} controls")
    return 0 if clean == len(rows) else 1


if __name__ == "__main__":
    raise SystemExit(main())
