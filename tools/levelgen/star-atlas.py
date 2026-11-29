#!/usr/bin/env python3
"""Star Atlas level generator and verifier (stdlib only, deterministic).

Rules (standard one-star Star Battle): an n x n grid split into n connected
regions of any size; place n stars so every row, column and region holds exactly
one and no two stars touch, even diagonally. Each shipped board has exactly one
solution.

Method (constructive repair, always makes progress):
  1. Plant a target solution S: one star per row and column, none touching.
  2. Seed one region at each star of S and grow all regions by random frontier
     growth until every cell is assigned.
  3. While the board has another solution T != S (never shrinking a region below
     2 cells, or 3 on 7x7 and 8x8, so no star is given away): pick a cell c that is a star
     of T but not of S, and move c into a neighbouring region R' (keeping c's old
     region connected). R' already holds T's star in that region, so T now has
     two stars in R' and is no longer a solution; S is untouched because c is not
     a star of S. Restart from step 1 if no legal move exists.
  4. Verify exactly one solution, reject duplicates under the 8 grid symmetries
     (with region relabelling), and order each size band by solver effort.

Ramp: 5x5 boards at 1-10, 6x6 at 11-25, 7x7 at 26-42, 8x8 at 43-60. The two
original 5x5 boards are kept exactly (the third original, Lantern Lake, was a
reflection of Driftwood and is dropped); breather_order() reorders boards within
each size band, so they may sit at other positions in the band.

Difficulty score: the number of search nodes the row-by-row solver visits on the
whole board (every legal star placement it tries, no early stop). It is a pure
function of the board, and tests/test_breathers.gd recomputes it in GDScript.

Breathers: positions 9, 18, 27, 36, 45, 54 (1-based). Board 1 is the easiest
board. Within each size band, each breather is the easiest board not yet placed
in that band, and the other boards fill the remaining slots in ascending score.
Every breather scores below the mean of the four boards before it and below
the board after it; this is asserted when the order is built.

Usage (from the worktree root):
  python3 tools/levelgen/star-atlas.py --write   # rewrites the game's level_factory.gd
  python3 tools/levelgen/star-atlas.py           # prints it instead
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

SEED = 20261129
FACTORY = Path(__file__).resolve().parents[2] / "games/star-atlas/scripts/level_factory.gd"

ORIGINALS = [
    {"title": "North Lights", "size": 5, "regions": [0, 0, 0, 4, 4, 0, 4, 4, 4, 3, 0, 3, 3, 3, 3, 1, 1, 1, 1, 2, 1, 2, 2, 2, 2], "stars": [0, 7, 14, 16, 23]},
    {"title": "Driftwood", "size": 5, "regions": [1, 1, 1, 3, 3, 1, 0, 0, 3, 2, 1, 0, 3, 3, 2, 0, 0, 4, 4, 2, 4, 4, 4, 2, 2], "stars": [0, 8, 11, 19, 22]},
]
PLAN = [(5, 8), (6, 15), (7, 17), (8, 18)]  # (size, new boards) after the originals

NAMES = [
    "Harbor Beacon", "Quiet Orbit", "Silver Reed", "Night Ferry", "Amber Drift", "Cedar Sky",
    "Still Water", "Morning Star", "Pale Comet", "Lantern Row", "Velvet Dusk", "Slow Tide",
    "Copper Moon", "Pine Ridge", "Salt Meadow", "Distant Bell", "Linen Cloud", "Owl Hollow",
    "Glass Harbor", "Rowan Light", "Shell Bay", "Winter Field", "Hazel Path", "Blue Hour",
    "Kite Hill", "Marsh Glow", "Garnet Arc", "Heron Point", "Ivy Gate", "Juniper Dawn",
    "Maple Crown", "Nettle Bank", "Opal Sound", "Plum Shadow", "Quill Lake", "Rain Lantern",
    "Sable Coast", "Thistle Rise", "Umber Vale", "Willow Sail", "Yarrow Glen", "Birch Echo",
    "Clover Mist", "Dune Spark", "Elder Watch", "Fern Halo", "Gull Rest", "Honey Drift",
    "Iris Cove", "Jasper Line", "Kelp Garden", "Lark Meadow", "Moss Compass", "Nectar Sky",
    "Oak Lantern", "Pebble Shore", "Reed Crossing", "Saffron Bay", "Tern Island",
    "Violet Pass", "Wren Orchard",
]


def neighbors(i: int, n: int) -> list[int]:
    r, c = divmod(i, n)
    out = []
    if r > 0:
        out.append(i - n)
    if r < n - 1:
        out.append(i + n)
    if c > 0:
        out.append(i - 1)
    if c < n - 1:
        out.append(i + 1)
    return out


def solve(regions: list[int], n: int, cap: int) -> tuple[list[list[int]], int]:
    """All solutions up to cap, plus the number of search nodes (effort)."""
    sols: list[list[int]] = []
    nodes = 0
    chosen: list[int] = []

    def search(row: int, cols: int, regs: int, prev: int) -> None:
        nonlocal nodes
        if len(sols) >= cap:
            return
        if row == n:
            sols.append(chosen.copy())
            return
        for c in range(n):
            if cols >> c & 1:
                continue
            if prev >= 0 and abs(prev - c) <= 1:
                continue
            reg = regions[row * n + c]
            if regs >> reg & 1:
                continue
            nodes += 1
            chosen.append(row * n + c)
            search(row + 1, cols | 1 << c, regs | 1 << reg, c)
            chosen.pop()
            if len(sols) >= cap:
                return

    search(0, 0, 0, -1)
    return sols, nodes


def plant(rng: random.Random, n: int) -> list[int]:
    while True:
        cols: list[int] = []
        ok = True
        for _ in range(n):
            options = [c for c in range(n) if c not in cols and (not cols or abs(cols[-1] - c) > 1)]
            if not options:
                ok = False
                break
            cols.append(rng.choice(options))
        if ok:
            return [r * n + c for r, c in enumerate(cols)]


def grow(rng: random.Random, n: int, seeds: list[int]) -> list[int]:
    regions = [-1] * (n * n)
    for rid, s in enumerate(seeds):
        regions[s] = rid
    left = n * n - n
    while left:
        cell = rng.randrange(n * n)
        if regions[cell] != -1:
            continue
        owners = [regions[x] for x in neighbors(cell, n) if regions[x] != -1]
        if owners:
            regions[cell] = rng.choice(owners)
            left -= 1
    return regions


def connected_without(regions: list[int], n: int, cell: int) -> bool:
    rid = regions[cell]
    members = [i for i in range(n * n) if regions[i] == rid and i != cell]
    if not members:
        return False
    seen = {members[0]}
    stack = [members[0]]
    while stack:
        x = stack.pop()
        for y in neighbors(x, n):
            if y != cell and regions[y] == rid and y not in seen:
                seen.add(y)
                stack.append(y)
    return len(seen) == len(members)


def min_region(n: int) -> int:
    """Smallest region allowed: a one-cell region would give its star away."""
    return 3 if n >= 7 else 2


def build_one(rng: random.Random, n: int) -> tuple[list[int], list[int], int] | None:
    target = plant(rng, n)
    tset = set(target)
    regions = grow(rng, n, target)
    if min(regions.count(r) for r in range(n)) < min_region(n):
        return None
    for _ in range(400):
        sols, _ = solve(regions, n, 2)
        others = [s for s in sols if set(s) != tset]
        if not others:
            sols, nodes = solve(regions, n, 2)
            if len(sols) == 1 and set(sols[0]) == tset:
                return regions, sorted(target), nodes
            return None
        alt = others[0]
        moves = []
        floor = min_region(n)
        for c in alt:
            if c in tset or not connected_without(regions, n, c):
                continue
            if regions.count(regions[c]) - 1 < floor:
                continue
            for nb in neighbors(c, n):
                if regions[nb] != regions[c]:
                    moves.append((c, regions[nb]))
        if not moves:
            return None
        c, new_region = rng.choice(moves)
        regions[c] = new_region
    return None


def transform(i: int, n: int, t: int) -> int:
    r, c = divmod(i, n)
    for _ in range(t % 4):
        r, c = c, n - 1 - r
    if t >= 4:
        c = n - 1 - c
    return r * n + c


def canonical(regions: list[int], n: int) -> tuple[int, ...]:
    best = None
    for t in range(8):
        moved = [0] * (n * n)
        for i in range(n * n):
            moved[transform(i, n, t)] = regions[i]
        mapping: dict[int, int] = {}
        key = tuple(mapping.setdefault(v, len(mapping)) for v in moved)
        if best is None or key < best:
            best = key
    return best


def relabel(regions: list[int], stars: list[int]) -> list[int]:
    """Number regions by the row of their star, so letters read top to bottom."""
    order = {regions[s]: k for k, s in enumerate(sorted(stars))}
    return [order[r] for r in regions]


BREATHERS = (9, 18, 27, 36, 45, 54)  # 1-based board numbers


def difficulty(level: dict) -> int:
    """Solver search nodes over the whole board (no early stop)."""
    return solve(level["regions"], level["size"], 10**9)[1]


def breather_order(levels: list[dict]) -> list[dict]:
    """Reorder boards inside their size bands so the BREATHERS positions dip."""
    scores = [difficulty(lv) for lv in levels]
    rank = sorted(range(len(levels)), key=lambda i: (scores[i], i))
    slot_of: dict[int, int] = {rank[0]: 0}  # board 1 is the easiest board overall
    start = 0
    while start < len(levels):
        n = levels[start]["size"]
        end = start
        while end < len(levels) and levels[end]["size"] == n:
            end += 1
        taken = set(slot_of.values())
        free = [s for s in range(start, end) if s not in taken]
        queue = [i for i in rank if levels[i]["size"] == n and i not in slot_of]
        for s in free:  # breathers take the easiest boards of the band first
            if s + 1 in BREATHERS:
                slot_of[queue.pop(0)] = s
        for s in free:  # the rest rise in score order
            if s + 1 not in BREATHERS:
                slot_of[queue.pop(0)] = s
        assert not queue, "band slots do not match band boards"
        start = end
    ordered = [levels[i] for i in sorted(slot_of, key=lambda i: slot_of[i])]
    assert len(ordered) == len(levels)
    scored = [difficulty(lv) for lv in ordered]
    assert scored[0] <= sorted(scored)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        before = scored[p - 5:p - 1]
        assert scored[p - 1] < sum(before) / 4 and scored[p - 1] < scored[p], f"no breather at {p}"
    return ordered


def generate() -> list[dict]:
    rng = random.Random(SEED)
    seen = {canonical(o["regions"], o["size"]) for o in ORIGINALS}
    levels = [dict(o) for o in ORIGINALS]
    names = iter(NAMES)
    for n, count in PLAN:
        band = []
        while len(band) < count:
            built = build_one(rng, n)
            if built is None:
                continue
            regions, stars, nodes = built
            key = canonical(regions, n)
            if key in seen:
                continue
            seen.add(key)
            band.append({"size": n, "regions": relabel(regions, stars), "stars": stars, "effort": nodes})
            print(f"  {n}x{n}: {len(band)}/{count}", file=sys.stderr)
        band.sort(key=lambda b: b["effort"])
        for b in band:
            b["title"] = next(names)
            del b["effort"]
            levels.append(b)
    return levels


def verify(levels: list[dict]) -> None:
    titles = set()
    for k, lv in enumerate(levels, 1):
        n, regions = lv["size"], lv["regions"]
        assert sorted(set(regions)) == list(range(n)), f"level {k} regions"
        for rid in range(n):
            cells = [i for i in range(n * n) if regions[i] == rid]
            seen = {cells[0]}
            stack = [cells[0]]
            while stack:
                x = stack.pop()
                for y in neighbors(x, n):
                    if regions[y] == rid and y not in seen:
                        seen.add(y)
                        stack.append(y)
            assert len(seen) == len(cells), f"level {k} region {rid} not connected"
        if lv["title"] not in {o["title"] for o in ORIGINALS}:  # originals predate the region-size floor
            assert min(regions.count(r) for r in range(n)) >= min_region(n), f"level {k} has a tiny region"
        sols, _ = solve(regions, n, 3)
        assert len(sols) == 1 and sorted(sols[0]) == sorted(lv["stars"]), f"level {k} not unique"
        assert lv["title"] not in titles, f"level {k} title repeats"
        titles.add(lv["title"])
    print(f"verified {len(levels)} levels, each with exactly one solution", file=sys.stderr)


def render(levels: list[dict]) -> str:
    rows = ",\n".join(
        '\t{"title":"%s","size":%d,"regions":%s,"stars":%s}'
        % (lv["title"], lv["size"], str(lv["regions"]).replace(" ", ""), str(sorted(lv["stars"])).replace(" ", ""))
        for lv in levels)
    return (
        "extends RefCounted\n"
        "## Sixty original one-star Star Battle boards, 5x5 to 8x8, each with exactly one\n"
        "## solution. Generated by tools/levelgen/star-atlas.py; do not edit by hand.\n\n"
        f"const COUNT: int = {len(levels)}\n\n"
        f"const LEVELS: Array = [\n{rows}\n]\n\n\n"
        "static func make(index: int) -> Dictionary:\n"
        "\tvar lv: Dictionary = LEVELS[clampi(index, 0, COUNT - 1)]\n"
        '\treturn {"size": int(lv["size"]), "name": str(lv["title"]), "regions": lv["regions"].duplicate()}\n\n\n'
        "static func reference_stars(index: int) -> Array:\n"
        '\tvar stars: Array = LEVELS[clampi(index, 0, COUNT - 1)]["stars"].duplicate()\n'
        "\tstars.sort()\n"
        "\treturn stars\n")


def main(argv: list[str]) -> int:
    levels = breather_order(generate())
    verify(levels)
    text = render(levels)
    if "--write" in argv:
        FACTORY.write_text(text)
        print(f"wrote {FACTORY}", file=sys.stderr)
    else:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
