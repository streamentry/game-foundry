#!/usr/bin/env python3
"""Offline release-control-plane audit: reconcile store/release-status.csv against
sites/puzzles/data/store_live.json without network or credentials.

Detects:
  1. Duplicate (store_id, platform) or (game, platform) rows in store/release-status.csv
  2. Stale ledger states (CSV says WAITING_FOR_REVIEW / DRAFT / APP_NOT_CREATED while store_live.json shows live)
  3. Rejections (REJECTED) that need owner attention in Resolution Center
  4. Stranded VALID builds mentioned in next_step notes
  5. Live games missing ratings (rating_count == 0)

Usage:
  python3 tools/store_catalog/release_audit.py
  python3 tools/store_catalog/release_audit.py --json
"""
from __future__ import annotations

import argparse
import csv
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RELEASE_CSV = ROOT / "store" / "release-status.csv"
STORE_LIVE_JSON = ROOT / "sites" / "puzzles" / "data" / "store_live.json"

APPLE_ID_RE = re.compile(r"\b(\d{9,12})\b")
PKG_RE = re.compile(r"\b(com\.[a-z0-9_.]+)\b")


def extract_key(row: dict) -> tuple[str, str]:
    platform = (row.get("platform") or "").strip().lower()
    store_id = (row.get("store_id") or "").strip()
    if platform == "ios":
        m = APPLE_ID_RE.search(store_id)
        if m:
            return ("ios", m.group(1))
    elif platform == "android":
        m = PKG_RE.search(store_id)
        if m:
            return ("android", m.group(1))
    return (platform, (row.get("game") or "").strip().casefold())


