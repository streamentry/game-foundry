#!/usr/bin/env python3
"""Cut the game's icons from the painted one (store/assets/region-digits/concepts/icon-a.png).

icon.png       the painting, 1024 px, no transparency
icon_bg.png    the same picture for Android's background layer
icon_fg.png    its brass-rimmed disc alone, so the layers move apart a little
icon_mono.png  the disc and its digit in one color, for themed icons
Usage: python3 tools/make_icons.py
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

GAME = Path(__file__).resolve().parents[1]
ART = GAME.parents[1] / "store/assets/region-digits/concepts/icon-a.png"
LAYER = 432
CROP = (112, 112, 892, 892)  # closer in, so the digit reads at 60 px
DISC = (512, 512, 281)  # center and radius of the disc after the crop


def main():
    art = Image.open(ART).convert("RGB").crop(CROP).resize((1024, 1024), Image.LANCZOS)
    art.save(GAME / "icon.png", optimize=True)
    art.resize((LAYER, LAYER), Image.LANCZOS).save(GAME / "icon_bg.png", optimize=True)
    x, y, r = DISC
    mask = Image.new("L", (art.width * 2, art.height * 2), 0)
    ImageDraw.Draw(mask).ellipse([2 * (x - r), 2 * (y - r), 2 * (x + r), 2 * (y + r)], fill=255)
    layer = art.convert("RGBA")
    layer.putalpha(mask.resize(art.size, Image.LANCZOS))
    layer.resize((LAYER, LAYER), Image.LANCZOS).save(GAME / "icon_fg.png", optimize=True)
    k = 4
    mono = Image.new("L", (LAYER * k, LAYER * k), 0)
    pen = ImageDraw.Draw(mono)
    c, rr = LAYER * k / 2, LAYER * k * 0.27
    pen.ellipse([c - rr, c - rr, c + rr, c + rr], fill=255)
    font = ImageFont.truetype(str(GAME / "fonts/Commissioner-Variable.ttf"), int(rr * 1.45))
    font.set_variation_by_axes([700] + [a["default"] for a in font.get_variation_axes()[1:]])
    hole = Image.new("L", mono.size, 0)
    ImageDraw.Draw(hole).text((c, c), "5", font=font, fill=255, anchor="mm")
    mono = ImageChops.subtract(mono, hole).resize((LAYER, LAYER), Image.LANCZOS)
    out = Image.new("RGBA", (LAYER, LAYER), (255, 255, 255, 0))
    out.putalpha(mono)
    out.save(GAME / "icon_mono.png", optimize=True)


if __name__ == "__main__":
    main()
