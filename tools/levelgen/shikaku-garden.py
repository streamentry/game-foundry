#!/usr/bin/env python3
"""Shikaku Garden level generator and verifier (Python 3 stdlib only, fixed seed).

Writes 100 boards, 4x4 to 7x7, in ascending size bands. Each board is proven to have
exactly one solution by an exhaustive search that mirrors count_solutions() in
games/shikaku-garden/scripts/rectangle_rules.gd. No two boards match under the eight
symmetries of the square, and names are unique.

Ideas (the level plan, checked by tests/test_level_plan.gd) are properties of a board
computed from its size and clues by tags_of(); keep it in step with ideas_in() in
games/shikaku-garden/scripts/level_plan.gd. Board 1 has no idea tags. INTRO gives the
board where each idea first appears; a board may use only ideas introduced so far.

Default: print the complete games/shikaku-garden/scripts/level_factory.gd to stdout.
--write: rewrite that factory file in place. The summary goes to stderr.
--probe: print candidate counts per size and tag set (no file written).
--fresh SEED [--count N] [--out PATH]: L8, N new verified boards (default 20) that are not
shipped boards. Boards are drawn from pools of the same builder and checks (unique solution,
areas, canonical key) at one fixed size rotation; no idea schedule is applied. Names come from
FRESH_NAMES, in order, skipping every NAME_POOL name; the run fails rather than leave a board
unnamed. Writes nothing under games/; --out writes JSON only to a path given.
Prints one final line: FRESH shikaku-garden seed=... made=... verified=... shipped_duplicates=...

Run from anywhere:  python3 tools/levelgen/shikaku-garden.py [--write]
"""
import json
import random
import re
import sys
import time
from collections import Counter
from pathlib import Path

SEED = 20261129
COUNT = 100
MAX_SIDE = 7
TILINGS = {4: 20000, 5: 60000, 6: 300000, 7: 60000}
FACTORY = Path(__file__).resolve().parents[2] / "games/shikaku-garden/scripts/level_factory.gd"

SQUARE_AREAS = {4, 9, 16, 25, 36, 49}
STRIP_AREAS = {3, 5, 7}
IDEAS = ["strip", "square", "large", "corner", "only_one", "elimination", "many",
         "size5", "size6", "size7"]

# Board (1-based) where each idea first appears. Sizes ascend: a board's size is 4 until
# the size5 idea, 5 until size6, 6 until size7, then 7.
INTRO = {
    4: "strip",
    10: "size5",
    19: "size6",
    28: "square",
    37: "large",
    46: "size7",
    55: "corner",
    66: "only_one",
    77: "elimination",
    88: "many",
}

# Names for fresh boards only (L8), in the game's tone: 9 to 15 characters, lower-case after the
# first word. Given in order and skipping every NAME_POOL name.
FRESH_NAMES = [
    "Quarry steps", "Mossy stile", "Dune hollow", "Ferry lane", "Heron margin",
    "Sorrel border", "Juniper hedge", "Clay bench", "Lilac terrace", "Wicker arbour",
    "Ash ledge", "Cider orchard", "Thrush corner", "Pewter pond", "Gorse ledge",
    "Plum alcove", "Orchid bed", "Foxhill path", "Bramble arch", "Linen line",
    "Tansy plot", "Sunny ledge", "Snow garden", "Otter bank", "Chapel steps",
    "Hazel gate", "Lantern yard", "Quince row", "Mallow patch", "Dapple lawn",
    "Cowslip bank", "Moss terrace", "Plover mere", "Ember stile", "Kestrel lawn",
    "Beech alley", "Nutmeg bed", "Wisteria arch", "Dew pasture", "Heath edge",
    "Larkspur bed", "Alder copse", "Rowan avenue", "Teasel bank", "Cedar bench",
    "Sage terrace", "Barley field", "Harbour walk", "Fennel bed", "Tidy hedge",
    "Hollyhock row", "Velvet lawn", "Cobble court", "Oat meadow", "Quill terrace",
    "Fern bridge", "Lantern gate", "Stone arbour", "Reed margin", "Pearl bank",
    "Sycamore walk", "Maple court",
]


