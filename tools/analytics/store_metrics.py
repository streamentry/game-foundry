#!/usr/bin/env python3
"""Store analytics ingestion, validation, and browser-use capture helpers.

Designed for read-only browser automation (browser-use / authenticated Chrome)
reading App Store Connect Analytics (bypassing API key HTTP 403) and Google Play
Console Statistics, normalizing snapshots into store/metrics-daily.csv.

Never fabricates metrics: missing values remain explicit 'unknown' and total
first_time_downloads are kept separate from organic_search_downloads.

Usage:
  python3 tools/analytics/store_metrics.py --validate
  python3 tools/analytics/store_metrics.py --ingest snapshot.json
  python3 tools/analytics/store_metrics.py --report
  python3 tools/analytics/store_metrics.py --browser-task apple
  python3 tools/analytics/store_metrics.py --browser-task play
"""
from __future__ import annotations

import argparse
import csv
import json
import statistics
import sys
from collections import defaultdict
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
METRICS_CSV = ROOT / "store" / "metrics-daily.csv"
STORE_LIVE_JSON = ROOT / "sites" / "puzzles" / "data" / "store_live.json"

FIELDS = [
    "date",
    "game_slug",
    "platform",
    "country",
    "capture_method",
    "impressions",
    "product_page_views",
    "first_time_downloads",
    "organic_search_downloads",
    "d1_retention_pct",
    "d7_retention_pct",
    "d30_retention_pct",
    "active_devices_30d",
    "crashes",
    "ratings_count",
    "average_rating",
    "notes",
]

INT_FIELDS = {
    "impressions",
    "product_page_views",
    "first_time_downloads",
    "organic_search_downloads",
    "active_devices_30d",
    "crashes",
    "ratings_count",
}
PCT_FIELDS = {"d1_retention_pct", "d7_retention_pct", "d30_retention_pct"}
VALID_PLATFORMS = {"ios", "android"}
VALID_CAPTURE_METHODS = {"browser-use", "console-export", "api", "manual"}


def known_slugs(root: Path = ROOT) -> set[str]:
    games_dir = root / "games"
    if not games_dir.exists():
        return set()
    return {p.name for p in games_dir.iterdir() if p.is_dir() and not p.name.startswith(".")}


def normalize_value(field: str, raw) -> str:
    if raw is None:
        return "unknown"
    if isinstance(raw, bool):
        raise ValueError(f"{field} cannot be boolean: {raw!r}")
    text = str(raw).strip()
    if text == "" or text.lower() in {"unknown", "n/a", "none", "-", "null"}:
        return "unknown"
    if field in INT_FIELDS:
        cleaned = text.replace(",", "")
        val = int(cleaned)
        if val < 0:
            raise ValueError(f"{field} cannot be negative: {val}")
        return str(val)
    if field in PCT_FIELDS:
        cleaned = text.rstrip("%").strip()
        val = float(cleaned)
        if not (0.0 <= val <= 100.0):
            raise ValueError(f"{field} out of [0, 100]: {val}")
        return f"{val:.2f}"
    if field == "average_rating":
        val = float(text)
        if not (0.0 <= val <= 5.0):
            raise ValueError(f"average_rating out of [0, 5]: {val}")
        return f"{val:.2f}"
    return text


def validate_row(row: dict, valid_slugs: set[str] | None = None) -> tuple[dict, list[str]]:
    errors: list[str] = []
    out: dict[str, str] = {}

    raw_date = str(row.get("date", "")).strip()
    try:
        parsed_date = date.fromisoformat(raw_date)
        if parsed_date > date.today():
            errors.append(f"future date not allowed: {raw_date}")
    except ValueError:
        errors.append(f"invalid ISO date: {raw_date!r}")
    out["date"] = raw_date

    slug = str(row.get("game_slug", "")).strip()
    if not slug:
        errors.append("missing game_slug")
    elif valid_slugs is not None and slug not in valid_slugs:
        errors.append(f"unknown game_slug: {slug}")
    out["game_slug"] = slug

    platform = str(row.get("platform", "")).strip().lower()
    if platform not in VALID_PLATFORMS:
        errors.append(f"invalid platform {platform!r} (expected ios or android)")
    out["platform"] = platform

    country = str(row.get("country", "")).strip().upper() or "ALL"
    if country != "ALL" and (len(country) != 2 or not country.isalpha()):
        errors.append(f"invalid country {country!r} (expected ISO-2 or ALL)")
    out["country"] = country

    method = str(row.get("capture_method", "")).strip().lower()
    if method not in VALID_CAPTURE_METHODS:
        errors.append(f"invalid capture_method {method!r}")
    out["capture_method"] = method

    for field in FIELDS[5:]:
        if field == "notes":
            out[field] = str(row.get("notes") or "").strip()
            continue
        try:
            out[field] = normalize_value(field, row.get(field))
        except (ValueError, TypeError) as exc:
            errors.append(str(exc))
            out[field] = "unknown"

    # Guardrail: organic_search_downloads cannot exceed first_time_downloads when both known
    ftd = out["first_time_downloads"]
    osd = out["organic_search_downloads"]
    if ftd != "unknown" and osd != "unknown" and int(osd) > int(ftd):
        errors.append(f"organic_search_downloads ({osd}) exceeds first_time_downloads ({ftd})")

    # Guardrail: zero ratings cannot carry a numeric average_rating
    if out["ratings_count"] == "0" and out["average_rating"] != "unknown":
        errors.append(f"average_rating ({out['average_rating']}) must be unknown when ratings_count is 0")

    return out, errors


