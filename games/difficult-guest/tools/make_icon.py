"""Generate the app icon set for The Difficult Guest.

Original abstract art: a cream teacup on a saucer with one terracotta steam curl,
on a deep plum field. No text, no letters, no numbers, no figures, no religious
symbols, no stock or AI imagery, no copied iconography or trade dress.

Usage: python3 tools/make_icon.py [output_folder]
Writes icon.png (1024 RGB, full-bleed), icon_bg.png (432 RGB, background only)
and icon_fg.png (432 RGBA, motif on transparency, inside the central 66% safe zone).
Default output folder is the game folder (the parent of this tools/ folder).
"""
import math
import os
import sys

from PIL import Image, ImageDraw

PLUM = (58, 39, 71)          # #3A2747 field
CREAM = (250, 240, 228)      # cup and saucer
TERRACOTTA = (196, 106, 46)  # steam curl, lifted from #A4561A for contrast on plum
SS = 4                       # supersampling factor
MOTIF_WIDTH = 0.60           # motif width as a fraction of the canvas (60%)
UNIT_W = 600.0               # motif design width in units (x 200..800)
MID_X, MID_Y = 500.0, 470.0  # design-space centre of the motif


def _map(cx, cy, k):
    """Return a function mapping design units to canvas pixels for a centre and scale k."""
    def p(x, y):
        return (cx + (x - MID_X) * k, cy + (y - MID_Y) * k)
    return p


def _box(p, x0, y0, x1, y1):
    return [p(x0, y0), p(x1, y1)]


def draw_motif(d, cx, cy, k):
    """Teacup, saucer, handle and one steam curl, drawn at canvas centre (cx, cy)."""
    p = _map(cx, cy, k)
    d.ellipse(_box(p, 200, 650, 800, 730), fill=CREAM)                 # saucer
    d.ellipse(_box(p, 580, 480, 730, 630), outline=CREAM, width=max(1, round(40 * k)))  # handle ring
    d.rectangle(_box(p, 300, 440, 640, 560), fill=CREAM)               # bowl, upper part
    d.pieslice(_box(p, 300, 440, 640, 680), 0, 180, fill=CREAM)        # bowl, rounded base
    # Steam: two short wisps, each a soft sine under one full wave, rising straight up
    # over the cup's centre (x 470). Round stamps keep the stroke free of joint artifacts.
    r = 14.0 * k
    steps = 240
    for x0, top in ((446.0, 236.0), (494.0, 196.0)):   # left wisp shorter; right taller
        for i in range(steps + 1):
            t = i / steps
            x, y = p(x0 + 16 * math.sin(t * 2 * math.pi * 0.7), 380 - (380 - top) * t)
            d.ellipse([x - r, y - r, x + r, y + r], fill=TERRACOTTA)


def render(size, with_motif, background):
    """Render at SS times the size, then downscale with LANCZOS for smooth edges."""
    big = size * SS
    if background:
        img = Image.new("RGB", (big, big), PLUM)
    else:
        img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    if with_motif:
        k = big * MOTIF_WIDTH / UNIT_W
        draw_motif(ImageDraw.Draw(img), big / 2.0, big / 2.0, k)
    return img.resize((size, size), Image.LANCZOS)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(here)
    os.makedirs(out, exist_ok=True)
    render(1024, True, True).convert("RGB").save(os.path.join(out, "icon.png"))
    render(432, False, True).convert("RGB").save(os.path.join(out, "icon_bg.png"))
    render(432, True, False).convert("RGBA").save(os.path.join(out, "icon_fg.png"))
    print("wrote icon.png, icon_bg.png, icon_fg.png to " + out)


if __name__ == "__main__":
    main()
