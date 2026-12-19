"""Capture real-build screenshots for game pages on runlumi.app/games that have no framed
store screenshots in the repo.

Each game is run windowed with tools/qa_shot.gd at a 430x932 phone size (2x), and the PNGs
are saved under store/assets/<slug>/web/NN-<mode>.png, where site_assets.py picks them up.
Every game gets its first screen ("launch"); games whose main script has qa_mode() also get
the extra states listed in EXTRA_MODES. Run it outside any sandbox that blocks the window
server, and look at every capture before committing it.

Usage: python3 tools/store_catalog/site_capture.py [slug ...]   # default: games with no shots
"""
from __future__ import annotations

import os
import subprocess
import sys
import tempfile
from pathlib import Path

from site_content import ROOT, site_slugs

GODOT = os.environ.get("GODOT", "/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot")
WIDTH, HEIGHT, SCALE = 430, 932, 2
EXTRA_MODES = {"star-atlas": ["mid", "solved"]}


def has_store_shots(slug: str) -> bool:
    framed = ROOT / "store" / "assets" / slug / "v1" / "screenshots" / "framed"
    return framed.is_dir() and any(framed.glob("*.png"))


def capture(slug: str, mode: str, out: Path) -> bool:
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="shot-home-") as home:
        command = [GODOT, "--disable-vsync", "--path", str(ROOT / "games" / slug),
                   "--script", str(ROOT / "tools" / "qa_shot.gd"), "--", str(out), mode,
                   str(HEIGHT), str(WIDTH), str(SCALE)]
        result = subprocess.run(command, env={**os.environ, "HOME": home}, capture_output=True,
                                text=True, timeout=180)
    if not out.is_file():
        print(f"{slug} {mode}: no capture (exit {result.returncode})\n{result.stderr[-600:]}")
        return False
    return True


def main(argv: list[str]) -> int:
    slugs = argv or [slug for slug in site_slugs() if not has_store_shots(slug)]
    failed = []
    for slug in slugs:
        modes = ["launch"] + EXTRA_MODES.get(slug, [])
        for index, mode in enumerate(modes, start=1):
            out = ROOT / "store" / "assets" / slug / "web" / f"{index:02d}-{mode}.png"
            if capture(slug, mode, out):
                print(f"{slug} {mode}: {out.relative_to(ROOT)}")
            else:
                failed.append(f"{slug}:{mode}")
    if failed:
        print("failed: " + ", ".join(failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
