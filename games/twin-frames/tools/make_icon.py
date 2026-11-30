"""Draws the Twin Frames app icon and adaptive layers with Pillow.

Original abstract art: two offset rounded frames of light (cool and warm)
crossing over a dark violet field, with a rose link mark where they meet.
Run from the project root: python3 tools/make_icon.py
Writes icon.png, icon_bg.png and icon_fg.png. No stock or generated imagery.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
ROOT = Path(__file__).resolve().parent.parent
BG_EDGE = (18, 16, 28)
BG_CENTER = (46, 40, 84)
FRAME_A = (127, 214, 255)
FRAME_B = (255, 196, 92)
LINK = (255, 143, 177)
INK = (243, 239, 228)


def background() -> Image.Image:
    img = Image.new("RGB", (SIZE, SIZE), BG_EDGE)
    glow = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(glow).ellipse((150, 120, 874, 844), fill=255)
    glow = glow.filter(ImageFilter.GaussianBlur(160))
    img.paste(Image.new("RGB", (SIZE, SIZE), BG_CENTER), (0, 0), glow)
    return img


def frame(draw: ImageDraw.ImageDraw, box, color) -> None:
    draw.rounded_rectangle(box, radius=110, outline=color, width=58)


def artwork(canvas: Image.Image) -> Image.Image:
    draw = ImageDraw.Draw(canvas, "RGBA")
    frame(draw, (196, 196, 620, 620), FRAME_A + (255,))
    frame(draw, (404, 404, 828, 828), FRAME_B + (255,))
    glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((380, 380, 644, 644), fill=LINK + (150,))
    canvas.alpha_composite(glow.filter(ImageFilter.GaussianBlur(40)))
    draw = ImageDraw.Draw(canvas, "RGBA")
    draw.ellipse((466, 466, 558, 558), fill=LINK + (255,))
    for cx, cy in [(300, 300), (724, 724)]:
        draw.polygon([(cx, cy - 34), (cx + 10, cy - 10), (cx + 34, cy), (cx + 10, cy + 10),
                      (cx, cy + 34), (cx - 10, cy + 10), (cx - 34, cy), (cx - 10, cy - 10)],
                     fill=INK + (235,))
    return canvas


def main() -> None:
    background().save(ROOT / "icon_bg.png")
    full = artwork(background().convert("RGBA"))
    full.convert("RGB").save(ROOT / "icon.png")
    artwork(Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))).save(ROOT / "icon_fg.png")
    print("wrote icon.png, icon_bg.png, icon_fg.png")


if __name__ == "__main__":
    main()
