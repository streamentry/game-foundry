#!/usr/bin/env python3
"""Author Tangram Atelier figures from hand-drawn silhouettes (dev tool, not shipped).

Each silhouette is a lattice polygon (integer vertices, edges axis-aligned or at 45 degrees)
of area 16. The unit squares are split by both diagonals into quarter cells; every piece in an
even rotation is an exact union of quarter cells, so an exact-cover search finds a tiling with
the seven pieces. A figure may be shown turned 45 degrees ("turn": 1), which turns every piece.

Usage:
  python3 art/figure_tool.py sheet <out.png>     # solve all, draw a contact sheet
  python3 art/figure_tool.py gd <scripts/figures.gd>   # solve all, write the GDScript table
Pure Python + Pillow. Placements use the game's convention (scripts/rules.gd: vertices()).
"""
from __future__ import annotations

import math
import sys

from figures_src import FIGURES

PIECES = {
    "LT": [(0, 0), (4, 0), (2, 2)],
    "MT": [(0, 0), (2, 0), (0, 2)],
    "ST": [(0, 0), (2, 0), (1, 1)],
    "SQ": [(1, 0), (2, 1), (1, 2), (0, 1)],
    "PG": [(0, 0), (2, 0), (3, 1), (1, 1)],
}
# Frame B: the pieces' legs are axis-aligned; lattice unit = the small square's side (sqrt 2).
B_PIECES = {
    "LT": [(0, 0), (2, 0), (0, 2)],
    "MT": [(0, 0), (2, 0), (1, 1)],
    "ST": [(0, 0), (1, 0), (0, 1)],
    "SQ": [(0, 0), (1, 0), (1, 1), (0, 1)],
    "PG": [(0, 0), (1, 0), (2, 1), (1, 1)],
}
SCALE = {"A": 1.0, "B": math.sqrt(2)}
AREA = {"A": 16, "B": 8}
QUARTERS = [(0.5, 1 / 6), (5 / 6, 0.5), (0.5, 5 / 6), (1 / 6, 0.5)]  # N E S W centroids


def centroid(pts):
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


def transform(kind, rot, flip, cx=0.0, cy=0.0):
    """Game convention: mirror x about the centroid, rotate rot*45 deg clockwise (y down)."""
    base = PIECES[kind]
    c = centroid(base)
    a = rot * math.pi / 4
    cs, sn = math.cos(a), math.sin(a)
    out = []
    for v in base:
        dx, dy = v[0] - c[0], v[1] - c[1]
        if flip:
            dx = -dx
        out.append((cx + dx * cs - dy * sn, cy + dx * sn + dy * cs))
    return out


def inside(poly, x, y):
    hit = False
    n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % n]
        if (y1 > y) != (y2 > y):
            if x < x1 + (y - y1) * (x2 - x1) / (y2 - y1):
                hit = not hit
    return hit


def area(poly):
    return abs(sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1]
                   for i in range(len(poly)))) / 2


def cells_of(polys):
    xs = [p[0] for poly in polys for p in poly]
    ys = [p[1] for poly in polys for p in poly]
    out = set()
    for i in range(math.floor(min(xs)), math.ceil(max(xs))):
        for j in range(math.floor(min(ys)), math.ceil(max(ys))):
            for q, (ox, oy) in enumerate(QUARTERS):
                if any(inside(poly, i + ox, j + oy) for poly in polys):
                    out.add((i, j, q))
    return out


def orientations(frame, kind):
    """Distinct lattice orientations as (polygon at origin, cell set)."""
    base = PIECES[kind] if frame == "A" else B_PIECES[kind]
    seen, out = set(), []
    for mirror in (False, True):
        for q in range(4):
            pts = []
            for x, y in base:
                if mirror:
                    x = -x
                for _ in range(q):
                    x, y = -y, x
                pts.append((x, y))
            mx, my = min(p[0] for p in pts), min(p[1] for p in pts)
            norm = [(p[0] - mx, p[1] - my) for p in pts]
            cells = frozenset(cells_of([norm]))
            if cells in seen:
                continue
            seen.add(cells)
            out.append((norm, cells))
    return out


ORIENT = {f: {k: orientations(f, k) for k in PIECES} for f in ("A", "B")}


def identify(kind, poly):
    """Game placement (type, rot, flip, cx, cy) whose vertices equal `poly` (real units)."""
    c = centroid(poly)
    for flip in (False, True):
        for rot in range(8):
            v = transform(kind, rot, flip, c[0], c[1])
            if all(min(math.dist(a, b) for b in poly) < 1e-6 for a in v):
                return (kind, rot, flip, round(c[0], 6), round(c[1], 6))
    raise ValueError(f"no orientation for {kind} {poly}")