# Name pool in the game's tone, 9 to 15 characters each. Used in board order.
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
    "Quiet pergola", "Wild meadow", "Old well house", "Grove edge", "Rain garden",
    "Hollow lane", "Fen corner", "Teasel patch", "Acorn walk", "Cherry path",
    "Foxglove bed", "Thyme bench", "Violet gate", "Marigold row", "Birch shelter",
    "Dove cote", "Clay path", "Ferry gate", "Nettle row", "Larch hedge",
    "Salt marsh", "Crane pond", "Cobble yard", "Spruce lane", "Hazel copse",
    "Tulip bank", "Marsh light", "Iron bench", "Oak hollow", "Ember walk",
    "Pear terrace", "Apple shade", "Ribbon bed", "Bell heather", "Wren corner",
    "Kingfisher", "Lark meadow", "Plover reach", "Myrtle court", "Juniper bend",
    "Chalk ridge", "Ash crossing", "Gorse path", "Sedge margin", "Pine terrace",
    "Tansy border", "Mallow nook", "Lupin bed", "Bluebell wood", "Fennel row",
    "Aspen glade", "Dune grass", "Rowan gate", "Sorrel patch", "Dahlia row",
    "Holly bower", "Snowdrop bed", "Gentian lawn", "Hawthorn walk", "Camellia pond",
    "Yarrow bank", "Mint terrace", "Cress stream", "Moss garden", "Nutmeg row",
    "Thrift edge", "Heather knoll",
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


def canonical(n, clues):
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
    return min((n,) + tuple(sorted((*f(r, c), a) for r, c, a in clues)) for f in maps)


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


def propagate(n, options):
    """Naked-single propagation, as in ideas_in() in level_plan.gd. Returns True when a clue
    with more than one rectangle is left with exactly one once rectangles of the clues that
    are already decided are ruled out (an elimination). Clues are visited in board order."""
    placed = 0
    decided = [False] * len(options)
    elimination = False
    changed = True
    while changed:
        changed = False
        for i, opts in enumerate(options):
            if decided[i]:
                continue
            legal = [rect for rect in opts if not rect_mask(n, rect) & placed]
            if len(legal) == 1:
                if len(opts) > 1:
                    elimination = True
                placed |= rect_mask(n, legal[0])
                decided[i] = True
                changed = True
    return elimination


def tags_of(level):
    """Ideas a board uses, from its size and clues only (mirrors ideas_in() in level_plan.gd)."""
    n = level["n"]
    clues = [tuple(c) for c in level["clues"]]
    options = clue_options(n, clues)
    areas = [a for _, _, a in clues]
    tags = set()
    if any(a in STRIP_AREAS for a in areas):
        tags.add("strip")
    if any(a in SQUARE_AREAS for a in areas):
        tags.add("square")
    if any(a >= 8 for a in areas):
        tags.add("large")
    if any(r in (0, n - 1) and c in (0, n - 1) for r, c, _ in clues):
        tags.add("corner")
    if any(len(opts) == 1 for opts in options):
        tags.add("only_one")
    if propagate(n, options):
        tags.add("elimination")
    if len(clues) >= 10:
        tags.add("many")
    if n >= 5:
        tags.add("size%d" % n)
    return tags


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


def pool_for(n, rng, tilings):
    """Unique boards of side n (exactly one solution, not symmetric to another in the pool),
    each with its ideas, difficulty and percentile rank within the pool. Each random tiling
    gives up to three clue placements."""
    (lo, hi), max_area = rules_for(n)
    seen = set()
    out = []
    for _ in range(tilings):
        rects = random_tiling(n, rng, max_area)
        if rects is None or not lo <= len(rects) <= hi:
            continue
        for _ in range(3):
            clues = sorted((top + rng.randrange(h), left + rng.randrange(w), h * w)
                           for top, left, h, w in rects)
            key = canonical(n, clues)
            if key in seen:
                continue
            seen.add(key)
            if count_solutions(n, clues, 2) != 1:
                continue
            level = {"n": n, "clues": [list(c) for c in clues],
                     "solution": [list(r) for r in sorted(rects)]}
            out.append({
                "level": level,
                "key": key,
                "tags": frozenset(tags_of(level)),
                "score": difficulty(n, clues),
                "areas": tuple(sorted(a for _, _, a in clues)),
            })
    ranked = sorted(range(len(out)), key=lambda k: (out[k]["score"], out[k]["key"]))
    for rank, k in enumerate(ranked):
        out[k]["pct"] = rank / max(1, len(out) - 1)
    return out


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


