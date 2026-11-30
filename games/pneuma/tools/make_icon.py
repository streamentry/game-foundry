#!/usr/bin/env python3
"""Pneuma app icon generator (Pillow only).

Original abstract art: a breath expanding outward from a centre dot. Three
concentric rings on a deep teal field, with a kraft-coloured dot at the centre.
No text, no letters, no numbers, no stock or AI imagery, no copied iconography
or trade dress.

Usage: python3 tools/make_icon.py [OUT_DIR]   (default: the game folder)

Writes into OUT_DIR:
  icon.png     1024x1024 RGB, full-bleed field (the OS applies the mask)
  icon_bg.png  432x432 RGB, field only (adaptive background)
  icon_fg.png  432x432 RGBA, motif on transparency inside the 66% safe zone
"""
import os
import sys

from PIL import Image, ImageDraw

SS = 4  # supersampling factor; the final image is downscaled with LANCZOS

FIELD = (22, 60, 64)        # #163c40 deep teal
DOT = (201, 185, 143)       # #c9b98f kraft
# (centre radius, stroke width, colour), all as fractions of the canvas edge.
# Stroke widths shrink outward; colours lighten inward and fade outward.
DOT_RADIUS = 0.07
RINGS = [
    (0.130, 0.070, (221, 237, 238)),   # inner ring, mist white
    (0.225, 0.060, (156, 198, 194)),   # middle ring, light teal
    (0.305, 0.045, (111, 169, 166)),   # outer ring, soft teal
]


def _scaled(value: float, edge: int) -> int:
    return round(value * edge)


def _motif(edge: int) -> Image.Image:
    """Draw the motif at edge x edge pixels on transparency, supersampled."""
    big = edge * SS
    layer = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    cx = cy = big / 2
    dot = _scaled(DOT_RADIUS, big)
    draw.ellipse([cx - dot, cy - dot, cx + dot, cy + dot], fill=DOT + (255,))
    for centre, stroke, colour in RINGS:
        outer = _scaled(centre + stroke / 2, big)
        draw.ellipse([cx - outer, cy - outer, cx + outer, cy + outer],
                     outline=colour + (255,), width=_scaled(stroke, big))
    return layer.resize((edge, edge), Image.LANCZOS)


def _field(edge: int) -> Image.Image:
    return Image.new("RGB", (edge, edge), FIELD)


def main() -> None:
    here = os.path.dirname(os.path.abspath(__file__))
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(here)
    os.makedirs(out_dir, exist_ok=True)

    motif_1024 = _motif(1024)
    icon = _field(1024)
    icon.paste(motif_1024, (0, 0), motif_1024)
    icon.save(os.path.join(out_dir, "icon.png"), "PNG")

    _field(432).save(os.path.join(out_dir, "icon_bg.png"), "PNG")

    _motif(432).save(os.path.join(out_dir, "icon_fg.png"), "PNG")
    print("wrote icon.png, icon_bg.png, icon_fg.png to " + out_dir)


if __name__ == "__main__":
    main()
