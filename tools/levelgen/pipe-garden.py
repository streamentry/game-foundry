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

Board order (QA checklist L5, G6, L6, L7):
  - Board 1 is the core rule on the smallest board (3x3, no idea tag).
  - Boards 2-11 are 4x4, boards 12-100 are 5x5.
  - Ideas (see IDEA_NAMES) arrive one at a time: IDEA_SCHEDULE says which board
    introduces which idea. A board adds at most one tag not seen before, and every
    other board uses only tags already introduced.
  - Breathers are boards 9, 18, ..., 99: easier than the mean of the boards before
    them in their size band and easier than the board after.
  - Difficulty rises gently inside each band toward a target curve.

Idea tags are computed from the board data (types, initial, solution) and mirrored
in games/pipe-garden/scripts/level_plan.gd. difficulty() is mirrored in
games/pipe-garden/tests/test_breathers.gd.

Usage:
  python3 tools/levelgen/pipe-garden.py                # report to stderr, data to stdout
  python3 tools/levelgen/pipe-garden.py --write        # write scripts/level_data.gd
"""
from __future__ import annotations

import os
import random
import sys
from collections import defaultdict

SEED = 20261129
COUNT = 100
ATTEMPTS = 40  # scramble attempts per candidate layout
CANDIDATES_PER_SLOT = 260  # layouts sampled per slot from the remaining pool
BREATHER_DROP = 6.0  # score points a breather sits below the ramp

DIRS = ((-1, 0), (0, 1), (1, 0), (0, -1))  # U, R, D, L as in rules.gd

# Board number (1-based) at which each size band starts.
SIZE_START = {3: 1, 4: 2, 5: 12}

# Board number (1-based) that introduces each idea. The first 4x4 and first 5x5
# boards introduce their size; the others arrive about every 11 boards.
IDEA_SCHEDULE = {
    2: "size4",
    12: "size5",
    23: "ends_across",
    34: "dense_corners",
    45: "both_ends_inside",
    56: "corners_all_wrong",
    67: "straights_all_wrong",
    78: "one_tile_right",
    89: "ends_same_edge",
}

IDEA_NAMES = {
    "size4": "4 by 4 boards",
    "size5": "5 by 5 boards",
    "ends_across": "the two ends sit at least a board side apart",
    "dense_corners": "corner pieces make up two thirds of the board",
    "both_ends_inside": "both ends sit away from the edge",
    "one_tile_right": "exactly one piece starts in its answer orientation",
    "corners_all_wrong": "every corner piece starts in the wrong orientation",
    "straights_all_wrong": "every straight piece starts in the wrong orientation",
    "ends_same_edge": "both ends sit on the same edge of the board",
}

IDEA_ORDER = ("size4", "size5", "ends_across", "dense_corners", "both_ends_inside",
              "corners_all_wrong", "straights_all_wrong", "one_tile_right", "ends_same_edge")

# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = tuple(range(9, COUNT + 1, 9))

NAMES_4 = [
    "Mossy Bend", "Clover Line", "Still Pond", "Tin Gutter", "Willow Walk",
    "Sunny Trough", "Hollow Spring", "Brass Ladder", "Quiet Culvert", "Thistle Way",
    "Dewy Corner", "Lantern Duct", "Cedar Channel", "Pebble Run", "Orchard Loop",
    "Fern Gate", "Bramble Pipe", "Harvest Weir", "Dove Cistern", "Ivy Conduit",
]
NAMES_5 = [
    "Long Orchard", "Copper Maze", "Stone Aqueduct", "River Lattice", "Juniper Grid",
    "Old Greenhouse", "Foxglove Mains", "Silver Cascade", "Reed Network", "Attic Cistern",
    "Plum Tangle", "Harbor Pipes", "Terrace Weave", "Acorn Flow", "Beacon Terrace",
    "Kettle Works", "Sage Passage", "Lark Aqueduct", "Mill Race", "Nettle Trunk",
    "Quarry Spring", "Hawthorn Mains", "Pear Runnel", "Driftwood Line", "Birch Sluice",
    "Morning Glasshouse", "Velvet Conduit", "Dusk Fountain", "Gravel Ring", "Last Harvest",
]
NAME_ADJ = [
    "Mossy", "Clover", "Still", "Tin", "Willow", "Sunny", "Hollow", "Brass", "Quiet",
    "Thistle", "Dewy", "Lantern", "Cedar", "Pebble", "Orchard", "Fern", "Bramble",
    "Harvest", "Dove", "Ivy", "Marsh", "Windmill", "Crane", "Honey", "Juniper", "Reed",
]
NAME_NOUN = [
    "Run", "Gutter", "Spring", "Weir", "Cistern", "Channel", "Sluice", "Trough", "Loop",
    "Ladder", "Pond", "Culvert", "Way", "Reach", "Basin", "Conduit", "Walk", "Feed", "Gate",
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


def difficulty(types: str, initial: list[int], solution: list[int]) -> int:
    """Difficulty score: rotations + route corners + ambiguous tiles.

    Rotations: sum over tiles of the fewest quarter/half turns from the starting
    orientation to the solution orientation. Route: corner (L) tiles. Ambiguous: tiles
    with two or more orientations that keep every port on the board.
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