def size_of(index, starts):
    """Board side for 1-based index: sizes ascend at the first board of each idea size."""
    n = 4
    for side in (5, 6, 7):
        if index >= starts[side]:
            n = side
    return n


def band_bounds(levels, n):
    members = [i + 1 for i, lv in enumerate(levels) if lv["n"] == n]
    return members[0], members[-1]


def breather_boards(starts):
    """One breather per window 9k-1..9k+1 (k = 1..11): the window's board 9k when it is not
    the first or last board of its size band, otherwise a neighbour that is."""
    sizes = [size_of(i, starts) for i in range(1, COUNT + 1)]
    picks = []
    for k in range(1, 12):
        for b in (9 * k, 9 * k - 1, 9 * k + 1):
            if not 2 <= b <= COUNT - 1:
                continue
            same = sizes[b - 1]
            if sizes[b - 2] == same and sizes[b] == same and b not in INTRO:
                picks.append(b)
                break
        else:
            raise RuntimeError("no breather slot in window %d" % k)
    return picks


def build(rng):
    starts = {}
    for board, tag in INTRO.items():
        if tag.startswith("size"):
            starts[int(tag[4:])] = board
    starts.setdefault(5, 1 + COUNT)
    starts.setdefault(6, 1 + COUNT)
    starts.setdefault(7, 1 + COUNT)
    pools = {n: pool_for(n, rng, TILINGS[n]) for n in (4, 5, 6, 7)}
    breathers = set(breather_boards(starts))
    sizes = {i: size_of(i, starts) for i in range(1, COUNT + 1)}
    ends = {}
    for i in range(1, COUNT + 1):
        ends.setdefault(sizes[i], [i, i])[1] = i

    ranked = {n: sorted(c["score"] for c in pools[n]) for n in pools}

    def score_at(n, p):
        values = ranked[n]
        return values[int(round(p * (len(values) - 1)))]

    def eligible(i, cand, introduced, used):
        intro = INTRO.get(i)
        return (cand["key"] not in used and cand["tags"] <= introduced
                and (not intro or intro in cand["tags"]))

    def introduced_by(i):
        return {tag for at, tag in INTRO.items() if at <= i}

    # Pass 1: reserve each breather as the easiest eligible board of its size, so the
    # ordinary boards before it cannot use up the easy boards.
    reserved = {}
    used = set()
    for i in sorted(breathers):
        n = sizes[i]
        options = [c for c in pools[n] if eligible(i, c, introduced_by(i), used)]
        if not options:
            raise RuntimeError("no breather board of side %d for board %d" % (n, i))
        cand = min(options, key=lambda c: (c["score"], c["key"]))
        reserved[i] = cand
        used.add(cand["key"])

    # Pass 2: every other board in order, on a gentle rise within its size band.
    chosen = []
    introduced = set()
    recent = []
    prev = None
    for i in range(1, COUNT + 1):
        intro = INTRO.get(i)
        if intro:
            introduced.add(intro)
            recent.append((i, intro))
        if i in reserved:
            cand = reserved[i]
        else:
            n = sizes[i]
            first, last = ends[n]
            t = (i - first) / max(1, last - first)
            quantile = 0.3 + 0.5 * t
            if intro:
                quantile = max(0.0, quantile - 0.1)
            target = score_at(n, quantile)
            newest = [tag for at, tag in recent if i - at <= 2]
            best = None
            for cand_option in pools[n]:
                if not eligible(i, cand_option, introduced, used):
                    continue
                if i - 1 in reserved and cand_option["score"] <= reserved[i - 1]["score"]:
                    continue
                cost = abs(cand_option["score"] - target)
                if prev is not None and cand_option["areas"] == prev["areas"]:
                    cost += 0.5
                if newest and not intro and not any(tag in cand_option["tags"] for tag in newest):
                    cost += 0.2
                if best is None or cost < best[0]:
                    best = (cost, cand_option)
            if best is None:
                raise RuntimeError("no board of side %d fits board %d" % (n, i))
            cand = best[1]
            used.add(cand["key"])
        chosen.append(cand)
        prev = cand

    levels = [dict(c["level"]) for c in chosen]
    names = iter(NAME_POOL)
    for lv in levels:
        lv["name"] = next(names)
    return levels, chosen


