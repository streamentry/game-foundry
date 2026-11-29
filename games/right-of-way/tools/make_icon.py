"""Draws the Right of Way app icon set with PIL (original art, no stock or AI assets).

Outputs next to this tools/ folder: icon.png (1024 full icon), icon_bg.png
(background layer) and icon_fg.png (foreground layer, transparent, safe zone 66%).
Run: python3 tools/make_icon.py
"""
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
ROOT = Path(__file__).resolve().parent.parent
BG_TOP = (12, 20, 25)
BG_BOTTOM = (22, 35, 44)
ROAD = (29, 48, 60)
RING = (95, 212, 196)
TILE = (255, 224, 138)
INK = (12, 20, 25)
AMBER = (255, 200, 87)


def background() -> Image.Image:
    img = Image.new("RGB", (SIZE, SIZE), BG_TOP)
    px = img.load()
    for y in range(SIZE):
        t = y / (SIZE - 1)
        row = tuple(int(BG_TOP[k] + (BG_BOTTOM[k] - BG_TOP[k]) * t) for k in range(3))
        for x in range(SIZE):
            px[x, y] = row
    draw = ImageDraw.Draw(img)
    # Lane dashes: a night street grid, kept faint so the tile reads first.
    for offset in (256, 768):
        for y in range(0, SIZE, 96):
            draw.rounded_rectangle((offset - 8, y + 20, offset + 8, y + 68), radius=8, fill=ROAD)
            draw.rounded_rectangle((y + 20, offset - 8, y + 68, offset + 8), radius=8, fill=ROAD)
    return img


def draw_tile(draw: ImageDraw.ImageDraw, cx: int, cy: int, half: int) -> None:
    # Roundabout ring under the tile.
    ring_r = half + 70
    draw.ellipse((cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r), outline=RING, width=26)
    box = (cx - half, cy - half, cx + half, cy + half)
    draw.rounded_rectangle(box, radius=int(half * 0.22), fill=TILE)
    # Double-headed horizontal arrow (the H axis glyph).
    ax, ay, length, head = cx, cy, int(half * 0.62), int(half * 0.22)
    width = 34
    draw.line((ax - length, ay, ax + length, ay), fill=INK, width=width)
    for sign in (-1, 1):
        tip = (ax + sign * length, ay)
        draw.polygon([tip, (tip[0] - sign * head, ay - head), (tip[0] - sign * head, ay + head)], fill=INK)


def full_icon() -> Image.Image:
    img = background()
    draw = ImageDraw.Draw(img)
    draw_tile(draw, SIZE // 2, SIZE // 2, 250)
    return img


def foreground() -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw_tile(draw, SIZE // 2, SIZE // 2, 200)
    return img


def main() -> None:
    full_icon().save(ROOT / "icon.png")
    background().save(ROOT / "icon_bg.png")
    foreground().save(ROOT / "icon_fg.png")
    print("wrote icon.png, icon_bg.png, icon_fg.png to", ROOT)


if __name__ == "__main__":
    main()
