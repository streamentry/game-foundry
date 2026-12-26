#!/usr/bin/env python3
"""Draws the exact board layouts the art was painted over (Python 3 + Pillow).

A picture generator left alone draws lines through the middle of the board and puts a stone
there. No such line exists. These guides fix the geometry: guides/icon.png, guides/header.png.
"""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent / "guides"
SPOTS = [(-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0)]


def board(size, centre, unit, pale, dark, wet, line, stone, ground="#33424B"):
    img = Image.new("RGB", size, ground)
    d = ImageDraw.Draw(img)

    def at(p):
        x, y = SPOTS[p % 8]
        half = 3 - p // 8
        return (centre[0] + x * half * unit, centre[1] + y * half * unit)

    for ring in range(3):
        a, b = at(ring * 8), at(ring * 8 + 4)
        d.rectangle([*a, *b], outline="white", width=line)
    for spot in (1, 3, 5, 7):
        d.line([at(spot), at(16 + spot)], fill="white", width=line)
    d.line([at(wet[0]), at(wet[1])], fill="#38C6DA", width=line + 6)
    for group, fill, mark in ((pale, "#EADFC8", "#5C5140"), (dark, "#0C1216", "#DCE4E6")):
        for p in group:
            x, y = at(p)
            d.ellipse([x - stone, y - stone * .92, x + stone, y + stone * .92], fill=fill)
            if fill == "#EADFC8":
                d.line([x - stone * .8, y + stone * .3, x + stone * .8, y - stone * .2], fill=mark, width=max(4, stone // 5))
            else:
                d.ellipse([x - stone * .5, y - stone * .5, x + stone * .5, y + stone * .5], outline=mark, width=max(4, stone // 7))
    return img


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    board((1024, 1024), (512, 530), 112, [0, 1, 2], [4, 15], (0, 2), 18, 98).save(OUT / "icon.png")
    board((1536, 1024), (1060, 512), 118, [0, 1, 2, 11, 21], [4, 7, 13, 17], (0, 2), 9, 44).save(OUT / "header.png")