def audit(root: Path = ROOT) -> dict:
    csv_path = root / "store" / "release-status.csv"
    live_path = root / "sites" / "puzzles" / "data" / "store_live.json"

    with csv_path.open(encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f))
    live_doc = json.loads(live_path.read_text(encoding="utf-8"))
    live_games = live_doc.get("games", {})

    by_key: dict[tuple[str, str], list[dict]] = defaultdict(list)
    for row in rows:
        by_key[extract_key(row)].append(row)

    duplicates = []
    exact_duplicates = []
    seen_rows: dict[tuple, int] = {}
    for row in rows:
        sig = tuple((k, (row.get(k) or "").strip()) for k in sorted(row))
        seen_rows[sig] = seen_rows.get(sig, 0) + 1
    for sig, n in seen_rows.items():
        if n > 1:
            data = dict(sig)
            exact_duplicates.append({
                "game": data.get("game", ""),
                "platform": data.get("platform", ""),
                "version": data.get("version", ""),
                "state": data.get("state", ""),
                "checked": data.get("checked", ""),
                "count": n,
            })
    rejected = []
    stranded_notes = []

    for key, group in sorted(by_key.items()):
        if len(group) > 1:
            duplicates.append({
                "platform": key[0],
                "id": key[1],
                "count": len(group),
                "games": sorted({r.get("game", "") for r in group}),
                "states": [r.get("state", "") for r in group],
            })
        latest = max(group, key=lambda r: r.get("checked", ""))
        state_upper = (latest.get("state") or "").upper()
        if "REJECTED" in state_upper:
            rejected.append({
                "game": latest.get("game", ""),
                "platform": latest.get("platform", ""),
                "version": latest.get("version", ""),
                "checked": latest.get("checked", ""),
                "next_step": latest.get("next_step", ""),
            })
        nxt = (latest.get("next_step") or "") + " " + (latest.get("version") or "")
        if re.search(r"uploaded.{0,30}not submitted|never been submitted|submit.*after.*approval|STRANDED VALID", nxt, re.I):
            stranded_notes.append({
                "game": latest.get("game", ""),
                "platform": latest.get("platform", ""),
                "checked": latest.get("checked", ""),
                "note": latest.get("next_step", ""),
            })

    stale_live = []
    zero_rating_ios = []
    ios_live_count = 0
    play_live_count = 0

    for slug, info in sorted(live_games.items()):
        apple = info.get("apple", {})
        play = info.get("play", {})
        if apple.get("live"):
            ios_live_count += 1
            if (apple.get("rating_count") or 0) == 0:
                zero_rating_ios.append(slug)
            aid = str(apple.get("id", "")).strip()
            group = by_key.get(("ios", aid), [])
            if group:
                latest = max(group, key=lambda r: r.get("checked", ""))
                st = (latest.get("state") or "").upper()
                if "READY_FOR_SALE" not in st and "LIVE" not in (latest.get("next_step") or "").upper():
                    stale_live.append({
                        "slug": slug,
                        "platform": "iOS",
                        "store_id": aid,
                        "csv_state": latest.get("state", ""),
                        "csv_checked": latest.get("checked", ""),
                        "live_version": apple.get("version", ""),
                    })
        if play.get("live"):
            play_live_count += 1
            pkg = str(play.get("package", "")).strip()
            group = by_key.get(("android", pkg), [])
            if group:
                latest = max(group, key=lambda r: r.get("checked", ""))
                st = (latest.get("state") or "").upper()
                if st in {"APP_NOT_CREATED", "NOT_CREATED", "NOT CREATED", "DRAFT"}:
                    stale_live.append({
                        "slug": slug,
                        "platform": "Android",
                        "store_id": pkg,
                        "csv_state": latest.get("state", ""),
                        "csv_checked": latest.get("checked", ""),
                        "live_version": "live",
                    })

    return {
        "store_live_checked": live_doc.get("checked", "unknown"),
        "csv_rows": len(rows),
        "ios_live_count": ios_live_count,
        "play_live_count": play_live_count,
        "ios_zero_rating_count": len(zero_rating_ios),
        "duplicate_entries": duplicates,
        "exact_duplicate_rows": exact_duplicates,
        "stale_live_rows": stale_live,
        "rejected_rows": rejected,
        "stranded_build_notes": stranded_notes,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", action="store_true", help="output machine-readable JSON")
    parser.add_argument("--strict", action="store_true", help="exit 1 when the ledger has exact duplicate rows")
    args = parser.parse_args(argv)
    report = audit(ROOT)
    strict_rc = 1 if args.strict and report["exact_duplicate_rows"] else 0
    if args.json:
        print(json.dumps(report, indent=2))
        return strict_rc
    print(f"Release Control-Plane Audit (store_live checked: {report['store_live_checked']})")
    print(f"  CSV rows: {report['csv_rows']} | Live iOS: {report['ios_live_count']} (0-rating: {report['ios_zero_rating_count']}) | Live Play: {report['play_live_count']}")
    print(f"  Duplicate (store_id, platform) entries in release-status.csv: {len(report['duplicate_entries'])}")
    print(f"  Exact duplicate rows (identical in every column, safe to delete): {len(report['exact_duplicate_rows'])}")
    for item in report["exact_duplicate_rows"]:
        print(f"  [EXACT-DUP] {item['game']} ({item['platform']} {item['version']} {item['state']}, {item['checked']}) x{item['count']}")
    print(f"  Stale CSV rows (live in store_live.json, not marked live in CSV): {len(report['stale_live_rows'])}")
    print(f"  Rejected rows requiring Resolution Center review: {len(report['rejected_rows'])}")
    print(f"  Uploaded/stranded build notes pending submission: {len(report['stranded_build_notes'])}")
    for item in report["rejected_rows"]:
        print(f"  [REJECTED] {item['game']} ({item['platform']} {item['version']}): {item['next_step']}")
    for item in report["stranded_build_notes"][:10]:
        print(f"  [STRANDED] {item['game']} ({item['platform']}, {item['checked']}): {item['note'][:100]}")
    return strict_rc


if __name__ == "__main__":
    raise SystemExit(main())
