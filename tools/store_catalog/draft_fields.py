"""Give a new Godot prototype the store fields the repository checks ask of every game.

Fills only what is missing and never replaces an author's words: ids, URLs, contact, release
type and the statistics disclosure in docs/store/en-US.json, export_presets.cfg (no App Store
profile), config/icon in project.godot, and tests/test_<name>.gd entry points for CI's runner.
With --icon CAPTURE it also cuts a square draft icon.png from a capture of the real game.
Everything it writes is a draft: a store release still needs its own art, copy and answers.
Usage: python3 tools/store_catalog/draft_fields.py [--icon capture.png --box x,y,side] <slug>
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TEMPLATE = "long-acre"  # a current board game with all store parts
DISCLOSURE = ("No ads, no purchases and no account. Your progress stays on your device. "
              "Anonymous usage statistics can be switched off in the menu.")


def missing(into: dict, extra: dict) -> dict:
    """`into` with every key it lacks taken from `extra`."""
    return {**into, **{k: v for k, v in extra.items() if k not in into}}


def disclosed(text: str) -> str:
    return text if "nonymous usage statistics" in text else f"{text}\n\n{DISCLOSURE}"


def store_master(slug: str) -> None:
    path = ROOT / "games" / slug / "docs/store/en-US.json"
    old = json.loads(path.read_text(encoding="utf-8"))
    like = json.loads((ROOT / "games" / TEMPLATE / "docs/store/en-US.json").read_text(encoding="utf-8"))
    app_id = "com.streamentry." + slug.replace("-", "")
    urls = {"support_url": f"https://runlumi.app/games/{slug}/",
            "privacy_policy_url": "https://runlumi.app/games/privacy/"}
    apple = missing(old["apple"], {**urls, "release_notes": "First release."})
    play = missing(old["google_play"], {**urls, "support_email": "hi@mosselora.com"})
    release = missing(old.get("release_decisions", {}), {
        "bundle_id": app_id, "package_id": app_id, "version_name": "1.0.0", "version_code": 1, "price": "free",
        "age_rating": "undecided; answer from the store build",
        "privacy_and_data_safety": like["release_decisions"]["privacy_and_data_safety"],
        "category": "undecided", "automatic_release": "AFTER_APPROVAL", "audience_fit_40_plus": "unknown"})
    new = {"schema_version": 1, "game_slug": slug, "status": "draft — owner review pending", "source_locale": "en-US", **old,
           "apple": {**apple, "description": disclosed(apple["description"])},
           "google_play": {**play, "full_description": disclosed(play["full_description"])},
           "release_decisions": release}
    path.write_text(json.dumps(new, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def project(slug: str) -> None:
    game = ROOT / "games" / slug
    cfg = game / "project.godot"
    text = cfg.read_text(encoding="utf-8")
    if "config/icon=" not in text:
        cfg.write_text(text.replace("run/main_scene=", 'config/icon="res://icon.png"\nrun/main_scene=', 1), encoding="utf-8")
    presets = game / "export_presets.cfg"
    if presets.exists():
        return
    name = next(line.split('"')[1] for line in text.splitlines() if line.startswith("config/name="))
    out = []
    for line in (ROOT / "games" / TEMPLATE / "export_presets.cfg").read_text(encoding="utf-8").splitlines():
        key = line.split("=")[0]
        fixed = {"application/version": '"1"', "version/code": "1", "application/short_version": '"1.0.0"',
                 "version/name": '"1.0.0"', "application/provisioning_profile_uuid_release": '""',
                 "application/bundle_identifier": f'"com.streamentry.{slug.replace("-", "")}"',
                 "package/unique_name": f'"com.streamentry.{slug.replace("-", "")}"', "package/name": f'"{name}"',
                 "launcher_icons/adaptive_foreground_432x432": '""', "launcher_icons/adaptive_background_432x432": '""'}
        out.append(f"{key}={fixed[key]}" if key in fixed else line)
    presets.write_text("\n".join(out) + "\n", encoding="utf-8")


def test_entries(slug: str) -> None:
    """CI runs tests/test_*.gd. A test under another name gets a one-line entry point."""
    tests = ROOT / "games" / slug / "tests"
    if list(tests.glob("test_*.gd")):
        return
    for source in sorted(tests.glob("*.gd")):
        if "extends SceneTree" in source.read_text(encoding="utf-8") and source.stem != "pack_round":
            (tests / f"test_{source.stem}.gd").write_text(f'extends "res://tests/{source.name}"\n', encoding="utf-8")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("slug")
    ap.add_argument("--icon", type=Path)
    ap.add_argument("--box", help="x,y,side of the square to cut from the capture")
    a = ap.parse_args()
    icon = ROOT / "games" / a.slug / "icon.png"
    if a.icon and not icon.exists():
        x, y, side = (int(v) for v in a.box.split(","))
        Image.open(a.icon).convert("RGB").crop((x, y, x + side, y + side)).resize((1024, 1024), Image.LANCZOS).save(icon)
    store_master(a.slug)
    project(a.slug)
    test_entries(a.slug)
    print("draft fields:", a.slug)


if __name__ == "__main__":
    main()
