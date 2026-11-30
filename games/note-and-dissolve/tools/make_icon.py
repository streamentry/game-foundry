"""Writes the Note & Dissolve app icon set (original abstract art).

The motif is two pale stone rings with one gold bead on the outer ring that
breaks into three smaller gold dots trailing outward: a note dissolving. It is
original abstract art: no text, no letters, no numbers, no stock or AI
imagery, no copied iconography or trade dress.

Usage: python3 tools/make_icon.py [output_folder]   (default: the game folder)
Writes icon.png (1024x1024 RGB, full bleed), icon_bg.png (432x432 RGB, field
only) and icon_fg.png (432x432 RGBA, motif on transparency inside the central
66% safe zone). Drawn at 4x and reduced with LANCZOS for smooth edges.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

FIELD = (0x2F, 0x3B, 0x42)
STONE = (0xD3, 0xDB, 0xE2)
GOLD = (0xE0, 0xA5, 0x26)
SUPERSAMPLE = 4

# Geometry as fractions of the canvas width. Angles are degrees clockwise from
# the right (y grows down). The bead sits on the outer ring; the three smaller
# dots trail outward and clockwise, shrinking, so the motif stays inside 66%.
OUTER_R, INNER_R, RING_W = 0.19, 0.10, 0.05
BEAD_R = 0.052
BEAD_ANGLE = -60.0
TRAIL = [  # (angle, distance from centre, dot radius)
    (-48.0, 0.265, 0.026),
    (-36.0, 0.295, 0.018),
    (-24.0, 0.315, 0.011),
]


def _draw_motif(draw: ImageDraw.ImageDraw, size: int) -> None:
    c = size / 2.0

    def ring(radius: float, width: float) -> None:
        r = radius * size
        half = width * size / 2.0
        draw.ellipse([c - r - half, c - r - half, c + r + half, c + r + half],
                     outline=STONE + (255,), width=int(round(width * size)))

    def dot(angle: float, distance: float, radius: float, colour: tuple) -> None:
        x = c + distance * size * math.cos(math.radians(angle))
        y = c + distance * size * math.sin(math.radians(angle))
        r = radius * size
        draw.ellipse([x - r, y - r, x + r, y + r], fill=colour + (255,))

    ring(OUTER_R, RING_W)
    ring(INNER_R, RING_W)
    dot(BEAD_ANGLE, OUTER_R, BEAD_R, GOLD)
    for angle, distance, radius in TRAIL:
        dot(angle, distance, radius, GOLD)


def _render(canvas: int, background: bool, motif: bool) -> Image.Image:
    big = canvas * SUPERSAMPLE
    # Transparent pixels keep the field colour so edges do not darken when resized.
    base = FIELD + (255,) if background else FIELD + (0,)
    img = Image.new("RGBA", (big, big), base)
    if motif:
        _draw_motif(ImageDraw.Draw(img), big)
    return img.resize((canvas, canvas), Image.LANCZOS)


def main() -> None:
    game_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = sys.argv[1] if len(sys.argv) > 1 else game_dir
    os.makedirs(out, exist_ok=True)
    _render(1024, True, True).convert("RGB").save(os.path.join(out, "icon.png"))
    _render(432, True, False).convert("RGB").save(os.path.join(out, "icon_bg.png"))
    _render(432, False, True).save(os.path.join(out, "icon_fg.png"))
    print("wrote icon.png, icon_bg.png, icon_fg.png to", out)


if __name__ == "__main__":
    main()
