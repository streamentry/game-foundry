#!/usr/bin/env python3
"""Generate the UNFOLLOW app icon set from original abstract art.

Original abstract art only: a hand-brushed paper ring around a sage dot,
with four glowing coral and cyan phone shapes drifting toward the corners.
No text, no letters, no figures, no religious symbols, no stock or AI
imagery and no copied iconography or trade dress.

Usage: python3 make_icon.py [OUTPUT_DIR]   (default: the game folder)
Writes:
  icon.png     1024x1024 RGB, opaque, full-bleed (the OS applies the mask)
  icon_bg.png  432x432 RGB background only
  icon_fg.png  432x432 RGBA motif on transparency, inside the central safe zone
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

INK = (0x16, 0x20, 0x2B)
CORAL = (0xFF, 0x52, 0x7D)
CYAN = (0x58, 0xD6, 0xE8)
SAGE = (0xB9, 0xD8, 0xAA)
PAPER = (0xF4, 0xE8, 0xD0)

RING_MID = 0.225   # ring centre-line radius, fraction of canvas
RING_HALF = 0.062  # half thickness of the ring
DOT_R = 0.05       # sage dot radius
PHONE_W = 0.068
PHONE_H = 0.12
PHONE_RADIUS = 0.016
# (angle in degrees, distance from centre, colour, scale, tilt)
PHONES = [
    (225, 0.37, CORAL, 1.0, 18),
    (318, 0.37, CYAN, 0.9, -16),
    (45, 0.37, CORAL, 0.8, -14),
    (135, 0.37, CYAN, 0.9, 16),
]


def brushed_ring(draw, size, seed=7):
    """Draw a paper ring whose radius and width wobble like a hand-brushed stroke."""
    rng = random.Random(seed)
    p1, p2, p3 = (rng.uniform(0, math.tau) for _ in range(3))
    c = size / 2
    steps = 360
    outer, inner = [], []
    for i in range(steps):
        t = math.tau * i / steps
        wobble = 0.010 * math.sin(3 * t + p1) + 0.005 * math.sin(7 * t + p2)
        thick = RING_HALF * size * (1 + 0.09 * math.sin(2 * t + p3))
        r = RING_MID * size * (1 + wobble)
        outer.append((c + (r + thick) * math.cos(t), c + (r + thick) * math.sin(t)))
        inner.append((c + (r - thick) * math.cos(t), c + (r - thick) * math.sin(t)))
    draw.polygon(outer, fill=PAPER + (255,))
    draw.polygon(inner, fill=(0, 0, 0, 0))  # punch the hole on the transparent layer


def paste_phone(layer, cx, cy, scale, colour, tilt):
    """Paste one rounded phone shape, rotated by tilt, centred on (cx, cy)."""
    w, h = PHONE_W * scale * layer.width, PHONE_H * scale * layer.height
    side = int(math.hypot(w, h)) + 6
    tile = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    x0, y0 = (side - w) / 2, (side - h) / 2
    ImageDraw.Draw(tile).rounded_rectangle(
        (x0, y0, x0 + w, y0 + h), radius=PHONE_RADIUS * layer.width,
        fill=colour + (255,))
    tile = tile.rotate(tilt, resample=Image.BICUBIC)
    layer.alpha_composite(tile, (int(cx - side / 2), int(cy - side / 2)))


def foreground(n):
    """Motif at n x n pixels, rendered at 2x and downscaled for smooth edges."""
    s = 2 * n
    c = s / 2
    fg = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    phones = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    for angle, dist, colour, scale, tilt in PHONES:
        a = math.radians(angle)
        paste_phone(phones, c + dist * s * math.cos(a), c + dist * s * math.sin(a),
                    scale, colour, tilt)
    glow = phones.filter(ImageFilter.GaussianBlur(radius=0.035 * s))
    fg = Image.alpha_composite(fg, glow)
    fg = Image.alpha_composite(fg, phones)
    brushed_ring(ImageDraw.Draw(fg), s)
    ImageDraw.Draw(fg).ellipse(
        (c - DOT_R * s, c - DOT_R * s, c + DOT_R * s, c + DOT_R * s), fill=SAGE + (255,))
    return fg.convert("RGBa").resize((n, n), Image.LANCZOS).convert("RGBA")


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(here)
    os.makedirs(out, exist_ok=True)
    bg_big = Image.new("RGB", (1024, 1024), INK)
    fg_big = foreground(1024)
    icon = bg_big.convert("RGBA")
    icon.alpha_composite(fg_big)
    icon.convert("RGB").save(os.path.join(out, "icon.png"), optimize=True)
    Image.new("RGB", (432, 432), INK).save(os.path.join(out, "icon_bg.png"), optimize=True)
    foreground(432).save(os.path.join(out, "icon_fg.png"), optimize=True)
    print("wrote icon.png, icon_bg.png, icon_fg.png to", out)


if __name__ == "__main__":
    main()
