#!/usr/bin/env python3
"""Writes the Checkers Porch launcher art into the game root (Python 3 + Pillow).

  icon.png     1024 x 1024, haint-blue field
  icon_bg.png  432 x 432, solid haint-blue adaptive background layer
  icon_fg.png  432 x 432, transparent adaptive foreground layer (motif inside the safe zone)

Motif (DESIGN.md §Icon): a quarter of a checkers board at an angle in barn red and cream,
with one ivory king and a brass crown resting on it. Original geometric art; no text.
Run from anywhere: python3 art/make_icon.py
"""
import math
import os

from PIL import Image, ImageDraw

HAINT = (0x2E, 0x4A, 0x5C, 255)
BOARD_LIGHT = (0xF2, 0xE6, 0xCF, 255)
BOARD_DARK = (0x7A, 0x2E, 0x26, 255)
IVORY = (0xFB, 0xF6, 0xEC, 255)
BRASS = (0xE8, 0xB8, 0x4A, 255)
BRASS_EDGE = (0x8F, 0x6B, 0x22, 255)
RING = (0xC4, 0xB2, 0x91, 255)
SHADOW = (0x0B, 0x16, 0x1E, 110)
SUPERSAMPLE = 4
ANGLE = math.radians(-16)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def _rotate(p, centre, ang):
    x, y = p[0] - centre[0], p[1] - centre[1]
    ca, sa = math.cos(ang), math.sin(ang)
    return (centre[0] + x * ca - y * sa, centre[1] + x * sa + y * ca)


def _crown(draw, c, r):
    w = r * 0.5
    h = r * 0.42
    pts = [
        (c[0] - w, c[1] + h * 0.5), (c[0] - w, c[1] - h * 0.25), (c[0] - w * 0.5, c[1] + h * 0.1),
        (c[0], c[1] - h * 0.7), (c[0] + w * 0.5, c[1] + h * 0.1), (c[0] + w, c[1] - h * 0.25),
        (c[0] + w, c[1] + h * 0.5),
    ]
    draw.polygon(pts, fill=BRASS, outline=BRASS_EDGE)


def _motif(work, scale):
    """The motif on a transparent square of `work` pixels; `scale` shrinks it about the centre."""
    img = Image.new("RGBA", (work, work), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    unit = work / 1024.0 * scale
    centre = (work / 2.0, work / 2.0 + 18 * unit)
    sq = 150 * unit
    for row in range(4):
        for col in range(4):
            x0 = -2 * sq + col * sq
            y0 = -2 * sq + row * sq
            corners = [(x0, y0), (x0 + sq, y0), (x0 + sq, y0 + sq), (x0, y0 + sq)]
            pts = [_rotate((centre[0] + x, centre[1] + y), centre, ANGLE) for x, y in corners]
            draw.polygon(pts, fill=BOARD_DARK if (row + col) % 2 == 1 else BOARD_LIGHT)
    r = 0.6 * sq
    lift = 10 * unit
    draw.ellipse([centre[0] - r, centre[1] - r + lift, centre[0] + r, centre[1] + r + lift], fill=SHADOW)
    draw.ellipse([centre[0] - r, centre[1] - r, centre[0] + r, centre[1] + r], fill=IVORY, outline=RING,
                 width=max(1, int(7 * unit)))
    inner = r - 22 * unit
    draw.ellipse([centre[0] - inner, centre[1] - inner, centre[0] + inner, centre[1] + inner], outline=RING,
                 width=max(1, int(7 * unit)))
    _crown(draw, (centre[0], centre[1] + 4 * unit), r * 0.9)
    return img


def main():
    work = 1024 * SUPERSAMPLE
    base = Image.new("RGBA", (work, work), HAINT)
    base.alpha_composite(_motif(work, 1.0))
    base.resize((1024, 1024), Image.LANCZOS).convert("RGB").save(os.path.join(ROOT, "icon.png"))

    Image.new("RGB", (432, 432), HAINT[:3]).save(os.path.join(ROOT, "icon_bg.png"))

    # Adaptive foreground: the motif shrinks so its corners stay inside the 66% safe circle.
    fg_work = 432 * SUPERSAMPLE
    fg = _motif(fg_work, 0.75)
    fg.resize((432, 432), Image.LANCZOS).save(os.path.join(ROOT, "icon_fg.png"))
    print("wrote icon.png, icon_bg.png, icon_fg.png in", ROOT)


if __name__ == "__main__":
    main()
