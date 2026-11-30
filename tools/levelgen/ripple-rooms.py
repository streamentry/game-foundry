#!/usr/bin/env python3
"""Generate and verify the 100 fixed Ripple Rooms boards (stdlib only, deterministic).

Puzzle model (matches games/ripple-rooms/scripts/rules.gd):
  - 4x4 grid, cells indexed row-major 0..15.
  - Irregular rooms: 4..8 rooms, each a connected set of 2..4 cells, partitioning the grid.
  - Each room holds 1..its size exactly once.
  - Ripple: two equal digits k in the same row or column need |distance| > k.
  - givens: [cell, digit] pairs that are part of the puzzle.

Board plan (DESIGN.md § Level plan, QA L5 and G6):
  - Board 1 is the core: rooms of 2 and 3 squares (6 rooms), 6 to 8 givens, no idea tags.
    Rooms of 2 only cannot satisfy the ripple rule on 4x4, so the core needs size-3 rooms.
  - Nine ideas. The first, a room of four squares, arrives on board 2. The rest come every 11 to
    12 boards, the last on board 91.
    Every introduced idea is present on the next two boards, then mixed with earlier ideas.
  - Breathers at 9, 18, ..., 99: the easiest candidate of their pool.
  - Other boards rise gently in solver effort inside each breather cycle.
  - Ideas are computed from the board data by tags_of(), mirrored in
    games/ripple-rooms/scripts/level_plan.gd. Keep the two in step.

Difficulty is solver effort from `difficulty()`: the number of legal partial placements a
row-major backtracking search makes over the whole board (no early stop).

Usage (from the worktree root):
  python3 tools/levelgen/ripple-rooms.py > /dev/null          # verify and report only
  python3 tools/levelgen/ripple-rooms.py --write              # write level_data.gd and COUNT
  python3 tools/levelgen/ripple-rooms.py --fresh SEED [--count N] [--out PATH]
      # L8: N new verified boards (default 20) that are not shipped boards; writes nothing
      # under games/. Prints one final FRESH line. Exit 0 only when made == verified == N.
"""
import json
import math
import random
import re
import sys
import time
from pathlib import Path

N = 4
CELLS = N * N
TOTAL_LEVELS = 100
SEED = 20261202
MAX_GAP = 12
ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "games" / "ripple-rooms"
FACTORY = GAME / "scripts" / "level_factory.gd"
LEVEL_DATA = GAME / "scripts" / "level_data.gd"
CORNERS = (0, 3, 12, 15)

# 1-based breather boards (QA checklist L6): 9, 18, ..., 99.
BREATHERS = list(range(9, TOTAL_LEVELS, 9))
# Idea schedule: board -> idea introduced there. Gaps are 11 to 12 boards after board 12, and the
# last idea is within the last 12 boards (91 of 100).
INTRO = [
    (2, "room4"),
    (12, "clue4"),
    (23, "double4"),
    (34, "sparse"),
    (45, "few_rooms"),
    (56, "very_sparse"),
    (67, "triple4"),
    (79, "no_givens"),
    (91, "corner"),
]
INTRO_AT = dict(INTRO)

NAMES = [
    "Lamp Lane", "Clover Field", "Gull Terrace", "Pine Hollow", "Wren Cove",
    "Marigold Lane", "Pebble Row", "Honey Cellar", "Bell Tower", "Copper Weir",
    "Salt Marsh", "Harbor Light", "Tallow Yard", "Brass Pier", "Foxglove Walk",
    "Heron Pond", "Bramble Bend", "Reed Bank", "Thistle Path", "Sparrow Hill",
    "Milk Churn", "Bracken Hill", "Moss Garden", "Linen Room", "Ripple Meadow",
    "Willow Court", "Maple Lane", "Old Mill", "Cedar Yard", "Fern Gate",
    "Lilac Gardens", "Quiet Wharf", "Stone Stairs", "Lantern Row", "Quarry Edge",
    "Still Water", "Juniper Shelf", "Ember Court", "Tide in Numbers", "Dove Cottage",
    "Hazel Wood", "Orchid House", "Lichen Wall", "Plum Terrace", "Mossy Steps",
    "After the Rain", "Cinder Hall", "The Orchard", "Silver Brook", "Tern Island",
    "Cobble Square", "Ivy Corner", "Attic Rooms", "Kettle House", "Hearth Step",
    "Pearl Orchard", "Quiet Rooms", "Cloud Meadow", "Round House", "Puddle Lane",
    "Glass Quay", "Shell Bank", "Dusk Ferry", "Otter Bend", "Beacon Croft",
    "Larch Stile", "Chalk Hollow", "Wicker Gate", "Ashen Field", "Tin Roof Lane",
    "Amber Steps", "Sedge Pond", "Hollyhock Row", "Driftwood Cove", "Iron Bridge Road",
    "Meadow Gate", "Nettle Corner", "Rowan Yard", "Lark Rise", "Gorse Hill",
    "Teasel Court", "Bluebell Wood", "Cider House", "Wagtail Mill", "Kestrel Field",
    "Anchor Quay", "Lamplight Terrace", "Holly Bank", "Thatch Cottage", "Owl Hollow",
    "Juniper Bend", "Starling Way", "Fennel Gardens", "Mallow Steps", "Plover Marsh",
    "Nutmeg Row", "Oakum Wharf", "Sorrel Lane", "Heather Close", "Quince Garden",
]


