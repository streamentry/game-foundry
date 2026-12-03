"""Writes the Yatzy Veranda launcher art: icon.png (1024), icon_fg.png and icon_bg.png (432).

Original artwork: a terracotta tile, three ivory dice fanned out and each showing five,
over a sage leaf shadow. No text, no third-party assets. Run from any directory:
    python3 games/yatzy-veranda/art/make_icon.py
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

TERRA = (180, 83, 42, 255)
SAGE = (78, 107, 74, 235)
SAGE_LIGHT = (120, 150, 108, 255)
IVORY = (255, 251, 242, 255)
INK = (42, 37, 34, 255)
EDGE = (42, 37, 34, 90)
SUPER = 4  # supersampling factor for smooth edges

GAME_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))


def leaf_layer(size):
    """A sage leaf lying under the dice, bottom left of the canvas."""
    big = size * SUPER
    layer = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    a = (big * 0.12, big * 0.88)
    b = (big * 0.46, big * 0.60)
    length = math.hypot(b[0] - a[0], b[1] - a[1])
    nx, ny = -(b[1] - a[1]) / length, (b[0] - a[0]) / length
    width = big * 0.13
    left, right = [], []
    steps = 80
    for i in range(steps + 1):
        t = i / steps
        px = a[0] + (b[0] - a[0]) * t
        py = a[1] + (b[1] - a[1]) * t
        w = width * math.sin(math.pi * t) ** 0.8
        left.append((px + nx * w, py + ny * w))
        right.append((px - nx * w, py - ny * w))
    ImageDraw.Draw(layer).polygon(left + right[::-1], fill=SAGE)
    # Midrib in a lighter sage.
    ImageDraw.Draw(layer).line([a, b], fill=SAGE_LIGHT, width=max(2, int(big * 0.008)))
    return layer.resize((size, size), Image.LANCZOS)


def die_image(d):
    """One ivory die showing five, d pixels square at supersampled size, with its alpha."""
    pad = int(d * 0.1)
    side = d + 2 * pad
    img = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    x0, y0 = pad, pad
    radius = int(d * 0.16)
    draw.rounded_rectangle([x0, y0, x0 + d, y0 + d], radius=radius, fill=IVORY, outline=EDGE,
                           width=max(2, int(d * 0.012)))
    pip = d * 0.085
    cx, cy = x0 + d / 2, y0 + d / 2
    off = d * 0.25
    for dx, dy in [(-off, -off), (off, -off), (0, 0), (-off, off), (off, off)]:
        draw.ellipse([cx + dx - pip, cy + dy - pip, cx + dx + pip, cy + dy + pip], fill=INK)
    return img


def dice_layer(size):
    """Three dice fanned out, the middle one on top, centred in the safe zone."""
    big = size * SUPER
    canvas = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = int(big * 0.36)
    centre = (big * 0.52, big * 0.46)
    fan = [(-15, -big * 0.085, big * 0.02), (15, big * 0.085, big * 0.02), (0, 0.0, 0.0)]
    for angle, dx, dy in fan:
        die = die_image(d).rotate(angle, resample=Image.BICUBIC, expand=False)
        # Shadow: the die's alpha, darkened, blurred and nudged down-right.
        alpha = die.split()[3]
        shadow = Image.new("RGBA", die.size, (60, 30, 16, 0))
        shadow.putalpha(alpha.point(lambda v: int(v * 0.35)).filter(ImageFilter.GaussianBlur(big * 0.012)))
        sx = int(centre[0] + dx - die.width / 2 + big * 0.012)
        sy = int(centre[1] + dy - die.height / 2 + big * 0.018)
        canvas.alpha_composite(shadow, (sx, sy))
        px = int(centre[0] + dx - die.width / 2)
        py = int(centre[1] + dy - die.height / 2)
        canvas.alpha_composite(die, (px, py))
    return canvas.resize((size, size), Image.LANCZOS)


def foreground(size):
    base = leaf_layer(size)
    base.alpha_composite(dice_layer(size))
    return base


def background(size):
    return Image.new("RGBA", (size, size), TERRA)


def main():
    out_dir = GAME_ROOT
    icon = background(1024)
    icon.alpha_composite(foreground(1024))
    icon.convert("RGB").save(os.path.join(out_dir, "icon.png"), optimize=True)
    foreground(432).save(os.path.join(out_dir, "icon_fg.png"), optimize=True)
    background(432).convert("RGB").save(os.path.join(out_dir, "icon_bg.png"), optimize=True)
    print("wrote icon.png 1024, icon_fg.png 432, icon_bg.png 432 to", out_dir)


if __name__ == "__main__":
    main()
