#!/usr/bin/env python3
"""Generate and verify Pipe Garden levels (stdlib only, deterministic).

Puzzle model (matches games/pipe-garden/scripts/rules.gd):
  - Square n x n grid, n in {3, 4, 5}, row-major indices.
  - Each tile is E (end, one port), I (straight, two orientations) or L
    (corner, four orientations). Orientation k (1-based) gives the port set
    ports(kind, k); directions are U=0, R=1, D=2, L=3.
  - A solution connects every tile into one path that starts and ends at the
    two E tiles, with matching ports on both sides of every shared edge.

Uniqueness: every solution is an undirected Hamiltonian path whose endpoints
are the two E tiles. The generator enumerates all Hamiltonian paths of each grid
size, groups them by tile-type layout, and keeps only layouts produced by exactly
one path. An independent backtracking solver (a port of Rules.count_solutions)
then confirms exactly one solution for every chosen level.

Ramp: levels 1, 3, 4 are the original 3x3 fixtures (kept verbatim). Levels 2, 5, 6 are
gentle 4x4 boards that replace symmetry duplicates, because no further 3x3 layout is
symmetry-distinct. Levels 7-30 are 4x4 and levels 31-60 are 5x5. Within a size, candidates are sorted by corner
(L) piece count, the difficulty proxy, then by canonical layout, and picked at
evenly spaced positions from gentlest to densest. Layouts that match another
layout under the eight square symmetries are dropped.

Published order (QA checklist L6): breather_order() reorders the finished boards
into bands 3x3, 4x4, 5x5 (boards 1-3, 4-30, 31-60). Breathers are boards 9, 18, 27,
36, 45 and 54, the easiest board of each segment of its band. Names and content travel
with their boards. difficulty() is the score; test_breathers.gd computes the same score.

Usage:
  python3 tools/levelgen/pipe-garden.py > games/pipe-garden/scripts/level_data.gd
  Report, including solution counts per level, is printed to stderr.
"""
from __future__ import annotations

import random
import sys
from collections import defaultdict

SEED = 20261129
COUNT = 60
SIZE_TIERS = [(4, 24), (5, 30)]  # (grid size, number of new levels); levels 7..60

DIRS = ((-1, 0), (0, 1), (1, 0), (0, -1))  # U, R, D, L as in rules.gd

NAMES_4 = [
    "Mossy Bend", "Clover Line", "Still Pond", "Tin Gutter", "Willow Walk",
    "Sunny Trough", "Hollow Spring", "Brass Ladder", "Quiet Culvert", "Thistle Way",
    "Dewy Corner", "Lantern Duct", "Cedar Channel", "Pebble Run", "Orchard Loop",
    "Fern Gate", "Bramble Pipe", "Harvest Weir", "Dove Cistern", "Ivy Conduit",
    "Marsh Reach", "Windmill Feed", "Crane Basin", "Honey Sluice",
]
NAMES_5 = [
    "Long Orchard", "Copper Maze", "Stone Aqueduct", "River Lattice", "Juniper Grid",
    "Old Greenhouse", "Foxglove Mains", "Silver Cascade", "Reed Network", "Attic Cistern",
    "Plum Tangle", "Harbor Pipes", "Terrace Weave", "Acorn Flow", "Beacon Terrace",
    "Kettle Works", "Sage Passage", "Lark Aqueduct", "Mill Race", "Nettle Trunk",
    "Quarry Spring", "Hawthorn Mains", "Pear Runnel", "Driftwood Line", "Birch Sluice",
    "Morning Glasshouse", "Velvet Conduit", "Dusk Fountain", "Gravel Ring", "Last Harvest",
]

# Levels 1-6: three 3x3 originals and three gentle 4x4 replacements. The original six contained symmetry duplicates: First Bend,
# Rainwater and Final Garden share a layout, as do The Long Way and Copper Run.
# The first of each group is kept (indices 0, 2, 3); the later copies are replaced.
KEEP_LEGACY = (0, 2, 3)
REPLACE_LEGACY = (1, 4, 5)
NAMES_SLOTS = ["Rain Barrel", "Potting Shed", "Watering Can"]

