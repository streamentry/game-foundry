#!/usr/bin/env python3
"""Ripples app icon generator (Pillow only).

Original abstract art, drawn in code: no text, no letters, no numbers, no stock
or AI imagery, no copied iconography. On a clay terracotta field, three houses
stand in a row. The first is dark ink (where a moment starts); small cream
ripple arcs carry from it to the next house and on to the third, the way one
act passes from villager to villager in the game.

Usage: python3 tools/make_icon.py [OUT_DIR]   (default: the game folder)
Writes icon.png (1024 RGB, opaque), icon_bg.png (432 RGB) and
icon_fg.png (432 RGBA, motif kept inside the central 66% safe zone).
Everything is drawn at 4x and reduced with LANCZOS for smooth edges.
"""
import os
import sys

from PIL import Image, ImageDraw

SS = 4                     # supersampling factor
FIELD = (180, 86, 58)      # clay terracotta, about #B4563A
INK = (31, 42, 48)         # dark ink, about #1F2A30
CREAM = (242, 226, 212)    # cream, about #F2E2D4

# Motif in unit coordinates (0..1 of the safe square), centred on (0.5, 0.5).
HOUSE_W = 0.20
HOUSE_WALL = 0.24
HOUSE_ROOF = 0.13
HOUSE_X = (0.00, 0.40, 0.80)   # left edges
GROUND_Y = 0.66                # bottom of every house
ARC_STROKE = 0.028


def _house(x: float) -> list:
    top = GROUND_Y - HOUSE_WALL
    return [(x, GROUND_Y), (x, top), (x + HOUSE_W / 2, top - HOUSE_ROOF),
            (x + HOUSE_W, top), (x + HOUSE_W, GROUND_Y)]


def _motif(draw: ImageDraw.ImageDraw, origin: float, span: float) -> None:
    def pt(p):
        return (origin + p[0] * span, origin + p[1] * span)

    for i, x in enumerate(HOUSE_X):
        draw.polygon([pt(p) for p in _house(x)], fill=INK if i == 0 else CREAM)
    # Two ripple arcs in each gap between houses, opening to the right.
    stroke = max(1, round(ARC_STROKE * span))
    mid_y = GROUND_Y - HOUSE_WALL * 0.55
    for gap_left in (HOUSE_X[0] + HOUSE_W, HOUSE_X[1] + HOUSE_W):
        for r in (0.07, 0.14):
            cx = gap_left
            box = [pt((cx - r, mid_y - r)), pt((cx + r, mid_y + r))]
            draw.arc(box, start=-40, end=40, fill=CREAM, width=stroke)
    # A ground line under the row ties the village together.
    y = GROUND_Y + 0.07
    draw.rounded_rectangle([pt((0.0, y)), pt((1.0, y + ARC_STROKE))],
                           radius=stroke // 2, fill=CREAM)


def _render(size: int, field, safe: float) -> Image.Image:
    big = size * SS
    img = Image.new("RGBA", (big, big), field)
    span = big * safe
    _motif(ImageDraw.Draw(img), (big - span) / 2, span)
    return img.resize((size, size), Image.LANCZOS)


def main() -> None:
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..")
    _render(1024, FIELD + (255,), 0.70).convert("RGB").save(os.path.join(out, "icon.png"))
    Image.new("RGB", (432, 432), FIELD).save(os.path.join(out, "icon_bg.png"))
    _render(432, (0, 0, 0, 0), 0.62).save(os.path.join(out, "icon_fg.png"))
    print("wrote icon.png, icon_bg.png, icon_fg.png to", os.path.abspath(out))


if __name__ == "__main__":
    main()
