#!/usr/bin/env python3
"""Generate and verify Kropki Pairs levels (stdlib only, deterministic).

Puzzle model (matches games/kropki-pairs/scripts/rules.gd):
  - 4x4 grid, cells indexed row-major 0..15, digits 1..4. Board size is fixed at 4x4
    (rules.gd rejects any other size), so there is no size idea.
  - Each row and each column holds 1..4 exactly once (Latin square).
  - givens: [cell, digit] pairs. A board may have none.
  - dots: [a, b, kind] with a < b and b adjacent to a (b == a + 1 in the same
    row, or b == a + 4 in the same column). "W" means |va - vb| == 1,
    "B" means max == 2 * min. Edges without a dot are unconstrained.

Uniqueness is proven exhaustively: all 576 Latin squares of order 4 are
enumerated, each clue is turned into a bitset over those squares, and a level
is accepted only when exactly one square satisfies every clue. The stored
reference solution is that square.

Level plan (N = 120 boards, the same checks as scripts/level_plan.gd and
tests/test_level_plan.gd):
  - Ideas are board features computed from the board data by `tags_of()`. Each
    idea is introduced on one board (INTRO), used again on the next two boards
    (test), then mixed with earlier ideas. No board adds more than one new idea.
  - A new idea arrives at least every 12 boards and the last one falls at or after
    board N - 12.
  - Breathers (QA checklist L6) are boards 9, 18, ..., 117. Difficulty is solver
    effort from `difficulty()`: the number of legal partial placements a row-major
    backtracking search makes over the whole board (no early stop). A breather
    scores below the mean of the four boards before it and below the board after.
    Board 1 is among the three easiest boards.

Usage:
  python3 tools/levelgen/kropki-pairs.py          # verify the generated plan and print the report
  python3 tools/levelgen/kropki-pairs.py --write  # also rewrite COUNT and FIXTURES
                                                  # in scripts/level_factory.gd
"""
import itertools
import json
import math
import random
import re
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "kropki-pairs" / "scripts" / "level_factory.gd"
SEED = 20261129
N = 4
CELLS = N * N
TARGET_COUNT = 120
MAX_GAP = 12
MINUTES_PER_BOARD = 5
RUNWAY_TARGET_MINUTES = 600

EXISTING_NAMES = [
    "Pebble Dots", "Morning Pairs", "Soft Algebra",
    "Black and White", "Dotted Path", "Twelve Small Stars",
]

# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = list(range(9, TARGET_COUNT, 9))

NAMES = [
    "Harbor Lamp", "Clover Step", "Quiet Brook", "Paper Kite", "Tallow Gate",
    "Sparrow Row", "Amber Yard", "Willow Pier", "Juniper Bend", "Copper Lane",
    "Bramble Hill", "North Orchard", "Lantern Rise", "Stone Meadow", "Feather Path",
    "Morning Quill", "Tidy Garden", "Harvest Moon", "Nutmeg Court", "Fjord Steps",
    "Velvet Ferry", "Cobalt Bridge", "Hazel Corner", "Ivy Terrace", "Ember Walk",
    "Maple Ridge", "Gentle Tide", "Pearl Lock", "Saddle Hill", "Cedar Hollow",
    "Bluebell Lane", "Foxglove Yard", "Sunny Ledge", "Thimble Pass", "Mossy Bridge",
    "Lighthouse Row", "Wren Meadow", "Dove Harbor", "Wheat Field", "Ferry Light",
    "Pine Hollow", "Rosehip Gate", "Starling Way", "Cove Garden", "Oak Landing",
    "Puddle Lane", "Kettle Court", "Birch Terrace", "Snowdrop Path", "Honeycomb Hall",
    "Mint Street", "Reed Bank", "Juno Quay", "Calm Harbor",
]

