#!/usr/bin/env python3
"""Generate and verify the Skyline Steps boards (levels 1..100).

Stdlib only and deterministic: one fixed seed drives every board, so the same
command always produces the same data.

Board model (matches games/skyline-steps/scripts/rules.gd):
  * 4x4 grid, cell p = row * 4 + col, heights 1..4
  * each row and column is a permutation of 1..4 (a Latin square)
  * side clues: side[0] top, side[1] bottom (per column), side[2] left,
    side[3] right (per row). A clue counts visible buildings; 0 means omitted.
  * givens are fixed cells [cell, height]

Uniqueness is exact: all 576 Latin squares of order 4 are enumerated and every
clue and given is a bitmask over them, so a board is accepted only when exactly
one square matches. Symmetry duplicates are rejected with a canonical key over
the 8 grid symmetries.

Level plan (DESIGN.md § Level plan; checked here and in tests/test_level_plan.gd):
  * Ideas are board features computed by tags_of(), mirrored by
    games/skyline-steps/scripts/level_plan.gd ideas_in(). Board 1 has no idea.
  * Each idea is introduced on one board (INTRO), used again on the next
    REUSE_BOARDS boards, then mixed with earlier ideas.
  * No board adds more than one new idea; a new idea arrives at least every
    MAX_GAP boards and the last one falls at or after board N - MAX_GAP.
  * Breathers (QA checklist L6) are boards 9, 18, ..., 99. Difficulty is solver
    effort from difficulty(): the number of legal partial placements a row-major
    backtracking search makes over the whole board (no early stop). A breather
    scores below the mean of the four boards before it and below the board after.
    Board 1 is among the three easiest boards.
  * Runway: TOTAL_LEVELS * MINUTES_PER_BOARD minutes (about 600).

Usage (from the worktree root):
  python3 tools/levelgen/skyline-steps.py           # verify and print the report
  python3 tools/levelgen/skyline-steps.py --write   # also rewrite COUNT and FIXTURES
                                                    # in scripts/level_factory.gd
  python3 tools/levelgen/skyline-steps.py --fresh SEED [--count N] [--out PATH]
      # L8: N new verified boards (default 20) that are not shipped boards. Uses the same
      # enumeration and uniqueness check; no idea schedule. Writes nothing under games/.
      # Prints one final FRESH line; exit 0 only when made == verified == N.
"""
import itertools
import json
import math
import random
import re
import sys
import time
from pathlib import Path

SEED = 20261129
TOTAL_LEVELS = 100
MAX_GAP = 12
REUSE_BOARDS = 2
MINUTES_PER_BOARD = 6
RUNWAY_TARGET_MINUTES = 600
BREATHERS = list(range(9, TOTAL_LEVELS + 1, 9))  # 9, 18, ..., 99
RAMP_START = 120.0  # board 1 is the cheapest full-clue board without ideas (about 115)
RAMP_END = 1800.0
BREATHER_FACTOR = 0.6
CENTRE = {5, 6, 9, 10}
ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games/skyline-steps/scripts/level_factory.gd"

# Board number at which each idea is introduced (1-based), easy to hard.
# Clue values 1 and 3 are core: no full-clue board without givens is unique unless it
# uses both (checked with build_candidates), so they are not ideas. Board 1 has none of
# the ideas below.
#
# A clue of 4 and the 1-4 opposite pair are one idea: on full edges a 4 forces a 1 on the
# opposite edge of its line, so the pair never appears apart from a 4 ("clue4" covers both).
INTRO = {
    2: "clue4",
    13: "given",
    24: "clue2_next",
    35: "sparse",
    46: "given_mid",
    57: "givens2",
    68: "given_corner",
    79: "givens3",
    90: "empty_side",
}

# Plain names of the ideas. Keys must match the tags in tags_of().
IDEA_NAMES = {
    "clue4": "a clue of 4: every building in that line shows, with a 1 on the far end",
    "given": "a given height on the board",
    "clue2_next": "a clue of 2 with a given height in its first two squares",
    "sparse": "some edge clues left blank",
    "given_mid": "a given height in the centre",
    "givens2": "two or more given heights",
    "given_corner": "a given height in a corner square",
    "givens3": "three or more given heights",
    "empty_side": "one whole edge with no clues",
}

