"""Draw the Spare Buttons icon: three sewing buttons on denim with a red thread through them.

Writes icon.png (1024, opaque, for the stores), icon_bg.png and icon_fg.png (432, Android
adaptive) and icon_mono.png (432, one color). Deterministic; needs Pillow.
  python tools/make_icons.py
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

GAME = Path(__file__).resolve().parents[1]
K = 4  # drawn large, then reduced, for smooth edges
CLOTH = (30, 52, 80)
CHALK = (247, 243, 232)
THREAD = (196, 66, 60)
CORAL = (213, 84, 74)
COBALT = (47, 99, 176)
MUSTARD = (227, 172, 34)


def darker(c, f):
    return tuple(int(v * f) for v in c)


def lighter(c, f):
    return tuple(int(v + (255 - v) * f) for v in c)


def cloth(size: int) -> Image.Image:
    img = Image.new("RGB", (size, size), CLOTH)
    d = ImageDraw.Draw(img)
    rng = random.Random(7)
    step = max(4, size // 96)
    for x in range(-size, size * 2, step):
        shade = rng.randint(-9, 12)
        d.line([(x, 0), (x + size, size)], fill=tuple(max(0, min(255, v + shade)) for v in CLOTH), width=step // 2)
    glow = Image.new("L", (size, size), 0)
    ImageDraw.Draw(glow).ellipse([size * 0.08, size * 0.02, size * 0.92, size * 0.86], fill=60)
    glow = glow.filter(ImageFilter.GaussianBlur(size * 0.16))
    return Image.composite(Image.new("RGB", (size, size), lighter(CLOTH, 0.22)), img, glow)


def outline(kind: str, cx: float, cy: float, r: float, turn: float):
    pts = []
    if kind == "round":
        pts = [(math.cos(a) * r, math.sin(a) * r) for a in (i * math.tau / 120 for i in range(120))]
    elif kind == "square":
        h, c = r * 0.86, r * 0.28
        for (px, py), a0 in (((h - c, -h + c), -math.pi / 2), ((h - c, h - c), 0), ((-h + c, h - c), math.pi / 2), ((-h + c, -h + c), math.pi)):
            for i in range(12):
                a = a0 + math.pi / 2 * i / 11
                pts.append((px + math.cos(a) * c, py + math.sin(a) * c))
    else:
        pts = [(math.cos(a) * r * 1.02, math.sin(a) * r * 1.02) for a in (i * math.tau / 6 for i in range(6))]
    co, si = math.cos(turn), math.sin(turn)
    return [(cx + x * co - y * si, cy + x * si + y * co) for x, y in pts]


def holes(kind: str, cx: float, cy: float, r: float, turn: float):
    d = r * 0.22
    local = [(-d, -d), (d, -d), (-d, d), (d, d)] if kind != "hex" else [(0, -d * 1.15), (d, d * 0.65), (-d, d * 0.65)]
    co, si = math.cos(turn), math.sin(turn)
    return [(cx + x * co - y * si, cy + x * si + y * co) for x, y in local]


def button(img: Image.Image, kind: str, color, cx: float, cy: float, r: float, turn: float = 0.0) -> None:
    shadow = Image.new("L", img.size, 0)
    ImageDraw.Draw(shadow).polygon(outline(kind, cx + r * 0.1, cy + r * 0.18, r, turn), fill=120)
    shadow = shadow.filter(ImageFilter.GaussianBlur(r * 0.09))
    img.paste((0, 0, 0, 255), (0, 0), shadow)
    d = ImageDraw.Draw(img)
    d.polygon(outline(kind, cx, cy, r, turn), fill=color + (255,))
    d.line(outline(kind, cx, cy, r, turn) + outline(kind, cx, cy, r, turn)[:2], fill=darker(color, 0.55) + (255,), width=int(r * 0.07), joint="curve")
    rim = outline(kind, cx, cy, r * 0.68, turn)
    d.line(rim + rim[:2], fill=lighter(color, 0.38) + (255,), width=int(r * 0.085), joint="curve")
    spots = holes(kind, cx, cy, r, turn)
    for x, y in spots:
        h = r * 0.12
        d.ellipse([x - h, y - h, x + h, y + h], fill=darker(color, 0.35) + (255,))
    w = int(r * 0.095)
    pairs = [(0, 3), (1, 2)] if len(spots) == 4 else [(0, 1), (1, 2), (2, 0)]
    for a, b in pairs:
        d.line([spots[a], spots[b]], fill=CHALK + (255,), width=w)
        for p in (spots[a], spots[b]):
            d.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=CHALK + (255,))


def stitches(img: Image.Image, a, b, width: float) -> None:
    d = ImageDraw.Draw(img)
    length = math.dist(a, b)
    dash, gap = width * 3.2, width * 1.9
    at = 0.0
    while at < length:
        end = min(at + dash, length)
        p = (a[0] + (b[0] - a[0]) * at / length, a[1] + (b[1] - a[1]) * at / length)
        q = (a[0] + (b[0] - a[0]) * end / length, a[1] + (b[1] - a[1]) * end / length)
        d.line([p, q], fill=THREAD + (255,), width=int(width))
        for x, y in (p, q):
            d.ellipse([x - width / 2, y - width / 2, x + width / 2, y + width / 2], fill=THREAD + (255,))
        at += dash + gap


def art(size: int, scale: float = 1.0) -> Image.Image:
    """The three buttons and the thread on a clear background, scaled about the middle."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    mid = size / 2

    def at(x, y):
        return (mid + (x - 0.5) * size * scale, mid + (y - 0.5) * size * scale)

    stitches(img, at(0.05, 0.86), at(0.95, 0.14), size * 0.022 * scale)
    button(img, "hex", MUSTARD, *at(0.745, 0.285), size * 0.165 * scale, 0.2)
    button(img, "square", COBALT, *at(0.25, 0.70), size * 0.175 * scale, -0.22)
    button(img, "round", CORAL, *at(0.50, 0.495), size * 0.255 * scale)
    return img


def mono(size: int) -> Image.Image:
    img = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(img)
    mid = size / 2
    for kind, x, y, r, turn in (("hex", 0.66, 0.34, 0.10, 0.2), ("square", 0.35, 0.65, 0.105, -0.22), ("round", 0.50, 0.50, 0.165, 0.0)):
        cx, cy = mid + (x - 0.5) * size, mid + (y - 0.5) * size
        d.polygon(outline(kind, cx, cy, size * r * 1.14, turn), fill=0)
        d.polygon(outline(kind, cx, cy, size * r, turn), fill=255)
        for hx, hy in holes(kind, cx, cy, size * r, turn):
            h = size * r * 0.14
            d.ellipse([hx - h, hy - h, hx + h, hy + h], fill=0)
    return img


def main() -> None:
    big = 1024 * K
    icon = cloth(big).convert("RGBA")
    icon.alpha_composite(art(big))
    icon.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(GAME / "icon.png")
    small = 432 * K
    cloth(small).resize((432, 432), Image.LANCZOS).save(GAME / "icon_bg.png")
    art(small, 0.72).resize((432, 432), Image.LANCZOS).save(GAME / "icon_fg.png")
    # Only the alpha is resampled: resampling white with alpha would darken the clear pixels.
    white = Image.new("RGBA", (432, 432), (255, 255, 255, 255))
    white.putalpha(mono(small).resize((432, 432), Image.LANCZOS))
    white.save(GAME / "icon_mono.png")
    print("wrote icon.png, icon_bg.png, icon_fg.png, icon_mono.png")


if __name__ == "__main__":
    main()
