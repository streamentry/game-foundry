#!/usr/bin/env python3
"""Generate and verify Renzoku Meadow levels (4x4 full Renzoku, stdlib only, deterministic).

Model (matches games/renzoku-meadow/scripts/rules.gd):
  - A 4x4 grid of digits 1..4. Each row and column holds each digit once.
  - For every neighbouring pair (horizontal and vertical), the two digits differ by
    exactly 1 if the edge is marked (a dot), and do not differ by 1 otherwise.
  - Givens are fixed digits. A level is (dots, givens); the answer is the unique grid
    that satisfies all of it.

Core (every board): the Latin rule and "a dot means the two digits differ by one".

Uniqueness: a full grid fixes its 24 edges, so the dot pattern of a grid is shared by
every grid with the same pattern (2 or 4 grids). A set of givens gives a unique
solution exactly when one grid in that group matches the givens. This is the same
answer as rules.gd count_solutions; every chosen board is also re-checked with the
exhaustive solver `solve()` below. Boards with no givens are impossible in this model
because every pattern group has more than one grid.

Candidates: every (pattern, 1..3 givens) pair with a unique solution, deduplicated under
the 16 symmetries of the board (8 grid symmetries and digit reversal 1..4 <-> 4..1).

Ideas (DESIGN.md § Level plan): an idea is a tag computed from a board's data. Tags
covering 60% or more of the candidates are not ideas; they are part of the core
(IDEA_CANDIDATES filtered by coverage below). Board 1 uses no idea tag.

Breathers (QA checklist L6): boards 9, 18, ..., 117 are easier "breather" boards.
Difficulty is solver effort from `difficulty()`: the number of legal partial placements
a row-major backtracking search makes over the whole board (no early stop).

Schedule: boards are picked in order. Each board is the still-unused candidate whose
difficulty rank is closest to a target. The target rises gently across the
non-breather boards and resets to an easy value at each breather. Only candidates whose
idea tags are already introduced, plus the one idea due on this board, are allowed.
Two idea-introduced boards are followed by two boards that reuse the idea. Consecutive
boards differ in their given squares and by at least 6 dots.

Usage:
  python3 tools/levelgen/renzoku-meadow.py --fresh SEED [--count N] [--out PATH]
      makes N new boards (default 20) from SEED: candidates from the same builder (build_pool),
      minus every shipped board under the symmetry key, checked with the exhaustive solver
      (one solution, equal to the stored solution). Nothing under games/ is written; --out
      writes the boards as JSON to that path. Prints one FRESH line and exits 0 only when
      made == verified == N. Fresh boards are not placed on the idea schedule or breathers.
  python3 tools/levelgen/renzoku-meadow.py --write
      Rewrites games/renzoku-meadow/scripts/level_factory.gd (and prints the plan to stderr).
  python3 tools/levelgen/renzoku-meadow.py > games/renzoku-meadow/scripts/level_factory.gd
      Same output on stdout.
"""
from __future__ import annotations

import itertools
import json
import random
import sys
import time
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "renzoku-meadow" / "scripts" / "level_factory.gd"

SEED = 20261129
COUNT = 120
SIZE = 4
CELLS = SIZE * SIZE
DIGITS = (1, 2, 3, 4)
MAX_GAP = 12
COVERAGE_CORE = 0.60

# 1-based board numbers that must be breathers (QA checklist L6): 9, 18, ..., 117.
BREATHERS = list(range(9, COUNT + 1, 9))

CORNERS = (0, 3, 12, 15)
CENTRE = (5, 6, 9, 10)

# Same edge order as rules.gd _edges(): each pair is (a, b) with a < b.
EDGES: list[tuple[int, int]] = []
for _p in range(CELLS):
    if _p % SIZE < SIZE - 1:
        EDGES.append((_p, _p + 1))
    if _p < CELLS - SIZE:
        EDGES.append((_p, _p + SIZE))

UNITS = [[r * SIZE + c for c in range(SIZE)] for r in range(SIZE)] + \
        [[r * SIZE + c for r in range(SIZE)] for c in range(SIZE)]

