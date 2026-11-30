#!/usr/bin/env python3
"""Thermometer Studio level generator and verifier (Python 3 stdlib only, fixed seed).

Writes 100 boards as levels 1..100 of games/thermometer-studio/scripts/level_factory.gd.
The 4x4 grid, eight two-cell tubes and entries 0..2 are fixed by rules.gd, so the
ideas a board can add are layout, density and total patterns (see IDEA_ORDER and
ideas_of()), not new rules.

Board model (matches games/thermometer-studio/scripts/rules.gd): a 4x4 grid split
into eight disjoint two-cell tubes. Each tube is stored bulb-first. An entry of
0, 1 or 2 fills that many cells from the bulb. Row and column totals are the only
clues.

Every board is proven to have exactly one solution by an exhaustive enumeration of
all 3^8 entry vectors, and the solution count is cross-checked with a backtracking
search that mirrors count_solutions() in rules.gd. Each board is checked for
topology, row/column sum agreement, that it is not already solved at launch,
that no two boards match under the eight symmetries, and that names are unique.

Idea schedule (LEVEL_ROUND_BRIEF L5, G6): board 1 has no idea tags. Ideas arrive at
boards 10, 19, ..., 100 (every 9 boards); each such board adds exactly one new tag,
and no other board adds one. ideas_of() mirrors games/thermometer-studio/scripts/
level_plan.gd ideas_in(), computed from the board data.

Breathers (QA checklist L6): boards 9, 18, ..., 99 are easier "breather" boards.
Difficulty is solver effort: nodes visited by solver_effort() (see difficulty()).

Default: print the complete FIXTURES block to stdout.
--write: regenerate and rewrite games/thermometer-studio/scripts/level_factory.gd.
The summary (schedule, breathers, runway) goes to stderr.

Run from anywhere:  python3 tools/levelgen/thermometer-studio.py [--write]
         python3 tools/levelgen/thermometer-studio.py --fresh SEED [--count N] [--out PATH]
"""
import itertools
import json
import math
import random
import sys
import time
from pathlib import Path

SEED = 20261129
COUNT = 100
PER_LAYOUT = 12                                    # cap boards per tube layout (varied openings)
SIZE = 4
CELLS = SIZE * SIZE
TUBES = CELLS // 2
BREATHERS = [9 * k for k in range(1, 12)]          # 9, 18, ..., 99
INTRO = [3 + 9 * j for j in range(11)]             # 3, 12, ..., 93
MINUTES_PER_BOARD = 6                              # upper per-board estimate (DESIGN.md)
FACTORY = Path(__file__).resolve().parents[2] / "games/thermometer-studio/scripts/level_factory.gd"

# Idea tags in introduction order. Each tag is defined on board data in ideas_of().
IDEA_ORDER = ["zero_line", "full_line", "sparse", "half_full", "many_right", "many_up",
              "dense", "spread", "many_left", "double_zero", "double_full"]

# Shipped boards kept as candidates (verified; they are only used if the schedule picks them).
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


def build_pool(rng, target):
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
        found = [(rows, cols, solution) for (rows, cols), solution in enumerate_unique(tubes).items()
                 if sum(rows) != 0]
        rng.shuffle(found)
        added = 0
        for rows, cols, solution in found:
            if added == PER_LAYOUT:
                break
            board = {"tubes": tubes, "rows": list(rows), "cols": list(cols), "solution": list(solution)}
            key = canonical(tubes, rows, cols, solution)
            if key in pool:
                continue
            _, nodes = solver_effort(tubes, list(rows), list(cols))
            board["effort"] = nodes
            pool[key] = board
            added += 1
    return list(pool.values())


def ideas_of(board):
    """Idea tags of a board, from its tubes, rows and columns (mirrors level_plan.gd)."""
    tubes, rows, cols = board["tubes"], board["rows"], board["cols"]
    lines = list(rows) + list(cols)
    tags = set()
    if 0 in lines:
        tags.add("zero_line")
    if SIZE in lines:
        tags.add("full_line")
    if lines.count(0) >= 2:
        tags.add("double_zero")
    if lines.count(SIZE) >= 2:
        tags.add("double_full")
    if sum(rows) <= 5:
        tags.add("sparse")
    if sum(rows) == 8:
        tags.add("half_full")
    if sum(rows) >= 11:
        tags.add("dense")
    if max(lines) - min(lines) >= 4:
        tags.add("spread")
    direction = {"up": 0, "left": 0, "right": 0}
    for a, b in tubes:
        dr = b // SIZE - a // SIZE
        dc = b % SIZE - a % SIZE
        if dr < 0:
            direction["up"] += 1
        elif dr > 0:
            pass
        elif dc < 0:
            direction["left"] += 1
        elif dc > 0:
            direction["right"] += 1
    for name, n in direction.items():
        if n >= 4:
            tags.add("many_" + name)
    return frozenset(tags)