NEW_NAMES = [
    "Alder Field", "Bay Window", "Cricket Lane", "Dune Path", "Elm Corner",
    "Fern Gully", "Glen Post", "Hollyhock Way", "Iris Bank", "Kingfisher Quay",
    "Larkspur Hill", "Marigold Row", "Nettle Way", "Orchard Gate", "Plum Terrace",
    "Quince Court", "Rowan Bridge", "Sage Meadow", "Tansy Road", "Upland Farm",
    "Violet Glen", "Yarrow Field", "Zinnia Path", "Acorn Hill", "Beacon Cove",
    "Cinder Walk", "Driftwood Pier", "Eider Bay", "Flint Hollow", "Gull Point",
    "Heron Mill", "Ivory Steps", "Jasper Lane", "Kestrel Ridge", "Lilac Yard",
    "Mallow Cross", "Nightjar Lane", "Otter Pool", "Pebble Cove", "Quarry Path",
    "Rush Island", "Sorrel Court", "Tern Quay", "Umber Field", "Vesper Lane",
    "Wagtail Way", "Amber Hollow", "Brook Corner", "Chestnut Row", "Dapple Hill",
    "Estuary Walk", "Thistle Lane", "Gorse Common", "Hawthorn Gate", "Ironbark Way",
    "Juniper Path", "Kelp Cove", "Lantern Quay", "Mistral Bay", "Nook Garden",
]

# Plain names of the ideas a board can add. Keys must match the tags in tags_of().
IDEA_NAMES = {
    "white": "white dots: neighbouring digits differ by one",
    "black": "black dots: one digit is double the other",
    "bare": "no givens: the board starts from dots alone",
    "center": "a dot joining two central squares",
    "border": "a dot running along the outer edge",
    "junction": "a square touched by three dots",
    "meet": "a square where a white and a black dot meet",
    "dense": "ten or more dots",
    "corner": "a given digit in a corner square",
    "three_givens": "three or more given digits",
    "sparse": "five or fewer dots",
    "very_dense": "thirteen or more dots",
}

# Board number at which each idea is introduced (1-based). The first new idea (black)
# arrives on board 2; gaps are 11 boards (10 for the last), so the last idea (board 111)
# falls inside the last 12 boards.
INTRO = {
    1: "white",
    2: "black",
    13: "border",
    24: "dense",
    35: "center",
    46: "junction",
    57: "meet",
    68: "corner",
    79: "three_givens",
    90: "very_dense",
    101: "sparse",
    111: "bare",
}
TEST_BOARDS_AFTER_INTRO = 2
NAMES_ALL = EXISTING_NAMES + NAMES + NEW_NAMES
assert len(NAMES_ALL) == TARGET_COUNT, len(NAMES_ALL)
assert len(set(NAMES_ALL)) == TARGET_COUNT, "names must be distinct"

CORNERS = {0, 3, 12, 15}
CENTRE = {5, 6, 9, 10}
DIFFICULTY_START = 60.0
DIFFICULTY_END = 260.0
POOL_PER_SLOT = 200
FIRST_BOARD_POOL = 2000
TRIES_PER_SLOT = 60000


def latin_squares():
    """All 576 4x4 Latin squares as flat lists of 16 digits."""
    rows = list(itertools.permutations(range(1, N + 1)))
    out = []

    def extend(prefix):
        if len(prefix) == N:
            out.append([v for row in prefix for v in row])
            return
        for row in rows:
            if all(row[c] != prev[c] for prev in prefix for c in range(N)):
                extend(prefix + [row])

    extend([])
    return out


SQUARES = latin_squares()
assert len(SQUARES) == 576, len(SQUARES)
ALL_BITS = (1 << len(SQUARES)) - 1

PAIRS = []  # every legal dot slot: (a, b) with a < b adjacent
for r in range(N):
    for c in range(N):
        i = r * N + c
        if c + 1 < N:
            PAIRS.append((i, i + 1))
        if r + 1 < N:
            PAIRS.append((i, i + N))
assert len(PAIRS) == 24


def dot_ok(square, a, b, kind):
    x, y = square[a], square[b]
    if kind == "W":
        return abs(x - y) == 1
    return max(x, y) == 2 * min(x, y)


def bitset(predicate):
    bits = 0
    for i, square in enumerate(SQUARES):
        if predicate(square):
            bits |= 1 << i
    return bits


