#!/usr/bin/env python3
"""Generate and verify Renzoku Meadow levels (4x4 full Renzoku, stdlib only, deterministic).

Model (matches games/renzoku-meadow/scripts/rules.gd):
  - A 4x4 grid of digits 1..4. Each row and column holds each digit once.
  - For every neighbouring pair (horizontal and vertical), the two digits differ by
    exactly 1 if the edge is marked (a dot), and do not differ by 1 otherwise.
  - Givens are fixed digits. A level is (name, dots, givens); the answer is the unique
    grid that satisfies all of it.

Uniqueness: an exhaustive backtracking solver, a mirror of rules.gd count_solutions,
counts solutions and stops at 2. A level is accepted only when exactly one exists
and it equals the generated answer. The existing six levels are re-checked by the
same solver and must pass too.

Generation: every full grid has a dot pattern (its 24 edges). Only 280 patterns occur,
each shared by 2 or 4 grids, so every level needs at least one given. Candidates are
(pattern, one given) pairs whose given leaves exactly one grid. Candidates that match
under the 16 symmetries of the board (8 grid symmetries, digit reversal 1..4 <-> 4..1)
are dropped as duplicates. The rest are ranked by a constraint-propagation depth
(easier = solved by propagation in fewer rounds; search-only = hardest), and 54 are
picked evenly across that ranking so the ramp rises from gentle to demanding.

Breathers (QA checklist L6): boards 9, 18, 27, 36, 45, 54 are easier "breather" boards.
Difficulty is solver effort from `difficulty()`: the number of legal partial placements
a row-major backtracking search makes over the whole board (no early stop), checking
givens, Latin rows/columns and edge rules against already-filled neighbours as each cell
is filled. `breather_order()` is a fixed permutation of the 60 boards; names travel with
their boards. Board 1 stays first when it is among the three easiest.

Usage:
  python3 tools/levelgen/renzoku-meadow.py > games/renzoku-meadow/scripts/level_factory.gd
  Report to stderr; stdout is the complete level_factory.gd (breather order applied).
  python3 tools/levelgen/renzoku-meadow.py --reorder
      Only reorder the 60 FIXTURES already in scripts/level_factory.gd (no regeneration);
      contents are unchanged, the file is rewritten in place.
"""
from __future__ import annotations

import itertools
import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "renzoku-meadow" / "scripts" / "level_factory.gd"

SEED = 20261129
COUNT = 60
SIZE = 4
CELLS = SIZE * SIZE
DIGITS = (1, 2, 3, 4)

# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = [9, 18, 27, 36, 45, 54]

# Same edge order as rules.gd _edges(): each pair is [a, b] with a < b.
EDGES = []
for _p in range(CELLS):
    if _p % SIZE < SIZE - 1:
        EDGES.append((_p, _p + 1))
    if _p < CELLS - SIZE:
        EDGES.append((_p, _p + SIZE))

UNITS = [[r * SIZE + c for c in range(SIZE)] for r in range(SIZE)] + \
        [[r * SIZE + c for r in range(SIZE)] for c in range(SIZE)]

# The six levels already in the game. Kept verbatim as levels 1..6.
EXISTING = [
    ("Meadow Gate", [[0,1],[0,4],[1,2],[1,5],[2,3],[2,6],[3,7],[4,5],[6,7],[8,9],[8,12],[9,10],[9,13],[10,11],[10,14],[11,15],[12,13],[14,15]], [[12,2]], [4,3,2,1,3,4,1,2,1,2,3,4,2,1,4,3]),
    ("Four Winds", [[0,1],[0,4],[1,2],[1,5],[3,7],[4,5],[6,7],[8,9],[9,10],[9,13],[10,11],[10,14],[11,15],[13,14],[14,15]], [[9,2]], [2,3,4,1,3,4,1,2,1,2,3,4,4,1,2,3]),
    ("Quiet Fences", [[0,1],[0,4],[1,5],[2,6],[3,7],[6,7],[8,9],[8,12],[9,13],[10,14],[11,15],[14,15]], [[12,4]], [2,3,1,4,1,4,2,3,3,2,4,1,4,1,3,2]),
    ("Leafy Walk", [[0,1],[0,4],[1,2],[1,5],[2,6],[3,7],[5,6],[6,7],[8,9],[8,12],[9,10],[9,13],[10,14],[11,15],[13,14],[14,15]], [[6,2]], [3,2,1,4,4,1,2,3,2,3,4,1,1,4,3,2]),
    ("Evening Dots", [[0,1],[1,2],[1,5],[2,3],[2,6],[4,8],[7,11],[9,13],[10,14],[12,13],[13,14],[14,15]], [[8,2]], [1,2,3,4,3,1,4,2,2,4,1,3,4,3,2,1]),
    ("Final Field", [[1,2],[1,5],[2,6],[5,6],[8,12],[11,15]], [[11,3]], [1,3,2,4,4,2,3,1,2,4,1,3,3,1,4,2]),
]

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


