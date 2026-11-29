#!/usr/bin/env python3
"""Generate and verify the Skyline Steps boards (levels 1..60).

Stdlib only and deterministic: one fixed seed drives every board, so the same
command always produces the same data. Levels 1..6 are the original boards and
are read back verbatim from games/skyline-steps/scripts/level_factory.gd;
levels 7..60 are generated here.

Board model (matches games/skyline-steps/scripts/rules.gd):
  * 4x4 grid, cell p = row * 4 + col, heights 1..4
  * each row and column is a permutation of 1..4 (a Latin square)
  * side clues: side[0] top, side[1] bottom (per column), side[2] left,
    side[3] right (per row). A clue counts visible buildings; 0 means omitted.
  * givens are fixed cells [cell, height]

Uniqueness proof: all 576 Latin squares of order 4 are enumerated and each is
checked against the clues and givens, so the count of solutions is exact.
Puzzles are accepted only when exactly one square matches. Symmetry duplicates
are detected by comparing each board with its 8 grid symmetries.

Ramp (new levels only, by position k = 0..53): givens fall from 1 to 0 and the
number of printed side clues falls from 9 to 6. Board size stays 4x4 because the
rules, save format and UI are fixed to 4x4.

Breathers (QA checklist L6): boards 9, 18, 27, 36, 45, 54 are easier "breather"
boards. Difficulty is solver effort from `difficulty()`: the number of legal
partial placements a row-major backtracking search makes over the whole board
(no early stop). A placement is legal when it repeats no height in its row or
column, matches a given, and completes a sight line whose clue then matches the
visible count. `breather_order()` is a fixed permutation of the 60 boards; names
travel with their boards. games/skyline-steps/tests/test_breathers.gd counts the
same nodes.

Usage (from the worktree root):
  python3 tools/levelgen/skyline-steps.py           # print summary to stderr
  python3 tools/levelgen/skyline-steps.py --write   # regenerate and rewrite level_factory.gd
                                                    # (generated boards and breather order)
  python3 tools/levelgen/skyline-steps.py --reorder # only reorder the 60 FIXTURES already
                                                    # in the file; contents are unchanged
"""
import itertools
import json
import random
import re
import sys
from pathlib import Path

SEED = 20261129
TOTAL_LEVELS = 60
BASE_LEVELS = 6
# The six original boards, in their original order, found by name so the
# generator still works after the breather reorder has moved them.
BASE_NAMES = [
    "Morning Roofs", "Brick Horizon", "Tall Window",
    "Blue City", "Moonlit Avenue", "One More View",
]
# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = [9, 18, 27, 36, 45, 54]
ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games/skyline-steps/scripts/level_factory.gd"

NAMES = [
    "Copper Spire", "Harbour Steps", "Lantern Row", "Quiet Terrace", "Glass Corner",
    "Paper Tower", "Sunrise Block", "Tram Junction", "Clock Court", "Garden Rooftop",
    "Chimney Line", "Pigeon Ledge", "Market Crane", "Evening Arcade", "Stone Bridge",
    "Window Count", "Signal Hill", "Velvet District", "Old Quarter", "Cobalt Gate",
    "Ferry Wharf", "Weather Vane", "Amber Lane", "Nightshift Tower", "Bell Square",
    "Attic Ridge", "River Bend", "Kite Terrace", "Midnight Mast", "Ivy Walk",
    "Tile Crossing", "Pergola Heights", "Coal Yard", "Silver Steeple", "Lamp Post Lane",
    "Brass Dome", "Orchard Tower", "Sail Loft", "Bakery Hill", "Milk Street",
    "Harvest Spire", "Lighthouse Row", "Clockwork Alley", "Fern Terrace", "Pearl Quay",
    "Wren Street", "Mill Pond Court", "Sunday Rooftops", "Hilltop Stacks", "Poplar Avenue",
    "Tower Four Steps", "Glass Harbour", "Westward Steps", "Last Light Block",
]

# Clues printed for a new level at position k (0..53): givens and side-clue count.
def givens_for(k):
    return 1 if k < 18 else 0

