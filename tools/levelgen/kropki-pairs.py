#!/usr/bin/env python3
"""Generate and verify Kropki Pairs levels (stdlib only, deterministic).

Puzzle model (matches games/kropki-pairs/scripts/rules.gd):
  - 4x4 grid, cells indexed row-major 0..15, digits 1..4.
  - Each row and each column holds 1..4 exactly once (Latin square).
  - givens: [cell, digit] pairs.
  - dots: [a, b, kind] with a < b and b adjacent to a (b == a + 1 in the same
    row, or b == a + 4 in the same column). "W" means |va - vb| == 1,
    "B" means max == 2 * min. Edges without a dot are unconstrained.

Uniqueness is proven exhaustively: all 576 Latin squares of order 4 are
enumerated, each clue is turned into a bitset over those squares, and a level
is accepted only when exactly one square satisfies every clue. The stored
reference solution is that square.

Breathers (QA checklist L6): boards 9, 18, 27, 36, 45, 54 are easier "breather"
boards. Difficulty is solver effort from `difficulty()`: the number of legal
partial placements a row-major backtracking search makes over the whole board
(no early stop), checking givens and dots as each cell is filled. `breather_order()`
is a fixed permutation of the 60 boards; names travel with their boards.

Usage:
  python3 tools/levelgen/kropki-pairs.py          # verify and print the report
  python3 tools/levelgen/kropki-pairs.py --write  # also rewrite COUNT and FIXTURES
                                                  # in scripts/level_factory.gd
                                                  # (generated boards, breather order)
  python3 tools/levelgen/kropki-pairs.py --reorder
                                                  # only reorder the 60 FIXTURES already
                                                  # in the file; contents are unchanged
"""
import itertools
import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "kropki-pairs" / "scripts" / "level_factory.gd"
SEED = 20261129
N = 4
CELLS = N * N
TARGET_COUNT = 60
EXISTING_COUNT = 6
EXISTING_NAMES = [
    "Pebble Dots", "Morning Pairs", "Soft Algebra",
    "Black and White", "Dotted Path", "Twelve Small Stars",
]

# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = [9, 18, 27, 36, 45, 54]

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

# Clue targets for the new levels, in order: (givens, dots) per level.
# Fewer clues means harder: the board stays 4x4, the ramp comes from clue density.
SCHEDULE = (
    [(3, 6)] * 6
    + [(2, 6)] * 6
    + [(2, 5)] * 6
    + [(1, 5)] * 6
    + [(1, 4)] * 6
    + [(0, 6)] * 6
    + [(0, 5)] * 12
    + [(0, 4)] * 6
)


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


def dot_kinds(square, a, b):
    return [k for k in ("W", "B") if dot_ok(square, a, b, k)]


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


def square_of(mask):
    index = mask.bit_length() - 1
    assert mask == 1 << index, "mask is not a single square"
    return SQUARES[index]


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


def build_candidate(rng, n_givens, n_dots):
    """A random unique puzzle with exactly n_givens givens and n_dots dots, or None."""
    square = rng.choice(SQUARES)
    givens = [(c, square[c]) for c in sorted(rng.sample(range(CELLS), n_givens))]
    options = []
    for a, b in PAIRS:
        kinds = dot_kinds(square, a, b)
        if kinds:
            options.append((a, b, rng.choice(kinds)))
    rng.shuffle(options)
    dots = []
    mask = solutions_bits(givens, dots)
    while popcount(mask) > 1 and options:
        a, b, k = options.pop()
        dots.append((a, b, k))
        mask &= DOT_MASK[(a, b, k)]
    if popcount(mask) != 1 or len(dots) > n_dots:
        return None
    # Pad with further true dots; a true clue can never break uniqueness.
    while len(dots) < n_dots and options:
        a, b, k = options.pop()
        dots.append((a, b, k))
    if len(dots) != n_dots:
        return None
    dots.sort()
    return {"givens": givens, "dots": dots, "solution": square}


def build_level(rng, n_givens, n_dots, seen, tries=60000):
    for _ in range(tries):
        cand = build_candidate(rng, n_givens, n_dots)
        if cand is None:
            continue
        key = canonical(cand["givens"], cand["dots"])
        if key in seen:
            continue
        seen.add(key)
        return cand
    return None


def fixture_text(name, cand):
    entry = {
        "name": name,
        "dots": [[a, b, k] for a, b, k in cand["dots"]],
        "givens": [[c, v] for c, v in cand["givens"]],
        "solution": list(cand["solution"]),
    }
    return json.dumps(entry, separators=(",", ":"), ensure_ascii=False)


# The FIXTURES constant ends at the closing bracket right before the next function.
FIXTURES_RE = r"const FIXTURES: Array = (\[.*?\])\s*\n(?=static func)"


def read_existing():
    text = FACTORY.read_text()
    arr = re.search(FIXTURES_RE, text, re.S)
    assert arr, "FIXTURES block not found"
    return json.loads(arr.group(1)), text


def check_existing(existing):
    report = []
    for i, fx in enumerate(existing):
        givens = [tuple(g) for g in fx["givens"]]
        dots = [tuple(d) for d in fx["dots"]]
        count = solution_count(givens, dots)
        ok = count == 1 and satisfies_direct(fx["solution"], givens, dots)
        report.append((i + 1, fx["name"], count, ok))
    return report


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