DOT_MASK = {(a, b, k): bitset(lambda sq, a=a, b=b, k=k: dot_ok(sq, a, b, k))
            for a, b in PAIRS for k in ("W", "B")}
GIVEN_MASK = {(c, v): bitset(lambda sq, c=c, v=v: sq[c] == v)
              for c in range(CELLS) for v in range(1, N + 1)}


def solutions_bits(givens, dots):
    mask = ALL_BITS
    for c, v in givens:
        mask &= GIVEN_MASK[(c, v)]
    for a, b, k in dots:
        mask &= DOT_MASK[(a, b, k)]
    return mask


def popcount(x):
    return bin(x).count("1")


def solution_count(givens, dots):
    return popcount(solutions_bits(givens, dots))


def satisfies_direct(square, givens, dots):
    """Independent check written from the rules, not from the bitsets."""
    rows_ok = all(sorted(square[r * N:(r + 1) * N]) == [1, 2, 3, 4] for r in range(N))
    cols_ok = all(sorted(square[c::N]) == [1, 2, 3, 4] for c in range(N))
    givens_ok = all(square[c] == v for c, v in givens)
    dots_ok = all(dot_ok(square, a, b, k) for a, b, k in dots)
    return rows_ok and cols_ok and givens_ok and dots_ok


def _transforms():
    fns = [
        lambda r, c: (r, c), lambda r, c: (c, r),
        lambda r, c: (r, N - 1 - c), lambda r, c: (N - 1 - r, c),
        lambda r, c: (N - 1 - r, N - 1 - c), lambda r, c: (c, N - 1 - r),
        lambda r, c: (N - 1 - c, r), lambda r, c: (N - 1 - c, N - 1 - r),
    ]
    maps = []
    for f in fns:
        table = []
        for i in range(CELLS):
            r, c = divmod(i, N)
            rr, cc = f(r, c)
            table.append(rr * N + cc)
        maps.append(table)
    return maps


TRANSFORMS = _transforms()


def canonical(givens, dots):
    """Smallest encoding over the 8 grid symmetries (rotations and reflections)."""
    best = None
    for t in TRANSFORMS:
        d = tuple(sorted((min(t[a], t[b]), max(t[a], t[b]), k) for a, b, k in dots))
        g = tuple(sorted((t[c], v) for c, v in givens))
        key = (d, g)
        if best is None or key < best:
            best = key
    return best


def is_border(a, b):
    ra, ca = divmod(a, N)
    rb, cb = divmod(b, N)
    return (ra == rb and ra in (0, N - 1)) or (ca == cb and ca in (0, N - 1))


def tags_of(entry):
    """Ideas a board uses, computed from its data. Mirrors scripts/level_plan.gd."""
    tags = set()
    dots = entry["dots"]
    givens = entry["givens"]
    if "W" in {k for _, _, k in dots}:
        tags.add("white")
    if "B" in {k for _, _, k in dots}:
        tags.add("black")
    if not givens:
        tags.add("bare")
    if any(int(c) in CORNERS for c, _ in givens):
        tags.add("corner")
    if len(givens) >= 3:
        tags.add("three_givens")
    if len(dots) >= 10:
        tags.add("dense")
    if len(dots) >= 13:
        tags.add("very_dense")
    if len(dots) <= 5:
        tags.add("sparse")
    if any(a in CENTRE and b in CENTRE for a, b, _ in dots):
        tags.add("center")
    if any(is_border(a, b) for a, b, _ in dots):
        tags.add("border")
    degree = defaultdict(int)
    kinds_at = defaultdict(set)
    for a, b, k in dots:
        for cell in (a, b):
            degree[cell] += 1
            kinds_at[cell].add(k)
    if any(d >= 3 for d in degree.values()):
        tags.add("junction")
    if any(len(s) == 2 for s in kinds_at.values()):
        tags.add("meet")
    return tags