def neighbors(p):
    r, c = divmod(p, N)
    out = []
    if r > 0:
        out.append(p - N)
    if r < N - 1:
        out.append(p + N)
    if c > 0:
        out.append(p - 1)
    if c < N - 1:
        out.append(p + 1)
    return out


def room_map(rooms):
    out = [-1] * CELLS
    for i, room in enumerate(rooms):
        for p in room:
            out[p] = i
    return out


def ripple_conflict(p, q, v):
    pr, pc = divmod(p, N)
    qr, qc = divmod(q, N)
    if pr == qr:
        return abs(pc - qc) <= v
    if pc == qc:
        return abs(pr - qr) <= v
    return False


def connected(room):
    members = set(room)
    seen = {room[0]}
    stack = [room[0]]
    while stack:
        here = stack.pop()
        for nxt in neighbors(here):
            if nxt in members and nxt not in seen:
                seen.add(nxt)
                stack.append(nxt)
    return len(seen) == len(members)


def valid_rooms(rooms):
    if not 4 <= len(rooms) <= 8:
        return False
    flat = sorted(p for room in rooms for p in room)
    if flat != list(range(CELLS)):
        return False
    return all(2 <= len(room) <= 4 and connected(room) for room in rooms)


def local_ok(mp, entries, p, ripple=True):
    v = entries[p]
    for q in range(CELLS):
        if q == p or entries[q] == 0:
            continue
        if entries[q] == v and (mp[q] == mp[p] or (ripple and ripple_conflict(p, q, v))):
            return False
    return True


COUNT_BUDGET = 2000
SOLUTION_BUDGET = 2000


def _solve(rooms, givens, ripple, limit, rng=None, budget=COUNT_BUDGET):
    """Forward-checking search over digit bitmasks (bit v set = digit v still possible).

    Counts complete fillings, stopping once `limit` are found. A fresh cell with the fewest
    options is filled first. With rng, digit order is shuffled and the first filling is kept.
    Returns (count, first_filling_or_None). Once the step budget runs out the count is set to
    `limit`, so the caller treats the board as not unique and keeps or rejects it.
    """
    mp = room_map(rooms)
    dom = []
    for p in range(CELLS):
        size = len(rooms[mp[p]])
        if p in givens:
            v = int(givens[p])
            dom.append((1 << v) if 1 <= v <= size else 0)
        else:
            dom.append(sum(1 << v for v in range(1, size + 1)))
    result = {"count": 0, "filling": None}
    steps = [budget]

    def rec(domains, assigned):
        steps[0] -= 1
        if steps[0] < 0:
            result["count"] = limit
            return
        best, best_n = -1, 99
        for p in range(CELLS):
            if assigned[p]:
                continue
            n = bin(domains[p]).count("1")
            if n == 0:
                return
            if n < best_n:
                best, best_n = p, n
        if best < 0:
            result["count"] += 1
            if result["filling"] is None:
                result["filling"] = [domains[p].bit_length() - 1 for p in range(CELLS)]
            return
        p = best
        values = [v for v in range(1, 5) if domains[p] >> v & 1]
        if rng is not None:
            rng.shuffle(values)
        for v in values:
            nxt = list(domains)
            na = list(assigned)
            na[p] = True
            nxt[p] = 1 << v
            ok = True
            for q in range(CELLS):
                if q == p or na[q]:
                    continue
                if mp[q] == mp[p] or (ripple and ripple_conflict(p, q, v)):
                    nxt[q] &= ~(1 << v)
                    if nxt[q] == 0:
                        ok = False
                        break
            if ok:
                rec(nxt, na)
            if result["count"] >= limit:
                return

    rec(dom, [False] * CELLS)
    return result["count"], result["filling"]


