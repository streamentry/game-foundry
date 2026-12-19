#!/usr/bin/env python3
"""Audit live binary sizes against AGENTS.md's <50 MB offline-travel target and check
games/*/export_presets.cfg for missing dev/test exclusion filters.

Usage:
  python3 tools/templates_2d/binary_size_audit.py
  python3 tools/templates_2d/binary_size_audit.py --json
  python3 tools/templates_2d/binary_size_audit.py --fix-excludes [--slug <slug>] [--dry-run]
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


def fix_preset_excludes(cfg_path: Path, write: bool = True) -> dict:
    """Append missing RECOMMENDED_EXCLUDES to iOS/Android presets in export_presets.cfg.

    Preserves existing tokens, Web/desktop presets, other keys, and original line endings.
    """
    raw_bytes = cfg_path.read_bytes()
    newline = "\r\n" if b"\r\n" in raw_bytes else "\n"
    text = raw_bytes.decode("utf-8", errors="ignore").replace("\r\n", "\n")
    chunks = re.split(r"(?m)(?=^\[preset\.\d+\]$)", text)
    updated_presets: list[dict] = []
    out_chunks: list[str] = []

    for chunk in chunks:
        if not chunk.startswith("[preset."):
            out_chunks.append(chunk)
            continue
        plat_m = re.search(r'^platform="([^"]+)"', chunk, re.M)
        if not plat_m or plat_m.group(1) not in {"iOS", "Android"}:
            out_chunks.append(chunk)
            continue
        platform = plat_m.group(1)
        excl_m = re.search(r'^(exclude_filter=")([^"]*)(")', chunk, re.M)
        if not excl_m:
            out_chunks.append(chunk)
            continue
        existing = [t.strip() for t in excl_m.group(2).split(",") if t.strip()]
        missing = [e for e in RECOMMENDED_EXCLUDES if e not in existing]
        if not missing:
            out_chunks.append(chunk)
            continue
        new_val = ", ".join(existing + missing)
        new_chunk = (
            chunk[: excl_m.start()]
            + f'{excl_m.group(1)}{new_val}{excl_m.group(3)}'
            + chunk[excl_m.end() :]
        )
        out_chunks.append(new_chunk)
        updated_presets.append({"platform": platform, "added": missing, "exclude_filter": new_val})

    changed = bool(updated_presets)
    if changed and write:
        new_text = "".join(out_chunks)
        if newline == "\r\n":
            new_text = new_text.replace("\n", "\r\n")
        cfg_path.write_bytes(new_text.encode("utf-8"))

    return {"path": str(cfg_path), "changed": changed, "updated_presets": updated_presets}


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


def fix_all_excludes(root: Path = ROOT, slugs: list[str] | None = None, write: bool = True) -> dict:
    games_dir = root / "games"
    targets = [games_dir / s for s in slugs] if slugs else sorted(p for p in games_dir.iterdir() if p.is_dir())
    modified: list[dict] = []
    presets_updated = 0
    for g in targets:
        cfg = g / "export_presets.cfg"
        if not cfg.exists():
            continue
        res = fix_preset_excludes(cfg, write=write)
        if res["changed"]:
            modified.append({"slug": g.name, "updated_presets": res["updated_presets"]})
            presets_updated += len(res["updated_presets"])
    return {
        "dry_run": not write,
        "games_modified": len(modified),
        "presets_updated": presets_updated,
        "details": modified,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", action="store_true")
    parser.add_argument(
        "--fix-excludes",
        action="store_true",
        help="Append missing recommended excludes (tests/*, tools/*, docs/*) to iOS/Android presets.",
    )
    parser.add_argument(
        "--slug",
        action="append",
        dest="slugs",
        help="Limit --fix-excludes to specific game slug(s) (repeatable).",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Report changes for --fix-excludes without modifying files.",
    )
    args = parser.parse_args(argv)
    if args.fix_excludes:
        res = fix_all_excludes(ROOT, slugs=args.slugs, write=not args.dry_run)
        if args.json:
            print(json.dumps(res, indent=2))
            return 0
        mode = "Dry-run" if res["dry_run"] else "Updated"
        print(
            f"{mode}: {res['games_modified']} game(s), "
            f"{res['presets_updated']} iOS/Android preset(s)"
        )
        return 0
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
