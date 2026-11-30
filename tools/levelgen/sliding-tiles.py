#!/usr/bin/env python3
"""Generate and verify Sliding Tiles levels (3x3 eight puzzle, stdlib only).

Deterministic: fixed seed, no runtime data files. Boards are exact-depth starts
picked from a complete breadth-first table of every reachable board (181,440 states),
so each board's shortest solution length is known exactly, not estimated.

Round N=180 (QA L5 teach first, G6 depth, L7 runway), see LEVEL_ROUND_BRIEF.md.

Ideas (one new idea per board at most, see IDEA_ORDER and idea_tags below). Each
idea is a property the board data has; scripts/level_plan.gd computes the same tags
from the board data (initial, minimum, reference). Depth ideas are the shortest
solution reaching 12, 14, ..., 26 moves; structural ideas describe where the
misplaced tiles sit or how the solution moves.

Schedule: board 1 has no ideas. The first idea (depth_12) is introduced on board 2 (H4);
the rest follow about every 11 boards from board 14 (slots 14, 25, 36, ..., 168; a slot that
falls on a breather moves one board later), so no gap is over 12. Between introductions only ideas
already seen may appear. Breathers sit at 9, 18, ..., 171 and 179: each scores
6 or more moves below the mean of the four boards before it and below the board after.

Verification per board:
  - the board is a permutation of 0..8 and differs from the goal;
  - an independent forward breadth-first search from the start finds the
    stated depth as the shortest distance;
  - the stored reference moves replay legally from the start to the goal;
  - no two boards share a start under the eight rotations and reflections of the grid;
  - the idea schedule satisfies the plan checks (see check_plan).
  - no board is a ramp spike (see ramp_spikes; RAMP_SWAPS orders boards 7 and 10).

stdout: the complete games/sliding-tiles/scripts/level_factory.gd text.
stderr: the verification report and the idea schedule.
--write: also writes that text to games/sliding-tiles/scripts/level_factory.gd.

Usage (from the worktree root):
  python3 tools/levelgen/sliding-tiles.py --write

Fresh boards (QA L8), never written into games/:
  python3 tools/levelgen/sliding-tiles.py --fresh SEED [--count N] [--out PATH]
  Makes N new boards (default 20) with the same depth band, verification and
  symmetry rules, rejecting any board equal to a shipped board, and prints one line:
  FRESH sliding-tiles seed=SEED made=N verified=N shipped_duplicates=0 seconds=T
  Exit 0 only when made == verified == N. --out writes the boards as JSON to PATH.
"""
import json
import os
import random
import re
import sys
import time
from collections import deque

SEED = 20261129
GOAL = (1, 2, 3, 4, 5, 6, 7, 8, 0)
COUNT = 180
DEPTH_STEPS = tuple(range(12, 27, 2))  # 12, 14, ..., 26
LONG_WAY = 10  # shortest moves minus summed tile distance
# Ramp fix (QA L4). Greedy order gave board 2 a score of 12 but boards 3-7 at most 8, a spike.
# Board 7 swaps with board 10 (score 12). Both boards carry only depth_12 (the only idea
# introduced before board 14), so the swap moves no idea. Names travel with their boards.
RAMP_SWAPS = ((7, 10),)