def load_metrics(csv_path: Path = METRICS_CSV) -> list[dict]:
    if not csv_path.exists():
        return []
    with csv_path.open(encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def ingest_snapshot(snapshot_path: Path, csv_path: Path = METRICS_CSV, root: Path = ROOT) -> tuple[int, list[str]]:
    raw = json.loads(snapshot_path.read_text(encoding="utf-8"))
    records = raw.get("rows", raw) if isinstance(raw, dict) else raw
    if not isinstance(records, list):
        return 0, ["snapshot must be a JSON list or an object with a 'rows' list"]

    slugs = known_slugs(root) or None
    existing = load_metrics(csv_path)
    merged: dict[tuple[str, str, str, str], dict] = {}
    for row in existing:
        key = (row["date"], row["game_slug"], row["platform"], row["country"])
        merged[key] = row

    errors: list[str] = []
    seen_in_snapshot: set[tuple[str, str, str, str]] = set()
    added = 0
    for idx, item in enumerate(records):
        if not isinstance(item, dict):
            errors.append(f"row[{idx}] is not an object")
            continue
        norm, row_errs = validate_row(item, slugs)
        if row_errs:
            errors.extend(f"row[{idx}]: {e}" for e in row_errs)
            continue
        key = (norm["date"], norm["game_slug"], norm["platform"], norm["country"])
        if key in seen_in_snapshot:
            errors.append(f"row[{idx}]: duplicate key in snapshot {key}")
            continue
        seen_in_snapshot.add(key)
        merged[key] = norm
        added += 1

    if errors:
        return 0, errors

    ordered = [merged[k] for k in sorted(merged.keys())]
    csv_path.parent.mkdir(parents=True, exist_ok=True)
    with csv_path.open("w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=FIELDS, lineterminator="\n")
        writer.writeheader()
        writer.writerows(ordered)
    return added, []


def summarize(rows: list[dict]) -> dict:
    by_game: dict[tuple[str, str], list[dict]] = defaultdict(list)
    for row in rows:
        by_game[(row["game_slug"], row["platform"])].append(row)

    games_summary = []
    for (slug, platform), group in sorted(by_game.items()):
        distinct_dates = {r["date"] for r in group}
        dl_by_day: dict[str, int] = defaultdict(int)
        org_by_day: dict[str, int] = defaultdict(int)
        imp_by_day: dict[str, int] = defaultdict(int)
        for r in group:
            day = r["date"]
            if r.get("first_time_downloads", "unknown") != "unknown":
                dl_by_day[day] += int(r["first_time_downloads"])
            if r.get("organic_search_downloads", "unknown") != "unknown":
                org_by_day[day] += int(r["organic_search_downloads"])
            if r.get("impressions", "unknown") != "unknown":
                imp_by_day[day] += int(r["impressions"])
        dl_vals = list(dl_by_day.values())
        org_vals = list(org_by_day.values())
        imp_vals = list(imp_by_day.values())
        mean_dl = round(statistics.mean(dl_vals), 2) if dl_vals else None
        median_dl = round(statistics.median(dl_vals), 2) if dl_vals else None
        # Roadmap checkpoint bands: <0.3 diagnose, 0.3-<1 improve listing, 1-<3 continue, >=3 expand, >=5 prioritize
        if mean_dl is None:
            band = "unknown"
        elif mean_dl < 0.3:
            band = "diagnose_visibility (<0.3/day)"
        elif mean_dl < 1.0:
            band = "improve_listing (0.3-1/day)"
        elif mean_dl < 3.0:
            band = "continue_trial (1-3/day)"
        elif mean_dl < 5.0:
            band = "consider_expansion (3-5/day)"
        else:
            band = "prioritize_winner (>=5/day)"
        games_summary.append({
            "game_slug": slug,
            "platform": platform,
            "days_observed": len(distinct_dates),
            "total_first_time_downloads": sum(dl_vals) if dl_vals else None,
            "total_organic_search_downloads": sum(org_vals) if org_vals else None,
            "total_impressions": sum(imp_vals) if imp_vals else None,
            "mean_daily_downloads": mean_dl,
            "median_daily_downloads": median_dl,
            "roadmap_band": band,
        })
    return {"total_rows": len(rows), "games": games_summary}


def browser_task_spec(target: str) -> dict:
    if target == "apple":
        return {
            "platform": "ios",
            "capture_method": "browser-use",
            "url": "https://appstoreconnect.apple.com/analytics",
            "read_only": True,
            "why": "App Store Connect API key returns HTTP 403 for Analytics endpoints; read-only browser-use capture in an owner-signed-in Chrome session fills the visibility gap safely.",
            "instructions": [
                "Verify owner is signed into App Store Connect Analytics (never enter credentials or 2FA automatically).",
                "Select Last 30 Days (or daily breakdown) across live Game Foundry apps.",
                "For each app, read: Impressions, Product Page Views, First-Time Downloads, App Store Search downloads (separate from total), Day-1/Day-7/Day-30 retention if available, and Crashes.",
                "Record unavailable or low-sample suppressed metrics strictly as 'unknown', never 0.",
                "Write JSON matching {'rows': [...]} with capture_method='browser-use' and ingest via: python3 tools/analytics/store_metrics.py --ingest <file.json>",
            ],
        }
    return {
        "platform": "android",
        "capture_method": "browser-use",
        "url": "https://play.google.com/console/",
        "read_only": True,
        "why": "Captures Google Play Store listing visitors, acquisitions, search vs browse, monthly active devices, and ANR/crash counts across all live Play apps.",
        "instructions": [
            "Verify owner is signed into Google Play Console (read-only navigation only).",
            "Open Statistics / Store analysis for each live com.streamentry.* app.",
            "Read daily or 30-day Store listing visitors, First-time installers, Google Play Search installers, Monthly active devices, and Crashes.",
            "Record unavailable fields as 'unknown', never guess or backfill.",
            "Write JSON matching {'rows': [...]} with capture_method='browser-use' and ingest via: python3 tools/analytics/store_metrics.py --ingest <file.json>",
        ],
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--validate", action="store_true", help="validate store/metrics-daily.csv")
    parser.add_argument("--ingest", metavar="JSON_PATH", help="ingest a browser-use JSON snapshot into store/metrics-daily.csv")
    parser.add_argument("--report", action="store_true", help="print portfolio scorecard from store/metrics-daily.csv")
    parser.add_argument("--browser-task", choices=["apple", "play"], help="print read-only browser-use task specification")
    args = parser.parse_args(argv)

    if args.browser_task:
        print(json.dumps(browser_task_spec(args.browser_task), indent=2))
        return 0

    if args.ingest:
        added, errs = ingest_snapshot(Path(args.ingest))
        if errs:
            for e in errs:
                print("ERROR:", e)
            return 1
        print(f"Ingested {added} validated metric rows into {METRICS_CSV}")
        return 0

    rows = load_metrics(METRICS_CSV)
    if args.validate:
        slugs = known_slugs(ROOT)
        all_errs = []
        for idx, row in enumerate(rows):
            _, errs = validate_row(row, slugs)
            all_errs.extend(f"line {idx + 2}: {e}" for e in errs)
        if all_errs:
            for e in all_errs:
                print("ERROR:", e)
            return 1
        print(f"store/metrics-daily.csv valid ({len(rows)} rows)")
        return 0

    rep = summarize(rows)
    print(f"Portfolio Store Metrics Report ({rep['total_rows']} observed rows)")
    if not rep["games"]:
        print("  No measured rows recorded yet. Run browser-use capture (see docs/analytics/browser-capture-runbook.md).")
    for g in rep["games"]:
        print(
            f"  {g['game_slug']} ({g['platform']}): days={g['days_observed']} "
            f"downloads={g['total_first_time_downloads']} organic_search={g['total_organic_search_downloads']} "
            f"mean/day={g['mean_daily_downloads']} [{g['roadmap_band']}]"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
