"""Contact sheets of the QA screenshots (U5 sizes, A1 style, A2/X1 grayscale, Z4 pseudo-locale).

Reads $STORE_OUT/qa_shots/<slug>/<shot>.png (from qa_capture.gd) and writes one JPEG per shot
type to docs/qa/screens/<shot>.jpg: every game side by side, labelled, so a reviewer can scan
the whole catalog at once.

Usage: python3 tools/store_catalog/qa_sheets.py [--width 300] [--cols 11]
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from catalog import ROOT, select

SHOTS = ["se_play", "se_gray", "x_launch", "max_launch", "se_large", "se_pseudo"]


def sheet(shot: str, slugs: list[str], src: Path, width: int, cols: int) -> Path | None:
    tiles = []
    for slug in slugs:
        path = src / slug / f"{shot}.png"
        if path.exists():
            img = Image.open(path).convert("RGB")
            img = img.resize((width, round(img.height * width / img.width)))
            tiles.append((slug, img))
    if not tiles:
        return None
    label = 28
    tile_h = max(img.height for _, img in tiles) + label
    rows = (len(tiles) + cols - 1) // cols
    canvas = Image.new("RGB", (cols * (width + 8) + 8, rows * (tile_h + 8) + 8), (236, 236, 232))
    draw = ImageDraw.Draw(canvas)
    try:
        font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 18)
    except OSError:
        font = ImageFont.load_default()
    for i, (slug, img) in enumerate(tiles):
        x = 8 + (i % cols) * (width + 8)
        y = 8 + (i // cols) * (tile_h + 8)
        draw.text((x, y + 4), slug, fill=(30, 30, 30), font=font)
        canvas.paste(img, (x, y + label))
    out = ROOT / "docs" / "qa" / "screens" / f"{shot}.jpg"
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out, quality=82)
    return out


def main(argv: list[str]) -> int:
    width, cols = 300, 11
    if "--width" in argv:
        width = int(argv[argv.index("--width") + 1])
    if "--cols" in argv:
        cols = int(argv[argv.index("--cols") + 1])
    src = Path(os.environ.get("STORE_OUT", "/Volumes/SSD/game-foundry-store")) / "qa_shots"
    slugs = [g.slug for g in select([])]
    for shot in SHOTS:
        out = sheet(shot, slugs, src, width, cols)
        print(shot, out.relative_to(ROOT) if out else "no shots")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
