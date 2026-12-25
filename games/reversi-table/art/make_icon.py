#!/usr/bin/env python3
"""Renders the Reversi Table icon art: a bone disc in mid-flip above an ink one on the felt.

A small signed-distance ray marcher (numpy + Pillow, no third-party art). Colours are the
DESIGN.md tokens. Output: store/assets/reversi-table/concepts/icon-v1.png (1024, full bleed);
tools/brand/brand_kit.py makes the launcher icons and store graphics from it.
Usage: python3 games/reversi-table/art/make_icon.py [size]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "store/assets/reversi-table/concepts/icon-v1.png"
SUPER = 2
RADIUS, HALF_THICK, ROUND = 1.0, 0.215, 0.075
CENTRE = np.array([-0.27, 0.27, 1.25])
CELL = 1.40
LIGHT = np.array([-0.50, 0.62, 0.90])


def rgb(h):
    """sRGB hex to linear light."""
    c = np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.0
    return c ** 2.2


BONE, INK, FELT, LINE = rgb("#F3EEE2"), rgb("#1A1D23"), rgb("#3B7665"), rgb("#234A3F")
LAMP, WALNUT = rgb("#F5D36B"), rgb("#2E2420")


def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


# The disc's own axes: its bone face leans towards the lamp, its ink face shows below right.
AXIS = unit(np.array([-0.44, 0.52, 0.56]))
LIGHT = unit(LIGHT)


UP = np.array([0.0, 0.0, 1.0])
FLAT = np.array([0.46, -0.44, HALF_THICK])  # the ink disc that lies on the board


def rounded(p, centre, axis):
    q = p - centre
    h = q @ axis
    r = np.sqrt(np.maximum((q * q).sum(-1) - h * h, 0.0))
    dx, dy = r - (RADIUS - ROUND), np.abs(h) - (HALF_THICK - ROUND)
    return np.minimum(np.maximum(dx, dy), 0) + np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) - ROUND


def disc(p):
    return np.minimum(rounded(p, CENTRE, AXIS), rounded(p, FLAT, UP))


def shade(size):
    n = size * SUPER
    a = (np.arange(n) + 0.5) / n * 2 - 1
    x, y = np.meshgrid(a * 1.70, -a * 1.70)
    origin = np.stack([x, y, np.full_like(x, 3.0)], -1).reshape(-1, 3)
    down = np.array([0.0, 0.0, -1.0])
    t = np.zeros(len(origin))
    for _ in range(48):
        t = np.minimum(t + disc(origin + t[:, None] * down), 3.0)
    hit = t < 2.995
    out = np.zeros((len(origin), 3))

    # Felt: a soft nap, four broad squares, shadow of the disc, light falling off from the lamp.
    p = origin.copy()
    p[:, 2] = 0.0
    rng = np.random.default_rng(8)
    nap = np.asarray(Image.fromarray((rng.random((n // 2, n // 2)) * 255).astype("uint8")).resize((n, n), 2)).reshape(-1) / 255.0
    base = FELT * (0.93 + 0.14 * nap[:, None])
    for k in (0, 1):
        away = np.abs((p[:, k] + 0.5 * CELL) % CELL - 0.5 * CELL)
        line = np.clip((0.024 - away) / 0.008, 0, 1)[:, None]
        base = base * (1 - line) + LINE * line
    lit, s = np.ones(len(p)), np.full(len(p), 0.04)
    for _ in range(36):
        d = disc(p + s[:, None] * LIGHT)
        lit = np.minimum(lit, np.clip(7.0 * d / s, 0, 1))
        s += np.clip(d, 0.03, 0.25)
    glow = np.clip(1.32 - 0.40 * np.hypot(p[:, 0] + 0.85, p[:, 1] - 0.95), 0.34, 1.3)
    out[:] = base * (0.30 + 0.86 * lit[:, None]) * glow[:, None]

    # Disc: bone above the seam, ink below it, a soft lamp highlight and a warm rim.
    q = (origin + t[:, None] * down)[hit]
    e = 1e-3
    normal = unit(np.stack([disc(q + e * np.eye(3)[k]) - disc(q - e * np.eye(3)[k]) for k in range(3)], -1))
    flat = rounded(q, FLAT, UP) < rounded(q, CENTRE, AXIS)
    axis = np.where(flat[:, None], UP, AXIS)
    centre = np.where(flat[:, None], FLAT, CENTRE)
    side = ((q - centre) * axis).sum(-1)
    seam = np.clip(np.where(flat, -side, side) / 0.006 + 0.5, 0, 1)[:, None]
    colour = INK * (1 - seam) + BONE * seam
    diffuse = np.clip(normal @ LIGHT, 0, 1)[:, None]
    half = unit(LIGHT + np.array([0, 0, 1.0]))
    gloss = np.clip(normal @ half, 0, 1)[:, None]
    bounce = np.clip(-normal @ LIGHT, 0, 1)[:, None] * FELT * 0.12
    edge = np.clip(1 - np.abs((normal * axis).sum(-1)), 0, 1)[:, None]
    warm = np.array([1.0, 0.955, 0.86])
    col = colour * (0.30 + 0.76 * diffuse * warm) + LAMP * (0.14 * gloss ** 26 * (0.15 + 0.85 * seam) + 0.55 * edge * gloss ** 9) + bounce
    # A shallow turned groove on the face, as on a real disc.
    r = np.sqrt(np.maximum(((q - centre) ** 2).sum(-1) - side ** 2, 0))
    groove = np.exp(-((r - 0.77) / 0.012) ** 2)[:, None] * (1 - edge)
    # The flying disc shades the one below it.
    near, reach = np.ones(len(q)), np.full(len(q), 0.05)
    for _ in range(30):
        d = rounded(q + reach[:, None] * LIGHT, CENTRE, AXIS)
        near = np.minimum(near, np.clip(6.0 * d / reach, 0, 1))
        reach += np.clip(d, 0.03, 0.25)
    near = np.where(flat, near, 1.0)[:, None]
    ink_top = (flat & (side > 0))[:, None]
    ring = np.exp(-((r - 0.77) / 0.016) ** 2)[:, None] * ink_top
    out[hit] = col * (1 - 0.20 * groove * ~ink_top) * (0.45 + 0.55 * near) + BONE * 0.55 * ring * (0.5 + 0.5 * near)

    corner = np.clip(((origin[:, 0] - origin[:, 1]) - 3.02) / 0.012, 0, 1)[:, None]
    grain = 0.85 + 0.3 * np.sin(origin[:, 0] * 9 + origin[:, 1] * 38 + 3 * nap)[:, None] ** 2
    out = out * (1 - corner) + WALNUT * 1.5 * grain * corner
    img = (np.clip(out, 0, 1) ** (1 / 2.2) * 255).reshape(n, n, 3).astype("uint8")
    return Image.fromarray(img).resize((size, size), Image.LANCZOS)


if __name__ == "__main__":
    px = int(sys.argv[1]) if len(sys.argv) > 1 else 1024
    target = OUT if px == 1024 else Path(sys.argv[2])
    target.parent.mkdir(parents=True, exist_ok=True)
    shade(px).save(target)
    print("wrote", target)
