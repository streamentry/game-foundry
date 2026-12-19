"""Push only a game's English App Store listing text through the API — no declarations.

Sets the en-US name, subtitle and privacy URL, the Games subcategories from the master's
`release_decisions.category` (left unchanged when the master has none), the editable version's string and copyright, and the
en-US description, keywords, promotional text, support and marketing URLs.
It deliberately leaves age rating, content rights, App Privacy, price, availability,
release type and review details alone: those are account-owner decisions.
Usage: python3 tools/store_catalog/asc_listing_text.py <apple_apps.json> <slug> [slug ...]
Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import asc_client as asc
from asc_listing import COPYRIGHT, SITE
from catalog import VERSION_NAME, Game, select

EDITABLE = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED")
SUBCATEGORIES = {"Word": "GAMES_WORD", "Puzzle": "GAMES_PUZZLE", "Card": "GAMES_CARD", "Board": "GAMES_BOARD",
                 "Casual": "GAMES_CASUAL", "Family": "GAMES_FAMILY", "Trivia": "GAMES_TRIVIA",
                 "Strategy": "GAMES_STRATEGY"}


def subcategories(category: str) -> list[str]:
    """'Games › Card (primary), Games › Board (secondary)' -> ['GAMES_CARD', 'GAMES_BOARD']."""
    names = re.findall(r"Games › (\w+)", category)
    unknown = [n for n in names if n not in SUBCATEGORIES]
    if unknown or not names:
        raise ValueError(f"no App Store subcategory for {unknown or category!r}")
    return [SUBCATEGORIES[n] for n in names[:2]]


def editable_version(app_id: str) -> str:
    vers = [v for v in asc.get(f"/v1/apps/{app_id}/appStoreVersions")["data"]
            if v["attributes"]["appStoreState"] in EDITABLE]
    if not vers:
        raise asc.AscError(f"app {app_id} has no editable version")
    return vers[0]["id"]


def set_info(app_id: str, meta: dict) -> None:
    info = [i for i in asc.get(f"/v1/apps/{app_id}/appInfos")["data"]
            if i["attributes"].get("state") != "READY_FOR_DISTRIBUTION"][0]["id"]
    category = meta.get("release_decisions", {}).get("category")
    if category:  # without one in the master, the live categories are left as they are
        subs = subcategories(category)
        rels = {"primaryCategory": asc.rel("appCategories", "GAMES"),
                "primarySubcategoryOne": asc.rel("appCategories", subs[0])}
        if len(subs) > 1:
            rels["primarySubcategoryTwo"] = asc.rel("appCategories", subs[1])
        asc.patch("appInfos", f"/v1/appInfos/{info}", info, relationships=rels)
    loc = [l for l in asc.get(f"/v1/appInfos/{info}/appInfoLocalizations")["data"]
           if l["attributes"]["locale"] == "en-US"][0]["id"]
    asc.patch("appInfoLocalizations", f"/v1/appInfoLocalizations/{loc}", loc,
              {"name": meta["apple"]["name"], "subtitle": meta["apple"]["subtitle"], "privacyPolicyUrl": meta["apple"]["privacy_policy_url"]})


def set_version(app_id: str, meta: dict) -> None:
    vid = editable_version(app_id)
    asc.patch("appStoreVersions", f"/v1/appStoreVersions/{vid}", vid,
              {"versionString": VERSION_NAME, "copyright": COPYRIGHT})
    loc = [l for l in asc.get(f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations")["data"]
           if l["attributes"]["locale"] == "en-US"][0]["id"]
    a = meta["apple"]
    asc.patch("appStoreVersionLocalizations", f"/v1/appStoreVersionLocalizations/{loc}", loc,
              {"description": a["description"], "keywords": a["keywords"], "promotionalText": a["promotional_text"],
               "supportUrl": a["support_url"], "marketingUrl": SITE})


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        raise SystemExit(__doc__)
    apps = json.loads(Path(argv[0]).read_text())
    failed = 0
    for game in select(argv[1:]):
        meta: dict = game.metadata()
        app_id = apps[game.slug]["apple_id"]
        result = []
        for name, fn in (("info", set_info), ("version", set_version)):
            try:
                fn(app_id, meta)
                result.append(f"{name}=ok")
            except (asc.AscError, ValueError) as err:
                failed += 1
                result.append(f"{name}=FAIL {str(err)[:300]}")
        print(game.slug, " ".join(result), flush=True)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
