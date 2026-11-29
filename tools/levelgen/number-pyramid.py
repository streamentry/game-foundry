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

Usage:
  python3 tools/levelgen/number-pyramid.py          # verify and print the report
  python3 tools/levelgen/number-pyramid.py --write  # also rewrite COUNT and FIXTURES
                                                    # in scripts/level_factory.gd
  python3 tools/levelgen/number-pyramid.py --reorder  # reorder FIXTURES to breather
                                                    # order (QA L6); contents unchanged.
                                                    # --write restores generation order:
                                                    # run --reorder again afterwards.
"""
import itertools
import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "number-pyramid" / "scripts" / "level_factory.gd"
SEED = 20261129
TARGET_COUNT = 60
EXISTING_COUNT = 6
EXISTING_NAMES = [
    "Foundations", "Warm Stones", "Two Together",
    "Evening Sums", "Higher Ground", "Last Brick",
]
NAMES = [
    "Granite Base", "Mortar Lines", "Copper Steps", "Quiet Courses", "Brick Stack",
    "Slate Layers", "Cobble Yard", "Ridge Stones", "Garden Wall", "Stacked Light",
    "Pebble Path", "Oak Columns", "Lantern Steps", "Hill Tiers", "Morning Courses",
    "Apple Tiers", "Tidy Piles", "Sunlit Base", "Mosaic Floor", "Clover Stones",
    "Bridge Courses", "Harbor Piles", "Steady Tiers", "Autumn Layers", "Velvet Courses",
    "Ferry Piles", "Thatch Steps", "Wheat Layers", "Tower Base", "Gentle Stack",
    "Juniper Steps", "Foxglove Piles", "Kettle Stones", "Lighthouse Base", "Hazel Courses",
    "Peppercorn Tiers", "Cedar Layers", "Willow Stones", "Starling Steps", "Maple Stack",
    "Chestnut Piles", "Orchard Base", "Compass Tiers", "Pine Courses", "Honey Layers",
    "Lantern Piles", "Meadow Stack", "Brook Steps", "Thimble Base", "Summit Courses",
    "Wren Tiers", "Copper Piles", "Sunset Layers", "Dovecote Stones",
]
# (total clues, clues on bottom stones) for each new level, in order.
# Fewer clues means harder: the pyramid shape stays fixed, the ramp comes from clue count.
SCHEDULE = (
    [(6, 3)] * 8
    + [(6, 2)] * 8
    + [(5, 2)] * 8
    + [(5, 1)] * 8
    + [(4, 2)] * 8
    + [(4, 1)] * 8
    + [(4, 0)] * 6
)
# Left-right reflection of the stone indices (bottom reversed, row sums mirrored).
MIRROR = [3, 2, 1, 0, 6, 5, 4, 8, 7, 9]
TUPLES = list(itertools.product(range(1, 10), repeat=4))
ALL_BITS = (1 << len(TUPLES)) - 1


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


def build_level(rng, total, bottom_count, seen, tries=400000):
    """A random unique puzzle with the requested clue counts, or None."""
    for _ in range(tries):
        bottom = list(rng.choice(TUPLES))
        values = stones(bottom)
        positions = (rng.sample(range(4), bottom_count)
                     + rng.sample(range(4, 10), total - bottom_count))
        clues = sorted((p, values[p]) for p in positions)
        if solution_bits(clues).bit_count() != 1:
            continue
        key = canonical(clues)
        if key in seen:
            continue
        seen.add(key)
        return {"clues": [[p, v] for p, v in clues], "solution": bottom}
    return None


#: Last bottom stone (index 0..3) a stone's value depends on. A clue is checked as soon
#: as that digit is placed in the backtracking search below.
DEPTH_OF = [0, 1, 2, 3, 1, 2, 3, 2, 3, 3]
#: 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = [9, 18, 27, 36, 45, 54]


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


def breather_order(levels):
    """Fixed permutation: board 1 is the easiest, breathers take the next easiest.

    The remaining boards keep their score order, so each breather drops below the
    boards before and after it. Board 1 keeps its place only when it is already among
    the three easiest boards. Ties break by original position.
    """
    count = len(levels)
    scores = [difficulty(lv["clues"]) for lv in levels]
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
    assert all(lv is not None for lv in ordered), "every slot filled"
    return ordered


def check_breathers(levels):
    """Board 1 is among the three easiest; each breather scores below the mean of the four
    boards before it and below the board after it (compared as 4*s < sum)."""
    scores = [difficulty(lv["clues"]) for lv in levels]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        assert 4 * scores[b] < sum(scores[b - 4:b]) and scores[b] < scores[b + 1], (
            "no breather at board %d" % p)
    return scores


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


def fixture_text(name, cand):
    entry = {"name": name, "clues": cand["clues"], "solution": cand["solution"]}
    return json.dumps(entry, separators=(",", ":"), ensure_ascii=False)


# The FIXTURES constant ends at the closing bracket right before the next function.
FIXTURES_RE = r"const FIXTURES:Array=(\[.*?\])\n(?=static func)"


def read_existing():
    text = FACTORY.read_text()
    match = re.search(FIXTURES_RE, text, re.S)
    assert match, "FIXTURES block not found"
    return json.loads(match.group(1)), text


def reorder_file(entries, text):
    """--reorder: permute the stored boards to breather order; board contents are untouched."""
    verify_file(entries)
    ordered = breather_order(entries)
    scores = check_breathers(ordered)
    old_of = {fx["name"]: n for n, fx in enumerate(entries, start=1)}
    print("new order (old -> new board, score):")
    print(", ".join(f"{old_of[fx['name']]}->{n}:{difficulty(fx['clues'])}"
                    for n, fx in enumerate(ordered, start=1)))
    print("breathers at boards %s with scores %s" % (
        BREATHERS, [scores[p - 1] for p in BREATHERS]))
    block = "[\n" + ",\n".join(
        json.dumps(fx, separators=(",", ":"), ensure_ascii=False) for fx in ordered) + "\n]"
    new_text = re.sub(FIXTURES_RE, lambda _m: "const FIXTURES:Array=" + block + "\n",
                      text, count=1, flags=re.S)
    FACTORY.write_text(new_text)
    print(f"reordered {FACTORY}")


def main():
    write = "--write" in sys.argv
    existing_all, text = read_existing()
    if "--reorder" in sys.argv:
        reorder_file(existing_all, text)
        return
    assert len(existing_all) >= EXISTING_COUNT, len(existing_all)
    # The six original boards are matched by name: --reorder moves them within the list.
    existing = [fx for fx in existing_all if fx["name"] in EXISTING_NAMES]
    assert len(existing) == EXISTING_COUNT, "original six levels missing"
    verify_file(existing_all)
    check_breathers(existing_all)
    assert len(NAMES) == len(set(NAMES)) == TARGET_COUNT - EXISTING_COUNT
    assert not set(NAMES) & set(EXISTING_NAMES)
    assert len(SCHEDULE) == TARGET_COUNT - EXISTING_COUNT

    seen = set()
    lines = []
    for num, fx in enumerate(existing, start=1):
        clues = [tuple(c) for c in fx["clues"]]
        count = brute_force_count(clues)
        ok = (count == 1 and solution_bits(clues).bit_count() == 1
              and satisfies_rules(fx["solution"], clues))
        assert ok, f"existing level {num} {fx['name']} is not uniquely solvable"
        key = canonical(clues)
        assert key not in seen, f"existing level {num} duplicates an earlier one"
        seen.add(key)
        lines.append(f"existing {num:2d} {fx['name']}: clues={len(clues)} "
                     f"solutions={count} rules_ok={ok}")

    rng = random.Random(SEED)
    new_levels = []
    for j, (total, bottom_count) in enumerate(SCHEDULE):
        num = EXISTING_COUNT + j + 1
        cand = build_level(rng, total, bottom_count, seen)
        if cand is None:
            sys.exit(f"could not build level {num} with {total} clues "
                     f"({bottom_count} on bottom stones)")
        new_levels.append((NAMES[j], cand))

    for j, (name, cand) in enumerate(new_levels):
        num = EXISTING_COUNT + j + 1
        clues = [tuple(c) for c in cand["clues"]]
        count = brute_force_count(clues)
        ok = count == 1 and satisfies_rules(cand["solution"], clues)
        assert ok, f"new level {num} {name} failed verification"
        bottom_clues = sum(1 for p, _ in clues if p < 4)
        lines.append(f"level {num:2d} {name}: clues={len(clues)} "
                     f"bottom={bottom_clues} solutions={count} rules_ok={ok}")
    for line in lines:
        print(line)
    print(f"total levels: {EXISTING_COUNT + len(new_levels)}")
    print("board: 4 bottom stones with digits 1-9, 10 stones per pyramid (all levels)")

    entries = [json.dumps(fx, separators=(",", ":"), ensure_ascii=False) for fx in existing]
    entries += [fixture_text(name, cand) for name, cand in new_levels]
    block = "[\n" + ",\n".join(entries) + "\n]"

    if write:
        new_text = re.sub(r"const COUNT:int=\d+", f"const COUNT:int={TARGET_COUNT}",
                          text, count=1)
        new_text = re.sub(FIXTURES_RE, lambda _m: "const FIXTURES:Array=" + block + "\n",
                          new_text, count=1, flags=re.S)
        new_text = re.sub(r"^## Six original sum pyramids\.",
                          "## Sixty original sum pyramids.", new_text, count=1, flags=re.M)
        FACTORY.write_text(new_text)
        print(f"wrote {FACTORY}")


if __name__ == "__main__":
    main()
