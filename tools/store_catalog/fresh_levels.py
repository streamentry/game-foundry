"""Run every game's generator in --fresh mode and record the result (QA L8).

Each generator makes N new boards from a seed outside the shipped range, runs all of its
own checks, rejects boards equal to shipped ones, writes nothing into games/, and prints
  FRESH <slug> seed=<S> made=<N> verified=<N> shipped_duplicates=0 seconds=<T>

Usage: python3 tools/store_catalog/fresh_levels.py [slug ...] [--seed S] [--count N] [--jobs J]
Writes docs/qa/fresh-levels-<date>.md and exits 1 if any game fails.
"""
from __future__ import annotations

import datetime as dt
import re
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

from catalog import ROOT, select

LINE = re.compile(r"^FRESH (\S+) seed=(\d+) made=(\d+) verified=(\d+) shipped_duplicates=(\d+) seconds=([\d.]+)", re.M)
TIMEOUT = 600


def run_game(slug: str, seed: int, count: int) -> dict:
    script = ROOT / "tools" / "levelgen" / f"{slug}.py"
    if not script.exists():
        return {"slug": slug, "ok": False, "note": "no generator"}
    started = time.time()
    try:
        p = subprocess.run([sys.executable, str(script), "--fresh", str(seed), "--count", str(count)],
                           cwd=ROOT, capture_output=True, text=True, timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        return {"slug": slug, "ok": False, "note": f"timeout after {TIMEOUT}s"}
    found = LINE.findall(p.stdout + p.stderr)
    if p.returncode != 0 or not found:
        tail = (p.stdout + p.stderr).strip().splitlines()[-1:] or ["no output"]
        return {"slug": slug, "ok": False, "note": f"rc={p.returncode}: {tail[0][:120]}"}
    _, s, made, verified, dups, secs = found[-1]
    ok = int(made) == int(verified) == count and int(dups) == 0
    return {"slug": slug, "ok": ok, "seed": int(s), "made": int(made), "verified": int(verified),
            "dups": int(dups), "seconds": float(secs) or round(time.time() - started, 1), "note": ""}


def main(argv: list[str]) -> int:
    args = list(argv)
    seed, count, jobs = 7, 20, 4
    for flag in ("--seed", "--count", "--jobs"):
        if flag in args:
            i = args.index(flag)
            value = int(args[i + 1])
            del args[i:i + 2]
            if flag == "--seed":
                seed = value
            elif flag == "--count":
                count = value
            else:
                jobs = value
    slugs = [g.slug for g in select(args)]
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        results = list(pool.map(lambda s: run_game(s, seed, count), slugs))
    today = dt.date.today().isoformat()
    good = sum(r["ok"] for r in results)
    lines = [f"# Fresh-board generator run · {today}", "",
             f"Every game's generator in `--fresh {seed} --count {count}` mode: new boards from a seed outside "
             "the shipped range, all of the generator's own checks, boards equal to shipped ones rejected, "
             "nothing written into `games/` (QA checklist L8).", "",
             f"**{good}/{len(results)} generators made {count} verified new boards.**", "",
             "| Game | Made | Verified | Equal to shipped | Seconds | Note |", "|---|---|---|---|---|---|"]
    for r in results:
        lines.append(f"| {r['slug']} | {r.get('made', '–')} | {r.get('verified', '–')} | "
                     f"{r.get('dups', '–')} | {r.get('seconds', '–')} | {r['note']} |")
        print(f"{'PASS' if r['ok'] else 'FAIL'} {r['slug']} {r['note']}", flush=True)
    report = ROOT / "docs" / "qa" / f"fresh-levels-{today}.md"
    report.write_text("\n".join(lines) + "\n")
    print(f"{good}/{len(results)} generators pass; report {report}")
    return 0 if good == len(results) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
