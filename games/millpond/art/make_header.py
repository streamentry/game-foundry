#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the whole board at the right, the title over the pond.

Run after `python3 tools/brand/brand_kit.py millpond`, which writes a plainer header to the
same path. Usage: python3 games/millpond/art/make_header.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/millpond/concepts/header-v2.png"
OUT = ROOT / "store/assets/millpond/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/millpond/fonts"
K = 2  # drawn at twice the size
W, H = 1024 * K, 500 * K


def face(name: str, px: int, weight: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(FONTS / name), px * K)
    f.set_variation_by_axes([weight])
    return f


def main() -> None:
    art = Image.open(ART).convert("RGB")
    art = art.resize((round(art.width * H / art.height), H), Image.LANCZOS)
    gap = W - art.width
    img = Image.new("RGB", (W, H))
    img.paste(art, (gap, 0))
    # More water at the left: the pond's own edge, mirrored and softened.
    water = ImageOps.mirror(art.crop((0, 0, gap, H))).filter(ImageFilter.GaussianBlur(14 * K))
    img.paste(water, (0, 0))
    seam = ImageOps.mirror(water).crop((0, 0, 60 * K, H))
    img.paste(seam, (gap, 0), Image.linear_gradient("L").rotate(-90).resize((60 * K, H)))
    # Darker behind the title, clear over the board.
    shade = Image.new("L", (W, 1))
    shade.putdata([round(165 * max(0.0, min(1.0, (620 * K - x) / (330 * K)))) for x in range(W)])
    img.paste(Image.new("RGB", (W, H), "#0E1C22"), (0, 0), shade.resize((W, H)))
    d = ImageDraw.Draw(img)
    d.text((56 * K, 190 * K), "Millpond", font=face("Vollkorn-Variable.ttf", 104, 700), fill="#F7F9F6", anchor="lm")
    d.rounded_rectangle([60 * K, 266 * K, 140 * K, 273 * K], 4 * K, fill="#7FDCEB")
    d.text((60 * K, 346 * K), "Nine Men's Morris on slate", font=face("Manrope-Variable.ttf", 32, 600), fill="#DCE7EA", anchor="lm")
    img.resize((1024, 500), Image.LANCZOS).save(OUT)


if __name__ == "__main__":
    main()