def propagate(dots: list[list[int]], givens: list[list[int]]) -> tuple[bool, int, int]:
    """Constraint propagation (Latin singles, hidden singles, edge arc consistency).
    Returns (solved_by_propagation, rounds_that_changed_something, unresolved_cells).
    Used only to rank difficulty, never to prove uniqueness."""
    dotset = {(a, b) for a, b in dots}
    dom: list[set[int]] = [set(DIGITS) for _ in range(CELLS)]
    for p, v in givens:
        dom[p] = {v}
    rounds = 0
    while True:
        before = [frozenset(d) for d in dom]
        for unit in UNITS:
            for p in unit:
                if len(dom[p]) == 1:
                    v = next(iter(dom[p]))
                    for q in unit:
                        if q != p:
                            dom[q].discard(v)
            for v in DIGITS:
                where = [p for p in unit if v in dom[p]]
                if not where:
                    return False, rounds, CELLS
                if len(where) == 1 and len(dom[where[0]]) > 1:
                    dom[where[0]] = {v}
        for a, b in EDGES:
            if (a, b) in dotset:
                dom[a] = {v for v in dom[a] if any(abs(v - w) == 1 for w in dom[b])}
                dom[b] = {w for w in dom[b] if any(abs(w - v) == 1 for v in dom[a])}
            else:
                dom[a] = {v for v in dom[a] if any(abs(v - w) != 1 for w in dom[b])}
                dom[b] = {w for w in dom[b] if any(abs(w - v) != 1 for v in dom[a])}
        if any(not d for d in dom):
            return False, rounds, CELLS
        if [frozenset(d) for d in dom] == before:
            break
        rounds += 1
    unresolved = sum(1 for d in dom if len(d) > 1)
    return unresolved == 0, rounds, unresolved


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
    """Map canonical key -> (dots, givens, solution, hardness) for every one-given level."""
    squares = latin_squares()
    groups: dict[tuple, list[tuple[int, ...]]] = {}
    for grid in squares:
        groups.setdefault(dots_of(grid), []).append(grid)
    out: dict[tuple, tuple] = {}
    for pattern, members in groups.items():
        dots = [list(e) for e in pattern]
        for grid in members:
            for cell in range(CELLS):
                givens = [[cell, grid[cell]]]
                matches = [g for g in members if g[cell] == grid[cell]]
                if len(matches) != 1:
                    continue
                key = canonical(dots, givens)
                solved, rounds, unresolved = propagate(dots, givens)
                hardness = (0 if solved else 1, rounds, unresolved)
                if key not in out or (hardness, dots, givens) < (out[key][3], out[key][0], out[key][1]):
                    out[key] = (dots, givens, list(grid), hardness)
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


def breather_order(levels: list[tuple]) -> list[tuple]:
    """Fixed permutation of (name, dots, givens, solution) tuples.

    Board 1 is the easiest, breathers take the next easiest boards, and the remaining
    boards keep their score order in ascending runs. Board 1 keeps its place only when
    it is already among the three easiest boards.
    """
    count = len(levels)
    scores = [difficulty(lv[1], lv[2]) for lv in levels]
    # Ties break on the board name (unique), so the order does not depend on input order.
    rank = sorted(range(count), key=lambda i: (scores[i], levels[i][0]))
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
    ordered: list = [None] * count
    for idx, slot in slot_of.items():
        ordered[slot] = levels[idx]
    assert all(e is not None for e in ordered), "every slot filled"
    return ordered


def check_breathers(levels: list[tuple]) -> list[int]:
    """Board 1 is among the three easiest; each breather is below the mean of the four
    boards before it and below the board after it."""
    scores = [difficulty(lv[1], lv[2]) for lv in levels]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        before = sum(scores[b - 4:b]) / 4
        assert scores[b] < before and scores[b] < scores[b + 1], "no breather at board %d" % p
    return scores


FIXTURES_RE = r"const FIXTURES:Array=\[\n(.*?)\n\]\n(?=static func)"


def reorder_only() -> int:
    """Reorder the FIXTURES already in the factory file. Contents must not change."""
    text = FACTORY.read_text()
    arr = re.search(FIXTURES_RE, text, re.S)
    if not arr:
        raise SystemExit("FIXTURES block not found")
    entries = [json.loads(line.rstrip(",")) for line in arr.group(1).split("\n")]
    if len(entries) != COUNT:
        raise SystemExit(f"expected {COUNT} boards, found {len(entries)}")
    levels = [(e["name"], e["dots"], e["givens"], e["solution"]) for e in entries]
    for index, (name, dots, givens, solution) in enumerate(levels, start=1):
        count, first = solve(dots, givens)
        if count != 1 or first != solution:
            raise SystemExit(f"level {index} ({name}): solver count={count}")
    before = sorted(json.dumps(lv, sort_keys=True) for lv in levels)
    ordered = breather_order(levels)
    if before != sorted(json.dumps(lv, sort_keys=True) for lv in ordered):
        raise SystemExit("contents changed")
    scores = check_breathers(ordered)
    print("difficulty (board: nodes): " + ", ".join(f"{i + 1}: {s}" for i, s in enumerate(scores)),
          file=sys.stderr)
    print("breathers at: " + ", ".join(f"{p}({scores[p - 1]})" for p in BREATHERS), file=sys.stderr)
    body = "\n".join(
        json.dumps({"name": n, "dots": d, "givens": g, "solution": s}, separators=(",", ":")) + ","
        for n, d, g, s in ordered
    )
    new_text = re.sub(FIXTURES_RE, lambda _: "const FIXTURES:Array=[\n" + body + "\n]\n",
                      text, count=1, flags=re.S)
    FACTORY.write_text(new_text)
    print(f"reordered {FACTORY}", file=sys.stderr)
    return 0


