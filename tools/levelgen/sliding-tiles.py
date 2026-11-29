#!/usr/bin/env python3
"""Generate and verify Sliding Tiles levels (3x3 eight puzzle, stdlib only).

Deterministic: fixed seed, no runtime data files. The six original fixtures
are kept verbatim (content unchanged). New levels are exact-depth starts picked from
a complete breadth-first table of every reachable board (181,440 states), so
each new level's shortest solution length is known exactly, not estimated.

Play order: breather_order() places a breather (QA checklist L6) at boards
9, 18, 27, 36, 45 and 54. The score is the stored shortest depth. Each breather is
the earliest unused board of its target depth (6, 10, 14, 15, 15, 16); the other
boards keep ascending depth order. Board names and starts are not changed.

Depth ramp: the six originals run 4..14 moves; new levels rise gently from
15 to 28 moves. The 3x3 maximum is 31, so 28 leaves a margin.

Verification per level:
  - the board is a permutation of 0..8 and differs from the goal;
  - an independent forward breadth-first search from the start finds the
    stated depth as the shortest distance, and counts the distinct shortest
    move sequences (reported, not required to be one);
  - the stored reference moves replay legally from the start to the goal;
  - no two levels share the same board under the eight rotations and
    reflections of the 3x3 grid, and every name is unique.

stdout: the complete games/sliding-tiles/scripts/level_factory.gd text.
stderr: the verification report.

Usage (from the worktree root):
  python3 tools/levelgen/sliding-tiles.py > /private/tmp/claude-501/.../level_factory.gd
"""
import random
import sys
from collections import deque

SEED = 20261129
GOAL = (1, 2, 3, 4, 5, 6, 7, 8, 0)
NEW_COUNT = 54
DEPTH_LOW = 15
DEPTH_HIGH = 28

# QA checklist L6: breather boards sit at these 1-based play positions.
BREATHER_SLOTS = (9, 18, 27, 36, 45, 54)
# Target depth of the breather at each slot (chosen by search so each breather is
# at least 5 moves below the mean of the four boards before it and below the next).
BREATHER_DEPTHS = (6, 10, 14, 15, 15, 16)

# Verbatim from the shipped factory, levels 1..6. Do not edit.
EXISTING = [
    {"name": "First Shift", "initial": [0, 2, 3, 1, 4, 5, 7, 8, 6], "reference": [3, 4, 5, 8], "depth": 4},
    {"name": "Pebble Steps", "initial": [1, 3, 6, 4, 2, 8, 7, 5, 0], "reference": [5, 2, 1, 4, 7, 8], "depth": 6},
    {"name": "Little Square", "initial": [0, 1, 3, 8, 2, 5, 4, 7, 6], "reference": [1, 4, 3, 6, 7, 4, 5, 8], "depth": 8},
    {"name": "The Quiet Turn", "initial": [4, 2, 3, 5, 0, 1, 7, 8, 6], "reference": [5, 2, 1, 4, 3, 0, 1, 2, 5, 8], "depth": 10},
    {"name": "Across the Grid", "initial": [4, 1, 2, 7, 0, 6, 5, 8, 3], "reference": [5, 8, 7, 6, 3, 0, 1, 2, 5, 4, 7, 8], "depth": 12},
    {"name": "Last Move", "initial": [0, 5, 2, 8, 4, 3, 1, 7, 6], "reference": [1, 4, 3, 6, 7, 4, 1, 0, 3, 4, 1, 2, 5, 8], "depth": 14},
]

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
    """Independent layered BFS from start. Returns (shortest, count of shortest move sequences)."""
    dist = {start: 0}
    ways = {start: 1}
    frontier = [start]
    depth = 0
    while frontier and GOAL not in dist:
        following = []
        for state in frontier:
            for pos in NEIGHBOURS[state.index(0)]:
                nxt = slide(state, pos)
                if nxt not in dist:
                    dist[nxt] = depth + 1
                    ways[nxt] = ways[state]
                    following.append(nxt)
                elif dist[nxt] == depth + 1:
                    ways[nxt] += ways[state]
        frontier = following
        depth += 1
    return dist.get(GOAL, -1), ways.get(GOAL, 0)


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


def depth_for(j):
    return DEPTH_LOW + ((DEPTH_HIGH - DEPTH_LOW) * j) // (NEW_COUNT - 1)


def pick_boards(dist, rng):
    by_depth = {}
    for state, d in dist.items():
        by_depth.setdefault(d, []).append(state)
    for d in by_depth:
        by_depth[d].sort()
    used = set()
    used_canon = set()
    for entry in EXISTING:
        used.add(tuple(entry["initial"]))
        used_canon.add(canonical(tuple(entry["initial"])))
    chosen = []
    for j in range(NEW_COUNT):
        target = depth_for(j)
        pool = by_depth[target][:]
        rng.shuffle(pool)
        for state in pool:
            if state in used or canonical(state) in used_canon:
                continue
            used.add(state)
            used_canon.add(canonical(state))
            chosen.append((target, state))
            break
        else:
            raise SystemExit("no unused board left at depth %d" % target)
    return chosen


