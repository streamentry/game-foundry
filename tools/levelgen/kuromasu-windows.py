#!/usr/bin/env python3
"""Generate and verify the Kuromasu Windows boards (levels 1..110).

Stdlib only and deterministic: one fixed seed drives the candidate pools and the
schedule, so the same command always prints the same GDScript. Every board comes from
a candidate pool (the six original boards are candidates too); schedule() places one
board per slot so that the idea schedule (DESIGN.md § Level plan) holds.

Board model (matches games/kuromasu-windows/scripts/rules.gd):
  * square grid of side n (4..7), cells p = row * n + col
  * black squares never share a side; white squares form one orthogonally
    connected region
  * every numbered cell is white and sees exactly its clue: 1 + the white cells
    counted left, right, up and down until a black square or the edge

Uniqueness is proven by an exhaustive row-major backtracking solver over every
black/white assignment. Pruning only uses decided cells, so it never discards a valid
answer. The solver stops after two answers, so a board is accepted only when it
reports exactly one answer and that answer is the generated solution.

Ideas (scripts/level_plan.gd ideas_in must agree with ideas() here): a board's tags are
computed from its clues and its size. A rule tag (no_touch, connected) is set when the
solver with that rule switched off finds more than one solution, so the rule is needed.

Schedule (QA checklist L5, G6, L6, L7): board 1 has no tags; each board adds at most
one tag the player has not met; a new tag arrives at least every MAX_GAP boards and
the last one falls at or after board N - MAX_GAP; breathers sit at 9, 18, ..., 108 and
score below the mean of up to four same-band boards before them and below the next board.
Ramp (QA checklist L4): no board scores above max(1.25 x, x + 1) of the largest of the five
boards after it. Boards are reordered inside their size band to meet this; a spike board that
no reorder can fix is swapped for an unused candidate with the same size and idea tags.

Usage:
  python3 tools/levelgen/kuromasu-windows.py                      (prints the factory to stdout)
  python3 tools/levelgen/kuromasu-windows.py --write               (writes scripts/level_factory.gd)
  python3 tools/levelgen/kuromasu-windows.py --fresh SEED [--count N] [--out PATH]
      (QA checklist L8) makes N new boards (default 20) from SEED with the same board
      builder and checks, skipping any board equal to a shipped one. It writes nothing
      under games/; --out PATH writes the boards as JSON to that path only. Fresh boards
      are not placed on the idea schedule. Final line: FRESH kuromasu-windows seed=...
The summary (idea schedule, scores, sizes) goes to stderr.
"""
import argparse
import json
import math
import random
import sys
import time
from pathlib import Path
from typing import NamedTuple

ROOT = Path(__file__).resolve().parents[2]
SEED = 20261129
TOTAL_LEVELS = 110
MAX_GAP = 12

# Original boards (4x4). They are candidates in the pool like any other board.
# "solution" is a bit mask: bit p set means black (shaded), clear means white.
EXISTING = [
    ("Quiet Sight", [[1, 7], [4, 3], [5, 5], [9, 6], [11, 5]], 33088),
    ("The White Garden", [[0, 4], [5, 3], [6, 5], [8, 2], [11, 3]], 656),
    ("Line of View", [[0, 4], [2, 2], [3, 5], [7, 4], [9, 5]], 8258),
    ("Window Watch", [[2, 6], [6, 7], [10, 4], [12, 6]], 2561),
    ("City Silence", [[0, 2], [2, 5], [3, 5], [4, 5], [6, 7]], 258),
    ("Evening Light", [[1, 2], [14, 4], [15, 2]], 10276),
]

# Generated boards per side (the six existing boards are 4x4 and count toward that band).
SIZE_PLAN = {4: 14, 5: 30, 6: 35, 7: 25}
BAND = {4: len(EXISTING) + SIZE_PLAN[4], 5: SIZE_PLAN[5], 6: SIZE_PLAN[6], 7: SIZE_PLAN[7]}
# Candidates generated per side before scheduling. More candidates give the scheduler room.
POOL = {4: 1200, 5: 1000, 6: 800, 7: 400}

# Clue density window (clued white squares as a fraction of all white squares).
CLUE_DENSITY = {4: (0.72, 0.55), 5: (0.62, 0.46), 6: (0.56, 0.42), 7: (0.52, 0.38)}

# Black-square density window per side.
BLACK_DENSITY = {4: (0.25, 0.40), 5: (0.25, 0.38), 6: (0.25, 0.36), 7: (0.24, 0.34)}

# Density tags, as a fraction of all cells that carry a clue.
SPARSE_MAX = 0.30
DENSE_MIN = 0.50