CORNERS = {0, 3, 12, 15}

NAMES = [
    "Morning Roofs", "Brick Horizon", "Tall Window", "Blue City", "Moonlit Avenue", "One More View",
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
    "Alder Terrace", "Bramley Steps", "Cinder Lane", "Dovetail Row", "Eastgate Court",
    "Fennel Roof", "Gaslight Row", "Hazel Tower", "Indigo Quay", "Jetty Lane",
    "Kestrel Steps", "Larch Gate", "Marble Walk", "Nettle Court", "Orchid Lane",
    "Pewter Roof", "Quarry Steps", "Rowan Quay", "Sandbar Lane", "Thrush Tower",
    "Umbrella Row", "Valley Steps", "Willow Court", "Yew Terrace", "Zephyr Lane",
    "Anchor Court", "Bluestone Row", "Cedar Steps", "Dune Tower", "Ember Quay",
    "Fountain Lane", "Garnet Row", "Heath Steps", "Island Court", "Juniper Lane",
    "Kiln Terrace", "Lark Quay", "Meadow Tower", "Nutmeg Row", "Oyster Steps",
]
assert len(NAMES) == TOTAL_LEVELS, len(NAMES)
assert len(set(NAMES)) == TOTAL_LEVELS, "names must be distinct"


def target_score(number):
    """Gentle geometric ramp; breathers sit well below the ramp."""
    frac = (number - 1) / (TOTAL_LEVELS - 1)
    base = RAMP_START * (RAMP_END / RAMP_START) ** frac
    return base * BREATHER_FACTOR if number in BREATHERS else base


def required_tags(number):
    """The introduced idea on its board, and reused on the next REUSE_BOARDS boards."""
    required = set()
    if number in INTRO:
        required.add(INTRO[number])
    for intro_number, tag in INTRO.items():
        if 1 <= number - intro_number <= REUSE_BOARDS:
            required.add(tag)
    return required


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
NSQ = len(SQUARES)
FULL = (1 << NSQ) - 1
# CLUE_MASK[edge][i][value] and GIVEN_MASK[cell][value]: squares matching that clue or given.
CLUE_MASK = [[[0] * 5 for _ in range(4)] for _ in range(4)]
GIVEN_MASK = [[0] * 5 for _ in range(16)]
for _idx, (_sq, _sides) in enumerate(SQUARES):
    _bit = 1 << _idx
    for _e in range(4):
        for _i in range(4):
            CLUE_MASK[_e][_i][_sides[_e][_i]] |= _bit
    for _cell in range(16):
        GIVEN_MASK[_cell][_sq[_cell]] |= _bit


def solution_count(side, givens):
    mask = FULL
    for e in range(4):
        for i in range(4):
            if side[e][i]:
                mask &= CLUE_MASK[e][i][side[e][i]]
    for cell, value in givens.items():
        mask &= GIVEN_MASK[cell][value]
    return bin(mask).count("1")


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


def near_lines(side):
    """(clue, first two cells from the viewer) for all 16 sight lines."""
    out = []
    for c in range(4):
        out.append((side[0][c], (c, c + 4)))
        out.append((side[1][c], (12 + c, 8 + c)))
    for r in range(4):
        out.append((side[2][r], (4 * r, 4 * r + 1)))
        out.append((side[3][r], (4 * r + 3, 4 * r + 2)))
    return out


