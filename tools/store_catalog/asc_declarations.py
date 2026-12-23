"""Set an app's owner-confirmed App Store declarations through the API — no listing text.

Founder-confirmed answers for the evergreen eight (2026-12-02): content rights = no third-party
content, age rating = every item none (4+), review contact reused from an existing
app, free price where none is set, availability in all territories except those in
asc_listing.EXCLUDED_TERRITORIES. The release type is always automatic after approval (owner,
2026-12-23). App Privacy has no public API and is set in App Store Connect.
Usage: python3 tools/store_catalog/asc_declarations.py <apple_apps.json> <slug> [slug ...]
Env: ASC_* plus REVIEW_SOURCE_APP (an app whose review contact is reused).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import asc_client as asc
from asc_listing import AGE_BOOLS, AGE_ENUMS, review_contact, set_availability, set_free_price
from catalog import Game, select

EDITABLE = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED")
NOTES = ("Offline single-player game. No sign-in, network access, ads, purchases, analytics or data "
         "collection. It opens straight into play with a short guide that teaches the controls; "
         "rules are always available in the game.")


def set_rights_and_age(app_id: str) -> None:
    asc.patch("apps", f"/v1/apps/{app_id}", app_id, {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"})
    info = [i for i in asc.get(f"/v1/apps/{app_id}/appInfos")["data"]
            if i["attributes"].get("state") != "READY_FOR_DISTRIBUTION"][0]["id"]
    age = asc.get(f"/v1/appInfos/{info}/ageRatingDeclaration")["data"]
    attrs = {k: "NONE" for k in AGE_ENUMS if k in age["attributes"]}
    attrs.update({k: False for k in AGE_BOOLS if k in age["attributes"]})
    asc.patch("ageRatingDeclarations", f"/v1/ageRatingDeclarations/{age['id']}", age["id"], attrs)


def set_release_and_review(app_id: str, contact: dict) -> None:
    vid = [v for v in asc.get(f"/v1/apps/{app_id}/appStoreVersions")["data"]
           if v["attributes"]["appStoreState"] in EDITABLE][0]["id"]
    asc.patch("appStoreVersions", f"/v1/appStoreVersions/{vid}", vid, {"releaseType": "AFTER_APPROVAL"})
    detail = asc.request("GET", f"/v1/appStoreVersions/{vid}/appStoreReviewDetail", ok=(200, 404)).get("data")
    attrs = {**contact, "demoAccountRequired": False, "notes": NOTES}
    if detail:
        asc.patch("appStoreReviewDetails", f"/v1/appStoreReviewDetails/{detail['id']}", detail["id"], attrs)
    else:
        asc.post("appStoreReviewDetails", "/v1/appStoreReviewDetails", attrs,
                 {"appStoreVersion": asc.rel("appStoreVersions", vid)})


def ensure_price(app_id: str) -> None:
    """A new app reports an empty price schedule, so check for actual manual prices."""
    schedule = asc.request("GET", f"/v1/apps/{app_id}/appPriceSchedule", ok=(200, 404)).get("data")
    prices = asc.request("GET", f"/v1/appPriceSchedules/{schedule['id']}/manualPrices?limit=1",
                         ok=(200, 404)).get("data") if schedule else None
    if not prices:
        set_free_price(app_id)


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        raise SystemExit(__doc__)
    apps = json.loads(Path(argv[0]).read_text())
    contact = review_contact()
    territories = [t["id"] for t in asc.get("/v1/territories?limit=200")["data"]]
    failed = 0
    for game in select(argv[1:]):
        app_id = apps[game.slug]["apple_id"]
        steps = [("rights+age", lambda: set_rights_and_age(app_id)),
                 ("release+review", lambda: set_release_and_review(app_id, contact)),
                 ("price", lambda: ensure_price(app_id)),
                 ("availability", lambda: set_availability(app_id, territories))]
        result = []
        for name, fn in steps:
            try:
                fn()
                result.append(f"{name}=ok")
            except (asc.AscError, IndexError) as err:
                failed += 1
                result.append(f"{name}=FAIL {str(err)[:300]}")
        print(game.slug, " ".join(result), flush=True)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