# Names for fresh boards only, in order, skipping every shipped name. Written by hand in the
# tone of the shipped names (not NAME_FIRST x NAME_SECOND recombinations).
FRESH_NAMES = [
    "Quiet Mercury", "Gentle Degrees", "Frost Measure", "Slow Gradient", "Glass Thermals",
    "Morning Degrees", "Brass Measure", "Pale Reading", "Tallow Warmth", "Winter Mercury",
    "Cellar Chill", "Harbor Warmth", "Thin Glass Line", "Sunlit Rise", "Hearth Heat",
    "Rising Column", "Cool Morning", "Still Air", "Warm Orchard", "Evening Reading",
    "Silver Rise", "Kettle Heat", "Orchard Frost", "Lamp Warmth", "Kind Gradient",
    "Patient Mercury", "Lantern Degrees", "River Thermal", "Pebble Warmth", "Copper Drift",
    "Mossy Climb", "Thaw Line", "Last Frost", "Dew Point", "Clear Sky Rise",
    "Garden Gradient", "Tallow Degrees", "Harvest Warmth", "Hollow Glass", "Dusky Mercury",
    "Juniper Chill", "Maple Mercury", "Velvet Thermal", "Opal Gradient", "Saffron Heat",
    "Indigo Degrees", "Tin Mercury", "Ember Glass", "Amber Climb", "Pewter Drift",
    "Cedar Thaw", "Quill Warmth", "North Glass", "Bright Column", "Kindly Thermal",
    "Soft Gradient", "Wide Mercury", "Honey Climb", "Mild Degrees", "Slate Thaw",
]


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


def same_picture(a, b):
    return a is not None and (a["tubes"] == b["tubes"] or (a["rows"] == b["rows"] and a["cols"] == b["cols"]))


def schedule(pool):
    """Greedy, deterministic board order that meets the idea and breather schedule.

    Board 1 is the easiest board without idea tags, and no later board is easier than
    it, so board 1 is among the three easiest (L6).
    """
    first_effort = min(b["effort"] for b in pool if not b["tags"])
    pool = [b for b in pool if b["effort"] >= first_effort]
    efforts = sorted(b["effort"] for b in pool)

    def ramp(slot):
        q = 0.05 + 0.85 * (slot - 1) / (COUNT - 1)
        return efforts[int(q * (len(efforts) - 1))]

    def dist(b, target):
        return abs(math.log(b["effort"]) - math.log(target))

    left = list(pool)
    chosen = []
    introduced = []
    last_intro = 1
    # The ramp never falls between boards: a non-breather board's target is at least the solver
    # effort of the last non-breather board, so no board is much harder than the five after it.
    # Breathers are exempt: they are forced low on purpose.
    floor_effort = 0
    for slot in range(1, COUNT + 1):
        seen = set(introduced)
        prev = chosen[-1] if chosen else None
        target = ramp(slot)
        if slot not in BREATHERS and slot != 1:
            target = max(target, floor_effort)
        if slot == 1:
            cands = [b for b in left if not b["tags"]]
            key = lambda b: b["effort"]
        elif slot in INTRO:
            pick_tag, cands = None, []
            for tag in IDEA_ORDER:
                if tag in seen:
                    continue
                cands = [b for b in left if tag in b["tags"] and b["tags"] <= seen | {tag}]
                if cands:
                    pick_tag = tag
                    break
            if pick_tag is None:
                raise SystemExit("no candidate introduces an idea at board %d" % slot)
            introduced.append(pick_tag)
            last_intro = slot
            key = lambda b: (same_picture(prev, b), dist(b, target))
        elif slot in BREATHERS:
            target = 0.8 * sum(b["effort"] for b in chosen[-4:]) / 4.0
            cands = [b for b in left if b["tags"] <= seen]
            key = lambda b: (same_picture(prev, b), dist(b, target))
        else:
            cands = [b for b in left if b["tags"] <= seen]
            recent = introduced[-1] if introduced else None
            fresh = slot - last_intro <= 2
            key = lambda b: (same_picture(prev, b), not (fresh and recent is not None and recent in b["tags"]), dist(b, target))
        if not cands:
            raise SystemExit("no candidate left at board %d" % slot)
        pick = min(cands, key=key)
        left.remove(pick)
        chosen.append(pick)
        if slot not in BREATHERS and slot != 1:
            floor_effort = pick["effort"]
    return chosen


def check_plan(final):
    """Idea and breather schedule (mirrors tests/test_level_plan.gd)."""
    tag_counts = [len(b["tags"]) for b in final]
    assert tag_counts[0] == min(tag_counts), "board 1 must have the fewest tags"
    seen = set()
    new_slots = []
    for i, b in enumerate(final, 1):
        new = set(b["tags"]) - seen
        assert len(new) <= 1, "board %d adds %d new tags" % (i, len(new))
        if new:
            new_slots.append((i, new.pop()))
            seen.add(new_slots[-1][1])
    prev = 1
    for i, _ in new_slots[:-1]:
        assert i - prev <= 12, "gap before board %d is %d" % (i, i - prev)
        prev = i
    assert new_slots[-1][0] >= COUNT - 12, "last idea at board %d" % new_slots[-1][0]
    return new_slots


