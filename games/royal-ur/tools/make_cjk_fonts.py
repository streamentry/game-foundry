"""Build the small Chinese fonts Royal Game of Ur bundles (iOS gives Godot no readable Chinese font).

Takes Noto Sans SC / TC variable fonts (SIL OFL 1.1, from github.com/google/fonts), fixes
the weight at 400 and keeps only the characters the game's Chinese text uses, plus ASCII
and the language names written in Han characters (the language list shows them).
Rerun after changing i18n/ui/zh_Hans.json or zh_Hant.json.

Needs fonttools (dev machine only, not shipped):
  python tools/make_cjk_fonts.py --sc "NotoSansSC[wght].ttf" --tc "NotoSansTC[wght].ttf"
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

GAME = Path(__file__).resolve().parents[1]
ASCII = "".join(chr(c) for c in range(0x20, 0x7F))
EXTRA = "…·✓—–‘’“”×简体中文繁體日本語"  # language-list names in Han characters
TARGETS = {"sc": ("zh_Hans", "NotoSansSC-Ur.ttf"), "tc": ("zh_Hant", "NotoSansTC-Ur.ttf")}


def build(source: Path, lang: str, out: Path) -> None:
    table = json.loads((GAME / "i18n" / "ui" / f"{lang}.json").read_text(encoding="utf-8"))
    font = TTFont(source)
    if "fvar" in font:
        font = instancer.instantiateVariableFont(font, {"wght": 400})
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(text=ASCII + EXTRA + "".join(table.values()))
    subsetter.subset(font)
    font.save(out)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--sc", type=Path, required=True, help="Noto Sans SC variable font")
    parser.add_argument("--tc", type=Path, required=True, help="Noto Sans TC variable font")
    args = parser.parse_args()
    for key, (lang, name) in TARGETS.items():
        out = GAME / "fonts" / name
        build(getattr(args, key), lang, out)
        print(f"fonts/{name}: {out.stat().st_size // 1024} KB for {lang}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