# Name pools in the game's tone: short, gentle, outdoors or evening.
FIRST_WORDS = [
    "Clover", "Thistle", "Lark", "Poppy", "Willow", "Fern", "Orchard", "Hollow",
    "Pebble", "Dapple", "Sunny", "Harvest", "Heather", "Ember", "Morning", "Brook",
    "Hazel", "Maple", "Linden", "Bramble", "Honey", "Cedar", "Juniper", "Mossy",
    "Marigold", "Foxglove", "Daisy", "Sparrow", "Bluebell", "Lantern", "Ripple",
    "Tansy", "Orchid", "Plum", "Quince", "Russet", "Silver", "Velvet", "Amber",
    "Lilac", "Gentle", "Golden", "Summer", "Autumn", "Winter", "Fallow", "Dewy",
]
SECOND_WORDS = [
    "Path", "Lane", "Stile", "Hedge", "Pond", "Bench", "Gable", "Trellis", "Glade",
    "Steps", "Bridge", "Corner", "Mill", "Hillock", "Bower", "Wicket", "Nook",
    "Common", "Terrace", "Paddock", "Patch", "Ridge", "Garden", "Grove", "Dell",
    "Knoll", "Shelter", "Wall", "Rows", "Pasture", "Lawn", "Chimes", "Acorns",
    "Stones", "Pillow", "Pergola", "Cloud", "Kettle", "Basket", "Thimble", "Anchor",
]

# Every idea a board may use. Ideas covering COVERAGE_CORE or more of the candidates are
# dropped from the list at run time (they belong to the core).
IDEA_CANDIDATES = [
    "two_givens", "corner_given", "centre_given", "negative", "three_chains",
    "two_junctions", "sparse", "border_dense", "centre_dots3", "dense", "very_sparse",
    "very_dense", "two_chains", "chain", "junction", "endpoint", "three_givens",
]


def latin_squares() -> list[tuple[int, ...]]:
    rows = list(itertools.permutations(DIGITS))
    out: list[tuple[int, ...]] = []

    def build(chosen: list[tuple[int, ...]]) -> None:
        if len(chosen) == SIZE:
            out.append(tuple(v for row in chosen for v in row))
            return
        for row in rows:
            if all(row[c] != prev[c] for prev in chosen for c in range(SIZE)):
                build(chosen + [row])

    build([])
    return out


def dots_of(grid: tuple[int, ...]) -> tuple[tuple[int, int], ...]:
    return tuple((a, b) for a, b in EDGES if abs(grid[a] - grid[b]) == 1)


def grid_ok(grid: list[int], dotset: set[tuple[int, int]]) -> bool:
    """Mirror of rules.gd _partial: Latin on filled cells, edge rule where both filled."""
    for unit in UNITS:
        seen: set[int] = set()
        for p in unit:
            v = grid[p]
            if v:
                if v in seen:
                    return False
                seen.add(v)
    for a, b in EDGES:
        if grid[a] and grid[b] and (abs(grid[a] - grid[b]) == 1) != ((a, b) in dotset):
            return False
    return True


def solve(dots: list[list[int]], givens: list[list[int]], limit: int = 2) -> tuple[int, list[int] | None]:
    """Exhaustive backtracking, a mirror of rules.gd count_solutions.
    Returns (count capped at limit, first solution found)."""
    dotset = {(a, b) for a, b in dots}
    grid = [0] * CELLS
    for p, v in givens:
        if grid[p] != 0:
            return 0, None
        grid[p] = v
    if not grid_ok(grid, dotset):
        return 0, None
    empties = [p for p in range(CELLS) if grid[p] == 0]
    count = 0
    first: list[int] | None = None

    def search(i: int) -> None:
        nonlocal count, first
        if count >= limit:
            return
        if i == len(empties):
            count += 1
            if first is None:
                first = list(grid)
            return
        p = empties[i]
        for v in DIGITS:
            grid[p] = v
            if grid_ok(grid, dotset):
                search(i + 1)
            grid[p] = 0
            if count >= limit:
                return

    search(0)
    return count, first


