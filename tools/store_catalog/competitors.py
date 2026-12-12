"""Competitor table for QA check C4 (clear difference from the top 5 competitors).

For each catalog game: the top five U.S. App Store results for its genre search term (Apple's
public iTunes Search API, which approximates App Store search order), with rating, rating count
and price, one dated quote from a recent critical review (Apple's public customer-review feed,
<= 15 words), how many of the 50 most recent reviews complain about ads, timers, small text or
paywalls, and the difference our game shows on its first screen.

Writes docs/research/competitors-2026-12-01.csv and .md. Sends only the search terms and app ids.
Run: python3 tools/store_catalog/competitors.py
"""
from __future__ import annotations

import csv
import json
import re
import sys
import time
import urllib.parse
import urllib.request
from datetime import date
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from catalog import select  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "docs" / "research"
TODAY = date.today().isoformat()

# The genre term a player would type for each game (U.S. English).
TERMS = {
    "akari-evening": "akari light up puzzle", "battleship-harbor": "battleships puzzle",
    "bridge-isles": "hashi bridges puzzle", "cage-hearth": "calcudoku",
    "futoshiki-terrace": "futoshiki", "good-eye": "cut in half",
    "hidato-walk": "hidato", "hitori-grove": "hitori", "kakuro-compass": "kakuro",
    "kropki-pairs": "kropki", "kuromasu-windows": "kurodoko", "loop-lantern": "slitherlink",
    "nonogram-canvas": "nonogram", "number-pyramid": "number pyramid",
    "numberlink-paths": "numberlink", "nurikabe-bay": "nurikabe",
    "odd-bloom": "spot the odd one out", "one-path": "one line drawing puzzle",
    "pipe-garden": "pipe puzzle", "quiet-camp": "tents and trees puzzle",
    "quiet-shot": "laser mirror puzzle", "renzoku-meadow": "renzoku puzzle",
    "ripple-rooms": "ripple effect puzzle", "shikaku-garden": "shikaku",
    "skyline-steps": "skyscrapers puzzle", "sliding-tiles": "sliding puzzle",
    "star-atlas": "star battle puzzle", "takuzu-lab": "takuzu",
    "thermometer-studio": "thermometers puzzle", "vowel-garden": "missing vowels game",
    "word-ladder-lane": "word ladder", "word-search-shores": "word search",
    "word-square-studio": "word square",
}

# What every catalog game shows on its first screen (checked in docs/qa/screens/x_launch.jpg).
OURS = ("No ads, no timer, no account and fully offline; the whole board and its input sit on the "
        "first screen with 16 px+ text and plain-language rules, and hints are free and two-step "
        "(the first press points, the second fills one move).")

COMPLAINTS = {
    "ads": re.compile(r"\bads?\b|advert|commercial", re.I),
    "timer": re.compile(r"\btimer|timed|clock|countdown", re.I),
    "small text": re.compile(r"too small|tiny|small (font|text|print|numbers)|hard to read|can'?t read", re.I),
    "paywall": re.compile(r"subscri|paywall|pay to|in-app purchase|too expensive|\bprice\b", re.I),
}


