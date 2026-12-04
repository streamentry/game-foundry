"""Open an update version on App Store Connect for live apps.

Creates the App Store version named by STORE_VERSION (catalog.VERSION_NAME) when the app has no
editable version yet, with release type AFTER_APPROVAL, and sets the en-US "What's New" text from
games/<slug>/docs/store/en-US.json apple.release_notes. Apple copies the previous version's
localizations and screenshots into the new version. It does not attach a build or submit;
asc_submit.py does both.

Usage: STORE_VERSION=1.0.2 python3 tools/store_catalog/asc_new_version.py <apple_apps.json> slug [slug ...]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import asc_client as asc
from asc_listing import COPYRIGHT
from asc_listing_text import EDITABLE
from catalog import VERSION_NAME, select


def open_version(app_id: str) -> tuple[str, str]:
    versions = asc.get(f"/v1/apps/{app_id}/appStoreVersions")["data"]
    open_ = [v for v in versions if v["attributes"]["appStoreState"] in EDITABLE]
    if open_:
        vid = open_[0]["id"]
        if open_[0]["attributes"]["versionString"] != VERSION_NAME:
            asc.patch("appStoreVersions", f"/v1/appStoreVersions/{vid}", vid, {"versionString": VERSION_NAME})
        return vid, "reused"
    vid = asc.post("appStoreVersions", "/v1/appStoreVersions",
                   {"platform": "IOS", "versionString": VERSION_NAME, "copyright": COPYRIGHT,
                    "releaseType": "AFTER_APPROVAL"},
                   {"app": asc.rel("apps", app_id)})["data"]["id"]
    return vid, "created"


def set_whats_new(vid: str, notes: str) -> None:
    locs = asc.get(f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations?limit=200")["data"]
    loc = next(l["id"] for l in locs if l["attributes"]["locale"] == "en-US")
    asc.patch("appStoreVersionLocalizations", f"/v1/appStoreVersionLocalizations/{loc}", loc, {"whatsNew": notes})


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        raise SystemExit(__doc__)
    apps = json.loads(Path(argv[0]).read_text())
    failed = 0
    for game in select(argv[1:]):
        try:
            vid, how = open_version(apps[game.slug]["apple_id"])
            set_whats_new(vid, game.metadata()["apple"]["release_notes"])
            print(game.slug, VERSION_NAME, how, vid, flush=True)
        except (asc.AscError, StopIteration) as err:
            failed += 1
            print(game.slug, "FAIL", str(err)[:400], flush=True)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
