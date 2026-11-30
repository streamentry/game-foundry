"""Draws the Attention Span app icon set with original geometry (no stock or AI art).

Run from anywhere:  python3 games/attention-span/tools/make_icon.py
Writes icon.png (1024x1024), icon_bg.png and icon_fg.png next to the project file.
Motif: one cream tile held inside a teal focus ring, with two dead grey blocks beside it.
"""
from pathlib import Path

from PIL import Image, ImageDraw

PROJECT = Path(__file__).resolve().parent.parent
SIZE = 1024
SS = 2  # supersample factor for smooth edges

TEAL_DEEP = (15, 94, 88, 255)
TEAL_RING = (159, 211, 198, 255)
CREAM = (251, 241, 210, 255)
DOOM = (189, 182, 168, 255)
DOOM_EDGE = (138, 129, 112, 255)
AMBER = (154, 74, 7, 255)


def rounded(draw: ImageDraw.ImageDraw, box: list[float], radius: float, fill: tuple | None = None,
            outline: tuple | None = None, width: int = 0) -> None:
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def foreground(scale: int = 1) -> Image.Image:
    """Transparent layer: the motif only, in the centre safe zone (adaptive icons)."""
    n = SIZE * SS
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = n / 2
    unit = n / 1024
    # Focus ring around the live tile.
    r_out, r_in = 300 * unit, 262 * unit
    d.ellipse([c - r_out, c - r_out, c + r_out, c + r_out], fill=TEAL_RING)
    d.ellipse([c - r_in, c - r_in, c + r_in, c + r_in], fill=(0, 0, 0, 0))
    # Live cream tile.
    s = 200 * unit
    rounded(d, [c - s, c - s, c + s, c + s], 48 * unit, fill=CREAM)
    # Two amber pips: the countdown is paused by focus.
    for dx in (-44, 44):
        x = c + dx * unit
        y = c + 128 * unit
        rr = 18 * unit
        d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=AMBER)
    # Two dead grey blocks, one outside each side of the ring.
    for sx in (-1, 1):
        bx = c + sx * 400 * unit
        by = c - 40 * unit
        half = 86 * unit
        rounded(d, [bx - half, by - half, bx + half, by + half], 30 * unit,
                fill=DOOM, outline=DOOM_EDGE, width=int(6 * unit))
        cross = 36 * unit
        d.line([bx - cross, by - cross, bx + cross, by + cross], fill=DOOM_EDGE, width=int(12 * unit))
        d.line([bx - cross, by + cross, bx + cross, by - cross], fill=DOOM_EDGE, width=int(12 * unit))
    return img.resize((SIZE * scale, SIZE * scale), Image.LANCZOS)


def background() -> Image.Image:
    img = Image.new("RGBA", (SIZE * SS, SIZE * SS), TEAL_DEEP)
    return img.resize((SIZE, SIZE), Image.LANCZOS)


def composed() -> Image.Image:
    base = background()
    base.alpha_composite(foreground(1))
    return base.convert("RGB").convert("RGBA")


def main() -> None:
    composed().convert("RGB").save(PROJECT / "icon.png", "PNG", optimize=True)
    background().convert("RGB").save(PROJECT / "icon_bg.png", "PNG", optimize=True)
    foreground(1).save(PROJECT / "icon_fg.png", "PNG", optimize=True)
    print("wrote icon.png, icon_bg.png, icon_fg.png to", PROJECT)


if __name__ == "__main__":
    main()
