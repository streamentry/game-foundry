#!/usr/bin/env python3
"""Writes the Reversi Table launcher art into the game root (Python 3 + Pillow).

  icon.png     1024 x 1024, full-bleed square, no transparency (walnut ground)
  icon_bg.png  432 x 432, solid walnut adaptive background layer
  icon_fg.png  432 x 432, transparent adaptive foreground (artwork inside the central 66%)

Motif (DESIGN.md, Icon direction): a celadon rounded square with faint grid lines, one disc
half bone and half ink as if mid-flip (the ink half squashed), a soft shadow and a small
LAMP corner tick on the square's top-right corner. Geometric, no text.
Supersampled 4x for clean edges. Run from anywhere: python3 art/make_icon.py
"""
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

WALNUT = (0x2E, 0x24, 0x20, 255)
CELADON = (0x35, 0x69, 0x5A, 255)
FELT_LINE = (0x23, 0x4A, 0x3F, 255)
BONE = (0xF3, 0xEE, 0xE2, 255)
INK = (0x16, 0x18, 0x1D, 255)
LAMP = (0xF5, 0xD3, 0x6B, 255)
SHADOW = (0x00, 0x00, 0x00, 110)
SUPERSAMPLE = 4
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def _motif(size, side_frac, ground):
    """Return an RGBA image of `size` px. `side_frac` is the celadon square's side as a fraction."""
    w = size * SUPERSAMPLE
    base = Image.new("RGBA", (w, w), WALNUT if ground else (0, 0, 0, 0))

    side = side_frac * w
    x0 = (w - side) / 2.0
    y0 = x0
    x1 = x0 + side
    y1 = y0 + side
    radius = 0.16 * side

    # Celadon rounded square, with faint grid lines clipped to its shape.
    mask = Image.new("L", (w, w), 0)
    ImageDraw.Draw(mask).rounded_rectangle([x0, y0, x1, y1], radius=radius, fill=255)
    tile = Image.new("RGBA", (w, w), CELADON)
    grid = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grid)
    line_w = max(2, int(0.006 * side))
    for k in range(1, 8):
        t = x0 + side * k / 8.0
        gd.line([(t, y0), (t, y1)], fill=FELT_LINE, width=line_w)
        gd.line([(x0, t), (x1, t)], fill=FELT_LINE, width=line_w)
    grid.putalpha(ImageChops.multiply(grid.split()[3], mask))
    tile.putalpha(mask)
    base.alpha_composite(tile)
    base.alpha_composite(grid)

    # Disc mid-flip: bone left half, ink right half squashed to 62% width.
    r = 0.30 * side
    rx = 0.62 * r
    # Centre the silhouette (bone half-circle plus squashed ink half), not the circle.
    cx = w / 2.0 + (r - rx) / 2.0
    cy = w / 2.0

    shadow = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    off = 0.10 * r
    ImageDraw.Draw(shadow).ellipse(
        [cx - r + 0.05 * r, cy - r + off, cx + r + 0.05 * r, cy + r + off], fill=SHADOW
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(0.07 * r))
    base.alpha_composite(shadow)

    disc = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    dd = ImageDraw.Draw(disc)
    dd.pieslice([cx - r, cy - r, cx + r, cy + r], 90, 270, fill=BONE)
    dd.pieslice([cx - rx, cy - r, cx + rx, cy + r], -90, 90, fill=INK)
    rim = max(2, int(0.035 * r))
    dd.arc([cx - rx, cy - r, cx + rx, cy + r], -90, 90, fill=BONE, width=rim)
    base.alpha_composite(disc)

    # LAMP corner tick on the square's top-right corner (an inset L bracket).
    inset = 0.07 * side
    arm = 0.09 * side
    tw = max(2, int(0.022 * side))
    tick = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    td = ImageDraw.Draw(tick)
    corner_x = x1 - inset
    corner_y = y0 + inset
    td.line([(corner_x - arm, corner_y), (corner_x, corner_y), (corner_x, corner_y + arm)],
            fill=LAMP, width=tw, joint="curve")
    for ex, ey in [(corner_x - arm, corner_y), (corner_x, corner_y + arm)]:
        td.ellipse([ex - tw / 2, ey - tw / 2, ex + tw / 2, ey + tw / 2], fill=LAMP)
    base.alpha_composite(tick)
    return base


def _save(img, path, size, rgb):
    out = img.resize((size, size), Image.LANCZOS)
    if rgb:
        out = out.convert("RGB")
    out.save(path)


def main():
    _save(_motif(1024, 0.78, ground=True), os.path.join(ROOT, "icon.png"), 1024, rgb=True)
    Image.new("RGB", (432, 432), WALNUT[:3]).save(os.path.join(ROOT, "icon_bg.png"))
    _save(_motif(432, 0.60, ground=False), os.path.join(ROOT, "icon_fg.png"), 432, rgb=False)
    print("wrote icon.png, icon_bg.png, icon_fg.png in", ROOT)


if __name__ == "__main__":
    main()
