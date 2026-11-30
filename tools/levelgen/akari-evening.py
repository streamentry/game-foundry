#!/usr/bin/env python3
"""Generate, verify and write the Akari Evening boards (N = 100).

Stdlib only and deterministic: one seeded RNG drives the whole plan, so the same
command always writes the same games/akari-evening/scripts/level_factory.gd.

Board model (matches games/akari-evening/scripts/rules.gd):
  * square grid of size n (4 to 7), cells numbered p = row * n + col
  * numbered walls: {cell: count}, count = lamps allowed in the 4 neighbours
  * a lamp lights its own cell plus unobstructed row/column cells up to a wall
  * no two lamps may see each other; every non-wall cell must be lit

Uniqueness is proven with an exhaustive backtracking solver (cross-checked
against brute force on small boards before it is trusted).

Level plan (the same checks as scripts/level_plan.gd and tests/test_level_plan.gd):
  * Ideas are board features computed from the board data by tags_of().
    Board 1 has none. Each idea is introduced on one board (INTRO), used again on
    the next two boards (test), then mixed with earlier ideas. No board adds more
    than one new idea and the gap between introductions is at most 12 boards;
    the last idea falls at or after board N - 12.
  * Size bands: 4x4 from board 1, 5x5 from 19, 6x6 from 41, 7x7 from 85. The size
    ideas are the band starts.
  * Breathers (QA checklist L6) are boards 9, 18, ..., 99. Difficulty is the
    score open squares + lamps. A breather scores below the mean of the four boards
    before it in the same size band and below the board after it. Board 1 is among
    the three easiest boards.

Usage:
  python3 tools/levelgen/akari-evening.py          # verify the plan and print the report
  python3 tools/levelgen/akari-evening.py --write  # also rewrite scripts/level_factory.gd
  python3 tools/levelgen/akari-evening.py --fresh SEED [--count N] [--out PATH]
      # N new verified boards (default 20) from another seed, never shipped duplicates;
      # writes JSON only to PATH (never under games/) and prints one FRESH line
"""
import argparse
import itertools
import json
import random
import re
import sys
import time
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "akari-evening" / "scripts" / "level_factory.gd"
SEED = 20261129
TARGET_COUNT = 100
MAX_GAP = 12
TEST_BOARDS_AFTER_INTRO = 2
RUNWAY_TARGET_MINUTES = 600
MINUTES_PER_SIZE = {4: 3, 5: 5, 6: 8, 7: 10}  # estimates from DESIGN.md, Content runway

# First board of each size band. A breather at 9k must sit at least 4 boards after
# its band starts, so that the same-band comparison has four boards to use.
SIZE_START = {4: 1, 5: 19, 6: 41, 7: 85}
BREATHERS = list(range(9, TARGET_COUNT, 9))

SCORE_PER_IDEA = 2

# Idea introduced on each board (1-based). Board 1 has no idea (core rules, clues 1
# and 2, 4x4). Sizes and their starts must agree with SIZE_START.
INTRO = {
    2: "corner",
    10: "zero",
    19: "big5",
    25: "touch",
    31: "three",
    37: "isolated",
    41: "big6",
    47: "four",
    53: "corridor",
    59: "crowded",
    65: "many",
    77: "centre",
    85: "big7",
    97: "very_crowded",
}

DENSITY = {4: (0.18, 0.32), 5: (0.16, 0.30), 6: (0.14, 0.28), 7: (0.12, 0.26)}
SPECIAL_DENSITY = {
    "very_crowded": (0.40, 0.50),
    "crowded": (0.34, 0.46),
    "corridor": (0.05, 0.12),
    "isolated": (0.26, 0.36),
}
MANY_LAMPS = 8
CROWDED_WALLS = 10
VERY_CROWDED_WALLS = 16
POOL_PER_SLOT = 40
FIRST_BOARD_POOL = 400
TRIES_PER_SLOT = 400000

IDEA_NAMES = {
    "zero": "a numbered wall with 0: no lamp may touch it",
    "corner": "a numbered wall in a corner square",
    "big5": "a 5x5 board",
    "touch": "two numbered walls side by side",
    "three": "a numbered wall with 3 lamps around it",
    "isolated": "a white square boxed in by walls or the edge: its lamp is forced",
    "big6": "a 6x6 board",
    "four": "a numbered wall with 4 lamps around it",
    "corridor": "a full row or column with no walls, so one lamp lights all of it",
    "crowded": "ten or more numbered walls",
    "many": "eight or more lamps in the solution",
    "big7": "a 7x7 board",
    "centre": "a numbered wall in the middle of a 6x6 or 7x7 board",
    "very_crowded": "sixteen or more numbered walls",
}

