#!/usr/bin/env python3
"""Thermometer Studio level generator and verifier (Python 3 stdlib only, fixed seed).

Keeps the six shipped boards as levels 1..6, verbatim. A shipped board that
repeats an earlier board under the eight symmetries of the square is replaced in
place by a new board. New boards are appended as levels 7..60, ordered from
gentle to demanding by solver effort.

Board model (matches games/thermometer-studio/scripts/rules.gd): a 4x4 grid split
into eight disjoint two-cell tubes. Each tube is stored bulb-first. An entry of
0, 1 or 2 fills that many cells from the bulb. Row and column totals are the only
clues.

Every board is proven to have exactly one solution by an exhaustive enumeration of
all 3^8 entry vectors, and the solution count is cross-checked with a backtracking
search that mirrors count_solutions() in rules.gd. Each board is checked for
topology, row/column sum agreement, that it is not already solved at launch,
that no two boards match under the eight symmetries, and that names are unique.

Breathers (QA checklist L6): boards 9, 18, 27, 36, 45, 54 are easier "breather"
boards. Difficulty is solver effort: nodes visited by solver_effort() (see
difficulty()). breather_order() is a fixed permutation of the 60 boards.

Default: print the complete FIXTURES block to stdout.
--write: regenerate and rewrite games/thermometer-studio/scripts/level_factory.gd.
--reorder: only reorder the 60 FIXTURES already in that file (no regeneration);
contents are unchanged.
The summary goes to stderr.

Run from anywhere:  python3 tools/levelgen/thermometer-studio.py [--write | --reorder]
"""
import itertools
import random
import sys
from pathlib import Path

SEED = 20261129
COUNT = 60
# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = [9, 18, 27, 36, 45, 54]
SIZE = 4
CELLS = SIZE * SIZE
TUBES = CELLS // 2
FACTORY = Path(__file__).resolve().parents[2] / "games/thermometer-studio/scripts/level_factory.gd"

# Shipped boards, verbatim from the factory before this expansion.
BASE = [
    {"name": "Copper Glass", "tubes": [[0, 4], [5, 1], [3, 2], [7, 6], [8, 9], [10, 14], [15, 11], [13, 12]],
     "rows": [3, 2, 2, 3], "cols": [4, 2, 2, 2], "solution": [2, 1, 2, 0, 1, 1, 1, 2]},
    {"name": "Warm Thermals", "tubes": [[0, 1], [2, 3], [4, 5], [7, 6], [12, 8], [10, 9], [15, 11], [13, 14]],
     "rows": [3, 1, 2, 3], "cols": [4, 2, 3, 0], "solution": [2, 1, 1, 0, 2, 1, 0, 2]},
    {"name": "Morning Measure", "tubes": [[0, 4], [2, 1], [7, 3], [6, 5], [8, 9], [14, 10], [15, 11], [13, 12]],
     "rows": [3, 3, 2, 3], "cols": [3, 4, 2, 2], "solution": [1, 2, 1, 2, 2, 0, 1, 2]},
    {"name": "Slow Mercury", "tubes": [[0, 4], [1, 5], [2, 6], [3, 7], [12, 8], [10, 9], [11, 15], [14, 13]],
     "rows": [3, 2, 1, 3], "cols": [3, 1, 4, 1], "solution": [2, 0, 2, 1, 1, 1, 0, 2]},
    {"name": "Gentle Gradient", "tubes": [[1, 0], [3, 2], [4, 5], [10, 6], [11, 7], [9, 8], [13, 12], [15, 14]],
     "rows": [1, 3, 4, 0], "cols": [2, 1, 2, 3], "solution": [0, 1, 1, 2, 2, 2, 0, 0]},
    {"name": "Winter Workshop", "tubes": [[1, 0], [2, 6], [7, 3], [4, 8], [9, 5], [11, 10], [13, 12], [14, 15]],
     "rows": [3, 0, 3, 1], "cols": [1, 2, 3, 1], "solution": [2, 1, 0, 0, 1, 2, 0, 1]},
]

NAME_FIRST = ["Amber", "Brass", "Cedar", "Dusk", "Ember", "Fern", "Glint", "Harbor", "Indigo",
              "Juniper", "Kettle", "Lantern", "Maple", "North", "Opal", "Pewter", "Quill",
              "River", "Saffron", "Tin", "Velvet", "Willow"]
NAME_SECOND = ["Ledger", "Scale", "Column", "Reading", "Flask", "Gauge", "Bulb", "Mark",
               "Chamber", "Notch", "Degree", "Spire"]


