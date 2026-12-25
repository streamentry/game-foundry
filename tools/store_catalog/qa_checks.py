"""Catalog release checks that need no device (QA checklist R1, Z2, T4/R4, T7, A3/C2, O1).

  R1  player-facing strings carry no developer wording (prototype, TODO, debug, ...)
  Z2  en-US store copy states the shipped level count and no stale count
  T4  network only through the vendored factory telemetry kit (scripts/telemetry/, identical to
      shared/foundry-telemetry); kit wired with its Settings switch; Android INTERNET on for its sends
  R4  privacy answers disclose that telemetry: Usage Data and Device ID, not linked, not tracking
  T7  built IPA / AAB under 150 MB (reads $STORE_OUT when present)
  A3  writes docs/qa/asset-register.md: every shipped asset and its origin
  O1  writes docs/qa/icon-contact-sheet-60px.png: all icons at 60 px

Usage: python3 tools/store_catalog/qa_checks.py [--write]
Exit 1 if any check fails.
"""
from __future__ import annotations

import json
import os
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

from catalog import ROOT, select

sys.path.insert(0, str(ROOT / "tools"))
import sync_foundry_telemetry  # noqa: E402

DEV_WORDS = re.compile(r"\b(prototype|todo|fixme|debug|lorem|placeholder|test build|dummy|wip)\b", re.I)
NETWORK = re.compile(r"\b(HTTPRequest|HTTPClient|StreamPeerTCP|StreamPeerTLS|WebSocketPeer|PacketPeerUDP|"
                     r"ENetMultiplayerPeer|WebRTCPeerConnection|OS\.shell_open)\b")
STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')
COUNT = re.compile(r"const\s+COUNT\s*(?::\s*int)?\s*:?=\s*(\d+)")
WORD_NUMBERS = {"six", "seven", "eight", "nine", "ten", "twelve", "fifteen", "twenty", "thirty"}
MAX_MB = 150
# Owner decision 2026-12-19: every game sends anonymous usage statistics, on by default with a switch.
PRIVACY_MUST_SAY = ("Usage Data (Product Interaction)", "Identifiers (Device ID)", "Location (Coarse Location)",
                     "App activity", "Approximate location", "Not used for tracking")
HAND_DRAWN = {"nonogram-canvas", "nurikabe-bay", "odd-bloom", "one-path", "pipe-garden", "quiet-camp",
              "quiet-shot", "renzoku-meadow", "ripple-rooms", "shikaku-garden", "skyline-steps",
              "sliding-tiles", "star-atlas", "takuzu-lab", "thermometer-studio", "vowel-garden",
              "word-ladder-lane", "word-search-shores", "word-square-studio"}


@dataclass
class Result:
    slug: str
    problems: list[str] = field(default_factory=list)
    notes: list[str] = field(default_factory=list)


def player_strings(game_dir: Path) -> list[tuple[str, int, str]]:
    out = []
    for script in sorted((game_dir / "scripts").glob("*.gd")):
        for n, line in enumerate(script.read_text().splitlines(), 1):
            code = line.split("#", 1)[0] if '"' not in line.split("#", 1)[0] or line.count('"') % 2 == 0 else line
            for m in STRING.finditer(code):
                text = m.group(1)
                if " " in text and not text.startswith(("res://", "user://")):
                    out.append((script.name, n, text))
    return out


def level_count(game_dir: Path) -> int | None:
    for script in (game_dir / "scripts").glob("*.gd"):
        m = COUNT.search(script.read_text())
        if m:
            return int(m.group(1))
    return None


def check_game(slug: str, store_out: Path | None) -> Result:
    r = Result(slug)
    game = ROOT / "games" / slug
    for name, n, text in player_strings(game):
        if DEV_WORDS.search(text):
            r.problems.append(f"R1 {name}:{n} developer wording: {text[:60]!r}")
    count = level_count(game)
    store_file = game / "docs/store/en-US.json"
    if not store_file.exists():
        r.notes.append("no store copy (not a store game)")
        store = {}
    else:
        store = json.loads(store_file.read_text())
    apple = store.get("apple", {})
    copy = " ".join(str(apple.get(k, "")) for k in ("subtitle", "promotional_text", "description"))
    if not store:
        pass
    elif count is None:
        r.problems.append("Z2 no COUNT constant found")
    elif str(count) not in copy:
        r.problems.append(f"Z2 store copy does not state {count} levels")
    stale = sorted({w for w in WORD_NUMBERS if re.search(rf"\b{w}\b[^.]*\b(boards|puzzles|levels|rounds)\b", copy, re.I)})
    if stale:
        r.problems.append(f"Z2 store copy may state a stale count: {', '.join(stale)}")
    for script in sorted(game.rglob("*.gd")):
        parts = set(script.relative_to(game).parts)
        if parts & {"telemetry", "tests", "tools", ".godot", "addons"}:
            continue
        for n, line in enumerate(script.read_text().splitlines(), 1):
            if NETWORK.search(line.split("#", 1)[0]):
                r.problems.append(f"T4 {script.relative_to(game)}:{n} network API outside the telemetry kit: {line.strip()[:60]}")
    for problem in sync_foundry_telemetry.problems(slug):
        r.problems.append(f"T4 telemetry: {problem}")
    if store:
        privacy = str(store.get("release_decisions", {}).get("privacy_and_data_safety", ""))
        missing = [phrase for phrase in PRIVACY_MUST_SAY if phrase not in privacy]
        if missing or re.search(r"no data collected|data not collected", privacy, re.I):
            r.problems.append(f"R4 privacy_and_data_safety must disclose usage statistics (missing: {', '.join(missing) or 'remove the no-data claim'})")
    if store_out:
        for path in [store_out / slug / "ios" / f"{slug}.ipa", store_out / slug / f"{slug}.aab"]:
            if path.exists():
                mb = path.stat().st_size / 1e6
                r.notes.append(f"{path.suffix[1:]} {mb:.1f} MB")
                if mb > MAX_MB:
                    r.problems.append(f"T7 {path.name} is {mb:.0f} MB > {MAX_MB} MB")
    return r