def clues_for(k):
    return 9 - (k * 3) // 53


def visible(line):
    tallest, count = 0, 0
    for v in line:
        if v > tallest:
            tallest = v
            count += 1
    return count


def latin_squares():
    perms = list(itertools.permutations(range(1, 5)))
    found = []

    def build(rows):
        if len(rows) == 4:
            found.append(tuple(v for row in rows for v in row))
            return
        for p in perms:
            if all(p[c] not in [r[c] for r in rows] for c in range(4)):
                build(rows + [p])

    build([])
    return found


def sides_of(sq):
    col = lambda c: [sq[r * 4 + c] for r in range(4)]
    row = lambda r: [sq[r * 4 + c] for c in range(4)]
    return [
        [visible(col(c)) for c in range(4)],
        [visible(col(c)[::-1]) for c in range(4)],
        [visible(row(r)) for r in range(4)],
        [visible(row(r)[::-1]) for r in range(4)],
    ]


SQUARES = [(sq, sides_of(sq)) for sq in latin_squares()]


def solution_count(side, givens, limit=2):
    count = 0
    for sq, sides in SQUARES:
        if any(sq[cell] != value for cell, value in givens.items()):
            continue
        ok = True
        for e in range(4):
            for i in range(4):
                if side[e][i] and side[e][i] != sides[e][i]:
                    ok = False
                    break
            if not ok:
                break
        if ok:
            count += 1
            if count >= limit:
                return count
    return count


def rays(side):
    """All 16 sight lines as (ordered cells from the viewer, clue)."""
    out = []
    for c in range(4):
        out.append(([(r, c) for r in range(4)], side[0][c]))
        out.append(([(3 - r, c) for r in range(4)], side[1][c]))
    for r in range(4):
        out.append(([(r, c) for c in range(4)], side[2][r]))
        out.append(([(r, 3 - c) for c in range(4)], side[3][r]))
    return out


SYMMETRIES = [
    lambda r, c: (r, c), lambda r, c: (c, 3 - r), lambda r, c: (3 - r, 3 - c),
    lambda r, c: (3 - c, r), lambda r, c: (r, 3 - c), lambda r, c: (3 - r, c),
    lambda r, c: (c, r), lambda r, c: (3 - c, 3 - r),
]


def canonical(side, givens):
    best = None
    for t in SYMMETRIES:
        ray_key = sorted((tuple(t(*cell) for cell in cells), clue) for cells, clue in rays(side))
        given_key = sorted((t(*divmod(cell, 4)), v) for cell, v in givens.items())
        key = repr((ray_key, given_key))
        if best is None or key < best:
            best = key
    return best


def side_list(side):
    return [list(edge) for edge in side]


def generate(rng, k, seen):
    want_givens, want_clues = givens_for(k), clues_for(k)
    for _attempt in range(20000):
        sq, sides = rng.choice(SQUARES)
        cells = rng.sample(range(16), want_givens)
        givens = {cell: sq[cell] for cell in cells}
        side = side_list(sides)
        if solution_count(side, givens) != 1:
            continue
        slots = [(e, i) for e in range(4) for i in range(4)]
        rng.shuffle(slots)
        count = 16
        for e, i in slots:
            if count <= want_clues:
                break
            kept = side[e][i]
            side[e][i] = 0
            if solution_count(side, givens) == 1:
                count -= 1
            else:
                side[e][i] = kept
        if count != want_clues:
            continue
        key = canonical(side, givens)
        if key in seen:
            continue
        seen.add(key)
        return {"side": side, "givens": sorted(givens.items()), "solution": list(sq)}
    raise SystemExit("could not generate level at position %d" % k)


def read_fixtures():
    text = FACTORY.read_text()
    match = re.search(r"^const FIXTURES: Array = \[\n(.*?)\n\]", text, re.M | re.S)
    if not match:
        raise SystemExit("FIXTURES constant not found in " + str(FACTORY))
    return text, json.loads("[" + match.group(1) + "]")


