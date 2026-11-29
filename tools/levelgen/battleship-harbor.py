#!/usr/bin/env python3
"""Deterministic level generator for Battleship Harbor (Python 3, stdlib only).

Board model (mirrors scripts/rules.gd):
  5x5 grid, cell id = row * 5 + col. One fleet of ships 3+2+1: each ship is a
  straight run of orthogonally adjacent cells, ships never touch (not even
  diagonally). Row and column ship totals are always shown as hints. Clues
  are pre-filled cells: value 1 = ship, value 2 = water.

Solver: every valid fleet is enumerated exhaustively once. A board's solution
set is the fleets that match its row/column totals and clues. A board is
accepted only when that set has exactly one member.

Usage:
  python3 tools/levelgen/battleship-harbor.py            # print report
  python3 tools/levelgen/battleship-harbor.py --write FACTORY_PATH
      patches COUNT, the FIXTURES constant and the header comment in
      scripts/level_factory.gd; all other factory code is left untouched.
"""
import random
import re
import sys
from collections import defaultdict

SEED = 20261129
SIZE = 5
FLEET = (3, 2, 1)

# The six original boards, copied verbatim from the previous factory.
# Level order is fixed: these stay as levels 1..6.
EXISTING = [
    ("Tiny Harbor", [1, 2, 1, 2, 0], [3, 0, 3, 0, 0], [[0, 2]],
     [2, 5, 7, 10, 15, 17]),
    ("Quiet Anchorage", [3, 0, 0, 1, 2], [1, 2, 1, 0, 2], [],
     [0, 1, 2, 19, 21, 24]),
    ("Pine Fleet", [0, 0, 3, 1, 2], [3, 0, 0, 2, 1], [],
     [10, 13, 14, 15, 20, 23]),
    ("Blue Crossing", [1, 2, 0, 0, 3], [2, 1, 1, 1, 1], [[2, 2], [7, 2], [20, 1]],
     [0, 8, 9, 20, 21, 22]),
    ("Old Lighthouse", [4, 0, 0, 2, 0], [1, 1, 2, 1, 1],
     [[2, 1], [3, 1], [5, 2], [10, 2], [14, 2], [23, 2]],
     [0, 2, 3, 4, 16, 17]),
    ("Last Voyage", [1, 1, 1, 3, 0], [3, 0, 0, 1, 2], [],
     [4, 5, 10, 15, 18, 19]),
]

# Clue count per new level (levels 7..60), gentlest first. Fewer clues = harder.
# 3x7, 4x6, 5x5, 6x4, 7x3 are not used; tiers below sum to 54 new levels.
TARGETS = [7] * 3 + [6] * 4 + [5] * 5 + [4] * 6 + [3] * 8 + [2] * 8 + [1] * 10 + [0] * 10

# Original harbour-tone names. Must be unique and distinct from EXISTING.
NAMES = [
    "Gull Point", "Salt Pier", "Low Tide", "Foghorn Bay", "Copper Buoy",
    "Driftwood Quay", "Moonlit Slip", "Windward Dock", "Kelp Cove", "Tern Rock",
    "Harbor Chain", "Sailcloth Row", "Signal Flag", "Lantern Mole", "Breakwater",
    "Eastern Berth", "Morning Mast", "Stone Jetty", "Fog Bell", "Anchor Hill",
    "Wren Harbor", "Tidewater Way", "Cable Reach", "Rope Walk", "Pilot House",
    "Seaglass Inlet", "Ember Quay", "Hollow Keel", "Sandbar Lane", "Crab Pot",
    "North Slip", "Gannet Bay", "Coral Steps", "Ferry Light", "Cormorant Reach",
    "Driftline", "Smooth Water", "Saltmarsh", "Patchwork Dock", "Paper Boats",
    "Shell Harbor", "Bell Buoy", "Quayside Dawn", "Cliffside Mooring",
    "Little Fleet", "Still Lagoon", "Brass Compass", "Oyster Bank", "Tall Ships",
    "Rain Pier", "Heron Wharf", "Driftless Bay", "Second Dock", "Last Light Pier",
]

# The eight symmetries of the square board, used to detect mirrored layouts.
TRANSFORMS = [
    lambda r, c: (r, c),
    lambda r, c: (c, r),
    lambda r, c: (r, 4 - c),
    lambda r, c: (4 - r, c),
    lambda r, c: (4 - r, 4 - c),
    lambda r, c: (c, 4 - r),
    lambda r, c: (4 - c, r),
    lambda r, c: (4 - c, 4 - r),
]


def placements(length):
    out = []
    for r in range(SIZE):
        for c in range(SIZE):
            for horizontal in ([True, False] if length > 1 else [True]):
                if horizontal and c + length > SIZE:
                    continue
                if not horizontal and r + length > SIZE:
                    continue
                out.append(tuple(r * SIZE + c + k if horizontal else (r + k) * SIZE + c
                                 for k in range(length)))
    return out


