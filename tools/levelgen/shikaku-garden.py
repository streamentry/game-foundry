#!/usr/bin/env python3
"""Shikaku Garden level generator and verifier (Python 3 stdlib only, fixed seed).

Keeps the eight shipped boards as levels 1..8. A shipped board that repeats an
earlier board under rotation or reflection is replaced in place by a new board
of the same size. New boards are appended: 5x5 for levels 9..16, 6x6 for levels
17..30, 7x7 for levels 31..60. Within each size band, boards are ordered by clue
count, so the denser boards come later.

Every board is proven to have exactly one solution by an exhaustive search that
mirrors count_solutions() in games/shikaku-garden/scripts/rectangle_rules.gd.
Each rectangle holds exactly one clue, covers at least two squares (a single tap
cannot select one cell), and no two boards match under the eight symmetries of
the square. Names must be unique.

Default: print the complete games/shikaku-garden/scripts/level_factory.gd to stdout.
--write: rewrite that factory file in place. The summary goes to stderr.

Run from anywhere:  python3 tools/levelgen/shikaku-garden.py [--write]
"""
import random
import sys
from pathlib import Path

SEED = 20261129
COUNT = 60
MAX_SIDE = 7
FACTORY = Path(__file__).resolve().parents[2] / "games/shikaku-garden/scripts/level_factory.gd"

# Shipped boards, verbatim from the factory before this expansion.
BASE = [
    {"name": "Small beds", "n": 4,
     "clues": [[1, 0, 4], [1, 1, 6], [2, 1, 2], [2, 3, 4]],
     "solution": [[0, 0, 4, 1], [0, 1, 2, 3], [2, 1, 2, 1], [2, 2, 2, 2]]},
    {"name": "Along the wall", "n": 4,
     "clues": [[0, 1, 3], [1, 0, 3], [1, 2, 2], [3, 2, 4], [0, 3, 4]],
     "solution": [[0, 0, 1, 3], [1, 0, 3, 1], [1, 1, 1, 2], [2, 1, 2, 2], [0, 3, 4, 1]]},
    {"name": "Quiet courtyard", "n": 5,
     "clues": [[0, 1, 2], [0, 2, 3], [2, 3, 12], [2, 4, 3], [4, 2, 5]],
     "solution": [[0, 0, 1, 2], [0, 2, 1, 3], [1, 0, 3, 4], [1, 4, 3, 1], [4, 0, 1, 5]]},
    {"name": "Tall leaves", "n": 5,
     "clues": [[1, 0, 2], [3, 0, 3], [3, 1, 5], [1, 2, 3], [3, 2, 2], [4, 4, 10]],
     "solution": [[0, 0, 2, 1], [2, 0, 3, 1], [0, 1, 5, 1], [0, 2, 3, 1], [3, 2, 2, 1], [0, 3, 5, 2]]},
    {"name": "Sunlit patch", "n": 5,
     "clues": [[4, 0, 5], [0, 1, 2], [1, 2, 8], [0, 4, 2], [2, 4, 6], [4, 3, 2]],
     "solution": [[0, 0, 5, 1], [0, 1, 1, 2], [1, 1, 4, 2], [0, 3, 1, 2], [1, 3, 3, 2], [4, 3, 1, 2]]},
    {"name": "Garden paths", "n": 5,
     "clues": [[0, 1, 3], [0, 3, 2], [1, 1, 2], [1, 3, 2], [2, 3, 4], [1, 4, 2], [3, 1, 10]],
     "solution": [[0, 0, 1, 3], [0, 3, 1, 2], [1, 0, 1, 2], [1, 2, 1, 2], [2, 0, 1, 4], [1, 4, 2, 1], [3, 0, 2, 5]]},
    {"name": "Open meadow", "n": 6,
     "clues": [[0, 3, 6], [1, 3, 12], [3, 0, 2], [3, 2, 2], [3, 5, 2], [4, 2, 10], [4, 5, 2]],
     "solution": [[0, 0, 1, 6], [1, 0, 2, 6], [3, 0, 1, 2], [3, 2, 1, 2], [3, 4, 1, 2], [4, 0, 2, 5], [4, 5, 2, 1]]},
    {"name": "Last light", "n": 6,
     "clues": [[2, 2, 15], [2, 5, 3], [3, 1, 2], [3, 3, 2], [3, 5, 2], [4, 2, 6], [5, 2, 4], [5, 5, 2]],
     "solution": [[0, 0, 3, 5], [0, 5, 3, 1], [3, 0, 1, 2], [3, 2, 1, 2], [3, 4, 1, 2], [4, 0, 1, 6], [5, 0, 1, 4], [5, 4, 1, 2]]},
]