def tilings():
    """All domino tilings of the 4x4 grid, as lists of unordered cell pairs."""
    found = []

    def rec(covered, pairs):
        free = [i for i in range(CELLS) if i not in covered]
        if not free:
            found.append(list(pairs))
            return
        i = free[0]
        r, c = divmod(i, SIZE)
        if c < SIZE - 1 and (i + 1) not in covered:
            rec(covered | {i, i + 1}, pairs + [(i, i + 1)])
        if r < SIZE - 1 and (i + SIZE) not in covered:
            rec(covered | {i, i + SIZE}, pairs + [(i, i + SIZE)])

    rec(frozenset(), [])
    return found


def symmetries():
    """The eight maps of cell index under rotation and reflection of the square."""
    maps = []
    for swap, flip_r, flip_c in itertools.product([False, True], repeat=3):
        def mapping(i, swap=swap, flip_r=flip_r, flip_c=flip_c):
            r, c = divmod(i, SIZE)
            if flip_r:
                r = SIZE - 1 - r
            if flip_c:
                c = SIZE - 1 - c
            if swap:
                r, c = c, r
            return r * SIZE + c
        maps.append([mapping(i) for i in range(CELLS)])
    return maps


def fills(tubes, entries):
    """Set of filled cells for an entry vector (bulb-first prefix per tube)."""
    filled = []
    for tube, value in zip(tubes, entries):
        filled.extend(tube[:value])
    return filled


