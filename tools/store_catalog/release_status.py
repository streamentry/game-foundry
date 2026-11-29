"""Rebuild store/release-status.csv from live App Store Connect and Google Play state.

Read-only: Play edits are opened only to read tracks and are deleted afterwards.
Usage: python3 tools/store_catalog/release_status.py <apple_apps.json> [slug ...]
"""
from __future__ import annotations

import csv
import json
import sys
from datetime import date
from pathlib import Path

from catalog import ROOT, Game, select

FIELDS = ["game", "platform", "store_id", "version", "build", "state", "release_setting", "next_step", "checked"]


def apple_row(game: Game, app_id: str) -> dict:
    import asc_client as asc
    vers = asc.get(f"/v1/apps/{app_id}/appStoreVersions?include=build&limit=5")
    builds = {b["id"]: b["attributes"]["version"] for b in vers.get("included", []) if b["type"] == "builds"}
    v = vers["data"][0]
    a = v["attributes"]
    bid = (v["relationships"].get("build", {}).get("data") or {}).get("id")
    state = a["appStoreState"]
    nxt = {"WAITING_FOR_REVIEW": "Wait for Apple review", "IN_REVIEW": "Wait for Apple review",
           "READY_FOR_SALE": "Live", "PENDING_DEVELOPER_RELEASE": "Release manually",
           "REJECTED": "Read rejection in Resolution Center"}.get(state, "Resubmit")
    return {"platform": "iOS", "store_id": f"Apple ID {app_id}", "version": a["versionString"],
            "build": builds.get(bid, "none"), "state": state,
            "release_setting": a.get("releaseType", "unknown"), "next_step": nxt}


def play_row(game: Game) -> dict:
    import play_client as pc
    pkg = game.app_id
    base = {"platform": "Android", "store_id": f"package {pkg}", "version": "1.0.0", "release_setting": "n/a"}
    try:
        edit = pc.call("POST", f"{pc.BASE}/{pkg}/edits", {})["id"]
    except pc.PlayError as err:
        missing = "404" in str(err) or "not found" in str(err).lower()
        return {**base, "build": "none", "state": "APP_NOT_CREATED" if missing else f"ERROR {str(err)[:80]}",
                "next_step": "Create app in Play Console (weekly new-app limit)" if missing else "Investigate"}
    try:
        track = pc.call("GET", f"{pc.BASE}/{pkg}/edits/{edit}/tracks/production")
    finally:
        try:
            pc.call("DELETE", f"{pc.BASE}/{pkg}/edits/{edit}")
        except pc.PlayError:
            pass
    rel = (track.get("releases") or [{}])[0]
    status = rel.get("status", "none")
    nxt = {"draft": "Owner: declare trader status, then Send for review in Play Console",
           "completed": "Wait for Google review (check Publishing overview)",
           "none": "Upload AAB"}.get(status, "Check Play Console")
    return {**base, "build": ",".join(rel.get("versionCodes", [])) or "none",
            "state": f"production:{status}", "next_step": nxt}


def main(argv: list[str]) -> int:
    apps = json.loads(Path(argv[0]).read_text())
    today = date.today().isoformat()
    rows = []
    for g in select(argv[1:]):
        name = g.metadata()["apple"]["name"]
        for fn in (lambda: apple_row(g, apps[g.slug]["apple_id"]), lambda: play_row(g)):
            row = {"game": name, "checked": today, **fn()}
            rows.append(row)
            print(row["game"], row["platform"], row["build"], row["state"], flush=True)
    out = ROOT / "store" / "release-status.csv"
    with out.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=FIELDS)
        w.writeheader()
        w.writerows(rows)
    print(f"wrote {out} ({len(rows)} rows)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