def breather_order(entries):
    """Fixed permutation: board 1 is the easiest, breathers take the next easiest.

    The remaining boards keep their score order, so each breather drops below the
    boards before and after it. Board 1 keeps its place only when it is already among
    the three easiest boards.
    """
    count = len(entries)
    scores = [difficulty(e) for e in entries]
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


def read_all_fixtures(text):
    arr = re.search(FIXTURES_RE, text, re.S)
    assert arr, "FIXTURES block not found"
    return json.loads(arr.group(1))


def fixtures_block(entries):
    lines = [json.dumps(e, separators=(",", ":"), ensure_ascii=False) for e in entries]
    return "const FIXTURES: Array = [\n" + ",\n".join(lines) + "\n]"


def verify_entries(entries):
    assert len(entries) == TARGET_COUNT, f"expected {TARGET_COUNT} boards, found {len(entries)}"
    names = [e["name"] for e in entries]
    assert len(set(names)) == len(names), "duplicate names"
    for num, name, count, ok in check_existing(entries):
        assert count == 1 and ok, f"level {num} {name} is not uniquely solvable"


def reorder_only():
    text = FACTORY.read_text()
    entries = read_all_fixtures(text)
    verify_entries(entries)
    before = sorted(json.dumps(e, sort_keys=True) for e in entries)
    ordered = breather_order(entries)
    assert before == sorted(json.dumps(e, sort_keys=True) for e in ordered), "contents changed"
    scores = check_breathers(ordered)
    print("difficulty (board: nodes): " + ", ".join(f"{i + 1}: {s}" for i, s in enumerate(scores)))
    print("breathers at: " + ", ".join(f"{p}({scores[p - 1]})" for p in BREATHERS))
    new_text = re.sub(FIXTURES_RE, lambda _: fixtures_block(ordered) + "\n", text, count=1, flags=re.S)
    FACTORY.write_text(new_text)
    print(f"reordered {FACTORY}")


def main():
    if "--reorder" in sys.argv:
        return reorder_only()
    write = "--write" in sys.argv
    text = FACTORY.read_text()
    all_entries = read_all_fixtures(text)
    existing = [fx for fx in all_entries if fx["name"] in EXISTING_NAMES]
    assert len(existing) == EXISTING_COUNT, "original six not found by name"
    assert len(NAMES) == len(set(NAMES)) == TARGET_COUNT - EXISTING_COUNT
    assert not set(NAMES) & set(EXISTING_NAMES)
    assert len(SCHEDULE) == TARGET_COUNT - EXISTING_COUNT

    existing_report = check_existing(existing)
    for num, name, count, ok in existing_report:
        assert count == 1 and ok, f"existing level {num} {name} is not uniquely solvable"

    rng = random.Random(SEED)
    seen = set()
    for fx in existing:
        seen.add(canonical([tuple(g) for g in fx["givens"]],
                           [tuple(d) for d in fx["dots"]]))
    new_levels = []
    for j, (n_givens, n_dots) in enumerate(SCHEDULE):
        cand = build_level(rng, n_givens, n_dots, seen)
        if cand is None:
            sys.exit(f"could not build level {EXISTING_COUNT + j + 1} "
                     f"with {n_givens} givens and {n_dots} dots")
        new_levels.append((NAMES[j], cand))

    lines = []
    for num, name, count, ok in existing_report:
        lines.append(f"existing {num:2d} {name}: solutions={count} rules_ok={ok}")
    for j, (name, cand) in enumerate(new_levels):
        givens = [(c, v) for c, v in cand["givens"]]
        dots = cand["dots"]
        count = solution_count(givens, dots)
        ok = count == 1 and satisfies_direct(cand["solution"], givens, dots)
        assert ok, f"new level {EXISTING_COUNT + j + 1} failed verification"
        lines.append(
            f"level {EXISTING_COUNT + j + 1:2d} {name}: givens={len(givens)} "
            f"dots={len(dots)} solutions={count} rules_ok={ok}")
    for line in lines:
        print(line)
    print(f"total levels: {EXISTING_COUNT + len(new_levels)}")

    entries = list(existing)
    entries += [json.loads(fixture_text(name, cand)) for name, cand in new_levels]
    ordered = breather_order(entries)
    scores = check_breathers(ordered)
    print("difficulty (board: nodes): " + ", ".join(f"{i + 1}: {s}" for i, s in enumerate(scores)))

    if write:
        new_text = re.sub(r"const COUNT: int = \d+", f"const COUNT: int = {TARGET_COUNT}", text)
        new_text = re.sub(FIXTURES_RE, lambda _: fixtures_block(ordered) + "\n", new_text, count=1, flags=re.S)
        new_text = re.sub(r"^## Original 4x4 Latin/Kropki positive-dot variant, six unique fixtures\.",
                          "## Original 4x4 Latin/Kropki positive-dot variant, sixty unique fixtures.",
                          new_text, count=1, flags=re.M)
        FACTORY.write_text(new_text)
        print(f"wrote {FACTORY}")


if __name__ == "__main__":
    main()
