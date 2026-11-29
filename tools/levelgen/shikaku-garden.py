#!/usr/bin/env python3
"""Shikaku Garden level generator and verifier (Python 3 stdlib only, fixed seed).

Keeps the eight shipped boards as levels 1..8. A shipped board that repeats an
earlier board under rotation or reflection is replaced in place by a new board
of the same size. New boards are appended: 5x5 for levels 9..16, 6x6 for levels
17..30, 7x7 for levels 31..60. Board sizes then ascend in bands (4, 5, 6, 7), and
breather boards are the easiest of each band by solver effort (breather_order()).
--reorder rewrites the shipped factory in place with that order, without regenerating
any board (names, clues and solutions travel with their boards).

Every board is proven to have exactly one solution by an exhaustive search that
mirrors count_solutions() in games/shikaku-garden/scripts/rectangle_rules.gd.
Each rectangle holds exactly one clue, covers at least two squares (a single tap
cannot select one cell), and no two boards match under the eight symmetries of
the square. Names must be unique.

Default: print the complete games/shikaku-garden/scripts/level_factory.gd to stdout.
--write: rewrite that factory file in place. The summary goes to stderr.

Run from anywhere:  python3 tools/levelgen/shikaku-garden.py [--write]
"""
import json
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


# Breather order (QA checklist L6). Board sizes ascend in bands (4, 5, 6, 7); each
# band's breather boards (BREATHERS, 1-based) are its easiest boards by solver effort.
BREATHERS = [9, 18, 27, 36, 45, 54]
FACTORY_MARKER = "const LEVELS: Array = "


def difficulty(n, clues):
    """Solver effort: rectangle placements tried by a full exact-cover search (no early
    stop). At each node the open clue with the fewest legal rectangles is chosen, ties
    to the lower clue index, and every legal rectangle tried counts once. Mirrors
    count_solutions() in rectangle_rules.gd; tests/test_breathers.gd counts the same."""
    options = clue_options(n, clues)
    masks = [[rect_mask(n, rect) for rect in opts] for opts in options]
    tries = [0]

    def search(assigned, used):
        if len(assigned) == len(clues):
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
        tries[0] += len(legal)
        for m in legal:
            search(assigned | {i}, used | m)

    search(frozenset(), 0)
    return tries[0]


def breather_order(levels):
    """Fixed permutation (no randomness). Board sizes ascend, one band per size. Board 1
    stays first when it is among the three easiest boards; otherwise the easiest board of
    the first band becomes board 1. In each band the easiest boards fill its breather
    slots; the remaining boards keep ascending score order. Ties break by original index.
    """
    scores = [difficulty(lv["n"], lv["clues"]) for lv in levels]
    bands = []
    start = 0
    for n in sorted({lv["n"] for lv in levels}):
        members = [i for i, lv in enumerate(levels) if lv["n"] == n]
        bands.append((start, start + len(members), members))
        start += len(members)
    first = 0
    if scores[0] > sorted(scores)[2]:
        first = min(bands[0][2], key=lambda i: (scores[i], i))
    ordered = [None] * len(levels)
    ordered[0] = levels[first]
    for s, e, members in bands:
        pool = sorted((i for i in members if i != first), key=lambda i: (scores[i], i))
        breather_slots = [p - 1 for p in BREATHERS if s <= p - 1 < e]
        for slot, idx in zip(breather_slots, pool):
            ordered[slot] = levels[idx]
        slots = [p for p in range(s, e) if p != 0 and p not in breather_slots]
        for slot, idx in zip(slots, pool[len(breather_slots):]):
            ordered[slot] = levels[idx]
    assert all(lv is not None for lv in ordered), "every slot filled"
    return ordered


def check_breathers(levels):
    """Board 1 is among the three easiest. Each breather is below the mean of the up to
    four same-band boards before it (fewer when the band is shorter) and below the board
    right after it. Returns one row per breather for the report."""
    scores = [difficulty(lv["n"], lv["clues"]) for lv in levels]
    sizes = [lv["n"] for lv in levels]
    assert sizes == sorted(sizes), "board sizes must ascend"
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    rows = []
    for p in BREATHERS:
        b = p - 1
        s = b
        while s > 0 and sizes[s - 1] == sizes[b]:
            s -= 1
        e = b + 1
        while e < len(levels) and sizes[e] == sizes[b]:
            e += 1
        assert b + 1 < e, "breather %d needs a same-band board after it" % p
        before = scores[max(s, b - 4):b]
        assert before, "breather %d needs a same-band board before it" % p
        assert scores[b] * len(before) < sum(before), "breather %d is not below its average" % p
        assert scores[b] < scores[b + 1], "breather %d is not below board %d" % (p, p + 1)
        rows.append((p, scores[b], len(before), sum(before) / len(before), scores[b + 1]))
    return rows


def report_breathers(rows):
    for p, score, count, mean, following in rows:
        sys.stderr.write("breather board %2d  score %d  mean of %d same-band before %.2f  "
                         "next board's score %d\n" % (p, score, count, mean, following))


def reorder_factory():
    """Reorder the boards already in level_factory.gd without regenerating them. Names,
    clues and solutions travel with their boards: the multiset of boards is compared
    before and after, and every board is verified again."""
    text = FACTORY.read_text(encoding="utf-8")
    start = text.index(FACTORY_MARKER) + len(FACTORY_MARKER)
    levels, _ = json.JSONDecoder().raw_decode(text, start)
    before = sorted(json.dumps(lv, sort_keys=True) for lv in levels)
    ordered = breather_order(levels)
    assert sorted(json.dumps(lv, sort_keys=True) for lv in ordered) == before, \
        "reorder changed contents"
    verify(ordered)
    rows = check_breathers(ordered)
    FACTORY.write_text(factory_text(ordered), encoding="utf-8")
    for index, lv in enumerate(ordered, start=1):
        sys.stderr.write("%2d %-18s %dx%d\n" % (index, lv["name"], lv["n"], lv["n"]))
    report_breathers(rows)
    sys.stderr.write("wrote %s\n" % FACTORY)


def main():
    if "--reorder" in sys.argv[1:]:
        reorder_factory()
        return
    levels, replaced = build()
    levels = breather_order(levels)
    verify(levels)
    report_breathers(check_breathers(levels))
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