# Idea introduced at each slot, in order. Slots: see intro_slots().
IDEA_ORDER = (
    "depth_12", "edge_gap", "depth_14", "centre_gap", "tile_returns", "depth_16",
    "three_cycle", "edge_line_home", "depth_18", "long_way", "depth_20", "depth_22",
    "four_out", "depth_24", "five_out", "depth_26",
)
IDEA_NAMES = {
    "depth_12": "a shortest solution of 12 or more moves",
    "depth_14": "a shortest solution of 14 or more moves",
    "depth_16": "a shortest solution of 16 or more moves",
    "depth_18": "a shortest solution of 18 or more moves",
    "depth_20": "a shortest solution of 20 or more moves",
    "depth_22": "a shortest solution of 22 or more moves",
    "depth_24": "a shortest solution of 24 or more moves",
    "depth_26": "a shortest solution of 26 or more moves",
    "edge_gap": "the empty space starts on a middle edge cell",
    "centre_gap": "the empty space starts in the centre",
    "edge_line_home": "one outer row or column is already in order",
    "three_cycle": "exactly three squares are out of place (the gap counts), rotated together",
    "four_out": "exactly four squares are out of place (the gap counts)",
    "five_out": "exactly five squares are out of place (the gap counts)",
    "tile_returns": "a tile already in its place must leave it and come back",
    "long_way": "the solution is far longer than the tiles' distances",
}

ADJECTIVES = [
    "Quiet", "Long", "Brass", "Copper", "Mossy", "Sunny", "Windy", "Velvet",
    "Amber", "Silver", "Hollow", "Early", "Winding", "Patient", "Clever",
    "Steady", "Dappled", "Gentle", "Tidy", "Nimble",
]
NOUNS = [
    "Turn", "Ferry", "Lantern", "Orchard", "Hedge", "Kettle", "Latch", "Quilt",
    "Thimble", "Acorn", "Cedar", "Willow", "Bramble", "Harbor", "Meadow",
    "Ribbon", "Pocket", "Window", "Pebble", "Corner", "Garden", "Bridge",
]

NEIGHBOURS = {}
for _p in range(9):
    _r, _c = divmod(_p, 3)
    NEIGHBOURS[_p] = [
        _r2 * 3 + _c2
        for _r2, _c2 in ((_r - 1, _c), (_r + 1, _c), (_r, _c - 1), (_r, _c + 1))
        if 0 <= _r2 < 3 and 0 <= _c2 < 3
    ]


def slide(state, pos):
    """Tile at pos slides into the blank. Returns the new board or None."""
    blank = state.index(0)
    if pos not in NEIGHBOURS[blank]:
        return None
    nxt = list(state)
    nxt[blank] = state[pos]
    nxt[pos] = 0
    return tuple(nxt)


def goal_table():
    """Exact distance-to-goal and parent (one step closer) for every reachable board."""
    dist = {GOAL: 0}
    parent = {GOAL: None}
    queue = deque([GOAL])
    while queue:
        state = queue.popleft()
        for pos in NEIGHBOURS[state.index(0)]:
            nxt = slide(state, pos)
            if nxt not in dist:
                dist[nxt] = dist[state] + 1
                parent[nxt] = state
                queue.append(nxt)
    return dist, parent


def forward_shortest(start):
    """Independent layered BFS from start. Returns the shortest distance to GOAL."""
    dist = {start: 0}
    frontier = [start]
    depth = 0
    while frontier and GOAL not in dist:
        following = []
        for state in frontier:
            for pos in NEIGHBOURS[state.index(0)]:
                nxt = slide(state, pos)
                if nxt not in dist:
                    dist[nxt] = depth + 1
                    following.append(nxt)
        frontier = following
        depth += 1
    return dist.get(GOAL, -1)


def reference_path(start, parent):
    """Move values (positions) from start to goal along the goal table's parents."""
    moves = []
    state = start
    while state != GOAL:
        nxt = parent[state]
        pos = nxt.index(0)
        if slide(state, pos) != nxt:
            raise ValueError("reference step is not a legal slide")
        moves.append(pos)
        state = nxt
    return moves


def replay(start, moves):
    state = start
    for pos in moves:
        state = slide(state, pos)
        if state is None:
            return None
    return state