def positive_count(dots: list[list[int]], givens: list[list[int]], limit: int = 2) -> int:
    """Solutions under the dot rule alone (Latin, givens, marked edges differ by one).
    Unmarked edges are not checked. Two or more means the no-dot rule is needed to reach
    one solution (ablation of the negative rule). Mirrors level_plan.gd _positive_count()."""
    dotset = {(min(a, b), max(a, b)) for a, b in dots}
    grid = [0] * CELLS
    for p, v in givens:
        grid[p] = v

    def legal(i: int, v: int) -> bool:
        r, c = divmod(i, SIZE)
        for k in range(SIZE):
            if k != c and grid[r * SIZE + k] == v:
                return False
            if k != r and grid[k * SIZE + c] == v:
                return False
        for a, b in EDGES:
            if i not in (a, b):
                continue
            other = b if a == i else a
            if (a, b) in dotset and grid[other] and abs(grid[other] - v) != 1:
                return False
        return True

    for p, v in givens:
        if not legal(p, v):
            return 0
    count = 0

    def search(i: int) -> None:
        nonlocal count
        if count >= limit:
            return
        if i == CELLS:
            count += 1
            return
        if grid[i]:
            search(i + 1)
            return
        for v in DIGITS:
            if legal(i, v):
                grid[i] = v
                search(i + 1)
                grid[i] = 0
                if count >= limit:
                    return

    search(0)
    return count


def _is_border(a: int, b: int) -> bool:
    """True when both squares of a dot lie on the same outer edge of the board."""
    ra, ca, rb, cb = a // SIZE, a % SIZE, b // SIZE, b % SIZE
    return (ra == rb and ra in (0, SIZE - 1)) or (ca == cb and ca in (0, SIZE - 1))


def tags_of(dots: list[list[int]], givens: list[list[int]]) -> frozenset[str]:
    """Idea tags a board uses, computed from its data. Mirrors level_plan.gd ideas_in()."""
    deg: Counter[int] = Counter()
    neighbours: dict[int, set[int]] = {}
    for a, b in dots:
        deg[a] += 1
        deg[b] += 1
        neighbours.setdefault(a, set()).add(b)
        neighbours.setdefault(b, set()).add(a)
    n = len(dots)
    tags: set[str] = set()
    if len(givens) == 2:
        tags.add("two_givens")
    if len(givens) == 3:
        tags.add("three_givens")
    for cell, digit in givens:
        if cell in CORNERS:
            tags.add("corner_given")
        if cell in CENTRE:
            tags.add("centre_given")
        if digit in (1, 4) and deg[cell] >= 1:
            tags.add("endpoint")
    junctions = sum(1 for v in deg.values() if v >= 3)
    if junctions >= 1:
        tags.add("junction")
    if junctions >= 2:
        tags.add("two_junctions")
    chains = 0
    for b, nb in neighbours.items():
        for a in nb:
            for c in nb:
                if a < c and a + c == 2 * b:
                    chains += 1
    if chains >= 1:
        tags.add("chain")
    if chains >= 2:
        tags.add("two_chains")
    if chains >= 3:
        tags.add("three_chains")
    if sum(1 for a, b in dots if _is_border(a, b)) >= 8:
        tags.add("border_dense")
    if sum(1 for a, b in dots if a in CENTRE and b in CENTRE) >= 3:
        tags.add("centre_dots3")
    if n >= 14:
        tags.add("dense")
    if n >= 18:
        tags.add("very_dense")
    if n <= 8:
        tags.add("sparse")
    if n <= 6:
        tags.add("very_sparse")
    if positive_count(dots, givens) >= 2:
        tags.add("negative")
    return frozenset(tags)


def _transforms() -> list[tuple[list[int], bool]]:
    maps = [
        lambda r, c: (r, c), lambda r, c: (c, r), lambda r, c: (r, SIZE - 1 - c),
        lambda r, c: (SIZE - 1 - r, c), lambda r, c: (SIZE - 1 - r, SIZE - 1 - c),
        lambda r, c: (SIZE - 1 - c, r), lambda r, c: (c, SIZE - 1 - r),
        lambda r, c: (SIZE - 1 - c, SIZE - 1 - r),
    ]
    out = []
    for f in maps:
        idx = [0] * CELLS
        for p in range(CELLS):
            rr, cc = f(*divmod(p, SIZE))
            idx[p] = rr * SIZE + cc
        for flip in (False, True):
            out.append((idx, flip))
    return out


TRANSFORMS = _transforms()


