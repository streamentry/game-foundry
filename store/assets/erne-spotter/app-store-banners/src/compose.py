"""Compose the two App Store banners from Codex-painted backgrounds (src/*-bg.png, prompts beside
them) and the game's own letter squares, drawn here in its font and palette.  Usage: python3 src/compose.py"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
FONT = HERE.parents[4] / "games/erne-spotter/fonts/Bitter-Variable.ttf"
INK, FOUND, CURSOR = (0x12, 0x24, 0x2E), (0xCF, 0xE3, 0xD6), (0xF4, 0xB9, 0x3A)
EDGE = (0x54, 0x70, 0x7F)


def sharpen(img: Image.Image) -> Image.Image:
    return img.filter(ImageFilter.UnsharpMask(radius=2, percent=60, threshold=2))


def header() -> None:
    bg = Image.open(HERE / "header-bg.png").convert("RGB")
    sharpen(bg.resize((3840, 1646), Image.LANCZOS)).save(HERE.parent / "header-3840x1646.png", optimize=True)


def tiles(canvas: Image.Image, word: str, x: int, y: int, side: int) -> None:
    font = ImageFont.truetype(str(FONT), int(side * 0.62))
    font.set_variation_by_name("Bold")
    gap = side // 14
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    for i in range(len(word)):
        left = x + i * (side + gap)
        sd.rounded_rectangle([left, y + 14, left + side, y + side + 14], side // 9, fill=(0x12, 0x24, 0x2E, 70))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(14)))
    d = ImageDraw.Draw(canvas)
    for i, letter in enumerate(word):
        left = x + i * (side + gap)
        last = i == len(word) - 1
        d.rounded_rectangle([left, y, left + side, y + side], side // 9, fill=CURSOR if last else FOUND,
                            outline=INK if last else EDGE, width=10 if last else 5)
        d.text((left + side / 2, y + side * 0.46), letter, font=font, fill=INK, anchor="mm")
        if not last:
            d.rounded_rectangle([left + side * 0.28, y + side * 0.82, left + side * 0.72, y + side * 0.86], 6, fill=INK)


def search() -> None:
    art = sharpen(Image.open(HERE / "search-bg.png").convert("RGB").resize((3840, 2560), Image.LANCZOS))
    # Drop the painting so the eagle sits in Apple's safe area; the sky above it is one flat colour.
    drop = 330
    canvas = Image.new("RGB", art.size, art.getpixel((40, 40)))
    mask = Image.new("L", art.size, 255)
    mask.paste(Image.linear_gradient("L").resize((art.width, 24)), (0, 0))
    canvas.paste(art, (0, drop), mask)
    canvas = canvas.convert("RGBA")
    tiles(canvas, "ERNE", 2210, 1575, 190)
    canvas.convert("RGB").save(HERE.parent / "search-3840x2560.png", optimize=True)


header()
search()