# Idea schedule: the board where each idea first appears. A size tag arrives with the first
# board of its size band; the others are placed where a board can carry them alone
# (dense boards exist only on 4x4 and 5x5, sparse ones on 7x7, connected and big clues on 6x6).
INTRO_TAGS = {
    2: "clue2",
    10: "corner",
    16: "dense",
    21: "size5",
    31: "no_touch",
    41: "big_clue",
    51: "size6",
    62: "full_cross",  # a full cross always needs a clue of n + 2 or more, so big_clue comes first
    74: "connected",
    86: "size7",
    98: "sparse",
}
INTRO_SLOTS = sorted(INTRO_TAGS)
SIZE_TAG = {5: "size5", 6: "size6", 7: "size7"}

IDEA_NAMES = {
    "size5": "the 5 by 5 board",
    "size6": "the 6 by 6 board",
    "size7": "the 7 by 7 board",
    "clue2": "a clue of 2 (both neighbours of its cell are forced)",
    "big_clue": "a clue of n + 2 or more (a long sight line)",
    "corner": "a clue in a corner square",
    "full_cross": "a clue that sees its whole row and column (no black needed)",
    "no_touch": "black squares may not touch (the solution needs this rule)",
    "connected": "white squares must form one region (the solution needs this rule)",
    "sparse": "few starting clues (30% or fewer of the cells)",
    "dense": "many starting clues (half or more of the cells)",
}

# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = list(range(9, TOTAL_LEVELS - 1, 9))
BREATHER_SET = set(BREATHERS)
FACTORY = ROOT / "games" / "kuromasu-windows" / "scripts" / "level_factory.gd"
FACTORY_MARKER = "const FIXTURES:Array="

# Original names in the game's tone. Checked for uniqueness against each other.
NAMES = {
    4: [
        "Pale Pane", "Afternoon Frame", "Corner Glass", "Half Shutter",
        "Hallway Light", "Open Ledge", "Sill and Shade", "Dusk Casement",
        "North Pane", "Shutter Pair", "Quiet Ledge", "Narrow Glass",
        "Second Pane", "Frosted Corner", "Lamp Sill", "Glazed Nook",
        "Shadow Casement", "Window Ledge", "Evening Pane", "Little Shutter",
    ],
    5: [
        "Mirror Lane", "Blue Hour Pane", "Quiet Corridor", "Lamp Across Street",
        "Tall Windows", "Staircase Light", "Rain on Glass", "Garden Gate View",
        "Night Shutter", "Morning Sill", "Glass Alley", "Long Sightline",
        "Courtyard Window", "Stone Facade", "Lantern Terrace", "Shuttered Attic",
        "Cobble Lane Window", "Quiet Balcony View", "Harbour Shutter", "Garden Sightline",
        "Skylight Row", "Iron Balustrade", "Stairwell Glass", "Corner Terrace",
        "Old Market Panes", "Shuttered Lane", "Hilltop Glazing", "Twin Casements",
        "Parlour Window", "Chapel Glass",
    ],
    6: [
        "Balcony Count", "Terrace Watch", "Hidden Lounge", "Second Floor",
        "Tiled Balcony", "Porch Lantern", "Study Window", "Market Facade",
        "Hall of Panes", "Slate Roof", "Neighbor Lights", "Carriage House",
        "Seaside Glazing", "Orchard Windows", "Brass Frame", "Attic Light",
        "Tower Room", "Lantern Gallery", "Upper Terrace", "Gable Windows",
        "Arcade Light", "Veranda Count", "Clockhouse Panes", "Harbor Gallery",
        "Rooftop Sightline", "Mezzanine Glass", "Painted Shutters", "Courtyard Count",
        "Garden Pavilion", "Ivy Facade", "Copper Roof Windows", "Ferry House Lights",
        "Bell Tower Glass", "Square Lodge", "Linen House Panes",
    ],
    7: [
        "Grand Hall Windows", "Cathedral Glass", "Long Gallery", "Observatory",
        "Watchtower", "Harbor Lights", "Panorama", "Lighthouse Keep",
        "Glasshouse", "Skylight Court", "Moonlit Facade", "Final Vista",
        "Window Garden", "Crystal Atrium", "Sunroom Panorama", "Glass Tower",
        "High Gallery", "Vaulted Hall", "Winter Garden Glass", "Beacon Window",
        "Dome Lights", "Parade Facade", "Mirror Hall", "Clearview Court",
        "Northern Vista",
    ],
}

DIRS = ((1, 0), (-1, 0), (0, 1), (0, -1))


class Candidate(NamedTuple):
    n: int
    clues: dict
    mask: int
    tags: frozenset
    score: int
    name: str  # set for the existing boards only; "" for generated ones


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


