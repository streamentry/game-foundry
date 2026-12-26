#!/usr/bin/env python3
"""Draws the exact layouts the art is painted over (Python 3 + Pillow), so that every stone
stands on a crossing and every line is straight: guides/icon.png and guides/header.png."""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent / "guides"


def stone(d, x, y, r, dark):
    d.ellipse([x - r, y - r, x + r, y + r], fill="#171214" if dark else "#FBF5EA", outline="#000000" if dark else "#C9B79C", width=max(2, r // 14))


def icon():
    img = Image.new("RGB", (1024, 1024), "#2A1D2E")
    d = ImageDraw.Draw(img)
    d.ellipse([52, 70, 972, 990], fill="#DE6B2C")
    first, gap = 212, 150
    ends = [first + gap * i for i in range(5)]
    lo, hi = 150, 874
    for i, c in enumerate(ends):
        half = (440 ** 2 - (c - 512) ** 2) ** 0.5
        half2 = (440 ** 2 - (c - 530) ** 2) ** 0.5
        d.line([(c, max(lo, 530 - half)), (c, min(hi + 40, 530 + half))], fill="#5A1F08", width=13)
        d.line([(512 - half2, c + 18), (512 + half2, c + 18)], fill="#5A1F08", width=13)
    for a in ((512, 40, 640, 190), (384, 40, 512, 190), (440, 20, 584, 130)):
        d.ellipse(a, fill="#3F7A45")
    stone(d, ends[1], ends[2] + 18, 86, True)
    stone(d, ends[2], ends[3] + 18, 86, True)
    stone(d, ends[2], ends[2] + 18, 86, False)
    stone(d, ends[3], ends[2] + 18, 86, True)
    return img


def header():
    img = Image.new("RGB", (1536, 1024), "#E9E1D6")
    d = ImageDraw.Draw(img)
    unit, x0, y0 = 104, 640, 96
    d.rectangle([x0 - 60, y0 - 60, x0 + 8 * unit + 60, y0 + 8 * unit + 60], fill="#CE6230")
    for i in range(9):
        d.line([(x0 + i * unit, y0), (x0 + i * unit, y0 + 8 * unit)], fill="#3F1608", width=5)
        d.line([(x0, y0 + i * unit), (x0 + 8 * unit, y0 + i * unit)], fill="#3F1608", width=5)
    black = [(2, 2), (2, 3), (3, 4), (4, 5), (6, 2), (5, 6), (3, 6), (6, 6)]
    white = [(3, 2), (3, 3), (4, 4), (5, 5), (5, 3), (6, 4), (2, 5)]
    for pts, dark in ((black, True), (white, False)):
        for c, r in pts:
            stone(d, x0 + c * unit, y0 + r * unit, 48, dark)
    return img


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    icon().save(OUT / "icon.png")
    header().save(OUT / "header.png")
