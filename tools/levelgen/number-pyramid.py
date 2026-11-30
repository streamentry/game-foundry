#!/usr/bin/env python3
"""Generate and verify Number Pyramid levels (stdlib only, deterministic).

Puzzle model (matches games/number-pyramid/scripts/rules.gd):
  - Four bottom stones x0..x3, each an integer 1..9.
  - Stones 4..9 are sums of the two stones directly below them:
      4 = x0+x1, 5 = x1+x2, 6 = x2+x3, 7 = 4+5, 8 = 5+6, 9 = 7+8.
  - clues: [position, value] pairs with unique positions (at least three).
    A clue on a bottom stone (0..3) fixes that stone; a clue above shows a sum.

Uniqueness is proven exhaustively: all 6561 bottom tuples are enumerated, each
clue becomes a bitset over those tuples, and a level is accepted only when
exactly one tuple satisfies every clue. The stored reference solution is that
tuple. Every level is then re-counted by a plain loop that does not use the
bitsets, and its clues are re-checked against the rules.

Duplicates are rejected up to the pyramid's left-right reflection.

Ideas (QL5/G6, see DESIGN.md § Level plan): ideas_of() gives a board's idea tags
from its clue data only. The GDScript twin is games/number-pyramid/scripts/level_plan.gd;
both must agree. The schedule below introduces one idea at a time, at least every
12 boards, and the last one at or after board N - 12.

Breathers (QA L6): boards 9, 18, ..., 198 score below the mean of the four boards
before them and below the board after them.

Usage:
  python3 tools/levelgen/number-pyramid.py           # generate, verify, print the report
  python3 tools/levelgen/number-pyramid.py --write   # also rewrite COUNT and FIXTURES
  python3 tools/levelgen/number-pyramid.py --fresh 20261201 --count 20   # new boards only (L8)
                                                     # in scripts/level_factory.gd
"""
import itertools
import json
import math
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "number-pyramid" / "scripts" / "level_factory.gd"
SEED = 20261129
TARGET_COUNT = 200
BREATHER_STEP = 9
BREATHERS = [BREATHER_STEP * k for k in range(1, TARGET_COUNT // BREATHER_STEP + 1)]
MAX_GAP = 12
# Score curve: a geometric ramp from SCORE_START (board 1) to SCORE_END (last board).
SCORE_START = 12.0
SCORE_END = 130.0
# Left-right reflection of the stone indices (bottom reversed, row sums mirrored).
MIRROR = [3, 2, 1, 0, 6, 5, 4, 8, 7, 9]
TUPLES = list(itertools.product(range(1, 10), repeat=4))
ALL_BITS = (1 << len(TUPLES)) - 1
#: Last bottom stone (index 0..3) a stone's value depends on. A clue is checked as soon
#: as that digit is placed in the backtracking search below.
DEPTH_OF = [0, 1, 2, 3, 1, 2, 3, 2, 3, 3]

# ---------------------------------------------------------------- ideas
IDEA_NAMES = {
    "one_bottom": "One foundation digit printed",
    "four_clues": "Four printed clues in all",
    "mid": "A sum printed on the middle row",
    "mid_all": "All three middle-row sums printed",
    "row2": "A sum printed on the second row from the top",
    "apex": "The top stone printed",
    "two_bottom": "Two foundation digits printed",
    "five_clues": "Five printed clues in all",
    "three_bottom": "Three foundation digits printed",
    "six_clues": "Six printed clues in all",
    "outer_pair": "Both end foundation stones printed",
    "row2_both": "Both second-row sums printed",
    "small_mid": "A middle-row sum of 4 or less",
    "big_mid": "A middle-row sum of 15 or more",
    "big_row2": "A second-row sum of 30 or more",
    "big_apex": "A top sum of 50 or more",
    "apex_small": "A top sum of 20 or less",
    "nine_bottom": "A foundation digit of 9 printed",
    "bottom_one": "A foundation digit of 1 printed",
    "seven_clues": "Seven printed clues in all",
    "no_bottom": "No foundation digit printed; all four come from the sums",
}
#: Ideas board 1 uses (the smallest set: one chain of sums with one foundation digit).
BASE_IDEAS = ["four_clues", "one_bottom", "mid", "mid_all"]
#: Ideas introduced after board 1, in order. Each one needs the ideas listed before it.
INTRO_ORDER = [
    "two_bottom", "row2", "apex", "five_clues", "three_bottom", "six_clues",
    "outer_pair", "row2_both", "small_mid", "big_mid", "big_row2", "big_apex",
    "apex_small", "bottom_one", "nine_bottom", "seven_clues", "no_bottom",
]
DENSITY = {4: "four_clues", 5: "five_clues", 6: "six_clues", 7: "seven_clues"}
BOTTOM_COUNT = {0: "no_bottom", 1: "one_bottom", 2: "two_bottom", 3: "three_bottom"}
#: Boards that introduce an idea. The first one comes on board 2 (the gentlest idea, the
#: second printed foundation digit). The rest are spaced evenly from there to board N - 8,
#: so no gap exceeds MAX_GAP and the last one lands at N - MAX_GAP or later (QA L5/G6).
#: With 16 ideas after board 1, the last could not reach N - 12 from board 2 (2 + 15 * 12
#: = 182), which is why a 17th idea (bottom_one) exists.
INTRO_BOARDS = {}
for _k, _idea in enumerate(INTRO_ORDER):
    _board = 2 + round(_k * (TARGET_COUNT - 8 - 2) / (len(INTRO_ORDER) - 1))
    INTRO_BOARDS[_board] = _idea
ALL_IDEAS = set(BASE_IDEAS) | set(INTRO_ORDER)


def ideas_of(clues):
    """Idea tags of a board, from its printed clues (mirrors level_plan.gd ideas_in)."""
    pos = {p: v for p, v in clues}
    tags = set()
    tags.add(DENSITY[len(clues)])
    bottoms = [p for p in pos if p < 4]
    tags.add(BOTTOM_COUNT[len(bottoms)])
    if any(p in pos for p in (4, 5, 6)):
        tags.add("mid")
    if all(p in pos for p in (4, 5, 6)):
        tags.add("mid_all")
    if any(p in pos for p in (7, 8)):
        tags.add("row2")
    if all(p in pos for p in (7, 8)):
        tags.add("row2_both")
    if 9 in pos:
        tags.add("apex")
    if 0 in pos and 3 in pos:
        tags.add("outer_pair")
    if any(pos[p] <= 4 for p in (4, 5, 6) if p in pos):
        tags.add("small_mid")
    if any(pos[p] >= 15 for p in (4, 5, 6) if p in pos):
        tags.add("big_mid")
    if any(pos[p] >= 30 for p in (7, 8) if p in pos):
        tags.add("big_row2")
    if 9 in pos and pos[9] >= 50:
        tags.add("big_apex")
    if 9 in pos and pos[9] <= 20:
        tags.add("apex_small")
    if any(pos[p] == 9 for p in bottoms):
        tags.add("nine_bottom")
    if any(pos[p] == 1 for p in bottoms):
        tags.add("bottom_one")
    return tags


# ---------------------------------------------------------------- puzzle model
def stones(bottom):
    """All ten stones of the pyramid, in the same order as rules.gd values()."""
    x0, x1, x2, x3 = bottom
    row1 = [x0 + x1, x1 + x2, x2 + x3]
    row2 = [row1[0] + row1[1], row1[1] + row1[2]]
    return [x0, x1, x2, x3] + row1 + row2 + [row2[0] + row2[1]]


TABLE = [stones(t) for t in TUPLES]


def _build_masks():
    masks = {}
    for i, row in enumerate(TABLE):
        bit = 1 << i
        for p, v in enumerate(row):
            masks[(p, v)] = masks.get((p, v), 0) | bit
    return masks


MASK = _build_masks()


def solution_bits(clues):
    bits = ALL_BITS
    for p, v in clues:
        bits &= MASK.get((p, v), 0)
    return bits


def brute_force_count(clues):
    """Plain loop over every bottom tuple; does not use the bitsets."""
    return sum(1 for row in TABLE if all(row[p] == v for p, v in clues))


def satisfies_rules(bottom, clues):
    """Direct check from the rules: digits 1..9 and every printed clue matches."""
    if len(bottom) != 4 or any(not 1 <= v <= 9 for v in bottom):
        return False
    row = stones(bottom)
    return all(row[p] == v for p, v in clues)


def canonical(clues):
    """Smallest encoding of a clue set over left-right reflection."""
    straight = tuple(sorted((p, v) for p, v in clues))
    mirrored = tuple(sorted((MIRROR[p], v) for p, v in clues))
    return min(straight, mirrored)


def difficulty(clues):
    """Solver effort: legal partial placements in a bottom-up backtracking search.

    The four bottom digits are tried in order x0..x3, values 1..9 ascending. A digit is
    legal when every printed clue whose stone is now fully determined holds. Each legal
    placement counts one node. The search runs over the whole tree (no early stop).
    games/number-pyramid/tests/test_breathers.gd counts the same nodes.
    """
    by_depth = [[] for _ in range(4)]
    for p, v in clues:
        by_depth[DEPTH_OF[p]].append((p, v))
    x = [0, 0, 0, 0]
    nodes = 0

    def place(i):
        nonlocal nodes
        if i == 4:
            return
        for v in range(1, 10):
            x[i] = v
            row = stones(x)
            if all(row[p] == w for p, w in by_depth[i]):
                nodes += 1
                place(i + 1)
        x[i] = 0

    place(0)
    return nodes


def score_target(number):
    """Gentle geometric ramp in solver effort for 1-based board `number`."""
    frac = (number - 1) / (TARGET_COUNT - 1)
    return SCORE_START * (SCORE_END / SCORE_START) ** frac


def sample_board(rng, number, allowed, intro, seen, prev4, low_floor):
    """A random unique board with allowed idea tags, the intro idea (if any) and a score
    in the band for `number`. Breathers must beat the mean of the four boards before.

    The band tightens around the score curve first; if the idea and uniqueness limits
    leave no board in it, the band widens step by step (the step is returned)."""
    target = score_target(number)
    if number == 1:
        bands = [(4, max(4, target))]
    elif number in BREATHERS:
        bands = [(4, max(4, 0.5 * target))]
    else:
        bands = [(max(5, low_floor, lo_f * target), hi_f * target)
                 for lo_f, hi_f in BANDS]
    for step, (lo, hi) in enumerate(bands):
        for _ in range(400000):
            total = rng.choice([4, 5, 6, 7])
            bottom_count = rng.choice([0, 1, 2, 3])
            if total - bottom_count > 6:
                continue
            bottoms = rng.sample(range(4), bottom_count)
            others = rng.sample(range(4, 10), total - bottom_count)
            positions = sorted(bottoms + others)
            values = stones(list(rng.choice(TUPLES)))
            clues = [(p, values[p]) for p in positions]
            tags = ideas_of(clues)
            if not tags <= allowed or (intro and intro not in tags):
                continue
            key = canonical(clues)
            if key in seen:
                continue
            if solution_bits(clues).bit_count() != 1:
                continue
            score = difficulty(clues)
            if not lo <= score <= hi:
                continue
            if number in BREATHERS and len(prev4) == 4 and not 4 * score < sum(prev4):
                continue
            return clues, score, step
    raise SystemExit(f"could not build board {number} (intro={intro})")


WIDENED = []
#: (low, high) multipliers of the score target, tightest first.
BANDS = [(0.8, 1.25), (0.6, 1.6), (0.4, 2.5), (0.0, 1e9)]


def build_boards(seed=SEED):
    rng = random.Random(seed)
    seen = set()
    boards = []
    scores = []
    allowed = set(BASE_IDEAS)
    for number in range(1, TARGET_COUNT + 1):
        intro = INTRO_BOARDS.get(number)
        if number == 1:
            allowed_now, intro = set(BASE_IDEAS), None
        else:
            allowed_now = allowed | ({intro} if intro else set())
        prev4 = scores[-4:]
        floor = 0
        if number - 1 in BREATHERS:
            floor = scores[-1] + 1
        clues, score, step = sample_board(rng, number, allowed_now, intro, seen, prev4, floor)
        if step:
            WIDENED.append((number, step))
        if number == 1:
            assert ideas_of(clues) == set(BASE_IDEAS), "board 1 must use exactly the base ideas"
        seen.add(canonical(clues))
        allowed = allowed_now
        boards.append(clues)
        scores.append(score)
    return boards, scores


def spike_positions(scores):
    """0-based boards that are ramp spikes (QA L4): score > max(1.25 * next, next + 1),
    where next is the maximum score of the five boards after it."""
    found = []
    for z in range(len(scores) - 5):
        nxt = max(scores[z + 1:z + 6])
        if scores[z] > max(1.25 * nxt, nxt + 1):
            found.append(z)
    return found


def redraw_board(boards, scores, z, seed):
    """A new board for 0-based z under the ramp ceiling from its next five boards. The number,
    name, intro idea, allowed ideas, breather floor and uniqueness rules stay as in
    sample_board(). Among the first valid draws it keeps the score closest to the ramp target.
    Returns (clues, score) or None."""
    number = z + 1
    nxt = max(scores[z + 1:z + 6])
    ceiling = max(1.25 * nxt, nxt + 1)
    allowed = set(BASE_IDEAS) | {tag for n, tag in INTRO_BOARDS.items() if n <= number}
    intro = INTRO_BOARDS.get(number)
    low = max(5, scores[z - 1] + 1 if (z >= 1 and number - 1 in BREATHERS) else 5)
    others = {canonical(b) for j, b in enumerate(boards) if j != z}
    target = score_target(number)
    rng = random.Random(seed * 1000 + number)
    found = []
    for _ in range(400000):
        total = rng.choice([4, 5, 6, 7])
        bottom_count = rng.choice([0, 1, 2, 3])
        if total - bottom_count > 6:
            continue
        bottoms = rng.sample(range(4), bottom_count)
        others_pos = rng.sample(range(4, 10), total - bottom_count)
        positions = sorted(bottoms + others_pos)
        values = stones(list(rng.choice(TUPLES)))
        clues = [(p, values[p]) for p in positions]
        tags = ideas_of(clues)
        if not tags <= allowed or (intro and intro not in tags):
            continue
        if canonical(clues) in others:
            continue
        if solution_bits(clues).bit_count() != 1:
            continue
        score = difficulty(clues)
        if low <= score <= ceiling:
            found.append((abs(score - target), clues, score))
            if len(found) >= 40:
                break
    if not found:
        return None
    _gap, clues, score = min(found, key=lambda f: f[0])
    return clues, score


def repair_spikes(boards, scores, tries=30):
    """Replaces each spike board by a redrawn board, only when the spike count falls and
    check_plan() and check_breathers() still pass. Boards keep their number and name."""
    for _round in range(10):
        spikes = spike_positions(scores)
        if not spikes:
            break
        progressed = False
        for z in spikes:
            before = len(spike_positions(scores))
            for seed in range(tries):
                drawn = redraw_board(boards, scores, z, seed)
                if drawn is None:
                    continue
                clues, score = drawn
                trial_b = boards[:z] + [clues] + boards[z + 1:]
                trial_s = scores[:z] + [score] + scores[z + 1:]
                if len(spike_positions(trial_s)) >= before:
                    continue
                try:
                    check_plan(trial_b)
                    check_breathers(trial_s)
                except AssertionError:
                    continue
                boards, scores = trial_b, trial_s
                progressed = True
                break
        if not progressed:
            break
    return boards, scores


def solve_bottom(clues):
    """The unique bottom tuple for a board (exhaustive, checked by verify_file)."""
    bits = solution_bits(clues)
    assert bits.bit_count() == 1, "board must have exactly one solution"
    return list(TUPLES[(bits & -bits).bit_length() - 1])


def idea_schedule(boards):
    """Board numbers (1-based) that add a tag not seen before, and the tag."""
    seen = set()
    schedule = []
    for number, clues in enumerate(boards, start=1):
        new = ideas_of(clues) - seen
        assert len(new) <= 1 or number == 1, f"board {number} adds {sorted(new)}"
        for tag in sorted(new):
            schedule.append((number, tag))
        seen |= ideas_of(clues)
    return schedule


def check_plan(boards):
    """QL5/G6 checks, mirrored by tests/test_level_plan.gd."""
    # Board 1 uses the base ideas only (4). Some later boards use 3 (five clues, three
    # foundation digits, two middle sums), so "fewest" is relaxed to "at most the base".
    assert ideas_of(boards[0]) == set(BASE_IDEAS), "board 1 must use the base ideas only"
    assert len(BASE_IDEAS) == 4
    schedule = idea_schedule(boards)
    introduced = [n for n, _ in schedule if n > 1]
    assert introduced[0] in (2, 3), f"first new idea on board {introduced[0]}, needs 2 or 3"
    last = introduced[-1]
    gaps = [b - a for a, b in zip([1] + introduced, introduced)]
    assert max(gaps) <= MAX_GAP, f"gap {max(gaps)} > {MAX_GAP}"
    assert last >= TARGET_COUNT - MAX_GAP, f"last idea at {last}"
    for _, tag in schedule:
        assert tag in IDEA_NAMES, f"no name for {tag}"
    return schedule, gaps


def check_breathers(scores):
    """Board 1 is among the 3 easiest; each breather scores below the mean of the four
    boards before it and below the board after it (compared as 4*s < sum)."""
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        assert 4 * scores[b] < sum(scores[b - 4:b]) and scores[b] < scores[b + 1], (
            "no breather at board %d" % p)


def verify_file(entries):
    """Every stored board is unique, has exactly one solution and matches the rules."""
    assert len(entries) == TARGET_COUNT, "expected %d boards" % TARGET_COUNT
    names = [fx["name"] for fx in entries]
    assert len(set(names)) == len(names), "duplicate names in file"
    keys = set()
    for num, fx in enumerate(entries, start=1):
        clues = [tuple(c) for c in fx["clues"]]
        assert brute_force_count(clues) == 1, f"board {num} {fx['name']} not unique"
        assert satisfies_rules(fx["solution"], clues), f"board {num} reference fails"
        key = canonical(clues)
        assert key not in keys, f"board {num} duplicates an earlier one"
        keys.add(key)


NAME_ADJECTIVES = [
    "Granite", "Copper", "Quiet", "Brick", "Slate", "Cobble", "Ridge", "Garden", "Pebble",
    "Oak", "Lantern", "Hill", "Morning", "Apple", "Tidy", "Sunlit", "Mosaic", "Clover",
    "Bridge", "Harbor", "Autumn", "Velvet", "Thimble", "Wheat", "Foxglove", "Kettle",
    "Brook", "Juniper", "Compass", "Sunset", "Honey", "Cedar", "Willow", "Starling",
    "Maple", "Wren", "Dovecote", "Peppercorn", "Orchard", "Summit", "Ferry", "Thatch",
    "Chestnut", "Meadow", "Hazel", "Pine", "Birch", "Linen", "Plum", "Heron",
]
NAME_NOUNS = [
    "Base", "Courses", "Stones", "Steps", "Piles", "Layers", "Tiers", "Stack", "Floor",
    "Path", "Yard", "Columns", "Lines", "Walls", "Rows",
]


def make_names(count, seed=SEED):
    combos = [f"{a} {n}" for a in NAME_ADJECTIVES for n in NAME_NOUNS]
    assert len(combos) >= count, "not enough name combinations"
    return random.Random(seed + 1).sample(combos, count)


def fixture_text(name, clues, solution):
    entry = {"name": name, "clues": [list(c) for c in clues], "solution": solution}
    return json.dumps(entry, separators=(",", ":"), ensure_ascii=False)


# The FIXTURES constant ends at the closing bracket right before the next function.
FIXTURES_RE = r"const FIXTURES:Array=(\[.*?\])\n(?=static func)"

SLUG = "number-pyramid"
GAMES_DIR = ROOT / "games"


def shipped_entries():
    """The boards currently shipped in level_factory.gd (read from the file)."""
    match = re.search(FIXTURES_RE, FACTORY.read_text(), re.S)
    assert match, "FIXTURES block not found"
    return json.loads(match.group(1))


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Quarry Terrace", "Flint Courses", "Milestone Row", "Chalk Tiers", "Alder Stack",
    "Cistern Steps", "Hearth Layers", "Pantry Floor", "Dovetail Walls", "Tile Columns",
    "Anvil Stack", "Mason Rows", "Lime Courses", "Sandstone Piles", "Ember Steps",
    "Parapet Tiers", "Bramble Stack", "Larch Layers", "Ivy Floor", "Marble Rows",
    "Tallow Walls", "Rafter Yard", "Iron Courses", "Mortar Stack", "Bell Tiers",
    "Abbey Steps", "Pilgrim Stones", "Basket Piles", "Plover Layers", "Dune Courses",
    "Shingle Floor", "Heather Yard", "Kiln Columns", "Ash Stones", "Dune Rows",
    "Thistle Piles", "Lark Steps", "Tern Stack", "Moss Courses", "Cairn Layers",
    "Dune Stones", "Hollow Tiers", "Glacier Rows", "Pewter Steps", "Pearl Stack",
    "Garnet Walls", "Opal Courses", "Quarry Piles", "Sundial Tiers", "Sorrel Stones",
    "Fallow Layers", "Mill Courses", "Tanner Steps", "Gilt Stack", "Lichen Walls",
    "Chapel Stones", "Gable Rows",
    "Pottery Courses", "Hedge Terraces", "Chapel Layers", "Gatehouse Rows"
]


def fresh_boards(seed, count):
    """Up to `count` new unique boards from `seed`, rejecting every shipped board.

    Uses the same sampler and checks as the shipped boards (unique solution, rules,
    canonical duplicates). The idea schedule is not followed: all ideas are allowed,
    and boards are spread along the score curve. Stops early if the sampler gives up.
    """
    shipped = shipped_entries()
    shipped_keys = {canonical([tuple(c) for c in fx["clues"]]) for fx in shipped}
    shipped_names = {fx["name"] for fx in shipped}
    rng = random.Random(seed)
    seen = set(shipped_keys)
    spread = [2 + round(k * (TARGET_COUNT - 3) / max(1, count - 1)) for k in range(count)]
    made = []
    for number in spread:
        if number in BREATHERS:
            number += 1
        try:
            clues, score, _ = sample_board(rng, number, set(ALL_IDEAS), None, seen, [], 0)
        except SystemExit:
            break
        seen.add(canonical(clues))
        made.append((clues, score))
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    name_pool = [name for name in FRESH_NAMES if name not in shipped_names]
    if len(name_pool) < len(made):
        raise SystemExit("not enough unused fresh names: need %d, have %d" % (len(made), len(name_pool)))
    names = name_pool[:len(made)]
    return [{"name": n, "clues": [list(c) for c in b], "solution": solve_bottom(b)}
            for n, (b, _) in zip(names, made)], shipped_keys


def fresh_main(argv):
    """`--fresh SEED [--count N] [--out PATH]`: new boards only, never written to games/."""
    import argparse
    import time
    parser = argparse.ArgumentParser(prog="number-pyramid.py --fresh")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=20)
    parser.add_argument("--out", type=Path, default=None)
    args = parser.parse_args(argv)
    if args.out is not None and GAMES_DIR.resolve() in args.out.resolve().parents:
        parser.error("--out must not point inside games/")
    started = time.time()
    entries, shipped_keys = fresh_boards(args.fresh, args.count)
    made = len(entries)
    verified = 0
    keys = set()
    for fx in entries:
        clues = [tuple(c) for c in fx["clues"]]
        key = canonical(clues)
        ok = (brute_force_count(clues) == 1 and satisfies_rules(fx["solution"], clues)
              and key not in shipped_keys and key not in keys)
        keys.add(key)
        verified += ok
    shipped_duplicates = sum(1 for fx in entries
                             if canonical([tuple(c) for c in fx["clues"]]) in shipped_keys)
    if args.out is not None:
        args.out.write_text(json.dumps(entries, indent=1, ensure_ascii=False) + "\n")
    seconds = round(time.time() - started, 1)
    print(f"FRESH {SLUG} seed={args.fresh} made={made} verified={verified} "
          f"shipped_duplicates={shipped_duplicates} seconds={seconds}")
    return 0 if made == verified == args.count else 1


