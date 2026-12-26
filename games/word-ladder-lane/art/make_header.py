#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the evening hill, the title in the sky, three rungs of a real ladder.

The letters, planks and plates are drawn with the game's own colours (scripts/look.gd) and font.
Usage: python3 games/word-ladder-lane/art/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/word-ladder-lane/concepts/header-v1.png"
OUT = ROOT / "store/assets/word-ladder-lane/v1/play-feature-1024x500.png"
SERIF = ROOT / "games/word-ladder-lane/fonts/IBMPlexSerif-Bold.ttf"
K = 2  # drawn at twice the size
W, H = 1024 * K, 500 * K
INK, SURFACE, SIGN, RAIL, RAIL_DARK, CHANGED, ACCENT = "#183626", "#FFF8E8", "#5B3413", "#9A5F2C", "#6F4119", "#B5341F", "#EDB93F"


def face(px: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(SERIF), px * K)


def box(d: ImageDraw.ImageDraw, x: float, y: float, w: float, h: float, r: int, fill: str, edge: str, line: int) -> None:
    d.rounded_rectangle([x * K, y * K, (x + w) * K, (y + h) * K], r * K, fill=fill, outline=edge, width=line * K)


def word(d: ImageDraw.ImageDraw, letters: str, changed: int, x: float, y: float, pitch: float, h: float, px: int) -> None:
    for i, c in enumerate(letters):
        if i == changed:
            box(d, x + i * pitch + 6, y + 4, pitch - 12, h - 8, 5, CHANGED, SURFACE, 1)
        d.text(((x + (i + 0.5) * pitch) * K, (y + h / 2) * K), c, font=face(px), fill=SURFACE, anchor="mm")


def main() -> None:
    art = Image.open(ART).convert("RGB")
    art = art.resize((W, round(art.height * W / art.width)), Image.LANCZOS)
    img = art.crop((0, 96 * K, W, 96 * K + H))
    left, wide = 78, 372
    shade = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shade).rounded_rectangle([(left - 8) * K, 214 * K, (left + wide + 14) * K, H], 10 * K, fill=120)
    img.paste("#0A1C12", (0, 0), shade.filter(ImageFilter.GaussianBlur(12 * K)))
    d = ImageDraw.Draw(img)
    d.text((60 * K, 84 * K), "Word Ladder Lane", font=face(72), fill=INK, anchor="lm")
    for x in (left + 10, left + wide - 10):
        d.line([x * K, 196 * K, x * K, H], fill=RAIL_DARK, width=18 * K)
        d.line([(x - 1) * K, 196 * K, (x - 1) * K, H], fill=RAIL, width=12 * K)
    d.line([(left + 4) * K, 212 * K, (left + wide - 4) * K, 212 * K], fill=RAIL_DARK, width=12 * K)
    d.line([(left + 4) * K, 210 * K, (left + wide - 4) * K, 210 * K], fill=RAIL, width=9 * K)
    pitch = (wide - 40) / 4
    for i, c in enumerate("CARD"):
        on = i == 1
        box(d, left + 20 + i * pitch + 3, 236, pitch - 6, 84, 10, CHANGED if on else SURFACE, ACCENT if on else RAIL, 5 if on else 2)
        d.text(((left + 20 + (i + 0.5) * pitch) * K, 277 * K), c, font=face(46), fill=SURFACE if on else INK, anchor="mm")
    for y, letters, changed in ((336, "CORD", 2), (398, "COLD", -1)):
        box(d, left, y, wide, 48, 6, SIGN, RAIL, 2)
        word(d, letters, changed, left + 20, y, pitch, 48, 27)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)


if __name__ == "__main__":
    main()
