#!/usr/bin/env python3
"""Writes the Long Acre launcher art into the game root (Python 3 + Pillow).

  icon.png     1024 x 1024 square, no transparency
  icon_bg.png  432 x 432 adaptive background (solid)
  icon_fg.png  432 x 432 adaptive foreground, artwork inside the central 66%

Motif: four fields from above. One wheat, one flax, one being closed, one open, with a
single red hedge going in. Drawn with the game's own tokens. No text.
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
GROUND, SOIL, HEDGE, LEAF = "#2C5B34", "#F1ECDA", "#1D4025", "#5C9A60"
INK, WHEAT, WHEAT_MARK = "#22301F", "#E3B04B", "#7A4E0C"
FLAX, FLAX_MARK, RUST = "#86AED2", "#315B85", "#D2512A"
SS = 4


def crop(field: int, wheat: bool) -> Image.Image:
    img = Image.new("RGBA", (field, field), WHEAT if wheat else FLAX)
    d = ImageDraw.Draw(img)
    if wheat:
        for i in range(1, 8):
            k = 2 * field * i // 8
            d.line([(k, 0), (0, k)], fill=WHEAT_MARK, width=max(2, field // 20))
    else:
        r = field * 0.075
        for y in range(3):
            for x in range(3):
                cx, cy = (x + 0.5) * field / 3, (y + 0.5) * field / 3
                d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=FLAX_MARK)
    return img


def hedge(d: ImageDraw.ImageDraw, a, b, w: float, colour: str, leaf: str | None) -> None:
    d.line([a, b], fill=colour, width=int(w))
    dx, dy = (b[0] - a[0]), (b[1] - a[1])
    length = (dx * dx + dy * dy) ** 0.5
    nx, ny = -dy / length, dx / length
    for i in range(6):
        t, s = (i + 0.5) / 6, 1 if i % 2 else -1
        x, y = a[0] + dx * t + nx * s * w * 0.32, a[1] + dy * t + ny * s * w * 0.32
        r = w * 0.44
        d.ellipse([x - r, y - r, x + r, y + r], fill=colour)
        if leaf:
            r = w * 0.16
            d.ellipse([x - r, y - r, x + r, y + r], fill=leaf)


def motif(size: int, span: float, ground: str | None) -> Image.Image:
    w = size * SS
    img = Image.new("RGBA", (w, w), ground or (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    f = int(w * span / 2)
    o = (w - 2 * f) // 2
    pad = int(f * 0.2)
    d.rounded_rectangle([o - pad, o - pad, o + 2 * f + pad, o + 2 * f + pad], radius=pad * 1.6, fill=SOIL)
    img.paste(crop(f, True), (o, o))
    img.paste(crop(f, False), (o + f, o + f))
    p = lambda x, y: (o + x * f, o + y * f)
    t = f * 0.15
    for a, b in [((0, 0), (1, 0)), ((0, 0), (0, 1)), ((1, 0), (1, 1)), ((0, 1), (1, 1)),
                 ((1, 1), (2, 1)), ((2, 1), (2, 2)), ((1, 2), (2, 2)), ((1, 1), (1, 2)), ((1, 0), (2, 0))]:
        hedge(d, p(*a), p(*b), t, HEDGE, LEAF)
    hedge(d, p(2, 0), p(2, 1), t, RUST, None)
    r = f * 0.115
    for y in range(3):
        for x in range(3):
            cx, cy = p(x, y)
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=INK)
    return img.resize((size, size), Image.LANCZOS)


if __name__ == "__main__":
    motif(1024, 0.66, GROUND).convert("RGB").save(ROOT / "icon.png")
    motif(432, 0.44, None).save(ROOT / "icon_fg.png")
    Image.new("RGB", (432, 432), GROUND).save(ROOT / "icon_bg.png")