def pick_names(rng):
    existing = {entry["name"].lower() for entry in EXISTING}
    pool = sorted({"The %s %s" % (a, n) for a in ADJECTIVES for n in NOUNS}
                  | {"%s %s" % (a, n) for a in ADJECTIVES for n in NOUNS})
    rng.shuffle(pool)
    names = []
    for name in pool:
        if name.lower() in existing:
            continue
        existing.add(name.lower())
        names.append(name)
        if len(names) == NEW_COUNT:
            return names
    raise SystemExit("not enough unique names")


def breather_order(levels):
    """Pure reorder of the boards so the breather positions dip (QA checklist L6).

    Score = stored shortest depth. Board 1 (depth 4) stays first. The breathers are
    the earliest unused boards of BREATHER_DEPTHS; the rest keep ascending depth order
    (stable, so ties keep the input order). Raises if the rule is not met.
    """
    ranked = sorted(range(len(levels)), key=lambda i: (levels[i]["depth"], i))
    chosen = set()
    breathers = []
    for target in BREATHER_DEPTHS:
        pick = next(i for i in ranked if i not in chosen and levels[i]["depth"] == target)
        chosen.add(pick)
        breathers.append(pick)
    rest = [i for i in ranked if i not in chosen]
    order = []
    for position in range(1, len(levels) + 1):
        if position in BREATHER_SLOTS:
            order.append(breathers[BREATHER_SLOTS.index(position)])
        else:
            order.append(rest.pop(0))
    ordered = [levels[i] for i in order]
    scores = [lv["depth"] for lv in ordered]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHER_SLOTS:
        before = scores[p - 5:p - 1]
        assert scores[p - 1] < sum(before) / 4 and scores[p - 1] < scores[p], "no breather at %d" % p
    return ordered


def verify(levels):
    seen_boards = set()
    seen_canon = set()
    seen_names = set()
    rows = []
    for index, level in enumerate(levels):
        start = tuple(level["initial"])
        assert sorted(start) == list(range(9)), "not a permutation at %d" % index
        assert start != GOAL, "starts solved at %d" % index
        shortest, ways = forward_shortest(start)
        assert shortest == level["depth"], "depth mismatch at %d: %d vs %d" % (index, shortest, level["depth"])
        assert ways >= 1
        assert replay(start, level["reference"]) == GOAL, "reference does not solve at %d" % index
        assert len(level["reference"]) == level["depth"], "reference length at %d" % index
        assert start not in seen_boards, "duplicate board at %d" % index
        assert canonical(start) not in seen_canon, "symmetric duplicate at %d" % index
        assert level["name"].lower() not in seen_names, "duplicate name at %d" % index
        seen_boards.add(start)
        seen_canon.add(canonical(start))
        seen_names.add(level["name"].lower())
        rows.append((index + 1, level["name"], level["depth"], shortest, ways))
    return rows


def gd_entry(level):
    return ('{"name":"%s","initial":[%s],"reference":[%s],"depth":%d}' % (
        level["name"],
        ",".join(str(v) for v in level["initial"]),
        ",".join(str(v) for v in level["reference"]),
        level["depth"],
    ))


def render(levels):
    total = len(levels)
    lines = [
        "extends RefCounted",
        "## %s original reversible 3x3 sliding tile starts, verified shortest" % "Sixty",
        "## solution depths rise gently to 28, with breathers at boards 9, 18, 27, 36,",
        "## 45 and 54 (see tools/levelgen/sliding-tiles.py breather_order). No hidden or",
        "## impossible scrambles.",
        "const COUNT:int=%d" % total,
        "const FIXTURES:Array=[",
    ]
    body = [("    " + gd_entry(level)) for level in levels]
    lines.append(",\n".join(body))
    lines.append("]")
    lines += [
        "static func make(index:int)->Dictionary:",
        '    var x:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]',
        '    return {"name":x["name"],"size":3,"initial":x["initial"].duplicate(),"minimum":x["depth"]}',
        "static func reference_moves(index:int)->Array:",
        '    return FIXTURES[clampi(index,0,COUNT-1)]["reference"].duplicate()',
        "static func reference_solution(_index:int)->Array:",
        "    return [1,2,3,4,5,6,7,8,0]",
    ]
    return "\n".join(lines) + "\n"


def main():
    rng = random.Random(SEED)
    dist, parent = goal_table()
    assert len(dist) == 181440, "unexpected reachable state count %d" % len(dist)
    for entry in EXISTING:
        assert dist[tuple(entry["initial"])] == entry["depth"]
        assert replay(tuple(entry["initial"]), entry["reference"]) == GOAL
    names = pick_names(rng)
    boards = pick_boards(dist, rng)
    levels = [dict(entry) for entry in EXISTING]
    for k, ((depth, state), name) in enumerate(zip(boards, names)):
        levels.append({
            "name": name,
            "initial": list(state),
            "reference": reference_path(state, parent),
            "depth": depth,
        })
    levels = breather_order(levels)
    rows = verify(levels)
    for number, name, depth, shortest, ways in rows:
        print("%2d %-22s depth=%2d forward_shortest=%2d shortest_sequences=%d" % (
            number, name, depth, shortest, ways), file=sys.stderr)
    print("levels=%d reachable_states=%d distinct_symmetry_classes=%d" % (
        len(levels), len(dist), len({canonical(tuple(l["initial"])) for l in levels})), file=sys.stderr)
    sys.stdout.write(render(levels))


if __name__ == "__main__":
    main()
