#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the whole board at the right, the title on the paper.

Run after `python3 tools/brand/brand_kit.py persimmon-go`, which writes a plainer header to the
same path. Usage: python3 games/persimmon-go/art/make_header.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/persimmon-go/concepts/header-v1.png"
OUT = ROOT / "store/assets/persimmon-go/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/persimmon-go/fonts"
K = 2  # drawn at twice the size
W, H = 1024 * K, 500 * K


def face(name: str, px: int, weight: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(FONTS / name), px * K)
    axes = f.get_variation_axes()
    f.set_variation_by_axes([weight if a["maximum"] >= 700 and a["minimum"] >= 100 else a["default"] for a in axes])
    return f


def main() -> None:
    art = Image.open(ART).convert("RGB")
    # The bowl and the fruit stay at the left edge and the board whole at the right; only the
    # plain paper between them is stretched, so there is no join.
    art = art.resize((round(art.width * H / art.height), H), Image.LANCZOS)
    left, right = round(art.width * 0.165), round(art.width * 0.365)
    img = Image.new("RGB", (W, H))
    img.paste(art.crop((0, 0, left, H)), (0, 0))
    img.paste(art.crop((right, 0, art.width, H)), (W - (art.width - right), 0))
    img.paste(art.crop((left, 0, right, H)).resize((W - (art.width - right) - left, H), Image.BICUBIC), (left, 0))
    d = ImageDraw.Draw(img)
    d.text((136 * K, 186 * K), "Persimmon", font=face("Literata-Variable.ttf", 68, 700), fill="#241A1E", anchor="lm")
    d.text((136 * K, 268 * K), "Go", font=face("Literata-Variable.ttf", 84, 700), fill="#B24A1C", anchor="lm")
    d.text((138 * K, 344 * K), "Learn it one breath at a time", font=face("Commissioner-Variable.ttf", 25, 600), fill="#4A3A3A", anchor="lm")
    img.resize((1024, 500), Image.LANCZOS).save(OUT)


if __name__ == "__main__":
    main()
