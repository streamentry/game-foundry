#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the endgame picture with the game's name in its own font.

Usage: python3 games/chess-puzzles-table/tools/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/chess-puzzles-table/concepts/header-v1.png"
OUT = ROOT / "store/assets/chess-puzzles-table/v1/play-feature-1024x500.png"
SERIF = ROOT / "games/chess-puzzles-table/fonts/Literata-Variable.ttf"
K = 2


def main() -> None:
    art = Image.open(ART).convert("RGB")
    w = 1024 * K
    art = art.resize((w, round(art.height * w / art.width)), Image.LANCZOS)
    top = 86 * K
    img = art.crop((0, top, w, top + 500 * K))
    font = ImageFont.truetype(str(SERIF), 82 * K)
    font.set_variation_by_axes([v["default"] if v["name"] != b"Weight" else 700 for v in font.get_variation_axes()])
    d = ImageDraw.Draw(img)
    for i, line in enumerate(("Chess", "Puzzles", "Table")):
        d.text((56 * K, (112 + i * 92) * K), line, font=font, fill="#F1EADB", anchor="lm")
    d.rounded_rectangle([58 * K, 354 * K, 142 * K, 360 * K], 3 * K, fill="#E8663C")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
    print("wrote", OUT, OUT.stat().st_size)


if __name__ == "__main__":
    main()