# The six original 3x3 fixtures from scripts/level_factory.gd, copied verbatim.
LEGACY = [
    {"name": "First Bend", "types": "LIEIELLIL", "initial": [2, 2, 4, 1, 1, 2, 3, 2, 2],
     "solution": [2, 2, 4, 1, 2, 3, 1, 2, 4]},
    {"name": "Rainwater", "types": "EILLEILIL", "initial": [1, 2, 2, 4, 4, 1, 4, 2, 3],
     "solution": [2, 2, 3, 2, 4, 1, 1, 2, 4]},
    {"name": "The Long Way", "types": "ELLLLIEIL", "initial": [2, 1, 2, 1, 3, 1, 4, 2, 4],
     "solution": [3, 2, 3, 1, 4, 1, 2, 2, 4]},
    {"name": "Flowing Home", "types": "LLEIIIELL", "initial": [4, 3, 2, 1, 1, 1, 1, 3, 3],
     "solution": [2, 3, 3, 1, 1, 1, 1, 1, 4]},
    {"name": "Copper Run", "types": "LLEILLLIE", "initial": [1, 3, 1, 1, 3, 3, 1, 2, 2],
     "solution": [2, 3, 3, 1, 1, 4, 1, 2, 4]},
    {"name": "Final Garden", "types": "LILLEIEIL", "initial": [1, 2, 1, 4, 2, 1, 4, 2, 3],
     "solution": [2, 2, 3, 1, 4, 1, 2, 2, 4]},
]


def ports(kind: str, orientation: int) -> list[int]:
    i = orientation - 1
    if kind == "E":
        return [i]
    if kind == "I":
        return [0, 2] if i == 0 else [1, 3]
    if kind == "L":
        return [i, (i + 1) % 4]
    raise ValueError(kind)


def orientation_count(kind: str) -> int:
    return 2 if kind == "I" else 4


def side(types: str) -> int:
    n = int(round(len(types) ** 0.5))
    assert n * n == len(types)
    return n


def neighbor(n: int, index: int, d: int) -> int:
    r, c = divmod(index, n)
    dr, dc = DIRS[d]
    r, c = r + dr, c + dc
    if r < 0 or r >= n or c < 0 or c >= n:
        return -1
    return r * n + c


def complete(types: str, entries: list[int]) -> bool:
    """Port of Rules.complete: local port agreement plus one connected route."""
    n = side(types)
    total = n * n
    for p in range(total):
        mine = ports(types[p], entries[p])
        for d in range(4):
            q = neighbor(n, p, d)
            active = d in mine
            if q < 0:
                if active:
                    return False
                continue
            other = ports(types[q], entries[q])
            if active != ((d + 2) % 4 in other):
                return False
    source = types.index("E")
    seen: set[int] = set()
    todo = [source]
    while todo:
        here = todo.pop()
        if here in seen:
            continue
        seen.add(here)
        for d in ports(types[here], entries[here]):
            nxt = neighbor(n, here, d)
            if nxt >= 0 and nxt not in seen:
                todo.append(nxt)
    return len(seen) == total


def count_solutions(types: str, limit: int = 2) -> int:
    """Independent exhaustive backtracking solver, same pruning as Rules._search."""
    n = side(types)
    total = n * n
    state = [0] * total
    count = 0

    def search(pos: int) -> None:
        nonlocal count
        if count >= limit:
            return
        if pos == total:
            if complete(types, state):
                count += 1
            return
        for rotation in range(1, orientation_count(types[pos]) + 1):
            state[pos] = rotation
            ours = ports(types[pos], rotation)
            good = all(neighbor(n, pos, d) >= 0 for d in ours)
            if good:
                for d in range(4):
                    q = neighbor(n, pos, d)
                    if 0 <= q < pos:
                        theirs = ports(types[q], state[q])
                        if (d in ours) != ((d + 2) % 4 in theirs):
                            good = False
                            break
            if good:
                search(pos + 1)
            state[pos] = 0
            if count >= limit:
                return

    search(0)
    return count


