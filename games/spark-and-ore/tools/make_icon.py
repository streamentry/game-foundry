"""Draws the Spark & Ore app icon (1024x1024, opaque RGB) with original geometry.

Run: python3 tools/make_icon.py   (writes ../icon.png next to this tools folder)
No stock art, no AI art: a forge-coloured field, a four-point spark and an ore chunk.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
OUT = Path(__file__).resolve().parent.parent / "icon.png"

BG = (43, 38, 34)          # #2B2622 forge charcoal
GLOW = (240, 160, 60)      # #F0A03C ember
CORE = (255, 226, 122)     # #FFE27A hot core
ORE = (174, 185, 194)      # #AEB9C2 iron ore
ORE_DARK = (92, 104, 116)  # facet shadow
INK = (244, 235, 221)      # #F4EBDD


def radial_glow(img: Image.Image, centre, radius, colour, strength):
    layer = Image.new("RGB", img.size, colour)
    mask = Image.new("L", img.size, 0)
    draw = ImageDraw.Draw(mask)
    steps = 40
    for i in range(steps):
        t = i / steps
        r = radius * (1 - t)
        alpha = int(255 * strength * (t ** 1.6))
        draw.ellipse(
            (centre[0] - r, centre[1] - r, centre[0] + r, centre[1] + r),
            fill=alpha,
        )
    mask = mask.filter(ImageFilter.GaussianBlur(radius / 10))
    return Image.composite(layer, img, mask)


def four_point_spark(centre, outer, inner):
    cx, cy = centre
    points = []
    for i in range(8):
        angle = math.pi / 4 * i - math.pi / 2
        r = outer if i % 2 == 0 else inner
        points.append((cx + r * math.cos(angle), cy + r * math.sin(angle)))
    return points


def main() -> None:
    img = Image.new("RGB", (SIZE, SIZE), BG)
    img = radial_glow(img, (512, 470), 520, GLOW, 0.55)
    draw = ImageDraw.Draw(img)

    # Ore chunk, lower right: a faceted polygon with a shadow facet.
    ore = [(560, 640), (720, 600), (840, 700), (820, 840), (660, 880), (540, 780)]
    draw.polygon([(x + 14, y + 16) for x, y in ore], fill=(20, 16, 14))
    draw.polygon(ore, fill=ORE)
    draw.polygon([(560, 640), (640, 690), (540, 780)], fill=ORE_DARK)
    draw.polygon([(640, 690), (720, 600), (840, 700), (700, 740)], fill=(206, 214, 221))

    # Spark, upper left of centre: star with a hot core.
    spark = four_point_spark((440, 430), 250, 70)
    draw.polygon(spark, fill=CORE)
    inner = four_point_spark((440, 430), 150, 40)
    draw.polygon(inner, fill=(255, 246, 200))
    draw.ellipse((440 - 34, 430 - 34, 440 + 34, 430 + 34), fill=(255, 255, 240))

    # Three small sparks echo the reaction idea.
    for (x, y, s) in [(700, 300, 46), (250, 690, 34), (690, 470, 28)]:
        draw.polygon(four_point_spark((x, y), s, s * 0.28), fill=GLOW)

    # Thin ink rule near the bottom, as a quiet wordmark-free accent.
    draw.rectangle((300, 930, 724, 938), fill=INK)

    img.save(OUT, format="PNG", optimize=True)
    print("wrote", OUT, img.size, img.mode)


if __name__ == "__main__":
    main()