def canonical(dots: list[list[int]], givens: list[list[int]]) -> tuple:
    best = None
    for idx, flip in TRANSFORMS:
        d = tuple(sorted(tuple(sorted((idx[a], idx[b]))) for a, b in dots))
        g = tuple(sorted((idx[p], (SIZE + 1 - v) if flip else v) for p, v in givens))
        key = (d, g)
        if best is None or key < best:
            best = key
    return best


def make_candidates() -> dict[tuple, tuple]:
    """Map canonical key -> (dots, givens, solution) for every unique 1..3-given board."""
    groups: dict[tuple, list[tuple[int, ...]]] = {}
    for grid in latin_squares():
        groups.setdefault(dots_of(grid), []).append(grid)
    out: dict[tuple, tuple] = {}
    for pattern, members in groups.items():
        dots = [list(e) for e in pattern]
        for grid in members:
            for k in (1, 2, 3):
                for cells in itertools.combinations(range(CELLS), k):
                    matches = [m for m in members if all(m[c] == grid[c] for c in cells)]
                    if len(matches) != 1:
                        continue
                    givens = [[c, grid[c]] for c in cells]
                    key = canonical(dots, givens)
                    if key not in out:
                        out[key] = (dots, givens, list(grid))
    return out


def difficulty(dots: list[list[int]], givens: list[list[int]]) -> int:
    """Solver effort: legal partial placements in a row-major backtracking search.

    Cells are filled 0..15 in order and digits 1..4 are tried ascending. A digit is
    legal when it repeats no digit in its row or column, matches a given on its cell,
    and satisfies the edge rule with each already-filled neighbour (left and up).
    Every legal placement counts one node. The search runs over the whole board.
    games/renzoku-meadow/tests/test_breathers.gd counts the same nodes.
    """
    dotset = {(min(a, b), max(a, b)) for a, b in dots}
    fixed = {int(c): int(v) for c, v in givens}
    grid = [0] * CELLS
    nodes = 0

    def place(i: int) -> None:
        nonlocal nodes
        if i == CELLS:
            return
        r, c = divmod(i, SIZE)
        neighbours = ([i - 1] if c > 0 else []) + ([i - SIZE] if r > 0 else [])
        for v in DIGITS:
            if any(grid[r * SIZE + k] == v for k in range(c)):
                continue
            if any(grid[k * SIZE + c] == v for k in range(r)):
                continue
            if i in fixed and fixed[i] != v:
                continue
            grid[i] = v
            if not all((abs(grid[a] - v) == 1) == ((a, i) in dotset) for a in neighbours):
                grid[i] = 0
                continue
            nodes += 1
            place(i + 1)
            grid[i] = 0

    place(0)
    return nodes


def pick_names(count: int) -> list[str]:
    rng = random.Random(SEED)
    pool = [f"{a} {b}" for a in FIRST_WORDS for b in SECOND_WORDS]
    rng.shuffle(pool)
    names: list[str] = []
    for name in pool:
        if name in names:
            continue
        names.append(name)
        if len(names) == count:
            return names
    raise SystemExit("not enough distinct names")


def build_pool() -> tuple[list[dict], dict[str, float]]:
    raw = []
    for key, (dots, givens, solution) in make_candidates().items():
        raw.append({
            "key": key, "dots": dots, "givens": givens, "solution": solution,
            "tags": tags_of(dots, givens), "diff": difficulty(dots, givens),
            "givenset": frozenset(c for c, _ in givens),
            "dotset": {tuple(sorted(e)) for e in dots},
        })
    total = len(raw)
    coverage = {t: sum(1 for c in raw if t in c["tags"]) / total for t in IDEA_CANDIDATES}
    ideas = [t for t in IDEA_CANDIDATES if coverage[t] < COVERAGE_CORE]
    pool = []
    for c in raw:
        c["tags"] = frozenset(c["tags"] & set(ideas))
        if c["tags"] or len(c["givens"]) == 1:
            pool.append(c)
    pool.sort(key=lambda c: (c["diff"], c["key"]))
    for rank, c in enumerate(pool):
        c["rank"] = rank
    build_pool.ideas = ideas  # type: ignore[attr-defined]
    return pool, coverage


