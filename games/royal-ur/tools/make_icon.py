"""Draw the icon of Royal Game of Ur: Open Dice (our own drawing, no outside art).

One lapis square of the board, seen close: a shell rosette of eight petals with a carnelian heart,
inside an inlaid shell frame, on the dark table. Writes icon.png, icon_fg.png and icon_bg.png into
the game folder. Run from the repository root: python games/royal-ur/tools/make_icon.py
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parents[1]
SIZE = 1024
SS = 3  # supersampling

TABLE = (23, 19, 27)
LAPIS = (30, 62, 128)
LAPIS_LIGHT = (52, 92, 168)
SHELL = (240, 230, 206)
SHELL_SHADE = (206, 190, 158)
CARNELIAN = (174, 62, 40)
GOLD = (214, 172, 88)


def lapis_tile(side: int) -> Image.Image:
    """A lapis field with the flecks the stone has."""
    img = Image.new("RGB", (side, side), LAPIS)
    draw = ImageDraw.Draw(img)
    rng = random.Random(20)
    for _ in range(int(side * side / 900)):
        x, y = rng.randrange(side), rng.randrange(side)
        r = rng.choice([1, 1, 2, 2, 3]) * SS
        col = rng.choice([LAPIS_LIGHT, LAPIS_LIGHT, (22, 48, 104), (22, 48, 104), GOLD])
        if col == GOLD and rng.random() > 0.25:
            col = LAPIS_LIGHT
        draw.ellipse([x - r, y - r, x + r, y + r], fill=col)
    return img.filter(ImageFilter.GaussianBlur(SS * 0.6))


def petal(cx: float, cy: float, angle: float, inner: float, outer: float, width: float) -> list:
    """One pointed-round petal as a polygon."""
    pts = []
    ux, uy = math.cos(angle), math.sin(angle)
    vx, vy = -uy, ux
    for i in range(0, 41):
        t = i / 40.0
        r = inner + (outer - inner) * t
        w = width * math.sin(math.pi * min(1.0, t * 0.93 + 0.04)) ** 0.75
        pts.append((cx + ux * r + vx * w, cy + uy * r + vy * w))
    for i in range(40, -1, -1):
        t = i / 40.0
        r = inner + (outer - inner) * t
        w = width * math.sin(math.pi * min(1.0, t * 0.93 + 0.04)) ** 0.75
        pts.append((cx + ux * r - vx * w, cy + uy * r - vy * w))
    return pts


def disc(draw: ImageDraw.ImageDraw, cx: float, cy: float, r: float, fill, outline=None, width: int = 0) -> None:
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=fill, outline=outline, width=width)


def emblem(scale: float) -> Image.Image:
    """The framed rosette square on a clear ground, `scale` of the canvas wide."""
    big = SIZE * SS
    side = int(big * scale)
    layer = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    off = (big - side) // 2
    radius = int(side * 0.12)
    mask = Image.new("L", (side, side), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, side - 1, side - 1], radius=radius, fill=255)
    layer.paste(lapis_tile(side), (off, off), mask)
    draw = ImageDraw.Draw(layer)
    # shell frame
    draw.rounded_rectangle([off, off, off + side - 1, off + side - 1], radius=radius, outline=SHELL,
                           width=int(side * 0.035))
    inset = int(side * 0.075)
    draw.rounded_rectangle([off + inset, off + inset, off + side - inset, off + side - inset],
                           radius=int(radius * 0.6), outline=SHELL_SHADE, width=max(2, int(side * 0.008)))
    c = big / 2.0
    # eight petals
    for i in range(8):
        a = -math.pi / 2 + i * math.pi / 4
        draw.polygon(petal(c, c, a, side * 0.075, side * 0.345, side * 0.072), fill=SHELL)
        draw.line(petal(c, c, a, side * 0.075, side * 0.345, side * 0.072) + [petal(c, c, a, side * 0.075, side * 0.345, side * 0.072)[0]],
                  fill=SHELL_SHADE, width=max(2, int(side * 0.007)))
        inner = petal(c, c, a, side * 0.15, side * 0.29, side * 0.022)
        draw.polygon(inner, fill=CARNELIAN if i % 2 == 0 else LAPIS_LIGHT)
    # heart
    disc(draw, c, c, side * 0.105, SHELL)
    disc(draw, c, c, side * 0.078, CARNELIAN)
    disc(draw, c, c, side * 0.030, SHELL)
    # four corner eyes
    for sx in (-1, 1):
        for sy in (-1, 1):
            ex, ey = c + sx * side * 0.325, c + sy * side * 0.325
            disc(draw, ex, ey, side * 0.047, SHELL)
            disc(draw, ex, ey, side * 0.028, CARNELIAN)
            disc(draw, ex, ey, side * 0.011, SHELL)
    return layer


def down(img: Image.Image) -> Image.Image:
    return img.resize((SIZE, SIZE), Image.LANCZOS)


def table_ground() -> Image.Image:
    big = SIZE * SS
    img = Image.new("RGB", (big, big), TABLE)
    glow = Image.new("L", (big, big), 0)
    ImageDraw.Draw(glow).ellipse([big * 0.08, big * 0.04, big * 0.92, big * 0.88], fill=130)
    glow = glow.filter(ImageFilter.GaussianBlur(big * 0.14))
    img.paste(Image.new("RGB", (big, big), (60, 46, 58)), (0, 0), glow)
    return img


def main() -> None:
    bg = table_ground()
    full = bg.convert("RGBA")
    mark = emblem(0.80)
    shadow = Image.new("RGBA", mark.size, (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 150), (0, int(SIZE * SS * 0.018)), mark.split()[3])
    shadow = shadow.filter(ImageFilter.GaussianBlur(SIZE * SS * 0.012))
    full.alpha_composite(shadow)
    full.alpha_composite(mark)
    down(full).convert("RGB").save(HERE / "icon.png", optimize=True)
    down(bg).save(HERE / "icon_bg.png", optimize=True)
    down(emblem(0.62)).save(HERE / "icon_fg.png", optimize=True)
    print("icon.png, icon_bg.png, icon_fg.png written")


if __name__ == "__main__":
    main()