NAMES_EXISTING = [
    "Candle Row", "Paper Moon", "Porch Light", "Teacup Hour", "Reading Nook",
    "Kettle Corner", "Tallow Lane", "Window Seat", "Harbor Lamp", "Hearth Stones",
    "Violet Hour", "Evening Tide", "Fireside Quilt", "Late Letters", "Wick and Wax",
    "Moth Garden", "Night Stair", "Blue Hour Market", "Sunset Ledger", "Cedar Attic",
    "Brass Clock", "Dimmer Switch", "Honey Lamp", "Rainy Sill", "Stitch Room",
    "Wren Hollow", "Ember Gate", "Pearl Lantern", "Old Orchard", "Quiet Stove",
    "Slate Roof", "Velvet Stair", "Maple Lane", "Tin Teapot", "Saffron Steps",
    "Willow Bench", "Lamplighter", "Coal Dusk", "Ivy Courtyard", "Copper Kettle",
    "Thistle Path", "Moonrise Yard", "Feather Desk", "Cobble Glow", "Foxglove Lamp",
    "Shutter Light", "Juniper Night", "Stone Bridge Lamp", "Hushed Pantry",
    "Lilac Corner", "Pebble Shore", "Last Lantern", "Evening Ember", "Home Stretch",
]
NAMES_NEW = [
    "Lantern Path", "Golden Corner", "Little Windows", "Quiet Courtyard",
    "First Light", "After Dusk", "Kettle Lamp", "Morning Wick", "Glass Hour",
    "Dusk Harbor", "Ash Garden", "Pewter Step", "Linen Room", "Oat Field",
    "Hollow Bell", "Sable Lane", "Cinder Loft", "Plum Window", "Dry Reed Hall",
    "Fern Lamp", "Iron Gate Hour", "Thorn Stair", "Milk Glass", "Bramble Porch",
    "Amber Ledger", "Wool Parlour", "Lamp Post Row", "Velvet Dusk", "Drift Wick",
    "Oak Hearth", "Shell Lantern", "Tarn Cottage", "Silver Sill", "Fog Harbour",
    "Pine Parlour", "Rain Lantern", "Quill Lamp", "Starlit Yard", "Honey Dusk",
    "Mill Lamp", "Ember Row", "Clay Lantern", "Hazel Porch", "Nightingale Row",
    "Bell Cottage", "Ferry Stair",
]
NAMES_ALL = NAMES_EXISTING + NAMES_NEW
assert len(NAMES_ALL) == TARGET_COUNT, len(NAMES_ALL)
assert len(set(NAMES_ALL)) == TARGET_COUNT, "names must be distinct"


def size_of_board(number):
    """Board size for a 1-based board number."""
    size = 4
    for n, start in SIZE_START.items():
        if number >= start and n > size:
            size = n
    return size


def band_end(number):
    """Last board number of the size band that holds `number`."""
    n = size_of_board(number)
    later = [s for s in SIZE_START.values() if s > SIZE_START[n]]
    return (min(later) - 1) if later else TARGET_COUNT


def is_easy_slot(number):
    """Boards picked as the easiest candidate: board 1, breathers and idea introductions.
    Every other board takes the hardest candidate of its pool, so the easy boards form
    the troughs in the score sequence."""
    return number == 1 or number in BREATHERS or number in INTRO


# ---------------------------------------------------------------- geometry

def neighbors(p, n):
    r, c = divmod(p, n)
    out = []
    if r > 0:
        out.append(p - n)
    if r < n - 1:
        out.append(p + n)
    if c > 0:
        out.append(p - 1)
    if c < n - 1:
        out.append(p + 1)
    return out


def rays(p, n, walls):
    """Non-wall cells that p sees along its row and column (excluding p)."""
    r, c = divmod(p, n)
    out = []
    for dr, dc in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        rr, cc = r + dr, c + dc
        while 0 <= rr < n and 0 <= cc < n:
            q = rr * n + cc
            if q in walls:
                break
            out.append(q)
            rr += dr
            cc += dc
    return out


def lit_by(lamps, n, walls):
    lit = set()
    for lamp in lamps:
        lit.add(lamp)
        lit.update(rays(lamp, n, walls))
    return lit


