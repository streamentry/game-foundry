"""Writes The Second Arrow app icon set from abstract geometry.

Original abstract art, drawn in code for this game only: no text, no letters,
no numbers, no stock or AI imagery, no copied iconography or trade dress.
Motif: one solid cream arrow lands on the apex of a sage ridge line; a second
arrow, the one not taken, is the same shape drawn as an outline that glances
off up and to the right. The group is centred and fills about 60% of the canvas.

Usage: python3 make_icon.py [OUT_DIR]   (default: the game folder)
Writes icon.png (1024x1024 RGB, opaque), icon_bg.png (432x432 RGB) and
icon_fg.png (432x432 RGBA, motif inside the central 66% safe zone).
"""
import os
import sys

from PIL import Image, ImageDraw

BG = (31, 42, 46)        # #1F2A2E, the game background
INK = (244, 241, 232)    # #F4F1E8, cream
SAGE = (143, 184, 168)   # #8FB8A8, the ridge
GHOST_INK = INK + (200,)     # outline arrow, cream at about 80%
STROKE = 0.034           # ridge and outline stroke weight, in canvas units
GAME_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def bezier(t, p0, c, p2):
    u = 1.0 - t
    return (u * u * p0[0] + 2 * u * t * c[0] + t * t * p2[0],
            u * u * p0[1] + 2 * u * t * c[1] + t * t * p2[1])


# Ridge: a shallow arc whose apex sits at the centre, (0.5, 0.56).
RIDGE = ((0.20, 0.68), (0.50, 0.44), (0.80, 0.68))
APEX = bezier(0.5, *RIDGE)


def arrow_polygon(tail, tip, shaft_half, head_half, head_len):
    """One closed polygon: shaft and head share the same axis, so the head is centred."""
    dx, dy = tip[0] - tail[0], tip[1] - tail[1]
    norm = (dx * dx + dy * dy) ** 0.5
    ux, uy = dx / norm, dy / norm
    nx, ny = -uy, ux
    bx, by = tip[0] - ux * head_len, tip[1] - uy * head_len
    return [
        (tail[0] + nx * shaft_half, tail[1] + ny * shaft_half),
        (bx + nx * shaft_half, by + ny * shaft_half),
        (bx + nx * head_half, by + ny * head_half),
        tip,
        (bx - nx * head_half, by - ny * head_half),
        (bx - nx * shaft_half, by - ny * shaft_half),
        (tail[0] - nx * shaft_half, tail[1] - ny * shaft_half),
    ]


SOLID = arrow_polygon((0.200, 0.318), APEX, 0.040, 0.112, 0.19)
GHOST_ARROW = arrow_polygon((0.555, 0.505), (0.800, 0.355), 0.040, 0.105, 0.15)


def stroke(draw, pts, width, fill):
    """Round-capped, round-joined stroke: a segment per edge plus a dot per vertex."""
    r = width / 2.0
    for a, b in zip(pts, pts[1:]):
        draw.line([a, b], fill=fill, width=max(1, round(width)))
    for x, y in pts:
        draw.ellipse([x - r, y - r, x + r, y + r], fill=fill)


def draw_motif(layer, size, ss):
    """Draws the motif on an RGBA layer of size*ss pixels per side."""
    draw = ImageDraw.Draw(layer)
    s = size * ss

    def P(p):
        return (p[0] * s, p[1] * s)

    ridge = [P(bezier(i / 120.0, *RIDGE)) for i in range(121)]
    stroke(draw, ridge, STROKE * s, SAGE + (255,))
    draw.polygon([P(p) for p in SOLID], fill=INK + (255,))
    outline = [P(p) for p in GHOST_ARROW]
    stroke(draw, outline + [outline[0]], STROKE * s, GHOST_INK)


def render_layer(size, ss):
    layer = Image.new("RGBA", (size * ss, size * ss), (0, 0, 0, 0))
    draw_motif(layer, size, ss)
    return layer.resize((size, size), Image.LANCZOS)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else GAME_DIR
    os.makedirs(out, exist_ok=True)
    render_layer(432, 4).save(os.path.join(out, "icon_fg.png"))
    Image.new("RGB", (432, 432), BG).save(os.path.join(out, "icon_bg.png"))
    full = Image.new("RGBA", (1024, 1024), BG + (255,))
    full.alpha_composite(render_layer(1024, 2))
    full.convert("RGB").save(os.path.join(out, "icon.png"))


if __name__ == "__main__":
    main()
