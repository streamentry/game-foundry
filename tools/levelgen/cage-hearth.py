#!/usr/bin/env python3
"""Generate and verify Cage Hearth levels (stdlib only, deterministic).

Puzzle model (matches games/cage-hearth/scripts/rules.gd):
  - 4x4 grid, cells indexed row-major 0..15; each row and column uses 1..4 once.
  - cages: connected groups of 1..3 cells (orthogonal adjacency). A single-cell
    cage uses "=" (value equals target). Two-cell cages may use + x - /.
    Three-cell cages may use + or x only.
  - "-" is the absolute difference of the two cells; "/" is the exact quotient
    of the larger by the smaller.

Uniqueness is proven exhaustively: all 4x4 Latin squares are enumerated and a level
is accepted only when exactly one of them satisfies every cage. Boards are distinct
under the eight grid symmetries on their clue layout (same key as
tests/test_level_symmetry.gd). Solution grids may repeat: there are too few 4x4 Latin
squares for 130 distinct solutions under the symmetries.

Ideas (QA checklist L5, G6). Each board is described by the idea tags it uses,
computed from the board data by `board_ideas()` (mirrored in scripts/level_plan.gd).
INTRODUCE fixes the board where each idea first appears. Board 1 has the smallest tag
set. Every other board adds at most one new tag, and the gap between introductions
is at most 12. The last idea is introduced at or after board N - 12.

Difficulty is the solver effort from `difficulty()`: the number of legal partial
placements a row-major backtracking search makes over the whole board (no early stop).
Breathers are boards 9, 18, ..., 126: each scores below the mean of the four boards
before it and below the board after it.

Usage:
  python3 tools/levelgen/cage-hearth.py            # verify and print report
  python3 tools/levelgen/cage-hearth.py --text     # also print the GDScript text
  python3 tools/levelgen/cage-hearth.py --write    # rewrite games/cage-hearth/scripts/level_factory.gd
"""
import argparse
import itertools
import json
import random
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "cage-hearth" / "scripts" / "level_factory.gd"
SEED = 20261129
TARGET_COUNT = 130
N = 4
OPS = ["+", "×", "−", "÷", "="]
POOL_SIZE = 6000
MAX_ATTEMPTS = 400000
WINDOW = 12

# 1-based board number -> idea introduced there (ideas keep arriving, gap <= 12).
INTRODUCE = [
    (1, "add"), (12, "eq"), (23, "mul"), (34, "sub"), (45, "div"), (56, "tri_add"),
    (67, "tri_mul"), (78, "bigprod"), (89, "big_diff"), (100, "bigquot"),
    (111, "sparse"), (122, "crowded"),
]
IDEA_NAMES = {
    "add": "a two-square + cage (sum)",
    "eq": "a single square with a fixed digit (=)",
    "mul": "a two-square × cage (product)",
    "sub": "a two-square − cage (difference)",
    "div": "a two-square ÷ cage (exact quotient)",
    "tri_add": "a three-square + cage",
    "tri_mul": "a three-square × cage",
    "bigprod": "a large product clue (× 12 or more)",
    "big_diff": "a large difference clue (− 2 or more)",
    "bigquot": "a large quotient clue (÷ 3 or more)",
    "sparse": "a sparse board of six or fewer cages with bigger groups",
    "crowded": "a crowded board of eleven or more cages",
}
SPARSE_MAX = 6
CROWDED_MIN = 11
BIG_PRODUCT = 12
BIG_DIFF = 2
BIG_QUOT = 3