def tags_of(side, givens):
    """Idea tags of one board (mirrors scripts/level_plan.gd ideas_in)."""
    tags = set()
    for edge in side:
        for v in edge:
            if v == 4:
                tags.add("clue4")
            if v == 0:
                tags.add("sparse")
        if all(v == 0 for v in edge):
            tags.add("empty_side")
    if givens:
        tags.add("given")
    if len(givens) >= 2:
        tags.add("givens2")
    if len(givens) >= 3:
        tags.add("givens3")
    if any(cell in CENTRE for cell in givens):
        tags.add("given_mid")
    if any(cell in CORNERS for cell in givens):
        tags.add("given_corner")
    for clue, cells in near_lines(side):
        if clue == 2 and any(cell in givens for cell in cells):
            tags.add("clue2_next")
    return tags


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
    done_at = {}
    for c in range(4):
        rays_c = [
            ([r * 4 + c for r in range(4)], side[0][c]),
            ([(3 - r) * 4 + c for r in range(4)], side[1][c]),
        ]
        for cells, clue in rays_c:
            if clue:
                done_at.setdefault(max(cells), []).append((cells, clue))
    for r in range(4):
        rays_r = [
            ([r * 4 + c for c in range(4)], side[2][r]),
            ([r * 4 + (3 - c) for c in range(4)], side[3][r]),
        ]
        for cells, clue in rays_r:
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


def pick_givens(rng, sq, allowed):
    if "given" not in allowed:
        return {}
    roll = rng.random()
    if roll < 0.15:
        count = 0
    elif "givens3" in allowed and roll < 0.35:
        count = 3
    elif "givens2" in allowed and roll < 0.6:
        count = 2
    else:
        count = 1
    pool = [c for c in range(16)
            if (c not in CENTRE or "given_mid" in allowed)
            and (c not in CORNERS or "given_corner" in allowed)]
    return {c: sq[c] for c in rng.sample(pool, count)}


def omit_clues(rng, sides, allowed):
    side = [list(edge) for edge in sides]
    if "empty_side" in allowed and rng.random() < 0.25:
        side[rng.randrange(4)] = [0, 0, 0, 0]
    if "sparse" in allowed and rng.random() < 0.7:
        cells = [(e, i) for e in range(4) for i in range(4) if side[e][i]]
        for e, i in rng.sample(cells, rng.randint(1, 6)):
            side[e][i] = 0
    return side


def build_candidates(rng, allowed, required, seen, want=400, tries_per_square=4):
    found = []
    order = list(range(NSQ))
    rng.shuffle(order)
    for idx in order:
        sq, sides = SQUARES[idx]
        for _ in range(tries_per_square):
            givens = pick_givens(rng, sq, allowed)
            side = omit_clues(rng, sides, allowed)
            if sum(1 for edge in side for v in edge if v) < 5:
                continue
            if solution_count(side, givens) != 1:
                continue
            tags = tags_of(side, givens)
            if not tags <= allowed or not required <= tags:
                continue
            key = canonical(side, givens)
            if key in seen:
                continue
            found.append((idx, side, givens, tags, key))
            break
        if len(found) >= want:
            break
    return found


def generate(rng):
    seen, levels, allowed = set(), [], set()
    for number in range(1, TOTAL_LEVELS + 1):
        if number in INTRO:
            allowed.add(INTRO[number])
        found = build_candidates(rng, allowed, required_tags(number), seen)
        if not found:
            raise SystemExit("could not generate board %d" % number)
        target = math.log(target_score(number))
        best = None
        for item in found:
            idx, side, givens, _tags, key = item
            entry = {"side": side, "givens": [[c, v] for c, v in sorted(givens.items())]}
            score = difficulty(entry)
            distance = abs(math.log(score) - target)
            if best is None or distance < best[0]:
                best = (distance, item, score)
        _distance, (idx, side, givens, _tags, key), _score = best
        seen.add(key)
        levels.append({
            "name": NAMES[number - 1],
            "side": side,
            "givens": [[c, v] for c, v in sorted(givens.items())],
            "solution": list(SQUARES[idx][0]),
        })
    return levels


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