def count_fillings(rooms, givens, limit=2, ripple=True):
    """Exhaustive count of complete legal fillings, stopping once `limit` are found."""
    return _solve(rooms, givens, ripple, limit)[0]


def random_solution(rooms, rng):
    """One random legal filling, or None when the layout has none within the budget."""
    count, filling = _solve(rooms, {}, True, 1, rng=rng, budget=SOLUTION_BUDGET)
    return filling if count >= 1 else None


def sample_rooms(rng, sizes, weights):
    for _ in range(20000):
        unassigned = set(range(CELLS))
        rooms = []
        ok = True
        while unassigned:
            start = rng.choice(sorted(unassigned))
            size = rng.choices(sizes, weights)[0]
            room = [start]
            unassigned.discard(start)
            while len(room) < size:
                frontier = sorted({nxt for here in room for nxt in neighbors(here)
                                   if nxt in unassigned})
                if not frontier:
                    break
                nxt = rng.choice(frontier)
                room.append(nxt)
                unassigned.discard(nxt)
            if len(room) < 2:
                ok = False
                break
            rooms.append(room)
        if ok and valid_rooms(rooms):
            return rooms
    raise RuntimeError("could not sample a room layout")


# ---- idea tags (mirror of scripts/level_plan.gd ideas_in) ----------------------------

def room_tags(rooms):
    tags = set()
    fours = 0
    for room in rooms:
        if len(room) == 4:
            tags.add("room4")
            fours += 1
    if fours >= 2:
        tags.add("double4")
    if len(rooms) <= 5:
        tags.add("few_rooms")
    if fours >= 3:
        tags.add("triple4")
    return tags


def tags_of(rooms, givens):
    """Idea tags of one board. givens is a dict cell -> digit."""
    tags = room_tags(rooms)
    if any(v == 4 for v in givens.values()):
        tags.add("clue4")
    if any(p in CORNERS for p in givens):
        tags.add("corner")
    if not givens:
        tags.add("no_givens")
    if len(givens) <= 5:
        tags.add("sparse")
    if len(givens) <= 3:
        tags.add("very_sparse")
    return tags


def allowed_at(k):
    return {tag for board, tag in INTRO if board <= k}


def required_at(k):
    """The idea introduced on board k, and on the next two boards (test)."""
    req = set()
    for board, tag in INTRO:
        if board <= k <= board + 2:
            req.add(tag)
    return req


def size_plan(allowed, required):
    # Rooms of 2 only cannot satisfy the ripple rule on 4x4, so the core mixes sizes 2 and 3.
    if "room4" in allowed:
        sizes, weights = [2, 3, 4], [0.3, 0.35, 0.35]
    else:
        sizes, weights = [2, 3], [0.3, 0.7]
    if "few_rooms" in required:
        sizes, weights = [2, 3, 4], [0.02, 0.28, 0.70]
    elif "triple4" in required:
        sizes, weights = [2, 3, 4], [0.15, 0.15, 0.7]
    elif "double4" in required:
        sizes, weights = [2, 3, 4], [0.1, 0.3, 0.6]
    return sizes, weights


def givens_choices(allowed, required):
    if "no_givens" in required:
        return [0]
    if "very_sparse" in required:
        return [2, 3]
    if "sparse" in required:
        return [4, 5]
    if "very_sparse" in allowed:
        return [2, 3, 3, 4]
    if "sparse" in allowed:
        return [4, 5, 5]
    return [6, 7, 8]


def reduce_givens(rng, rooms, solution, target, allowed):
    """Drop givens while the board stays unique. Clues that an idea not yet introduced would
    show (a corner given, a digit 4 without the clue4 idea) are dropped first."""
    givens = {p: solution[p] for p in range(CELLS)}
    order = list(range(CELLS))
    rng.shuffle(order)
    forbidden = [p for p in order
                 if (p in CORNERS and "corner" not in allowed)
                 or (solution[p] == 4 and "clue4" not in allowed)]
    for p in forbidden:
        trial = dict(givens)
        del trial[p]
        if count_fillings(rooms, trial, 2) == 1:
            givens = trial
    for p in order:
        if len(givens) <= target:
            break
        if p not in givens:
            continue
        trial = dict(givens)
        del trial[p]
        if count_fillings(rooms, trial, 2) == 1:
            givens = trial
    return givens


