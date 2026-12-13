#!/usr/bin/env python3
"""Read-only App Store keyword scan: top 10 per term, autocomplete hints, derived openness.

Method: docs/research/aso-idea-research-playbook.md (first used 2026-12-13 for the
top-20 offline games screen). Output is a CSV in the same shape as
docs/research/offline-aso-keyword-scan-2026-12-13.csv.

What it measures: public catalog metadata (iTunes Search API) and Apple's search
autocomplete hints. It does NOT measure search volume, organic rank, installs or MAU.
The iTunes Search API order only approximates App Store search order.

Defaults to --dry-run (prints the requests). --live makes slow, rate-limited GETs.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import json
import re
import sys
import time
import urllib.parse
import urllib.request
from dataclasses import dataclass
from pathlib import Path

SEARCH_URL = "https://itunes.apple.com/search"
HINTS_URL = "https://search.itunes.apple.com/WebObjects/MZSearchHints.woa/wa/hints"
# Storefront header per country for the hints endpoint (id-language,platform).
STOREFRONTS = {"US": "143441-1,29", "GB": "143444-2,29", "CA": "143455-6,29", "AU": "143460-27,29"}
STALE_DAYS = 540  # 18 months
WEAK_RATINGS = 1000
# Words ignored when deciding whether an app title "matches" a term.
STOPWORDS = frozenset({"game", "games", "puzzle", "puzzles", "offline", "large", "print",
                       "card", "free", "for", "easy", "solitaire", "no", "ads"})
CSV_HEADER = ["term", "read_on", "store", "title_matched_in_top10",
              "title_matched_ratings_per_year", "top10_under_1000_ratings",
              "top5_under_1000_ratings", "top10_not_updated_18mo", "autocomplete_hints",
              "top10 (name|ratings|days since update)"]


@dataclass(frozen=True)
class App:
    name: str
    ratings: int
    days_since_update: int
    age_years: float


def term_tokens(term: str) -> list[str]:
    words = re.findall(r"[a-z0-9]+", term.lower())
    kept = [w for w in words if w not in STOPWORDS]
    return kept or words


def title_matches(term: str, title: str) -> bool:
    """True when every meaningful word of the term (or its singular) is in the title."""
    t = title.lower().replace("'", "")
    return all(tok in t or tok[:-1] in t for tok in term_tokens(term))


def demand_proxy(term: str, apps: list[App]) -> int:
    """Summed ratings per year of top-10 apps whose title matches the term.

    An order-of-magnitude demand signal: a rating is roughly 1 in 50-100 installs.
    """
    return int(sum(a.ratings / max(a.age_years, 0.5) for a in apps[:10] if title_matches(term, a.name)))


def openness(apps: list[App]) -> dict[str, int]:
    top = apps[:10]
    return {
        "top10_under_1000_ratings": sum(a.ratings < WEAK_RATINGS for a in top),
        "top5_under_1000_ratings": sum(a.ratings < WEAK_RATINGS for a in top[:5]),
        "top10_not_updated_18mo": sum(a.days_since_update > STALE_DAYS for a in top),
    }


def parse_apps(payload: dict, today: dt.datetime) -> list[App]:
    apps = []
    for r in payload.get("results", [])[:10]:
        upd = _date(r.get("currentVersionReleaseDate"))
        rel = _date(r.get("releaseDate"))
        apps.append(App(name=str(r.get("trackName", ""))[:45],
                        ratings=int(r.get("userRatingCount", 0) or 0),
                        days_since_update=(today - upd).days,
                        age_years=round((today - rel).days / 365, 1)))
    return apps


def parse_hints(plist_text: str) -> list[str]:
    return re.findall(r"<key>term</key>\s*<string>(.*?)</string>", plist_text)


def csv_row(term: str, read_on: str, country: str, apps: list[App], hints: list[str]) -> list:
    store = f"apple {country.lower()}"
    if not apps:
        return [term, read_on, store, "", "", "", "", "", len(hints), "no results returned (API throttled?)"]
    o = openness(apps)
    matched = sum(title_matches(term, a.name) for a in apps)
    listing = " / ".join(f"{a.name}|{a.ratings}|{a.days_since_update}" for a in apps)
    return [term, read_on, store, matched, demand_proxy(term, apps), o["top10_under_1000_ratings"],
            o["top5_under_1000_ratings"], o["top10_not_updated_18mo"], len(hints), listing]


def _date(value: str | None) -> dt.datetime:
    return dt.datetime.fromisoformat((value or "2000-01-01T00:00:00Z").replace("Z", "+00:00"))


def _get(url: str, headers: dict[str, str]) -> str:
    last: Exception | None = None
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0", **headers})
            with urllib.request.urlopen(req, timeout=20) as resp:
                return resp.read().decode()
        except Exception as exc:  # network errors and throttling: back off, then report
            last = exc
            time.sleep(5 * (attempt + 1))
    print(f"warning: giving up on {url}: {last}", file=sys.stderr)
    return ""


def requests_for(term: str, country: str) -> tuple[str, str]:
    search = SEARCH_URL + "?" + urllib.parse.urlencode(
        {"term": term, "entity": "software", "country": country.lower(), "limit": 10})
    hints = HINTS_URL + "?" + urllib.parse.urlencode({"clientApplication": "Software", "term": term})
    return search, hints


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("terms", type=Path, help="Text file, one search term per line")
    p.add_argument("--country", default="US", choices=sorted(STOREFRONTS))
    p.add_argument("--output", type=Path, help="CSV to write (live mode)")
    p.add_argument("--delay", type=float, default=3.0, help="Seconds between terms (min 2.5)")
    p.add_argument("--live", action="store_true", help="Make the read-only requests")
    args = p.parse_args()

    terms = list(dict.fromkeys(t.strip() for t in args.terms.read_text().splitlines() if t.strip()))
    if not args.live:
        for t in terms:
            print("\n".join(requests_for(t, args.country)))
        print(f"dry run: {len(terms)} terms; add --live --output FILE.csv to fetch", file=sys.stderr)
        return 0
    if not args.output:
        p.error("--live needs --output")

    today = dt.datetime.now(dt.timezone.utc)
    read_on = today.date().isoformat()
    header = {"X-Apple-Store-Front": STOREFRONTS[args.country]}
    rows = []
    for t in terms:
        search, hints = requests_for(t, args.country)
        try:
            apps = parse_apps(json.loads(_get(search, {}) or "{}"), today)
        except json.JSONDecodeError:
            apps = []
        row = csv_row(t, read_on, args.country, apps, parse_hints(_get(hints, header)))
        rows.append(row)
        print(f"{t:30s} matched={row[3]} proxy={row[4]} weak={row[5]} stale={row[7]} hints={row[8]}",
              file=sys.stderr, flush=True)
        time.sleep(max(args.delay, 2.5))
    with args.output.open("w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh)
        w.writerow(CSV_HEADER)
        w.writerows(sorted(rows, key=lambda r: r[0]))
    print(f"wrote {len(rows)} terms to {args.output}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