def load_base():
    _text, items = read_fixtures()
    by_name = {item["name"]: item for item in items}
    missing = [name for name in BASE_NAMES if name not in by_name]
    if missing:
        raise SystemExit("base boards not found: " + ", ".join(missing))
    return [by_name[name] for name in BASE_NAMES]


def difficulty(entry):
    """Solver effort: legal partial placements in a row-major backtracking search.

    Cells 0..15 are filled in order and heights 1..4 are tried ascending. A height
    is legal when it repeats no height in its row or column (cells to the left or
    above are already filled), matches a given on its cell, and, when it completes
    a sight line (the last cell of that line in row-major order), the visible count
    of that line equals its clue. Clue 0 is omitted. Every legal placement counts
    one node. The search runs over the whole board (no early stop).
    games/skyline-steps/tests/test_breathers.gd counts the same nodes.
    """
    side = entry["side"]
    givens = {int(c): int(v) for c, v in entry["givens"]}
    # Sight lines as (cells from the viewer, clue), keyed by their last cell.
    done_at = {}
    for c in range(4):
        rays = [
            ([r * 4 + c for r in range(4)], side[0][c]),
            ([(3 - r) * 4 + c for r in range(4)], side[1][c]),
        ]
        for cells, clue in rays:
            if clue:
                done_at.setdefault(max(cells), []).append((cells, clue))
    for r in range(4):
        rays = [
            ([r * 4 + c for c in range(4)], side[2][r]),
            ([r * 4 + (3 - c) for c in range(4)], side[3][r]),
        ]
        for cells, clue in rays:
            if clue:
                done_at.setdefault(max(cells), []).append((cells, clue))

    grid = [0] * 16
    nodes = 0

    def visible_from_viewer(cells):
        tallest, count = 0, 0
        for cell in cells:
            if grid[cell] > tallest:
                tallest = grid[cell]
                count += 1
        return count

    def place(i):
        nonlocal nodes
        if i == 16:
            return
        r, c = divmod(i, 4)
        for v in range(1, 5):
            if any(grid[r * 4 + k] == v for k in range(c)):
                continue
            if any(grid[k * 4 + c] == v for k in range(r)):
                continue
            if i in givens and givens[i] != v:
                continue
            grid[i] = v
            if not all(visible_from_viewer(cells) == clue for cells, clue in done_at.get(i, [])):
                grid[i] = 0
                continue
            nodes += 1
            place(i + 1)
            grid[i] = 0

    place(0)
    return nodes


def breather_order(levels):
    """Fixed permutation: board 1 is the easiest, breathers take the six next-easiest
    boards, and the remaining boards keep their score order, so each breather drops
    below the boards before and after it. Board 1 keeps its place only when it is
    already among the three easiest boards."""
    count = len(levels)
    scores = [difficulty(level) for level in levels]
    rank = sorted(range(count), key=lambda i: (scores[i], i))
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
        ordered[slot] = levels[idx]
    assert all(e is not None for e in ordered), "every slot filled"
    return ordered


def check_breathers(levels):
    """Board 1 is among the three easiest; each breather is below the mean of the four
    boards before it and below the board after it."""
    scores = [difficulty(level) for level in levels]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        before = sum(scores[b - 4:b]) / 4
        assert scores[b] < before and scores[b] < scores[b + 1], "no breather at board %d" % p
    return scores


def verify(level, name_seen, key_seen):
    side, givens, solution = level["side"], dict(level["givens"]), level["solution"]
    assert len(side) == 4 and all(len(edge) == 4 for edge in side)
    assert all(0 <= v <= 4 for edge in side for v in edge)
    assert sum(1 for edge in side for v in edge if v) >= 5
    for line in range(4):
        assert sorted(solution[line * 4:line * 4 + 4]) == [1, 2, 3, 4]
        assert sorted(solution[line::4]) == [1, 2, 3, 4]
    for cell, v in givens.items():
        assert solution[cell] == v
    assert solution_count(side, givens) == 1, "not unique"
    truth = sides_of(solution)
    for e in range(4):
        for i in range(4):
            assert side[e][i] in (0, truth[e][i]), "clue disagrees with solution"
    assert level["name"] not in name_seen, "duplicate name"
    name_seen.add(level["name"])
    key = canonical(side, givens)
    assert key not in key_seen, "symmetry duplicate"
    key_seen.add(key)


