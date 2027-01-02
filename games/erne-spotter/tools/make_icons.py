"""Builds the Erne Spotter icons, Play feature graphic and lockup from the painted eagle
(store/assets/erne-spotter/concepts/icon-b.png, Codex image generation, prompt beside it) and the
painted sea (app-store-banners/src/header-bg.png), with letter squares drawn here in the game's font.

Usage: python3 games/erne-spotter/tools/make_icons.py
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

GAME = Path(__file__).resolve().parents[1]
ASSETS = GAME.parents[1] / "store/assets/erne-spotter"
FONT = str(GAME / "fonts/Bitter-Variable.ttf")
INK, WHITE, BEAK = (0x12, 0x24, 0x2E), (255, 255, 255), (0xF4, 0xB9, 0x3A)


def font(px: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(FONT, px)
    f.set_variation_by_name("Bold")
    return f


def tiles(img: Image.Image, cx: float, y: int, side: int) -> None:
    d = ImageDraw.Draw(img)
    gap = side // 10
    left = cx - (4 * side + 3 * gap) / 2
    for i, letter in enumerate("ERNE"):
        x = left + i * (side + gap)
        d.rounded_rectangle([x, y, x + side, y + side], side // 8, fill=BEAK if i == 3 else WHITE,
                            outline=INK, width=max(2, side // 18))
        d.text((x + side / 2, y + side * 0.46), letter, font=font(int(side * 0.66)), fill=INK, anchor="mm")


def main() -> None:
    art = Image.open(ASSETS / "concepts/icon-b.png").convert("RGB")
    flat = art.getpixel((6, 6))
    icon = Image.new("RGB", (1024, 1024), flat)
    head = art.resize((860, 860), Image.LANCZOS)
    icon.paste(head, (82, 6))
    tiles(icon, 512, 790, 176)
    icon.save(GAME / "icon.png", optimize=True)
    icon.save(ASSETS / "v1/icon-1024.png", optimize=True)
    icon.resize((512, 512), Image.LANCZOS).save(ASSETS / "v1/play-icon-512.png", optimize=True)
    # Android adaptive layers: the painting's ground is one flat colour, so it meets the layer under it.
    Image.new("RGB", (432, 432), flat).save(GAME / "icon_bg.png", optimize=True)
    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    fg.paste(icon.resize((300, 300), Image.LANCZOS), (66, 66))
    fg.save(GAME / "icon_fg.png", optimize=True)

    sea = Image.open(ASSETS / "app-store-banners/src/header-bg.png").convert("RGB")
    wide = sea.resize((round(sea.width * 500 / sea.height), 500), Image.LANCZOS)
    left = (wide.width - 1024) // 2
    feature = wide.crop((left, 0, left + 1024, 500))
    d = ImageDraw.Draw(feature)
    d.text((512, 62), "Erne Spotter", font=font(66), fill=INK, anchor="mm")
    d.text((512, 118), "The short words of crosswords", font=font(28), fill=INK, anchor="mm")
    feature.save(ASSETS / "v1/play-feature-1024x500.png", optimize=True)

    lockup = Image.new("RGB", (1600, 600), (0xE4, 0xEC, 0xEE))
    lockup.paste(icon.resize((440, 440), Image.LANCZOS), (80, 80))
    ImageDraw.Draw(lockup).text((580, 300), "Erne Spotter", font=font(150), fill=INK, anchor="lm")
    lockup.save(ASSETS / "v1/lockup-1600x600.png", optimize=True)


if __name__ == "__main__":
    main()