def hamiltonian_paths(n: int) -> set[tuple[int, ...]]:
    """All undirected Hamiltonian paths of the n x n grid, each as a canonical tuple."""
    total = n * n
    found: set[tuple[int, ...]] = set()
    visited = [False] * total
    path: list[int] = []

    def extend(cell: int) -> None:
        path.append(cell)
        visited[cell] = True
        if len(path) == total:
            found.add(tuple(path) if path[0] < path[-1] else tuple(reversed(path)))
        else:
            for d in range(4):
                nxt = neighbor(n, cell, d)
                if nxt >= 0 and not visited[nxt]:
                    extend(nxt)
        visited[cell] = False
        path.pop()

    for start in range(total):
        extend(start)
    return found


def direction(n: int, a: int, b: int) -> int:
    for d in range(4):
        if neighbor(n, a, d) == b:
            return d
    raise ValueError("not adjacent")


def puzzle_from_path(n: int, path: tuple[int, ...]) -> tuple[str, list[int]]:
    total = n * n
    types = [""] * total
    solution = [0] * total
    for idx, cell in enumerate(path):
        open_dirs: list[int] = []
        if idx > 0:
            open_dirs.append(direction(n, cell, path[idx - 1]))
        if idx < total - 1:
            open_dirs.append(direction(n, cell, path[idx + 1]))
        open_dirs.sort()
        if len(open_dirs) == 1:
            types[cell] = "E"
            solution[cell] = open_dirs[0] + 1
        elif open_dirs[1] - open_dirs[0] == 2:
            types[cell] = "I"
            solution[cell] = 1 if open_dirs == [0, 2] else 2
        else:
            types[cell] = "L"
            pair = set(open_dirs)
            solution[cell] = next(k for k in range(1, 5) if set(ports("L", k)) == pair)
    return "".join(types), solution


def unique_layouts(n: int) -> list[tuple[str, list[int]]]:
    groups: dict[str, list[list[int]]] = defaultdict(list)
    for path in hamiltonian_paths(n):
        types, solution = puzzle_from_path(n, path)
        groups[types].append(solution)
    return [(types, sols[0]) for types, sols in sorted(groups.items()) if len(sols) == 1]


def symmetries(n: int):
    return [
        lambda r, c: (r, c),
        lambda r, c: (c, r),
        lambda r, c: (r, n - 1 - c),
        lambda r, c: (n - 1 - r, c),
        lambda r, c: (n - 1 - r, n - 1 - c),
        lambda r, c: (c, n - 1 - r),
        lambda r, c: (n - 1 - c, r),
        lambda r, c: (n - 1 - c, n - 1 - r),
    ]


def canonical(types: str) -> str:
    n = side(types)
    best = None
    for f in symmetries(n):
        grid = [""] * (n * n)
        for idx, kind in enumerate(types):
            r, c = divmod(idx, n)
            nr, nc = f(r, c)
            grid[nr * n + nc] = kind
        key = "".join(grid)
        if best is None or key < best:
            best = key
    return best


def scramble(rng: random.Random, types: str, solution: list[int]) -> list[int]:
    while True:
        initial = [rng.randint(1, orientation_count(kind)) for kind in types]
        if initial != solution and not complete(types, initial):
            return initial


def evenly_spaced(pool: list, count: int) -> list:
    if len(pool) < count:
        raise SystemExit("pool has %d candidates, need %d" % (len(pool), count))
    if count == 1:
        return [pool[0]]
    picks = [round(k * (len(pool) - 1) / (count - 1)) for k in range(count)]
    assert len(set(picks)) == count
    return [pool[i] for i in picks]


def gd_list(values) -> str:
    return "[" + ",".join(str(v) if isinstance(v, int) else '"%s"' % v for v in values) + "]"