def intro_boards(count_ideas: int) -> list[int]:
    """Board numbers that introduce ideas 1..K. The first intro is at board 2 (board 1 uses no
    idea): only 12 candidates use no idea, and boards 2 and 3 cannot both be easy without one,
    so a later first intro forces a spike. The last is at COUNT - 10 or later, with gaps of at
    most MAX_GAP."""
    if count_ideas < 2:
        raise SystemExit("need at least two ideas")
    start, last = 2, COUNT - 10
    gap = (last - start) / (count_ideas - 1)
    if gap > MAX_GAP:
        raise SystemExit(f"{count_ideas} ideas cannot keep gaps at {MAX_GAP} or less")
    boards = [round(start + i * gap) for i in range(count_ideas)]
    return boards


def schedule(pool: list[dict], ideas: list[str]) -> tuple[list[dict], dict[int, str]]:
    total = len(pool)
    breathers = set(BREATHERS)
    free = [t for t in range(2, COUNT + 1) if t not in breathers]
    free_pos = {t: i for i, t in enumerate(free)}
    intro_at = dict(zip(intro_boards(len(ideas)), ideas))
    seen: set[str] = set()
    used: set[tuple] = set()
    chosen: list[dict] = []
    fallbacks: list[int] = []
    # The ramp never falls between boards: a non-breather board's target is at least the rank
    # of the last non-breather board, so no board is much harder than the five after it.
    # Breathers are exempt: they are forced low on purpose.
    floor_rank = 0
    for t in range(1, COUNT + 1):
        if t == 1:
            frac = 0.0
        elif t in breathers:
            frac = 0.25
        else:
            frac = 0.30 + 0.65 * free_pos[t] / (len(free) - 1)
        target = frac * (total - 1)
        if t not in breathers and t != 1:
            target = max(target, floor_rank)
        new = intro_at.get(t)
        must = {intro_at[p] for p in (t - 1, t - 2) if p in intro_at}
        allowed_new = {new} if new else set()
        prev = chosen[-1] if chosen else None
        best = None
        relaxed = False
        for strict in (True, False):
            for c in pool:
                if c["key"] in used:
                    continue
                if not (c["tags"] - seen) <= allowed_new:
                    continue
                if new and new not in c["tags"]:
                    continue
                if not must <= c["tags"]:
                    continue
                if prev and c["givenset"] == prev["givenset"]:
                    continue
                if strict and prev and c["dotset"] == prev["dotset"]:
                    continue
                score = (abs(c["rank"] - target), c["rank"])
                if best is None or score < best[0]:
                    best = (score, c)
            if best is not None:
                relaxed = not strict
                break
        if relaxed:
            fallbacks.append(t)
        if best is None:
            fits = [c for c in pool if c["key"] not in used and c["tags"] <= (seen | allowed_new)]
            raise SystemExit(f"no candidate for board {t} (intro={new}, must={sorted(must)}, "
                             f"seen={sorted(seen)}, fits={len(fits)}, with_must={sum(1 for c in fits if must <= c['tags'])})")
        c = best[1]
        used.add(c["key"])
        seen |= c["tags"]
        chosen.append(c)
        if t not in breathers and t != 1:
            floor_rank = c["rank"]
    print(f"boards where the previous board's dot pattern could not be avoided: {fallbacks}", file=sys.stderr)
    return chosen, intro_at


def check_plan(levels: list[dict], ideas: list[str]) -> list[tuple[int, str]]:
    """Idea plan checks (mirrors tests/test_level_plan.gd). Returns [(board, new idea)]."""
    seen: set[str] = set()
    intro: list[tuple[int, str]] = []
    tags_by_board = []
    for index, lv in enumerate(levels, start=1):
        tags = set(lv["tags"])
        tags_by_board.append(tags)
        new = sorted(tags - seen)
        if len(new) > 1:
            raise SystemExit(f"board {index} adds more than one idea: {new}")
        if new:
            intro.append((index, new[0]))
        seen |= tags
        if not tags <= set(ideas):
            raise SystemExit(f"board {index} has an unnamed idea")
    if len(tags_by_board[0]) > min(len(t) for t in tags_by_board):
        raise SystemExit("board 1 does not have the fewest ideas")
    for i in range(1, len(intro)):
        if intro[i][0] - intro[i - 1][0] > MAX_GAP:
            raise SystemExit("gap above 12 between ideas")
    if not intro or intro[-1][0] < COUNT - MAX_GAP:
        raise SystemExit("the last new idea is before board N-12")
    for number, tag in intro:
        for follow in range(number + 1, min(number + 2, COUNT) + 1):
            if tag not in tags_by_board[follow - 1]:
                raise SystemExit(f"idea {tag} from board {number} is not reused on board {follow}")
    return intro