# ---- difficulty and breathers --------------------------------------------------------

DIFFICULTY_CAP = 5000


def difficulty(entry):
    """Solver effort: legal partial placements in a row-major backtracking search, capped at
    DIFFICULTY_CAP so that boards with few clues stay cheap to score.

    Cells are filled 0..15 in order; digit v is tried from 1 up to the size of the cell's
    room. A digit is legal when no earlier cell in the same room holds it, no earlier cell
    in the same row or column breaks the ripple rule, and it matches a given on its cell.
    Every legal placement counts one node. The search stops once DIFFICULTY_CAP nodes are
    counted. games/ripple-rooms/tests/test_breathers.gd counts the same nodes with the same cap.
    """
    room_of = [-1] * CELLS
    size_of = [0] * CELLS
    for ri, room in enumerate(entry["rooms"]):
        for p in room:
            room_of[int(p)] = ri
            size_of[int(p)] = len(room)
    givens = {int(p): int(v) for p, v in entry["givens"]}
    grid = [0] * CELLS
    nodes = 0

    def clash(i, v):
        for q in range(i):
            if grid[q] == v and (room_of[q] == room_of[i] or ripple_conflict(q, i, v)):
                return True
        return False

    def place(i):
        nonlocal nodes
        if i == CELLS or nodes >= DIFFICULTY_CAP:
            return
        for v in range(1, size_of[i] + 1):
            if clash(i, v):
                continue
            if i in givens and givens[i] != v:
                continue
            grid[i] = v
            nodes += 1
            place(i + 1)
            grid[i] = 0
            if nodes >= DIFFICULTY_CAP:
                return

    place(0)
    return min(nodes, DIFFICULTY_CAP)


def check_breathers(entries):
    """Board 1 is among the three easiest; each breather is below the mean of the four
    boards before it and below the board after it."""
    scores = [difficulty(e) for e in entries]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        before = sum(scores[b - 4:b]) / 4
        assert scores[b] < before and scores[b] < scores[b + 1], "no breather at board %d" % p
    return scores


# ---- symmetry and verification -------------------------------------------------------

def _transform(p, swap, flip_r, flip_c):
    r, c = divmod(p, N)
    if swap:
        r, c = c, r
    if flip_r:
        r = N - 1 - r
    if flip_c:
        c = N - 1 - c
    return r * N + c


SYMMETRIES = [(s, fr, fc) for s in (False, True) for fr in (False, True) for fc in (False, True)]


def canonical(rooms, givens):
    best = None
    for swap, fr, fc in SYMMETRIES:
        key = (
            tuple(sorted(tuple(sorted(_transform(p, swap, fr, fc) for p in room)) for room in rooms)),
            tuple(sorted((_transform(p, swap, fr, fc), v) for p, v in givens.items())),
        )
        if best is None or key < best:
            best = key
    return best


def canonical_rooms(rooms):
    best = None
    for swap, fr, fc in SYMMETRIES:
        key = tuple(sorted(tuple(sorted(_transform(p, swap, fr, fc) for p in room)) for room in rooms))
        if best is None or key < best:
            best = key
    return best


def verify(label, rooms, givens, solution):
    if not valid_rooms(rooms):
        raise AssertionError(label + ": invalid room layout")
    mp = room_map(rooms)
    entries = list(solution)
    for p in range(CELLS):
        if not 1 <= entries[p] <= len(rooms[mp[p]]):
            raise AssertionError(label + ": solution digit outside its room")
        if not local_ok(mp, entries, p):
            raise AssertionError(label + ": solution breaks a rule")
    for p, v in givens.items():
        if solution[p] != v:
            raise AssertionError(label + ": given disagrees with solution")
    found = count_fillings(rooms, givens, 3)
    if found != 1:
        raise AssertionError("%s: %d solutions found, need exactly 1" % (label, found))


def gdscript_entry(level):
    return json.dumps(level, separators=(",", ":"), ensure_ascii=False)


# ---- generation ----------------------------------------------------------------------