def main():
    if "--fresh" in sys.argv:
        sys.exit(fresh_main(sys.argv[1:]))
    write = "--write" in sys.argv
    boards, scores = build_boards()
    boards, scores = repair_spikes(boards, scores)
    if spike_positions(scores):
        raise SystemExit("ramp spikes remain at boards %s" % [z + 1 for z in spike_positions(scores)])
    solutions = [solve_bottom(b) for b in boards]
    entries = [{"name": n, "clues": [list(c) for c in b], "solution": s}
               for n, b, s in zip(make_names(TARGET_COUNT), boards, solutions)]
    verify_file(entries)
    for num, (fx, clues) in enumerate(zip(entries, boards), start=1):
        assert satisfies_rules(fx["solution"], clues), f"board {num} rules"
    check_breathers(scores)
    schedule, gaps = check_plan(boards)

    print("board: score, idea tags (new ideas marked *)")
    new_at = dict(schedule)
    for num, (clues, score) in enumerate(zip(boards, scores), start=1):
        mark = f"  NEW {new_at[num]}" if num in new_at else ""
        print(f"{num:3d} score={score:4d} clues={len(clues)} {sorted(ideas_of(clues))}{mark}")
    print("idea schedule (board: idea):")
    print(", ".join(f"{n}: {t}" for n, t in schedule))
    print("max gap between introductions:", max(gaps))
    print("breathers at", BREATHERS)
    print("breather scores", [scores[p - 1] for p in BREATHERS])
    print(f"total boards: {TARGET_COUNT}")
    print("boards built with a widened score band (board, step):", WIDENED)

    if write:
        text = FACTORY.read_text()
        block = "[\n" + ",\n".join(
            fixture_text(fx["name"], b, fx["solution"]) for fx, b in zip(entries, boards)
        ) + "\n]"
        new_text = re.sub(r"const COUNT:int=\d+", f"const COUNT:int={TARGET_COUNT}",
                          text, count=1)
        new_text = re.sub(FIXTURES_RE, lambda _m: "const FIXTURES:Array=" + block + "\n",
                          new_text, count=1, flags=re.S)
        new_text = re.sub(r"^## (Sixty|Two hundred) original sum pyramids\.",
                          f"## Two hundred original sum pyramids.", new_text, count=1,
                          flags=re.M)
        FACTORY.write_text(new_text)
        print(f"wrote {FACTORY}")


if __name__ == "__main__":
    main()