def check_breathers(scores: list[int]) -> None:
    """Board 1 is among the three easiest; each breather is below the mean of the four
    boards before it and below the board after it."""
    if scores[0] > sorted(scores)[2]:
        raise SystemExit("board 1 must be among the 3 easiest")
    for p in BREATHERS:
        b = p - 1
        if not (4 * scores[b] < sum(scores[b - 4:b]) and scores[b] < scores[b + 1]):
            raise SystemExit("no breather at board %d" % p)


def shipped_keys() -> set:
    """Canonical keys of the boards in games/renzoku-meadow/scripts/level_factory.gd."""
    text = FACTORY.read_text(encoding="utf-8")
    block = text.split("const FIXTURES:Array=[\n", 1)[1].split("\n]\nstatic func make", 1)[0]
    keys = set()
    for line in block.splitlines():
        line = line.strip().rstrip(",")
        if line:
            entry = json.loads(line)
            keys.add(canonical(entry["dots"], entry["givens"]))
    return keys


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Sorrel Walk", "Tansy Lane", "Pimpernel Path", "Teasel Stile", "Cowslip Hedge",
    "Foxglove Pond", "Wagtail Bench", "Quince Gable", "Lupin Trellis", "Heron Glade",
    "Sedge Steps", "Iris Bridge", "Yarrow Corner", "Almond Mill", "Acorn Hillock",
    "Teal Bower", "Beech Wicket", "Rosehip Nook", "Ivy Common", "Snowdrop Terrace",
    "Thyme Paddock", "Nettle Patch", "Wren Ridge", "Hawthorn Garden", "Elder Grove",
    "Fennel Dell", "Chicory Path", "Gorse Lane", "Dunnock Stile", "Plum Hedge",
    "Shadow Pond", "Lilac Bench", "Oak Gable", "Clematis Trellis", "Starling Glade",
    "Rushy Steps", "Violet Bridge", "Parsley Corner", "Hollyhock Mill", "Bluebell Hillock",
    "Pear Bower", "Moth Wicket", "Lavender Nook", "Hazel Common", "Marigold Terrace",
    "Meadow Paddock", "Dandelion Patch", "Gull Ridge", "Cedar Garden", "Linnet Grove",
    "Aster Dell", "Sage Path", "Cobweb Lane", "Dogrose Stile", "Crocus Hedge",
    "Burdock Pond", "Vetch Bench", "Chestnut Gable", "Clover Trellis", "Mallow Glade",
]


def fresh(seed: int, count: int, out: Path | None) -> int:
    started = time.time()
    shipped = shipped_keys()
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        sys.stderr.write("FRESH_NAMES contains duplicates\n")
        return 1
    name_pool = [name for name in FRESH_NAMES if name not in set(pick_names(COUNT))]
    if len(name_pool) < count:
        sys.stderr.write("not enough unused fresh names: need %d, have %d\n" % (count, len(name_pool)))
        return 1
    pool, _coverage = build_pool()
    candidates = [c for c in pool if c["key"] not in shipped]
    rng = random.Random(seed)
    picked = rng.sample(candidates, count) if len(candidates) >= count else list(candidates)
    verified: list[dict] = []
    seen: set = set()
    for c in picked:
        key = canonical(c["dots"], c["givens"])
        count_found, first = solve(c["dots"], c["givens"])
        if key in shipped or key in seen:
            continue
        if count_found != 1 or first != c["solution"]:
            sys.stderr.write("fresh board rejected: solver count %d\n" % count_found)
            continue
        seen.add(key)
        verified.append(c)
    shipped_duplicates = sum(1 for c in picked if canonical(c["dots"], c["givens"]) in shipped)
    for c, name in zip(verified, name_pool):
        c["name"] = name
    if out is not None:
        boards = [{"name": c["name"], "dots": c["dots"], "givens": c["givens"], "solution": c["solution"]}
                  for c in verified]
        out.write_text(json.dumps(boards), encoding="utf-8")
    seconds = round(time.time() - started, 1)
    print("FRESH renzoku-meadow seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%s" % (
        seed, len(picked), len(verified), shipped_duplicates, seconds))
    ok = len(picked) == count and len(verified) == count and shipped_duplicates == 0
    return 0 if ok else 1


