"""Build the web font for runlumi.app/games as a small Latin WOFF2 subset.

The site follows the Lumi brand (RunLumi/brand.runlumi DESIGN.md): one family, Geist, for
headings and body. The source is the variable Geist from github.com/google/fonts
(ofl/geist/Geist[wght].ttf, SIL Open Font License 1.1, SHA-256
73894e0448cae90a92b6c2f8732b7bb9acb7b94c418bff559dad4a18e1de9659, fetched 2026-12-19),
vendored in sites/puzzles/theme/font-sources/. The weight axis is limited to 400–700, the
range the stylesheet uses; the licence is copied next to the font.

The games keep their own fonts; this file only serves the catalog site.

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

THEME = ROOT / "sites" / "puzzles" / "theme"
OUT = THEME / "fonts"
UNICODES = "U+0020-007E,U+00A0-00FF,U+2013-2014,U+2018-201D,U+2022,U+2026,U+2032-2033,U+203A,U+2190-2193,U+2212"
SOURCES = {
    "geist-wght.woff2": ("sites/puzzles/theme/font-sources/Geist-Variable.ttf", {"wght": (400, 700)}),
}
LICENCES = {
    "OFL-Geist.txt": "sites/puzzles/theme/font-sources/OFL-Geist.txt",
}


def build(target: str, source: str, axes: dict | None) -> None:
    font = TTFont(ROOT / source)
    options = subset.Options()
    options.layout_features = ["kern", "liga", "calt", "lnum", "tnum", "case"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=subset.parse_unicodes(UNICODES))
    subsetter.subset(font)  # before instancing: fontTools 4.69 fails on gvar the other way round
    if axes:
        present = {axis.axisTag for axis in font["fvar"].axes}
        font = instancer.instantiateVariableFont(font, {k: v for k, v in axes.items() if k in present})
    font.flavor = "woff2"
    font.save(OUT / target)
    print(target, (OUT / target).stat().st_size, "bytes")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    keep = set(SOURCES) | set(LICENCES)
    for old in OUT.iterdir():
        if old.name not in keep:
            old.unlink()
    for target, (source, axes) in SOURCES.items():
        build(target, source, axes)
    for target, source in LICENCES.items():
        shutil.copy(ROOT / source, OUT / target)


if __name__ == "__main__":
    main()
