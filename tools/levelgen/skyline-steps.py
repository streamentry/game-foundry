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

Usage (from the worktree root):
  python3 tools/levelgen/skyline-steps.py           # print summary to stderr
  python3 tools/levelgen/skyline-steps.py --write   # also rewrite level_factory.gd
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


def load_base():
    text = FACTORY.read_text()
    match = re.search(r"^const FIXTURES: Array = \[\n(.*?)\n\]", text, re.M | re.S)
    if not match:
        raise SystemExit("FIXTURES constant not found in " + str(FACTORY))
    items = json.loads("[" + match.group(1) + "]")
    return items[:BASE_LEVELS]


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

    for index, level in enumerate(levels):
        sys.stderr.write("L%02d %-20s givens=%d clues=%d\n" % (
            index + 1, level["name"], len(level["givens"]),
            sum(1 for edge in level["side"] for v in edge if v)))
    sys.stderr.write("levels=%d (sizes all 4x4)\n" % len(levels))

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


if __name__ == "__main__":
    main()
