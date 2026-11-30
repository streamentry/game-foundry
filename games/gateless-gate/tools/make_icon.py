"""Generate the Gateless Gate app icon set with Pillow.

Original abstract art: a plain open gateway (two thick posts and one thick lintel)
in pale sage on a deep forest field, with a gold rectangle of light in the opening.
No text, no letters, no numbers, no religious symbols, no stock or AI imagery,
and no copied iconography or trade dress.

Usage: python3 tools/make_icon.py [output_dir]
Writes into output_dir (default: the game folder, the parent of this tools folder):
  icon.png     1024 x 1024 RGB, full bleed (the OS masks the corners)
  icon_bg.png   432 x  432 RGB, background field only
  icon_fg.png   432 x  432 RGBA, motif on transparency, inside the central 66% zone
"""

import os
import sys

from PIL import Image, ImageDraw

FOREST = (30, 58, 51)        # deep forest field
SAGE = (225, 232, 220)       # pale sage motif (matches PAPER)
GOLD = (233, 196, 106)       # GATE_OPEN, the signature light
SUPERSAMPLE = 4              # draw at 4x, then downscale with LANCZOS

MOTIF_SHARE = 0.60           # motif box is 60% of the canvas width and height
LINTEL_SHARE = 0.16          # lintel thickness, relative to the motif box
POST_SHARE = 0.20            # post thickness, relative to the motif box


def motif_rects(size):
    """Return (lintel, left_post, right_post, light) rectangles as (x0, y0, x1, y1)."""
    box = size * MOTIF_SHARE
    x0 = (size - box) / 2.0
    y0 = (size - box) / 2.0
    x1 = x0 + box
    y1 = y0 + box
    lintel_h = box * LINTEL_SHARE
    post_w = box * POST_SHARE
    lintel = (x0, y0, x1, y0 + lintel_h)
    left = (x0, y0, x0 + post_w, y1)
    right = (x1 - post_w, y0, x1, y1)
    light = (x0 + post_w, y0 + lintel_h, x1 - post_w, y1)
    return lintel, left, right, light


def draw_motif(draw, size, sage=SAGE, gold=GOLD):
    lintel, left, right, light = motif_rects(size)
    draw.rectangle(light, fill=gold)
    for rect in (lintel, left, right):
        draw.rectangle(rect, fill=sage)


def render(size, with_field, transparent_motif_only=False):
    """Render at SUPERSAMPLE times the size, then downscale to size."""
    big = size * SUPERSAMPLE
    if transparent_motif_only:
        canvas = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    else:
        canvas = Image.new("RGBA", (big, big), FOREST + (255,))
    draw = ImageDraw.Draw(canvas)
    if with_field:
        draw_motif(draw, big)
    out = canvas.resize((size, size), Image.LANCZOS)
    return out


def main():
    game_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out_dir = sys.argv[1] if len(sys.argv) > 1 else game_dir
    os.makedirs(out_dir, exist_ok=True)

    icon = render(1024, with_field=True).convert("RGB")
    icon.save(os.path.join(out_dir, "icon.png"))

    bg = Image.new("RGB", (432, 432), FOREST)
    bg.save(os.path.join(out_dir, "icon_bg.png"))

    fg = render(432, with_field=True, transparent_motif_only=True)
    fg.save(os.path.join(out_dir, "icon_fg.png"))


if __name__ == "__main__":
    main()