def main() -> int:
    if "--fresh" in sys.argv:
        args = sys.argv[1:]

        def option(name: str, default: str | None) -> str | None:
            if name not in args:
                return default
            index = args.index(name)
            if index + 1 >= len(args):
                raise SystemExit("%s needs a value" % name)
            return args[index + 1]

        seed = int(option("--fresh", "0"))
        if seed == SEED:
            raise SystemExit("--fresh needs a seed different from the shipped seed %d" % SEED)
        out_text = option("--out", None)
        return fresh(seed, int(option("--count", "20")), Path(out_text) if out_text else None)
    write = "--write" in sys.argv
    pool, coverage = build_pool()
    ideas = build_pool.ideas  # type: ignore[attr-defined]
    print("coverage of candidate features (share of boards):", file=sys.stderr)
    for tag in IDEA_CANDIDATES:
        print(f"  {tag:<14} {coverage[tag]:.2f}{'  -> core' if tag not in ideas else ''}", file=sys.stderr)
    print(f"candidates={len(pool)} ideas={ideas}", file=sys.stderr)

    chosen, intro_at = schedule(pool, ideas)
    names = pick_names(COUNT)
    levels = [{"name": names[i], "dots": c["dots"], "givens": c["givens"],
               "solution": c["solution"], "tags": c["tags"], "diff": c["diff"]}
              for i, c in enumerate(chosen)]

    scores = [lv["diff"] for lv in levels]
    check_breathers(scores)
    intro = check_plan(levels, ideas)

    seen_raw: set[str] = set()
    seen_canon: set[tuple] = set()
    for index, lv in enumerate(levels, start=1):
        dots, givens, solution = lv["dots"], lv["givens"], lv["solution"]
        count, first = solve(dots, givens)
        if count != 1 or first != solution:
            raise SystemExit(f"board {index} ({lv['name']}): solver count={count}")
        raw = json.dumps([dots, givens, solution], separators=(",", ":"))
        if raw in seen_raw:
            raise SystemExit(f"board {index}: identical data")
        seen_raw.add(raw)
        key = canonical(dots, givens)
        if key in seen_canon:
            raise SystemExit(f"board {index}: symmetric duplicate")
        seen_canon.add(key)

    print("difficulty (board: nodes): " + ", ".join(f"{i + 1}: {s}" for i, s in enumerate(scores)),
          file=sys.stderr)
    print("breathers at: " + ", ".join(f"{p}({scores[p - 1]})" for p in BREATHERS), file=sys.stderr)
    print("idea schedule (board: new idea): " + ", ".join(f"{b}: {t}" for b, t in intro), file=sys.stderr)
    print(f"boards={len(levels)} ideas={len(intro)}", file=sys.stderr)

    lines = [
        "extends RefCounted",
        f"## {COUNT} original full Renzoku 4x4 grids; unmarked edges MUST be nonconsecutive.",
        "## Generated and proven to have exactly one solution by tools/levelgen/renzoku-meadow.py.",
        f"const COUNT:int={COUNT}",
        "const FIXTURES:Array=[",
    ]
    for lv in levels:
        entry = {"name": lv["name"], "dots": lv["dots"], "givens": lv["givens"],
                 "solution": lv["solution"]}
        lines.append(json.dumps(entry, separators=(",", ":")) + ",")
    lines += [
        "]",
        "static func make(index:int)->Dictionary:",
        "    var p:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]",
        '    return {"name":p["name"],"size":4,"dots":p["dots"].duplicate(true),"givens":p["givens"].duplicate(true)}',
        "static func reference_solution(index:int)->Array:",
        '    return FIXTURES[clampi(index,0,COUNT-1)]["solution"].duplicate()',
    ]
    text = "\n".join(lines) + "\n"
    if write:
        FACTORY.write_text(text)
        print(f"wrote {FACTORY}", file=sys.stderr)
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
