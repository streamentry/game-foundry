#!/usr/bin/env python3
"""Generate and verify Cage Hearth levels (stdlib only, deterministic).

Puzzle model (matches games/cage-hearth/scripts/rules.gd):
  - 4x4 grid, cells indexed row-major 0..15; each row and column uses 1..4 once.
  - cages: connected groups of 1..3 cells (orthogonal adjacency). A single-cell
    cage uses "=" (value equals target). Two-cell cages may use + x - /.
    Three-cell cages may use + or x only.
  - "-" is the absolute difference of the first two cells; "/" is the exact
    quotient of the larger by the smaller.

Uniqueness is proven exhaustively: all 288 4x4 Latin squares are enumerated and a
level is accepted only when exactly one of them satisfies every cage. Each level
is also checked against the topology rules above and for duplicates (the eight
grid symmetries are compared for both clue layout and solution grid).

Difficulty ramp: the first six levels are kept as authored; levels 7..60 are
generated with the cage count stepping down from 9 to 6. The generated order is
then reordered by `breather_order()` (QA checklist L6): board 1 is the easiest
board, and boards 9, 18, 27, 36, 45, 54 are breathers. Difficulty is the solver
effort from `difficulty()`: the number of legal partial placements a row-major
backtracking search makes over the whole board (no early stop). The order is a
fixed permutation, so the output is deterministic.

Usage:
  python3 tools/levelgen/cage-hearth.py            # verify and print report
  python3 tools/levelgen/cage-hearth.py --text     # also print the GDScript text
  python3 tools/levelgen/cage-hearth.py --write    # rewrite games/cage-hearth/scripts/level_factory.gd
"""
import argparse
import itertools
import json
import math
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "cage-hearth" / "scripts" / "level_factory.gd"
SEED = 20261129
TARGET_COUNT = 60
KEEP_ORIGINALS = 6
N = 4
OPS = ["+", "×", "−", "÷", "="]

NAMES = [
    "Kindling Row", "Ash Garden", "Copper Kettle", "Lamp Oil", "Sparrow Hearth",
    "Stone Stove", "Kettle Song", "Woodsmoke", "Tallow Light", "Mantel Clock",
    "Cinder Lane", "Porch Lantern", "Chimney Hour", "Soft Coals", "Iron Grate",
    "Honey Flame", "Bramble Fire", "Slate Hearth", "Winter Pantry", "Old Quilt",
    "Teapot Glow", "Rush Light", "Oak Logs", "Ember Count", "Hob Corner",
    "Warm Bread", "Chestnut Pan", "Glow Thread", "Pine Crackle", "Milk Pan",
    "Fireside Sums", "Lantern Row", "Hearth Ledger", "Coal Scale", "Blanket Hall",
    "Cocoa Tin", "Harbor Lamp", "Juniper Hearth", "Wicker Basket", "Candle Stair",
    "Brass Hinge", "Snug Corner", "Plum Embers", "Stoke Line", "Garnet Grate",
    "Thimble Glow", "Hayloft Warmth", "Mulled Cider", "Hearth Tally", "Kiln Window",
    "Ember Path", "Oat Porridge", "Lanterns Home", "Last Coal",
]

# The six authored levels, in their original order. Found by name when the file is
# re-read, so the generator stays the same after the file has been reordered.
ORIGINAL_NAMES = [
    "First Ember", "Warm Numbers", "The Little Fire", "Evening Cages",
    "Brick Mosaic", "Hearthlight",
]

# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = [9, 18, 27, 36, 45, 54]


def neighbours(cell):
    r, c = divmod(cell, N)
    out = []
    for dr, dc in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        rr, cc = r + dr, c + dc
        if 0 <= rr < N and 0 <= cc < N:
            out.append(rr * N + cc)
    return out


def enumerate_latin_squares():
    """All 4x4 Latin squares with digits 1..4, as flat row-major lists."""
    squares = []
    perms = list(itertools.permutations(range(1, N + 1)))
    for rows in itertools.product(perms, repeat=N):
        if all(len({rows[r][c] for r in range(N)}) == N for c in range(N)):
            squares.append([v for row in rows for v in row])
    return squares