def quantile_for(k):
    """Gentle rise inside a breather cycle: positions 1..8 go from 0.2 to 0.8 of the pool."""
    pos = k % 9
    return 0.2 + 0.6 * (pos - 1) / 7


TRIES_PER_BOARD = 400000


def make_pool(rng, k, allowed, required, prev_rooms_key, pool_size, exclude=frozenset()):
    """Up to pool_size distinct scored candidates for slot k, sorted by (score, key). Early slots
    allow few distinct layouts, so the pool may be smaller than asked after TRIES_PER_BOARD tries."""
    pool = []
    seen_keys = set()
    tries = 0
    while len(pool) < pool_size and tries < TRIES_PER_BOARD:
        tries += 1
        sizes, weights = size_plan(allowed, required)
        rooms = sample_rooms(rng, sizes, weights)
        if not room_tags(rooms) <= allowed:
            continue
        if prev_rooms_key is not None and canonical_rooms(rooms) == prev_rooms_key:
            continue
        solution = random_solution(rooms, rng)
        if solution is None:
            continue
        target = rng.choice(givens_choices(allowed, required))
        givens = reduce_givens(rng, rooms, solution, target, allowed)
        tags = tags_of(rooms, givens)
        if not tags <= allowed or not required <= tags:
            continue
        key = canonical(rooms, givens)
        if key in seen_keys or key in exclude:
            continue
        seen_keys.add(key)
        pool.append({"rooms": rooms, "givens": givens, "solution": solution,
                     "key": key, "rooms_key": canonical_rooms(rooms)})
    if not pool:
        raise RuntimeError("board %d: no candidate found in %d tries" % (k, TRIES_PER_BOARD))
    for cand in pool:
        cand["entry"] = {"rooms": cand["rooms"],
                         "givens": [[p, cand["givens"][p]] for p in sorted(cand["givens"])]}
        cand["score"] = difficulty(cand["entry"])
    pool.sort(key=lambda c: (c["score"], c["key"]))
    return pool


def make_board(rng, k, allowed, required, prev_rooms_key, pool_size, floor=-1, exclude=frozenset()):
    """Pick one board for slot k from its candidate pool."""
    pool = make_pool(rng, k, allowed, required, prev_rooms_key, pool_size, exclude)
    # The board after a breather must be harder than the breather (QA L6).
    harder = [c for c in pool if c["score"] > floor]
    if harder:
        pool = harder
    if k == 1 or k in BREATHERS:
        return pool[0]
    return pool[int(round(quantile_for(k) * (len(pool) - 1)))]


# ---- ramp (QA L4) ----------------------------------------------------------------

REPLACE_POOL = 30
REORDER_STEPS = 60000


def ramp_spikes(scores):
    """Ramp spikes (QA checklist L4): (index, excess) for each board whose effort is above
    max(1.25 * next, next + 1), where next is the largest of the five boards after it."""
    spikes = []
    for i in range(len(scores) - 5):
        next_max = max(scores[i + 1:i + 6])
        limit = max(1.25 * next_max, next_max + 1)
        if scores[i] > limit:
            spikes.append((i, scores[i] - limit))
    return spikes


def spike_cost(scores):
    spikes = ramp_spikes(scores)
    return 100.0 * len(spikes) + sum(excess for _, excess in spikes) / 10.0


def order_is_valid(order, scores):
    """The idea schedule (check_plan) and the board 1 and breather rules (check_breathers),
    with the effort of each board in `scores`, aligned with `order`."""
    try:
        check_plan(order)
    except AssertionError:
        return False
    if scores[0] > sorted(scores)[2]:
        return False
    for p in BREATHERS:
        b = p - 1
        before = sum(scores[b - 4:b]) / 4
        if not (scores[b] < before and scores[b] < scores[b + 1]):
            return False
    return True


