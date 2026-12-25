#!/usr/bin/env python3
"""Writes the Millpond launcher art into the game root (Python 3 + Pillow).

  icon.png     1024 x 1024 square, no transparency
  icon_bg.png  432 x 432 adaptive background (solid)
  icon_fg.png  432 x 432 adaptive foreground, artwork inside the central 66%

Motif: the slate from above. Three chalk squares, a closed mill of three pale banded pebbles
shining wet along the top, and dark ringed pebbles around it. Drawn with the game's own
tokens (scripts/palette.gd). No text. Original art; nothing is traced or copied.
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
WATER, SLATE, EDGE, VEIN = "#17323B", "#32434C", "#14202A", "#3D5059"
CHALK, WET = "#EEF3F1", "#8ADAE8"
LIME, LIME_MARK, BASALT, BASALT_MARK = "#E9E3D2", "#665D4B", "#0F161A", "#C9D4D8"
SS = 4
SPOTS = [(-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0)]
PALE = [0, 1, 2, 13, 20]
DARK = [4, 9, 15, 22]


def motif(size: int, span: float, ground: str | None) -> Image.Image:
    w = size * SS
    img = Image.new("RGBA", (w, w), ground or (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    u = w * span / 6.0
    c = w / 2.0

    def at(p: int) -> tuple[float, float]:
        half = 3 - p // 8
        x, y = SPOTS[p % 8]
        return c + x * half * u, c + y * half * u

    pad = u * 0.75
    lo, hi = c - 3 * u - pad, c + 3 * u + pad
    d.rounded_rectangle([lo, lo + u * 0.12, hi, hi + u * 0.12], radius=u * 0.6, fill=EDGE)
    d.rounded_rectangle([lo, lo, hi, hi], radius=u * 0.6, fill=SLATE)
    for y, x0, x1 in [(0.16, 0.1, 0.42), (0.37, 0.5, 0.9), (0.63, 0.08, 0.3), (0.86, 0.45, 0.8)]:
        d.line([(lo + (hi - lo) * x0, lo + (hi - lo) * y), (lo + (hi - lo) * x1, lo + (hi - lo) * y + u * 0.05)], fill=VEIN, width=int(u * 0.035))
    line = int(u * 0.085)
    for ring in range(3):
        half = (3 - ring) * u
        d.rectangle([c - half, c - half, c + half, c + half], outline=CHALK, width=line)
    for spot in (1, 3, 5, 7):
        d.line([at(spot), at(16 + spot)], fill=CHALK, width=line)
    glow = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    g.line([at(0), at(2)], fill=(138, 218, 232, 110), width=int(u * 0.5))
    img.alpha_composite(glow)
    d = ImageDraw.Draw(img)
    d.line([at(0), at(2)], fill=WET, width=int(u * 0.12))
    r = u * 0.4
    for p in PALE + DARK:
        x, y = at(p)
        pale = p in PALE
        rx, ry = (r, r * 0.92) if pale else (r * 0.93, r)
        d.ellipse([x - rx, y - ry + r * 0.2, x + rx, y + ry + r * 0.2], fill=(0, 0, 0, 90))
        d.ellipse([x - rx, y - ry, x + rx, y + ry], fill=LIME if pale else BASALT, outline=LIME_MARK if pale else BASALT_MARK, width=int(u * 0.03))
        if pale:
            d.line([(x - r * 0.7, y + r * 0.34), (x + r * 0.7, y - r * 0.2)], fill=LIME_MARK, width=int(r * 0.18))
        else:
            d.ellipse([x - r * 0.5, y - r * 0.5, x + r * 0.5, y + r * 0.5], outline=BASALT_MARK, width=int(r * 0.16))
    return img.resize((size, size), Image.LANCZOS)


if __name__ == "__main__":
    motif(1024, 0.64, WATER).convert("RGB").save(ROOT / "icon.png")
    motif(432, 0.42, None).save(ROOT / "icon_fg.png")
    Image.new("RGB", (432, 432), WATER).save(ROOT / "icon_bg.png")
