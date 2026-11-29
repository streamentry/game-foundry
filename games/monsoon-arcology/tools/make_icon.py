"""Draws the Monsoon Arcology app icon (1024x1024) with original geometry only.

Run: python3 tools/make_icon.py  (from games/monsoon-arcology/)
Output: icon.png. No stock, trace or generated artwork is used.
"""
import math

from PIL import Image, ImageDraw

SIZE = 1024
SCALE = 2  # draw at 2x, then downsample for smooth edges
W = SIZE * SCALE


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def rounded(draw, box, radius, fill):
    draw.rounded_rectangle([v * SCALE for v in box], radius=radius * SCALE, fill=fill)


def main() -> None:
    img = Image.new("RGBA", (W, W), (0, 0, 0, 255))
    px = img.load()
    top, bottom = (15, 59, 56), (31, 111, 95)
    for y in range(W):
        colour = lerp(top, bottom, y / (W - 1))
        for x in range(0, W):
            px[x, y] = colour + (255,)
    draw = ImageDraw.Draw(img, "RGBA")

    # Rain: thin diagonal streaks, low contrast so the tower stays dominant.
    for i in range(14):
        x0 = (60 + i * 70) * SCALE
        draw.line([(x0, 90 * SCALE), (x0 - 60 * SCALE, 230 * SCALE)], fill=(156, 203, 239, 70), width=5 * SCALE)

    # Sun disc, top right.
    cx, cy, r = 800, 230, 92
    draw.ellipse([(cx - r) * SCALE, (cy - r) * SCALE, (cx + r) * SCALE, (cy + r) * SCALE], fill=(242, 193, 78, 235))

    # Arcology: five stepped terraces, each narrower than the one below.
    terraces = [
        (150, 620, 874, 780, (138, 203, 134)),
        (210, 500, 814, 640, (118, 195, 160)),
        (270, 390, 754, 520, (233, 194, 94)),
        (330, 290, 694, 400, (146, 211, 203)),
        (390, 200, 634, 310, (255, 212, 92)),
    ]
    for left, top_y, right, bottom_y, fill in terraces:
        rounded(draw, (left, top_y, right, bottom_y), 26, fill + (255,))
        # Window slits on each terrace, and leafy planters along the edge.
        step = (right - left) / 6
        for k in range(1, 6):
            gx = left + k * step
            gy = (top_y + bottom_y) / 2
            rounded(draw, (gx - 9, gy - 26, gx + 9, gy + 18), 8, (23, 58, 52, 255))
        for k in range(0, 4):
            lx = left + 60 + k * ((right - left - 120) / 3)
            draw.ellipse([(lx - 22) * SCALE, (bottom_y - 16) * SCALE, (lx + 22) * SCALE, (bottom_y + 22) * SCALE],
                         fill=(46, 125, 79, 255))
    # Glass dome crowning the top terrace.
    draw.pieslice([(512 - 96) * SCALE, (205 - 96) * SCALE, (512 + 96) * SCALE, (205 + 96) * SCALE], 180, 360,
                  fill=(190, 236, 228, 230))
    draw.line([(416 * SCALE, 205 * SCALE), (608 * SCALE, 205 * SCALE)], fill=(31, 111, 95, 255), width=6 * SCALE)

    # Monsoon band: a wave of water across the base.
    wave = []
    for x in range(0, SIZE + 1, 8):
        y = 835 + 16 * math.sin(x / 1024 * 6.283 * 2)
        wave.append((x * SCALE, y * SCALE))
    wave_poly = wave + [(SIZE * SCALE, SIZE * SCALE), (0, SIZE * SCALE)]
    draw.polygon(wave_poly, fill=(156, 203, 239, 255))

    out = img.resize((SIZE, SIZE), Image.LANCZOS).convert("RGB")
    out.save("icon.png", "PNG", optimize=True)
    print("wrote icon.png", out.size)


if __name__ == "__main__":
    main()
