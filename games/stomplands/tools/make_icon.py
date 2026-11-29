"""Draws the Stomplands app icon (1024x1024) from original shapes. No stock or AI art.

Run from anywhere:  python3 games/stomplands/tools/make_icon.py
"""
import os

from PIL import Image, ImageDraw

SIZE = 1024
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "icon.png")

SKY_TOP = (116, 184, 210)
SKY_BOTTOM = (255, 244, 220)
GROUND = (96, 132, 88)
GROUND_EDGE = (72, 104, 66)
INK = (30, 26, 20)
PAPER = (255, 244, 220)
GIANT = (42, 111, 98)
GIANT_LIGHT = (70, 146, 128)
TIER_1 = (246, 227, 166)
TIER_2 = (237, 198, 110)
TIER_3 = (226, 162, 76)
TIER_4 = (217, 128, 61)
TIER_5 = (122, 59, 36)
RUBBLE = (91, 82, 70)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def building(draw, x0, top, x1, base, fill, windows=3):
    draw.rectangle([x0, top, x1, base], fill=fill, outline=INK, width=6)
    step = (x1 - x0) / (windows + 1)
    for i in range(1, windows + 1):
        wx = x0 + step * i - 14
        draw.rectangle([wx, top + 26, wx + 28, top + 60], fill=PAPER, outline=INK, width=4)


def main():
    img = Image.new("RGB", (SIZE, SIZE), SKY_BOTTOM)
    draw = ImageDraw.Draw(img)
    horizon = 700
    for y in range(horizon):
        draw.line([(0, y), (SIZE, y)], fill=mix(SKY_TOP, SKY_BOTTOM, y / horizon))
    draw.rectangle([0, horizon, SIZE, SIZE], fill=GROUND)
    draw.rectangle([0, horizon, SIZE, horizon + 14], fill=GROUND_EDGE)

    # A small city of merged tiers, left to right in ascending height.
    building(draw, 70, 560, 220, horizon, TIER_1, windows=1)
    building(draw, 240, 470, 380, horizon, TIER_2, windows=2)
    building(draw, 400, 380, 530, horizon, TIER_3, windows=3)
    building(draw, 550, 430, 680, horizon, TIER_4, windows=2)
    building(draw, 700, 300, 850, horizon, TIER_5, windows=4)
    # Rubble heap the Giant left behind.
    draw.polygon([(540, horizon), (600, horizon - 50), (660, horizon - 20), (720, horizon)], fill=RUBBLE, outline=INK)

    # The friendly chunky Giant, standing in the city with a crushed cell beside it.
    cx, cy = 360, 640
    draw.ellipse([cx - 210, cy - 250, cx + 210, cy + 170], fill=GIANT, outline=INK, width=10)
    draw.ellipse([cx - 150, cy - 210, cx + 40, cy - 60], fill=GIANT_LIGHT)
    draw.ellipse([cx - 120, cy - 110, cx - 60, cy - 50], fill=PAPER, outline=INK, width=6)
    draw.ellipse([cx + 30, cy - 110, cx + 90, cy - 50], fill=PAPER, outline=INK, width=6)
    draw.ellipse([cx - 108, cy - 92, cx - 84, cy - 68], fill=INK)
    draw.ellipse([cx + 42, cy - 92, cx + 66, cy - 68], fill=INK)
    draw.arc([cx - 90, cy - 40, cx + 90, cy + 40], start=20, end=160, fill=INK, width=10)
    # Feet.
    draw.rounded_rectangle([cx - 190, cy + 120, cx - 20, cy + 230], radius=40, fill=GIANT, outline=INK, width=8)
    draw.rounded_rectangle([cx + 20, cy + 120, cx + 190, cy + 230], radius=40, fill=GIANT, outline=INK, width=8)

    # Power badge.
    draw.ellipse([720, 120, 920, 320], fill=PAPER, outline=INK, width=10)
    draw.rectangle([792, 190, 848, 250], fill=INK)
    draw.rectangle([804, 202, 836, 238], fill=PAPER)

    img.save(OUT, "PNG")
    print("wrote", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
