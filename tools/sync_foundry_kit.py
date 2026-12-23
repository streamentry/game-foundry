#!/usr/bin/env python3
"""Generate shared/foundry-kit/catalog_siblings.gd from live store state and vendor
shared/foundry-kit/*.gd into standalone games/<slug>/scripts/foundry/.

Usage:
  python3 tools/sync_foundry_kit.py --refresh-catalog
  python3 tools/sync_foundry_kit.py [--review] <slug> [slug ...]
  python3 tools/sync_foundry_kit.py --check --all
"""
from __future__ import annotations

import argparse
import csv
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
KIT = ROOT / "shared" / "foundry-kit"
VERSION = "foundry-kit v1 (2026-12-19)"
HEADER = f"## Vendored from shared/foundry-kit — {VERSION}. Edit there, then run tools/sync_foundry_kit.py.\n"
KIT_FILES = [
    "review_gate.gd",
    "review_bridge.gd",
    "review_android.gd",
    "nudge_scheduler.gd",
    "catalog_siblings.gd",
    "cross_promo.gd",
    "daily_share.gd",
]


# The native review add-on goes only to games that opt in with --review; a game that has it is checked.
REVIEW_ADDON = "native/foundry_review"


def review_drift(slug: str, root: Path = ROOT) -> list[str]:
    """Files that differ between the shared add-on and a game's copy (Godot's own .uid files aside)."""
    src, dest = root / "shared/foundry-kit" / REVIEW_ADDON, root / "games" / slug / "addons/foundry_review"
    files = lambda d: {p.relative_to(d).as_posix(): p.read_bytes() for p in d.rglob("*") if p.is_file() and p.suffix not in (".uid", ".import")}
    want, have = files(src), files(dest)
    return sorted(k for k in want.keys() | have.keys() if want.get(k) != have.get(k))


def sync_review(slug: str, root: Path = ROOT) -> None:
    dest = root / "games" / slug / "addons/foundry_review"
    uids = {p.name: p.read_bytes() for p in dest.glob("*.uid")} if dest.exists() else {}
    shutil.rmtree(dest, ignore_errors=True)
    shutil.copytree(root / "shared/foundry-kit" / REVIEW_ADDON, dest, ignore=shutil.ignore_patterns("*.uid", "*.import"))
    for name, data in uids.items():
        (dest / name).write_bytes(data)
    project = root / "games" / slug / "project.godot"
    text = project.read_text(encoding="utf-8")
    if "foundry_review/plugin.cfg" not in text:
        if "[editor_plugins]" in text:
            raise SystemExit(f"{slug}: enable res://addons/foundry_review/plugin.cfg in project.godot by hand")
        project.write_text(text.rstrip("\n") + '\n\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/foundry_review/plugin.cfg")\n', encoding="utf-8")
    print(f"synced review add-on -> {slug}")


def gd_escape(text: str) -> str:
    return text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ")


def build_catalog_entries(root: Path = ROOT) -> list[dict]:
    live_doc = json.loads((root / "sites/puzzles/data/store_live.json").read_text(encoding="utf-8"))
    live_games = live_doc.get("games", {})
    family_by_slug: dict[str, str] = {}
    intents_csv = root / "docs/keywords/portfolio-intents.csv"
    if intents_csv.exists():
        with intents_csv.open(encoding="utf-8", newline="") as f:
            for row in csv.DictReader(f):
                family_by_slug[row["game_slug"]] = row.get("family", "")

    entries = []
    for slug, info in sorted(live_games.items()):
        apple = info.get("apple", {})
        play = info.get("play", {})
        if not (apple.get("live") or play.get("live")):
            continue
        name = apple.get("store_name") or slug.replace("-", " ").title()
        tagline = "Offline, no ads"
        store_master = root / "games" / slug / "docs" / "store" / "en-US.json"
        if store_master.exists():
            try:
                m = json.loads(store_master.read_text(encoding="utf-8"))
                name = (m.get("apple", {}).get("name") or name).strip()
                tagline = (m.get("apple", {}).get("subtitle") or tagline).strip()
            except (OSError, ValueError):
                pass
        entries.append({
            "slug": slug,
            "name": name,
            "family": family_by_slug.get(slug, "puzzle"),
            "tagline": tagline,
            "apple_url": apple.get("url", "") if apple.get("live") else "",
            "play_url": play.get("url", "") if play.get("live") else "",
            "web_url": f"https://runlumi.app/games/{slug}/",
        })
    return entries