def verify(levels):
    names = [lv["name"] for lv in levels]
    assert len(levels) == COUNT, "level count"
    assert len(set(names)) == COUNT, "names must be unique"
    assert all(9 <= len(name) <= 15 for name in names), "names are 9 to 15 characters"
    keys = set()
    for i, level in enumerate(levels):
        n = level["n"]
        clues = [tuple(c) for c in level["clues"]]
        assert 4 <= n <= MAX_SIDE, "side %d" % i
        assert check_solution(level), "reference solution invalid at board %d" % (i + 1)
        assert all(a >= 2 for _, _, a in clues), "single-square rectangle at board %d" % (i + 1)
        assert count_solutions(n, clues, 2) == 1, "not exactly one solution at board %d" % (i + 1)
        key = canonical(n, clues)
        assert key not in keys, "symmetry duplicate at board %d" % (i + 1)
        keys.add(key)


def check_plan(levels):
    """Idea plan: board 1 has the fewest ideas, each board uses only ideas introduced so far,
    each introduction board uses its idea, and sizes ascend. Returns the list of tag sets."""
    tag_sets = [tags_of(lv) for lv in levels]
    assert len(tag_sets[0]) == min(len(t) for t in tag_sets), "board 1 has the fewest ideas"
    assert not tag_sets[0], "board 1 uses no ideas beyond the core rule"
    introduced = set()
    for i, tags in enumerate(tag_sets, start=1):
        if i in INTRO:
            introduced.add(INTRO[i])
            assert INTRO[i] in tags, "board %d lacks its introduced idea %s" % (i, INTRO[i])
        assert tags <= introduced, "board %d uses an idea not yet introduced: %s" % (
            i, sorted(tags - introduced))
    sizes = [lv["n"] for lv in levels]
    assert sizes == sorted(sizes), "board sizes must ascend"
    return tag_sets


def check_breathers(levels):
    """Each window's breather is below the mean of the up to four same-band boards before it
    (fewer when the band is shorter) and below the board after it. Returns one row per breather."""
    scores = [difficulty(lv["n"], lv["clues"]) for lv in levels]
    sizes = [lv["n"] for lv in levels]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    rows = []
    for k in range(1, 12):
        window = [p for p in (9 * k - 1, 9 * k, 9 * k + 1) if 1 <= p <= COUNT]
        hits = []
        for p in window:
            b = p - 1
            if b + 1 >= len(levels) or sizes[b + 1] != sizes[b]:
                continue
            s = b
            while s > 0 and sizes[s - 1] == sizes[b] and b - s < 4:
                s -= 1
            before = scores[s:b]
            if not before:
                continue
            if scores[b] * len(before) < sum(before) and scores[b] < scores[b + 1]:
                hits.append((p, scores[b], len(before), sum(before) / len(before), scores[b + 1]))
        assert hits, "no breather in boards %d-%d" % (window[0], window[-1])
        rows.append(hits[0])
    return rows


def factory_text(levels):
    entries = ",\n".join(gd_level(level) for level in levels)
    return """extends RefCounted
## One hundred independently authored, exact-cover-verified number/rectangle boards,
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


def probe(rng):
    for n in (4, 5, 6, 7):
        pool = pool_for(n, rng, TILINGS[n])
        counts = Counter(frozenset(p["tags"]) for p in pool)
        sys.stderr.write("side %d: %d unique boards, %d distinct idea sets\n" % (n, len(pool), len(counts)))
        for tags, k in counts.most_common(8):
            sys.stderr.write("   %4d  %s\n" % (k, ",".join(sorted(tags)) or "(none)"))


# ---- fresh boards (L8) ---------------------------------------------------------------

FRESH_TILINGS = {4: 20000, 5: 60000, 6: 60000, 7: 20000}
FRESH_SIZES = (4, 5, 6, 7)


def shipped_keys():
    """Canonical keys of the shipped boards, read from the factory file's entries."""
    text = FACTORY.read_text(encoding="utf-8")
    entries = re.findall(r'"n": (\d+),\s*"clues": \[(.*?)\],\s*"solution"', text, re.S)
    assert len(entries) == COUNT, "expected %d shipped entries, found %d" % (COUNT, len(entries))
    keys = set()
    for n, clues_text in entries:
        clues = [tuple(int(x) for x in t) for t in re.findall(r"\[(\d+),(\d+),(\d+)\]", clues_text)]
        keys.add(canonical(int(n), clues))
    return keys


