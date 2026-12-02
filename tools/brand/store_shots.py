#!/usr/bin/env python3
"""Capture store screenshots from the REAL build, then compose captioned frames.

raw/         untouched captures (App Store 6.9" 1290x2796 = 430x932 @3x)
framed/      the raw capture scaled onto a brand backdrop with one truthful caption above it (App Store)
framed-play/ the same raw captures framed at 1080x1920 (Google Play rejects phone shots longer than 2:1)
Shots and captions come from tools/brand/shots.json: [[mode, caption], ...] per slug.
Usage: python3 tools/brand/store_shots.py [--play-only] <slug> [slug ...]
  --play-only  re-frame existing raw captures for Play without re-capturing
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).parent))
from brand_kit import BRANDS, backdrop, font, hexc, rounded  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT", "/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot")
SHOTS = json.loads((Path(__file__).parent / "shots.json").read_text())
W, H, K = 430, 932, 3


def capture(slug: str, mode: str, out: Path) -> bool:
    home = tempfile.mkdtemp(prefix="shot-")
    cmd = [GODOT, "--disable-vsync", "--path", str(ROOT / "games" / slug), "--script", str(ROOT / "tools/qa_shot.gd"),
           "--", str(out), mode, str(H), str(W), str(K)]
    subprocess.run(cmd, env={**os.environ, "HOME": home}, capture_output=True, timeout=120)
    return out.exists()


PLAY_SIZE = (1080, 1920)


def frame(slug: str, raw: Path, caption: str, out: Path, size: tuple[int, int] = (W * K, H * K)) -> None:
    b = BRANDS[slug]
    cw, ch = size
    u = cw / (W * K)  # layout unit relative to the App Store canvas
    canvas = backdrop(cw, ch, b)
    d = ImageDraw.Draw(canvas)
    f = font(b["display"], round(104 * u))
    # balanced wrap: one line if it fits, else the two-line split with the shortest longest line
    words = caption.split()
    if d.textlength(caption, font=f) <= cw - 220 * u or len(words) < 2:
        lines = [caption]
    else:
        best = min(range(1, len(words)), key=lambda k: max(d.textlength(" ".join(words[:k]), font=f),
                                                            d.textlength(" ".join(words[k:]), font=f)))
        lines = [" ".join(words[:best]), " ".join(words[best:])]
    y = round(170 * u)
    for ln in lines[:2]:
        tw = d.textlength(ln, font=f)
        d.text(((cw - tw) / 2, y), ln, font=f, fill=hexc(b["ink"]))
        y += round(128 * u)
    shot = Image.open(raw).convert("RGB")
    scale = (ch - y - 150 * u) / shot.height
    sw, sh = int(shot.width * scale), int(shot.height * scale)
    r, pad = round(70 * u), round(80 * u)
    tile = rounded(shot.resize((sw, sh), Image.LANCZOS), r)
    shadow = Image.new("RGBA", (sw + 2 * pad, sh + 2 * pad), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((pad, pad + 10, sw + pad, sh + pad + 10), r, fill=(0, 0, 0, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(36 * u))
    x = (cw - sw) // 2
    top = y + round(60 * u)
    canvas.alpha_composite(shadow, (x - pad, top - pad))
    canvas.alpha_composite(tile, (x, top))
    canvas.convert("RGB").save(out, optimize=True)


def main(argv: list[str]) -> int:
    play_only = "--play-only" in argv
    for slug in [a for a in argv if a != "--play-only"]:
        base = ROOT / "store/assets" / slug / "v1/screenshots"
        for sub in ("raw", "framed", "framed-play"):
            (base / sub).mkdir(parents=True, exist_ok=True)
        for i, (mode, caption) in enumerate(SHOTS[slug], 1):
            name = f"{i:02d}-{mode}.png"
            raw = base / "raw" / name
            if play_only:
                if not raw.exists():
                    print(f"MISSING {slug} {name}")
                    continue
            elif not capture(slug, mode, raw):
                print(f"FAILED {slug} {mode}")
                continue
            else:
                frame(slug, raw, caption, base / "framed" / name)
            frame(slug, raw, caption, base / "framed-play" / name, PLAY_SIZE)
            print(f"shot {slug} {i:02d} {mode}: {Image.open(raw).size}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