def check_plan(levels):
    """Idea schedule checks, mirrored in tests/test_level_plan.gd."""
    tags_by_board = [tags_of(lv["side"], dict(lv["givens"])) for lv in levels]
    count = len(levels)
    seen, intro = set(), []
    for index, tags in enumerate(tags_by_board):
        new = sorted(tags - seen)
        assert len(new) <= 1, "board %d adds more than one idea %s" % (index + 1, new)
        if new:
            intro.append((index + 1, new[0]))
        seen |= tags
        assert all(t in IDEA_NAMES for t in tags), "board %d has an unnamed idea" % (index + 1)
    assert all(len(tags_by_board[0]) <= len(t) for t in tags_by_board), "board 1 has the fewest ideas"
    for i in range(1, len(intro)):
        gap = intro[i][0] - intro[i - 1][0]
        assert gap <= MAX_GAP, "idea %s follows by %d boards" % (intro[i][1], gap)
    assert intro and intro[-1][0] >= count - MAX_GAP, "last idea too early"
    for number, tag in intro:
        for follow in range(number + 1, min(number + REUSE_BOARDS, count) + 1):
            assert tag in tags_by_board[follow - 1], "idea %s not reused on board %d" % (tag, follow)
    return intro


def report(levels, scores, intro):
    sys.stderr.write("difficulty (board: nodes): " + ", ".join(
        "%d: %d" % (i + 1, s) for i, s in enumerate(scores)) + "\n")
    sys.stderr.write("breathers at: " + ", ".join(
        "%d(%d)" % (p, scores[p - 1]) for p in BREATHERS) + "\n")
    sys.stderr.write("idea schedule: " + ", ".join("%d: %s" % (n, t) for n, t in intro) + "\n")
    sys.stderr.write("runway: %d boards x %d min = %d min\n" % (
        len(levels), MINUTES_PER_BOARD, len(levels) * MINUTES_PER_BOARD))
    for index, level in enumerate(levels):
        sys.stderr.write("L%03d %-20s givens=%d clues=%d\n" % (
            index + 1, level["name"], len(level["givens"]),
            sum(1 for edge in level["side"] for v in edge if v)))
    sys.stderr.write("levels=%d (sizes all 4x4)\n" % len(levels))


# ---- fresh boards (L8) ---------------------------------------------------------------

def shipped_keys():
    """Canonical keys of the shipped boards, read from the FIXTURES block (one entry per line)."""
    text = FACTORY.read_text(encoding="utf-8")
    block = re.search(r"^const FIXTURES: Array = \[\n(.*?)\n\]", text, re.M | re.S)
    assert block, "FIXTURES block not found"
    entries = [json.loads(line.strip().rstrip(",")) for line in block.group(1).split("\n") if line.strip()]
    assert len(entries) == TOTAL_LEVELS, "expected %d shipped boards, found %d" % (TOTAL_LEVELS, len(entries))
    return {canonical(e["side"], {int(c): int(v) for c, v in e["givens"]}) for e in entries}


def verify_fresh(level, key_seen):
    """The exact checks verify() applies to shipped boards, minus names. key_seen holds the
    shipped keys, so a board equal to a shipped one fails here."""
    side, givens, solution = level["side"], dict(level["givens"]), level["solution"]
    try:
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
        key = canonical(side, givens)
        assert key not in key_seen, "equal to a shipped board or repeated"
    except AssertionError as error:
        sys.stderr.write("fresh board rejected: %s\n" % error)
        return False
    return True


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Pigeon Parapet", "Gable Walk", "Dormer Row", "Weathercock", "Attic Steps",
    "Chimney Pots", "Slate Quarter", "Cupola Hill", "Crane Yard", "Lift Shaft Row",
    "Skylight Court", "Terracotta Stair", "Rooftop Lanterns", "Bridge Stair", "Mansard Row",
    "Lamp Terrace", "Parapet Walk", "Turret Lane", "Water Tower Row", "Cable Car Steps",
    "Sundial Quarter", "Brickwork Hill", "Sparrow Ledge", "Kestrel Tower", "Copper Stair",
    "Iron Stair", "Glazier Row", "Rivet Street", "Lantern Court", "Harbour Ledge",
    "Cornice Walk", "Terrace Nine", "Hillside Stacks", "Morning Parapet", "Gantry Steps",
    "Hoist Court", "Garret Row", "Balcony Walk", "Bell Lane", "Orchard Ledge",
    "Rain Gutter Row", "Gutter Lane", "Cloud Stair", "Minaret Steps", "Pergola Row",
    "Stair Eleven", "Tenement Row", "Sunshade Court", "Flagpole Hill", "Dome Terrace",
    "Ropewalk", "Pinnacle Road", "Signal Stair", "Kiln Terrace", "Brewery Heights",
    "Mosaic Steps", "Shutter Row", "Lantern Heights", "Hatchway Lane", "Tower Ladder",
    "Quay Lantern", "Canal Steps", "Foghorn Hill", "Lamp Ledge", "Ridge Walk",
    "Crossbeam Court", "Ironwork Stair", "Dusk Terrace", "Gilded Spire", "Bannister Row",
]