def fetch(url: str) -> dict:
    req = urllib.request.Request(url, headers={"User-Agent": "catalog-research/1.0"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode("utf-8"))


def search(term: str, own_names: set[str]) -> list[dict]:
    q = urllib.parse.urlencode({"term": term, "entity": "software", "country": "us", "limit": 12})
    results = fetch("https://itunes.apple.com/search?" + q).get("results", [])
    picked = [r for r in results if r.get("trackName", "").strip() not in own_names]
    return picked[:5]


def reviews(track_id: int, attempts: int = 4) -> list[dict] | None:
    """The app's most recent U.S. reviews, or None when the feed could not be read.

    The feed fails intermittently under bursts of requests (on 2026-12-01 it returned nothing for
    20 of 33 terms, including apps with thousands of ratings). A failure is retried with backoff
    and, if it persists, reported as None so callers write "unknown" instead of "0 reviews".
    """
    url = f"https://itunes.apple.com/us/rss/customerreviews/page=1/id={track_id}/sortby=mostrecent/json"
    feed = None
    for attempt in range(attempts):
        try:
            feed = fetch(url)
            break
        except Exception as exc:  # noqa: BLE001 - network/HTTP/JSON errors are all retried
            print(f"review feed {track_id} attempt {attempt + 1}: {exc}", file=sys.stderr)
            time.sleep(2 ** attempt)
    if feed is None:
        return None
    entries = feed.get("feed", {}).get("entry", [])
    if isinstance(entries, dict):
        entries = [entries]
    out = []
    for e in entries:
        if "im:rating" not in e:
            continue
        out.append({"date": e.get("updated", {}).get("label", "")[:10],
                    "rating": int(e["im:rating"]["label"]),
                    "title": e.get("title", {}).get("label", ""),
                    "text": e.get("content", {}).get("label", "")})
    return out


def short(text: str, words: int = 15) -> str:
    parts = re.sub(r"\s+", " ", text).strip().split(" ")
    return " ".join(parts[:words]) + (" …" if len(parts) > words else "")


def main() -> int:
    # Only games with a researched genre term; add a TERMS entry to include another game.
    games = [g for g in select([]) if g.slug in TERMS]
    # Our own listings, by their exact App Store names (none were live on 2026-12-01).
    own = {json.loads((ROOT / "games" / g.slug / "docs/store/en-US.json").read_text())["apple"]["name"]
           for g in games}
    rows = []
    for g in games:
        term = TERMS[g.slug]
        for rank, app in enumerate(search(term, own), 1):
            fetched = reviews(int(app["trackId"]))
            revs = fetched or []
            counts = {k: sum(1 for r in revs if rx.search(r["title"] + " " + r["text"])) for k, rx in COMPLAINTS.items()}
            critical = [r for r in revs if r["rating"] <= 3 and len(r["text"]) > 20]
            quote = critical[0] if critical else None
            rows.append({
                "game": g.slug, "term": term, "rank": rank,
                "competitor": app.get("trackName", ""), "developer": app.get("artistName", ""),
                "rating": round(float(app.get("averageUserRating", 0) or 0), 2),
                "ratings": int(app.get("userRatingCount", 0) or 0),
                "price": app.get("formattedPrice", ""),
                "store_url": app.get("trackViewUrl", "").split("?")[0],
                "screenshot": (app.get("screenshotUrls") or [""])[0],
                "reviews_read": len(revs) if fetched is not None else "unknown",
                **{f"mentions_{k.replace(' ', '_')}": v for k, v in counts.items()},
                "critical_quote": short(quote["text"]) if quote else "",
                "quote_rating": quote["rating"] if quote else "",
                "quote_date": quote["date"] if quote else "",
            })
            time.sleep(0.4)
        print(g.slug, "done", file=sys.stderr)
    OUT.mkdir(parents=True, exist_ok=True)
    csv_path = OUT / "competitors-2026-12-01.csv"
    with csv_path.open("w", newline="") as fh:
        writer = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
        writer.writeheader()
        writer.writerows(rows)
    write_md(rows, games)
    print(f"{len(rows)} competitor rows for {len(games)} games -> {csv_path}")
    return 0


def write_md(rows: list[dict], games) -> None:
    lines = [
        "# Competitors per game (QA C4) · " + TODAY,
        "",
        "Top five U.S. App Store results for each game's genre term, from Apple's public iTunes Search "
        "API (it approximates App Store search order; ranks move daily), read " + TODAY + ". Review "
        "counts are over each app's 50 most recent U.S. reviews from Apple's public review feed; a quote "
        "is the most recent review rated 3 stars or lower, cut to 15 words. Screenshots are linked from "
        "Apple's CDN (not copied). Full data: `competitors-2026-12-01.csv`.",
        "",
        "**Our difference, on every game's first screen:** " + OURS,
        "",
        "This is a desk comparison of listings and reviews, not player evidence. Whether players notice "
        "or value the difference is for the playtests (C5, Q2).",
        "",
    ]
    for g in games:
        sub = [r for r in rows if r["game"] == g.slug]
        if not sub:
            continue
        ads = sum(r["mentions_ads"] for r in sub)
        timer = sum(r["mentions_timer"] for r in sub)
        small = sum(r["mentions_small_text"] for r in sub)
        pay = sum(r["mentions_paywall"] for r in sub)
        read = sum(r["reviews_read"] for r in sub if r["reviews_read"] != "unknown")
        failed = sum(1 for r in sub if r["reviews_read"] == "unknown")
        lines += [f"## {g.slug} · “{sub[0]['term']}”", "",
                  "| # | Competitor | Developer | Rating | Ratings | Price | Critical review (date, stars) |",
                  "|---|---|---|---|---|---|---|"]
        for r in sub:
            q = f"“{r['critical_quote']}” ({r['quote_date']}, {r['quote_rating']}★)" if r["critical_quote"] else "none in recent reviews"
            lines.append(f"| {r['rank']} | [{r['competitor']}]({r['store_url']}) · [shot]({r['screenshot']}) | "
                         f"{r['developer']} | {r['rating']} | {r['ratings']} | {r['price']} | {q} |")
        note = f" Review feed unreadable for {failed} of {len(sub)} apps (unknown, not zero)." if failed else ""
        lines += ["", f"Across {read} recent reviews of these five:{note} ads mentioned {ads}×, timers {timer}×, "
                  f"small or hard-to-read text {small}×, paywalls or subscriptions {pay}×. "
                  f"Ours: no ads, no timer, no paywall, 16 px+ text with Larger text and High contrast switches.", ""]
    (OUT / "competitors-2026-12-01.md").write_text("\n".join(lines) + "\n")


if __name__ == "__main__":
    sys.exit(main())
