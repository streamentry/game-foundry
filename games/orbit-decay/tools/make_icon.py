"""Draws the Orbit Decay app icon set with original geometry (no stock or AI art).

Writes icon.png (full icon), icon_bg.png (background layer) and icon_fg.png
(transparent foreground layer) at 1024x1024 into the project folder.

Run from anywhere: python3 tools/make_icon.py
"""
import math
import os

from PIL import Image, ImageDraw

SIZE = 1024
HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)

BG_TOP = (11, 16, 32)
BG_BOTTOM = (28, 42, 77)
PLANET = (46, 111, 149)
PLANET_EDGE = (127, 216, 232)
RING = (127, 216, 232)
RING_DIM = (62, 82, 133)
TIER_A = (168, 200, 240)
TIER_B = (246, 211, 101)
TIER_C = (244, 176, 208)
CENTER = (SIZE // 2, SIZE // 2)


def gradient_background() -> Image.Image:
    img = Image.new("RGB", (SIZE, SIZE), BG_TOP)
    px = img.load()
    for y in range(SIZE):
        t = y / (SIZE - 1)
        row = tuple(round(BG_TOP[k] + (BG_BOTTOM[k] - BG_TOP[k]) * t) for k in range(3))
        for x in range(SIZE):
            px[x, y] = row
    return img


def orbit_layer(draw: ImageDraw.ImageDraw) -> None:
    cx, cy = CENTER
    # Three orbit rings with the low ring brightest, echoing the game's three rings.
    for radius, width, color in ((300, 18, RING), (400, 14, RING_DIM), (494, 10, RING_DIM)):
        draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), outline=color, width=width)
    # Planet with a rim highlight.
    pr = 190
    draw.ellipse((cx - pr, cy - pr, cx + pr, cy + pr), fill=PLANET, outline=PLANET_EDGE, width=10)
    draw.arc((cx - pr + 30, cy - pr + 30, cx + pr - 30, cy + pr - 30), 200, 290, fill=PLANET_EDGE, width=14)
    # Three tiers as shapes on the rings: circle, triangle and star-like diamond.
    for radius, angle_deg, color, kind in ((300, -60, TIER_A, "circle"),
                                           (400, 110, TIER_B, "triangle"),
                                           (400, -150, TIER_C, "diamond")):
        a = math.radians(angle_deg)
        x = cx + radius * math.cos(a)
        y = cy + radius * math.sin(a)
        if kind == "circle":
            draw.ellipse((x - 42, y - 42, x + 42, y + 42), fill=color, outline=BG_TOP, width=6)
        elif kind == "triangle":
            pts = [(x, y - 48), (x + 44, y + 36), (x - 44, y + 36)]
            draw.polygon(pts, fill=color, outline=BG_TOP)
        else:
            pts = [(x, y - 46), (x + 46, y), (x, y + 46), (x - 46, y)]
            draw.polygon(pts, fill=color, outline=BG_TOP)


def build() -> None:
    background = gradient_background()
    full = background.copy()
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    orbit_layer(ImageDraw.Draw(layer))
    full = full.convert("RGBA")
    full.alpha_composite(layer)
    full.convert("RGB").save(os.path.join(PROJECT, "icon.png"), optimize=True)
    background.save(os.path.join(PROJECT, "icon_bg.png"), optimize=True)
    layer.save(os.path.join(PROJECT, "icon_fg.png"), optimize=True)


if __name__ == "__main__":
    build()
    print("wrote icon.png, icon_bg.png, icon_fg.png to", PROJECT)
