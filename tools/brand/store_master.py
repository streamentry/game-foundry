#!/usr/bin/env python3
"""Write a game's English store master (docs/store/en-US.json) + i18n/en.json source.

Copy lives in tools/brand/store_copy.json (one entry per slug) so it is reviewable in one place.
Every field is checked against store limits before anything is written.
Usage: python3 tools/brand/store_master.py [slug ...]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
COPY = json.loads((Path(__file__).parent / "store_copy.json").read_text())
SITE = "https://runlumi.app/games"
# Owner decision 2026-12-19: first-party usage telemetry, on by default, switch in Settings.
PRIVACY = ("Data Not Linked to You: Usage Data (Product Interaction), Identifiers (Device ID), Location (Coarse Location). Not used for tracking. "
           "Google Play Data safety: App activity (App interactions), Device or other IDs and Approximate location, collected, not shared, "
           "encrypted in transit; players can switch it off in Settings. No ads, no account, no third-party SDKs.")
LIMITS = {"name": 30, "subtitle": 30, "short_description": 80, "promotional_text": 170, "description": 4000}


def check(slug: str, c: dict) -> list[str]:
    bad = [f"{k} {len(c[k])}>{lim}" for k, lim in LIMITS.items() if len(c[k]) > lim]
    if len(c.get("apple_name", "")) > 30:
        bad.append("apple_name > 30")
    if len(c["keywords"].encode()) > 100:
        bad.append(f"keywords {len(c['keywords'].encode())} bytes")
    name_words = {w.lower().strip("-") for w in c["name"].replace("-", " ").split()}
    clash = [k for k in c["keywords"].split(",") if k.lower() in name_words]
    if clash:
        bad.append(f"keywords repeat the name: {clash}")
    return bad


def write(slug: str) -> None:
    c = COPY[slug]
    bad = check(slug, c)
    if bad:
        raise SystemExit(f"{slug}: {'; '.join(bad)}")
    pkg = "com.streamentry." + slug.replace("-", "")
    store = ROOT / "games" / slug / "docs" / "store"
    (store / "i18n").mkdir(parents=True, exist_ok=True)
    prev = json.loads((store / "en-US.json").read_text()) if (store / "en-US.json").exists() else {}
    prev_rel = prev.get("release_decisions", {})
    master = {
        "schema_version": 1, "game_slug": slug, "source_commit": "pending",
        "source_note": "Drafted from the current build and DESIGN.md; describes only implemented behavior.",
        "status": "draft — owner review pending", "source_locale": "en-US",
        "apple": {"name": c.get("apple_name", c["name"]), "subtitle": c["subtitle"], "promotional_text": c["promotional_text"],
                  "description": c["description"], "keywords": c["keywords"], "release_notes": c["release_notes"],
                  "support_url": f"{SITE}/{slug}/", "privacy_policy_url": f"{SITE}/privacy/"},
        "google_play": {"title": c["name"], "short_description": c["short_description"],
                        "full_description": c["description"], "support_url": f"{SITE}/{slug}/",
                        "privacy_policy_url": f"{SITE}/privacy/", "support_email": "hi@mosselora.com"},
        "release_decisions": {
            "bundle_id": prev_rel.get("bundle_id", pkg), "package_id": prev_rel.get("package_id", pkg),
            "version_name": prev_rel.get("version_name", "1.0.0"), "version_code": prev_rel.get("version_code", 1),
            "price": "free", "territories": c.get("territories", "all available"),
            "age_rating": "4+ / Everyone (no objectionable content; no simulated gambling) — owner to confirm",
            "privacy_and_data_safety": PRIVACY,
            "category": c["category"], "automatic_release": prev_rel.get("automatic_release", "AFTER_APPROVAL"),
            "audience_fit_40_plus": "unknown",
            "apple_id": prev_rel.get("apple_id", "not created"), "play_app_id": prev_rel.get("play_app_id", "not created"),
            **{k: v for k, v in prev_rel.items() if k.endswith("_note")}},
        "keyword_status": "draft terms; no keyword-demand evidence",
        "english_review": "not yet reviewed by the account owner"}
    (store / "en-US.json").write_text(json.dumps(master, ensure_ascii=False, indent=2) + "\n")
    en = {"lang": "en", "status": "source English (en-US master)", "subtitle": c["subtitle"], "keywords": c["keywords"],
          "short_description": c["short_description"], "description": c["description"],
          "promotional_text": c["promotional_text"], "release_notes": c["release_notes"]}
    (store / "i18n" / "en.json").write_text(json.dumps(en, ensure_ascii=False, indent=1) + "\n")
    print(f"master {slug}: ok (keywords {len(c['keywords'].encode())} B, short {len(c['short_description'])})")


def main(argv: list[str]) -> int:
    for slug in argv or list(COPY):
        write(slug)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