def check_breathers(entries):
    """Board 1 is among the three easiest; each breather is below the mean of the four
    boards before it and below the board after it."""
    scores = [difficulty(e) for e in entries]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        assert 4 * scores[b] < sum(scores[b - 4:b]), "breather %d not below the mean of the four before" % p
        assert scores[b] < scores[b + 1], "breather %d not below the next board" % p
    return scores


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


def build():
    rng = random.Random(SEED)
    pool = []
    seen = set()
    for board in BASE:
        ok, reason = verify(board)
        if not ok:
            raise SystemExit("shipped board %s fails: %s" % (board["name"], reason))
        key = canonical(board["tubes"], board["rows"], board["cols"], board["solution"])
        if key in seen:
            continue
        seen.add(key)
        board = dict(board, effort=difficulty(board))
        pool.append(board)
    extra = build_pool(rng, 2500)
    for board in extra:
        key = canonical(board["tubes"], board["rows"], board["cols"], board["solution"])
        if key not in seen:
            seen.add(key)
            pool.append(board)
    for board in pool:
        board["tags"] = ideas_of(board)
    chosen = schedule(pool)
    taken = {b["name"] for b in BASE}
    names = iter(make_names(rng, COUNT, taken))
    final = []
    for board in chosen:
        if "name" not in board:
            board = dict(board, name=next(names))
        final.append(board)
    return final


def main():
    final = build()
    check_final(final)
    slots = check_plan(final)
    scores = check_breathers(final)
    print("idea schedule (board: new tag): " + ", ".join("%d: %s" % s for s in slots), file=sys.stderr)
    print("breathers at: " + ", ".join("%d(%d)" % (p, scores[p - 1]) for p in BREATHERS), file=sys.stderr)
    print("difficulty (nodes) min=%d max=%d" % (min(scores), max(scores)), file=sys.stderr)
    print("levels=%d, runway %d-%d minutes at 4-%d min per board" % (
        COUNT, COUNT * 4, COUNT * MINUTES_PER_BOARD, MINUTES_PER_BOARD), file=sys.stderr)
    text = factory_text(final)
    if "--write" in sys.argv:
        FACTORY.write_text(text)
        print("wrote %s" % FACTORY, file=sys.stderr)
    else:
        sys.stdout.write(text)


def fresh_main(argv):
    """--fresh SEED [--count N] [--out PATH]: new verified boards that are not shipped.

    Uses the same pool builder and verify() as shipped boards. Writes nothing under
    games/; --out writes JSON only to the path the caller gives. Uses existing names,
    tubes and totals only (no new hand-written content).
    """
    seed = int(argv[argv.index("--fresh") + 1])
    count = int(argv[argv.index("--count") + 1]) if "--count" in argv else 20
    out_path = argv[argv.index("--out") + 1] if "--out" in argv else None
    start = time.time()
    shipped = build()
    shipped_keys = {canonical(b["tubes"], b["rows"], b["cols"], b["solution"]) for b in shipped}
    taken = {b["name"] for b in shipped}
    rng = random.Random(seed)
    made = []
    seen = set()
    rejected_shipped = 0
    for board in build_pool(rng, 2500):
        if len(made) == count:
            break
        key = canonical(board["tubes"], board["rows"], board["cols"], board["solution"])
        if key in shipped_keys:
            rejected_shipped += 1
            continue
        if key in seen:
            continue
        seen.add(key)
        made.append(board)
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    pool = [name for name in FRESH_NAMES if name not in taken]
    if len(pool) < len(made):
        raise SystemExit("not enough unused fresh names: need %d, have %d" % (len(made), len(pool)))
    names = pool[:len(made)]
    boards = []
    for board, name in zip(made, names):
        boards.append({"name": name, "tubes": board["tubes"], "rows": board["rows"],
                       "cols": board["cols"], "solution": board["solution"]})
    verified = sum(1 for b in boards if verify(b)[0])
    shipped_duplicates = sum(1 for b in boards
        if canonical(b["tubes"], b["rows"], b["cols"], b["solution"]) in shipped_keys)
    if out_path:
        with open(out_path, "w") as handle:
            json.dump({"seed": seed, "boards": boards}, handle, indent=1)
    print("shipped boards rejected as duplicates: %d" % rejected_shipped, file=sys.stderr)
    print("FRESH thermometer-studio seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%d" % (
        seed, len(boards), verified, shipped_duplicates, round(time.time() - start)))
    return 0 if len(boards) == count and verified == count and shipped_duplicates == 0 else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv:
        raise SystemExit(fresh_main(sys.argv))
    main()
