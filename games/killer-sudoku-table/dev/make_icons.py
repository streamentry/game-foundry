#!/usr/bin/env python3
"""Placeholder icon art for Killer Sudoku Table: a paper 3x3 tile with a dashed violet cage,
a highlighter square and a total. Run from the game folder: python3 dev/make_icons.py"""
from PIL import Image, ImageDraw, ImageFont

PAPER = (251, 249, 242)
INK = (29, 35, 39)
VIOLET = (74, 63, 166)
VIOLET_DEEP = (47, 38, 128)
HILITE = (247, 222, 90)
SOFT = (86, 93, 98)


def font(path, size, wght):
    f = ImageFont.truetype(path, size)
    names = [n.decode() if isinstance(n, bytes) else n for n in f.get_variation_names()]
    want = "ExtraBold" if wght >= 800 else "Bold"
    f.set_variation_by_name(want if want in names else names[-1])
    return f


def dashed(d, pts, color, width, dash):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        length = ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5
        n = max(1, int(length / (dash * 2)))
        for i in range(n + 1):
            a = i * dash * 2 / length
            b = min(1.0, (i * dash * 2 + dash) / length)
            if a >= 1:
                break
            d.line([(x0 + (x1 - x0) * a, y0 + (y1 - y0) * a), (x0 + (x1 - x0) * b, y0 + (y1 - y0) * b)], fill=color, width=width)


def tile(size):
    """The motif on a transparent canvas, `size` px square."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = int(size * 0.86)
    o = (size - s) // 2
    d.rounded_rectangle([o, o, o + s, o + s], radius=int(s * 0.09), fill=PAPER, outline=INK, width=max(4, size // 90))
    c = s / 3
    # hairlines
    for k in (1, 2):
        d.line([(o + c * k, o), (o + c * k, o + s)], fill=SOFT, width=max(2, size // 220))
        d.line([(o, o + c * k), (o + s, o + c * k)], fill=SOFT, width=max(2, size // 220))
    # highlighter square (middle) and heavy frame
    hx, hy = o + c, o + c
    d.rectangle([hx, hy, hx + c, hy + c], fill=HILITE)
    d.rectangle([hx, hy, hx + c, hy + c], outline=VIOLET_DEEP, width=max(5, size // 70))
    # dashed cage: L shape over top-left, top-middle and middle-left cells
    ins = c * 0.09
    p = [(o + ins, o + ins), (o + c * 2 - ins, o + ins), (o + c * 2 - ins, o + c - ins), (o + c - ins, o + c - ins),
         (o + c - ins, o + c * 2 - ins), (o + ins, o + c * 2 - ins), (o + ins, o + ins)]
    dashed(d, p, VIOLET, max(5, size // 75), max(8, size // 38))
    f1 = font("fonts/Manrope-Variable.ttf", int(size * 0.095), 800)
    d.text((o + ins * 2.6, o + ins * 1.8), "15", font=f1, fill=INK)
    f2 = font("fonts/Literata-Variable.ttf", int(size * 0.20), 700)
    for txt, cx, cy, col in (("5", hx + c * 0.52, hy + c * 0.55, VIOLET_DEEP), ("7", o + c * 1.55, o + c * 0.62, VIOLET), ("3", o + c * 0.55, o + c * 1.55, VIOLET)):
        bbox = d.textbbox((0, 0), txt, font=f2)
        d.text((cx - (bbox[2] + bbox[0]) / 2, cy - (bbox[3] + bbox[1]) / 2), txt, font=f2, fill=col)
    return im


def main():
    big = Image.new("RGB", (1024, 1024), VIOLET)
    d = ImageDraw.Draw(big)
    for i in range(0, 2048, 64):
        d.line([(i, 0), (0, i)], fill=(69, 58, 158), width=3)
    big.paste(tile(1024), (0, 0), tile(1024))
    big.save("icon.png")
    bg = Image.new("RGB", (432, 432), VIOLET)
    d = ImageDraw.Draw(bg)
    for i in range(0, 864, 27):
        d.line([(i, 0), (0, i)], fill=(69, 58, 158), width=2)
    bg.save("icon_bg.png")
    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    t = tile(290)
    fg.paste(t, ((432 - 290) // 2, (432 - 290) // 2), t)
    fg.save("icon_fg.png")


if __name__ == "__main__":
    main()
