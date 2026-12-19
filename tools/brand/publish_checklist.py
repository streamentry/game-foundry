#!/usr/bin/env python3
"""Write games/<slug>/docs/store/CHECKLIST.md: publish readiness computed from the repo.

Automatic gates are checked from files on disk (never assumed). Human gates are listed
unchecked unless games/<slug>/docs/store/gates.json records who confirmed them and when.
Usage: python3 tools/brand/publish_checklist.py [slug ...]   (default: the evergreen ten)
"""
from __future__ import annotations

import json
import re
import sys
import subprocess
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TEN = ["daily-fill-in", "farkle-table", "daily-logic-mystery", "cribbage-table", "bridge-isles",
       "codeword-press", "hanafuda-garden", "acrostic-notes", "kakuro-compass", "pinochle-parlor"]
LOCALES = json.loads((ROOT / "store/metadata/store-locales.json").read_text())
LOCALES.pop("_note", None)
QA_TESTS = ["test_contrast.gd", "test_text_size.gd", "test_ui_sweep.gd", "test_safe_area.gd"]
HUMAN = [
    ("owner_english_review", "Account owner approved the English listing"),
    ("native_review", "Native-speaker review of priority locales (at least en-GB, de, fr, es, ja)"),
    ("device_ios", "Played start-to-finish on a physical iPhone (safe area, text scale, VoiceOver spot-check)"),
    ("device_android", "Played start-to-finish on a physical Android phone (TalkBack spot-check)"),
    ("age_fit", "Observed sessions with adults 40+ (record bands and denominators)"),
    ("rights", "Fonts, sounds, art and puzzle content rights confirmed (OFL files present, original art)"),
    ("privacy_labels", "App Privacy / Data safety answers entered by the account owner (Data Not Linked to You: Usage Data, Device ID; Play: App activity, Device or other IDs)"),
    ("age_rating", "Age-rating questionnaires completed by the account owner"),
    ("apple_4_3", "Apple 4.3 distinctness reviewed against the rest of the catalog"),
    ("release_authorization", "Founder authorized submission of this specific build"),
]


def ok(flag: bool) -> str:
    return "[x]" if flag else "[ ]"


def build(slug: str) -> str:
    g = ROOT / "games" / slug
    store = g / "docs" / "store"
    master = json.loads((store / "en-US.json").read_text()) if (store / "en-US.json").exists() else {}
    i18n = sorted(p.stem for p in (store / "i18n").glob("*.json")) if (store / "i18n").exists() else []
    translated = [l for l in i18n if l != "en"]
    proj = (g / "project.godot").read_text()
    presets = (g / "export_presets.cfg").read_text() if (g / "export_presets.cfg").exists() else ""
    assets = ROOT / "store" / "assets" / slug
    shots = sorted((assets / "v1" / "screenshots" / "raw").glob("*.png")) if (assets / "v1" / "screenshots").exists() else []
    fonts = list((g / "fonts").glob("*.ttf")) if (g / "fonts").exists() else []
    licences = list((g / "fonts").glob("OFL*")) if (g / "fonts").exists() else []
    gates = json.loads((store / "gates.json").read_text()) if (store / "gates.json").exists() else {}
    kit = (g / "scripts" / "kit").exists()
    rel = master.get("release_decisions", {})
    discovery = subprocess.run([sys.executable, str(ROOT / 'tools/check_discovery.py'), '--release', slug], cwd=ROOT, capture_output=True, text=True, check=False)
    auto = [
        (discovery.returncode == 0, 'SEO/GEO/ASO discovery contract (run tools/check_discovery.py --release ' + slug + '; manual evidence review still required)'),
        (bool(master), "English store master `docs/store/en-US.json`"),
        (len(translated) >= 60, f"Store translations: {len(translated)} languages (target ≥ 60 of {len(LOCALES)} mapped)"),
        ((g / "icon.png").exists() and 'config/icon="res://icon.png"' in proj, "App icon 1024 wired in project.godot"),
        ((g / "icon_bg.png").exists() and (g / "icon_fg.png").exists(), "Android adaptive icon layers"),
        ((assets / "v1" / "play-feature-1024x500.png").exists(), "Google Play feature graphic 1024×500"),
        (len(shots) >= 3, f"Store screenshots captured from the real build: {len(shots)}"),
        (bool(re.search(r'config/version="\d', proj)), "Version set in project.godot"),
        ("platform=\"iOS\"" in presets and "platform=\"Android\"" in presets, "iOS + Android export presets"),
        (bool(fonts) and len(licences) >= 1, f"Bundled fonts with licence files ({len(fonts)} fonts, {len(licences)} licences)"),
        (kit, "Parlor kit vendored (motion, feedback, display, safe area)"),
        (all((g / "tests" / t).exists() for t in QA_TESTS), "QA gates present: contrast, 16 px text, safe area, 3,000-tap UI sweep"),
        (rel.get("apple_id", "not created") not in ("", "not created"), "App Store Connect record"),
        (rel.get("play_app_id", "not created") not in ("", "not created"), "Google Play Console record"),
    ]
    lines = [f"# {master.get('apple', {}).get('name', slug)} — publish readiness", "",
             f"Generated {date.today().isoformat()} by `tools/brand/publish_checklist.py` from files on disk. "
             "Automatic rows are recomputed; human rows change only via `docs/store/gates.json`. "
             "A checked box is not a release approval.", "", "## Automatic (from the repo)", ""]
    lines += [f"- {ok(f)} {t}" for f, t in auto]
    lines += ["", "Run the test suite yourself before trusting this list: `tools/run_game_tests.sh games/%s`." % slug,
              "", "## Human gates (owner / players / devices)", ""]
    for key, text in HUMAN:
        rec = gates.get(key)
        suffix = f" — {rec}" if rec else ""
        lines.append(f"- {ok(bool(rec))} {text}{suffix}")
    missing = [t for f, t in auto if not f]
    lines += ["", "## Next actions", ""]
    lines += [f"{i}. {t}" for i, t in enumerate(missing + [t for k, t in HUMAN if not gates.get(k)], 1)]
    return "\n".join(lines) + "\n"


def main(argv: list[str]) -> int:
    for slug in argv or TEN:
        out = ROOT / "games" / slug / "docs" / "store"
        out.mkdir(parents=True, exist_ok=True)
        (out / "CHECKLIST.md").write_text(build(slug))
        print(f"checklist {slug}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
