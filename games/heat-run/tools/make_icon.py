"""Draws Heat Run's original app icon set with Pillow.

Abstract art only: a harbour-navy field, four rounded jobs in a 2x2 grid and a
heat arc. No text, no stock or AI imagery.
Usage: python3 tools/make_icon.py [output_dir]   (default: the game folder)
"""
import os
import sys

from PIL import Image, ImageDraw

SIZE = 1024
NAVY = (29, 42, 56, 255)
NAVY_DEEP = (20, 30, 41, 255)
CREAM = (242, 232, 213, 255)
BRASS = (232, 185, 90, 255)
RUST = (224, 96, 74, 255)
TEAL = (37, 106, 97, 255)


def background(size: int) -> Image.Image:
    img = Image.new("RGBA", (size, size), NAVY)
    px = img.load()
    for y in range(size):
        t = y / (size - 1)
        row = tuple(int(NAVY[i] * (1 - t) + NAVY_DEEP[i] * t) for i in range(3)) + (255,)
        for x in range(size):
            px[x, y] = row
    return img


def jobs(draw: ImageDraw.ImageDraw, origin: int, cell: int, gap: int) -> None:
    fills = [CREAM, BRASS, RUST, TEAL]
    for i, fill in enumerate(fills):
        r, c = divmod(i, 2)
        x0 = origin + c * (cell + gap)
        y0 = origin + r * (cell + gap)
        draw.rounded_rectangle([x0, y0, x0 + cell, y0 + cell], radius=cell // 5, fill=fill)
        inset = cell // 3
        draw.rounded_rectangle([x0 + inset, y0 + inset, x0 + cell - inset, y0 + cell - inset],
                               radius=cell // 9, outline=NAVY, width=max(6, cell // 14))


def full_icon(size: int) -> Image.Image:
    img = background(size)
    draw = ImageDraw.Draw(img)
    s = size / SIZE
    box = [int(150 * s), int(150 * s), int(874 * s), int(874 * s)]
    draw.arc(box, start=200, end=340, fill=RUST, width=int(46 * s))
    draw.arc(box, start=20, end=160, fill=BRASS, width=int(20 * s))
    cell = int(300 * s)
    gap = int(44 * s)
    origin = (size - (2 * cell + gap)) // 2
    jobs(draw, origin, cell, gap)
    return img


def foreground(size: int) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    s = size / SIZE
    cell = int(250 * s)
    gap = int(36 * s)
    origin = (size - (2 * cell + gap)) // 2
    jobs(draw, origin, cell, gap)
    return img


def main() -> None:
    here = os.path.dirname(os.path.abspath(__file__))
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(here)
    full_icon(SIZE).convert("RGB").save(os.path.join(out_dir, "icon.png"))
    background(SIZE).convert("RGB").save(os.path.join(out_dir, "icon_bg.png"))
    foreground(SIZE).save(os.path.join(out_dir, "icon_fg.png"))
    print("wrote icon.png, icon_bg.png, icon_fg.png to", out_dir)


if __name__ == "__main__":
    main()