def ramp_reorder(levels):
    """Seeded annealing over board order: a move swaps or moves two boards, kept only while
    order_is_valid holds. Boards are placed, never changed."""
    rng = random.Random(SEED + 37)
    effort = {id(lv): difficulty({"rooms": lv["rooms"], "givens": lv["givens"]}) for lv in levels}
    order = list(levels)
    current = spike_cost([effort[id(lv)] for lv in order])
    start_temp, end_temp = 30.0, 0.5
    for step in range(REORDER_STEPS):
        if current == 0:
            break
        temp = start_temp * (end_temp / start_temp) ** (step / REORDER_STEPS)
        i, j = rng.randrange(len(order)), rng.randrange(len(order))
        if i == j:
            continue
        trial = list(order)
        if rng.random() < 0.5:
            trial[i], trial[j] = trial[j], trial[i]
        else:
            trial.insert(j, trial.pop(i))
        trial_scores = [effort[id(lv)] for lv in trial]
        if not order_is_valid(trial, trial_scores):
            continue
        trial_cost = spike_cost(trial_scores)
        delta = trial_cost - current
        if delta <= 0 or rng.random() < math.exp(-delta / temp):
            order, current = trial, trial_cost
    return order


def ramp_replace(levels):
    """A spike board that no reorder fixes is swapped for a newly generated, fully verified
    board of the same slot with exactly the same idea tags and a lower effort. A swap is kept
    only when the plan and breathers still hold and the spike cost falls. Returns (levels, slots)."""
    levels = list(levels)
    used = {canonical(lv["rooms"], {int(p): int(v) for p, v in lv["givens"]}) for lv in levels}
    replaced = []
    while True:
        scores = [difficulty({"rooms": lv["rooms"], "givens": lv["givens"]}) for lv in levels]
        if not ramp_spikes(scores):
            break
        best = None
        for index, _ in ramp_spikes(scores):
            k = index + 1
            old_givens = {int(p): int(v) for p, v in levels[index]["givens"]}
            tags = tags_of(levels[index]["rooms"], old_givens)
            pool = make_pool(random.Random(SEED + 1000 * k + 7), k, allowed_at(k), required_at(k),
                             None, REPLACE_POOL, frozenset(used))
            for cand in pool:
                if cand["score"] >= scores[index] or tags_of(cand["rooms"], cand["givens"]) != tags:
                    continue
                new_level = {"rooms": cand["rooms"], "givens": cand["entry"]["givens"],
                             "solution": cand["solution"]}
                trial = list(levels)
                trial[index] = new_level
                trial_scores = list(scores)
                trial_scores[index] = cand["score"]
                if not order_is_valid(trial, trial_scores):
                    continue
                trial_cost = spike_cost(trial_scores)
                if trial_cost >= spike_cost(scores) or (best is not None and trial_cost >= best[0]):
                    continue
                try:
                    verify("slot %d" % k, cand["rooms"], cand["givens"], cand["solution"])
                except AssertionError:
                    continue
                best = (trial_cost, index, new_level, cand, old_givens)
        if best is None:
            break
        _, index, new_level, cand, old_givens = best
        used.discard(canonical(levels[index]["rooms"], old_givens))
        used.add(cand["key"])
        replaced.append(index + 1)
        levels[index] = new_level
    return levels, replaced


def ramp_report(scores):
    spikes = ramp_spikes(scores)
    if spikes:
        raise SystemExit("ramp spikes at boards %s" % [i + 1 for i, _ in spikes])
    return "ramp: no board is a spike against the next five (effort above max(1.25 x, x + 1))"


def build_levels():
    rng = random.Random(SEED)
    levels = []
    used = set()
    prev_rooms_key = None
    prev_score = -1
    for k in range(1, TOTAL_LEVELS + 1):
        allowed = allowed_at(k)
        required = required_at(k)
        if k == 1:
            pool_size = 30
        elif k in BREATHERS:
            pool_size = 20
        else:
            pool_size = 12
        floor = prev_score if (k - 1) in BREATHERS else -1
        cand = make_board(rng, k, allowed, required, prev_rooms_key, pool_size, floor)
        prev_score = cand["score"]
        print("board %d: pool %d, score %d" % (k, pool_size, difficulty(cand["entry"])), file=sys.stderr, flush=True)
        if cand["key"] in used:
            raise AssertionError("board %d repeats an earlier board" % k)
        used.add(cand["key"])
        prev_rooms_key = cand["rooms_key"]
        levels.append({"rooms": cand["rooms"],
                       "givens": [[p, cand["givens"][p]] for p in sorted(cand["givens"])],
                       "solution": cand["solution"]})
    return levels


