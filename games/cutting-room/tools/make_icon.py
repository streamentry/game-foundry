"""Draw the Cutting Room app icon (1024x1024, original art, no text).

Run from anywhere: python3 tools/make_icon.py
Writes ../icon.png next to the project file. Supersampled 2x for clean edges.
"""

from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "icon.png"
SIZE = 1024
SCALE = 2
BIG = SIZE * SCALE

BOOTH = (27, 26, 31)
BOOTH_LIGHT = (42, 40, 48)
STRIP = (58, 55, 66)
SPROCKET = (233, 223, 201)
FRAMES = [(233, 223, 201), (217, 194, 122), (224, 138, 75), (242, 178, 51)]
SPLICE = (255, 211, 92)
CUT_GAP = (27, 26, 31)


def s(value: float) -> int:
    return int(round(value * SCALE))


def background(img: Image.Image) -> None:
    draw = ImageDraw.Draw(img)
    top, bottom = BOOTH_LIGHT, BOOTH
    for y in range(BIG):
        t = y / (BIG - 1)
        color = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        draw.line([(0, y), (BIG, y)], fill=color)


def film_strip(img: Image.Image) -> None:
    draw = ImageDraw.Draw(img)
    left, right = s(246), s(778)
    top, bottom = s(120), s(904)
    draw.rounded_rectangle([left, top, right, bottom], radius=s(36), fill=STRIP)
    hole_w, hole_h = s(34), s(52)
    for y in range(int(top + s(40)), int(bottom - s(40)), s(96)):
        for x in (left + s(28), right - s(28) - hole_w):
            draw.rounded_rectangle([x, y, x + hole_w, y + hole_h], radius=s(10), fill=SPROCKET)
    frame_left, frame_right = left + s(84), right - s(84)
    frame_h = s(170)
    gap = s(22)
    y = top + s(60)
    for color in FRAMES:
        draw.rounded_rectangle([frame_left, y, frame_right, y + frame_h], radius=s(18), fill=color)
        y += frame_h + gap


def splice(img: Image.Image) -> None:
    # A diagonal cut through the strip: two amber segments with a gap between them.
    draw = ImageDraw.Draw(img)
    width = s(26)
    upper = [(s(170), s(430)), (s(854), s(330))]
    lower = [(s(170), s(560)), (s(854), s(660))]
    draw.line([(upper[0][0] + s(10), upper[0][1] + s(20)), (upper[1][0], upper[1][1] + s(20))], fill=CUT_GAP, width=width + s(16))
    draw.line([(lower[0][0] + s(10), lower[0][1] - s(20)), (lower[1][0], lower[1][1] - s(20))], fill=CUT_GAP, width=width + s(16))
    draw.line(upper, fill=SPLICE, width=width)
    draw.line(lower, fill=SPLICE, width=width)
    for x, y in (upper[0], upper[1], lower[0], lower[1]):
        r = s(18)
        draw.ellipse([x - r, y - r, x + r, y + r], fill=SPLICE)


def main() -> None:
    img = Image.new("RGB", (BIG, BIG), BOOTH)
    background(img)
    film_strip(img)
    splice(img)
    img = img.resize((SIZE, SIZE), Image.LANCZOS)
    img.save(OUT, "PNG")
    print(f"wrote {OUT} ({SIZE}x{SIZE})")


if __name__ == "__main__":
    main()