def touching(a, b):
    """True when any cell of piece a is within one step (king move) of piece b."""
    for x in a:
        for y in b:
            if abs(x // SIZE - y // SIZE) <= 1 and abs(x % SIZE - y % SIZE) <= 1:
                return True
    return False


def enumerate_fleets():
    """Every valid 3+2+1 fleet, exhaustively."""
    fleets = []
    for a in placements(3):
        for b in placements(2):
            if touching(a, b):
                continue
            for c in placements(1):
                if touching(c, a) or touching(c, b):
                    continue
                fleets.append(frozenset(a) | frozenset(b) | frozenset(c))
    return fleets


def signature(fleet):
    rows = [0] * SIZE
    cols = [0] * SIZE
    for p in fleet:
        rows[p // SIZE] += 1
        cols[p % SIZE] += 1
    return (tuple(rows), tuple(cols))


def canonical(fleet):
    best = None
    for t in TRANSFORMS:
        key = tuple(sorted(t(p // SIZE, p % SIZE)[0] * SIZE + t(p // SIZE, p % SIZE)[1]
                           for p in fleet))
        if best is None or key < best:
            best = key
    return best


def components(fleet):
    seen = set()
    pieces = []
    for start in sorted(fleet):
        if start in seen:
            continue
        piece = []
        stack = [start]
        while stack:
            here = stack.pop()
            if here in seen:
                continue
            seen.add(here)
            piece.append(here)
            r, c = here // SIZE, here % SIZE
            for dr, dc in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                rr, cc = r + dr, c + dc
                if 0 <= rr < SIZE and 0 <= cc < SIZE and rr * SIZE + cc in fleet:
                    stack.append(rr * SIZE + cc)
        pieces.append(piece)
    return pieces


def is_straight(piece):
    if len(piece) == 1:
        return True
    rows = {p // SIZE for p in piece}
    cols = {p % SIZE for p in piece}
    if len(rows) == 1:
        axis = sorted(p % SIZE for p in piece)
    elif len(cols) == 1:
        axis = sorted(p // SIZE for p in piece)
    else:
        return False
    return axis[-1] - axis[0] + 1 == len(piece)


def rules_complete(rows, cols, clues, fleet):
    """Independent mirror of rules.gd complete() on a solution set."""
    if len(fleet) != 6:
        return False
    if signature(fleet) != (tuple(rows), tuple(cols)):
        return False
    for p, v in clues:
        if (v == 1) != (p in fleet):
            return False
    pieces = components(fleet)
    if len(pieces) != 3 or sorted(len(x) for x in pieces) != [1, 2, 3]:
        return False
    if not all(is_straight(x) for x in pieces):
        return False
    for i in range(len(pieces)):
        for j in range(i + 1, len(pieces)):
            for a in pieces[i]:
                for b in pieces[j]:
                    if abs(a // SIZE - b // SIZE) <= 1 and abs(a % SIZE - b % SIZE) <= 1:
                        return False
    return True


class Solver:
    def __init__(self, fleets):
        self.groups = defaultdict(list)
        for f in fleets:
            self.groups[signature(f)].append(f)

    def solutions(self, rows, cols, clues, limit=None):
        out = []
        for f in self.groups.get((tuple(rows), tuple(cols)), []):
            if all((v == 1) == (p in f) for p, v in clues):
                out.append(f)
                if limit is not None and len(out) >= limit:
                    break
        return out


def minimal_clues(solver, fleet, rng):
    """Greedy random removal of clues while the board stays uniquely solvable."""
    rows, cols = signature(fleet)
    clues = {p: (1 if p in fleet else 2) for p in range(SIZE * SIZE)}
    removed = []
    order = list(range(SIZE * SIZE))
    rng.shuffle(order)
    for p in order:
        trial = dict(clues)
        del trial[p]
        if len(solver.solutions(rows, cols, sorted(trial.items()), limit=2)) == 1:
            clues = trial
            removed.append(p)
    return clues, removed


def gd_level(entry):
    name, rows, cols, clues, solution = entry
    return ('{"name":"%s","rows":[%s],"cols":[%s],"clues":[%s],"solution":[%s]}'
            % (name,
               ",".join(str(x) for x in rows),
               ",".join(str(x) for x in cols),
               ",".join("[%d,%d]" % (p, v) for p, v in clues),
               ",".join(str(x) for x in solution)))


def verify(entry, solver):
    name, rows, cols, clues, solution = entry
    fleet = frozenset(solution)
    count = len(solver.solutions(rows, cols, sorted(map(tuple, clues))))
    if count != 1:
        raise SystemExit("FAIL %s: %d solutions" % (name, count))
    if solver.solutions(rows, cols, sorted(map(tuple, clues)))[0] != fleet:
        raise SystemExit("FAIL %s: stored solution is not the unique one" % name)
    if not rules_complete(rows, cols, sorted(map(tuple, clues)), fleet):
        raise SystemExit("FAIL %s: rules_complete rejects the solution" % name)


def build():
    rng = random.Random(SEED)
    fleets = enumerate_fleets()
    solver = Solver(fleets)
    used = set()
    levels = []
    for name, rows, cols, clues, solution in EXISTING:
        entry = (name, rows, cols, [tuple(x) for x in clues], sorted(solution))
        verify(entry, solver)
        used.add(canonical(frozenset(solution)))
        levels.append(entry)

    pool = list(fleets)
    rng.shuffle(pool)
    cache = {}
    names = iter(NAMES)
    for target in TARGETS:
        chosen = None
        for fleet in pool:
            key = canonical(fleet)
            if key in used:
                continue
            if fleet not in cache:
                cache[fleet] = minimal_clues(solver, fleet, rng)
            clues, removed = cache[fleet]
            if len(clues) > target:
                continue
            chosen = (fleet, clues, removed)
            break
        if chosen is None:
            raise SystemExit("no unused fleet can meet clue target %d" % target)
        fleet, clues, removed = chosen
        used.add(canonical(fleet))
        rng.shuffle(removed)
        clues = dict(clues)
        for p in removed:
            if len(clues) >= target:
                break
            clues[p] = 1 if p in fleet else 2
        rows, cols = signature(fleet)
        name = next(names)
        entry = (name, list(rows), list(cols),
                 [(p, clues[p]) for p in sorted(clues)], sorted(fleet))
        verify(entry, solver)
        levels.append(entry)
    return levels, len(fleets)


def factory_fixtures(levels):
    lines = ["const FIXTURES: Array = ["]
    for i, entry in enumerate(levels):
        comma = "," if i < len(levels) - 1 else ""
        lines.append(gd_level(entry) + comma)
    lines.append("]")
    return "\n".join(lines)


def patch_factory(path, levels):
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    text, n1 = re.subn(r"^const COUNT: int = \d+$",
                       "const COUNT: int = %d" % len(levels), text, flags=re.M)
    text, n2 = re.subn(r"^const FIXTURES: Array = \[.*?^\]$",
                       lambda _m: factory_fixtures(levels), text, flags=re.M | re.S)
    text, n3 = re.subn(r"^## (?:Six|Sixty) original ", "## Sixty original ", text, flags=re.M)
    if (n1, n2, n3) != (1, 1, 1):
        raise SystemExit("factory patch anchors not found: %r" % ((n1, n2, n3),))
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)


BREATHERS = (9, 18, 27, 36, 45, 54)  # 1-based board numbers


def difficulty(entry):
    """Open squares: 25 minus the clues shown. Fewer givens = harder."""
    return SIZE * SIZE - len(entry[3])


def breather_order(levels):
    """Reorder the boards so the BREATHERS positions dip below their neighbours.

    Board 1 is the easiest board. Each breather takes the easiest board not yet
    placed; the remaining boards fill the other slots in ascending score (ties by
    build order). The order is a pure function of the data.
    """
    scores = [difficulty(e) for e in levels]
    rank = sorted(range(len(levels)), key=lambda i: (scores[i], i))
    slot_of = {rank[0]: 0}  # board 1 is the easiest board overall
    free = list(range(1, len(levels)))
    queue = rank[1:]
    for s in free:  # breathers take the easiest boards first
        if s + 1 in BREATHERS:
            slot_of[queue.pop(0)] = s
    for s in free:  # the rest rise in score order
        if s + 1 not in BREATHERS:
            slot_of[queue.pop(0)] = s
    assert not queue, "every board must get a slot"
    ordered = [levels[i] for i in sorted(slot_of, key=lambda i: slot_of[i])]
    scored = [difficulty(e) for e in ordered]
    assert scored[0] <= sorted(scored)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        before = scored[p - 5:p - 1]
        assert 4 * scored[p - 1] < sum(before) and scored[p - 1] < scored[p], f"no breather at {p}"
    return ordered


def main(argv):
    levels, fleet_total = build()
    levels = breather_order(levels)
    names = [e[0] for e in levels]
    canon_keys = {canonical(frozenset(e[4])) for e in levels}
    boards = {(tuple(e[1]), tuple(e[2]), tuple(map(tuple, e[3]))) for e in levels}
    assert len(levels) == 60, len(levels)
    assert len(set(names)) == len(names), "duplicate names"
    assert len(canon_keys) == len(levels), "mirrored or duplicate solutions"
    assert len(boards) == len(levels), "duplicate boards"
    final_solver = Solver(enumerate_fleets_cached())
    for e in levels:
        verify(e, final_solver)
    print("valid fleets enumerated: %d" % fleet_total, file=sys.stderr)
    print("levels: %d (existing 6 + generated %d)" % (len(levels), len(levels) - 6),
          file=sys.stderr)
    print("clue counts: %s" % [len(e[3]) for e in levels], file=sys.stderr)
    if "--write" in argv:
        patch_factory(argv[argv.index("--write") + 1], levels)
        print("factory written", file=sys.stderr)
    else:
        print(factory_fixtures(levels))


_FLEET_CACHE = None


def enumerate_fleets_cached():
    global _FLEET_CACHE
    if _FLEET_CACHE is None:
        _FLEET_CACHE = enumerate_fleets()
    return _FLEET_CACHE


if __name__ == "__main__":
    main(sys.argv[1:])