def fresh_pool(n: int, used: set[str]) -> list[tuple[int, str, str, list[int]]]:
    """Symmetry-distinct, uniquely solvable n x n candidates not already used."""
    pool = []
    for types, solution in unique_layouts(n):
        key = canonical(types)
        if key in used:
            continue
        used.add(key)
        pool.append((types.count("L"), key, types, solution))
    pool.sort()
    return pool


# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = (9, 18, 27, 36, 45, 54)


def difficulty(types: str, initial: list[int], solution: list[int]) -> int:
    """Difficulty score: rotations + route corners + ambiguous tiles.

    Rotations: sum over tiles of the fewest quarter/half turns from the starting
    orientation to the solution orientation. Route: corner (L) tiles, the turns the
    route must make (every tile is on the route, so its length is fixed by size).
    Ambiguous: tiles with two or more orientations that keep every port on the board.
    Mirrored in games/pipe-garden/tests/test_breathers.gd.
    """
    n = side(types)
    score = types.count("L")
    for p, kind in enumerate(types):
        k = orientation_count(kind)
        turns = abs(initial[p] - solution[p]) % k
        score += min(turns, k - turns)
        legal = sum(1 for o in range(1, k + 1)
                    if all(neighbor(n, p, d) >= 0 for d in ports(kind, o)))
        if legal >= 2:
            score += 1
    return score


def breather_order(levels: list[dict]) -> list[dict]:
    """Pure reorder: bands 3x3, 4x4, 5x5. Each band is cut into segments that end at a
    breather. Inside a segment the boards rise by difficulty(); the segment's easiest
    board is moved to the end as the breather, so it sits below the four boards before
    it and below the first board of the next segment."""
    scores = [difficulty(lv["types"], lv["initial"], lv["solution"]) for lv in levels]
    ordered: list[dict] = []
    for size in sorted({lv["size"] for lv in levels}):
        members = sorted((i for i, lv in enumerate(levels) if lv["size"] == size),
                         key=lambda i: (scores[i], i))
        start = len(ordered)
        end = start + len(members)
        cuts = sorted(p - 1 - start for p in BREATHERS if start <= p - 1 < end)
        pos = 0
        for k, last in enumerate(cuts + [len(members) - 1]):
            seg = members[pos:last + 1]
            pos = last + 1
            if k < len(cuts):
                seg = seg[1:] + seg[:1]
            ordered.extend(levels[i] for i in seg)
    return ordered


def check_breathers(levels: list[dict]) -> list[int]:
    """Board 1 is among the three easiest. Each breather scores below the mean of the up
    to four same-band boards before it, and below the board after it. Returns scores."""
    scores = [difficulty(lv["types"], lv["initial"], lv["solution"]) for lv in levels]
    assert scores[0] <= sorted(scores)[2], "board 1 is not among the three easiest"
    for p in BREATHERS:
        b = p - 1
        assert b + 1 < len(levels) and levels[b + 1]["size"] == levels[b]["size"], \
            "breather %d needs a same-band board after it" % p
        before: list[int] = []
        k = b - 1
        while k >= 0 and len(before) < 4 and levels[k]["size"] == levels[b]["size"]:
            before.append(scores[k])
            k -= 1
        assert before and scores[b] * len(before) < sum(before), "no breather at board %d" % p
        assert scores[b] < scores[b + 1], "breather %d is not below board %d" % (p, p + 1)
    return scores


