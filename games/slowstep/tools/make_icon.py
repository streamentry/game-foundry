#!/usr/bin/env python3
"""Draws the Slowstep app icon set with Pillow.

Original abstract art: a deep moss field with a gently curving footpath of five
lichen-coloured stepping stones, the nearest one largest. No text, no letters,
no numbers, no stock or AI imagery, no copied iconography or trade dress.

Usage: python3 tools/make_icon.py [output_dir]
Writes into output_dir (default: the game folder, the parent of this tools folder):
  icon.png     1024x1024 RGB, opaque, full bleed (the OS applies its own mask)
  icon_bg.png   432x432 RGB, background field only
  icon_fg.png   432x432 RGBA, stepping stones on transparency, inside the central 66%
Each image is drawn at 4x and reduced with LANCZOS so edges are smooth.
"""

import math
import os
import sys

from PIL import Image, ImageDraw

FIELD = (0x3F, 0x52, 0x34)   # deep moss field
STONE = (0xDC, 0xE3, 0x8A)   # lichen stepping stones
SUPER = 4                    # supersampling factor

# Stones from nearest (bottom-left, largest) to farthest (top-right, smallest).
# Positions and radii are fractions of the canvas side.
STONE_COUNT = 5
RADII = [0.082, 0.074, 0.066, 0.058, 0.050]


def stone_centres():
    """Stones on a gentle S-curve rising from bottom-left to top-right."""
    centres = []
    for i in range(STONE_COUNT):
        t = i / (STONE_COUNT - 1)
        x = 0.26 + 0.48 * t - 0.03 * math.sin(math.pi * t)
        y = 0.74 - 0.48 * t - 0.04 * math.sin(math.pi * t)
        centres.append((x, y))
    return centres


def motif_layer(side):
    """Stepping stones on a transparent layer of side x side pixels."""
    big = side * SUPER
    layer = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    for (cx, cy), r in zip(stone_centres(), RADII):
        rx = r * big * 1.04   # a barely wider-than-tall oval reads as a worn stone
        ry = r * big
        x = cx * big
        y = cy * big
        draw.ellipse((x - rx, y - ry, x + rx, y + ry), fill=STONE + (255,))
    return layer.resize((side, side), Image.LANCZOS)


def field_image(side):
    """Solid moss field at side x side, RGB."""
    return Image.new("RGB", (side, side), FIELD)


def compose(side):
    """Full icon: field with the motif composited over it, RGB, opaque."""
    base = field_image(side).convert("RGBA")
    base.alpha_composite(motif_layer(side))
    return base.convert("RGB")


def main():
    default_out = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = sys.argv[1] if len(sys.argv) > 1 else default_out
    os.makedirs(out, exist_ok=True)

    compose(1024).save(os.path.join(out, "icon.png"), "PNG")
    field_image(432).save(os.path.join(out, "icon_bg.png"), "PNG")
    motif_layer(432).save(os.path.join(out, "icon_fg.png"), "PNG")
    print("Wrote icon.png, icon_bg.png and icon_fg.png to %s" % out)


if __name__ == "__main__":
    main()
