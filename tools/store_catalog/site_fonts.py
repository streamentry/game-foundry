"""Build the web fonts for runlumi.app/games: a small Latin WOFF2 subset plus two for translations.

The site follows the Lumi brand (RunLumi/brand.runlumi DESIGN.md): one family, Geist, for
headings and body. The source is the variable Geist from github.com/google/fonts
(ofl/geist/Geist[wght].ttf, SIL Open Font License 1.1, SHA-256
73894e0448cae90a92b6c2f8732b7bb9acb7b94c418bff559dad4a18e1de9659, fetched 2026-12-19),
vendored in sites/puzzles/theme/font-sources/. The weight axis is limited to 400–700, the
range the stylesheet uses; the licence is copied next to the font.

Latin Extended (Polish, Turkish, Vietnamese) and Cyrillic (Russian) are separate files with their own
unicode-range in site.css, so an English page downloads no more than before. Keep the ranges here and
in site.css the same (test_puzzle_site.py checks). Other scripts use the reader's system fonts.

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
LATIN_EXT = (
    "U+0100-0113,U+0116-012B,U+012E-0137,U+0139-013E,U+0141-0148,U+014A-014D,U+0150-017E,U+018F,"
    "U+0192,U+01A0-01A1,U+01AF-01B0,U+01CD-01CE,U+01E4-01E9,U+0218-021B,U+0237,U+0259,U+0300-0304,"
    "U+0306-030C,U+0312,U+031B,U+0323,U+0326-0328,U+0335-0338,U+1E20-1E21,U+1E80-1E85,U+1E9E,"
    "U+1EA0-1EF9,U+20AA,U+20AC,U+20B1,U+20B4,U+20B9,U+20BD,U+A78B-A78C")
CYRILLIC = (
    "U+0400-045F,U+0462-0463,U+046A-046B,U+0472-0475,U+0490-0493,U+0496-0497,U+049A-049B,U+04A2-04A3,"
    "U+04AE-04B3,U+04B6-04B7,U+04BA-04BB,U+04C0,U+04CF,U+04D8-04D9,U+04E2-04E3,U+04E8-04E9,"
    "U+04EE-04EF,U+2116")
SOURCES = {
    "geist-wght.woff2": ("sites/puzzles/theme/font-sources/Geist-Variable.ttf", {"wght": (400, 700)}, UNICODES),
    "geist-latin-ext.woff2": ("sites/puzzles/theme/font-sources/Geist-Variable.ttf", {"wght": (400, 700)}, LATIN_EXT),
    "geist-cyrillic.woff2": ("sites/puzzles/theme/font-sources/Geist-Variable.ttf", {"wght": (400, 700)}, CYRILLIC),
}
LICENCES = {
    "OFL-Geist.txt": "sites/puzzles/theme/font-sources/OFL-Geist.txt",
}


def build(target: str, source: str, axes: dict | None, unicodes: str) -> None:
    font = TTFont(ROOT / source)
    options = subset.Options()
    options.layout_features = ["kern", "liga", "calt", "lnum", "tnum", "case"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=subset.parse_unicodes(unicodes))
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
    for target, (source, axes, unicodes) in SOURCES.items():
        build(target, source, axes, unicodes)
    for target, source in LICENCES.items():
        shutil.copy(ROOT / source, OUT / target)


if __name__ == "__main__":
    main()