SQUARES = enumerate_latin_squares()


def is_valid_topology(cages):
    unique = set()
    for cage in cages:
        cells = cage["cells"]
        if not 1 <= len(cells) <= 3 or cage["target"] < 1:
            return False
        if cage["op"] not in OPS:
            return False
        if (len(cells) == 1) != (cage["op"] == "="):
            return False
        if len(cells) > 2 and cage["op"] not in ("+", "×"):
            return False
        seen = {cells[0]}
        pending = [cells[0]]
        while pending:
            here = pending.pop()
            for other in cells:
                if other not in seen and other in neighbours(here):
                    seen.add(other)
                    pending.append(other)
        if len(seen) != len(cells):
            return False
        for cell in cells:
            if cell in unique:
                return False
            unique.add(cell)
    return len(unique) == N * N


def cage_satisfied(cage, grid):
    nums = [grid[i] for i in cage["cells"]]
    target = cage["target"]
    op = cage["op"]
    if op == "=":
        return nums[0] == target
    if op == "+":
        return sum(nums) == target
    if op == "×":
        product = 1
        for v in nums:
            product *= v
        return product == target
    if op == "−":
        return abs(nums[0] - nums[1]) == target
    big, small = max(nums[0], nums[1]), min(nums[0], nums[1])
    return big % small == 0 and big // small == target


def count_solutions(cages, limit=2):
    found = 0
    for grid in SQUARES:
        if all(cage_satisfied(c, grid) for c in cages):
            found += 1
            if found >= limit:
                break
    return found


def symmetries():
    """The eight grid symmetries as cell-index permutations."""
    maps = []
    for swap in (False, True):
        for flip_r in (False, True):
            for flip_c in (False, True):
                table = []
                for cell in range(N * N):
                    r, c = divmod(cell, N)
                    if swap:
                        r, c = c, r
                    if flip_r:
                        r = N - 1 - r
                    if flip_c:
                        c = N - 1 - c
                    table.append(r * N + c)
                maps.append(table)
    return maps


SYMS = symmetries()


def canonical_clues(cages):
    best = None
    for table in SYMS:
        key = tuple(sorted(
            (tuple(sorted(table[i] for i in c["cells"])), c["op"], c["target"])
            for c in cages))
        if best is None or key < best:
            best = key
    return best


def canonical_solution(grid):
    best = None
    for table in SYMS:
        moved = [0] * (N * N)
        for cell in range(N * N):
            moved[table[cell]] = grid[cell]
        key = tuple(moved)
        if best is None or key < best:
            best = key
    return best


def random_sizes(rng, parts):
    while True:
        sizes = [rng.randint(1, 3) for _ in range(parts)]
        if sum(sizes) == N * N:
            return sizes


def random_partition(rng, parts):
    """Grow connected regions of the requested sizes, or return None if stuck."""
    for _ in range(50):
        sizes = random_sizes(rng, parts)
        rng.shuffle(sizes)
        unassigned = set(range(N * N))
        regions = []
        ok = True
        for size in sizes:
            start = rng.choice(sorted(unassigned))
            unassigned.discard(start)
            region = [start]
            while len(region) < size:
                frontier = sorted({n for c in region for n in neighbours(c)
                                   if n in unassigned})
                if not frontier:
                    ok = False
                    break
                nxt = rng.choice(frontier)
                unassigned.discard(nxt)
                region.append(nxt)
            if not ok:
                break
            regions.append(region)
        if ok and not unassigned:
            return regions
    return None