def totals(tubes, entries):
    rows = [0] * SIZE
    cols = [0] * SIZE
    for cell in fills(tubes, entries):
        rows[cell // SIZE] += 1
        cols[cell % SIZE] += 1
    return rows, cols


def enumerate_unique(tubes):
    """Return {(rows, cols): entries} for totals reached by exactly one entry vector."""
    buckets = {}
    for entries in itertools.product(range(3), repeat=TUBES):
        key = totals(tubes, entries)
        key = (tuple(key[0]), tuple(key[1]))
        if key in buckets:
            buckets[key].append(entries)
        else:
            buckets[key] = [entries]
    return {key: list(vals[0]) for key, vals in buckets.items() if len(vals) == 1}


def solver_effort(tubes, rows, cols):
    """Count solutions with backtracking and report nodes visited (mirrors rules.gd)."""
    state = [0] * TUBES
    result = {"count": 0, "nodes": 0}

    def search(index):
        result["nodes"] += 1
        r_now = [0] * SIZE
        c_now = [0] * SIZE
        for cell in fills(tubes[:index], state[:index]):
            r_now[cell // SIZE] += 1
            c_now[cell % SIZE] += 1
        for i in range(SIZE):
            if r_now[i] > rows[i] or c_now[i] > cols[i]:
                return
        if index == TUBES:
            if r_now == rows and c_now == cols:
                result["count"] += 1
            return
        for fill in range(3):
            state[index] = fill
            search(index + 1)
            if result["count"] >= 2:
                return
        state[index] = 0

    search(0)
    return result["count"], result["nodes"]


def canonical(tubes, rows, cols, solution):
    """Smallest (tube set, rows, cols) under the eight symmetries of the square."""
    best = None
    for mapping in symmetries():
        mapped_tubes = [[mapping[a], mapping[b]] for a, b in tubes]
        mapped_fill = fills(mapped_tubes, solution)
        r = [0] * SIZE
        c = [0] * SIZE
        for cell in mapped_fill:
            r[cell // SIZE] += 1
            c[cell % SIZE] += 1
        key = (tuple(sorted(tuple(t) for t in mapped_tubes)), tuple(r), tuple(c))
        if best is None or key < best:
            best = key
    return best


def verify(board):
    """Return (ok, reason) for one board, using the exhaustive uniqueness proof."""
    tubes, rows, cols, solution = board["tubes"], board["rows"], board["cols"], board["solution"]
    used = set()
    for a, b in tubes:
        if not (0 <= a < CELLS and 0 <= b < CELLS):
            return False, "cell out of range"
        if abs(a // SIZE - b // SIZE) + abs(a % SIZE - b % SIZE) != 1:
            return False, "tube not two adjacent cells"
        if a in used or b in used:
            return False, "tube overlap"
        used.update((a, b))
    if len(used) != CELLS or len(tubes) != TUBES:
        return False, "tubes do not cover the grid"
    if sum(rows) != sum(cols):
        return False, "row and column sums differ"
    if any(not (0 <= v <= SIZE) for v in rows + cols):
        return False, "total out of range"
    if totals(tubes, solution) != (rows, cols):
        return False, "reference does not match totals"
    if totals(tubes, [0] * TUBES) == (rows, cols):
        return False, "solved at launch"
    solutions = enumerate_unique(tubes).get((tuple(rows), tuple(cols)))
    if solutions is None or list(solutions) != list(solution):
        return False, "not exactly one solution"
    count, _ = solver_effort(tubes, rows, cols)
    if count != 1:
        return False, "backtracking solver disagrees (%d)" % count
    return True, "ok"


def build_pool(rng, excluded, target):
    """Random sample of tubings and orientations, keeping unique and distinct boards."""
    pool = {}
    all_tilings = tilings()
    seen_layouts = set()
    attempts = 0
    while len(pool) < target and attempts < 200000:
        attempts += 1
        pairs = rng.choice(all_tilings)
        tubes = []
        for a, b in pairs:
            tubes.append([a, b] if rng.random() < 0.5 else [b, a])
        layout = tuple(tuple(t) for t in tubes)
        if layout in seen_layouts:
            continue
        seen_layouts.add(layout)
        for (rows, cols), solution in enumerate_unique(tubes).items():
            if sum(rows) == 0:
                continue
            board = {"tubes": tubes, "rows": list(rows), "cols": list(cols), "solution": list(solution)}
            key = canonical(tubes, rows, cols, solution)
            if key in excluded or key in pool:
                continue
            ok, _ = verify(board)
            if not ok:
                continue
            _, nodes = solver_effort(tubes, list(rows), list(cols))
            board["effort"] = nodes
            pool[key] = board
    return list(pool.values())


def make_names(rng, count, taken):
    names = []
    combos = [(a, b) for a in NAME_FIRST for b in NAME_SECOND]
    rng.shuffle(combos)
    for a, b in combos:
        name = "%s %s" % (a, b)
        if name in taken or name in names:
            continue
        names.append(name)
        if len(names) == count:
            break
    if len(names) != count:
        raise SystemExit("not enough unique names")
    return names


def gdscript_entry(board):
    return ('{"name":"%s","tubes":%s,"rows":%s,"cols":%s,"solution":%s}'
            % (board["name"],
               "[" + ",".join("[%d,%d]" % (a, b) for a, b in board["tubes"]) + "]",
               "[" + ",".join(str(v) for v in board["rows"]) + "]",
               "[" + ",".join(str(v) for v in board["cols"]) + "]",
               "[" + ",".join(str(v) for v in board["solution"]) + "]"))


def difficulty(board):
    """Solver effort: nodes visited by solver_effort() over the whole search.

    games/thermometer-studio/tests/test_breathers.gd counts the same nodes.
    """
    return solver_effort(board["tubes"], list(board["rows"]), list(board["cols"]))[1]


def breather_order(entries):
    """Fixed permutation of the boards (QA checklist L6). Names travel with boards.

    Board 1 keeps its place when it is among the three easiest, else the easiest board
    moves to slot 1. The six breathers take the next six easiest boards at the breather
    slots BREATHERS; the rest fill the free slots in ascending score order. Ties break
    by board name, so rerunning on an ordered list is a no-op.
    """
    count = len(entries)
    scores = [difficulty(e) for e in entries]
    key = lambda i: (scores[i], entries[i]["name"])
    rank = sorted(range(count), key=key)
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
    ordered = [None] * count
    for idx, slot in slot_of.items():
        ordered[slot] = entries[idx]
    assert all(e is not None for e in ordered), "every slot filled"
    return ordered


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


FIXTURES_RE = r"const FIXTURES: Array = (\[.*?\])\s*\n(?=static func)"


def reorder_only():
    """Reorder the 60 FIXTURES already in level_factory.gd. Contents are not changed."""
    import json
    import re
    text = FACTORY.read_text()
    arr = re.search(FIXTURES_RE, text, re.S)
    if not arr:
        raise SystemExit("FIXTURES block not found")
    entries = json.loads(arr.group(1))
    assert len(entries) == COUNT, "expected %d boards" % COUNT
    for entry in entries:
        ok, reason = verify(entry)
        if not ok:
            raise SystemExit("level %s fails: %s" % (entry["name"], reason))
    before = sorted(json.dumps(e, sort_keys=True) for e in entries)
    ordered = breather_order(entries)
    assert before == sorted(json.dumps(e, sort_keys=True) for e in ordered), "contents changed"
    scores = check_breathers(ordered)
    print("difficulty (board: nodes): " + ", ".join("%d: %d" % (i + 1, s) for i, s in enumerate(scores)),
          file=sys.stderr)
    print("breathers at: " + ", ".join("%d(%d)" % (p, scores[p - 1]) for p in BREATHERS), file=sys.stderr)
    block = "const FIXTURES: Array = [" + ",\n".join(gdscript_entry(e) for e in ordered) + "]"
    new_text = re.sub(FIXTURES_RE, lambda _: block + "\n", text, count=1, flags=re.S)
    FACTORY.write_text(new_text)
    print("reordered %s" % FACTORY, file=sys.stderr)


def build():
    rng = random.Random(SEED)
    summary = []
    base_keys = {}
    kept = []
    for board in BASE:
        ok, reason = verify(board)
        if not ok:
            raise SystemExit("shipped board %s fails: %s" % (board["name"], reason))
        key = canonical(board["tubes"], board["rows"], board["cols"], board["solution"])
        if key in base_keys:
            summary.append("replaced duplicate of %s" % base_keys[key])
            board = None
            kept.append(None)
            continue
        base_keys[key] = board["name"]
        board["effort"] = solver_effort(board["tubes"], board["rows"], board["cols"])[1]
        kept.append(board)

    need = COUNT - sum(1 for b in kept if b is not None)
    # Replacement for any duplicate shipped slot, kept in place.
    pool = build_pool(rng, set(base_keys), need + 200)
    pool.sort(key=lambda b: (b["effort"], b["tubes"]))
    # Choose evenly across the sorted effort range so the ramp rises steadily.
    replacements = [b for b in pool]
    picks = []
    stride = len(pool) / float(need)
    for k in range(need):
        picks.append(pool[min(len(pool) - 1, int(k * stride))])
    taken_names = {b["name"] for b in BASE}
    names = make_names(rng, need + sum(1 for b in kept if b is None), taken_names)
    final = []
    name_iter = iter(names)
    pick_iter = iter(picks)
    for slot in kept:
        if slot is None:
            board = next(pick_iter)
            board["name"] = next(name_iter)
            final.append(board)
        else:
            final.append(slot)
    for board in picks:
        pass
    # Remaining new boards (after the shipped slots) are the rest of the picks.
    for board in picks:
        if board in final:
            continue
        board["name"] = next(name_iter)
        final.append(board)
    return final, summary, replacements


def check_final(final):
    if len(final) != COUNT:
        raise SystemExit("expected %d levels, got %d" % (COUNT, len(final)))
    names = [b["name"] for b in final]
    if len(set(names)) != len(names):
        raise SystemExit("duplicate names")
    keys = set()
    for board in final:
        ok, reason = verify(board)
        if not ok:
            raise SystemExit("level %s fails: %s" % (board["name"], reason))
        key = canonical(board["tubes"], board["rows"], board["cols"], board["solution"])
        if key in keys:
            raise SystemExit("duplicate board under symmetry: %s" % board["name"])
        keys.add(key)


def factory_text(final):
    lines = []
    lines.append("extends RefCounted")
    lines.append("## Original 4x4 disjoint two-cell thermometers, bulb-first. Fill is a")
    lines.append("## contiguous prefix from the bulb, never from the tip independently.")
    lines.append("const COUNT: int = %d" % COUNT)
    lines.append("const FIXTURES: Array = [" + gdscript_entry(final[0]) + ",")
    body = [gdscript_entry(b) for b in final[1:]]
    for i, entry in enumerate(body):
        tail = "," if i < len(body) - 1 else "]"
        lines.append(entry + tail)
    lines.append('static func make(index: int) -> Dictionary:')
    lines.append('    var source: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]')
    lines.append('    return {"name": source["name"], "size": 4,')
    lines.append('        "tubes": source["tubes"].duplicate(true),')
    lines.append('        "rows": source["rows"].duplicate(true),')
    lines.append('        "cols": source["cols"].duplicate(true)}')
    lines.append('static func reference_solution(index: int) -> Array:')
    lines.append('    return FIXTURES[clampi(index, 0, COUNT - 1)]["solution"].duplicate()')
    return "\n".join(lines) + "\n"


def main():
    if "--reorder" in sys.argv:
        return reorder_only()
    final, summary, _ = build()
    check_final(final)
    final = breather_order(final)
    scores = check_breathers(final)
    print("breathers at: " + ", ".join("%d(%d)" % (p, scores[p - 1]) for p in BREATHERS), file=sys.stderr)
    efforts = [b["effort"] for b in final]
    print("levels=%d" % len(final), file=sys.stderr)
    print("solver nodes min=%d max=%d" % (min(efforts), max(efforts)), file=sys.stderr)
    for line in summary:
        print(line, file=sys.stderr)
    text = factory_text(final)
    if "--write" in sys.argv:
        FACTORY.write_text(text)
        print("wrote %s" % FACTORY, file=sys.stderr)
    else:
        sys.stdout.write(text)


if __name__ == "__main__":
    main()