def _fits(a, b, k, degree, kinds_at, allowed):
    """True when adding dot (a, b, k) does not bring in an idea that is not allowed yet."""
    if is_border(a, b) and "border" not in allowed:
        return False
    if a in CENTRE and b in CENTRE and "center" not in allowed:
        return False
    if "junction" not in allowed and (degree[a] >= 2 or degree[b] >= 2):
        return False
    if "meet" not in allowed:
        for cell in (a, b):
            if kinds_at[cell] and k not in kinds_at[cell]:
                return False
    return True


def _choose_givens(rng, allowed, required):
    if "bare" in required:
        return 0
    if "bare" in allowed and rng.random() < 0.3:
        return 0
    if "three_givens" in required or ("three_givens" in allowed and rng.random() < 0.25):
        return rng.choice([3, 4])
    return rng.choice([1, 2])


def _choose_dots(rng, allowed, required):
    lo, hi = 6, 14
    if "sparse" in required:
        lo, hi = 4, 5
    if "dense" in required:
        lo, hi = 10, 15
    if "very_dense" in required:
        lo, hi = 13, 18
    if "dense" not in allowed and "dense" not in required:
        hi = min(hi, 9)
    if "very_dense" not in allowed:
        hi = min(hi, 12)
    return rng.randint(lo, hi)


def _gen_candidate(rng, allowed, n_givens, n_dots):
    """One unique candidate using only ideas in `allowed`, or None."""
    square = rng.choice(SQUARES)
    cells = list(range(CELLS))
    if "corner" not in allowed:
        cells = [c for c in cells if c not in CORNERS]
    givens = [(c, square[c]) for c in sorted(rng.sample(cells, n_givens))] if n_givens else []
    kinds_ok = ["W"] + (["B"] if "black" in allowed else [])
    opts = []
    for a, b in PAIRS:
        ks = [k for k in kinds_ok if dot_ok(square, a, b, k)]
        if ks:
            opts.append((a, b, rng.choice(ks)))
    rng.shuffle(opts)
    dots = []
    used = set()
    degree = defaultdict(int)
    kinds_at = defaultdict(set)
    mask = solutions_bits(givens, [])
    for a, b, k in opts:
        if popcount(mask) == 1:
            break
        nxt = mask & DOT_MASK[(a, b, k)]
        if nxt == mask or not _fits(a, b, k, degree, kinds_at, allowed):
            continue
        mask = nxt
        dots.append((a, b, k))
        used.add((a, b))
        degree[a] += 1
        degree[b] += 1
        kinds_at[a].add(k)
        kinds_at[b].add(k)
    if popcount(mask) != 1:
        return None
    # Pad with further true clues; a true clue never breaks uniqueness.
    for a, b, k in opts:
        if len(dots) >= n_dots:
            break
        if (a, b) in used or not _fits(a, b, k, degree, kinds_at, allowed):
            continue
        dots.append((a, b, k))
        used.add((a, b))
        degree[a] += 1
        degree[b] += 1
        kinds_at[a].add(k)
        kinds_at[b].add(k)
    dots.sort()
    return {"givens": [[c, v] for c, v in givens],
            "dots": [[a, b, k] for a, b, k in dots],
            "solution": list(square)}


def difficulty(entry):
    """Solver effort: legal partial placements in a row-major backtracking search.

    Cells are filled 0..15 in order and digits 1..4 are tried ascending. A digit is
    legal when it repeats no digit in its row or column, matches a given on its cell,
    and satisfies every dot whose later cell it fills. Every legal placement counts one
    node. The search runs over the whole board (no early stop).
    games/kropki-pairs/tests/test_breathers.gd counts the same nodes.
    """
    givens = {int(c): int(v) for c, v in entry["givens"]}
    dots_at = {}
    for a, b, kind in entry["dots"]:
        dots_at.setdefault(int(b), []).append((int(a), kind))
    grid = [0] * CELLS
    nodes = 0

    def dot_holds(x, y, kind):
        if kind == "W":
            return abs(x - y) == 1
        return max(x, y) == 2 * min(x, y)

    def place(i):
        nonlocal nodes
        if i == CELLS:
            return
        r, c = divmod(i, N)
        for v in range(1, N + 1):
            if any(grid[r * N + k] == v for k in range(c)):
                continue
            if any(grid[k * N + c] == v for k in range(r)):
                continue
            if i in givens and givens[i] != v:
                continue
            grid[i] = v
            if not all(dot_holds(grid[a], v, kind) for a, kind in dots_at.get(i, [])):
                grid[i] = 0
                continue
            nodes += 1
            place(i + 1)
            grid[i] = 0

    place(0)
    return nodes


