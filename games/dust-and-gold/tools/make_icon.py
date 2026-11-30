"""Original abstract app-icon art for Dust & Gold. No text, no letters, no numbers, no stock or AI imagery.

A pale sand arc sweeps around a deep umber lacquer field. Across the cleared space a single
bright gold seam runs diagonally, jagged like a kintsugi mend. Writes into the folder given as argv[1] (default: the
game folder):
  icon.png     1024 x 1024 RGB, opaque, full bleed (the OS masks the corners)
  icon_bg.png  432 x 432 RGB, background only
  icon_fg.png  432 x 432 RGBA, motif on transparency, inside the central 66% safe zone
Motifs are drawn at 3x-4x and downscaled with LANCZOS for smooth edges.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

FIELD = (42, 34, 24)        # umber lacquer, #2A2218
SAND = (237, 225, 198)      # pale sand dust, #EDE1C6
GOLD = (212, 169, 58)       # bright gold seam, #D4A93A

R_OUT = 0.30                # outer edge of the dust arc (fraction of canvas)
R_IN = 0.22                 # inner edge of the dust arc
SEAM_A = (0.38, 0.62)       # seam start, lower-left (x right, y down); clear of the arc
SEAM_B = (0.62, 0.38)       # seam end, upper-right
SEAM_STEPS = 5              # 5 segments, 6 points
SEAM_JAG = 0.025            # sideways zigzag of the interior points
SEAM_W = 0.05               # seam width, slightly thicker than the first revision (0.04)
ARC_START, ARC_END = -40.0, 220.0   # degrees, counter-clockwise from the right


def _point(n: int, radius: float, degrees: float) -> tuple:
    rad = math.radians(degrees)
    return (n * (0.5 + radius * math.cos(rad)), n * (0.5 - radius * math.sin(rad)))


def _seam_points(n: int) -> list:
    """Jagged polyline from SEAM_A to SEAM_B; interior points zigzag across the diagonal."""
    (ax, ay), (bx, by) = SEAM_A, SEAM_B
    length = math.hypot(bx - ax, by - ay)
    nx, ny = -(by - ay) / length, (bx - ax) / length   # unit normal to the seam
    points = []
    for i in range(SEAM_STEPS + 1):
        t = i / SEAM_STEPS
        side = 0.0 if i in (0, SEAM_STEPS) else (SEAM_JAG if i % 2 else -SEAM_JAG)
        x = ax + (bx - ax) * t + nx * side
        y = ay + (by - ay) * t + ny * side
        points.append((n * x, n * y))
    return points


def _motif(px: int, ss: int) -> Image.Image:
    """The motif as an RGBA layer of px x px, drawn at ss times the size, then downscaled."""
    n = px * ss
    layer = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)

    steps = 240
    outer = [_point(n, R_OUT, ARC_START + (ARC_END - ARC_START) * i / steps) for i in range(steps + 1)]
    inner = [_point(n, R_IN, ARC_END - (ARC_END - ARC_START) * i / steps) for i in range(steps + 1)]
    draw.polygon(outer + inner, fill=SAND + (255,))
    cap_r = (R_OUT - R_IN) * n / 2.0
    mid = (R_OUT + R_IN) / 2.0
    for angle in (ARC_START, ARC_END):
        x, y = _point(n, mid, angle)
        draw.ellipse([x - cap_r, y - cap_r, x + cap_r, y + cap_r], fill=SAND + (255,))

    seam = _seam_points(n)
    width = SEAM_W * n
    draw.line(seam, fill=GOLD + (255,), width=round(width), joint="curve")
    for x, y in (seam[0], seam[-1]):
        r = width / 2.0
        draw.ellipse([x - r, y - r, x + r, y + r], fill=GOLD + (255,))

    return layer.resize((px, px), Image.LANCZOS)


def main() -> None:
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    os.makedirs(out_dir, exist_ok=True)

    fg_432 = _motif(432, 4)
    fg_432.save(os.path.join(out_dir, "icon_fg.png"))

    bg_432 = Image.new("RGB", (432, 432), FIELD)
    bg_432.save(os.path.join(out_dir, "icon_bg.png"))

    full = Image.new("RGBA", (1024, 1024), FIELD + (255,))
    full.alpha_composite(_motif(1024, 3))
    full.convert("RGB").save(os.path.join(out_dir, "icon.png"))


if __name__ == "__main__":
    main()