def asset_register(slugs: list[str]) -> str:
    lines = ["# Asset register (QA A3, C2)", "",
             "Generated by `tools/store_catalog/qa_checks.py --write`. Every file a game ships, with its origin.",
             "No third-party art, font file or level pack is bundled in any Godot game. Sounds are CC0 (public-domain) clips "
             "from Kenney (kenney.nl), processed by `sfx.py`; see `docs/qa/sound-library.md`.", "",
             "| Game | Icon | Sounds | Fonts | Levels |", "|---|---|---|---|---|"]
    for slug in slugs:
        game = ROOT / "games" / slug
        icon = ("hand-drawn in code, `tools/store_catalog/logo_designs.py`" if slug in HAND_DRAWN
                else "generated for this studio with Codex image generation, installed by `apply_logos.py`")
        sfx = sorted(p.name for p in (game / "assets/sfx").glob("*.wav"))
        sounds = f"{len(sfx)} WAV from Kenney CC0 packs via `sfx.py` (clips in `assets/sfx/sources.json`)" if sfx else "none"
        uses_system = any("SystemFont" in p.read_text() for p in (game / "scripts").glob("*.gd"))
        fonts = "device system font (Georgia/Times/serif via SystemFont), not bundled" if uses_system \
            else "Godot built-in default font (open source, MIT-licensed engine)"
        gen = ROOT / "tools/levelgen" / f"{slug}.py"
        levels = f"original, `tools/levelgen/{slug}.py`" if gen.exists() else "original, hand-authored in `scripts/`"
        lines.append(f"| {slug} | {icon} | {sounds} | {fonts} | {levels} |")
    lines += ["", "Other shipped files: `icon_bg.png` / `icon_fg.png` (crops of the same icon for Android "
              "adaptive icons) and Godot's generated Android build template files."]
    return "\n".join(lines) + "\n"


def contact_sheet(slugs: list[str], out: Path) -> None:
    from PIL import Image, ImageDraw
    cols, size, pad = 11, 60, 14
    rows = (len(slugs) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (size + pad) + pad, rows * (size + pad) + pad), (246, 241, 227))
    for i, slug in enumerate(slugs):
        icon = Image.open(ROOT / "games" / slug / "icon.png").convert("RGB").resize((size, size), Image.LANCZOS)
        mask = Image.new("L", (size, size), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=13, fill=255)
        x = pad + (i % cols) * (size + pad)
        y = pad + (i // cols) * (size + pad)
        sheet.paste(icon, (x, y), mask)
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)


def main(argv: list[str]) -> int:
    write = "--write" in argv
    slugs = [g.slug for g in select([a for a in argv if not a.startswith("--")])]
    store_env = os.environ.get("STORE_OUT")
    store_out = Path(store_env) if store_env and Path(store_env).exists() else None
    failed = 0
    for slug in slugs:
        r = check_game(slug, store_out)
        status = "PASS" if not r.problems else "FAIL"
        failed += bool(r.problems)
        print(f"{status} {slug} {' '.join(r.notes)}")
        for p in r.problems:
            print(f"    {p}")
    if write:
        (ROOT / "docs/qa").mkdir(parents=True, exist_ok=True)
        (ROOT / "docs/qa/asset-register.md").write_text(asset_register(slugs))
        contact_sheet(slugs, ROOT / "docs/qa/icon-contact-sheet-60px.png")
        print("wrote docs/qa/asset-register.md and docs/qa/icon-contact-sheet-60px.png")
    print(f"{len(slugs) - failed}/{len(slugs)} games pass R1, Z2, T4, R4, T7")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