def solve(target, frame="A"):
    target = set(target)
    cells_sorted = sorted(target, key=lambda c: (c[1], c[0], c[2]))
    need = {"LT": 2, "MT": 1, "SQ": 1, "PG": 1, "ST": 2}
    placed = []

    def rec(covered):
        free = [c for c in cells_sorted if c not in covered]
        if not free:
            return True
        first = free[0]
        for kind in ("LT", "PG", "SQ", "MT", "ST"):
            if need[kind] == 0:
                continue
            for norm, shape in ORIENT[frame][kind]:
                for (sx, sy, sq) in shape:
                    if sq != first[2]:
                        continue
                    dx, dy = first[0] - sx, first[1] - sy
                    moved = {(x + dx, y + dy, q) for (x, y, q) in shape}
                    if not moved <= target or moved & covered:
                        continue
                    need[kind] -= 1
                    placed.append((kind, [(x + dx, y + dy) for x, y in norm]))
                    if rec(covered | moved):
                        return True
                    placed.pop()
                    need[kind] += 1
        return False

    return list(placed) if rec(set()) else None


def to_placements(sol, frame, turn):
    k = SCALE[frame]
    a = turn * math.pi / 4
    out = []
    for kind, poly in sol:
        real = [(x * k, y * k) for x, y in poly]
        real = [(x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)) for x, y in real]
        out.append(identify(kind, real))
    return out


def solve_all():
    results = []
    for fig in FIGURES:
        polys = fig["polys"]
        a = sum(area(p) for p in polys)
        target = cells_of(polys)
        fr = fig.get("frame", "A")
        sol = solve(target, fr) if abs(a - AREA[fr]) < 1e-9 and len(target) == 4 * AREA[fr] else None
        results.append((fig, a, len(target), sol))
    return results


def sheet(path):
    from PIL import Image, ImageDraw
    res = solve_all()
    cols, cw = 6, 220
    rows = math.ceil(len(res) / cols)
    img = Image.new("RGB", (cols * cw, rows * (cw + 30)), (35, 38, 74))
    d = ImageDraw.Draw(img)
    for n, (fig, a, ncell, sol) in enumerate(res):
        ox, oy = (n % cols) * cw, (n // cols) * (cw + 30)
        d.rectangle([ox + 4, oy + 4, ox + cw - 4, oy + cw - 4], fill=(243, 238, 226))
        label = f"{fig['name']} ({fig['chapter'][0]})"
        if sol is None:
            label += f" NO a={a} {fig.get('frame', 'A')}"
            polys = fig["polys"]
            pts = [p for poly in polys for p in poly]
        else:
            pl = to_placements(sol, fig.get("frame", "A"), fig.get("turn", 0))
            polys = [transform(k, r, f, x, y) for k, r, f, x, y in pl]
            pts = [p for poly in polys for p in poly]
        minx, maxx = min(p[0] for p in pts), max(p[0] for p in pts)
        miny, maxy = min(p[1] for p in pts), max(p[1] for p in pts)
        s = (cw - 40) / max(maxx - minx, maxy - miny)
        offx = ox + 20 + ((cw - 40) - (maxx - minx) * s) / 2
        offy = oy + 20 + ((cw - 40) - (maxy - miny) * s) / 2
        for poly in polys:
            d.polygon([(offx + (x - minx) * s, offy + (y - miny) * s) for x, y in poly],
                      fill=(17, 19, 43) if sol else (160, 60, 60), outline=(90, 90, 120) if sol else None)
        d.text((ox + 8, oy + cw), label, fill=(243, 238, 226))
    img.save(path)
    print(f"{sum(1 for r in res if r[3])}/{len(res)} solved -> {path}")
    for fig, a, ncell, sol in res:
        if not sol:
            print("UNSOLVED", fig["name"], "area", a, "cells", ncell)


def gd(path):
    res = solve_all()
    bad = [r[0]["name"] for r in res if not r[3]]
    if bad:
        sys.exit("unsolved: " + ", ".join(bad))
    counts = {}
    lines = [
        "extends RefCounted",
        "## Hidden arrangements for Tangram Atelier, three chapters. Generated by art/figure_tool.py",
        "## from the hand-drawn silhouettes in art/figures_src.py (edit those, then regenerate).",
        "## Placements are {type, rot, flip, x, y}: rot = 45-degree steps clockwise, flip mirrors in x",
        "## first, (x, y) is the piece centroid. Checked by tests/test_rules.gd.",
        "",
        "static func all() -> Array:",
        "\treturn [",
    ]
    for fig, _a, _c, sol in res:
        ch = fig["chapter"]
        counts[ch] = counts.get(ch, 0) + 1
        fid = f"{ch.lower()}-{counts[ch]:02d}"
        lines.append(f'\t\t{{"id": "{fid}", "name": "{fig["name"]}", "chapter": "{ch}", "pieces": [')
        for k, r, f, x, y in to_placements(sol, fig.get("frame", "A"), fig.get("turn", 0)):
            lines.append(f"\t\t\t_p(\"{k}\", {r}, {'true' if f else 'false'}, {x}, {y}),")
        lines.append("\t\t]},")
    lines += ["\t]", "", "",
              "static func _p(t: String, rot: int, flip: bool, x: float, y: float) -> Dictionary:",
              '\treturn {"type": t, "rot": rot, "flip": flip, "x": x, "y": y}', ""]
    open(path, "w").write("\n".join(lines))
    print(f"wrote {len(res)} figures -> {path}: {counts}")


if __name__ == "__main__":
    {"sheet": sheet, "gd": gd}[sys.argv[1]](sys.argv[2])
