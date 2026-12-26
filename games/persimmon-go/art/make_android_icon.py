#!/usr/bin/env python3
"""Android icon layers. Launchers show the middle two thirds, so the picture is set at 300 of 432
pixels, its edge faded into the same dark ground; the front layer is empty. Run after
tools/brand/brand_kit.py, which overwrites both."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[3]
GAME = ROOT / "games/persimmon-go"
art = Image.open(ROOT / "store/assets/persimmon-go/concepts/icon-v1.png").convert("RGB")
corner = art.crop((0, 0, 120, 120)).resize((1, 1), Image.BOX).getpixel((0, 0))
ground = Image.new("RGB", (432, 432), corner)
mask = Image.new("L", (300, 300), 0)
ImageDraw.Draw(mask).rectangle([9, 9, 290, 290], fill=255)
ground.paste(art.resize((300, 300), Image.LANCZOS), (66, 66), mask.filter(ImageFilter.GaussianBlur(5)))
ground.save(GAME / "icon_bg.png")
Image.new("RGBA", (432, 432), (0, 0, 0, 0)).save(GAME / "icon_fg.png")