# ---------------------------------------------------------------- ideas

def static_tags(types: str) -> set[str]:
    """Idea tags fixed by the layout alone (size, ends, corner and straight counts)."""
    n = side(types)
    tags: set[str] = set()
    if n == 4:
        tags.add("size4")
    if n == 5:
        tags.add("size5")
    ends = [p for p, k in enumerate(types) if k == "E"]
    a, b = ends

    def inside(p: int) -> bool:
        return 0 < p // n < n - 1 and 0 < p % n < n - 1

    if all(inside(p) for p in ends):
        tags.add("both_ends_inside")
    if abs(a // n - b // n) + abs(a % n - b % n) >= n:
        tags.add("ends_across")
    if 3 * types.count("L") >= 2 * n * n:
        tags.add("dense_corners")
    if (a // n == b // n and a // n in (0, n - 1)) or (a % n == b % n and a % n in (0, n - 1)):
        tags.add("ends_same_edge")
    return tags


def dynamic_tags(types: str, initial: list[int], solution: list[int]) -> set[str]:
    """Idea tags that depend on the starting orientations."""
    tags: set[str] = set()
    correct = [p for p in range(len(types)) if initial[p] == solution[p]]
    if len(correct) == 1:
        tags.add("one_tile_right")
    corners = [p for p, k in enumerate(types) if k == "L"]
    straights = [p for p, k in enumerate(types) if k == "I"]
    if all(initial[p] != solution[p] for p in corners):
        tags.add("corners_all_wrong")
    if all(initial[p] != solution[p] for p in straights):
        tags.add("straights_all_wrong")
    return tags


def idea_tags(types: str, initial: list[int], solution: list[int]) -> set[str]:
    return static_tags(types) | dynamic_tags(types, initial, solution)


def sample_initial(rng: random.Random, types: str, solution: list[int]) -> list[int]:
    """A starting scramble. Modes bias which tiles start wrong so the idea tags can be reached."""
    mode = rng.choice(("uniform", "uniform", "uniform", "corners", "straights",
                       "all_wrong", "one_right"))
    right_tile = rng.randrange(len(types)) if mode == "one_right" else -1
    out: list[int] = []
    for p, kind in enumerate(types):
        k = orientation_count(kind)
        wrong = [o for o in range(1, k + 1) if o != solution[p]]
        force_wrong = (mode == "all_wrong" or (mode == "corners" and kind == "L")
                       or (mode == "straights" and kind == "I")
                       or (mode == "one_right" and p != right_tile))
        if mode == "one_right" and p == right_tile:
            out.append(solution[p])
        elif force_wrong:
            out.append(rng.choice(wrong))
        else:
            out.append(rng.randint(1, k))
    return out


# ---------------------------------------------------------------- schedule

def size_of(index1: int) -> int:
    """Grid side of 1-based board index1."""
    band = 3
    for size, start in SIZE_START.items():
        if index1 >= start:
            band = size
    return band


def targets(pool_scores: dict[int, list[int]]) -> dict[int, tuple[float, float]]:
    """Per size: (first board's target, slope per board). Ramp from the 10th to the 90th
    percentile of sampled scores."""
    out: dict[int, tuple[float, float]] = {}
    for size, scores in pool_scores.items():
        s = sorted(scores)
        lo = s[len(s) // 10]
        hi = s[(9 * len(s)) // 10]
        first = SIZE_START[size]
        last = COUNT if size == max(SIZE_START) else _next_start(size) - 1
        span = max(1, last - first)
        out[size] = (float(lo), (hi - lo) / span)
    return out


def _next_start(size: int) -> int:
    starts = sorted(SIZE_START.values())
    sizes = sorted(SIZE_START)
    return starts[sizes.index(size) + 1]


def board_target(size: int, index1: int, table: dict[int, tuple[float, float]]) -> float:
    lo, slope = table[size]
    t = lo + slope * (index1 - SIZE_START[size])
    if index1 in BREATHERS:
        t -= BREATHER_DROP  # below the mean of the four boards before, and the next board
    return t


def plan_boards(seed: int, pools: dict[int, list[tuple[str, list[int]]]]) -> list[dict]:
    rng = random.Random(seed)
    # Ramp targets come from sampled scrambles of the whole band.
    sample_scores: dict[int, list[int]] = {}
    for size, layouts in pools.items():
        scores = []
        for types, sol in layouts[:: max(1, len(layouts) // 200)]:
            for _ in range(3):
                init = sample_initial(rng, types, sol)
                if init != sol:
                    scores.append(difficulty(types, init, sol))
        sample_scores[size] = scores
    table = targets(sample_scores)

    used: set[str] = set()
    seen: set[str] = set()
    boards: list[dict] = []
    for index1 in range(1, COUNT + 1):
        size = size_of(index1)
        intro = IDEA_SCHEDULE.get(index1)
        allowed = seen | ({intro} if intro else set())
        goal = board_target(size, index1, table)
        pool = [item for item in pools[size] if canonical(item[0]) not in used]
        rng.shuffle(pool)
        best = None
        for types, sol in pool[:CANDIDATES_PER_SLOT]:
            if not static_tags(types) <= allowed:
                continue
            for _ in range(ATTEMPTS):
                init = sample_initial(rng, types, sol)
                if init == sol:
                    continue
                tags = idea_tags(types, init, sol)
                if not tags <= allowed:
                    continue
                if intro and intro not in tags:
                    continue
                d = difficulty(types, init, sol)
                key = (abs(d - goal), canonical(types))
                if best is None or key < best[0]:
                    best = (key, types, sol, init, d, tags)
        if best is None:
            raise SystemExit("no board for slot %d (size %d, intro %s)" % (index1, size, intro))
        _, types, sol, init, d, tags = best
        used.add(canonical(types))
        seen |= tags
        boards.append({"size": size, "types": types, "initial": init, "solution": sol,
                       "score": d, "tags": tags})
    return boards


def names_for(boards: list[dict]) -> list[str]:
    pool = [n for n in NAMES_4] + [n for n in NAMES_5]
    extra = sorted({"%s %s" % (a, b) for a in NAME_ADJ for b in NAME_NOUN} - set(pool))
    random.Random(SEED + 1).shuffle(extra)
    names: list[str] = []
    fours = [n for n in NAMES_4]
    fives = [n for n in NAMES_5]
    fives += extra
    for b in boards:
        if b["size"] == 3:
            names.append("First Bend")
        elif b["size"] == 4:
            names.append(fours.pop(0))
        else:
            names.append(fives.pop(0))
    return names


def check_plan(boards: list[dict]) -> tuple[list[str], list[int]]:
    """Plan rules: board 1 has the fewest tags; each board adds at most one new tag; new-tag
    boards are at most 12 apart; the last idea is at board COUNT-12 or later; every tag is
    named. Returns (failures, board numbers that add an idea)."""
    failures: list[str] = []
    seen: set[str] = set()
    new_at: list[int] = []
    fewest = min(len(b["tags"]) for b in boards)
    if len(boards[0]["tags"]) != fewest:
        failures.append("board 1 does not have the fewest ideas")
    for i, b in enumerate(boards):
        added = b["tags"] - seen
        if len(added) > 1:
            failures.append("board %d adds %d ideas" % (i + 1, len(added)))
        if added:
            new_at.append(i + 1)
        seen |= b["tags"]
    for a, b in zip(new_at, new_at[1:]):
        if b - a > 12:
            failures.append("ideas arrive %d boards apart (boards %d and %d)" % (b - a, a, b))
    if not new_at or new_at[-1] < COUNT - 12:
        failures.append("the last idea arrives before board %d" % (COUNT - 12))
    for tag in seen:
        if tag not in IDEA_NAMES:
            failures.append("idea %s has no name" % tag)
    return failures, new_at


def breather_report(boards: list[dict]) -> list[str]:
    failures: list[str] = []
    scores = [b["score"] for b in boards]
    if scores[0] > sorted(scores)[2]:
        failures.append("board 1 is not among the three easiest")
    for p in BREATHERS:
        b = p - 1
        if b + 1 >= len(boards) or boards[b + 1]["size"] != boards[b]["size"]:
            failures.append("breather %d needs a same-band board after it" % p)
            continue
        before = []
        k = b - 1
        while k >= 0 and len(before) < 4 and boards[k]["size"] == boards[b]["size"]:
            before.append(scores[k])
            k -= 1
        if not before or scores[b] * len(before) >= sum(before):
            failures.append("no breather at board %d" % p)
        if scores[b] >= scores[b + 1]:
            failures.append("breather %d is not below board %d" % (p, p + 1))
    return failures


def gd_list(values) -> str:
    return "[" + ",".join(str(v) if isinstance(v, int) else '"%s"' % v for v in values) + "]"


# Names for fresh boards only, given in order and skipping any shipped name (18 characters max).
FRESH_NAMES = [
    "Rain Barrel", "Water Meadow", "Cistern Walk", "Spring Head", "Hose Reel",
    "Garden Sluice", "Brook Gutter", "Ferny Duct", "Moss Channel", "Lily Pool",
    "Rill Garden", "Stream Lattice", "Copper Spout", "Mill Leat", "Watercress Bed",
    "Sprinkler Row", "Bellwater", "Dripstone Way", "Pump House", "Ginger Spring",
    "Fountain Court", "Rose Trough", "Gutter Lane", "Dew Runnel", "Willow Sluice",
    "Sedge Duct", "Hazel Conduit", "Slate Cistern", "Lantern Weir", "Tidy Culvert",
    "Wicker Spout", "Terrace Rill", "Quince Leat", "Plum Trough", "Walled Garden",
    "Oakum Spout", "Heron Weir", "Marsh Sluice", "Kettle Spring", "Tin Runnel",
    "Beacon Leat", "Thrush Culvert", "Juniper Spring", "Orchard Duct", "Bluebell Weir",
    "Cress Channel", "Rainwater Path", "Ash Trough", "Gravel Cistern", "Foxglove Leat",
    "Mossy Runnel", "Iron Spigot", "Lark Gutter", "Ferry Sluice", "Nettle Weir",
    "Cobble Spout", "Hollow Runnel", "Sunny Cistern", "Quiet Spout", "Pear Leat",
    "Velvet Duct", "Morning Weir", "Harbour Spout", "Last Trough", "Honey Culvert",
    "Gilded Sluice", "Dusk Runnel",
]


def fresh_main(argv: list[str]) -> int:
    """`--fresh SEED [--count N] [--out PATH]`: new boards from another seed, with the same
    layout enumeration and scramble sampler. A board is rejected when its layout equals a
    shipped board under rotation or reflection. Writes only to --out, never under games/."""
    import argparse
    import json
    import time
    from pathlib import Path

    parser = argparse.ArgumentParser(prog="pipe-garden.py --fresh")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=20)
    parser.add_argument("--out", metavar="PATH")
    args = parser.parse_args(argv)
    started = time.perf_counter()
    if args.fresh == SEED:
        raise SystemExit("--fresh seed must differ from the shipped seed %d" % SEED)
    games = (Path(__file__).resolve().parents[2] / "games").resolve()
    if args.out and games in Path(args.out).resolve().parents:
        raise SystemExit("--out must not point into games/")

    pools: dict[int, list[tuple[str, list[int]]]] = {}
    for size in (3, 4, 5):
        seen: set[str] = set()
        layouts = []
        for types, sol in unique_layouts(size):
            key = canonical(types)
            if key not in seen:
                seen.add(key)
                layouts.append((types, sol))
        pools[size] = layouts
    shipped = plan_boards(SEED, pools)
    shipped_keys = {canonical(b["types"]) for b in shipped}

    rng = random.Random(args.fresh)
    used = set(shipped_keys)
    fresh: list[dict] = []
    attempts = 0
    while len(fresh) < args.count and attempts < args.count * 200:
        attempts += 1
        size = rng.choice((3, 4, 5))
        types, sol = pools[size][rng.randrange(len(pools[size]))]
        key = canonical(types)
        if key in used:
            continue
        init = sample_initial(rng, types, sol)
        if init == sol:
            continue
        used.add(key)
        fresh.append({"size": size, "types": types, "initial": init, "solution": sol})

    def passes(b: dict) -> bool:
        types, sol, init = b["types"], b["solution"], b["initial"]
        return (len(types) == b["size"] ** 2 and types.count("E") == 2
                and count_solutions(types, 2) == 1 and complete(types, sol)
                and not complete(types, init) and init != sol
                and all(1 <= v <= orientation_count(types[k]) for k, v in enumerate(init)))

    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates")
        return 1
    shipped_names = set(names_for(shipped))
    name_pool = [name for name in FRESH_NAMES if name not in shipped_names]
    if len(name_pool) < len(fresh):
        print("not enough unused fresh names: need %d, have %d" % (len(fresh), len(name_pool)))
        return 1
    for board, name in zip(fresh, name_pool):
        board["name"] = name

    verified = sum(1 for b in fresh if passes(b))
    shipped_duplicates = sum(1 for b in fresh if canonical(b["types"]) in shipped_keys)
    if args.out and verified == len(fresh) == args.count:
        Path(args.out).write_text(json.dumps({"slug": "pipe-garden", "seed": args.fresh,
                                              "boards": fresh}, indent=1), encoding="utf-8")
    print("FRESH pipe-garden seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (args.fresh, len(fresh), verified, shipped_duplicates, time.perf_counter() - started))
    return 0 if len(fresh) == verified == args.count and shipped_duplicates == 0 else 1


def main() -> None:
    if "--fresh" in sys.argv[1:]:
        raise SystemExit(fresh_main(sys.argv[1:]))
    write = "--write" in sys.argv[1:]
    pools: dict[int, list[tuple[str, list[int]]]] = {}
    for size in (3, 4, 5):
        seen: set[str] = set()
        layouts = []
        for types, sol in unique_layouts(size):
            key = canonical(types)
            if key in seen:
                continue
            seen.add(key)
            layouts.append((types, sol))
        pools[size] = layouts
        print("size %d: %d symmetry-distinct uniquely solvable layouts" % (size, len(layouts)),
              file=sys.stderr)

    boards = plan_boards(SEED, pools)
    failures = check_plan(boards)[0] + breather_report(boards)
    if failures:
        raise SystemExit("plan failed:\n  " + "\n  ".join(failures))

    names = names_for(boards)
    assert len(set(names)) == COUNT, "names must be unique"
    assert all(len(n) <= 18 for n in names), "names are at most 18 characters"
    assert len({canonical(b["types"]) for b in boards}) == COUNT, "layouts must be symmetry-distinct"
    assert len({(b["types"], tuple(b["initial"])) for b in boards}) == COUNT, "exact duplicates"
    for i, b in enumerate(boards):
        types, solution, initial = b["types"], b["solution"], b["initial"]
        assert len(types) == b["size"] ** 2
        assert types.count("E") == 2
        assert count_solutions(types, 2) == 1, "board %d not unique" % (i + 1)
        assert complete(types, solution), "board %d reference fails" % (i + 1)
        assert not complete(types, initial), "board %d starts solved" % (i + 1)
        assert initial != solution
        for k, v in enumerate(initial):
            assert 1 <= v <= orientation_count(types[k])

    new_at = check_plan(boards)[1]
    schedule = {}
    for k in new_at:
        added = boards[k - 1]["tags"] - set().union(*(boards[j]["tags"] for j in range(k - 1)))
        schedule[k] = sorted(added)
    for i, b in enumerate(boards):
        print("board %3d  %-20s size %d  corners %2d  score %3d  ideas %s%s"
              % (i + 1, names[i], b["size"], b["types"].count("L"), b["score"],
                 ",".join(sorted(b["tags"])) or "-",
                 "  breather" if i + 1 in BREATHERS else ""), file=sys.stderr)
    print("idea schedule:", file=sys.stderr)
    for k, tags in schedule.items():
        print("  board %3d introduces %s" % (k, ", ".join(tags)), file=sys.stderr)

    out = [
        "extends RefCounted",
        "## Authored Pipe Garden boards: %d levels. Generated by tools/levelgen/pipe-garden.py." % COUNT,
        "## Board 1 is 3x3; 2-11 are 4x4; 12-%d are 5x5. Breathers (easier boards): %s."
        % (COUNT, ", ".join(str(p) for p in BREATHERS)),
        "## No two boards match under rotation or reflection.",
        "## Each entry: name, optional size (default 3), types (E end, I straight, L corner),",
        "## initial orientations and the unique reference solution (1-based orientations).",
        "const FIXTURES:Array=[",
    ]
    rows = []
    for name, b in zip(names, boards):
        fields = ['"name":"%s"' % name]
        if b["size"] != 3:
            fields.append('"size":%d' % b["size"])
        fields.append('"types":%s' % gd_list(list(b["types"])))
        fields.append('"initial":%s' % gd_list(b["initial"]))
        fields.append('"solution":%s' % gd_list(b["solution"]))
        rows.append("\t{" + ",".join(fields) + "}")
    out.append(",\n".join(rows))
    out.append("]")
    text = "\n".join(out) + "\n"
    if write:
        root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
        path = os.path.join(root, "games", "pipe-garden", "scripts", "level_data.gd")
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(text)
        print("wrote %s" % os.path.normpath(path), file=sys.stderr)
    else:
        sys.stdout.write(text)
    print("all %d boards verified" % COUNT, file=sys.stderr)


if __name__ == "__main__":
    main()