def main() -> None:
    rng = random.Random(SEED)
    used: set[str] = set()
    levels: list[dict | None] = []
    for index, entry in enumerate(LEGACY):
        if index in KEEP_LEGACY:
            types = entry["types"]
            assert count_solutions(types) == 1, entry["name"]
            assert complete(types, entry["solution"]), entry["name"]
            assert not complete(types, entry["initial"]), entry["name"]
            levels.append(dict(entry, size=3, legacy=True))
            used.add(canonical(types))
        else:
            levels.append(None)

    # Only three symmetry classes of uniquely solvable 3x3 layouts exist, and the
    # kept levels already use all three. The replaced slots therefore take the
    # three gentlest 4x4 layouts, ordered inside the first 4x4 band.
    pool4 = fresh_pool(4, used)
    print("size 4: %d symmetry-distinct uniquely solvable candidates" % len(pool4),
          file=sys.stderr)
    tier4 = evenly_spaced(pool4, 27)
    for slot, name, (_corners, _key, types, solution) in zip(
            REPLACE_LEGACY, NAMES_SLOTS, tier4[:len(REPLACE_LEGACY)]):
        initial = scramble(rng, types, solution)
        levels[slot] = {"name": name, "size": 4, "types": types,
                        "initial": initial, "solution": solution, "legacy": False}
    rest4 = tier4[len(REPLACE_LEGACY):]
    for (_corners, _key, types, solution), name in zip(rest4, NAMES_4):
        initial = scramble(rng, types, solution)
        levels.append({"name": name, "size": 4, "types": types,
                       "initial": initial, "solution": solution, "legacy": False})

    pool5 = fresh_pool(5, used)
    print("size 5: %d symmetry-distinct uniquely solvable candidates" % len(pool5),
          file=sys.stderr)
    for (_corners, _key, types, solution), name in zip(evenly_spaced(pool5, 30), NAMES_5):
        initial = scramble(rng, types, solution)
        levels.append({"name": name, "size": 5, "types": types,
                       "initial": initial, "solution": solution, "legacy": False})

    assert all(lv is not None for lv in levels)
    assert len(levels) == COUNT, len(levels)
    levels = breather_order(levels)
    scores = check_breathers(levels)
    assert len({lv["name"] for lv in levels}) == COUNT, "names must be unique"
    assert len({canonical(lv["types"]) for lv in levels}) == COUNT, \
        "layouts must be symmetry-distinct"
    assert len({(lv["types"], tuple(lv["initial"])) for lv in levels}) == COUNT, "exact duplicates"
    for i, lv in enumerate(levels):
        types, solution, initial = lv["types"], lv["solution"], lv["initial"]
        assert len(types) == lv["size"] ** 2
        assert types.count("E") == 2
        assert count_solutions(types, 2) == 1, "level %d not unique" % (i + 1)
        assert complete(types, solution), "level %d reference fails" % (i + 1)
        assert not complete(types, initial), "level %d starts solved" % (i + 1)
        assert initial != solution
        for k, v in enumerate(initial):
            assert 1 <= v <= orientation_count(types[k])
        print("level %2d  %-20s size %d  corners %2d  score %3d  solutions %d%s"
              % (i + 1, lv["name"], lv["size"], types.count("L"), scores[i],
                 count_solutions(types, 2), "  breather" if i + 1 in BREATHERS else ""),
              file=sys.stderr)

    out = [
        "extends RefCounted",
        "## Authored Pipe Garden boards: %d levels. Generated by tools/levelgen/pipe-garden.py." % COUNT,
        "## Levels 1-3 are 3x3; 4-30 are 4x4; 31-60 are 5x5. Breathers (easier boards): 9, 18, 27, 36, 45, 54.",
        "## No two boards match under rotation or reflection.",
        "## Each entry: name, optional size (default 3), types (E end, I straight, L corner),",
        "## initial orientations and the unique reference solution (1-based orientations).",
        "const FIXTURES:Array=[",
    ]
    rows = []
    for lv in levels:
        fields = ['"name":"%s"' % lv["name"]]
        if not lv["legacy"]:
            fields.append('"size":%d' % lv["size"])
        fields.append('"types":%s' % gd_list(list(lv["types"])))
        fields.append('"initial":%s' % gd_list(lv["initial"]))
        fields.append('"solution":%s' % gd_list(lv["solution"]))
        rows.append("\t{" + ",".join(fields) + "}")
    out.append(",\n".join(rows))
    out.append("]")
    print("\n".join(out))


if __name__ == "__main__":
    main()
