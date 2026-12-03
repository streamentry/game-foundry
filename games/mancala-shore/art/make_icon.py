#!/usr/bin/env python3
"""Writes the Mancala Shore app icon set into the game root (DESIGN.md §Icon):
icon.png (1024 px), icon_fg.png and icon_bg.png (432 px adaptive layers).

Original geometric art: a tide-teal field, a curved driftwood board section with
two pits of sea-glass stones, and one stone in the air. No text, no trade dress.
Run once from anywhere: python3 art/make_icon.py
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SUPERSAMPLE = 4

TIDE = (29, 92, 99)
TIDE_DEEP = (20, 69, 75)
DRIFTWOOD = (201, 167, 124)
DRIFTWOOD_EDGE = (125, 92, 58)
GRAIN = (150, 112, 74)
SAND = (231, 211, 174)
SAND_EDGE = (184, 151, 102)
GLASS = [(127, 183, 168), (157, 199, 214), (217, 194, 126), (185, 216, 160), (198, 168, 201)]
SHADOW = (8, 30, 33)

BOARD_CENTER = (0.5, 0.95)
BOARD_OUTER = 0.5
BOARD_INNER = 0.34
PIT_RADIUS = 0.075
PIT_ANGLES = (255, 285)
PIT_MID = 0.42
AIR_STONE = (0.5, 0.33)


def mapped(p, scale):
    """Maps a unit-square point through the art scale about the centre."""
    return (0.5 + (p[0] - 0.5) * scale, 0.5 + (p[1] - 0.5) * scale)


def to_px(p, size):
    return (p[0] * size, p[1] * size)


def polar(center, radius, degrees):
    a = math.radians(degrees)
    return (center[0] + radius * math.cos(a), center[1] + radius * math.sin(a))


def background(size):
    img = Image.new("RGB", (size, size), TIDE)
    draw = ImageDraw.Draw(img)
    for y in range(size):
        t = y / (size - 1)
        color = tuple(int(TIDE[i] + (TIDE_DEEP[i] - TIDE[i]) * t) for i in range(3))
        draw.line([(0, y), (size, y)], fill=color)
    return img.convert("RGBA")


def draw_glass(draw, center, radius, tint):
    x, y = center
    draw.ellipse([x - radius - 2, y - radius + 2, x + radius + 2, y + radius + 4], fill=(*SHADOW, 70))
    draw.ellipse([x - radius, y - radius, x + radius, y + radius], fill=(*tint, 255))
    hx, hy = x - radius * 0.35, y - radius * 0.35
    hr = radius * 0.34
    draw.ellipse([hx - hr, hy - hr, hx + hr, hy + hr], fill=(255, 255, 255, 150))


def draw_art(size, scale):
    """Board section, pits and the airborne stone, in a transparent layer."""
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    cx, cy = mapped(BOARD_CENTER, scale)

    def p(radius, degrees):
        return to_px(mapped(polar((cx, cy), radius * scale, degrees), 1.0), size)

    outer = [p(BOARD_OUTER, a) for a in range(225, 316, 2)]
    inner = [p(BOARD_INNER, a) for a in range(315, 224, -2)]
    draw.polygon(outer + inner, fill=(*DRIFTWOOD, 255))
    draw.line(outer, fill=(*DRIFTWOOD_EDGE, 255), width=max(2, size // 90), joint="curve")
    draw.line(inner, fill=(*DRIFTWOOD_EDGE, 255), width=max(2, size // 90), joint="curve")
    for r in (0.385, 0.43):
        arc = [p(r, a) for a in range(232, 309, 2)]
        draw.line(arc, fill=(*GRAIN, 110), width=max(2, size // 160), joint="curve")

    pit_r = PIT_RADIUS * scale * size
    for angle in PIT_ANGLES:
        pc = to_px(mapped(polar((cx, cy), PIT_MID * scale, angle), 1.0), size)
        draw.ellipse([pc[0] - pit_r - 3, pc[1] - pit_r - 3, pc[0] + pit_r + 3, pc[1] + pit_r + 3], fill=(*SAND_EDGE, 255))
        draw.ellipse([pc[0] - pit_r, pc[1] - pit_r, pc[0] + pit_r, pc[1] + pit_r], fill=(*SAND, 255))
        offsets = [(-0.03, 0.005), (0.032, -0.008), (0.0, 0.032)]
        for k, (ox, oy) in enumerate(offsets):
            center = (pc[0] + ox * scale * size, pc[1] + oy * scale * size)
            draw_glass(draw, center, 0.03 * scale * size, GLASS[(k + int(angle)) % len(GLASS)])

    air = to_px(mapped(AIR_STONE, scale), size)
    air_r = 0.045 * scale * size
    draw_glass(draw, air, air_r, GLASS[0])
    return layer.filter(ImageFilter.GaussianBlur(radius=0.4 * SUPERSAMPLE))


def finish(img, out_size):
    return img.resize((out_size, out_size), Image.LANCZOS)


def write(name, img):
    path = os.path.join(ROOT, name)
    img.save(path, "PNG")
    print("wrote", path, img.size)


def main():
    big = 1024 * SUPERSAMPLE
    full = background(big)
    full.alpha_composite(draw_art(big, 1.0))
    write("icon.png", finish(full, 1024).convert("RGB"))  # stores reject alpha

    small = 432 * SUPERSAMPLE
    write("icon_bg.png", finish(background(small), 432))
    write("icon_fg.png", finish(draw_art(small, 0.72), 432))


if __name__ == "__main__":
    main()