# Original names in the game's tone. Used in order for new and replaced boards.
NAME_POOL = [
    "Hedge corner", "Pond edge", "Rose bench", "Clover patch", "Willow gate",
    "Ivy trellis", "Stone steps", "Honey lawn", "Fern nook", "Maple border",
    "Orchard row", "Brook side", "Lantern path", "Copper pergola", "Pebble yard",
    "Linden shade", "Thistle bed", "Juniper walk", "Mossy terrace", "Dewy plot",
    "Beech glade", "Cedar bench", "Poppy field", "Heron pond", "Saffron border",
    "Sparrow hedge", "Quince orchard", "Bramble lane", "Blue iris", "Plum lawn",
    "Orchid corner", "Sage terrace", "Lilac gate", "Reed bank", "Quiet arbour",
    "Morning border", "Evening trellis", "Paper lantern", "Garden bench", "Still water",
    "Sunny step", "Warm stone", "Gentle bloom", "Tea garden", "Sundial lawn",
    "Winter bed", "Spring shade", "Autumn row", "Summer hedge", "Harvest plot",
    "Quiet pergola", "Wild meadow", "Old well", "Grove edge", "Rain garden",
    "Hollow lane", "Fen corner", "Teasel patch", "Acorn walk", "Cherry path",
    "Foxglove bed", "Thyme bench", "Violet gate", "Marigold row", "Birch shelter",
]


def rules_for(n):
    """Clue-count range and largest allowed rectangle for a board of side n."""
    return {4: ((4, 6), 8), 5: ((5, 7), 10), 6: ((6, 9), 12), 7: ((8, 12), 14)}[n]


def contains(rect, r, c):
    top, left, h, w = rect
    return top <= r < top + h and left <= c < left + w


def rect_mask(n, rect):
    top, left, h, w = rect
    mask = 0
    for r in range(top, top + h):
        for c in range(left, left + w):
            mask |= 1 << (r * n + c)
    return mask


def clue_options(n, clues):
    """For each clue, every rectangle of the right area that holds only that clue."""
    options = []
    for r, c, area in clues:
        rects = []
        for h in range(1, n + 1):
            if area % h:
                continue
            w = area // h
            if w > n:
                continue
            for top in range(max(0, r - h + 1), min(r, n - h) + 1):
                for left in range(max(0, c - w + 1), min(c, n - w) + 1):
                    rect = (top, left, h, w)
                    if sum(1 for r2, c2, _ in clues if contains(rect, r2, c2)) == 1:
                        rects.append(rect)
        if not rects:
            return None
        options.append(rects)
    return options


def count_solutions(n, clues, limit=2):
    """Exhaustive exact-cover search. Returns the number of solutions, up to limit."""
    if sum(area for _, _, area in clues) != n * n:
        return 0
    options = clue_options(n, clues)
    if options is None:
        return 0
    masks = [[rect_mask(n, rect) for rect in opts] for opts in options]
    found = 0

    def search(assigned, used):
        nonlocal found
        if len(assigned) == len(clues):
            found += 1
            return
        best = None
        for i in range(len(clues)):
            if i in assigned:
                continue
            legal = [m for m in masks[i] if not m & used]
            if not legal:
                return
            if best is None or len(legal) < len(best[1]):
                best = (i, legal)
        i, legal = best
        for m in legal:
            search(assigned | {i}, used | m)
            if found >= limit:
                return

    search(frozenset(), 0)
    return found