def fixture_text(level):
    return json.dumps(level, separators=(",", ":"))


def main():
    if "--reorder" in sys.argv:
        return reorder_only()
    base = load_base()
    rng = random.Random(SEED)
    keys = set()
    levels = []
    # Existing levels stay verbatim. A later existing copy of an earlier board under
    # rotation/reflection would be replaced (none found in the current base set).
    for index, level in enumerate(base):
        key = canonical(level["side"], dict(level["givens"]))
        if key in keys:
            raise SystemExit("base level %d duplicates an earlier base level" % (index + 1))
        keys.add(key)
        levels.append({"name": level["name"], "side": level["side"],
                       "givens": level["givens"], "solution": level["solution"]})
    names = list(NAMES)
    for k in range(TOTAL_LEVELS - BASE_LEVELS):
        new = generate(rng, k, keys)
        new["name"] = names[k]
        levels.append(new)
    names_used, seen_keys = set(), set()
    for level in levels:
        verify(level, names_used, seen_keys)
    levels = breather_order(levels)
    scores = check_breathers(levels)
    report(levels, scores)

    body = ",\n".join("    " + fixture_text({
        "name": lv["name"], "side": lv["side"], "givens": [list(g) for g in lv["givens"]],
        "solution": lv["solution"]}) for lv in levels)
    fixtures_line = "const FIXTURES: Array = [\n" + body + "\n]"
    if "--write" in sys.argv:
        text = FACTORY.read_text()
        text = re.sub(r"^const COUNT: int = \d+", "const COUNT: int = %d" % TOTAL_LEVELS, text, flags=re.M)
        text = re.sub(r"^const FIXTURES: Array = \[\n.*?\n\]", lambda _m: fixtures_line, text, flags=re.M | re.S)
        FACTORY.write_text(text)
        sys.stderr.write("wrote %s\n" % FACTORY)
    else:
        print(fixtures_line)


def report(levels, scores):
    sys.stderr.write("difficulty (board: nodes): " + ", ".join(
        "%d: %d" % (i + 1, s) for i, s in enumerate(scores)) + "\n")
    sys.stderr.write("breathers at: " + ", ".join(
        "%d(%d)" % (p, scores[p - 1]) for p in BREATHERS) + "\n")
    for index, level in enumerate(levels):
        sys.stderr.write("L%02d %-20s givens=%d clues=%d\n" % (
            index + 1, level["name"], len(level["givens"]),
            sum(1 for edge in level["side"] for v in edge if v)))
    sys.stderr.write("levels=%d (sizes all 4x4)\n" % len(levels))


def reorder_only():
    text, items = read_fixtures()
    assert len(items) == TOTAL_LEVELS, "expected %d boards" % TOTAL_LEVELS
    names_used, seen_keys = set(), set()
    for level in items:
        verify(level, names_used, seen_keys)
    before = sorted(json.dumps(e, sort_keys=True) for e in items)
    ordered = breather_order(items)
    assert before == sorted(json.dumps(e, sort_keys=True) for e in ordered), "contents changed"
    scores = check_breathers(ordered)
    report(ordered, scores)
    body = ",\n".join("    " + fixture_text({
        "name": lv["name"], "side": lv["side"], "givens": lv["givens"],
        "solution": lv["solution"]}) for lv in ordered)
    fixtures_line = "const FIXTURES: Array = [\n" + body + "\n]"
    new_text = re.sub(r"^const FIXTURES: Array = \[\n.*?\n\]", lambda _m: fixtures_line, text, flags=re.M | re.S)
    FACTORY.write_text(new_text)
    sys.stderr.write("reordered %s\n" % FACTORY)


if __name__ == "__main__":
    main()
