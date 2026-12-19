#!/usr/bin/env python3
"""Audit Top-10 standalone classics readiness and export native-reviewer packs
for the Top 8 high-value markets (en-US, ja, de-DE, fr-FR, es-ES, pt-BR, ko, zh-Hant).

Preserves standalone listings for organic ASO keyword testing (never consolidates into suites).

Usage:
  python3 tools/store_catalog/top_markets_review_pack.py --top10-matrix
  python3 tools/store_catalog/top_markets_review_pack.py --audit spades-table
  python3 tools/store_catalog/top_markets_review_pack.py --export spades-table --out-dir /tmp/review-pack
"""
from __future__ import annotations

import argparse
import csv
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

TOP_10_CLASSICS = [
    "freecell-table",
    "spades-table",
    "hearts-table",
    "gin-rummy-table",
    "dominoes-table",
    "backgammon-table",
    "cribbage-table",
    "killer-sudoku-table",
    "mine-sweep-table",
    "word-search-shores",
]

# Top 8 revenue/organic-ASO target markets: (store_locale, in_game_ui_stem, label)
TOP_8_MARKETS = [
    ("en-US", "en", "English (US)"),
    ("ja", "ja", "Japanese"),
    ("de-DE", "de", "German"),
    ("fr-FR", "fr", "French"),
    ("es-ES", "es", "Spanish"),
    ("pt-BR", "pt_BR", "Portuguese (Brazil)"),
    ("ko", "ko", "Korean"),
    ("zh-Hant", "zh_Hant", "Chinese (Traditional)"),
]


def _find_store_locale_file(i18n_dir: Path, locale: str) -> Path | None:
    if not i18n_dir.exists():
        return None
    candidates = [
        i18n_dir / f"{locale}.json",
        i18n_dir / f"{locale.split('-')[0]}.json",
        i18n_dir / f"{locale.replace('-', '_')}.json",
    ]
    for c in candidates:
        if c.exists():
            return c
    return None


def _find_ui_locale_file(ui_dir: Path, stem: str) -> Path | None:
    if not ui_dir.exists():
        return None
    for candidate in (stem, stem.split("_")[0], stem.replace("_", "-")):
        p = ui_dir / f"{candidate}.json"
        if p.exists():
            return p
    return None


def audit_game_markets(slug: str, root: Path = ROOT) -> dict:
    game_dir = root / "games" / slug
    master_path = game_dir / "docs" / "store" / "en-US.json"
    store_i18n = game_dir / "docs" / "store" / "i18n"
    ui_dir = game_dir / "i18n" / "ui"

    master = json.loads(master_path.read_text(encoding="utf-8")) if master_path.exists() else {}
    en_title = master.get("apple", {}).get("name", "")
    en_subtitle = master.get("apple", {}).get("subtitle", "")

    markets = []
    for store_loc, ui_stem, label in TOP_8_MARKETS:
        if store_loc == "en-US":
            store_file = master_path if master_path.exists() else None
            store_status = "master" if store_file else "missing"
        else:
            store_file = _find_store_locale_file(store_i18n, store_loc)
            store_status = "machine_draft_pending_review" if store_file else "missing"

        ui_file = _find_ui_locale_file(ui_dir, ui_stem)
        ui_status = ("master" if ui_stem == "en" else "machine_draft_pending_review") if ui_file else "missing"
        markets.append({
            "store_locale": store_loc,
            "label": label,
            "store_file": str(store_file.relative_to(root)).replace("\\", "/") if store_file else None,
            "store_status": store_status,
            "ui_file": str(ui_file.relative_to(root)).replace("\\", "/") if ui_file else None,
            "ui_status": ui_status,
        })

    return {
        "slug": slug,
        "en_apple_name": en_title,
        "en_apple_subtitle": en_subtitle,
        "top8_store_present": sum(1 for m in markets if m["store_file"] is not None),
        "top8_ui_present": sum(1 for m in markets if m["ui_file"] is not None),
        "markets": markets,
    }