def pick_names(count: int, taken: set[str]) -> list[str]:
    rng = random.Random(SEED)
    pool = [f"{a} {b}" for a in FIRST_WORDS for b in SECOND_WORDS]
    rng.shuffle(pool)
    names: list[str] = []
    for name in pool:
        if name in taken or name in names:
            continue
        names.append(name)
        if len(names) == count:
            return names
    raise SystemExit("not enough distinct names")


def main() -> int:
    if "--reorder" in sys.argv:
        return reorder_only()
    needed = COUNT - len(EXISTING)
    existing_levels = []
    for name, dots, givens, solution in EXISTING:
        count, first = solve(dots, givens)
        if count != 1 or first != solution:
            raise SystemExit(f"existing level {name!r} fails the solver (count={count})")
        existing_levels.append((name, dots, givens, solution))
    existing_keys = {canonical(d, g) for _, d, g, _ in existing_levels}
    if len(existing_keys) != len(existing_levels):
        raise SystemExit("existing levels duplicate each other under symmetry")

    candidates = make_candidates()
    pool = [(v[3], k, v) for k, v in candidates.items() if k not in existing_keys]
    pool.sort(key=lambda item: (item[0], item[1]))
    if len(pool) < needed:
        raise SystemExit(f"only {len(pool)} candidates for {needed} levels")
    picks = []
    for i in range(needed):
        pos = round(i * (len(pool) - 1) / (needed - 1))
        picks.append(pool[pos][2])
    # Evenly spaced picks from a sorted pool can repeat only if the pool is tiny; check.
    if len({canonical(d, g) for d, g, _, _ in picks}) != needed:
        raise SystemExit("picked duplicate levels")

    names = pick_names(needed, {n for n, *_ in EXISTING})
    levels = list(existing_levels) + [
        (names[i], dots, givens, solution)
        for i, (dots, givens, solution, _) in enumerate(picks)
    ]
    levels = breather_order(levels)
    scores = check_breathers(levels)
    print("difficulty (board: nodes): " + ", ".join(f"{i + 1}: {s}" for i, s in enumerate(scores)),
          file=sys.stderr)

    seen_raw: set[str] = set()
    seen_canon: set[tuple] = set()
    seen_names: set[str] = set()
    report = []
    for index, (name, dots, givens, solution) in enumerate(levels, start=1):
        if not (1 <= len(dots) <= CELLS * 2 - 1):
            raise SystemExit(f"level {index}: dot count out of range")
        if len({tuple(g) for g in givens}) != len(givens):
            raise SystemExit(f"level {index}: repeated given cell")
        count, first = solve(dots, givens)
        if count != 1 or first != solution:
            raise SystemExit(f"level {index} ({name}): solver count={count}")
        if name in seen_names:
            raise SystemExit(f"level {index}: duplicate name {name!r}")
        seen_names.add(name)
        raw = json.dumps([dots, givens, solution], separators=(",", ":"))
        if raw in seen_raw:
            raise SystemExit(f"level {index}: identical data")
        seen_raw.add(raw)
        key = canonical(dots, givens)
        if key in seen_canon:
            raise SystemExit(f"level {index}: symmetric duplicate")
        seen_canon.add(key)
        solved, rounds, unresolved = propagate(dots, givens)
        tier = "propagation" if solved else "search"
        report.append((name, dots, givens, solution, tier, rounds, unresolved))
        print(f"level {index:2d} {name:<22} dots={len(dots):2d} givens={len(givens)} "
              f"solutions={count} logic={tier}:{rounds}", file=sys.stderr)

    print(f"levels={len(levels)} board=4x4 existing=6 new={needed} "
          f"candidates={len(candidates)} after_existing_filter={len(pool)}", file=sys.stderr)

    lines = [
        "extends RefCounted",
        f"## {COUNT} original full Renzoku 4x4 grids; unmarked edges MUST be nonconsecutive.",
        "## Generated and proven to have exactly one solution by tools/levelgen/renzoku-meadow.py.",
        f"const COUNT:int={COUNT}",
        "const FIXTURES:Array=[",
    ]
    for name, dots, givens, solution in levels:
        entry = {"name": name, "dots": dots, "givens": givens, "solution": solution}
        lines.append(json.dumps(entry, separators=(",", ":")) + ",")
    lines += [
        "]",
        "static func make(index:int)->Dictionary:",
        "    var p:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]",
        '    return {"name":p["name"],"size":4,"dots":p["dots"].duplicate(true),"givens":p["givens"].duplicate(true)}',
        "static func reference_solution(index:int)->Array:",
        '    return FIXTURES[clampi(index,0,COUNT-1)]["solution"].duplicate()',
    ]
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