def target_difficulty(number):
    """Smooth ramp from DIFFICULTY_START to DIFFICULTY_END, with breather and intro dips."""
    base = DIFFICULTY_START * (DIFFICULTY_END / DIFFICULTY_START) ** ((number - 1) / (TARGET_COUNT - 1))
    if number == 1:
        return 1.0  # the easiest candidate wins
    if number in BREATHERS:
        return base * 0.75
    if number in INTRO:
        return base * 0.8
    return base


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


def pick_board(rng, number, seen):
    allowed, required = plan_for(number)
    target = target_difficulty(number)
    wide = number == 1 or number in BREATHERS  # these need the easiest candidate
    pool = FIRST_BOARD_POOL if wide else POOL_PER_SLOT
    best = None
    best_gap = None
    accepted = 0
    for _ in range(TRIES_PER_SLOT):
        if accepted >= pool:
            break
        n_givens = _choose_givens(rng, allowed, required)
        n_dots = _choose_dots(rng, allowed, required)
        entry = _gen_candidate(rng, allowed, n_givens, n_dots)
        if entry is None:
            continue
        tags = tags_of(entry)
        if not (tags <= allowed and required <= tags):
            continue
        key = canonical([tuple(g) for g in entry["givens"]], [tuple(d) for d in entry["dots"]])
        if key in seen:
            continue
        accepted += 1
        nodes = difficulty(entry)
        gap = abs(math.log(nodes / target))
        if best_gap is None or gap < best_gap:
            best, best_gap = (entry, key, nodes), gap
    return best


def build_plan(seed=SEED):
    """Generate all TARGET_COUNT boards in order. Returns (entries, scores)."""
    rng = random.Random(seed)
    seen = set()
    entries = []
    scores = []
    for number in range(1, TARGET_COUNT + 1):
        picked = pick_board(rng, number, seen)
        if picked is None:
            sys.exit(f"could not build board {number} (ideas {sorted(plan_for(number)[0])})")
        entry, key, nodes = picked
        seen.add(key)
        entry = {"name": NAMES_ALL[number - 1], "givens": entry["givens"],
                 "dots": entry["dots"], "solution": entry["solution"]}
        entries.append(entry)
        scores.append(nodes)
    return entries, scores


def verify_boards(entries):
    assert len(entries) == TARGET_COUNT, f"expected {TARGET_COUNT} boards, found {len(entries)}"
    names = [e["name"] for e in entries]
    assert len(set(names)) == len(names), "duplicate names"
    keys = set()
    for number, e in enumerate(entries, start=1):
        givens = [tuple(g) for g in e["givens"]]
        dots = [tuple(d) for d in e["dots"]]
        count = solution_count(givens, dots)
        assert count == 1 and satisfies_direct(e["solution"], givens, dots), \
            f"board {number} {e['name']} is not uniquely solvable"
        key = canonical(givens, dots)
        assert key not in keys, f"board {number} repeats an earlier board under symmetry"
        keys.add(key)


