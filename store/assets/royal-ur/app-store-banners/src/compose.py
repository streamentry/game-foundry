"""Export both App Store banners from the Codex-painted pictures beside this file (src/*-bg.png, prompts
beside them; each was refined from its *-reference.png). No words, so one file serves every language.
Usage: python3 compose.py"""
from pathlib import Path

from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent


def export(source: str, size: tuple[int, int], zoom: float, left: float, top: float, name: str) -> None:
    """Scale the painting to cover `size` times `zoom`; left and top (0 to 1) place the crop."""
    art = Image.open(HERE / source).convert("RGB")
    scale = max(size[0] / art.width, size[1] / art.height) * zoom
    art = art.resize((round(art.width * scale), round(art.height * scale)), Image.LANCZOS)
    x, y = round((art.width - size[0]) * left), round((art.height - size[1]) * top)
    art = art.crop((x, y, x + size[0], y + size[1]))
    art.filter(ImageFilter.UnsharpMask(radius=2, percent=60, threshold=2)).save(HERE.parent / name, optimize=True)


export("header-bg.png", (3840, 1646), 1.0, 0.5, 0.5, "header-3840x1646.png")
export("search-bg.png", (3840, 2560), 1.12, 0.5, 0.45, "search-3840x2560.png")
