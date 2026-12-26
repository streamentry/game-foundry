#!/usr/bin/env python3
"""Build each game's brand kit from its chosen icon art + its own fonts and palette.

Inputs : store/assets/<slug>/concepts/<icon>.png (chosen in tools/brand/brands.json)
Outputs: games/<slug>/icon.png            1024 RGB (App Store / Godot icon, no alpha)
         games/<slug>/icon_bg.png         432 adaptive background (full art)
         games/<slug>/icon_fg.png         432 transparent adaptive foreground
         store/assets/<slug>/v1/icon-1024.png
         store/assets/<slug>/v1/play-icon-512.png
         store/assets/<slug>/v1/play-feature-1024x500.png   (Google Play feature graphic)
         store/assets/<slug>/v1/lockup-1600x600.png          (icon + wordmark + tagline)

Wordmarks are set in the game's own (OFL) display font so brand and UI agree.
Usage: python3 tools/brand/brand_kit.py [slug ...]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
BRANDS = json.loads((Path(__file__).parent / "brands.json").read_text())


def hexc(c: str) -> tuple[int, int, int]:
    c = c.lstrip("#")
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def font(spec: dict, px: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(ROOT / spec["path"]), px)
    if spec.get("weight"):
        try:
            axes = f.get_variation_axes()
            vals = []
            for a in axes:
                name = a.get("name", b"")
                name = name.decode() if isinstance(name, bytes) else str(name)
                if name.lower().startswith("weight"):
                    vals.append(spec["weight"])
                else:
                    vals.append(spec.get("axes", {}).get(name, a.get("default", a["minimum"])))
            f.set_variation_by_axes(vals)
        except (OSError, AttributeError):
            pass
    return f


def rounded(img: Image.Image, radius: int) -> Image.Image:
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, img.size[0] - 1, img.size[1] - 1), radius, fill=255)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img.convert("RGBA"), (0, 0), mask)
    return out


def shadowed(canvas: Image.Image, tile: Image.Image, at: tuple[int, int], blur: int = 28, alpha: int = 90) -> None:
    sh = Image.new("RGBA", (tile.size[0] + blur * 4, tile.size[1] + blur * 4), (0, 0, 0, 0))
    a = tile.split()[3].point(lambda v: v * alpha // 255)
    sh.paste((0, 0, 0, 255), (blur * 2, blur * 2), a)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    canvas.alpha_composite(sh, (at[0] - blur * 2, at[1] - blur * 2 + blur // 2))
    canvas.alpha_composite(tile, at)


def photo_backdrop(w: int, h: int, b: dict) -> Image.Image:
    """The game's own header art, cropped to fill, shaded with `bg` where the words go:
    on the left of a wide picture, at the top of a tall one."""
    art = Image.open(ROOT / b["photo"]).convert("RGB")
    scale = max(w / art.width, h / art.height)
    art = art.resize((max(w, round(art.width * scale)), max(h, round(art.height * scale))), Image.LANCZOS)
    left, top = art.width - w, (art.height - h) // 2  # the lively side of the art is on the right
    art = art.crop((left, top, left + w, top + h))
    if h > w:  # behind a phone picture: soft, so the game stays the sharpest thing (and files stay small)
        art = art.filter(ImageFilter.GaussianBlur(w / 270))
    wide = w > h
    ramp = Image.linear_gradient("L")  # black at the top, white at the bottom
    ramp = (ramp.rotate(90) if wide else ramp).resize((w, h))
    # Wide: solid under the icon and title, clearing over the last quarter. Tall: solid under the caption.
    shade = (lambda v: round(238 - 205 * max(0.0, (v / 255 - 0.62) / 0.38) ** 1.3)) if wide else (lambda v: round(238 - 110 * v / 255))
    mask = ramp.point(shade)
    return Image.composite(Image.new("RGB", (w, h), hexc(b["bg"])), art, mask).convert("RGBA")


def backdrop(w: int, h: int, b: dict) -> Image.Image:
    if b.get("photo"):
        return photo_backdrop(w, h, b)
    top, bot = hexc(b["bg"]), hexc(b.get("bg2", b["bg"]))
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        k = y / max(h - 1, 1)
        d.line([(0, y), (w, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * k) for i in range(3)) + (255,))
    return img


def wordmark(canvas: Image.Image, b: dict, x: int, y: int, size: int, max_w: int) -> int:
    d = ImageDraw.Draw(canvas)
    f = font(b["display"], size)
    while d.textlength(b["name"], font=f) > max_w and size > 40:
        size -= 4
        f = font(b["display"], size)
    d.text((x, y), b["name"], font=f, fill=hexc(b["ink"]))
    bbox = d.textbbox((x, y), b["name"], font=f)
    ty = bbox[3] + int(size * 0.28)
    tf = font(b["text"], max(26, int(size * 0.36)))
    d.text((x, ty), b["tagline"], font=tf, fill=hexc(b.get("muted", b["ink"])))
    # accent rule
    d.rounded_rectangle((x, ty - int(size * 0.17), x + int(size * 0.9), ty - int(size * 0.17) + 6), 3, fill=hexc(b["accent"]))
    return ty


def build(slug: str) -> None:
    b = BRANDS[slug]
    src = ROOT / "store" / "assets" / slug / "concepts" / b["icon"]
    art = Image.open(src).convert("RGB")
    if art.size != (1024, 1024):
        art = art.resize((1024, 1024), Image.LANCZOS)
    game = ROOT / "games" / slug
    out = ROOT / "store" / "assets" / slug / "v1"
    out.mkdir(parents=True, exist_ok=True)
    if b.get("apply_to_game", True):
        art.save(game / "icon.png", optimize=True)
        art.resize((432, 432), Image.LANCZOS).save(game / "icon_bg.png", optimize=True)
        Image.new("RGBA", (432, 432), (0, 0, 0, 0)).save(game / "icon_fg.png")
    art.save(out / "icon-1024.png", optimize=True)
    art.resize((512, 512), Image.LANCZOS).save(out / "play-icon-512.png", optimize=True)

    # Play feature graphic 1024x500 (no alpha). Keep key content inside the centre safe area.
    fg = backdrop(1024, 500, b)
    tile = rounded(art.resize((300, 300), Image.LANCZOS), 66)
    shadowed(fg, tile, (86, 100))
    wordmark(fg, b, 440, 150, 84, 540)
    fg.convert("RGB").save(out / "play-feature-1024x500.png", optimize=True)

    # Lockup 1600x600 for site, press kit and screenshot frames.
    lk = backdrop(1600, 600, b)
    tile = rounded(art.resize((400, 400), Image.LANCZOS), 88)
    shadowed(lk, tile, (110, 100))
    wordmark(lk, b, 600, 190, 120, 900)
    lk.convert("RGB").save(out / "lockup-1600x600.png", optimize=True)
    print(f"brand {slug}: icon + adaptive + feature + lockup")


def main(argv: list[str]) -> int:
    slugs = argv or list(BRANDS)
    missing = [s for s in slugs if not (ROOT / "store/assets" / s / "concepts" / BRANDS[s]["icon"]).exists()]
    for s in missing:
        print(f"skip {s}: icon art not chosen/generated yet")
    for s in slugs:
        if s not in missing:
            build(s)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