def check_solution(n, walls, lamps):
    """Independent rule check of one lamp set. Used by the brute-force cross-check."""
    lamps = set(lamps)
    for lamp in lamps:
        if lamp in walls:
            return False
        if any(q in lamps for q in rays(lamp, n, walls)):
            return False
    lit = lit_by(lamps, n, walls)
    for p in range(n * n):
        if p not in walls and p not in lit:
            return False
    for w, value in walls.items():
        if sum(1 for q in neighbors(w, n) if q in lamps) != value:
            return False
    return True


# ------------------------------------------------------------------ solver

def count_solutions(n, walls, limit=2):
    """Exhaustive backtracking. Returns (count capped at limit, first solution).

    Each open cell is decided lamp or not-lamp in row-major order. Pruning only
    removes branches that cannot satisfy a rule: a lamp that sees another lamp,
    a wall over its count, a wall that can no longer reach its count, and a cell
    whose every possible light is decided and dark.
    """
    open_cells = [p for p in range(n * n) if p not in walls]
    m = len(open_cells)
    idx = {p: i for i, p in enumerate(open_cells)}
    for w, value in walls.items():
        if value < 0 or value > 4:
            return 0, None
        if not any(q not in walls for q in neighbors(w, n)) and value > 0:
            return 0, None
    vis = {p: list(rays(p, n, walls)) for p in open_cells}
    cand = {p: [p] + vis[p] for p in open_cells}
    last_cand = {p: max(idx[q] for q in cand[p]) for p in open_cells}
    cell_walls = {p: [w for w in neighbors(p, n) if w in walls] for p in open_cells}
    rem = {w: sum(1 for q in neighbors(w, n) if q not in walls) for w in walls}
    cnt = {w: 0 for w in walls}
    by_light_step = [[] for _ in range(m)]
    for p in open_cells:
        by_light_step[last_cand[p]].append(p)
    lamp = [False] * m
    found = []

    def dfs(i):
        if i == m:
            found.append([open_cells[j] for j in range(m) if lamp[j]])
            return len(found) >= limit
        p = open_cells[i]
        for take in (True, False):
            if take:
                if any(lamp[idx[q]] for q in vis[p]):
                    continue
                if any(cnt[w] + 1 > walls[w] for w in cell_walls[p]):
                    continue
            lamp[i] = take
            for w in cell_walls[p]:
                rem[w] -= 1
                if take:
                    cnt[w] += 1
            ok = all(cnt[w] + rem[w] >= walls[w] for w in cell_walls[p])
            if ok:
                ok = all(any(lamp[idx[x]] for x in cand[q]) for q in by_light_step[i])
            stop = dfs(i + 1) if ok else False
            for w in cell_walls[p]:
                rem[w] += 1
                if take:
                    cnt[w] -= 1
            lamp[i] = False
            if stop:
                return True
        return False

    sys.setrecursionlimit(10000)
    dfs(0)
    return len(found), (found[0] if found else None)


def brute_count(n, walls, limit=2):
    open_cells = [p for p in range(n * n) if p not in walls]
    found = 0
    for mask in range(1 << len(open_cells)):
        lamps = [open_cells[i] for i in range(len(open_cells)) if mask >> i & 1]
        if check_solution(n, walls, lamps):
            found += 1
            if found >= limit:
                return found
    return found


def cross_check_solver(rng, trials=300):
    """Solver vs brute force on random small boards (n = 3 or 4)."""
    agreed = 0
    for _ in range(trials):
        n = rng.choice([3, 4])
        walls = {}
        for p in range(n * n):
            if rng.random() < 0.3:
                walls[p] = rng.randint(0, 2)
        if len(walls) >= n * n:
            continue
        fast, _ = count_solutions(n, walls, limit=3)
        slow = brute_count(n, walls, limit=3)
        if fast != slow:
            raise SystemExit("solver disagrees with brute force: n=%d walls=%s fast=%d slow=%d"
                             % (n, walls, fast, slow))
        agreed += 1
    return agreed


# ---------------------------------------------------------------- ideas

def corner_cells(n):
    return {0, n - 1, n * (n - 1), n * n - 1}