def white_connected(n, black):
    """black: list of bools. True when the white squares form one region."""
    whites = [p for p in range(n * n) if not black[p]]
    if not whites:
        return False
    seen = {whites[0]}
    stack = [whites[0]]
    while stack:
        p = stack.pop()
        for q in neighbors(p, n):
            if not black[q] and q not in seen:
                seen.add(q)
                stack.append(q)
    return len(seen) == len(whites)


def sight_count(n, black, p):
    r, c = divmod(p, n)
    count = 1
    for dr, dc in DIRS:
        rr, cc = r + dr, c + dc
        while 0 <= rr < n and 0 <= cc < n and not black[rr * n + cc]:
            count += 1
            rr += dr
            cc += dc
    return count


def valid_solution(n, clues, black):
    """Independent check of one black/white layout against the full rules."""
    for p in range(n * n):
        if black[p] and any(black[q] for q in neighbors(p, n)):
            return False
    if not white_connected(n, black):
        return False
    for p, value in clues.items():
        if black[p] or sight_count(n, black, p) != value:
            return False
    return True


def _line_bounds(state, n, p, dr, dc):
    """Lowest and highest white count a sight line from p can still reach."""
    r, c = divmod(p, n)
    low = high = 0
    open_low = True
    r += dr
    c += dc
    while 0 <= r < n and 0 <= c < n:
        s = state[r * n + c]
        if s == 1:
            break
        high += 1
        if s == 2:
            if open_low:
                low += 1
        else:
            open_low = False
        r += dr
        c += dc
    return low, high


def _clue_possible(state, n, clue_map, p):
    low = high = 1
    for dr, dc in DIRS:
        a, b = _line_bounds(state, n, p, dr, dc)
        low += a
        high += b
    return low <= clue_map[p] <= high