def fresh_main(argv):
    def option(name, default):
        return argv[argv.index(name) + 1] if name in argv else default

    seed = int(option("--fresh", "0"))
    count = int(option("--count", "20"))
    out = option("--out", None)
    if count < 1:
        sys.stderr.write("--count must be at least 1\n")
        return 2
    if out is not None and str(Path(out).resolve()).startswith(str((FACTORY.parents[2]).resolve())):
        sys.stderr.write("--out must not point into games/\n")
        return 2

    started = time.time()
    shipped = shipped_keys()
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        sys.stderr.write("FRESH_NAMES contains duplicates\n")
        return 1
    spare_names = [name for name in FRESH_NAMES if name not in set(NAME_POOL)]
    if len(spare_names) < count:
        sys.stderr.write("not enough unused fresh names: need %d, have %d\n" % (count, len(spare_names)))
        return 1
    rng = random.Random(seed)
    pools = {n: pool_for(n, rng, FRESH_TILINGS[n]) for n in FRESH_SIZES}
    made = []
    made_keys = set()
    for i in range(count):
        n = FRESH_SIZES[i % len(FRESH_SIZES)]
        options = [c for c in pools[n] if c["key"] not in shipped and c["key"] not in made_keys]
        if not options:
            sys.stderr.write("no unused %dx%d candidate left for fresh board %d\n" % (n, n, i + 1))
            break
        cand = rng.choice(options)
        made.append(cand)
        made_keys.add(cand["key"])
        sys.stderr.write("fresh board %3d side %d score %5d\n" % (len(made), n, cand["score"]))

    boards = []
    verified = 0
    for i, cand in enumerate(made):
        level = cand["level"]
        clues = [tuple(c) for c in level["clues"]]
        ok = (check_solution(level) and all(a >= 2 for _, _, a in clues)
              and count_solutions(level["n"], clues, 2) == 1)
        verified += ok
        boards.append({"name": spare_names[i],
                       "n": level["n"], "clues": level["clues"], "solution": level["solution"],
                       "verified": ok, "tags": sorted(cand["tags"])})
    shipped_duplicates = sum(1 for cand in made if cand["key"] in shipped)

    if out is not None:
        Path(out).write_text(json.dumps({"slug": "shikaku-garden", "seed": seed,
                                         "boards": boards}, indent=1), encoding="utf-8")
    seconds = time.time() - started
    print("FRESH shikaku-garden seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (seed, len(made), verified, shipped_duplicates, seconds))
    return 0 if len(made) == verified == count and shipped_duplicates == 0 else 1


def main():
    if "--fresh" in sys.argv[1:]:
        sys.exit(fresh_main(sys.argv[1:]))
    rng = random.Random(SEED)
    if "--probe" in sys.argv[1:]:
        probe(rng)
        return
    levels, chosen = build(rng)
    verify(levels)
    tag_sets = check_plan(levels)
    for i, cand in enumerate(chosen, start=1):
        sys.stderr.write("board %3d side %d score %5d pct %.2f tags %s\n" % (
            i, cand["level"]["n"], cand["score"], cand["pct"], ",".join(sorted(cand["tags"])) or "-"))
    rows = check_breathers(levels)
    text = factory_text(levels)
    sys.stderr.write("levels: %d\n" % COUNT)
    introduced = set()
    for i, tags in enumerate(tag_sets, start=1):
        if i in INTRO:
            introduced.add(INTRO[i])
            sys.stderr.write("idea %-12s board %3d\n" % (INTRO[i], i))
    for p, score, count, mean, following in rows:
        sys.stderr.write("breather board %3d  score %d  mean of %d same-band before %.2f  "
                         "next board's score %d\n" % (p, score, count, mean, following))
    sizes = Counter(lv["n"] for lv in levels)
    sys.stderr.write("boards per size: %s\n" % ", ".join(
        "%dx%d=%d" % (n, n, sizes[n]) for n in sorted(sizes)))
    sys.stderr.write("verified: every board has exactly one solution (exhaustive), "
                     "no symmetry duplicates, unique names, plan checks pass\n")
    if "--write" in sys.argv[1:]:
        FACTORY.write_text(text)
        sys.stderr.write("wrote %s\n" % FACTORY)
    else:
        sys.stdout.write(text)


if __name__ == "__main__":
    main()