def centre_cells(n):
    mid = {n // 2 - 1, n // 2}
    return {r * n + c for r in mid for c in mid}


def tags_of(n, walls, lamps):
    """Ideas a board uses, computed from its data. Mirrors scripts/level_plan.gd."""
    tags = set()
    values = set(walls.values())
    if 0 in values:
        tags.add("zero")
    if 3 in values:
        tags.add("three")
    if 4 in values:
        tags.add("four")
    if any(p in corner_cells(n) for p in walls):
        tags.add("corner")
    if any(q in walls for p in walls for q in neighbors(p, n)):
        tags.add("touch")
    # A white square whose in-board neighbours are all walls sees nothing else: its lamp is forced.
    if any(p not in walls and all(q in walls for q in neighbors(p, n)) for p in range(n * n)):
        tags.add("isolated")
    for r in range(n):
        if not any(r * n + c in walls for c in range(n)) or not any(c * n + r in walls for c in range(n)):
            tags.add("corridor")
            break
    if len(walls) >= CROWDED_WALLS:
        tags.add("crowded")
    if len(walls) >= VERY_CROWDED_WALLS:
        tags.add("very_crowded")
    if len(lamps) >= MANY_LAMPS:
        tags.add("many")
    if n >= 5:
        tags.add("big5")
    if n >= 6:
        tags.add("big6")
    if n >= 7:
        tags.add("big7")
    if n >= 6 and any(p in centre_cells(n) for p in walls):
        tags.add("centre")
    return tags


def difficulty_score(n, walls, lamps, tags):
    """Open squares + lamps + SCORE_PER_IDEA per idea. Mirrors tests/test_breathers.gd."""
    return n * n - len(walls) + len(lamps) + SCORE_PER_IDEA * len(tags)


def plan_for(number):
    """(allowed ideas, required ideas) for a 1-based board number."""
    allowed = {tag for start, tag in INTRO.items() if start <= number}
    required = set()
    if number in INTRO:
        required.add(INTRO[number])
    for start, tag in INTRO.items():
        if start < number <= start + TEST_BOARDS_AFTER_INTRO:
            required.add(tag)
    return allowed, required


# ---------------------------------------------------------------- generator

def density_for(n, required):
    for tag in ("very_crowded", "crowded", "corridor", "isolated"):
        if tag in required:
            return SPECIAL_DENSITY[tag]
    return DENSITY[n]


def random_board(n, rng, window, allowed=None):
    """Random walls and a random lamp set that lights every open square.

    With `allowed` given, walls are drawn in a random order and skipped when they would
    add an idea that is not allowed yet (a corner wall, or two walls side by side), so
    the early boards are not rejected one by one.
    """
    lo, hi = window
    density = rng.uniform(lo, hi)
    if allowed is None:
        wall_cells = {p for p in range(n * n) if rng.random() < density}
    else:
        target = round(density * n * n)
        order = list(range(n * n))
        rng.shuffle(order)
        wall_cells = set()
        for p in order:
            if len(wall_cells) >= target:
                break
            if "corner" not in allowed and p in corner_cells(n):
                continue
            if "touch" not in allowed and any(q in wall_cells for q in neighbors(p, n)):
                continue
            wall_cells.add(p)
    lamps = set()
    while True:
        lit = lit_by(lamps, n, wall_cells)
        dark = [p for p in range(n * n) if p not in wall_cells and p not in lit]
        if not dark:
            break
        lamps.add(rng.choice(dark))
    numbers = {w: sum(1 for q in neighbors(w, n) if q in lamps) for w in wall_cells}
    return numbers, sorted(lamps)


def symmetric_forms(n, walls):
    forms = []
    for t in range(8):
        out = []
        for p, v in walls.items():
            r, c = divmod(p, n)
            if t & 1:
                r, c = c, r
            if t & 2:
                r = n - 1 - r
            if t & 4:
                c = n - 1 - c
            out.append((r * n + c, v))
        forms.append(tuple(sorted(out)))
    return forms


def canonical(n, walls):
    return (n, min(symmetric_forms(n, walls)))


def pick_board(rng, number, seen):
    return pick_board_for(rng, size_of_board(number), plan_for(number), is_easy_slot(number), seen)


def pick_board_for(rng, n, plan, easy, seen):
    """Hardest (or easiest, when `easy`) unique board of size n that fits `plan`.
    `plan` is (allowed ideas, required ideas); `seen` holds canonical keys to avoid."""
    allowed, required = plan
    pool = FIRST_BOARD_POOL if easy else POOL_PER_SLOT
    window = density_for(n, required)
    best = None
    best_gap = None
    accepted = 0
    for _ in range(TRIES_PER_SLOT):
        if accepted >= pool:
            break
        walls, lamps = random_board(n, rng, window, allowed)
        if len(walls) < 3 or len(lamps) < 2:
            continue
        tags = tags_of(n, walls, lamps)
        if not (tags <= allowed and required <= tags):
            continue
        key = canonical(n, walls)
        if key in seen:
            continue
        count, solution = count_solutions(n, walls, limit=2)
        if count != 1 or sorted(solution) != lamps:
            continue
        accepted += 1
        score = difficulty_score(n, walls, lamps, tags)
        rank = score if easy else -score
        if best_gap is None or rank < best_gap:
            best, best_gap = (walls, lamps, key, score), rank
    return best


def build_plan(seed=SEED):
    """Generate all boards in order. Returns a list of entries and their scores."""
    rng = random.Random(seed)
    seen = set()
    entries = []
    for number in range(1, TARGET_COUNT + 1):
        picked = pick_board(rng, number, seen)
        if picked is None:
            sys.exit("could not build board %d (ideas %s)" % (number, sorted(plan_for(number)[0])))
        walls, lamps, key, score = picked
        seen.add(key)
        entries.append({
            "name": NAMES_ALL[number - 1],
            "size": size_of_board(number),
            "walls": [[p, v] for p, v in sorted(walls.items())],
            "lamps": lamps,
            "score": score,
        })
    return entries


def verify_boards(entries):
    assert len(entries) == TARGET_COUNT, "expected %d boards, found %d" % (TARGET_COUNT, len(entries))
    assert len({e["name"] for e in entries}) == TARGET_COUNT, "duplicate names"
    keys = set()
    for number, e in enumerate(entries, start=1):
        n = e["size"]
        walls = {int(p): int(v) for p, v in e["walls"]}
        assert n == size_of_board(number), "board %d has the wrong size" % number
        assert check_solution(n, walls, e["lamps"]), "board %d fails the rule check" % number
        count, solution = count_solutions(n, walls, limit=2)
        assert count == 1 and sorted(solution) == sorted(e["lamps"]), \
            "board %d is not uniquely solvable" % number
        key = canonical(n, walls)
        assert key not in keys, "board %d repeats an earlier board under symmetry" % number
        keys.add(key)


def verify_plan(entries):
    """Same checks as tests/test_level_plan.gd and tests/test_breathers.gd."""
    tags = []
    for e in entries:
        walls = {int(p): int(v) for p, v in e["walls"]}
        tags.append(tags_of(e["size"], walls, e["lamps"]))
    seen = set()
    intro_boards = []
    for number, t in enumerate(tags, start=1):
        new = t - seen
        assert len(new) <= 1, "board %d adds more than one idea: %s" % (number, sorted(new))
        if new:
            intro_boards.append((number, new.pop()))
        seen |= t
    assert len(tags[0]) <= min(len(t) for t in tags), "board 1 must have the fewest ideas"
    assert [(b, tag) for b, tag in intro_boards] == sorted(INTRO.items()), \
        "idea schedule differs from INTRO: %s" % intro_boards
    gaps = [b - a for (a, _), (b, _) in zip(intro_boards, intro_boards[1:])]
    assert all(g <= MAX_GAP for g in gaps), "idea gap above %d: %s" % (MAX_GAP, gaps)
    assert intro_boards[-1][0] >= TARGET_COUNT - MAX_GAP, "last idea arrives too early"
    assert all(tag in IDEA_NAMES for _, tag in intro_boards), "idea without a name"
    for number, tag in intro_boards:
        for follow in range(number + 1, min(number + TEST_BOARDS_AFTER_INTRO, TARGET_COUNT) + 1):
            assert tag in tags[follow - 1], "idea %s from board %d is not reused on board %d" % (tag, number, follow)
    scores = [e["score"] for e in entries]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        same_band = [k for k in range(b - 4, b) if k >= 0 and entries[k]["size"] == entries[b]["size"]]
        assert len(same_band) == 4, "breather %d has fewer than 4 boards in its band before it" % p
        before = sum(scores[k] for k in same_band)
        assert 4 * scores[b] < before and scores[b] < scores[b + 1], "no breather at board %d" % p
    return intro_boards


def runway_minutes(entries):
    return sum(MINUTES_PER_SIZE[e["size"]] for e in entries)


def fixture_text(e):
    walls = ",".join("[%d,%d]" % (p, v) for p, v in e["walls"])
    lamps = ",".join(str(p) for p in e["lamps"])
    return '{"name":"%s","size":%d,"walls":[%s],"lamps":[%s]}' % (e["name"], e["size"], walls, lamps)


FACTORY_TEMPLATE = """extends RefCounted
## %d original Akari boards with numbered, opaque wall cells. Sizes: 4x4 from board 1,
## 5x5 from %d, 6x6 from %d, 7x7 from %d. Generated by tools/levelgen/akari-evening.py
## --write (deterministic); do not edit the boards by hand.
const COUNT:int=%d
const FIXTURES:Array=[%s]
static func make(index:int)->Dictionary:
    var x:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]
    return {"name":x["name"],"size":int(x.get("size",4)),"walls":x["walls"].duplicate(true)}
static func reference_solution(index:int)->Array:
    var fixture:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]
    var out:Array=[]
    out.resize(int(fixture.get("size",4))**2)
    out.fill(2)
    for wall in fixture["walls"]:out[int(wall[0])]=3
    for p in fixture["lamps"]:out[int(p)]=1
    return out
"""


def factory_text(entries):
    body = ",\n".join(fixture_text(e) for e in entries)
    return FACTORY_TEMPLATE % (TARGET_COUNT, SIZE_START[5], SIZE_START[6], SIZE_START[7],
                               TARGET_COUNT, "\n" + body + "\n")


# ---------------------------------------------------------------- fresh boards (L8)
# `--fresh SEED [--count N] [--out PATH]` makes N new boards from another seed with the
# same board builder and the same checks as the shipped boards. It never writes games/.
# Fresh boards do not follow the idea schedule: every idea is allowed, none is required.

FRESH_DEFAULT_COUNT = 20
FRESH_SIZE_STRIDE = 5  # fresh board i uses the size band of shipped board (5i mod 100) + 1
GAMES_DIR = ROOT / "games"
ALL_IDEAS = set(IDEA_NAMES)


def fresh_size(i):
    return size_of_board((i * FRESH_SIZE_STRIDE) % TARGET_COUNT + 1)


# Names for fresh boards only, in order, skipping every shipped name. Written by hand, not
# recombined from shipped name words.
FRESH_NAMES = [
    "Dusk Veranda", "Quiet Porch", "Paper Dusk", "Hearth Hour", "Windowsill Light",
    "Last Glow", "Candle Hour", "Garden Lamp", "Dimmed Parlour", "Lantern Supper",
    "Tea Time Glow", "Hallway Dusk", "Stair Light", "Kitchen Dusk", "Shade Garden",
    "Lamplit Porch", "Ember Veranda", "Sunset Parlour", "Evening Pantry", "Warm Veranda",
    "Tallow Window", "Late Garden", "Nightfall Porch", "Fireside Hall", "Gloaming Hall",
    "Twilight Porch", "Quiet Lantern", "Still Dusk", "Shutter Hour", "Bedtime Garden",
    "Paper Lantern", "Pearl Dusk", "Honey Porch", "Cricket Hour", "Moth Veranda",
    "Lilac Dusk", "Storm Lamp", "Cottage Glow", "Pantry Light", "Sundown Steps",
    "Orchard Glow", "Firefly Lane", "Corner Lantern", "Moonrise Garden", "Parlour Hush",
    "Dim Staircase", "Cloud Veranda", "Waiting Room", "Attic Glow", "Dusky Corridor",
    "Garden Gate Glow", "Table Lamp", "Rushlight Hall", "Rain Veranda", "Gaslight Court",
    "Hearth Corner", "Winter Dusk", "Soft Staircase", "Mantel Glow", "Plum Dusk",
    "Lantern Gallery", "Evening Court", "Sconce Corridor", "Glass Veranda", "Brass Lantern",
]


def fresh_names(seed, count):
    """The first `count` FRESH_NAMES that no shipped name uses, in list order."""
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        sys.exit("FRESH_NAMES contains duplicates")
    pool = [name for name in FRESH_NAMES if name not in set(NAMES_ALL)]
    if count > len(pool):
        sys.exit("not enough unused fresh names: need %d, have %d" % (count, len(pool)))
    return pool[:count]


def fresh_boards(seed, count, shipped_keys):
    """Makes up to `count` boards; a board that cannot be found in the search is skipped."""
    rng = random.Random(seed)
    seen = set(shipped_keys)
    plan = (ALL_IDEAS, set())
    names = fresh_names(seed, count)
    boards = []
    for i in range(count):
        picked = pick_board_for(rng, fresh_size(i), plan, False, seen)
        if picked is None:
            continue
        walls, lamps, key, score = picked
        seen.add(key)
        boards.append({
            "name": names[len(boards)],
            "size": fresh_size(i),
            "walls": [[p, v] for p, v in sorted(walls.items())],
            "lamps": lamps,
            "score": score,
        })
    return boards


FIXTURE_RE = re.compile(r'\{"name":"([^"]*)","size":(\d+),"walls":\[(.*?)\],"lamps":\[([^\]]*)\]\}')


def shipped_keys():
    """Canonical keys of the shipped boards, read from the written factory file (fast: the
    full plan takes minutes to regenerate). Refuses to answer if the file is not the 100 boards."""
    text = FACTORY.read_text()
    keys = set()
    for name, size, walls, _lamps in FIXTURE_RE.findall(text):
        pairs = re.findall(r"\[(\d+),(\d+)\]", walls)
        keys.add(canonical(int(size), {int(p): int(v) for p, v in pairs}))
    if len(keys) != TARGET_COUNT:
        sys.exit("expected %d shipped boards in %s, found %d" % (TARGET_COUNT, FACTORY, len(keys)))
    return keys


def fresh_key(board):
    """Canonical key of a board that passes the shipped checks, else None."""
    n = board["size"]
    walls = {int(p): int(v) for p, v in board["walls"]}
    if not check_solution(n, walls, board["lamps"]):
        return None
    count, solution = count_solutions(n, walls, limit=2)
    if count != 1 or sorted(solution) != sorted(board["lamps"]):
        return None
    return canonical(n, walls)


def fresh_main(argv):
    started = time.monotonic()
    parser = argparse.ArgumentParser(prog="akari-evening.py --fresh")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=FRESH_DEFAULT_COUNT)
    parser.add_argument("--out", type=Path, default=None)
    args = parser.parse_args(argv)
    if args.fresh == SEED:
        sys.exit("--fresh needs a seed other than the shipped SEED %d" % SEED)
    if args.count < 1:
        sys.exit("--count must be at least 1")
    if args.out is not None and GAMES_DIR in args.out.resolve().parents:
        sys.exit("--out must not point into games/")
    known = shipped_keys()
    boards = fresh_boards(args.fresh, args.count, known)
    verified = []
    fresh_seen = set()
    shipped_duplicates = 0
    for board in boards:
        key = fresh_key(board)
        if key is None:
            continue
        if key in known:
            shipped_duplicates += 1
            continue
        if key in fresh_seen:
            continue
        fresh_seen.add(key)
        verified.append(board)
    if args.out is not None:
        args.out.write_text(json.dumps({"slug": "akari-evening", "seed": args.fresh,
                                        "boards": verified}, indent=1) + "\n")
    seconds = time.monotonic() - started
    print("FRESH akari-evening seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (args.fresh, len(boards), len(verified), shipped_duplicates, seconds))
    return 0 if len(boards) == len(verified) == args.count else 1


def main():
    if "--fresh" in sys.argv:
        sys.exit(fresh_main(sys.argv[1:]))
    write = "--write" in sys.argv
    cross = cross_check_solver(random.Random(SEED))
    print("solver cross-check vs brute force: %d random small boards agree" % cross, file=sys.stderr)

    entries = build_plan()
    verify_boards(entries)
    intro_boards = verify_plan(entries)

    print("idea schedule (board: new idea):")
    for number, tag in intro_boards:
        print("  %3d: %s (%s)" % (number, tag, IDEA_NAMES[tag]))
    print("breathers: " + ", ".join("%d(%d)" % (p, entries[p - 1]["score"]) for p in BREATHERS))
    print("scores (board: open+lamps): " + ", ".join("%d: %d" % (i + 1, e["score"]) for i, e in enumerate(entries)))
    minutes = runway_minutes(entries)
    print("runway: %d boards, %d min (target %d min)" % (TARGET_COUNT, minutes, RUNWAY_TARGET_MINUTES))
    print("total boards: %d" % TARGET_COUNT)

    if write:
        FACTORY.write_text(factory_text(entries))
        print("wrote %s" % FACTORY)


if __name__ == "__main__":
    main()
