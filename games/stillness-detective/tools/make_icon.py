"""Stillness Detective app icon generator.

Original abstract art, no text, no letters, no numbers, no stock or AI imagery,
nothing copied from another app's iconography or trade dress. The motif is a
pale floor-plan square with one amber wave mark inside it, on a night-indigo field.

Usage: python3 tools/make_icon.py [OUT_DIR]   (default: the game folder)
Writes icon.png (1024x1024 RGB, full bleed), icon_bg.png (432x432 RGB) and
icon_fg.png (432x432 RGBA, motif on transparency inside the central 66%).
"""
import math
import os
import sys

from PIL import Image, ImageDraw

BG = (35, 42, 68)          # night indigo field
ROOM = (220, 214, 230)     # pale lavender floor plan
WAVE = (242, 184, 115)     # amber wave mark (the clue colour, #F2B873)
SS = 4                     # supersampling factor for smooth edges
GAME_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def draw_motif(size, with_bg):
    """Return an RGBA image of the motif at `size` px, drawn at SS times and reduced."""
    big = size * SS
    base = (*BG, 255) if with_bg else (0, 0, 0, 0)
    img = Image.new("RGBA", (big, big), base)
    draw = ImageDraw.Draw(img)
    c = big / 2
    half = 0.27 * big          # room half side: about 54% of the canvas
    wall = 0.055 * big         # wall thickness
    draw.rectangle([c - half, c - half, c + half, c + half],
                   outline=(*ROOM, 255), width=round(wall))

    # One bold wave, 1.5 periods, drawn inside the room's inner edge.
    stroke = 0.075 * big
    amp = 0.085 * big
    x0 = c - 0.6 * half
    x1 = c + 0.6 * half
    points = []
    for i in range(801):
        t = i / 800.0
        x = x0 + (x1 - x0) * t
        y = c + amp * math.sin(2.0 * math.pi * 1.5 * t)
        points.append((x, y))
    # Stamp a disc along the path: a wide polyline leaves hairline artifacts at its joints.
    r = stroke / 2.0
    for x, y in points:
        draw.ellipse([x - r, y - r, x + r, y + r], fill=(*WAVE, 255))
    return img.resize((size, size), Image.LANCZOS)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else GAME_DIR
    os.makedirs(out, exist_ok=True)
    icon = draw_motif(1024, with_bg=True).convert("RGB")
    icon.save(os.path.join(out, "icon.png"), "PNG")
    Image.new("RGB", (432, 432), BG).save(os.path.join(out, "icon_bg.png"), "PNG")
    draw_motif(432, with_bg=False).save(os.path.join(out, "icon_fg.png"), "PNG")
    print("wrote icon.png, icon_bg.png, icon_fg.png to", out)


if __name__ == "__main__":
    main()
