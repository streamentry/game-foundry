"""Run the pinned Godot import and every tests/test_*.gd in every catalog game (QA T5).

Usage: python3 tools/store_catalog/run_all_tests.py [slug ...] [--jobs N] [--report PATH]
Writes a Markdown report (default docs/qa/test-run-<date>.md) with each test's
exit code and summary line, and exits 1 if any import or test fails or logs a
SCRIPT ERROR / Parse Error.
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
BAD = re.compile(r"SCRIPT ERROR|Parse Error|^ERROR: FAIL", re.M)
SUMMARY = re.compile(r"(checks?\s*=?\s*\d+.*|PASS.*|\d+ checks?, \d+ failures?.*)$", re.M | re.I)
TIMEOUT = 300


def run(cmd: list[str], cwd: Path) -> tuple[int, str]:
    try:
        p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=TIMEOUT)
        return p.returncode, p.stdout + p.stderr
    except subprocess.TimeoutExpired as exc:
        return 124, f"timeout after {TIMEOUT}s\n{exc.stdout or ''}"


def run_game(slug: str) -> dict:
    game = ROOT / "games" / slug
    rc, out = run([GODOT, "--headless", "--import"], game)
    rows = [("import", rc, "ok" if rc == 0 else out.strip().splitlines()[-1:])]
    ok = rc == 0
    for test in sorted((game / "tests").glob("test_*.gd")):
        rc, out = run([GODOT, "--headless", "--script", f"res://tests/{test.name}"], game)
        bad = bool(BAD.search(out))
        found = SUMMARY.findall(out)
        summary = found[-1].strip()[:90] if found else ""
        rows.append((test.name, rc, summary + ("  (error lines in log)" if bad else "")))
        ok = ok and rc == 0 and not bad
    return {"slug": slug, "ok": ok, "rows": rows}


def main(argv: list[str]) -> int:
    jobs = 4
    report = ROOT / "docs/qa" / f"test-run-{dt.date.today().isoformat()}.md"
    args = list(argv)
    if "--jobs" in args:
        i = args.index("--jobs"); jobs = int(args[i + 1]); del args[i:i + 2]
    if "--report" in args:
        i = args.index("--report"); report = Path(args[i + 1]); del args[i:i + 2]
    slugs = [g.slug for g in select(args)]
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        results = list(pool.map(run_game, slugs))
    commit = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    lines = [f"# Godot catalog test run · {dt.date.today().isoformat()}", "",
             f"Godot `{Path(GODOT).parent.parent.parent.name}` headless, commit `{commit}` plus working tree. "
             "Every game: `--import`, then every `tests/test_*.gd`. A test passes with exit code 0 and no "
             "`SCRIPT ERROR` / `Parse Error` lines.", ""]
    total = sum(len(r["rows"]) - 1 for r in results)
    passed = sum(1 for r in results for name, rc, s in r["rows"][1:] if rc == 0 and "error lines" not in str(s))
    lines += [f"**{sum(r['ok'] for r in results)}/{len(results)} games clean · {passed}/{total} test files pass.**", ""]
    for r in results:
        lines += [f"## {r['slug']} · {'PASS' if r['ok'] else 'FAIL'}", "", "| File | Exit | Summary |", "|---|---|---|"]
        for name, rc, summary in r["rows"]:
            lines.append(f"| {name} | {rc} | {summary if isinstance(summary, str) else ' '.join(summary)} |")
        lines.append("")
        print(f"{'PASS' if r['ok'] else 'FAIL'} {r['slug']} " +
              " ".join(f"{n}={rc}" for n, rc, _ in r["rows"] if rc != 0), flush=True)
    report.parent.mkdir(parents=True, exist_ok=True)
    report.write_text("\n".join(lines) + "\n")
    print(f"{passed}/{total} test files pass; report {report}")
    return 0 if all(r["ok"] for r in results) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