def check_plan(levels):
    """The idea schedule, one new idea per board, gaps, reuse and breathers. Returns scores."""
    assert len(NAMES) == TOTAL_LEVELS and len(set(NAMES)) == TOTAL_LEVELS, "names must be unique"
    seen = set()
    intro = []
    tags_by_board = []
    for k, lv in enumerate(levels, start=1):
        givens = {int(p): int(v) for p, v in lv["givens"]}
        tags = tags_of(lv["rooms"], givens)
        tags_by_board.append(tags)
        new = tags - seen
        expected = {INTRO_AT[k]} if k in INTRO_AT else set()
        assert new == expected, "board %d adds %s, plan says %s" % (k, sorted(new), sorted(expected))
        if new:
            intro.append((k, next(iter(new))))
        seen |= tags
    counts = [len(t) for t in tags_by_board]
    assert all(counts[0] <= c for c in counts), "board 1 must have the fewest ideas"
    gaps = [intro[0][0] - 1] + [intro[i][0] - intro[i - 1][0] for i in range(1, len(intro))]
    assert max(gaps) <= MAX_GAP, "idea gap above %d" % MAX_GAP
    assert intro[-1][0] >= TOTAL_LEVELS - MAX_GAP, "last idea too early"
    for number, tag in intro:
        for follow in range(number + 1, min(number + 2, TOTAL_LEVELS) + 1):
            assert tag in tags_by_board[follow - 1], "%s not reused on board %d" % (tag, follow)
    return intro


# ---- fresh boards (L8) ---------------------------------------------------------------

FRESH_POOL = 12
FRESH_SLOT = 2   # any slot that is not board 1 or a breather: the mid-pool pick applies

# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Wheelwright Yard", "Rookery Steps", "Kiln Court", "Hayloft Row", "Sundial Walk",
    "Lock Keeper", "Ferry Landing", "Orchard Gate", "Tidal Stair", "Quarry Lane",
    "Pottery Row", "Chapel Green", "Weavers Walk", "Dovecote Yard", "Foundry Steps",
    "Mill Race", "Beech Hollow", "Rush Cottage", "Ashgrove", "Cove Lantern",
    "Lamplighter Way", "Shingle Beach", "Starling Hill", "Fieldstone Wall", "Garden Shed",
    "Sheep Walk", "Pewter Court", "Summer House", "Coal Wharf", "Juniper Walk",
    "Harrow Lane", "Thimble Row", "Parsley Lane", "Willow Ferry", "Marsh Gate",
    "Steeple Close", "Tallow Row", "Haystack Field", "Peat Cottage", "Morning Quay",
    "Clay Pit Lane", "Chimney Row", "Bellflower Court", "Crocus Bank", "Wayside Cottage",
    "Long Acre", "Glebe Field", "Bridle Path", "Cloister Walk", "Cornflower Lane",
    "Stillwater Steps", "Sandpiper Quay", "Lichgate Row", "Orchard Hill", "Barley Yard",
    "Pilgrim Road", "Nightjar Wood", "Greenhouse Row", "Honeysuckle Way", "Gable End",
    "Hop Garden", "Blackberry Lane", "Ferny Brook", "Crow Hill", "Larkspur Court",
    "Mistle Wood", "Foxhollow Steps", "Kingfisher Quay", "Sunken Garden", "Little Orchard",
    "Coppice Walk", "Duckpond Lane", "Wicket Gate", "Ivory Steps", "Pennant Row",
    "Scullery Lane", "Kite Field",
]


def shipped_keys():
    """Canonical keys of the shipped boards, read from level_data.gd (one entry per line)."""
    keys = set()
    for line in LEVEL_DATA.read_text(encoding="utf-8").splitlines():
        if not line.startswith("{"):
            continue
        entry = json.loads(line.rstrip(","))
        givens = {int(p): int(v) for p, v in entry["givens"]}
        keys.add(canonical(entry["rooms"], givens))
    return keys