def dihedral_images(state):
    """The eight rotations and reflections of the 3x3 layout, tiles carried along."""
    images = []
    for transform in (
        lambda r, c: (r, c),
        lambda r, c: (c, 2 - r),
        lambda r, c: (2 - r, 2 - c),
        lambda r, c: (2 - c, r),
        lambda r, c: (r, 2 - c),
        lambda r, c: (2 - r, c),
        lambda r, c: (c, r),
        lambda r, c: (2 - c, 2 - r),
    ):
        grid = [0] * 9
        for p, value in enumerate(state):
            r, c = divmod(p, 3)
            r2, c2 = transform(r, c)
            grid[r2 * 3 + c2] = value
        images.append(tuple(grid))
    return images


def canonical(state):
    return min(dihedral_images(state))


def manhattan(state):
    total = 0
    for p, value in enumerate(state):
        if value:
            gp = GOAL.index(value)
            total += abs(p // 3 - gp // 3) + abs(p % 3 - gp % 3)
    return total


def tile_returns(start, reference):
    """True when a tile already in its goal cell is slid out along the reference path."""
    correct = {start[p] for p in range(9) if start[p] and start[p] == GOAL[p]}
    state = start
    for pos in reference:
        if state[pos] in correct:
            return True
        state = slide(state, pos)
    return False


def idea_tags(start, depth, reference):
    """Idea tags of one board, from its data only. Mirrors scripts/level_plan.gd."""
    tags = set()
    for k in DEPTH_STEPS:
        if depth >= k:
            tags.add("depth_%d" % k)
    blank = start.index(0)
    if blank == 4:
        tags.add("centre_gap")
    if blank in (1, 3, 5, 7):
        tags.add("edge_gap")
    if (start[0:3] == GOAL[0:3] or start[6:9] == GOAL[6:9]
            or start[0::3] == GOAL[0::3] or start[2::3] == GOAL[2::3]):
        tags.add("edge_line_home")
    misplaced = [p for p in range(9) if start[p] != GOAL[p]]
    if len(misplaced) == 3:
        tags.add("three_cycle")
    if len(misplaced) == 4:
        tags.add("four_out")
    if len(misplaced) == 5:
        tags.add("five_out")
    if tile_returns(start, reference):
        tags.add("tile_returns")
    if depth - manhattan(start) >= LONG_WAY:
        tags.add("long_way")
    return tags


def intro_slots():
    """Slot (1-based board) where each idea of IDEA_ORDER is introduced."""
    breathers = set(breather_boards())
    slots = []
    for i in range(len(IDEA_ORDER)):
        s = 2 if i == 0 else 14 + 11 * (i - 1)
        while s in breathers:
            s += 1
        slots.append(s)
    return slots


def breather_boards():
    return list(range(9, COUNT - 8, 9)) + [COUNT - 1]  # 9..171 and 179


def pick_names(rng, count):
    existing = set()
    pool = sorted({"The %s %s" % (a, n) for a in ADJECTIVES for n in NOUNS}
                  | {"%s %s" % (a, n) for a in ADJECTIVES for n in NOUNS})
    rng.shuffle(pool)
    names = []
    for name in pool:
        if name.lower() in existing:
            continue
        existing.add(name.lower())
        names.append(name)
        if len(names) == count:
            return names
    raise SystemExit("not enough unique names")


def ramp(board):
    """Target depth for a non-breather board after the opening (gentle rise, 12 to 26)."""
    return 12 + 14.0 * (board - 10) / float(COUNT - 15)


def build(dist, parent, rng):
    """Greedy schedule. Returns a list of (depth, start, reference) for boards 2..COUNT."""
    intro_at = dict(zip(intro_slots(), IDEA_ORDER))
    breathers = set(breather_boards())
    tag_cache = {}
    canon_cache = {}
    pools = {}
    for state, d in dist.items():
        if 4 <= d <= 27:
            pools.setdefault(d, []).append(state)
    for d in pools:
        pools[d].sort()

    def info(state):
        if state not in tag_cache:
            ref = reference_path(state, parent)
            tag_cache[state] = idea_tags(state, dist[state], ref)
        return tag_cache[state]

    def canon(state):
        if state not in canon_cache:
            canon_cache[state] = canonical(state)
        return canon_cache[state]

    # Board 1: no ideas at all, the shortest such depth, blank in a corner.
    board1 = next(s for d in sorted(pools) for s in pools[d]
                  if s.index(0) in (0, 2, 6, 8) and not info(s))
    used = {canon(board1)}
    seen = set()
    cap = 11  # highest depth allowed before any depth idea is seen (exclusive cap: depth <= cap)
    depths = [dist[board1]]
    starts = [board1]
    refs = [reference_path(board1, parent)]
    intro_bit = None
    last_key = (dist[board1], board1.index(0))
    last_intro = None
    for board in range(2, COUNT + 1):
        recent = depths[-4:]
        test_phase = last_intro is not None and board in (last_intro + 1, last_intro + 2)
        intro_tag = intro_at.get(board)
        if board in breathers:
            target = max(6, int(round(sum(recent) / float(len(recent)) - 6)))
            options = [target + 1, target, target - 1]
        elif board < 10:
            options = [8, 7, 9, 6, 10]
        else:
            base = int(round(ramp(board)))
            options = [base, base + 1, base - 1]
        eff_cap = cap
        if intro_tag and intro_tag.startswith("depth_"):
            k = int(intro_tag.split("_")[1])
            options = [k, k + 1]
            eff_cap = k + 1
        top = min(eff_cap, 27)
        options = [d for d in options if 4 <= d <= top]
        # Fallback: any depth below the cap, nearest first (structural ideas sit on few depths).
        options += [d for d in range(top, 3, -1) if d not in options]
        choice = None
        for relax in (False, True):
            for d in options:
                candidates = []
                for state in pools.get(d, []):
                    if state in used:
                        continue
                    if canon(state) in used:
                        continue
                    tags = info(state)
                    new = tags - seen
                    if intro_tag:
                        if intro_tag not in tags or not new <= {intro_tag}:
                            continue
                    elif new:
                        continue
                    if board in breathers and sum(recent) <= 4 * d:
                        continue
                    if not relax and (d, state.index(0)) == last_key:
                        continue
                    candidates.append(state)
                if test_phase and last_intro is not None and candidates:
                    tag = intro_at[last_intro]
                    prefer = [s for s in candidates if tag in info(s)]
                    if prefer:
                        candidates = prefer
                if candidates:
                    choice = (d, rng.choice(candidates))
                    break
            if choice:
                break
        if not choice:
            raise SystemExit("no board for slot %d (options %s)" % (board, options))
        d, state = choice
        used.add(state)
        used.add(canon(state))
        if intro_tag:
            seen.add(intro_tag)
            last_intro = board
            if intro_tag.startswith("depth_"):
                cap = int(intro_tag.split("_")[1]) + 1
        depths.append(d)
        starts.append(state)
        refs.append(reference_path(state, parent))
        last_key = (d, state.index(0))
    return depths, starts, refs


def verify_and_plan(levels):
    seen_boards = set()
    seen_canon = set()
    seen_names = set()
    rows = []
    for index, level in enumerate(levels):
        start = tuple(level["initial"])
        assert sorted(start) == list(range(9)), "not a permutation at %d" % (index + 1)
        assert start != GOAL, "starts solved at %d" % (index + 1)
        shortest = forward_shortest(start)
        assert shortest == level["depth"], "depth mismatch at %d: %d vs %d" % (index + 1, shortest, level["depth"])
        assert replay(start, level["reference"]) == GOAL, "reference does not solve at %d" % (index + 1)
        assert len(level["reference"]) == level["depth"], "reference length at %d" % (index + 1)
        assert start not in seen_boards, "duplicate board at %d" % (index + 1)
        assert canonical(start) not in seen_canon, "symmetric duplicate at %d" % (index + 1)
        assert level["name"].lower() not in seen_names, "duplicate name at %d" % (index + 1)
        seen_boards.add(start)
        seen_canon.add(canonical(start))
        seen_names.add(level["name"].lower())
        rows.append((index + 1, level["name"], level["depth"], shortest))
    return rows


def check_plan(levels):
    """Plan checks (a)-(c) on the final order, as tests/test_level_plan.gd asserts them."""
    seen = set()
    tag_lists = []
    for index, level in enumerate(levels):
        tags = idea_tags(tuple(level["initial"]), level["depth"], level["reference"])
        tag_lists.append(tags)
    assert len(tag_lists[0]) == min(len(t) for t in tag_lists), "board 1 must have the fewest ideas"
    schedule = []
    last_new = 0
    for index, tags in enumerate(tag_lists):
        new = tags - seen
        assert len(new) <= 1, "board %d adds %d new ideas: %s" % (index + 1, len(new), sorted(new))
        if new:
            tag = next(iter(new))
            assert index + 1 - last_new <= 12 or last_new == 0, "gap before board %d too long" % (index + 1)
            schedule.append((index + 1, tag))
            last_new = index + 1
        seen |= tags
    assert last_new >= COUNT - 12, "last idea at board %d, need >= %d" % (last_new, COUNT - 12)
    for tag in IDEA_ORDER:
        assert tag in IDEA_NAMES, "no name for %s" % tag
    assert set(IDEA_NAMES) == set(IDEA_ORDER), "names and ideas differ"
    return schedule


def breather_check(levels):
    scores = [lv["depth"] for lv in levels]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for b in breather_boards():
        i = b - 1
        before = scores[i - 4:i]
        assert 4 * scores[i] < sum(before), "breather %d not below the mean of the four before" % b
        assert scores[i] < scores[i + 1], "breather %d not below the board after" % b


def ramp_spikes(depths):
    """QA L4 ramp rule: board i is a spike when score > max(1.25 * next, next + 1), next being
    the hardest of the five boards after it. Returns (spike boards, worst score/limit ratio)."""
    spikes, worst = [], 0.0
    for i in range(len(depths) - 5):
        nxt = max(depths[i + 1:i + 6])
        limit = max(1.25 * nxt, nxt + 1)
        worst = max(worst, depths[i] / limit)
        if depths[i] > limit:
            spikes.append(i + 1)
    return spikes, worst


def runway_minutes(levels):
    total = 0
    for lv in levels:
        d = lv["depth"]
        total += 2 if d <= 14 else (3 if d <= 20 else 4)
    return total


def gd_entry(level):
    return ('{"name":"%s","initial":[%s],"reference":[%s],"depth":%d}' % (
        level["name"],
        ",".join(str(v) for v in level["initial"]),
        ",".join(str(v) for v in level["reference"]),
        level["depth"],
    ))


def render(levels):
    total = len(levels)
    breathers = ", ".join(str(b) for b in breather_boards())
    lines = [
        "extends RefCounted",
        "## %d original reversible 3x3 sliding tile starts, verified shortest" % total,
        "## solution depths (12 to 26 moves). Ideas arrive about every 11 boards; breathers at boards",
        "## %s (see tools/levelgen/sliding-tiles.py build)." % breathers,
        "## No hidden or impossible scrambles.",
        "const COUNT:int=%d" % total,
        "const FIXTURES:Array=[",
    ]
    body = [("    " + gd_entry(level)) for level in levels]
    lines.append(",\n".join(body))
    lines.append("]")
    lines += [
        "static func make(index:int)->Dictionary:",
        '    var x:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]',
        '    return {"name":x["name"],"size":3,"initial":x["initial"].duplicate(),"minimum":x["depth"],"reference":x["reference"].duplicate()}',
        "static func reference_moves(index:int)->Array:",
        '    return FIXTURES[clampi(index,0,COUNT-1)]["reference"].duplicate()',
        "static func reference_solution(_index:int)->Array:",
        "    return [1,2,3,4,5,6,7,8,0]",
    ]
    return "\n".join(lines) + "\n"


def repo_root():
    return os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def shipped_boards():
    """Starts and names of the shipped boards, read (never written) from the level file."""
    path = os.path.join(repo_root(), "games", "sliding-tiles", "scripts", "level_factory.gd")
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    starts = [tuple(int(v) for v in m.split(","))
              for m in re.findall(r'"initial":\[([0-9,]+)\]', text)]
    names = re.findall(r'\{"name":"([^"]+)"', text)
    return starts, names


# Names for fresh boards only, in order, skipping every shipped name (compared lower case).
FRESH_NAMES = [
    "Pulley Garden", "Rowan Gate", "Tandem Lane", "Gilded Abacus", "Lamplit Stair",
    "Moth Cabinet", "Ribbon Spindle", "Sparrow Latch", "Stitch Counter", "Pebble Abacus",
    "Juniper Crank", "Tallow Spool", "Hedgerow Pin", "Marrow Gear", "Thistle Hinge",
    "Lichen Ratchet", "Kiln Winch", "Ferry Capstan", "Driftwood Trolley", "Pewter Sprocket",
    "Sundial Clasp", "Honeycomb Lock", "Walnut Bobbin", "Bellows Hinge", "Chalkboard Gate",
    "Garnet Lantern", "Cobbler Bench", "Harrow Pulley", "Spindle Court", "Mill Sprocket",
    "Canvas Winch", "Nettle Spool", "Ivory Tumbler", "Parcel Crank", "Teasel Bobbin",
    "Ember Latch", "Lilac Tumbler", "Sable Winch", "Pearl Ratchet", "Iron Tumbler",
    "Porcelain Hinge", "Wicket Latch", "Cider Crank", "Tinsmith Gate", "Fennel Sprocket",
    "Marigold Spool", "Dovetail Pulley", "Quarry Bobbin", "Basket Latch", "Clover Hinge",
    "Gable Crank", "Kestrel Winch", "Mallard Spindle", "Orchard Abacus", "Plum Tumbler",
    "Foxglove Pulley", "Sorrel Ratchet", "Barley Hinge", "Cairn Spool", "Hollyhock Latch",
    "Harbour Crank", "Quiet Abacus",
]


def pick_fresh_names(count, taken):
    """The first `count` FRESH_NAMES that no shipped name (lower case) uses."""
    if len({name.lower() for name in FRESH_NAMES}) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    seen = set(taken)
    names = [name for name in FRESH_NAMES if name.lower() not in seen]
    if len(names) < count:
        raise SystemExit("not enough unused fresh names: need %d, have %d" % (count, len(names)))
    return names[:count]


def make_fresh(seed, count, dist, parent):
    """Random exact-depth boards from the same pools; shipped duplicates are rejected."""
    rng = random.Random(seed)
    shipped_starts, shipped_names = shipped_boards()
    shipped_canon = {canonical(s) for s in shipped_starts}
    pools = {}
    for state, d in dist.items():
        if d in DEPTH_STEPS:
            pools.setdefault(d, []).append(state)
    for d in pools:
        pools[d].sort()
    names = pick_fresh_names(count, {n.lower() for n in shipped_names})
    boards, used, attempts = [], set(), 0
    while len(boards) < count and attempts < count * 500:
        attempts += 1
        d = rng.choice(DEPTH_STEPS)
        state = rng.choice(pools[d])
        key = canonical(state)
        if key in shipped_canon or key in used:
            continue
        used.add(key)
        boards.append({"name": names[len(boards)], "initial": list(state),
                       "reference": reference_path(state, parent), "depth": d})
    return boards, shipped_canon, {n.lower() for n in shipped_names}


def verify_fresh(boards, shipped_canon, shipped_names):
    """Independent checks on the fresh boards. Returns the number that pass all of them."""
    seen_canon, seen_names, verified = set(), set(), 0
    for board in boards:
        start = tuple(board["initial"])
        ok = (sorted(start) == list(range(9)) and start != GOAL
              and forward_shortest(start) == board["depth"]
              and len(board["reference"]) == board["depth"]
              and replay(start, board["reference"]) == GOAL)
        key = canonical(start)
        ok = ok and key not in shipped_canon and key not in seen_canon
        ok = ok and board["name"].lower() not in shipped_names and board["name"].lower() not in seen_names
        seen_canon.add(key)
        seen_names.add(board["name"].lower())
        verified += 1 if ok else 0
    return verified


def fresh_main(argv):
    started = time.monotonic()
    seed = int(argv[argv.index("--fresh") + 1])
    count = int(argv[argv.index("--count") + 1]) if "--count" in argv else 20
    dist, parent = goal_table()
    boards, shipped_canon, shipped_names = make_fresh(seed, count, dist, parent)
    made = len(boards)
    verified = verify_fresh(boards, shipped_canon, shipped_names)
    shipped_duplicates = sum(1 for b in boards if canonical(tuple(b["initial"])) in shipped_canon)
    if "--out" in argv:
        out_path = argv[argv.index("--out") + 1]
        with open(out_path, "w", encoding="utf-8") as handle:
            json.dump({"slug": "sliding-tiles", "seed": seed, "boards": boards}, handle, indent=1)
    for board in boards:
        print("%-22s depth=%2d %s" % (board["name"], board["depth"], board["initial"]), file=sys.stderr)
    print("FRESH sliding-tiles seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f" % (
        seed, made, verified, shipped_duplicates, time.monotonic() - started))
    return 0 if made == verified == count else 1


def main():
    if "--fresh" in sys.argv:
        sys.exit(fresh_main(sys.argv))
    rng = random.Random(SEED)
    dist, parent = goal_table()
    assert len(dist) == 181440, "unexpected reachable state count %d" % len(dist)
    depths, starts, refs = build(dist, parent, rng)
    names = pick_names(rng, COUNT)
    levels = []
    for k in range(COUNT):
        levels.append({
            "name": names[k],
            "initial": list(starts[k]),
            "reference": refs[k],
            "depth": depths[k],
        })
    for a, b in RAMP_SWAPS:
        levels[a - 1], levels[b - 1] = levels[b - 1], levels[a - 1]
    spikes, worst = ramp_spikes([lv["depth"] for lv in levels])
    print("ramp spikes=%d worst_ratio=%.3f" % (len(spikes), worst), file=sys.stderr)
    assert not spikes, "ramp spikes at boards %s" % spikes
    breather_check(levels)
    rows = verify_and_plan(levels)
    schedule = check_plan(levels)
    for number, name, depth, shortest in rows:
        print("%3d %-22s depth=%2d forward_shortest=%2d" % (number, name, depth, shortest), file=sys.stderr)
    print("idea schedule (board -> new idea):", file=sys.stderr)
    for board, tag in schedule:
        print("  %3d %-14s %s" % (board, tag, IDEA_NAMES[tag]), file=sys.stderr)
    print("breathers: %s" % breather_boards(), file=sys.stderr)
    print("runway minutes (2 for 4-14 moves, 3 for 15-20, 4 for 21-28): %d" % runway_minutes(levels), file=sys.stderr)
    print("levels=%d reachable_states=%d distinct_symmetry_classes=%d" % (
        len(levels), len(dist), len({canonical(tuple(l["initial"])) for l in levels})), file=sys.stderr)
    text = render(levels)
    sys.stdout.write(text)
    if "--write" in sys.argv:
        root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
        target = os.path.join(root, "games", "sliding-tiles", "scripts", "level_factory.gd")
        with open(target, "w", encoding="utf-8") as handle:
            handle.write(text)
        print("wrote %s" % target, file=sys.stderr)


if __name__ == "__main__":
    main()