def render_catalog_gd(entries: list[dict]) -> str:
    lines = [
        "extends RefCounted",
        "## Generated from sites/puzzles/data/store_live.json by tools/sync_foundry_kit.py --refresh-catalog.",
        "## Contains ONLY verified live store links and canonical runlumi.app/games pages.",
        "",
        "const ENTRIES: Array[Dictionary] = [",
    ]
    for e in entries:
        lines.append(
            f'\t{{"slug": "{gd_escape(e["slug"])}", "name": "{gd_escape(e["name"])}", '
            f'"family": "{gd_escape(e["family"])}", "tagline": "{gd_escape(e["tagline"])}", '
            f'"apple_url": "{gd_escape(e["apple_url"])}", "play_url": "{gd_escape(e["play_url"])}", '
            f'"web_url": "{gd_escape(e["web_url"])}"}},'
        )
    lines.append("]")
    lines.append("")
    return "\n".join(lines)


def render_vendored(src: Path) -> str:
    text = src.read_text(encoding="utf-8")
    lines = text.splitlines(keepends=True)
    if lines and lines[0].startswith("extends"):
        return lines[0] + HEADER + "".join(lines[1:])
    return HEADER + text


def vendored_slugs(root: Path = ROOT) -> list[str]:
    games_dir = root / "games"
    return sorted(
        p.name for p in games_dir.iterdir()
        if p.is_dir() and (p / "scripts" / "foundry").is_dir()
    )


def sync_slugs(slugs: list[str], check: bool = False, root: Path = ROOT) -> int:
    kit_dir = root / "shared" / "foundry-kit"
    drift = 0
    for slug in slugs:
        dest = root / "games" / slug / "scripts" / "foundry"
        if not (root / "games" / slug / "project.godot").exists():
            print(f"skip {slug}: no project.godot")
            drift += 1
            continue
        if not check:
            dest.mkdir(parents=True, exist_ok=True)
        for fname in KIT_FILES:
            src = kit_dir / fname
            want = render_vendored(src)
            out = dest / fname
            if check:
                if not out.exists() or out.read_text(encoding="utf-8") != want:
                    print(f"DRIFT {slug}/scripts/foundry/{fname}")
                    drift += 1
            else:
                out.write_text(want, encoding="utf-8")
        if (root / "games" / slug / "addons/foundry_review").exists():
            if check:
                for name in review_drift(slug, root):
                    print(f"DRIFT {slug}/addons/foundry_review/{name}")
                    drift += 1
            else:
                sync_review(slug, root)
        if not check:
            print(f"synced foundry-kit -> {slug}")
    return 1 if (check and drift) else 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--refresh-catalog", action="store_true", help="regenerate shared/foundry-kit/catalog_siblings.gd from store_live.json")
    parser.add_argument("--check", action="store_true", help="verify vendored copies match shared/foundry-kit")
    parser.add_argument("--all", action="store_true", help="operate on all games that currently vendor foundry-kit")
    parser.add_argument("slugs", nargs="*", help="target game slugs")
    parser.add_argument("--review", action="store_true", help="also add the native review add-on to the given games")
    args = parser.parse_args(argv)

    if args.refresh_catalog:
        entries = build_catalog_entries(ROOT)
        target = KIT / "catalog_siblings.gd"
        target.write_text(render_catalog_gd(entries), encoding="utf-8")
        print(f"wrote {target} ({len(entries)} live siblings)")
        if not args.slugs and not args.all:
            return 0

    targets = vendored_slugs(ROOT) if args.all else args.slugs
    if not targets:
        if args.check:
            print("foundry-kit check: 0 games vendored yet (OK)")
            return 0
        parser.print_help()
        return 2
    if args.review and not args.check:
        for slug in targets:
            sync_review(slug)
    return sync_slugs(targets, check=args.check, root=ROOT)


if __name__ == "__main__":
    raise SystemExit(main())
