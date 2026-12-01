"""30-minute monkey test for every catalog game (QA checklist T3).

Runs tools/store_catalog/monkey.gd headless in each game for --seconds (default 1800) and
writes docs/qa/monkey-<date>.md. A game passes with exit 0, a MONKEY summary line and no
SCRIPT ERROR / Parse Error / crash lines in its log. Logs go to $STORE_OUT/monkey/<slug>.log.

Usage: python3 tools/store_catalog/monkey_all.py [slug ...] [--seconds N] [--jobs J]
"""
from __future__ import annotations

import datetime as dt
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from catalog import ROOT, select

GODOT = os.environ.get("GODOT", "/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot")
BAD = re.compile(r"SCRIPT ERROR|Parse Error|Segmentation|Abort|CrashHandler|Program crashed", re.I)
MONKEY = re.compile(r"MONKEY actions=(\d+) reloads=(\d+) seconds=(\d+)")


def run(slug: str, seconds: int, logs: Path) -> dict:
    game = ROOT / "games" / slug
    script = ROOT / "tools" / "store_catalog" / "monkey.gd"
    log = logs / f"{slug}.log"
    try:
        p = subprocess.run([GODOT, "--headless", "--script", str(script), "--", str(seconds), "7"],
                           cwd=game, capture_output=True, text=True, timeout=seconds + 300)
        text, rc = p.stdout + p.stderr, p.returncode
    except subprocess.TimeoutExpired as exc:
        text, rc = f"timeout\n{exc.stdout or ''}", 124
    log.write_text(text)
    m = MONKEY.search(text)
    errors = len(BAD.findall(text))
    ok = rc == 0 and m is not None and errors == 0
    return {"slug": slug, "ok": ok, "rc": rc, "errors": errors,
            "actions": int(m.group(1)) if m else 0, "reloads": int(m.group(2)) if m else 0,
            "seconds": int(m.group(3)) if m else 0}


def main(argv: list[str]) -> int:
    args = list(argv)
    seconds, jobs = 1800, 6
    for flag in ("--seconds", "--jobs"):
        if flag in args:
            i = args.index(flag)
            value = int(args[i + 1])
            del args[i:i + 2]
            seconds, jobs = (value, jobs) if flag == "--seconds" else (seconds, value)
    logs = Path(os.environ.get("STORE_OUT", "/Volumes/SSD/game-foundry-store")) / "monkey"
    logs.mkdir(parents=True, exist_ok=True)
    slugs = [g.slug for g in select(args)]
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        results = list(pool.map(lambda s: run(s, seconds, logs), slugs))
    today = dt.date.today().isoformat()
    good = sum(r["ok"] for r in results)
    lines = [f"# Monkey test · {today}", "",
             f"Each game's real main scene, headless Godot 4.7.2, {seconds // 60} minutes of random actions "
             "(60% taps on a random visible enabled button, 40% taps at random screen points) at 414x896, "
             "with a scene reload (app restart reading its own save) every 2,000 actions. A game passes with "
             "exit 0 and no script error or crash in its log (QA checklist T3).", "",
             f"**{good}/{len(results)} games: 0 crashes, 0 script errors.**", "",
             "| Game | Actions | Restarts | Seconds | Errors | Exit |", "|---|---|---|---|---|---|"]
    for r in results:
        lines.append(f"| {r['slug']} | {r['actions']:,} | {r['reloads']} | {r['seconds']} | {r['errors']} | {r['rc']} |")
        print(f"{'PASS' if r['ok'] else 'FAIL'} {r['slug']} actions={r['actions']} errors={r['errors']} rc={r['rc']}", flush=True)
    report = ROOT / "docs" / "qa" / f"monkey-{today}.md"
    report.write_text("\n".join(lines) + "\n")
    print(f"{good}/{len(results)} pass; report {report}")
    return 0 if good == len(results) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
