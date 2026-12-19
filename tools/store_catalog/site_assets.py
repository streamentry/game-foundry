"""Images for runlumi.app/games: page-sized icons, screenshots and social preview cards.

The old site served each 1024 px store icon (up to 1.7 MB) at 72 px. This writes:
- <slug>/icon.png        512 px, kept at the old URL for store links and structured data
- <slug>/icon-192.webp   what the pages show (72 to 112 CSS px, sharp on 2x screens)
- <slug>/og.jpg          1200x630 share card: the Play feature graphic when there is one
- <slug>/shot-N.webp     up to four real-build store screenshots, 600 px wide
- og.jpg, <category>/og.jpg   icon collages for the home and category pages

Screenshot sources, in order: store/assets/<slug>/v1/screenshots/framed (captions from
tools/brand/shots.json), raw store captures in $STORE_OUT/<slug>/shots/apple, then real-build
captures in store/assets/<slug>/web (tools/store_catalog/site_capture.py). Outputs are committed, so CI needs no
Pillow. Each output is rebuilt only when the hash of its sources and text changes
(sites/puzzles/data/assets.json), so a fresh clone or an mtime change rebuilds nothing and a
reordered or removed source is always picked up. When a game's screenshot sources are not on
this machine (the external store drive is missing), its committed screenshots are kept.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from site_content import ROOT
from site_model import Shot

PUBLIC = ROOT / "sites" / "puzzles" / "public"
SHOTS_JSON = ROOT / "tools" / "brand" / "shots.json"
STORE_OUT = Path(os.environ.get("STORE_OUT", "/Volumes/SSD/game-foundry-store"))
SHOT_WIDTH = 600
MAX_SHOTS = 4
OG_SIZE = (1200, 630)
PAPER = (247, 242, 232)
INK = (29, 36, 48)
DISPLAY_FONT = ROOT / "games" / "daily-fill-in" / "fonts" / "Fraunces-Variable.ttf"
MANIFEST = ROOT / "sites" / "puzzles" / "data" / "assets.json"
RECIPE = "2026-12-19"  # bump when an image recipe changes, to rebuild every output

_manifest: dict[str, str] = json.loads(MANIFEST.read_text()) if MANIFEST.is_file() else {}
_file_hashes: dict[Path, str] = {}


def _hash_file(path: Path) -> str:
    if path not in _file_hashes:
        _file_hashes[path] = hashlib.sha256(path.read_bytes()).hexdigest()
    return _file_hashes[path]


def _key(sources: list[Path], *text: str) -> str:
    parts = [RECIPE, *text, *(_hash_file(source) for source in sources)]
    return hashlib.sha256("\x1f".join(parts).encode()).hexdigest()[:20]


def _stale(target: Path, key: str) -> bool:
    return not target.exists() or _manifest.get(target.relative_to(PUBLIC).as_posix()) != key


def _record(target: Path, key: str) -> None:
    _manifest[target.relative_to(PUBLIC).as_posix()] = key


def save_manifest() -> None:
    """Write the manifest, dropping entries for files that no longer exist."""
    kept = {path: key for path, key in _manifest.items() if (PUBLIC / path).exists()}
    MANIFEST.write_text(json.dumps(kept, indent=1, sort_keys=True) + "\n")


def icons(slug: str) -> None:
    source = ROOT / "games" / slug / "icon.png"
    out = PUBLIC / slug
    out.mkdir(parents=True, exist_ok=True)
    png, webp = out / "icon.png", out / "icon-192.webp"
    key = _key([source])
    if _stale(png, key) or _stale(webp, key):
        image = Image.open(source).convert("RGBA")
        large = image.resize((512, 512), Image.LANCZOS)
        if large.getextrema()[3][0] == 255:  # opaque: a 256-colour palette keeps it sharp at a fifth of the size
            large = large.convert("RGB").quantize(colors=256, method=Image.Quantize.MEDIANCUT,
                                                  dither=Image.Dither.FLOYDSTEINBERG)
        large.save(png, optimize=True)
        image.resize((192, 192), Image.LANCZOS).save(webp, "WEBP", quality=86, method=6)
        _record(png, key)
        _record(webp, key)


WEB_CAPTIONS = {"launch": "the first screen on a fresh install", "mid": "a puzzle in progress",
                "solved": "a solved puzzle"}


def _web_captures(slug: str) -> list[tuple[Path, str]]:
    """Real-build captures from tools/store_catalog/site_capture.py, for games with no store shots here."""
    folder = ROOT / "store" / "assets" / slug / "web"
    files = sorted(folder.glob("*.png")) if folder.is_dir() else []
    return [(path, WEB_CAPTIONS.get(path.stem.split("-", 1)[-1], "")) for path in files[:MAX_SHOTS]]


def _shot_sources(slug: str) -> list[tuple[Path, str]] | None:
    """Framed store shots with captions, else the store's raw captures, else committed web
    captures; None when only the (unmounted) store drive could have them."""
    captions = {}
    data = json.loads(SHOTS_JSON.read_text()) if SHOTS_JSON.is_file() else {}
    for mode, caption in data.get(slug, []):
        captions[mode] = caption
    framed = ROOT / "store" / "assets" / slug / "v1" / "screenshots" / "framed"
    files = sorted(framed.glob("*.png")) if framed.is_dir() else []
    if files:
        out = []
        for path in files[:MAX_SHOTS]:
            mode = path.stem.split("-", 1)[-1]
            out.append((path, captions.get(mode, "")))
        return out
    raw = STORE_OUT / slug / "shots" / "apple"
    raw_files = sorted(raw.glob("*.png"))[:MAX_SHOTS] if raw.is_dir() else []
    if raw_files:
        return [(path, "") for path in raw_files]
    web = _web_captures(slug)
    if web:
        return web
    return None if not STORE_OUT.is_dir() else []


def _kept_shots(out_dir: Path, name: str) -> tuple[Shot, ...]:
    existing = sorted(out_dir.glob("shot-*.webp"), key=lambda path: int(path.stem.split("-")[1]))
    shots = []
    for index, path in enumerate(existing, start=1):
        with Image.open(path) as written:
            width, height = written.size
        shots.append(Shot(path=path.name, width=width, height=height,
                          alt=f"{name}, screenshot {index} of {len(existing)} from the game"))
    return tuple(shots)


def screenshots(slug: str, name: str) -> tuple[Shot, ...]:
    out_dir = PUBLIC / slug
    sources = _shot_sources(slug)
    if sources is None:
        print(f"warning: {STORE_OUT} is not mounted; keeping the committed screenshots of {slug}")
        return _kept_shots(out_dir, name)
    shots = []
    for index, (source, caption) in enumerate(sources, start=1):
        target = out_dir / f"shot-{index}.webp"
        key = _key([source])
        if _stale(target, key):
            image = Image.open(source).convert("RGB")
            height = round(image.height * SHOT_WIDTH / image.width)
            image.resize((SHOT_WIDTH, height), Image.LANCZOS).save(target, "WEBP", quality=80, method=6)
            _record(target, key)
        with Image.open(target) as written:
            width, height = written.size
        alt = f"{name}: {caption}" if caption else f"{name}, screenshot {index} of {len(sources)} from the game"
        shots.append(Shot(path=target.name, width=width, height=height, alt=alt))
    for extra in sorted(out_dir.glob("shot-*.webp")):
        if int(extra.stem.split("-")[1]) > len(sources):
            extra.unlink()
    return tuple(shots)


def _font(size: int) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(DISPLAY_FONT), size)
    try:
        font.set_variation_by_axes([96, 600, 50, 0])  # opsz, wght, SOFT, WONK
    except (OSError, ValueError):
        pass
    return font


def _card(title: str, subtitle: str, icons_in: list[Path], target: Path) -> None:
    card = Image.new("RGB", OG_SIZE, PAPER)
    draw = ImageDraw.Draw(card)
    draw.text((72, 70), title, font=_font(64), fill=INK)
    draw.text((72, 158), subtitle, font=_font(32), fill=(91, 100, 114))
    size, gap, x0, y0 = 132, 24, 72, 260
    per_row = 7
    for index, icon in enumerate(icons_in[:per_row * 2]):
        row, col = divmod(index, per_row)
        image = Image.open(icon).convert("RGBA").resize((size, size), Image.LANCZOS)
        mask = Image.new("L", (size, size), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, size, size), radius=30, fill=255)
        card.paste(image, (x0 + col * (size + gap), y0 + row * (size + gap)), mask)
    card.save(target, "JPEG", quality=84, optimize=True, progressive=True)


def game_card(slug: str, name: str, subtitle: str) -> bool:
    """Share card for a game page. Returns True when one exists."""
    target = PUBLIC / slug / "og.jpg"
    feature = ROOT / "store" / "assets" / slug / "v1" / "play-feature-1024x500.png"
    icon = ROOT / "games" / slug / "icon.png"
    if feature.is_file():
        key = _key([feature])
        if _stale(target, key):
            image = Image.open(feature).convert("RGB")
            card = Image.new("RGB", OG_SIZE, image.getpixel((2, 2)))
            scaled = image.resize((1200, round(500 * 1200 / 1024)), Image.LANCZOS)
            card.paste(scaled, (0, (OG_SIZE[1] - scaled.height) // 2))
            card.save(target, "JPEG", quality=84, optimize=True, progressive=True)
            _record(target, key)
        return True
    key = _key([icon], name, subtitle)
    if _stale(target, key):
        _card(name, subtitle, [icon], target)
        _record(target, key)
    return True


def collage(target: Path, title: str, subtitle: str, slugs: list[str]) -> None:
    sources = [ROOT / "games" / slug / "icon.png" for slug in slugs]
    key = _key(sources, title, subtitle)
    target.parent.mkdir(parents=True, exist_ok=True)
    if _stale(target, key):
        _card(title, subtitle, sources, target)
        _record(target, key)