def verify_plan(entries, scores):
    """Same checks as tests/test_level_plan.gd and tests/test_breathers.gd."""
    tags = [tags_of(e) for e in entries]
    seen = set()
    intro_boards = []
    for number, t in enumerate(tags, start=1):
        new = t - seen
        assert len(new) <= 1, f"board {number} adds more than one idea: {sorted(new)}"
        if new:
            intro_boards.append((number, new.pop()))
        seen |= t
    assert len(tags[0]) <= min(len(t) for t in tags[1:]), "board 1 must have the fewest ideas"
    gaps = [b - a for (a, _), (b, _) in zip(intro_boards, intro_boards[1:])]
    assert all(g <= MAX_GAP for g in gaps), f"idea gap above {MAX_GAP}: {gaps}"
    assert intro_boards[-1][0] >= TARGET_COUNT - MAX_GAP, "last idea arrives too early"
    assert all(tag in IDEA_NAMES for _, tag in intro_boards), "idea without a name"
    for number, tag in intro_boards:
        for follow in range(number + 1, min(number + TEST_BOARDS_AFTER_INTRO, TARGET_COUNT) + 1):
            assert tag in tags[follow - 1], f"idea {tag} from board {number} is not reused on board {follow}"
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        before = sum(scores[b - 4:b])
        assert 4 * scores[b] < before and scores[b] < scores[b + 1], f"no breather at board {p}"
    return intro_boards


def fixture_text(entry):
    return json.dumps(entry, separators=(",", ":"), ensure_ascii=False)


# The FIXTURES constant ends at the closing bracket right before the next function.
FIXTURES_RE = r"const FIXTURES: Array = (\[.*?\])\s*\n(?=static func)"


def fixtures_block(entries):
    lines = [fixture_text(e) for e in entries]
    return "const FIXTURES: Array = [\n" + ",\n".join(lines) + "\n]"


FRESH_DEFAULT_COUNT = 20
FRESH_ATTEMPT_LIMIT = 400000


def shipped_fixtures() -> list[dict]:
    """Shipped boards, read from the FIXTURES list in level_factory.gd (one JSON object a line)."""
    text = FACTORY.read_text()
    start = text.index("const FIXTURES: Array = [") + len("const FIXTURES: Array = [")
    end = text.index("\n]", start)
    boards = []
    for line in text[start:end].split("\n"):
        line = line.strip().rstrip(",")
        if line.startswith("{"):
            boards.append(json.loads(line))
    return boards


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Lantern Cross", "Dovecote Hill", "Honey Square", "Chapel Dots", "Plum Lattice",
    "Orchard Grid", "Pebble Court", "Willow Rows", "Mill Terrace", "Thimble Ring",
    "Harbour Line", "Clover Plot", "Gable Field", "Kiln Square", "Heron Bend",
    "Quiet Quarter", "Cobble Steps", "Juniper Court", "Lark Plot", "Tallow Row",
    "Sable Lattice", "Ember Square", "Linen Grid", "Otter Terrace", "Brook Lines",
    "Sparrow Court", "Cedar Rounds", "Hazel Plot", "Foxglove Cross", "Quince Field",
    "Thrush Square", "Basket Grid", "Ferry Terrace", "Gilded Rows", "Maple Court",
    "Pewter Plot", "Rooftop Lattice", "Garden Ring", "Wicket Square", "Barley Row",
    "Stone Lattice", "Mossy Court", "Velvet Rings", "Quarry Dots", "Bramble Cross",
    "Silver Plot", "Marsh Square", "Sage Terrace", "Lilac Rows", "Dune Court",
    "Pilgrim Grid", "Nutmeg Square", "Tern Lattice", "Ivy Plot", "Copper Court",
    "Snowdrop Rows", "Beacon Square", "Heath Lattice", "Kettle Ring", "Driftwood Grid",
]