def symmetric_images(n, clues):
    maps = [
        lambda r, c: (r, c),
        lambda r, c: (c, n - 1 - r),
        lambda r, c: (n - 1 - r, n - 1 - c),
        lambda r, c: (n - 1 - c, r),
        lambda r, c: (r, n - 1 - c),
        lambda r, c: (n - 1 - r, c),
        lambda r, c: (c, r),
        lambda r, c: (n - 1 - c, n - 1 - r),
    ]
    for f in maps:
        yield (n,) + tuple(sorted((*f(r, c), a) for r, c, a in clues))


def canonical(n, clues):
    return min(symmetric_images(n, clues))


def random_tiling(n, rng, max_area):
    """Partition the n x n board into rectangles of area 2..max_area, or return None."""
    covered = [[False] * n for _ in range(n)]
    rects = []
    for r in range(n):
        for c in range(n):
            if covered[r][c]:
                continue
            options = []
            for h in range(1, n - r + 1):
                for w in range(1, n - c + 1):
                    if any(covered[rr][cc] for rr in range(r, r + h) for cc in range(c, c + w)):
                        break
                    if 2 <= h * w <= max_area:
                        options.append((h, w))
            if not options:
                return None
            h, w = rng.choice(options)
            for rr in range(r, r + h):
                for cc in range(c, c + w):
                    covered[rr][cc] = True
            rects.append((r, c, h, w))
    return rects


def generate(n, rng, taken):
    """A new board of side n with exactly one solution, not seen before."""
    (lo, hi), max_area = rules_for(n)
    for _ in range(400000):
        rects = random_tiling(n, rng, max_area)
        if rects is None or not lo <= len(rects) <= hi:
            continue
        for _ in range(30):
            clues = sorted((top + rng.randrange(h), left + rng.randrange(w), h * w)
                           for top, left, h, w in rects)
            key = canonical(n, clues)
            if key in taken:
                continue
            if count_solutions(n, clues, 2) == 1:
                taken.add(key)
                return {"n": n, "clues": [list(c) for c in clues], "solution": [list(r) for r in sorted(rects)]}
    raise RuntimeError("no unique board found for side %d" % n)


def check_solution(level):
    """Clues and rectangles must tile the board, one clue per rectangle, areas matching."""
    n = level["n"]
    clues = [tuple(c) for c in level["clues"]]
    rects = [tuple(r) for r in level["solution"]]
    if not 4 <= n <= MAX_SIDE or len(rects) != len(clues):
        return False
    cells = 0
    seen = 0
    for rect in rects:
        top, left, h, w = rect
        if top < 0 or left < 0 or top + h > n or left + w > n or h < 1 or w < 1 or h * w < 2:
            return False
        holding = [clue for clue in clues if contains(rect, clue[0], clue[1])]
        if len(holding) != 1 or holding[0][2] != h * w:
            return False
        mask = rect_mask(n, rect)
        if seen & mask:
            return False
        seen |= mask
        cells += h * w
    return cells == n * n and len(set(clues)) == len(clues)


def gd_level(level):
    clues = ",".join("[%d,%d,%d]" % tuple(c) for c in level["clues"])
    solution = ",".join("[%d,%d,%d,%d]" % tuple(r) for r in level["solution"])
    return ('    {\n        "name": "%s", "n": %d,\n        "clues": [%s],\n'
            '        "solution": [%s]\n    }') % (level["name"], level["n"], clues, solution)


