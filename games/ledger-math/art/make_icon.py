#!/usr/bin/env python3
"""Writes the Ledger: Math Crossword app icons into the game root.

Outputs (relative to this script's game directory):
  icon.png     1024 x 1024, full icon (paper background + ledger card)
  icon_fg.png  432 x 432, adaptive foreground (transparent, card inside the safe zone)
  icon_bg.png  432 x 432, adaptive background (paper with faint green rules)

Original geometric art: a cream ledger card with green rules, a navy "+" and "=",
and an angled red-ink stamp ring. No letters, no third-party assets.
Requires Python 3 and Pillow. Run from anywhere: python3 art/make_icon.py
"""
import os
from PIL import Image, ImageDraw

PAPER = (244, 241, 228, 255)
SHEET = (255, 253, 246, 255)
NAVY = (31, 42, 68, 255)
LEDGER = (47, 107, 79, 255)
RED_INK = (158, 43, 37, 255)
SHADOW = (31, 42, 68, 40)

GAME_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SS = 4  # supersampling factor for smooth edges


def scaled(canvas: int, layer: Image.Image) -> Image.Image:
    return layer.resize((canvas, canvas), Image.LANCZOS)


def draw_background(d: ImageDraw.ImageDraw, unit: float) -> None:
    d.rectangle([0, 0, unit, unit], fill=PAPER)
    rule = (47, 107, 79, 44)
    y = unit * 0.14
    while y < unit:
        d.line([(0, y), (unit, y)], fill=rule, width=max(1, int(unit * 0.006)))
        y += unit * 0.085


def draw_card(img: Image.Image, d: ImageDraw.ImageDraw, unit: float) -> None:
    # Coordinates are fractions of the 432-unit design grid.
    def p(x: float, y: float) -> tuple:
        return (x / 432.0 * unit, y / 432.0 * unit)

    # soft shadow under the card
    off = 6
    d.rounded_rectangle([*p(110, 102 + off), *p(324, 334 + off)], radius=int(unit * 0.05), fill=SHADOW)
    d.rounded_rectangle([*p(108, 100), *p(324, 332)], radius=int(unit * 0.05), fill=SHEET)
    # margin rule and ledger lines
    lw = max(2, int(unit * 0.008))
    d.line([p(138, 116), p(138, 316)], fill=LEDGER, width=lw)
    for yy in (136, 166, 196, 226, 256, 286):
        d.line([p(124, yy), p(308, yy)], fill=(47, 107, 79, 110), width=lw)
    # navy plus and equals, drawn as round-capped strokes
    stroke = max(4, int(unit * 0.030))
    cx, cy, arm = 190.0, 194.0, 22.0
    d.line([p(cx - arm, cy), p(cx + arm, cy)], fill=NAVY, width=stroke)
    d.line([p(cx, cy - arm), p(cx, cy + arm)], fill=NAVY, width=stroke)
    ex = 272.0
    d.line([p(ex - 22, cy - 9), p(ex + 22, cy - 9)], fill=NAVY, width=stroke)
    d.line([p(ex - 22, cy + 9), p(ex + 22, cy + 9)], fill=NAVY, width=stroke)
    # angled red-ink stamp ring (ellipse on its own layer, then rotated)
    ring = Image.new("RGBA", (int(unit), int(unit)), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring)
    rx, ry = 38.0 / 432.0 * unit, 30.0 / 432.0 * unit
    ccx, ccy = p(292, 294)
    rw = max(3, int(unit * 0.017))
    rd.ellipse([ccx - rx, ccy - ry, ccx + rx, ccy + ry], outline=RED_INK[:3] + (235,), width=rw)
    ring = ring.rotate(-16, resample=Image.BICUBIC, center=(ccx, ccy))
    img.alpha_composite(ring)


def render_layer(canvas: int, with_bg: bool, with_card: bool) -> Image.Image:
    big = canvas * SS
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if with_bg:
        draw_background(d, big)
    if with_card:
        draw_card(img, d, big)
    return scaled(canvas, img)


def main() -> None:
    icon = render_layer(1024, with_bg=True, with_card=True)
    icon.convert("RGB").save(os.path.join(GAME_DIR, "icon.png"), optimize=True)
    fg = render_layer(432, with_bg=False, with_card=True)
    fg.save(os.path.join(GAME_DIR, "icon_fg.png"), optimize=True)
    bg = render_layer(432, with_bg=True, with_card=False)
    bg.convert("RGB").save(os.path.join(GAME_DIR, "icon_bg.png"), optimize=True)
    print("wrote icon.png (1024), icon_fg.png (432), icon_bg.png (432) to", GAME_DIR)


if __name__ == "__main__":
    main()
