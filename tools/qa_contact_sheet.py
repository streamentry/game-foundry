#!/usr/bin/env python3
"""Contact sheet of the ten qa_capture.gd shots for one text scale.

Usage: python3 tools/qa_contact_sheet.py <shot dir> <out.png> <t100|t150>
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

WIDTHS: tuple[int, ...] = (320, 375, 414, 768, 1024)
CELL: int = 300
LABEL: int = 16


def build(src: Path, out: Path, scale_tag: str) -> int:
    """Write the sheet and return how many shots were found."""
    names = [f"w{w}_{o}_{scale_tag}.png" for w in WIDTHS for o in ("port", "land")]
    sheet = Image.new("RGB", (len(WIDTHS) * CELL, 2 * (CELL + LABEL)), "white")
    draw = ImageDraw.Draw(sheet)
    found = 0
    for i, name in enumerate(names):
        path = src / name
        if not path.exists():
            continue
        shot = Image.open(path).convert("RGB")
        shot.thumbnail((CELL - 6, CELL - 6))
        x = (i // 2) * CELL + 3
        y = (i % 2) * (CELL + LABEL) + LABEL
        sheet.paste(shot, (x, y))
        draw.text((x, y - LABEL + 2), name[:-4], fill="black")
        found += 1
    sheet.save(out)
    return found


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2
    found = build(Path(argv[0]), Path(argv[1]), argv[2])
    print(f"sheet {argv[1]}: {found} shots")
    return 0 if found else 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