def fresh_main(argv):
    def option(name, default):
        return argv[argv.index(name) + 1] if name in argv else default

    seed = int(option("--fresh", "0"))
    count = int(option("--count", "20"))
    out = option("--out", None)
    if count < 1:
        print("--count must be at least 1", file=sys.stderr)
        return 2
    if out is not None and str(Path(out).resolve()).startswith(str((ROOT / "games").resolve())):
        print("--out must not point into games/", file=sys.stderr)
        return 2

    started = time.time()
    shipped = shipped_keys()
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates", file=sys.stderr)
        return 1
    name_pool = [name for name in FRESH_NAMES if name not in set(NAMES)]
    rng = random.Random(seed)
    allowed = {tag for _, tag in INTRO}
    made = []
    made_keys = set()
    attempts = 0
    while len(made) < count and attempts < count * 5:
        attempts += 1
        try:
            cand = make_board(rng, FRESH_SLOT, allowed, set(), None, FRESH_POOL,
                              exclude=shipped | made_keys)
        except RuntimeError as error:
            print("fresh attempt %d: %s" % (attempts, error), file=sys.stderr)
            continue
        made.append(cand)
        made_keys.add(cand["key"])
        print("fresh board %d: score %d" % (len(made), cand["score"]), file=sys.stderr, flush=True)

    boards = []
    verified = 0
    for i, cand in enumerate(made, start=1):
        cand["name"] = name_pool[i - 1] if i <= len(name_pool) else None
        givens = {int(p): int(v) for p, v in cand["entry"]["givens"]}
        ok = True
        try:
            verify("fresh board %d" % i, cand["rooms"], givens, cand["solution"])
        except AssertionError as error:
            ok = False
            print(error, file=sys.stderr)
        verified += ok
        boards.append({"name": cand["name"], "rooms": cand["rooms"], "givens": cand["entry"]["givens"],
                       "solution": cand["solution"], "verified": ok,
                       "tags": sorted(tags_of(cand["rooms"], givens))})
    shipped_duplicates = sum(1 for cand in made if cand["key"] in shipped)
    named = sum(1 for cand in made if cand["name"] is not None)
    name_reuse = sum(1 for cand in made if cand["name"] in set(NAMES))

    if out is not None:
        Path(out).write_text(json.dumps({"slug": "ripple-rooms", "seed": seed,
                                         "boards": boards}, indent=1), encoding="utf-8")
    seconds = time.time() - started
    print("FRESH ripple-rooms seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (seed, len(made), verified, shipped_duplicates, seconds))
    ok = (len(made) == verified == count and shipped_duplicates == 0
          and named == len(made) and name_reuse == 0)
    return 0 if ok else 1


def main():
    if "--fresh" in sys.argv:
        sys.exit(fresh_main(sys.argv))
    levels, replaced = ramp_replace(ramp_reorder(build_levels()))
    for k, lv in enumerate(levels):
        verify("board %d" % (k + 1), lv["rooms"], {int(p): int(v) for p, v in lv["givens"]}, lv["solution"])
    intro = check_plan(levels)
    scores = check_breathers(levels)
    ramp_line = ramp_report(scores)
    print("replaced slots (same ideas, lower effort): %s" % (replaced or "none"), file=sys.stderr)
    for lv, name in zip(levels, NAMES):
        lv["name"] = name
    ordered = [{"name": lv["name"], "rooms": lv["rooms"], "givens": lv["givens"],
                "solution": lv["solution"]} for lv in levels]
    body = [
        "## Generated by tools/levelgen/ripple-rooms.py. Do not edit by hand.",
        "## Each entry: name, rooms (cell lists), givens ([cell, digit]), solution (16 digits).",
        "extends RefCounted",
        "const LEVELS: Array = [",
    ] + [gdscript_entry(lv) + "," for lv in ordered] + ["]"]
    text = "\n".join(body) + "\n"

    print("idea schedule (board: new idea): " + ", ".join("%d: %s" % (b, t) for b, t in intro))
    print("breathers at: " + ", ".join("%d(%d)" % (p, scores[p - 1]) for p in BREATHERS))
    print("board 1 score %d, boards=%d, ideas=%d" % (scores[0], len(ordered), len(intro)), file=sys.stderr)
    print(ramp_line, file=sys.stderr)
    print("all %d boards: rules satisfied, exactly one solution (exhaustive), "
          "no duplicates under symmetry, plan checks pass" % len(ordered), file=sys.stderr)

    if "--write" in sys.argv:
        LEVEL_DATA.write_text(text, encoding="utf-8")
        factory = FACTORY.read_text(encoding="utf-8")
        factory = re.sub(r"const COUNT: int = \d+", "const COUNT: int = %d" % TOTAL_LEVELS, factory)
        factory = re.sub(r"progression: \d+ levels", "progression: %d levels" % TOTAL_LEVELS, factory)
        FACTORY.write_text(factory, encoding="utf-8")
        print("wrote %s and COUNT in %s" % (LEVEL_DATA, FACTORY), file=sys.stderr)
    else:
        sys.stdout.write(text)


if __name__ == "__main__":
    main()
