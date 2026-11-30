"""Draws the Made by Hand app icon with PIL. Original art: a hand-drawn pencil
stroke that crosses out a fake tile. Outputs icon.png (1024 full square, iOS
masks corners itself), icon_bg.png (solid paper) and icon_fg.png (transparent
artwork inside the Android safe zone). Run: python3 tools/make_icon.py
from the project folder."""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
PAPER = (245, 240, 230, 255)
TILE = (255, 253, 247, 255)
INK = (35, 33, 29, 255)
OUTLINE = (107, 94, 79, 255)
PENCIL = (242, 193, 78, 255)
PENCIL_END = (214, 160, 58, 255)
ERASER = (231, 170, 160, 255)
GRAPHITE = (35, 33, 29, 255)
SLOP = (228, 241, 204, 255)
OUT = Path(__file__).resolve().parent.parent


def wobble_line(draw, points, color, width, seed):
    rng = random.Random(seed)
    jagged = []
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        steps = 24
        for s in range(steps):
            t = s / steps
            x = x0 + (x1 - x0) * t + rng.uniform(-2.5, 2.5)
            y = y0 + (y1 - y0) * t + rng.uniform(-2.5, 2.5)
            jagged.append((x, y))
    jagged.append(points[-1])
    draw.line(jagged, fill=color, width=width, joint="curve")


def pencil(draw, cx, cy, length, angle_deg, body_w):
    a = math.radians(angle_deg)
    ux, uy = math.cos(a), math.sin(a)
    px, py = -uy, ux
    half = body_w / 2
    tip_len = body_w * 0.9
    end_len = body_w * 0.5
    x0, y0 = cx - ux * length / 2, cy - uy * length / 2
    x1, y1 = cx + ux * length / 2, cy + uy * length / 2

    def pt(base_x, base_y, offset):
        return (base_x + px * offset, base_y + py * offset)

    body_end_x = x1 - ux * (end_len + tip_len * 0.6)
    body_end_y = y1 - uy * (end_len + tip_len * 0.6)
    eraser_x = x0 + ux * end_len
    eraser_y = y0 + uy * end_len
    draw.polygon([pt(x0, y0, -half), pt(body_end_x, body_end_y, -half),
                  pt(body_end_x, body_end_y, half), pt(x0, y0, half)], fill=PENCIL)
    draw.polygon([pt(x0, y0, -half), pt(eraser_x, eraser_y, -half),
                  pt(eraser_x, eraser_y, half), pt(x0, y0, half)], fill=ERASER)
    draw.polygon([pt(body_end_x, body_end_y, -half), pt(body_end_x, body_end_y, half),
                  pt(x1 - ux * end_len, y1 - uy * end_len, half * 0.6),
                  pt(x1 - ux * end_len, y1 - uy * end_len, -half * 0.6)], fill=PENCIL_END)
    draw.polygon([pt(body_end_x, body_end_y, -half), pt(body_end_x, body_end_y, half),
                  pt(x1, y1, 0)], fill=(230, 210, 170, 255))
    draw.polygon([pt(x1 - ux * (tip_len * 0.35), y1 - uy * (tip_len * 0.35), -body_w * 0.12),
                  pt(x1 - ux * (tip_len * 0.35), y1 - uy * (tip_len * 0.35), body_w * 0.12),
                  pt(x1, y1, 0)], fill=GRAPHITE)
    draw.line([pt(body_end_x, body_end_y, -half), pt(x0, y0, -half)], fill=OUTLINE, width=4)
    draw.line([pt(body_end_x, body_end_y, half), pt(x0, y0, half)], fill=OUTLINE, width=4)


def artwork(draw, scale=1.0, offset=(0, 0)):
    ox, oy = offset

    def p(x, y):
        return (ox + x * scale, oy + y * scale)

    tile_box = [p(250, 300), p(620, 670)]
    draw.rounded_rectangle([tile_box[0], tile_box[1]], radius=int(48 * scale), fill=TILE,
                           outline=OUTLINE, width=max(2, int(8 * scale)))
    draw.rounded_rectangle([p(300, 350), p(570, 620)], radius=int(20 * scale), fill=SLOP)
    wobble_line(draw, [p(370, 470), p(470, 420), p(560, 500)], INK,
                max(3, int(22 * scale)), seed=3)
    wobble_line(draw, [p(330, 540), p(420, 575), p(530, 540)], INK,
                max(3, int(16 * scale)), seed=9)
    cross_w = max(4, int(26 * scale))
    wobble_line(draw, [p(210, 760), p(810, 240)], (190, 60, 50, 255), cross_w, seed=21)
    pencil(draw, ox + 690 * scale, oy + 330 * scale, 520 * scale, -38, 150 * scale)


def main():
    icon = Image.new("RGBA", (SIZE, SIZE), PAPER)
    draw = ImageDraw.Draw(icon)
    artwork(draw)
    icon.convert("RGB").save(OUT / "icon.png", optimize=True)

    background = Image.new("RGBA", (SIZE, SIZE), PAPER)
    background.convert("RGB").save(OUT / "icon_bg.png", optimize=True)

    foreground = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    fg_draw = ImageDraw.Draw(foreground)
    # Android adaptive foreground: art sits inside the central 66 percent.
    artwork(fg_draw, scale=0.66, offset=(SIZE * 0.17, SIZE * 0.17))
    foreground.save(OUT / "icon_fg.png", optimize=True)
    print("wrote icon.png, icon_bg.png, icon_fg.png")


if __name__ == "__main__":
    main()