# 1-based board numbers that must be breathers (QA checklist L6): 9, 18, ..., up to N.
BREATHERS = [9 * k for k in range(1, (TARGET_COUNT + 1) // 9 + 1)]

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
    "Velvet Ember", "Maple Smoke", "Quince Jam", "Linen Hearth", "Barley Glow",
    "Cedar Stove", "Pewter Kettle", "Saffron Cup", "Driftwood Fire", "Moss Lantern",
    "Cobalt Dusk", "Amber Tiles", "Butter Crock", "Clover Lamp", "Dove Feather",
    "Elm Bench", "Fennel Tea", "Hazel Nook", "Iris Candle", "Juniper Lane",
    "Lilac Hearth", "Marigold Pot", "Nutmeg Shelf", "Olive Stone", "Pepper Jar",
    "Quill Corner", "Rye Loaf", "Sage Kiln", "Thyme Pot", "Umber Glow",
    "Vanilla Lamp", "Willow Hearth", "Apple Crate", "Brook Lamp", "Cricket Song",
    "Dapple Light", "Ember Garden", "Flint Spark", "Gable Window", "Hollow Log",
    "Ivy Porch", "Jam Pantry", "Knit Blanket", "Ledger Hill", "Mill Stream",
    "Nest Hollow", "Orchard Glow", "Pebble Path", "Quiet Stove", "River Lamp",
    "Stitch Hour", "Tea Tray", "Violet Coals", "Warm Stone", "Ash Lantern",
    "Copper Shelf", "Lantern Field", "Honey Kettle", "Oat Cloud", "Peat Glow",
    "Hearth Quilt", "Snow Lantern", "Cider Cask", "Bread Oven", "Pine Tally",
    "Fern Hearth", "Storm Lamp", "Thread Hall", "Spool Corner", "Cabin Light",
    "Loft Candle", "Wool Parlor", "Kettle Lane", "Cinnamon Hour", "Bellows Song",
]

# The six authored levels, found by name in the current factory file. They join the
# candidate pool and are used only where the idea schedule allows them.
ORIGINAL_NAMES = [
    "First Ember", "Warm Numbers", "The Little Fire", "Evening Cages",
    "Brick Mosaic", "Hearthlight",
]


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


def cage_ideas(cage):
    cells = cage["cells"]
    size = len(cells)
    op = cage["op"]
    target = cage["target"]
    tags = set()
    if size == 1:
        tags.add("eq")
    elif size == 2:
        tags.add({"+": "add", "×": "mul", "−": "sub", "÷": "div"}[op])
    else:
        tags.add({"+": "tri_add", "×": "tri_mul"}[op])
    if op == "×" and target >= BIG_PRODUCT:
        tags.add("bigprod")
    if op == "−" and target >= BIG_DIFF:
        tags.add("big_diff")
    if op == "÷" and target >= BIG_QUOT:
        tags.add("bigquot")
    return tags


def board_ideas(cages):
    tags = set()
    for cage in cages:
        tags |= cage_ideas(cage)
    if len(cages) <= SPARSE_MAX:
        tags.add("sparse")
    if len(cages) >= CROWDED_MIN:
        tags.add("crowded")
    return frozenset(tags)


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


def random_palette(rng):
    """Random set of allowed cage kinds, so the pool covers every idea combination.
    About a third of the palettes are sums only: the first boards need them."""
    if rng.random() < 0.35:
        return {"two": ["+"], "three": [], "eq": False, "sizes": [2]}
    two_ops = rng.sample(["+", "×", "−", "÷"], rng.randint(1, 4))
    eq = rng.random() < 0.6
    three_ops = rng.sample(["+", "×"], rng.randint(0, 2))
    sizes = [2] + ([1] if eq else []) + ([3] if three_ops else [])
    return {"two": two_ops, "three": three_ops, "eq": eq, "sizes": sizes}


def random_sizes(rng, allowed):
    for _ in range(200):
        sizes = []
        left = N * N
        while left > 0:
            options = [s for s in allowed if s <= left]
            if not options:
                break
            size = rng.choice(options)
            sizes.append(size)
            left -= size
        if left == 0:
            return sizes
    return None


def random_partition(rng, sizes):
    """Grow connected regions of the requested sizes, or return None if stuck."""
    for _ in range(50):
        order = list(sizes)
        rng.shuffle(order)
        unassigned = set(range(N * N))
        regions = []
        ok = True
        for size in order:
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


def cages_for(rng, pal, regions, grid):
    cages = []
    for region in regions:
        values = [grid[c] for c in region]
        if len(region) == 1:
            if not pal["eq"]:
                return None
            cages.append({"cells": region, "op": "=", "target": values[0]})
            continue
        if len(region) == 2:
            a, b = values
            options = []
            for op in pal["two"]:
                if op == "+":
                    options.append((op, a + b))
                elif op == "×":
                    options.append((op, a * b))
                elif op == "−":
                    options.append((op, abs(a - b)))
                elif max(a, b) % min(a, b) == 0:
                    options.append((op, max(a, b) // min(a, b)))
            if not options:
                return None
            op, target = rng.choice(options)
            cages.append({"cells": region, "op": op, "target": target})
            continue
        if not pal["three"]:
            return None
        op = rng.choice(pal["three"])
        target = sum(values) if op == "+" else values[0] * values[1] * values[2]
        cages.append({"cells": region, "op": op, "target": target})
    return cages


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


def parse_originals(text):
    marker = "const FIXTURES: Array = "
    start = text.index(marker) + len(marker)
    entries, _ = json.JSONDecoder().raw_decode(text, start)
    by_name = {entry["name"]: entry for entry in entries}
    return [by_name[name] for name in ORIGINAL_NAMES if name in by_name]


def build_pool(rng, originals, pool_size=POOL_SIZE, exclude=()):
    """Unique candidate boards (clue layouts distinct under symmetry)."""
    pool = []
    seen = set(exclude)

    def add(cages, grid, original):
        key = canonical_clues(cages)
        if key in seen:
            return
        seen.add(key)
        level = {"cages": cages, "solution": grid}
        pool.append({"level": level, "tags": board_ideas(cages),
                     "score": difficulty(level), "original": original})

    for entry in originals:
        add(entry["cages"], entry["solution"], entry)
    attempts = 0
    while len(pool) < pool_size + len(originals) and attempts < MAX_ATTEMPTS:
        attempts += 1
        pal = random_palette(rng)
        sizes = random_sizes(rng, pal["sizes"])
        if sizes is None:
            continue
        regions = random_partition(rng, sizes)
        if regions is None:
            continue
        grid = rng.choice(SQUARES)
        cages = cages_for(rng, pal, regions, grid)
        if cages is None or not is_valid_topology(cages):
            continue
        if canonical_clues(cages) in seen or count_solutions(cages, 2) != 1:
            continue
        add(cages, grid, None)
    return pool


def ramp(board):
    """Target solver effort for a board (rises across the runway). The floor sits just
    above the easiest sum-only boards, which score about 47 at best."""
    low, high = 48.0, 240.0
    return low + (high - low) * (board - 1) / (TARGET_COUNT - 1)


def breather_target(board, previous_four):
    """A breather aims just under the mean of the four boards before it."""
    return 0.92 * sum(previous_four) / 4


def choose(pool):
    """One board per slot. Ideas arrive on schedule; each board uses only ideas
    introduced so far; scores follow the ramp, with breathers dipping."""
    intro = dict(INTRODUCE)
    allowed = set()
    used = set()
    clue_used = set()
    chosen = []
    last_tag, last_at = None, 0
    scores = []
    for board in range(1, TARGET_COUNT + 1):
        need = intro.get(board)
        if need:
            allowed.add(need)
            last_tag, last_at = need, board
        if board in BREATHERS:
            target = breather_target(board, scores[-4:])
        else:
            target = ramp(board)
        best = None
        for idx, item in enumerate(pool):
            if idx in used or not item["tags"] <= allowed:
                continue
            if need and need not in item["tags"]:
                continue
            if canonical_clues(item["level"]["cages"]) in clue_used:
                continue
            penalty = abs(item["score"] - target)
            if last_tag and 1 <= board - last_at <= 3 and last_tag not in item["tags"]:
                penalty += 60
            key = (penalty, idx)
            if best is None or key < best[0]:
                best = (key, idx)
        if best is None:
            raise SystemExit("no board fits slot %d (allowed: %s)" % (board, sorted(allowed)))
        idx = best[1]
        used.add(idx)
        item = pool[idx]
        clue_used.add(canonical_clues(item["level"]["cages"]))
        chosen.append(item)
        scores.append(item["score"])
    return chosen


def assign_names(chosen):
    original_names = set(ORIGINAL_NAMES)
    free = [n for n in NAMES if n not in original_names]
    levels = []
    for item in chosen:
        entry = item["level"]
        if item["original"] is not None:
            name = item["original"]["name"]
        else:
            name = free.pop(0)
        levels.append({"name": name, "cages": entry["cages"], "solution": entry["solution"]})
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
        "## Original four-by-four mathematical-cage puzzles. Each has a unique\n"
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
        assert all(cage_satisfied(c, lv["solution"]) for c in lv["cages"]), \
            "reference fails %d" % (index + 1)
        key = canonical_clues(lv["cages"])
        assert key not in clue_keys, "duplicate clues %d" % (index + 1)
        clue_keys.add(key)


def verify_plan(levels):
    """The same checks as tests/test_level_plan.gd. Returns the schedule."""
    tags = [board_ideas(lv["cages"]) for lv in levels]
    assert all(t <= set(IDEA_NAMES) for t in tags), "unnamed idea"
    assert len(tags[0]) <= min(len(t) for t in tags[1:]), "board 1 must have the fewest ideas"
    intro_at = {}
    for board, t in enumerate(tags, start=1):
        seen = set()
        for earlier in tags[:board - 1]:
            seen |= earlier
        new = t - seen
        assert len(new) <= 1, "board %d adds %s" % (board, sorted(new))
        for tag in new:
            intro_at[tag] = board
    boards = sorted(intro_at.values())
    gaps = [b - a for a, b in zip(boards, boards[1:])]
    assert all(g <= WINDOW for g in gaps), "idea gap larger than %d" % WINDOW
    assert max(boards) >= TARGET_COUNT - WINDOW, "last idea too early"
    assert set(intro_at) == set(IDEA_NAMES), "ideas never used: %s" % sorted(set(IDEA_NAMES) - set(intro_at))
    return intro_at, gaps


def check_breathers(levels):
    scores = [difficulty(lv) for lv in levels]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        before = sum(scores[b - 4:b]) / 4
        assert scores[b] < before and scores[b] < scores[b + 1], "no breather at board %d" % p
    return scores


def minutes(level):
    """Estimated play minutes per board (unmeasured): by cage count."""
    cages = len(level["cages"])
    if cages >= CROWDED_MIN:
        return 6
    if cages >= 8:
        return 5
    return 4


def report(levels, scores, intro_at):
    print("Levels: %d" % len(levels))
    print("Idea schedule (board: idea):")
    for board, tag in sorted(((b, t) for t, b in intro_at.items())):
        print("  %3d  %-9s %s" % (board, tag, IDEA_NAMES[tag]))
    print("Breathers (board: score, mean of previous four, next board):")
    for p in BREATHERS:
        b = p - 1
        print("  %3d  %5d  %7.1f  %5d" % (p, scores[b], sum(scores[b - 4:b]) / 4, scores[b + 1]))
    total = sum(minutes(lv) for lv in levels)
    print("Runway estimate: %d min (%.1f h)" % (total, total / 60.0))
    for index, lv in enumerate(levels):
        sizes = sorted(len(c["cells"]) for c in lv["cages"])
        print("%3d %-18s cages=%2d sizes=%s score=%d" % (
            index + 1, lv["name"], len(lv["cages"]), "".join(str(s) for s in sizes), scores[index]))


FRESH_POOL = 400  # candidates per --fresh run; the shipped build uses POOL_SIZE


def parse_all(text):
    marker = "const FIXTURES: Array = "
    start = text.index(marker) + len(marker)
    entries, _ = json.JSONDecoder().raw_decode(text, start)
    return entries


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Bellows Lane", "Flint Corner", "Hob Shelf", "Grate Stair", "Coal Scuttle",
    "Ember Yard", "Pipe Smoke", "Warming Pan", "Rafter Room", "Lamp Wick",
    "Hearth Stone", "Wood Pile", "Log Basket", "Sooty Chimney", "Brazier Court",
    "Firelight Row", "Ashbox Lane", "Kettle Corner", "Cauldron Yard", "Taper Stick",
    "Tinder Box", "Soup Pot", "Brass Fender", "Tea Tin", "Fireside Hour",
    "Snug Corner", "Peat Stack", "Dresser Shelf", "Mulled Cider", "Chestnut Roast",
    "Winter Lamp", "Hearthside", "Bread Oven", "Quilt Corner", "Stoker Row",
    "Cinder Stair", "Kindle Court", "Smoke Hole", "Warm Pantry", "Rosehip Tea",
    "Oak Stove", "Hob Gate", "Fender Lane", "Woodshed Yard", "Glowing Coals",
    "Parlour Fire", "Chimney Sweep", "Snuffer Hall", "Dusk Hearth", "Stoke Lane",
    "Iron Kettle", "Lamplit Parlour", "Kiln Room", "Mantle Shelf", "Bramble Logs",
    "Candle Ledge", "Winter Hearth", "Hob Lantern", "Firebrick Yard", "Lantern Hob",
    "Heat Room",
]


def fresh(seed, count=20, out=None):
    """Make `count` new boards from `seed` with the shipped builder and checks.

    The candidates come from build_pool() with the shipped clue layouts excluded (under
    symmetry), are sorted by difficulty, and `count` are picked evenly across that range.
    Each board is re-checked: one topology, exactly one solution, its reference solution
    satisfies every cage, and no two boards share a clue layout. The idea schedule and
    breathers are not applied. Names come from NAMES, reused only when they run out (the
    shipped set already uses them). Never writes into games/; `out` must not be inside it.
    """
    if out and Path(out).resolve().is_relative_to(FACTORY.parents[2].resolve()):
        raise SystemExit("refusing to write into games/: %s" % out)
    started = time.time()
    shipped = parse_all(FACTORY.read_text(encoding="utf-8"))
    shipped_keys = {canonical_clues(entry["cages"]) for entry in shipped}
    shipped_names = {entry["name"] for entry in shipped}
    pool = build_pool(random.Random(seed), [], pool_size=FRESH_POOL, exclude=shipped_keys)
    if len(pool) < count:
        raise SystemExit("candidate pool too small: %d" % len(pool))
    pool.sort(key=lambda item: item["score"])
    picks = []
    for i in range(count):
        index = round(i * (len(pool) - 1) / max(1, count - 1))
        if index not in picks:
            picks.append(index)
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    taken = shipped_names | set(NAMES) | set(ORIGINAL_NAMES)
    names = [name for name in FRESH_NAMES if name not in taken][:count]
    if len(names) < len(picks):
        raise SystemExit("not enough unused fresh names: need %d, have %d" % (len(picks), len(names)))
    boards = [{"name": names[i], "cages": pool[p]["level"]["cages"],
               "solution": pool[p]["level"]["solution"]} for i, p in enumerate(picks)]
    made = len(boards)
    verified = 0
    keys = set()
    for lv in boards:
        key = canonical_clues(lv["cages"])
        ok = is_valid_topology(lv["cages"]) and count_solutions(lv["cages"], 2) == 1 \
            and all(cage_satisfied(c, lv["solution"]) for c in lv["cages"]) and key not in keys
        keys.add(key)
        verified += 1 if ok else 0
    shipped_duplicates = sum(1 for lv in boards if canonical_clues(lv["cages"]) in shipped_keys)
    if out:
        Path(out).write_text(json.dumps(boards, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    seconds = time.time() - started
    print("FRESH cage-hearth seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (seed, made, verified, shipped_duplicates, seconds))
    return 0 if made == verified == count and shipped_duplicates == 0 else 1


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--text", action="store_true")
    parser.add_argument("--fresh", type=int, metavar="SEED")
    parser.add_argument("--count", type=int, default=20)
    parser.add_argument("--out")
    args = parser.parse_args()
    if args.fresh is not None:
        return fresh(args.fresh, args.count, args.out)
    text = FACTORY.read_text(encoding="utf-8")
    originals = parse_originals(text)
    rng = random.Random(SEED)
    pool = build_pool(rng, originals)
    chosen = choose(pool)
    levels = assign_names(chosen)
    verify(levels)
    intro_at, _ = verify_plan(levels)
    scores = check_breathers(levels)
    report(levels, scores, intro_at)
    if args.text:
        print(factory_text(levels))
    if args.write:
        FACTORY.write_text(factory_text(levels), encoding="utf-8")
        print("Wrote %s" % FACTORY)
    return 0


if __name__ == "__main__":
    sys.exit(main())
