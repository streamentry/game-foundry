"""Draws Heat Run's original app icon set with Pillow.

Abstract art only: a harbour-navy field, a rotating patrol beacon with a
translucent sweep above a five-bar heat meter (four bars lit). No tile grid,
no text, no characters, no stock or AI imagery. Shapes use PIL primitives
only, drawn at 2x and downsampled for smooth edges.
Usage: python3 tools/make_icon.py [output_dir]   (default: the game folder)
"""
import math
import os
import sys

from PIL import Image, ImageDraw

SIZE = 1024
SS = 2  # supersampling factor for anti-aliased edges
FG_SCALE = 0.72  # adaptive-icon safe zone: motif stays inside the inner 66%

# Colour tokens from games/heat-run/DESIGN.md
NAVY = (29, 42, 56, 255)  # BG #1D2A38
NAVY_DEEP = (20, 30, 41, 255)  # darker end of the harbour gradient
EDGE = (58, 79, 102, 255)  # EDGE #3A4F66, off meter bar and dome base
BRASS = (232, 185, 90, 255)  # BRASS #E8B95A, beacon dome
INK = (245, 236, 219, 255)  # INK #F5ECDB, lamp core
TIER3 = (232, 195, 107, 255)  # Joyride #E8C36B
TIER4 = (240, 164, 90, 255)  # Boost Car #F0A45A
TIER5 = (224, 133, 74, 255)  # Jewel Job #E0854A
TIER7 = (224, 96, 74, 255)  # Vault Heist #E0604A
HEAT_BARS = [TIER3, TIER4, TIER5, TIER7]  # four lit bars, rising warmth


def background(size: int) -> Image.Image:
    img = Image.new("RGBA", (size, size), NAVY)
    draw = ImageDraw.Draw(img)
    for y in range(size):
        t = y / (size - 1)
        row = tuple(round(NAVY[i] * (1 - t) + NAVY_DEEP[i] * t) for i in range(3)) + (255,)
        draw.line([(0, y), (size - 1, y)], fill=row)
    return img


def motif(img: Image.Image, k: float, scale: float) -> Image.Image:
    """Draw beacon and heat meter. Design space is 1024 units; k maps units to pixels."""

    def p(x: float, y: float) -> tuple:
        return (round((512 + (x - 512) * scale) * k), round((512 + (y - 512) * scale) * k))

    def u(v: float) -> int:
        return round(v * scale * k)

    # Translucent halo and two opposed sweep beams from the lamp
    cx, cy = 512, 390
    ox, oy = p(cx, cy)
    overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    glow = ImageDraw.Draw(overlay)
    halo = u(230)
    glow.ellipse([ox - halo, oy - halo, ox + halo, oy + halo], fill=(240, 164, 90, 64))
    for centre in (200.0, -20.0):
        pts = [(ox, oy)]
        for spread in (-7.0, 7.0):
            a = math.radians(centre + spread)
            pts.append((ox + u(360) * math.cos(a), oy + u(360) * math.sin(a)))
        glow.polygon(pts, fill=(248, 190, 110, 150))
    img = Image.alpha_composite(img, overlay)

    draw = ImageDraw.Draw(img)
    # Beacon: brass dome on a dark base, with a cream lamp core
    draw.pieslice([*p(387, 265), *p(637, 515)], 180, 360, fill=BRASS)
    draw.rounded_rectangle([*p(352, 390), *p(672, 420)], radius=u(10), fill=EDGE)
    draw.ellipse([*p(478, 316), *p(546, 384)], fill=INK)

    # Heat meter: five rising bars, four lit, the fifth still cold
    base_y, bar_w, gap = 790, 92, 34
    x0 = 512 - (5 * bar_w + 4 * gap) / 2
    for i in range(5):
        h = 70 + 52 * i
        x = x0 + i * (bar_w + gap)
        fill = HEAT_BARS[i] if i < len(HEAT_BARS) else EDGE
        draw.rounded_rectangle([*p(x, base_y - h), *p(x + bar_w, base_y)], radius=u(18), fill=fill)
    return img


def compose(with_background: bool, scale: float) -> Image.Image:
    canvas = SIZE * SS
    if with_background:
        base = background(canvas)
    else:
        base = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    base = motif(base, canvas / SIZE, scale)
    return base.resize((SIZE, SIZE), Image.LANCZOS)


def full_icon() -> Image.Image:
    return compose(True, 1.0)


def foreground() -> Image.Image:
    return compose(False, FG_SCALE)


def main() -> None:
    here = os.path.dirname(os.path.abspath(__file__))
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(here)
    full_icon().convert("RGB").save(os.path.join(out_dir, "icon.png"))
    background(SIZE).convert("RGB").save(os.path.join(out_dir, "icon_bg.png"))
    foreground().save(os.path.join(out_dir, "icon_fg.png"))
    print("wrote icon.png, icon_bg.png, icon_fg.png to", out_dir)


if __name__ == "__main__":
    main()