def fresh_main(argv):
    def option(name, default):
        return argv[argv.index(name) + 1] if name in argv else default

    seed = int(option("--fresh", "0"))
    count = int(option("--count", "20"))
    out = option("--out", None)
    if count < 1:
        sys.stderr.write("--count must be at least 1\n")
        return 2
    if out is not None and str(Path(out).resolve()).startswith(str((ROOT / "games").resolve())):
        sys.stderr.write("--out must not point into games/\n")
        return 2

    started = time.time()
    shipped = shipped_keys()
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        sys.stderr.write("FRESH_NAMES contains duplicates\n")
        return 1
    shipped_names = set(NAMES)
    name_pool = [name for name in FRESH_NAMES if name not in shipped_names]
    rng = random.Random(seed)
    found = build_candidates(rng, set(INTRO.values()), set(), shipped, want=max(100, count * 5))
    made, made_keys = [], set()
    for idx, side, givens, tags, key in found:
        if key in made_keys:
            continue
        if len(made) == count:
            break
        made_keys.add(key)
        level = {"side": side, "givens": [[c, v] for c, v in sorted(givens.items())],
                 "solution": list(SQUARES[idx][0])}
        made.append((level, sorted(tags), difficulty({"side": side, "givens": level["givens"]})))
        sys.stderr.write("fresh board %3d nodes %d\n" % (len(made), made[-1][2]))

    boards = []
    verified = 0
    for index, (level, tags, score) in enumerate(made):
        ok = verify_fresh(level, shipped)
        verified += ok
        name = name_pool[index] if index < len(name_pool) else None
        boards.append({"name": name, "side": level["side"], "givens": level["givens"],
                       "solution": level["solution"], "verified": ok, "tags": tags,
                       "nodes": score})
    shipped_duplicates = sum(1 for _level, _tags, _s in made
                             if canonical(_level["side"], dict(_level["givens"])) in shipped)
    named = sum(1 for board in boards if board["name"] is not None)
    name_reuse = sum(1 for board in boards if board["name"] in shipped_names)

    if out is not None:
        Path(out).write_text(json.dumps({"slug": "skyline-steps", "seed": seed,
                                         "boards": boards}, indent=1), encoding="utf-8")
    seconds = time.time() - started
    print("FRESH skyline-steps seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (seed, len(made), verified, shipped_duplicates, seconds))
    ok = (len(made) == verified == count and shipped_duplicates == 0
          and named == len(made) and name_reuse == 0)
    return 0 if ok else 1


def main():
    if "--fresh" in sys.argv:
        sys.exit(fresh_main(sys.argv))
    rng = random.Random(SEED)
    levels = generate(rng)
    names_used, keys = set(), set()
    for level in levels:
        verify(level, names_used, keys)
    scores = check_breathers(levels)
    intro = check_plan(levels)
    report(levels, scores, intro)
    if RUNWAY_TARGET_MINUTES != len(levels) * MINUTES_PER_BOARD:
        sys.stderr.write("note: runway %d min differs from target %d min\n" % (
            len(levels) * MINUTES_PER_BOARD, RUNWAY_TARGET_MINUTES))

    body = ",\n".join("    " + json.dumps({
        "name": lv["name"], "side": lv["side"], "givens": lv["givens"],
        "solution": lv["solution"]}, separators=(",", ":")) for lv in levels)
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
