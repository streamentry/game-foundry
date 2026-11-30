"""Makes the Empty Boat app icon set. Original abstract art: a cream side-view rowing boat (canoe
hull, tips raised) on night navy water with two ripple arcs, and an amber lantern hung from a
thin post at the bow. No text, no letters, no numbers, no stock or AI imagery, no copied
iconography or trade dress.

Usage: python3 tools/make_icon.py [output_dir]   (default: the game folder)
Writes icon.png (1024 RGB, full bleed), icon_bg.png (432 RGB) and icon_fg.png (432 RGBA, motif
inside the central 66% safe zone). Pillow only. Drawn at 4x and reduced with LANCZOS.
"""
import os
import sys

from PIL import Image, ImageDraw

BG = (13, 20, 33)  # night navy, matches palette INK
RIPPLE = (58, 76, 114)  # lighter navy, ripple arcs
HULL = (242, 234, 216)  # paper cream, matches palette PAPER
LANTERN = (242, 179, 91)  # amber, matches palette LANTERN
SUPERSAMPLE = 4
STEPS = 60


def _quad(p0, p1, p2, steps=STEPS):
    """Points on a quadratic Bezier curve from p0 to p2 bent by control point p1 (unit coordinates)."""
    points = []
    for i in range(steps + 1):
        t = i / steps
        a, b, c = (1 - t) ** 2, 2 * (1 - t) * t, t ** 2
        points.append((a * p0[0] + b * p1[0] + c * p2[0], a * p0[1] + b * p1[1] + c * p2[1]))
    return points


def _hull_mask(s):
    """Side-view canoe: a top edge that sags slightly, and a deeper bottom curve. Both tips rise above
    the middle, so the ends point up like a sampan or canoe."""
    left, right = (0.22, 0.38), (0.78, 0.38)
    top = _quad(left, (0.50, 0.46), right)  # gunwale, dips 0.04 at the middle
    bottom = _quad(right, (0.50, 0.76), left)  # keel curve, deeper in the middle
    outline = [(x * s, y * s) for x, y in top + bottom[1:]]
    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).polygon(outline, fill=255)
    return mask


def _motif(s):
    """The motif on a transparent canvas of s x s pixels. Everything sits in x 0.2-0.82, y 0.17-0.81."""
    layer = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    width = max(1, int(round(0.022 * s)))
    for cy, rx, ry in ((0.66, 0.24, 0.05), (0.75, 0.30, 0.06)):
        box = [(0.5 - rx) * s, (cy - ry) * s, (0.5 + rx) * s, (cy + ry) * s]
        draw.arc(box, 20, 160, fill=RIPPLE + (255,), width=width)
    hull = Image.new("RGBA", (s, s), HULL + (255,))
    layer.paste(hull, (0, 0), _hull_mask(s))
    post_w = max(1, int(round(0.012 * s)))
    draw.line([(0.78 * s, 0.38 * s), (0.78 * s, 0.26 * s)], fill=HULL + (255,), width=post_w)
    r = 0.042
    draw.ellipse([(0.78 - r) * s, (0.22 - r) * s, (0.78 + r) * s, (0.22 + r) * s], fill=LANTERN + (255,))
    return layer


def _render(out_size, with_background):
    s = out_size * SUPERSAMPLE
    layer = _motif(s)
    if with_background:
        base = Image.new("RGBA", (s, s), BG + (255,))
        base.alpha_composite(layer)
        return base.convert("RGB").resize((out_size, out_size), Image.LANCZOS)
    return layer.resize((out_size, out_size), Image.LANCZOS)


def main():
    default_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out_dir = sys.argv[1] if len(sys.argv) > 1 else default_dir
    os.makedirs(out_dir, exist_ok=True)
    _render(1024, True).save(os.path.join(out_dir, "icon.png"))
    Image.new("RGB", (432, 432), BG).save(os.path.join(out_dir, "icon_bg.png"))
    _render(432, False).save(os.path.join(out_dir, "icon_fg.png"))
    print("wrote icon.png, icon_bg.png, icon_fg.png to " + out_dir)


if __name__ == "__main__":
    main()
