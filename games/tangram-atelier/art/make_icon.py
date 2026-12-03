"""Writes Tangram Atelier launcher art into the game root.

  icon.png     1024 x 1024  indigo field, cream card, ink tangram square, one washi triangle lifting off
  icon_bg.png   432 x  432  adaptive background layer (solid indigo)
  icon_fg.png   432 x  432  adaptive foreground layer (the tangram alone, inside the 264 px safe circle)

Original geometric art, no text. Uses the seven placements of the "Square" figure from
scripts/figures.gd and the same vertex rule as scripts/rules.gd (45-degree turns about the centroid).
Run with: python3 art/make_icon.py   (Pillow only; no network).
"""

import math
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

INDIGO = (35, 38, 74, 255)
CREAM = (243, 238, 226, 255)
NIGHT = (17, 19, 43, 255)
PERSIMMON = (194, 103, 74, 255)

CANON = {
    "LT": [(0, 0), (4, 0), (2, 2)],
    "MT": [(0, 0), (2, 0), (0, 2)],
    "ST": [(0, 0), (2, 0), (1, 1)],
    "SQ": [(1, 0), (2, 1), (1, 2), (0, 1)],
    "PG": [(0, 0), (2, 0), (3, 1), (1, 1)],
}

# (type, rot, flip, x, y) for the seven pieces of the "Square" figure. Index 2 is the small triangle that lifts off.
SQUARE = [
    ("LT", 0, False, 2.0, 0.666667),
    ("LT", 6, False, 0.666667, 2.0),
    ("ST", 2, False, 3.666667, 1.0),
    ("SQ", 0, False, 3.0, 2.0),
    ("ST", 4, False, 2.0, 2.666667),
    ("MT", 4, False, 3.333333, 3.333333),
    ("PG", 0, True, 1.5, 3.5),
]
LIFT_INDEX = 2


def verts(piece):
    t, rot, flip, x, y = piece
    base = CANON[t]
    cx = sum(p[0] for p in base) / len(base)
    cy = sum(p[1] for p in base) / len(base)
    a = rot * math.pi / 4.0
    c, s = math.cos(a), math.sin(a)
    out = []
    for px, py in base:
        dx, dy = px - cx, py - cy
        if flip:
            dx = -dx
        out.append((x + dx * c - dy * s, y + dx * s + dy * c))
    return out


def fit(pieces, target, cx, cy):
    """Maps figure units to pixels so the union's larger side spans `target`, centred on (cx, cy)."""
    pts = [p for piece in pieces for p in verts(piece)]
    lo_x = min(p[0] for p in pts)
    hi_x = max(p[0] for p in pts)
    lo_y = min(p[1] for p in pts)
    hi_y = max(p[1] for p in pts)
    k = target / max(hi_x - lo_x, hi_y - lo_y)
    mid_x = (lo_x + hi_x) / 2.0
    mid_y = (lo_y + hi_y) / 2.0

    def to_px(p):
        return (cx + (p[0] - mid_x) * k, cy + (p[1] - mid_y) * k)

    return to_px, k


def draw_tangram(draw, to_px, k, gap):
    for i, piece in enumerate(SQUARE):
        pts = [to_px(p) for p in verts(piece)]
        if i == LIFT_INDEX:
            pts = [(x + 0.6 * k, y - 0.9 * k) for x, y in pts]
            fill = PERSIMMON
        else:
            fill = NIGHT
        draw.polygon(pts, fill=fill, outline=CREAM, width=gap)


def render(side, card, scale=2):
    big = side * scale
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    if card:
        draw.rectangle([0, 0, big, big], fill=INDIGO)
        margin = int(big * 0.2)
        draw.rounded_rectangle([margin, margin, big - margin, big - margin],
                               radius=int(big * 0.09), fill=CREAM)
        target = big * 0.46
    else:
        target = big * 0.40
    to_px, k = fit(SQUARE, target, big / 2.0, big / 2.0)
    draw_tangram(draw, to_px, k, gap=max(2, int(big * 0.006)))
    return img.resize((side, side), Image.LANCZOS)


def main():
    render(1024, card=True).convert("RGB").save(os.path.join(ROOT, "icon.png"))  # stores reject alpha
    background = Image.new("RGBA", (432, 432), INDIGO)
    background.save(os.path.join(ROOT, "icon_bg.png"))
    render(432, card=False).save(os.path.join(ROOT, "icon_fg.png"))
    print("wrote icon.png 1024x1024, icon_bg.png 432x432, icon_fg.png 432x432 in", ROOT)


if __name__ == "__main__":
    main()