def export_review_pack(slug: str, out_dir: Path, root: Path = ROOT) -> list[Path]:
    game_dir = root / "games" / slug
    master_path = game_dir / "docs" / "store" / "en-US.json"
    master = json.loads(master_path.read_text(encoding="utf-8")) if master_path.exists() else {}
    audit = audit_game_markets(slug, root)
    out_dir.mkdir(parents=True, exist_ok=True)
    written: list[Path] = []

    for m in audit["markets"]:
        if m["store_locale"] == "en-US":
            continue
        loc = m["store_locale"]
        store_data = json.loads((root / m["store_file"]).read_text(encoding="utf-8")) if m["store_file"] else {}
        csv_path = out_dir / f"{slug}-{loc}-native-review.csv"
        with csv_path.open("w", encoding="utf-8", newline="") as fh:
            w = csv.writer(fh, lineterminator="\n")
            w.writerow(["section", "key", "english_master", "current_draft", "native_reviewed_text", "review_status", "reviewer_notes"])
            apple_en = master.get("apple", {})
            apple_loc = store_data.get("apple", store_data)
            for field in ("name", "subtitle", "keywords", "promotional_text", "description"):
                if field in apple_en:
                    w.writerow(["store_apple", field, apple_en.get(field, ""), apple_loc.get(field, ""), "", "native_review_pending", ""])
            play_en = master.get("google_play", {})
            play_loc = store_data.get("google_play", store_data)
            for field in ("title", "short_description", "full_description"):
                if field in play_en:
                    w.writerow(["store_play", field, play_en.get(field, ""), play_loc.get(field, ""), "", "native_review_pending", ""])
            if m["ui_file"] and (game_dir / "i18n/ui/en.json").exists():
                ui_en = json.loads((game_dir / "i18n/ui/en.json").read_text(encoding="utf-8"))
                ui_loc = json.loads((root / m["ui_file"]).read_text(encoding="utf-8"))
                for key, en_val in ui_en.items():
                    w.writerow(["in_game_ui", key, en_val, ui_loc.get(key, ""), "", "native_review_pending", ""])
        written.append(csv_path)
    return written


def top10_matrix(root: Path = ROOT) -> list[dict]:
    live_doc = json.loads((root / "sites/puzzles/data/store_live.json").read_text(encoding="utf-8"))
    live_games = live_doc.get("games", {})
    rows = []
    for slug in TOP_10_CLASSICS:
        gdir = root / "games" / slug
        info = live_games.get(slug, {})
        apple = info.get("apple", {})
        play = info.get("play", {})
        mkt = audit_game_markets(slug, root)
        ui_count = len(list((gdir / "i18n/ui").glob("*.json"))) if (gdir / "i18n/ui").exists() else 0
        size_mb = round(apple["size_bytes"] / 1_000_000, 1) if apple.get("size_bytes") else None
        rows.append({
            "slug": slug,
            "ios_live": bool(apple.get("live")),
            "play_live": bool(play.get("live")),
            "ios_ratings": apple.get("rating_count", 0) if apple.get("live") else None,
            "ios_size_mb": size_mb,
            "has_help_sheet_test": (gdir / "tests/test_help_sheet.gd").exists(),
            "in_game_locales": ui_count,
            "top8_store_drafts": mkt["top8_store_present"],
            "top8_ui_drafts": mkt["top8_ui_present"],
            "has_foundry_kit": (gdir / "scripts/foundry/review_bridge.gd").exists(),
        })
    return rows


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--top10-matrix", action="store_true", help="print readiness matrix for Top 10 classics")
    parser.add_argument("--audit", metavar="SLUG", help="audit Top-8 market coverage for one game")
    parser.add_argument("--export", metavar="SLUG", help="export Top-8 native reviewer CSV packs for one game")
    parser.add_argument("--out-dir", type=Path, help="output directory for --export")
    args = parser.parse_args(argv)

    if args.top10_matrix:
        rows = top10_matrix(ROOT)
        print("Top-10 Proven-Demand Standalone Classics — Readiness Matrix")
        print(f"{'slug':22} {'iOS':4} {'Play':5} {'MB':6} {'Help?':6} {'UI#':4} {'Top8Store':10} {'Top8UI':7} {'Kit':4}")
        for r in rows:
            print(
                f"{r['slug']:22} "
                f"{'yes' if r['ios_live'] else 'no':4} "
                f"{'yes' if r['play_live'] else 'no':5} "
                f"{str(r['ios_size_mb'] or '-'):6} "
                f"{'yes' if r['has_help_sheet_test'] else 'no':6} "
                f"{r['in_game_locales']:<4} "
                f"{r['top8_store_drafts']}/8        "
                f"{r['top8_ui_drafts']}/8     "
                f"{'yes' if r['has_foundry_kit'] else 'no':4}"
            )
        return 0

    if args.audit:
        print(json.dumps(audit_game_markets(args.audit, ROOT), indent=2))
        return 0

    if args.export:
        if not args.out_dir:
            print("ERROR: --out-dir is required with --export")
            return 2
        files = export_review_pack(args.export, args.out_dir, ROOT)
        print(f"Exported {len(files)} Top-8 native-review CSV packs into {args.out_dir}")
        return 0

    parser.print_help()
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