def build():
    rng = random.Random(SEED)
    levels = [dict(level) for level in BASE]
    taken = set()
    replaced = []
    for i, level in enumerate(levels):
        key = canonical(level["n"], [tuple(c) for c in level["clues"]])
        if key in taken:
            replaced.append(i)
        else:
            taken.add(key)
    for i in replaced:
        levels[i] = {"name": None, "n": BASE[i]["n"]}
    for i in range(len(BASE), COUNT):
        levels.append(None)

    # Bands of new boards, in the order they appear in the list.
    bands = [(5, 8, 15), (6, 16, 29), (7, 30, 59)]
    for n, first, last in bands:
        fresh = [generate(n, rng, taken) for _ in range(first, last + 1)]
        fresh.sort(key=lambda lv: (len(lv["clues"]), max(a for _, _, a in lv["clues"])))
        for offset, level in enumerate(fresh):
            levels[first + offset] = level
    for i in replaced:
        levels[i] = generate(levels[i]["n"], rng, taken)

    used_names = {BASE[i]["name"] for i in range(len(BASE)) if i not in replaced}
    pool = iter(name for name in NAME_POOL if name not in used_names)
    for i, level in enumerate(levels):
        if i < len(BASE) and i not in replaced:
            level["name"] = BASE[i]["name"]
        else:
            level["name"] = next(pool)
    return levels, replaced


def verify(levels):
    names = [lv["name"] for lv in levels]
    assert len(levels) == COUNT, "level count"
    assert len(set(names)) == COUNT, "names must be unique"
    keys = set()
    for i, level in enumerate(levels):
        n = level["n"]
        clues = [tuple(c) for c in level["clues"]]
        assert 4 <= n <= MAX_SIDE, "side %d" % i
        assert check_solution(level), "reference solution invalid at level %d" % (i + 1)
        assert all(a >= 2 for _, _, a in clues), "single-square rectangle at level %d" % (i + 1)
        assert count_solutions(n, clues, 2) == 1, "not exactly one solution at level %d" % (i + 1)
        key = canonical(n, clues)
        assert key not in keys, "symmetry duplicate at level %d" % (i + 1)
        keys.add(key)


def factory_text(levels):
    entries = ",\n".join(gd_level(level) for level in levels)
    return """extends RefCounted
## Sixty independently authored, exact-cover-verified number/rectangle boards,
## 4x4 to 7x7, generated and verified by tools/levelgen/shikaku-garden.py.
## All dimensions in row, column, height, width order; 0-based coordinates.

const COUNT: int = %d
const LEVELS: Array = [
%s
]


static func make(index: int) -> Dictionary:
    var fixture: Dictionary = LEVELS[clampi(index, 0, COUNT - 1)]
    return {
        "name": fixture["name"],
        "size": fixture["n"],
        "clues": fixture["clues"].duplicate(true),
    }


static func solution(index: int) -> Array:
    return LEVELS[clampi(index, 0, COUNT - 1)]["solution"].duplicate(true)
""" % (COUNT, entries)


def main():
    levels, replaced = build()
    verify(levels)
    text = factory_text(levels)
    sys.stderr.write("levels: %d (was %d)\n" % (COUNT, len(BASE)))
    sys.stderr.write("replaced symmetry duplicates at levels: %s\n"
                     % (", ".join(str(i + 1) for i in replaced) or "none"))
    for i, level in enumerate(levels):
        clues = level["clues"]
        areas = sorted(a for _, _, a in clues)
        sys.stderr.write("%2d %-18s %dx%d clues=%2d max_area=%2d\n" % (
            i + 1, level["name"], level["n"], level["n"], len(clues), areas[-1]))
    sizes = {}
    for level in levels:
        sizes[level["n"]] = sizes.get(level["n"], 0) + 1
    sys.stderr.write("boards per size: %s\n" % ", ".join(
        "%dx%d=%d" % (n, n, sizes[n]) for n in sorted(sizes)))
    sys.stderr.write("verified: every board has exactly one solution (exhaustive), "
                     "no symmetry duplicates, unique names\n")
    if "--write" in sys.argv[1:]:
        FACTORY.write_text(text)
        sys.stderr.write("wrote %s\n" % FACTORY)
    else:
        sys.stdout.write(text)


if __name__ == "__main__":
    main()
