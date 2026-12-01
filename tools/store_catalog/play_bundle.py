"""Upload a game's signed AAB to Google Play and stage it as a draft production release.

Bundle only: the listing, graphics and owner declarations are not touched (see play_listing.py).
The release stays a draft, so nothing goes to review; sending it is a separate, owner-approved step.
The version code comes from the master's `release_decisions.version_code` and must match the AAB.
Usage: python3 tools/store_catalog/play_bundle.py <slug> [slug ...]
Env: GOOGLE_PLAY_SA, STORE_OUT (holds <slug>/<slug>.aab from build_all.sh).
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

import play_client as play
from catalog import VERSION_NAME, Game, select

LANG = "en-US"
NOTES = "First release."


def stage(game: Game, out: Path) -> str:
    aab = out / game.slug / f"{game.slug}.aab"
    if not aab.exists():
        raise FileNotFoundError(f"missing {aab}")
    code = int(game.metadata()["release_decisions"]["version_code"])
    pkg = game.app_id
    base = f"{pkg}/edits/{play.call('POST', f'{play.BASE}/{pkg}/edits', {})['id']}"
    existing = [b["versionCode"] for b in play.call("GET", f"{play.BASE}/{base}/bundles").get("bundles", [])]
    if code not in existing:
        bundle = play.call("POST", f"{play.UPLOAD}/{base}/bundles?uploadType=media", raw=aab.read_bytes(),
                           content_type="application/octet-stream")
        if bundle["versionCode"] != code:
            raise play.PlayError(f"uploaded versionCode {bundle['versionCode']} != expected {code}")
    release = {"name": VERSION_NAME, "versionCodes": [str(code)], "status": "draft",
               "releaseNotes": [{"language": LANG, "text": NOTES}]}
    play.call("PUT", f"{play.BASE}/{base}/tracks/production", {"track": "production", "releases": [release]})
    play.call("POST", f"{play.BASE}/{base}:commit")
    return f"draft production release {VERSION_NAME} ({code}) committed"


def main(argv: list[str]) -> int:
    if not argv:
        raise SystemExit(__doc__)
    out = Path(os.environ["STORE_OUT"])
    bad = 0
    for game in select(argv):
        try:
            print(game.slug, stage(game, out), flush=True)
        except (play.PlayError, FileNotFoundError) as err:
            bad += 1
            print(game.slug, "FAIL", str(err)[:500], flush=True)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
