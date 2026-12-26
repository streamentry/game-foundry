#!/usr/bin/env python3
"""Draws the draft app icon from the game's own shapes and colours (Python 3 + Pillow).

Tidewheel seen from above: orbit tracks, a broken tile ring, three buoys and the marble. A
draft: a store release still needs art direction. Usage: python3 build_tools/make_icon.py
"""
from math import cos, radians, sin
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "icon.png"
K = 4  # drawn at four times the size
SIZE = 1024 * K
MID = SIZE / 2


def at(radius: float, degrees: float) -> tuple[float, float]:
    return MID + radius * K * cos(radians(degrees)), MID + radius * K * sin(radians(degrees))


def dot(d: ImageDraw.ImageDraw, centre: tuple[float, float], radius: float, fill: str) -> None:
    r = radius * K
    d.ellipse([centre[0] - r, centre[1] - r, centre[0] + r, centre[1] + r], fill=fill)


def ring(d: ImageDraw.ImageDraw, radius: float, width: float, colour: str, start: float = 0, end: float = 360) -> None:
    r = radius * K
    d.arc([MID - r, MID - r, MID + r, MID + r], start, end, fill=colour, width=round(width * K))


def main() -> None:
    img = Image.new("RGB", (SIZE, SIZE), "#071520")
    d = ImageDraw.Draw(img)
    dot(d, (MID, MID), 440, "#0D2934")
    ring(d, 442, 8, "#207F74")
    ring(d, 385, 7, "#385967")
    ring(d, 320, 14, "#7AFACF")
    for start in range(0, 360, 40):
        if start != 280:  # the open lane the marble flies through
            ring(d, 235, 62, "#1F8A86" if start % 80 else "#45BFA6", start + 4, start + 36)
    for angle in (90, 210, 330):
        dot(d, at(92, angle), 46, "#FFD274")
        dot(d, at(92, angle), 20, "#FFF6DE")
    for step, radius in enumerate((14, 20, 27)):
        dot(d, at(200 + step * 38, 300), radius, "#FF927C")
    dot(d, at(320, 300), 58, "#FFF6DE")
    img.resize((1024, 1024), Image.LANCZOS).save(OUT)


if __name__ == "__main__":
    main()
