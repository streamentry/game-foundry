"""Build the two web fonts for runlumi.app/games as small Latin WOFF2 subsets.

Pairing: Fraunces (display serif, headings only, one static instance) with Atkinson
Hyperlegible (body text, designed by the Braille Institute for legibility at small sizes).
Both are SIL Open Font License fonts already vendored by the games; the licences are
copied next to the fonts.

Needs fontTools and brotli (pip install fonttools brotli). Outputs are committed, so the
site build and CI never need them.
Usage: python3 tools/store_catalog/site_fonts.py
"""
from __future__ import annotations

import shutil

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

from site_content import ROOT

OUT = ROOT / "sites" / "puzzles" / "theme" / "fonts"
UNICODES = "U+0020-007E,U+00A0-00FF,U+2013-2014,U+2018-201D,U+2022,U+2026,U+2032-2033,U+203A,U+2190-2193,U+2212"
SOURCES = {
    "fraunces-600.woff2": ("games/daily-fill-in/fonts/Fraunces-Variable.ttf",
                           {"wght": 600, "opsz": 96, "SOFT": 50, "WONK": 0}),
    "atkinson-400.woff2": ("games/backgammon-table/fonts/AtkinsonHyperlegible-Regular.ttf", None),
    "atkinson-700.woff2": ("games/backgammon-table/fonts/AtkinsonHyperlegible-Bold.ttf", None),
}
LICENCES = {
    "OFL-Fraunces.txt": "games/daily-fill-in/fonts/OFL-Fraunces.txt",
    "OFL-Atkinson.txt": "games/backgammon-table/fonts/OFL-Atkinson.txt",
}


def build(target: str, source: str, axes: dict | None) -> None:
    font = TTFont(ROOT / source)
    if axes:
        present = {axis.axisTag for axis in font["fvar"].axes}
        font = instancer.instantiateVariableFont(font, {k: v for k, v in axes.items() if k in present})
    options = subset.Options()
    options.flavor = "woff2"
    options.layout_features = ["kern", "liga", "calt", "lnum", "tnum", "case"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=subset.parse_unicodes(UNICODES))
    subsetter.subset(font)
    font.flavor = "woff2"
    font.save(OUT / target)
    print(target, (OUT / target).stat().st_size, "bytes")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for target, (source, axes) in SOURCES.items():
        build(target, source, axes)
    for target, source in LICENCES.items():
        shutil.copy(ROOT / source, OUT / target)


if __name__ == "__main__":
    main()