def count_solutions(n, clue_map, limit=2, touch=True, connect=True):
    """Exhaustive count of solutions, stopping once `limit` are found.

    state: 0 undecided, 1 black, 2 white. touch=False drops the no-black-neighbour rule
    and connect=False drops the white-connectivity rule (used to tag ideas only).
    Returns (solutions, search_nodes), solutions as lists of 1/2 entries.
    """
    total = n * n
    state = [0] * total
    for p in clue_map:
        state[p] = 2
    lines = {
        p: [q for q in clue_map if q // n == p // n or q % n == p % n]
        for p in range(total)
    }
    found = []
    nodes = [0]

    def place(i):
        if len(found) >= limit:
            return
        nodes[0] += 1
        while i < total and state[i] != 0:
            i += 1
        if i == total:
            black = [s == 1 for s in state]
            if not connect or white_connected(n, black):
                found.append(state[:])
            return
        for value in (2, 1):
            if value == 1 and touch and any(state[q] == 1 for q in neighbors(i, n)):
                continue
            state[i] = value
            if all(_clue_possible(state, n, clue_map, q) for q in lines[i]):
                place(i + 1)
            state[i] = 0
            if len(found) >= limit:
                return

    if all(_clue_possible(state, n, clue_map, q) for q in clue_map):
        place(0)
    return found, nodes[0]


def random_black(n, rng):
    low, high = BLACK_DENSITY[n]
    total = n * n
    for _ in range(5000):
        black = [False] * total
        target = round(total * rng.uniform(low, high))
        order = list(range(total))
        rng.shuffle(order)
        placed = 0
        for p in order:
            if placed >= target:
                break
            if any(black[q] for q in neighbors(p, n)):
                continue
            black[p] = True
            if white_connected(n, black):
                placed += 1
            else:
                black[p] = False
        if placed >= target - 1:
            return black
    raise RuntimeError("no black layout for side %d" % n)


def build_level(n, seed, density):
    """Random layout, then drop clues in random order while the board stays unique."""
    rng = random.Random(seed)
    total = n * n
    for _ in range(200):
        black = random_black(n, rng)
        whites = [p for p in range(total) if not black[p]]
        full = {p: sight_count(n, black, p) for p in whites}
        target = round(len(whites) * rng.uniform(*density))
        order = whites[:]
        rng.shuffle(order)
        clues = dict(full)
        for p in order:
            if len(clues) <= target:
                break
            trial = dict(clues)
            del trial[p]
            if len(count_solutions(n, trial, 2)[0]) == 1:
                clues = trial
        if len(clues) < 3:
            continue
        found, nodes = count_solutions(n, clues, 2)
        truth = [2 if not black[p] else 1 for p in range(total)]
        if len(found) == 1 and found[0] == truth:
            return clues, black, nodes
    raise RuntimeError("could not build a unique %dx%d board (seed %d)" % (n, n, seed))


def canonical(n, clues):
    """Smallest clue layout over the 8 square symmetries (rotations, reflections)."""
    best = None
    for transform in range(8):
        pairs = []
        for p, value in clues.items():
            r, c = divmod(p, n)
            if transform & 4:
                r, c = c, r
            if transform & 1:
                c = n - 1 - c
            if transform & 2:
                r = n - 1 - r
            pairs.append((r * n + c, value))
        key = tuple(sorted(pairs))
        if best is None or key < best:
            best = key
    return (n, best)


def mask_of(black):
    return sum(1 << p for p, is_black in enumerate(black) if is_black)


def difficulty(n, clue_list):
    """Solver effort: legal partial placements in a row-major backtracking search.

    Cells 0..n*n-1 are filled in order. Clue cells are fixed white. An open cell is
    tried white, then black; black is refused next to a black square, and a placement
    counts when every clue sharing its row or column can still reach its count. The
    whole tree is searched (no early stop). games/kuromasu-windows/tests/
    test_breathers.gd counts the same placements.
    """
    total = n * n
    clue_map = {p: v for p, v in clue_list}
    state = [0] * total
    for p in clue_map:
        state[p] = 2
    lines = {
        p: [q for q in clue_map if q // n == p // n or q % n == p % n]
        for p in range(total)
    }
    nodes = [0]

    def place(i):
        while i < total and state[i] != 0:
            i += 1
        if i == total:
            return
        for value in (2, 1):
            if value == 1 and any(state[q] == 1 for q in neighbors(i, n)):
                continue
            state[i] = value
            if all(_clue_possible(state, n, clue_map, q) for q in lines[i]):
                nodes[0] += 1
                place(i + 1)
            state[i] = 0

    if all(_clue_possible(state, n, clue_map, q) for q in clue_map):
        place(0)
    return nodes[0]


def ideas(n, clues):
    """Idea tags of a board (mirrors scripts/level_plan.gd ideas_in)."""
    tags = set()
    if n in SIZE_TAG:
        tags.add(SIZE_TAG[n])
    last = n - 1
    for p, value in clues.items():
        r, c = divmod(p, n)
        if value == 2:
            tags.add("clue2")
        if value >= n + 2:
            tags.add("big_clue")
        if r in (0, last) and c in (0, last):
            tags.add("corner")
        if value == 2 * n - 1:
            tags.add("full_cross")
    if len(count_solutions(n, clues, 2, touch=False)[0]) != 1:
        tags.add("no_touch")
    if len(count_solutions(n, clues, 2, connect=False)[0]) != 1:
        tags.add("connected")
    fraction = len(clues) / (n * n)
    if fraction <= SPARSE_MAX:
        tags.add("sparse")
    if fraction >= DENSE_MIN:
        tags.add("dense")
    return frozenset(tags)


def make_pool(n, how_many, seen_keys, base_seed):
    """Unique generated boards for one side. Density varies across the window."""
    lo, hi = CLUE_DENSITY[n]
    rng = random.Random(base_seed)
    out = []
    for k in range(how_many):
        density = rng.uniform(hi, lo)
        seed = base_seed + (k + 1) * 7919
        clues, black, _ = build_level(n, seed, (density, density))
        key = canonical(n, clues)
        if key in seen_keys:
            continue
        seen_keys.add(key)
        clue_list = sorted(clues.items())
        out.append(Candidate(n, clues, mask_of(black), ideas(n, clues),
                             difficulty(n, clue_list), ""))
    return out


def existing_candidates(seen_keys):
    out = []
    for name, clue_list, mask in EXISTING:
        n = 4
        clues = {p: v for p, v in clue_list}
        black = [bool((mask >> p) & 1) for p in range(n * n)]
        found, _ = count_solutions(n, clues, 2)
        truth = [1 if b else 2 for b in black]
        if len(found) != 1 or found[0] != truth or not valid_solution(n, clues, black):
            raise SystemExit("existing board %r is not uniquely solved by its mask" % name)
        key = canonical(n, clues)
        if key in seen_keys:
            raise SystemExit("existing board %r duplicates another" % name)
        seen_keys.add(key)
        out.append(Candidate(n, clues, mask, ideas(n, clues),
                             difficulty(n, sorted(clues.items())), name))
    return out


def slot_sides():
    sides = []
    for n in (4, 5, 6, 7):
        sides += [n] * BAND[n]
    assert len(sides) == TOTAL_LEVELS, "bands must cover every board"
    return sides


def schedule(pools):
    """Place one candidate per slot. Returns the chosen candidates in board order."""
    sides = slot_sides()
    starts = {}
    for slot, n in enumerate(sides, start=1):
        starts.setdefault(n, slot)
    for n in (5, 6, 7):
        assert INTRO_TAGS.get(starts[n]) == SIZE_TAG[n], "size %d must be introduced on its first board" % n
    assert set(INTRO_TAGS.values()) == set(IDEA_NAMES), "every idea has exactly one intro slot"

    remaining = {n: list(pools[n]) for n in pools}
    seen = set()
    rng = random.Random(SEED + 17)
    chosen = []
    prev_breather_score = None
    floor = None  # board 1's effort: no later board may be easier (board 1 stays among the 3 easiest)
    recent_tag, recent_slot = None, 0  # the idea most recently introduced, and where
    breather_set = set(BREATHERS)

    for slot in range(1, TOTAL_LEVELS + 1):
        n = sides[slot - 1]
        pool = remaining[n]
        fresh_tag = INTRO_TAGS.get(slot)
        if fresh_tag is not None:
            recent_tag, recent_slot = fresh_tag, slot

        if slot == 1:
            eligible = [i for i, c in enumerate(pool) if not c.tags]
        elif fresh_tag is not None:
            eligible = [i for i, c in enumerate(pool) if c.tags - seen == {fresh_tag}]
        else:
            eligible = [i for i, c in enumerate(pool) if not (c.tags - seen)]

        if floor is not None:
            eligible = [i for i in eligible if pool[i].score >= floor]
        # Test: the two boards after an introduction reuse that idea when a board allows it.
        if recent_tag is not None and slot - recent_slot in (1, 2) and slot not in BREATHER_SET:
            reuse = [i for i in eligible if recent_tag in pool[i].tags]
            if reuse:
                eligible = reuse
        if (slot - 1) in breather_set:
            eligible = [i for i in eligible if pool[i].score > prev_breather_score]
        if not eligible:
            raise SystemExit("no board fits slot %d (side %d, intro %s)" % (slot, n, fresh_tag))

        if slot == 1 or slot in breather_set:
            pick = min(eligible, key=lambda i: (pool[i].score, i))
            prev_breather_score = pool[pick].score
        else:
            pick = rng.choice(eligible)

        candidate = pool.pop(pick)
        if slot == 1:
            floor = candidate.score
        seen |= candidate.tags
        chosen.append(candidate)
    return chosen


def spike_scores(scores):
    """Ramp spikes (QA checklist L4): (index, excess) for each board whose score is above
    max(1.25 * next, next + 1), where next is the largest of the five boards after it."""
    spikes = []
    for i in range(len(scores) - 5):
        next_max = max(scores[i + 1:i + 6])
        limit = max(1.25 * next_max, next_max + 1)
        if scores[i] > limit:
            spikes.append((i, scores[i] - limit))
    return spikes


def order_valid(order):
    """The idea schedule and breather rules of check_plan and check_breathers, applied to
    candidates in a proposed order (the scores and tags do not depend on position)."""
    tags = [c.tags for c in order]
    scores = [c.score for c in order]
    sides = [c.n for c in order]
    if len(tags[0]) != min(len(t) for t in tags) or scores[0] > sorted(scores)[2]:
        return False
    seen = set()
    intro = []
    for index, t in enumerate(tags, start=1):
        fresh = t - seen
        if len(fresh) > 1:
            return False
        if fresh:
            intro.append(index)
            # Test step (DESIGN.md Level plan): the new idea is used on the next board, or on
            # the one after when the next board is a breather.
            follow = index + 2 if (index + 1) in BREATHER_SET else index + 1
            if follow <= len(tags) and next(iter(fresh)) not in tags[follow - 1]:
                return False
        seen |= t
    gaps = [b - a for a, b in zip(intro, intro[1:])]
    if not gaps or max(gaps) > MAX_GAP or intro[-1] < TOTAL_LEVELS - MAX_GAP:
        return False
    for p in BREATHERS:
        b = p - 1
        if b + 1 >= len(order) or sides[b + 1] != sides[b]:
            return False
        first = b
        while first > 0 and sides[first - 1] == sides[b] and b - first < 4:
            first -= 1
        before = scores[first:b]
        if not before or scores[b] * len(before) >= sum(before) or scores[b] >= scores[b + 1]:
            return False
    return True


def smooth_ramp(order, spare, replace_chance, steps=300000):
    """Make the ramp hold (QA checklist L4) without changing any size or idea schedule.

    A seeded annealing search over valid orders. A move swaps or moves two boards inside one
    size band. Replacement swaps a board for an unused candidate of the same size and exactly
    the same idea tags, so the idea schedule is unchanged. A proposal is taken only when
    order_valid still holds; cost counts spikes heavily and their excess lightly.
    replace_chance is 0 for a pure reorder; the caller allows replacement only when needed.
    Returns (order, spare).
    """
    rng = random.Random(SEED + 29)

    original = {id(c) for c in order}

    def cost(seq):
        spikes = spike_scores([c.score for c in seq])
        replaced = sum(1 for c in seq if id(c) not in original)
        return 100.0 * len(spikes) + sum(excess for _, excess in spikes) / 10.0 + 60.0 * replaced

    order = list(order)
    spare = list(spare)
    current = cost(order)
    start_temp, end_temp = 30.0, 0.5
    for step in range(steps):
        if current == 0:
            break
        temp = start_temp * (end_temp / start_temp) ** (step / steps)
        i = rng.randrange(len(order))
        trial_spare = spare
        if rng.random() < replace_chance:
            options = [q for q in spare if q.n == order[i].n and q.tags == order[i].tags and not q.name]
            if not options or order[i].name:
                continue
            q = rng.choice(options)
            trial = list(order)
            trial[i] = q
            trial_spare = [c for c in spare if c is not q] + [order[i]]
        else:
            j = rng.randrange(len(order))
            if j == i or order[j].n != order[i].n:
                continue
            trial = list(order)
            if rng.random() < 0.5:
                trial[i], trial[j] = trial[j], trial[i]
            else:
                trial.insert(j, trial.pop(i))
        if not order_valid(trial):
            continue
        trial_cost = cost(trial)
        delta = trial_cost - current
        if delta <= 0 or rng.random() < math.exp(-delta / temp):
            order, spare, current = trial, trial_spare, trial_cost
    return order, spare


def check_ramp(scores):
    """No ramp spike (QA checklist L4): no board is much harder than the next five."""
    spikes = spike_scores(scores)
    assert not spikes, "ramp spikes at boards %s" % [i + 1 for i, _ in spikes]
    return spikes


def gd_entries(chosen):
    """Name and order the chosen boards for the factory file."""
    counters = {4: 0, 5: 0, 6: 0, 7: 0}
    taken = set()
    entries = []
    for c in chosen:
        if c.name:
            name = c.name
        else:
            name = NAMES[c.n][counters[c.n]]
            counters[c.n] += 1
        if name in taken:
            raise SystemExit("duplicate level name %r" % name)
        taken.add(name)
        entry = {"name": name, "clues": [[p, v] for p, v in sorted(c.clues.items())],
                 "solution": c.mask}
        if not c.name:
            entry["size"] = c.n
        entries.append(entry)
    return entries


def side_of(entry):
    return int(entry.get("size", 4))


def parse_fixtures(text):
    start = text.index(FACTORY_MARKER) + len(FACTORY_MARKER)
    entries, _ = json.JSONDecoder().raw_decode(text, start)
    for entry in entries:
        entry["clues"] = sorted([p, v] for p, v in entry["clues"])
    return entries


def verify_entry(entry):
    n = side_of(entry)
    clues = {p: v for p, v in entry["clues"]}
    black = [bool((entry["solution"] >> p) & 1) for p in range(n * n)]
    found, _ = count_solutions(n, clues, 3)
    truth = [1 if b else 2 for b in black]
    return len(found) == 1 and found[0] == truth and valid_solution(n, clues, black)


def check_plan(entries):
    """The idea schedule (QA checklist L5, G6), recomputed from the board data."""
    tags = [ideas(side_of(e), {p: v for p, v in e["clues"]}) for e in entries]
    fewest = min(len(t) for t in tags)
    assert len(tags[0]) == fewest, "board 1 must have the fewest ideas"
    seen = set()
    intro = {}
    for index, t in enumerate(tags, start=1):
        fresh = t - seen
        assert len(fresh) <= 1, "board %d adds more than one idea: %s" % (index, sorted(fresh))
        if fresh:
            intro[index] = next(iter(fresh))
        seen |= t
    boards = sorted(intro)
    gaps = [b - a for a, b in zip(boards, boards[1:])]
    assert max(gaps) <= MAX_GAP, "gap of %d boards between new ideas" % max(gaps)
    assert boards[-1] >= TOTAL_LEVELS - MAX_GAP, "last new idea too early (board %d)" % boards[-1]
    assert set(seen) <= set(IDEA_NAMES), "every idea needs a name"
    return intro


def check_breathers(entries):
    """Board 1 is among the 3 easiest. Each breather scores below the mean of up to four
    same-band boards before it and below the board after it."""
    scores = [difficulty(side_of(e), sorted([p, v] for p, v in e["clues"])) for e in entries]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    sides = [side_of(e) for e in entries]
    for p in BREATHERS:
        b = p - 1
        first = b
        while first > 0 and sides[first - 1] == sides[b] and b - first < 4:
            first -= 1
        before = scores[first:b]
        assert b + 1 < len(entries) and sides[b + 1] == sides[b], "breather %d needs a same-band board after it" % p
        assert before and scores[b] * len(before) < sum(before), "no breather at board %d" % p
        assert scores[b] < scores[b + 1], "breather %d is not below board %d" % (p, p + 1)
    return scores


def factory_text(entries):
    body = []
    for e in entries:
        clue_text = "[" + ",".join("[%d,%d]" % (p, v) for p, v in e["clues"]) + "]"
        if "size" in e:
            body.append('\t{"name":"%s","size":%d,"clues":%s,"solution":%d}' % (
                e["name"], e["size"], clue_text, e["solution"]))
        else:
            body.append('\t{"name":"%s","clues":%s,"solution":%d}' % (
                e["name"], clue_text, e["solution"]))
    lines = [
        "extends RefCounted",
        "## Original Kuromasu Windows boards, 4x4 through 7x7, in idea-schedule order. Each",
        "## board's solution was proven the only one by an exhaustive solver in",
        "## tools/levelgen/kuromasu-windows.py; tests re-check every board.",
        "const COUNT:int=%d" % len(entries),
        FACTORY_MARKER + "[",
        ",\n".join(body),
        "]",
        "static func make(index:int)->Dictionary:",
        "    var fixture:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]",
        '    return {"name":fixture["name"],"size":int(fixture.get("size",4)),',
        '        "clues":fixture["clues"].duplicate(true)}',
        "static func reference_solution(index:int)->Array:",
        "    var fixture:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]",
        '    var cells:int=int(fixture.get("size",4))*int(fixture.get("size",4))',
        '    var mask:int=int(fixture["solution"])',
        "    var entries:Array=[]",
        "    for p in range(cells):",
        "        entries.append(1 if (mask & (1<<p))!=0 else 2)",
        "    return entries",
    ]
    return "\n".join(lines) + "\n"


def main():
    started = time.time()
    seen_keys = set()
    pools = {4: [], 5: [], 6: [], 7: []}
    pools[4] += existing_candidates(seen_keys)
    for n in (4, 5, 6, 7):
        pools[n] += make_pool(n, POOL[n], seen_keys, SEED + n * 1000003)
    sys.stderr.write("pools: %s; %.1f s\n" % (
        ", ".join("%dx%d %d" % (n, n, len(pools[n])) for n in pools), time.time() - started))

    chosen = schedule(pools)
    chosen_keys = {canonical(c.n, c.clues) for c in chosen}
    spare = [c for n in (4, 5, 6, 7) for c in pools[n] if canonical(c.n, c.clues) not in chosen_keys]
    chosen, spare = smooth_ramp(chosen, spare, 0.0)
    if spike_scores([c.score for c in chosen]):
        chosen, _ = smooth_ramp(chosen, spare, 0.1)
    entries = gd_entries(chosen)
    for index, e in enumerate(entries, start=1):
        assert verify_entry(e), "board %d failed verification" % index

    intro = check_plan(entries)
    scores = check_breathers(entries)
    check_ramp(scores)
    for index, (e, score) in enumerate(zip(entries, scores), start=1):
        new = intro.get(index, "")
        sys.stderr.write("board %3d  %dx%d  clues %2d  score %8d  %-22s %s\n" % (
            index, side_of(e), side_of(e), len(e["clues"]), score, new, e["name"]))
    sizes = {}
    for e in entries:
        sizes[side_of(e)] = sizes.get(side_of(e), 0) + 1
    sys.stderr.write("levels %d; sizes %s; every level has exactly 1 solution (checked with limit 3); "
                     "idea plan and breathers checked; %.1f s\n" % (
                         len(entries), ", ".join("%dx%d x%d" % (k, k, v) for k, v in sorted(sizes.items())),
                         time.time() - started))
    text = factory_text(entries)
    if "--write" in sys.argv[1:]:
        FACTORY.write_text(text, encoding="utf-8")
        sys.stderr.write("wrote %s\n" % FACTORY)
    else:
        sys.stdout.write(text)
    return 0


def shipped_keys():
    """Canonical keys of every board in the shipped factory file."""
    text = FACTORY.read_text(encoding="utf-8")
    return {canonical(side_of(e), {p: v for p, v in e["clues"]}) for e in parse_fixtures(text)}


def fresh_boards(seed, count):
    """Up to `count` verified boards for new seeds, spread over the four sides.

    Each candidate goes through build_level (unique solution, checked by the solver),
    is skipped when its canonical key matches a shipped board or an earlier fresh
    board, and is re-verified with verify_entry before it is kept.
    Returns (boards, duplicates_skipped, attempts).
    """
    seen = shipped_keys()
    sides = (4, 5, 6, 7)
    wanted = {n: count // len(sides) + (1 if i < count % len(sides) else 0)
              for i, n in enumerate(sides)}
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    shipped_names = {name for group in NAMES.values() for name in group}
    name_pool = [name for name in FRESH_NAMES if name not in shipped_names]
    if len(name_pool) < count:
        raise SystemExit("not enough unused fresh names: need %d, have %d" % (count, len(name_pool)))
    boards = []
    duplicates = 0
    attempts = 0
    for n in sides:
        rng = random.Random(seed + n * 1000003)
        lo, hi = CLUE_DENSITY[n]
        made = 0
        tries = 0
        while made < wanted[n] and tries < 60 * wanted[n] + 60:
            tries += 1
            attempts += 1
            density = rng.uniform(hi, lo)
            clues, black, _ = build_level(n, seed + n * 1000003 + tries * 7919, (density, density))
            key = canonical(n, clues)
            if key in seen:
                duplicates += 1
                continue
            seen.add(key)
            boards.append({"name": name_pool[len(boards)], "size": n,
                           "clues": [[p, v] for p, v in sorted(clues.items())],
                           "solution": mask_of(black)})
            made += 1
    return boards, duplicates, attempts


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Window Seat", "Lattice Sill", "Sun Porch", "Quiet Sash", "Gable Pane",
    "Hall Transom", "Mullion Row", "Leaded Light", "Ivy Window", "Pantry Sash",
    "Oriel Corner", "Balcony Pane", "Dormer Sill", "Garret Light", "Bay Casement",
    "Ribbed Glass", "Lamp Window", "Hayloft Pane", "Crooked Sash", "Ledge Window",
    "Cottage Pane", "Tiled Sill", "Kitchen Sash", "Quiet Oriel", "Morning Pane",
    "Dove Window", "Greenhouse Pane", "Tallow Sash", "Hushed Window", "Wicker Sill",
    "Street Oriel", "Harbour Sash", "Cellar Glass", "Rainy Pane", "Snug Transom",
    "Wood Casement", "Lantern Sash", "Muntin Row", "Frosted Sill", "Tower Window",
    "Vestry Pane", "Solar Glass", "Brick Sash", "Marsh Pane", "Starlit Sash",
    "Bell Window", "Chapel Sill", "Meadow Glass", "Hillside Sash", "Ferry Window",
    "Orchard Pane", "Pebble Sill", "Terrace Sash", "Shingle Pane", "Foxglove Sill",
    "Juniper Glass", "Parchment Sash", "Morning Oriel", "Canal Window", "Limewash Sill",
    "Smoked Pane", "Copper Sash", "Sundial Sill", "Harbor Oriel", "Fern Transom",
    "Shutter Lane",
]


def fresh_main(argv):
    started = time.time()
    parser = argparse.ArgumentParser(prog="kuromasu-windows.py --fresh")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=20)
    parser.add_argument("--out", type=Path, default=None)
    args = parser.parse_args(argv)
    if args.count < 1:
        raise SystemExit("--count must be at least 1")
    if args.out is not None:
        target = args.out.resolve()
        if (ROOT / "games").resolve() in target.parents or target.parent == (ROOT / "games").resolve():
            raise SystemExit("--out must not point inside games/")

    boards, duplicates, attempts = fresh_boards(args.fresh, args.count)
    made = len(boards)
    verified_boards = [b for b in boards if verify_entry(b)]
    verified = len(verified_boards)
    shipped_duplicates = sum(
        1 for b in verified_boards
        if canonical(side_of(b), {p: v for p, v in b["clues"]}) in shipped_keys())
    sys.stderr.write("fresh seed %d: %d attempts, %d shipped or repeated layouts skipped\n"
                     % (args.fresh, attempts, duplicates))
    if args.out is not None:
        args.out.write_text(json.dumps(verified_boards, indent=1) + "\n", encoding="utf-8")
        sys.stderr.write("wrote %s\n" % args.out)
    seconds = time.time() - started
    print("FRESH kuromasu-windows seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f" % (
        args.fresh, made, verified, shipped_duplicates, seconds))
    return 0 if made == verified == args.count and shipped_duplicates == 0 else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv[1:]:
        sys.exit(fresh_main(sys.argv[1:]))
    sys.exit(main())
