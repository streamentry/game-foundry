"""Push a game's Google Play store listing through the API — listing only, no build or release.

One edit per app: contact details, the en-US listing from docs/store/en-US.json, every
translated listing from docs/store/i18n/<lang>.json (store/metadata/store-locales.json maps
languages to Play locales), and en-US graphics from store/assets/<slug>/v1:
play-icon-512.png, play-feature-1024x500.png and screenshots/framed-play/*.png (1080x1920).
Tracks, bundles, content rating, Data safety and target audience are not touched.
Usage: python3 tools/store_catalog/play_listing.py <slug> [slug ...]
Env: GOOGLE_PLAY_SA (service-account JSON with access to the apps).
"""
from __future__ import annotations

import sys
from pathlib import Path

import play_client as play
from catalog import ROOT, Game, select
from i18n_store import LOCALES, translations

LANG = "en-US"


def graphics(slug: str) -> dict[str, list[Path]]:
    base = ROOT / "store" / "assets" / slug / "v1"
    out = {"icon": [base / "play-icon-512.png"], "featureGraphic": [base / "play-feature-1024x500.png"],
           "phoneScreenshots": sorted((base / "screenshots" / "framed-play").glob("*.png"))}
    missing = [str(p) for paths in out.values() for p in paths if not p.exists()]
    if missing or not out["phoneScreenshots"]:
        raise FileNotFoundError(f"missing Play graphics: {missing or 'framed-play screenshots'}")
    return out


def push(game: Game) -> str:
    meta = game.metadata()["google_play"]
    gfx = graphics(game.slug)
    pkg = game.app_id
    edit = play.call("POST", f"{play.BASE}/{pkg}/edits", {})["id"]
    base = f"{pkg}/edits/{edit}"
    play.call("PUT", f"{play.BASE}/{base}/details",
              {"defaultLanguage": LANG, "contactEmail": meta["support_email"], "contactWebsite": meta["support_url"]})
    play.call("PUT", f"{play.BASE}/{base}/listings/{LANG}",
              {"language": LANG, "title": meta["title"], "shortDescription": meta["short_description"],
               "fullDescription": meta["full_description"]})
    done, failed = 1, []
    for lang, t in translations(game).items():
        for loc in LOCALES[lang]["play"]:
            try:
                play.call("PUT", f"{play.BASE}/{base}/listings/{loc}",
                          {"language": loc, "title": meta["title"], "shortDescription": t["short_description"],
                           "fullDescription": t["description"]})
                done += 1
            except play.PlayError as err:
                failed.append(f"{loc}: {str(err)[:160]}")
    upload = f"{play.UPLOAD}/{base}/listings/{LANG}"
    for image_type, paths in gfx.items():
        play.call("DELETE", f"{play.BASE}/{base}/listings/{LANG}/{image_type}")
        for png in paths:
            play.call("POST", f"{upload}/{image_type}?uploadType=media", raw=png.read_bytes(),
                      content_type="image/png")
    play.call("POST", f"{play.BASE}/{base}:commit")
    shots = len(gfx["phoneScreenshots"])
    return f"committed listings={done} failed={len(failed)} {failed[:3]} screenshots={shots}"


def main(argv: list[str]) -> int:
    if not argv:
        raise SystemExit(__doc__)
    bad = 0
    for game in select(argv):
        try:
            print(game.slug, push(game), flush=True)
        except (play.PlayError, FileNotFoundError) as err:
            bad += 1
            print(game.slug, "FAIL", str(err)[:500], flush=True)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