def fresh_main(argv):
    """--fresh SEED [--count N] [--out PATH]: new verified boards that are not shipped boards.

    Same candidate builder and checks as the shipped boards (exactly one solution, rules
    satisfied, distinct under the 8 symmetries). The idea schedule and breather rule do not
    apply to fresh boards. Writes nothing under games/.
    """
    import argparse
    import time

    parser = argparse.ArgumentParser(prog="kropki-pairs.py --fresh")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=FRESH_DEFAULT_COUNT)
    parser.add_argument("--out", type=Path, default=None)
    args = parser.parse_args(argv)
    if args.count < 1:
        raise SystemExit("--count must be at least 1")
    if args.out is not None:
        target = args.out.resolve()
        games = (ROOT / "games").resolve()
        if games in target.parents or target == games:
            raise SystemExit("--out must not point into games/")

    started = time.monotonic()
    shipped = shipped_fixtures()
    shipped_keys = {canonical([tuple(g) for g in e["givens"]], [tuple(d) for d in e["dots"]])
                    for e in shipped}
    rng = random.Random(args.fresh)
    allowed = set(IDEA_NAMES)   # every idea is allowed: fresh boards need not follow the plan
    required: set[str] = set()
    seen = set(shipped_keys)    # shipped layouts are never generated again
    chosen: list[dict] = []
    attempts = 0
    while len(chosen) < args.count and attempts < FRESH_ATTEMPT_LIMIT:
        attempts += 1
        n_givens = _choose_givens(rng, allowed, required)
        n_dots = _choose_dots(rng, allowed, required)
        entry = _gen_candidate(rng, allowed, n_givens, n_dots)
        if entry is None:
            continue
        key = canonical([tuple(g) for g in entry["givens"]], [tuple(d) for d in entry["dots"]])
        if key in seen:
            continue
        seen.add(key)
        chosen.append(entry)
    made = len(chosen)
    print("fresh: %d attempts, %d candidates" % (attempts, made), file=sys.stderr)

    verified: list[dict] = []
    for entry in chosen:
        givens = [tuple(g) for g in entry["givens"]]
        dots = [tuple(d) for d in entry["dots"]]
        if solution_count(givens, dots) != 1 or not satisfies_direct(entry["solution"], givens, dots):
            print("reject (verify)", file=sys.stderr)
            continue
        verified.append(entry)

    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates")
        raise SystemExit(1)
    shipped_names = set(NAMES_ALL) | {e["name"] for e in shipped}
    name_pool = [name for name in FRESH_NAMES if name not in shipped_names]
    if len(name_pool) < len(verified):
        print("not enough unused fresh names: need %d, have %d" % (len(verified), len(name_pool)))
        raise SystemExit(1)
    for entry, name in zip(verified, name_pool):
        entry["name"] = name

    shipped_duplicates = sum(
        1 for e in verified
        if canonical([tuple(g) for g in e["givens"]], [tuple(d) for d in e["dots"]]) in shipped_keys)
    if args.out is not None:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(json.dumps(verified, indent=1) + "\n")
        print("wrote %s" % args.out, file=sys.stderr)

    seconds = time.monotonic() - started
    print("FRESH kropki-pairs seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (args.fresh, made, len(verified), shipped_duplicates, seconds))
    ok = made == len(verified) == args.count and shipped_duplicates == 0
    raise SystemExit(0 if ok else 1)


def main():
    if "--fresh" in sys.argv:
        fresh_main(sys.argv[1:])
        return
    write = "--write" in sys.argv

    entries, scores = build_plan()
    verify_boards(entries)
    intro_boards = verify_plan(entries, scores)

    print("idea schedule (board: new idea):")
    for number, tag in intro_boards:
        print(f"  {number:3d}: {tag} ({IDEA_NAMES[tag]})")
    print("breathers: " + ", ".join(f"{p}({scores[p - 1]})" for p in BREATHERS))
    print("difficulty (board: nodes): " + ", ".join(f"{i + 1}: {s}" for i, s in enumerate(scores)))
    minutes = TARGET_COUNT * MINUTES_PER_BOARD
    print(f"runway: {TARGET_COUNT} boards x {MINUTES_PER_BOARD} min = {minutes} min")
    print(f"total boards: {TARGET_COUNT}")

    if write:
        text = FACTORY.read_text()
        new_text = re.sub(r"const COUNT: int = \d+", f"const COUNT: int = {TARGET_COUNT}", text)
        new_text = re.sub(FIXTURES_RE, lambda _: fixtures_block(entries) + "\n", new_text, count=1, flags=re.S)
        new_text = re.sub(r"^## Original 4x4 Latin/Kropki positive-dot variant, \w+ unique fixtures\.",
                          "## Original 4x4 Latin/Kropki positive-dot variant, one hundred twenty unique fixtures.",
                          new_text, count=1, flags=re.M)
        FACTORY.write_text(new_text)
        print(f"wrote {FACTORY}")


if __name__ == "__main__":
    main()
