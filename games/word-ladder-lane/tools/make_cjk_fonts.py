"""Build the small Chinese fonts Word Ladder Lane bundles (iOS gives Godot no readable Chinese font).

Takes Noto Sans SC / TC variable fonts (SIL OFL 1.1, from github.com/google/fonts), fixes
the weight at 400 and keeps only the characters the game's Chinese text uses, plus ASCII,
the maths signs the help sheet draws and the language names written in Han characters
(the language list shows them). Rerun after changing the zh_Hans or zh_Hant column of
i18n/strings.csv. Missing Chinese characters show as boxes on the device, so rerun before
shipping any Chinese text change.

Needs fonttools (dev machine only, not shipped):
  python3 tools/make_cjk_fonts.py --sc "NotoSansSC[wght].ttf" --tc "NotoSansTC[wght].ttf"
"""
from __future__ import annotations

import argparse
import csv
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

GAME = Path(__file__).resolve().parents[1]
OUT = GAME / "fonts"
TABLE = GAME / "i18n" / "strings.csv"
ASCII = "".join(chr(c) for c in range(0x20, 0x7F))
# Language-list names in Han characters, and the signs the help sheet draws (− ≠ ✕ × …).
EXTRA = "…·✓—–‘’“”×−≠✕简体中文繁體日本語"
TARGETS = {"sc": ("zh_Hans", "NotoSansSC-Ladder.ttf"), "tc": ("zh_Hant", "NotoSansTC-Ladder.ttf")}


def used_text(lang: str) -> str:
    with TABLE.open(encoding="utf-8", newline="") as handle:
        rows = list(csv.DictReader(handle))
    if not rows or lang not in rows[0]:
        raise SystemExit(f"{TABLE.relative_to(GAME)} has no {lang} column yet")
    return ASCII + EXTRA + "".join(row[lang] or "" for row in rows)


def build(source: Path, lang: str, out_name: str) -> Path:
    font = TTFont(source)
    if "fvar" in font:
        font = instancer.instantiateVariableFont(font, {"wght": 400})
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(text=used_text(lang))
    subsetter.subset(font)
    OUT.mkdir(parents=True, exist_ok=True)
    out = OUT / out_name
    font.save(out)
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--sc", type=Path, required=True, help="Noto Sans SC variable font")
    parser.add_argument("--tc", type=Path, required=True, help="Noto Sans TC variable font")
    args = parser.parse_args()
    for key, source in (("sc", args.sc), ("tc", args.tc)):
        lang, name = TARGETS[key]
        out = build(source, lang, name)
        print(f"{out.relative_to(GAME)}: {out.stat().st_size // 1024} KB for {lang}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
