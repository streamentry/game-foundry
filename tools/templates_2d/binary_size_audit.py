#!/usr/bin/env python3
"""Audit live binary sizes against AGENTS.md's <50 MB offline-travel target and check
games/*/export_presets.cfg for missing dev/test exclusion filters.

Usage:
  python3 tools/templates_2d/binary_size_audit.py
  python3 tools/templates_2d/binary_size_audit.py --json
"""
from __future__ import annotations

import argparse
import json
import re
import statistics
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LIMIT_MB = 50.0
STRIPPED_GOAL_MB = 30.0
RECOMMENDED_EXCLUDES = ("tests/*", "tools/*", "docs/*")

PRESET_HEADER_RE = re.compile(r"^\[preset\.(\d+)\]$", re.M)


def parse_preset_excludes(cfg_path: Path) -> list[dict]:
    text = cfg_path.read_text(encoding="utf-8", errors="ignore")
    chunks = re.split(r"(?m)^(?=\[preset\.\d+\]$)", text)
    results = []
    for chunk in chunks:
        if not chunk.startswith("[preset."):
            continue
        plat_m = re.search(r'^platform="([^"]+)"', chunk, re.M)
        excl_m = re.search(r'^exclude_filter="([^"]*)"', chunk, re.M)
        if not plat_m:
            continue
        platform = plat_m.group(1)
        if platform not in {"iOS", "Android"}:
            continue
        raw = excl_m.group(1) if excl_m else ""
        tokens = {t.strip() for t in raw.split(",") if t.strip()}
        missing = [e for e in RECOMMENDED_EXCLUDES if e not in tokens]
        results.append({"platform": platform, "exclude_filter": raw, "missing": missing})
    return results


def audit(root: Path = ROOT) -> dict:
    live_path = root / "sites/puzzles/data/store_live.json"
    live_doc = json.loads(live_path.read_text(encoding="utf-8"))
    live_games = live_doc.get("games", {})

    ios_sizes_mb = []
    over_50mb = []
    for slug, info in sorted(live_games.items()):
        apple = info.get("apple", {})
        if apple.get("live") and apple.get("size_bytes"):
            mb = round(apple["size_bytes"] / 1_000_000, 1)
            ios_sizes_mb.append(mb)
            if mb >= LIMIT_MB:
                over_50mb.append({"slug": slug, "size_mb": mb})

    preset_gaps = []
    games_dir = root / "games"
    for g in sorted(p for p in games_dir.iterdir() if p.is_dir()):
        cfg = g / "export_presets.cfg"
        if not cfg.exists():
            continue
        for item in parse_preset_excludes(cfg):
            if item["missing"]:
                preset_gaps.append({"slug": g.name, "platform": item["platform"], "missing": item["missing"]})

    return {
        "ios_live_measured": len(ios_sizes_mb),
        "min_mb": min(ios_sizes_mb) if ios_sizes_mb else None,
        "median_mb": round(statistics.median(ios_sizes_mb), 1) if ios_sizes_mb else None,
        "max_mb": max(ios_sizes_mb) if ios_sizes_mb else None,
        "over_50mb_count": len(over_50mb),
        "stripped_goal_mb": STRIPPED_GOAL_MB,
        "preset_exclude_gaps_count": len(preset_gaps),
        "preset_exclude_gaps_sample": preset_gaps[:15],
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)
    rep = audit(ROOT)
    if args.json:
        print(json.dumps(rep, indent=2))
        return 0
    print("Binary Size & Export Exclude Audit")
    print(
        f"  Live iOS apps measured: {rep['ios_live_measured']} | "
        f"min={rep['min_mb']} MB, median={rep['median_mb']} MB, max={rep['max_mb']} MB"
    )
    print(f"  Over 50 MB offline-travel target: {rep['over_50mb_count']} / {rep['ios_live_measured']}")
    print(f"  Stripped 2D template target: < {rep['stripped_goal_mb']} MB (see tools/templates_2d/custom_2d.py)")
    print(f"  iOS/Android export presets missing recommended excludes (tests/*, tools/*, docs/*): {rep['preset_exclude_gaps_count']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
