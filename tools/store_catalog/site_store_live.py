"""Snapshot which games are live on the US App Store and Google Play, for the web site.

The site shows a download link only for a listing this snapshot verified as public, and it
takes version, size, age rating, devices and languages from Apple's own lookup data, so the
page never claims a store listing that does not exist. Re-run before regenerating the site.

Sources (public, no credentials): the iTunes Search API lookup endpoint and the public
Google Play details page (HTTP 200 means the listing is public in the US).

Writes sites/puzzles/data/store_live.json.
Usage: python3 tools/store_catalog/site_store_live.py
"""
from __future__ import annotations

import concurrent.futures as futures
import datetime as dt
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

from site_content import DATA, ROOT, site_slugs

OUT = DATA / "store_live.json"
COUNTRY = "us"
LOOKUP = "https://itunes.apple.com/lookup?country={country}&id={ids}"
PLAY = "https://play.google.com/store/apps/details?id={package}&hl=en_US&gl=US"
USER_AGENT = "Mozilla/5.0 (compatible; streamentry-site-check/1.0)"
APPLE_DEVELOPER = "https://apps.apple.com/us/developer/id1857847432"
PLAY_DEVELOPER = "https://play.google.com/store/apps/dev?id=8959600245071053925"


def package(slug: str) -> str:
    return "com.streamentry." + slug.replace("-", "")


def apple_ids(slugs: list[str]) -> dict[str, str]:
    """Apple IDs from the store run output, the store copy, or the previous snapshot."""
    ids: dict[str, str] = {}
    if OUT.is_file():
        for slug, entry in json.loads(OUT.read_text()).get("games", {}).items():
            if entry.get("apple", {}).get("id"):
                ids[slug] = entry["apple"]["id"]
    for slug in slugs:
        store = ROOT / "games" / slug / "docs" / "store" / "en-US.json"
        if store.is_file():
            found = json.loads(store.read_text()).get("release_decisions", {}).get("apple_id")
            if found:
                ids[slug] = str(found)
    run = Path(os.environ.get("STORE_OUT", "/Volumes/SSD/game-foundry-store")) / "apple_apps.json"
    if run.is_file():
        for slug, entry in json.loads(run.read_text()).items():
            if entry.get("apple_id"):
                ids[slug] = str(entry["apple_id"])
    return {slug: ids[slug] for slug in slugs if slug in ids}


def fetch_json(url: str) -> dict:
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def apple_lookup(ids: dict[str, str]) -> dict[str, dict]:
    by_id = {v: k for k, v in ids.items()}
    found: dict[str, dict] = {}
    values = list(by_id)
    for start in range(0, len(values), 50):
        chunk = ",".join(values[start:start + 50])
        for result in fetch_json(LOOKUP.format(country=COUNTRY, ids=chunk)).get("results", []):
            slug = by_id.get(str(result.get("trackId")))
            if not slug:
                continue
            devices = result.get("supportedDevices", [])
            found[slug] = {
                "id": str(result["trackId"]),
                "live": True,
                "url": f"https://apps.apple.com/us/app/id{result['trackId']}",
                "store_name": result.get("trackName", ""),
                "version": result.get("version", ""),
                "released": (result.get("releaseDate") or "")[:10],
                "updated": (result.get("currentVersionReleaseDate") or "")[:10],
                "size_bytes": int(result.get("fileSizeBytes") or 0),
                "minimum_os": result.get("minimumOsVersion", ""),
                "content_rating": result.get("trackContentRating") or result.get("contentAdvisoryRating", ""),
                "languages": sorted(result.get("languageCodesISO2A", [])),
                "ipad": any(device.startswith("iPad") for device in devices),
                "price": float(result.get("price") or 0),
                "rating_count": int(result.get("userRatingCount") or 0),
            }
    return found


def play_live(slug: str, attempts: int = 3) -> tuple[str, bool]:
    """A 404 means not listed; any other failure is retried, then aborts the run rather than
    writing a wrong "not live" into the snapshot."""
    request = urllib.request.Request(PLAY.format(package=package(slug)), headers={"User-Agent": USER_AGENT})
    for attempt in range(1, attempts + 1):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return slug, response.status == 200
        except urllib.error.HTTPError as error:
            if error.code == 404:
                return slug, False
            if attempt == attempts:
                raise RuntimeError(f"Google Play returned {error.code} for {slug}") from error
        except urllib.error.URLError as error:
            if attempt == attempts:
                raise RuntimeError(f"Google Play unreachable for {slug}: {error.reason}") from error
        time.sleep(2 * attempt)
    raise AssertionError("unreachable")


def delisted(games: dict[str, dict]) -> list[str]:
    """Listings that the previous snapshot had live and this one does not."""
    if not OUT.is_file():
        return []
    previous = json.loads(OUT.read_text())["games"]
    return sorted(f"{slug} ({store})" for slug, entry in previous.items() for store in ("apple", "play")
                  if entry[store].get("live") and not games.get(slug, {}).get(store, {}).get("live"))


def main() -> None:
    slugs = site_slugs()
    ids = apple_ids(slugs)
    apple = apple_lookup(ids)
    with futures.ThreadPoolExecutor(8) as pool:
        play = dict(pool.map(play_live, slugs))
    previous = json.loads(OUT.read_text()).get("games", {}) if OUT.is_file() else {}
    games = {}
    for slug in slugs:
        entry = {"apple": apple.get(slug) or {"id": ids.get(slug, ""), "live": False}}
        entry["play"] = {"package": package(slug), "live": play[slug],
                         "url": f"https://play.google.com/store/apps/details?id={package(slug)}"}
        if previous.get(slug, {}).get("submitted") is False and not (entry["apple"]["live"] or play[slug]):
            entry["submitted"] = False  # set by hand; the stores cannot tell us this
        games[slug] = entry
    snapshot = {
        "checked": dt.date.today().isoformat(),
        "country": COUNTRY.upper(),
        "developer": {"apple": APPLE_DEVELOPER, "google_play": PLAY_DEVELOPER},
        "games": games,
    }
    dropped = delisted(games)
    if dropped and "--accept-drops" not in sys.argv:
        print("These listings were live in the last snapshot and are not now: " + ", ".join(dropped))
        print("A partial or rate-limited store response looks like this. Re-run later, or pass "
              "--accept-drops if the listings really were removed. Nothing written.")
        raise SystemExit(1)
    OUT.write_text(json.dumps(snapshot, indent=1, ensure_ascii=False, sort_keys=True) + "\n")
    print(f"apple live {sum(1 for g in games.values() if g['apple']['live'])}, "
          f"play live {sum(1 for g in games.values() if g['play']['live'])}, of {len(slugs)}")


if __name__ == "__main__":
    main()
