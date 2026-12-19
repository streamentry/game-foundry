#!/usr/bin/env python3
"""Evaluate which live titles meet pre-conditions to PROPOSE an owner-authorized
ethical one-time Patron IAP pilot. Never enables IAP automatically.

Usage:
  python3 tools/analytics/monetization_readiness.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "analytics"))

import store_metrics  # noqa: E402

MIN_VERIFIED_DOWNLOADS = 500


def evaluate(root: Path = ROOT, min_downloads: int = MIN_VERIFIED_DOWNLOADS) -> dict:
    live_doc = json.loads((root / "sites/puzzles/data/store_live.json").read_text(encoding="utf-8"))
    live_games = live_doc.get("games", {})
    rows = store_metrics.load_metrics(root / "store/metrics-daily.csv")
    summary = store_metrics.summarize(rows)

    downloads_by_slug: dict[str, int] = {}
    for g in summary["games"]:
        dl = g["total_first_time_downloads"] or 0
        downloads_by_slug[g["game_slug"]] = downloads_by_slug.get(g["game_slug"], 0) + dl

    eligible = []
    pending_data = []
    for slug, info in sorted(live_games.items()):
        is_live = bool(info.get("apple", {}).get("live") or info.get("play", {}).get("live"))
        if not is_live:
            continue
        total_dl = downloads_by_slug.get(slug, 0)
        entry = {
            "slug": slug,
            "verified_downloads": total_dl,
            "apple_live": bool(info.get("apple", {}).get("live")),
            "play_live": bool(info.get("play", {}).get("live")),
            "owner_authorization": "REQUIRED_PENDING",
        }
        if total_dl >= min_downloads:
            eligible.append(entry)
        else:
            pending_data.append(entry)
    return {
        "min_verified_downloads": min_downloads,
        "eligible_to_propose": eligible,
        "below_threshold_count": len(pending_data),
    }


def main() -> int:
    res = evaluate(ROOT)
    print(f"Ethical Monetization Pilot Readiness (threshold: {res['min_verified_downloads']} verified downloads)")
    print(f"  Eligible to propose to owner: {len(res['eligible_to_propose'])}")
    print(f"  Live titles below threshold / awaiting analytics capture: {res['below_threshold_count']}")
    for e in res["eligible_to_propose"]:
        print(f"  - {e['slug']}: {e['verified_downloads']} downloads (owner authorization: {e['owner_authorization']})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