def build_cages(rng, regions, grid):
    cages = []
    for region in regions:
        values = [grid[c] for c in region]
        if len(region) == 1:
            cages.append({"cells": region, "op": "=", "target": values[0]})
            continue
        if len(region) == 3:
            op = rng.choice(["+", "×"])
            target = sum(values) if op == "+" else values[0] * values[1] * values[2]
            cages.append({"cells": region, "op": op, "target": target})
            continue
        a, b = values
        options = [("+", a + b), ("×", a * b), ("−", abs(a - b))]
        big, small = max(a, b), min(a, b)
        if big % small == 0:
            options.append(("÷", big // small))
        op, target = rng.choice(options)
        cages.append({"cells": region, "op": op, "target": target})
    return cages


def schedule_cage_count(index):
    """Level index (0-based) -> desired cage count. Index 6 starts at 9, index 59 at 6."""
    if index < KEEP_ORIGINALS:
        return None
    span = TARGET_COUNT - 1 - KEEP_ORIGINALS
    return int(math.floor(9 - 3.0 * (index - KEEP_ORIGINALS) / span + 0.5))


def parse_originals(text):
    marker = "const FIXTURES: Array = "
    start = text.index(marker) + len(marker)
    entries, _ = json.JSONDecoder().raw_decode(text, start)
    by_name = {entry["name"]: entry for entry in entries}
    return [by_name[name] for name in ORIGINAL_NAMES]


def difficulty(level):
    """Solver effort: legal partial placements in a row-major backtracking search.

    Cells are filled 0..15 in order and values 1..4 are tried ascending. A value is
    legal when it repeats no value in its row or column and, if it completes a cage,
    the cage is satisfied. Every legal placement counts one node. The search runs
    over the whole board (no early stop). games/cage-hearth/tests/test_breathers.gd
    counts the same nodes.
    """
    cage_done_at = {}
    for cage in level["cages"]:
        cage_done_at.setdefault(max(cage["cells"]), []).append(cage)
    grid = [0] * (N * N)
    nodes = 0

    def place(i):
        nonlocal nodes
        if i == N * N:
            return
        r, c = divmod(i, N)
        for v in range(1, N + 1):
            if any(grid[r * N + k] == v for k in range(c)):
                continue
            if any(grid[k * N + c] == v for k in range(r)):
                continue
            grid[i] = v
            if not all(cage_satisfied(cage, grid) for cage in cage_done_at.get(i, [])):
                grid[i] = 0
                continue
            nodes += 1
            place(i + 1)
            grid[i] = 0

    place(0)
    return nodes


def breather_order(levels):
    """Fixed permutation: board 1 is the easiest, breathers take the next easiest.

    The remaining boards keep their score order, so each breather drops below the
    boards before and after it. Board 1 keeps its place only when it is already among
    the three easiest boards.
    """
    count = len(levels)
    scores = [difficulty(lv) for lv in levels]
    rank = sorted(range(count), key=lambda i: (scores[i], i))
    first = 0 if 0 in rank[:3] else rank[0]
    rest = [i for i in rank if i != first]
    breather_slots = [p - 1 for p in BREATHERS]
    slot_of = {first: 0}
    for slot, idx in zip(breather_slots, rest):
        slot_of[idx] = slot
    free = [s for s in range(1, count) if s not in breather_slots]
    remaining = [i for i in rest if i not in slot_of]
    for slot, idx in zip(free, remaining):
        slot_of[idx] = slot
    ordered = [None] * count
    for idx, slot in slot_of.items():
        ordered[slot] = levels[idx]
    assert all(lv is not None for lv in ordered), "every slot filled"
    return ordered


def check_breathers(levels):
    """Board 1 is among the three easiest; each breather is below the mean of the four
    boards before it and below the board after it."""
    scores = [difficulty(lv) for lv in levels]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        before = sum(scores[b - 4:b]) / 4
        assert scores[b] < before and scores[b] < scores[b + 1], "no breather at board %d" % p


def generate(originals):
    rng = random.Random(SEED)
    levels = []
    seen_clues = set()
    seen_solutions = set()
    for entry in originals:
        levels.append(entry)
        seen_clues.add(canonical_clues(entry["cages"]))
        seen_solutions.add(canonical_solution(entry["solution"]))
    for index in range(KEEP_ORIGINALS, TARGET_COUNT):
        want = schedule_cage_count(index)
        attempts = 0
        while True:
            attempts += 1
            if attempts > 200000:
                raise SystemExit("could not place level %d with %d cages" % (index + 1, want))
            grid = rng.choice(SQUARES)
            if canonical_solution(grid) in seen_solutions:
                continue
            regions = random_partition(rng, want)
            if regions is None:
                continue
            cages = build_cages(rng, regions, grid)
            if not is_valid_topology(cages):
                continue
            if canonical_clues(cages) in seen_clues:
                continue
            if count_solutions(cages, 2) != 1:
                continue
            seen_clues.add(canonical_clues(cages))
            seen_solutions.add(canonical_solution(grid))
            name = NAMES[index - KEEP_ORIGINALS]
            levels.append({"name": name, "cages": cages, "solution": grid})
            break
    return levels


def cage_text(cage):
    cells = "[" + ", ".join(str(c) for c in cage["cells"]) + "]"
    return '{"cells": %s, "op": "%s", "target": %d}' % (cells, cage["op"], cage["target"])


def level_text(level):
    cages = ", ".join(cage_text(c) for c in level["cages"])
    solution = "[" + ", ".join(str(v) for v in level["solution"]) + "]"
    return '    {"name": "%s", "cages": [%s], "solution": %s}' % (
        level["name"], cages, solution)


def factory_text(levels):
    body = ",\n".join(level_text(level) for level in levels)
    return (
        "extends RefCounted\n"
        "## Sixty original four-by-four mathematical-cage puzzles. Each has a unique\n"
        "## Latin-grid solution; cage data fully describes visible player constraints.\n"
        "## Generated by tools/levelgen/cage-hearth.py (fixed seed). Do not hand-edit.\n"
        "const COUNT: int = %d\n"
        "const FIXTURES: Array = [\n%s\n]\n"
        "static func make(index: int) -> Dictionary:\n"
        "    var entry: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]\n"
        "    return {\"name\": entry[\"name\"], \"size\": 4, \"cages\": entry[\"cages\"].duplicate(true)}\n"
        "\n"
        "static func reference_solution(index: int) -> Array:\n"
        "    return FIXTURES[clampi(index, 0, COUNT - 1)][\"solution\"].duplicate()\n"
    ) % (len(levels), body)


def verify(levels):
    names = [lv["name"] for lv in levels]
    assert len(set(names)) == len(names), "duplicate names"
    assert len(levels) == TARGET_COUNT, "wrong count"
    clue_keys = set()
    for index, lv in enumerate(levels):
        assert is_valid_topology(lv["cages"]), "bad topology %d" % (index + 1)
        assert count_solutions(lv["cages"], 2) == 1, "not unique %d" % (index + 1)
        assert cage_satisfied_all(lv["cages"], lv["solution"]), "reference fails %d" % (index + 1)
        key = canonical_clues(lv["cages"])
        assert key not in clue_keys, "duplicate clues %d" % (index + 1)
        clue_keys.add(key)


def cage_satisfied_all(cages, grid):
    return all(cage_satisfied(c, grid) for c in cages)


def report(levels):
    print("Levels: %d (originals kept: %d)" % (len(levels), KEEP_ORIGINALS))
    for index, lv in enumerate(levels):
        sizes = sorted(len(c["cells"]) for c in lv["cages"])
        print("%2d %-18s cages=%d sizes=%s solutions=1" % (
            index + 1, lv["name"], len(lv["cages"]), "".join(str(s) for s in sizes)))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--text", action="store_true")
    args = parser.parse_args()
    text = FACTORY.read_text(encoding="utf-8")
    originals = parse_originals(text)
    levels = breather_order(generate(originals))
    verify(levels)
    check_breathers(levels)
    report(levels)
    if args.text:
        print(factory_text(levels))
    if args.write:
        FACTORY.write_text(factory_text(levels), encoding="utf-8")
        print("Wrote %s" % FACTORY)
    return 0


if __name__ == "__main__":
    sys.exit(main())
