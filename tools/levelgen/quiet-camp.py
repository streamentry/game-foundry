#!/usr/bin/env python3
"""Generate and verify Quiet Camp (Tents & Trees) levels 9..60 (stdlib only, deterministic).

Model (matches games/quiet-camp/scripts/tent_rules.gd):
  - Square board, n in {5, 6}. Trees are fixed cells; each tree needs exactly one
    tent on an orthogonal neighbour, tents are distinct, and no two tents touch,
    diagonals included. Row and column tent counts must match the clues.
  - A solution is a DISTINCT set of tent cells (tree/tent matchings are not counted).

Uniqueness: an exhaustive backtracking solver, a mirror of tent_rules.gd
count_solutions, counts distinct tent sets and stops at 2. A level is accepted only
when exactly one set exists and it equals the generated answer. Existing levels
1..8 are re-checked by the same solver and must also pass.

Ramp: tiers go from small, sparse boards to larger or denser ones. Within a tier,
levels are random (fixed seed) and rejected when they duplicate any earlier level
under the 8 board symmetries.

Usage:
  python3 tools/levelgen/quiet-camp.py > scratch.txt
      report to stderr; stdout is GDScript entries for levels 9..60 to paste into
      the LEVELS array of games/quiet-camp/scripts/level_factory.gd
      (needs the original 8-board file; it stops on the reordered 60-board file)
  python3 tools/levelgen/quiet-camp.py --reorder
      rewrites the LEVELS array of level_factory.gd in place with the breather order
      (QA checklist L6). Entries move as whole text; the set of boards, their solutions
      and the breather checks are verified before the file is written.
"""
from __future__ import annotations

import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games/quiet-camp/scripts/level_factory.gd"
SEED = 20261129
TARGET_COUNT = 60

# (board size, tree count, levels in tier), easiest first.
TIERS = [(5, 3, 6), (5, 4, 8), (5, 5, 6), (6, 4, 8), (6, 5, 12), (6, 6, 12)]

NAMES = [
    "Lantern path", "Pinecone hill", "River bend", "Quiet hollow", "Owl perch",
    "Stone well", "Fern gully", "Morning dew", "Birch row", "Hammock corner",
    "Wood smoke", "Kettle hill", "Blue hour", "Juniper bank", "Tin mug",
    "Field of clover", "Dusk ridge", "Warm embers", "Hidden spring", "Old fence",
    "Long shadows", "Trout pool", "Cedar bridge", "Quilt meadow", "Bramble lane",
    "Storm shelter", "Pebble shore", "Teal lake", "Chapel rock", "Maple bend",
    "Fox den", "Starlit glade", "Acorn ground", "Willow shade", "Hilltop camp",
    "Pine needles", "Frosty meadow", "Mossy log", "Lilypad inlet", "Hearthside",
    "Songbird wood", "Granite steps", "Sunny bank", "Tea by the tent", "Ridge walk",
    "Snowline", "Driftwood beach", "Old orchard", "Heather rise", "Quiet compass",
    "Harvest field", "Last light",
]

ENTRY = re.compile(
    r'\{"name": "(?P<name>[^"]+)", "n": (?P<n>\d+),\s*'
    r'"trees": (?P<trees>\[.*?\]\]), "rows":(?P<rows>\[[^\]]*\]), "cols":(?P<cols>\[[^\]]*\]),\s*'
    r'"answer":(?P<answer>\[.*?\]\])\}')


def neighbors(n: int, cell: int) -> list[int]:
    row, col = divmod(cell, n)
    result = []
    for dr, dc in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        r, c = row + dr, col + dc
        if 0 <= r < n and 0 <= c < n:
            result.append(r * n + c)
    return result


def touching(n: int, a: int, b: int) -> bool:
    return abs(a // n - b // n) <= 1 and abs(a % n - b % n) <= 1


def solve(n: int, trees: list[int], rows: list[int], cols: list[int], limit: int = 2) -> list[tuple[int, ...]]:
    """Distinct tent sets, mirroring tent_rules.gd _search (stops at `limit`)."""
    tree_set = set(trees)
    options = []
    for tree in trees:
        candidates = [c for c in neighbors(n, tree) if c not in tree_set]
        if not candidates:
            return []
        options.append(candidates)
    found: set[tuple[int, ...]] = set()
    row_used = [0] * n
    col_used = [0] * n
    placed: list[int] = []

    def search(i: int) -> None:
        if len(found) >= limit:
            return
        if i == len(options):
            if row_used == rows and col_used == cols:
                found.add(tuple(sorted(placed)))
            return
        for cand in options[i]:
            if any(touching(n, cand, p) for p in placed):
                continue
            r, c = divmod(cand, n)
            if row_used[r] >= rows[r] or col_used[c] >= cols[c]:
                continue
            row_used[r] += 1
            col_used[c] += 1
            placed.append(cand)
            search(i + 1)
            placed.pop()
            row_used[r] -= 1
            col_used[c] -= 1
            if len(found) >= limit:
                return

    search(0)
    return sorted(found)


def symmetries(n: int):
    def make(f):
        return lambda cell: f(*divmod(cell, n))[0] * n + f(*divmod(cell, n))[1]
    maps = [
        lambda r, c: (r, c),
        lambda r, c: (c, n - 1 - r),
        lambda r, c: (n - 1 - r, n - 1 - c),
        lambda r, c: (n - 1 - c, r),
        lambda r, c: (r, n - 1 - c),
        lambda r, c: (n - 1 - r, c),
        lambda r, c: (c, r),
        lambda r, c: (n - 1 - c, n - 1 - r),
    ]
    return [make(m) for m in maps]


def canonical(n: int, trees: list[int], tents: list[int]) -> tuple:
    best = None
    for tf in symmetries(n):
        t2 = tuple(sorted(tf(c) for c in trees))
        rows = [0] * n
        cols = [0] * n
        for e in tents:
            r, c = divmod(tf(e), n)
            rows[r] += 1
            cols[c] += 1
        key = (t2, tuple(rows), tuple(cols))
        if best is None or key < best:
            best = key
    return best


def line_counts(n: int, tents: list[int]) -> tuple[list[int], list[int]]:
    rows = [0] * n
    cols = [0] * n
    for e in tents:
        r, c = divmod(e, n)
        rows[r] += 1
        cols[c] += 1
    return rows, cols


def random_level(rng: random.Random, n: int, k: int, keys: set) -> dict | None:
    """One candidate: place k non-touching tents, give each a distinct tree neighbour."""
    for _ in range(4000):
        cells = list(range(n * n))
        rng.shuffle(cells)
        tents: list[int] = []
        for cell in cells:
            if len(tents) == k:
                break
            if all(not touching(n, cell, t) for t in tents):
                tents.append(cell)
        if len(tents) < k:
            continue
        trees: list[int] = []
        ok = True
        for tent in rng.sample(tents, len(tents)):
            options = [c for c in neighbors(n, tent) if c not in tents and c not in trees]
            if not options:
                ok = False
                break
            trees.append(rng.choice(options))
        if not ok:
            continue
        trees.sort()
        tents.sort()
        rows, cols = line_counts(n, tents)
        solutions = solve(n, trees, rows, cols)
        if solutions != [tuple(tents)]:
            continue
        key = canonical(n, trees, tents)
        if key in keys:
            continue
        keys.add(key)
        return {"n": n, "trees": trees, "tents": tents, "rows": rows, "cols": cols,
                "solutions": len(solutions)}
    return None


def parse_existing(text: str) -> list[dict]:
    levels = []
    for m in ENTRY.finditer(text):
        n = int(m.group("n"))
        trees = [r * n + c for r, c in _pairs(m.group("trees"))]
        answer = [r * n + c for r, c in _pairs(m.group("answer"))]
        levels.append({"name": m.group("name"), "n": n, "trees": sorted(trees),
                       "tents": sorted(answer),
                       "rows": _ints(m.group("rows")), "cols": _ints(m.group("cols"))})
    return levels


def _pairs(text: str) -> list[tuple[int, int]]:
    return [(int(a), int(b)) for a, b in re.findall(r"\[(\d+),(\d+)\]", text)]


def _ints(text: str) -> list[int]:
    return [int(x) for x in re.findall(r"\d+", text)]


def gd_entry(name: str, level: dict) -> str:
    n = level["n"]
    trees = ",".join(f"[{t // n},{t % n}]" for t in level["trees"])
    answer = ",".join(f"[{t // n},{t % n}]" for t in level["tents"])
    rows = "[" + ",".join(str(x) for x in level["rows"]) + "]"
    cols = "[" + ",".join(str(x) for x in level["cols"]) + "]"
    return (f'    {{"name": "{name}", "n": {n},\n'
            f'     "trees": [{trees}], "rows":{rows}, "cols":{cols},\n'
            f'     "answer":[{answer}]}}')


def verify(level: dict) -> None:
    n, trees, tents = level["n"], level["trees"], level["tents"]
    k = len(trees)
    assert n in (5, 6), "board size outside the UI's 5 and 6"
    assert 3 <= k <= 6, "tree count outside 3..6"
    assert len(set(trees)) == k and len(set(tents)) == k, "duplicate cells"
    assert not set(trees) & set(tents), "tent on a tree"
    assert sum(level["rows"]) == k and sum(level["cols"]) == k, "clue totals"
    assert all(not touching(n, a, b) for i, a in enumerate(tents) for b in tents[i + 1:]), "tents touch"
    rows, cols = line_counts(n, tents)
    assert rows == level["rows"] and cols == level["cols"], "clues disagree with answer"
    solutions = solve(n, trees, level["rows"], level["cols"])
    assert solutions == [tuple(tents)], f"expected exactly one tent set, found {len(solutions)}"


# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = [9, 18, 27, 36, 45, 54]
LEVELS_OPEN = "const LEVELS: Array = [\n"
LEVELS_CLOSE = "\n]\n\n\nstatic func make("


def difficulty(n: int, trees: list[int], rows: list[int], cols: list[int]) -> int:
    """Solver effort: tent placements a tree-by-tree backtracking search makes.

    Same search as tent_rules.gd _search, in the same order: trees in the order the
    board lists them, candidates in neighbour order (up, down, left, right). A candidate
    counts when it passes the touching and row/column capacity checks. The whole tree is
    searched (no early stop, no solution limit). games/quiet-camp/tests/test_breathers.gd
    counts the same placements.
    """
    tree_set = set(trees)
    options = []
    for tree in trees:
        candidates = [c for c in neighbors(n, tree) if c not in tree_set]
        if not candidates:
            return 0
        options.append(candidates)
    row_used = [0] * n
    col_used = [0] * n
    placed: list[int] = []
    nodes = [0]

    def search(i: int) -> None:
        if i == len(options):
            return
        for cand in options[i]:
            if any(touching(n, cand, p) for p in placed):
                continue
            r, c = divmod(cand, n)
            if row_used[r] >= rows[r] or col_used[c] >= cols[c]:
                continue
            nodes[0] += 1
            row_used[r] += 1
            col_used[c] += 1
            placed.append(cand)
            search(i + 1)
            placed.pop()
            row_used[r] -= 1
            col_used[c] -= 1

    search(0)
    return nodes[0]


def bands(sizes: list[int]) -> list[tuple[int, int]]:
    """Contiguous (start, end) slot ranges of equal board size, in list order."""
    spans = []
    start = 0
    for i in range(1, len(sizes) + 1):
        if i == len(sizes) or sizes[i] != sizes[start]:
            spans.append((start, i))
            start = i
    return spans


def breather_slots(spans: list[tuple[int, int]]) -> list[int]:
    """0-based slots of the breathers, one per BREATHERS entry.

    A breather sits on its BREATHERS board. When that board is the first of its size band
    it has no same-band board before it to compare with, so the breather moves one board
    later (still inside its 8-10, 17-19, ... window) and is checked against the one board
    before it. The same slots are used by breather_order() and check_breathers().
    """
    slots = []
    for p in BREATHERS:
        b = p - 1
        start, end = next(s for s in spans if s[0] <= b < s[1])
        if b == start:
            b += 1
        assert b + 1 < end, "breather %d needs a same-band board after it" % p
        slots.append(b)
    return slots


def breather_order(entries: list[dict]) -> list[dict]:
    """Fixed permutation of the boards (QA checklist L6), with each board's contents kept.

    Board 1 stays first when it is among the three easiest boards; otherwise the easiest
    board of the first size band becomes board 1. Inside each band of equal board size
    the easiest remaining boards fill that band's breather slots (breather_slots), and the
    rest keep ascending score order in the free slots. Ties break by board name, so a second run changes nothing.
    """
    scores = [difficulty(e["n"], e["trees"], e["rows"], e["cols"]) for e in entries]
    ordered: list = [None] * len(entries)
    spans = bands([e["n"] for e in entries])
    all_breathers = breather_slots(spans)
    first = 0
    if scores[0] > sorted(scores)[2]:
        start, end = spans[0]
        first = min(range(start, end), key=lambda i: (scores[i], entries[i]["name"]))
    ordered[0] = entries[first]
    for start, end in spans:
        members = [i for i in range(start, end) if i != first]
        slots = [s for s in range(start, end) if s != 0]
        in_band = [s for s in all_breathers if start <= s < end]
        members.sort(key=lambda i: (scores[i], entries[i]["name"]))
        for slot, idx in zip(in_band, members):
            ordered[slot] = entries[idx]
        free = [s for s in slots if s not in in_band]
        for slot, idx in zip(free, members[len(in_band):]):
            ordered[slot] = entries[idx]
    assert all(e is not None for e in ordered), "every slot filled"
    return ordered


def check_breathers(entries: list[dict]) -> list[int]:
    """Board 1 is among the three easiest. Each breather scores below the mean of the up
    to four same-band boards before it (fewer when the band is shorter) and below the board
    after it."""
    scores = [difficulty(e["n"], e["trees"], e["rows"], e["cols"]) for e in entries]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    spans = bands([e["n"] for e in entries])
    for b in breather_slots(spans):
        start, _ = next(s for s in spans if s[0] <= b < s[1])
        before = scores[max(start, b - 4):b]
        assert before and scores[b] * len(before) < sum(before), "no breather at board %d" % (b + 1)
        assert scores[b] < scores[b + 1], "breather at board %d is not below board %d" % (b + 1, b + 2)
    return scores


def parse_factory_raw(text: str) -> list[tuple[str, dict]]:
    """Every LEVELS entry as (raw GDScript text, parsed level), in file order.

    Trees keep the order written in the file, because the solver effort depends on it.
    """
    start = text.index(LEVELS_OPEN) + len(LEVELS_OPEN)
    stop = text.index(LEVELS_CLOSE)
    block = text[start:stop]
    out = []
    for m in ENTRY.finditer(block):
        n = int(m.group("n"))
        trees_xy = _pairs(m.group("trees"))
        answer_xy = _pairs(m.group("answer"))
        level = {"name": m.group("name"), "n": n,
                 "trees": [r * n + c for r, c in trees_xy],
                 "tents": sorted(r * n + c for r, c in answer_xy),
                 "rows": _ints(m.group("rows")), "cols": _ints(m.group("cols"))}
        out.append((m.group(0), level))
    if len(out) != len(re.findall(r'\{"name"', block)):
        raise SystemExit("could not parse every LEVELS entry in the factory file")
    return out


def reorder_factory() -> int:
    """Reorder the boards already in level_factory.gd. Entries are moved as whole raw
    text, so no board's contents change: the multiset of entries is compared before and
    after, every board is re-solved, and the breather checks must pass before writing."""
    text = FACTORY.read_text(encoding="utf-8")
    raw_entries = parse_factory_raw(text)
    levels = [level for _, level in raw_entries]
    raw_by_name = {level["name"]: raw for raw, level in raw_entries}
    assert len(raw_by_name) == len(levels) == TARGET_COUNT, "expected %d uniquely named boards" % TARGET_COUNT
    for index, level in enumerate(levels, start=1):
        assert verify_level(level), "board %d failed verification before reorder" % index
    ordered = breather_order(levels)
    assert sorted(l["name"] for l in ordered) == sorted(l["name"] for l in levels), "reorder changed boards"
    for index, level in enumerate(ordered, start=1):
        assert verify_level(level), "board %d failed verification" % index
    scores = check_breathers(ordered)
    body = ",\n    ".join(raw_by_name[level["name"]] for level in ordered)
    start = text.index(LEVELS_OPEN) + len(LEVELS_OPEN)
    stop = text.index(LEVELS_CLOSE)
    new_text = text[:start] + "    " + body + text[stop:]
    FACTORY.write_text(new_text, encoding="utf-8")
    for index, (level, score) in enumerate(zip(ordered, scores), start=1):
        sys.stderr.write("board %2d  %dx%d  trees %d  score %8d  %s\n" % (
            index, level["n"], level["n"], len(level["trees"]), score, level["name"]))
    sys.stderr.write("wrote %s\n" % FACTORY)
    return 0


def verify_level(level: dict) -> bool:
    """True when the level passes verify() (used by --reorder, which reports rather than raises)."""
    try:
        verify(level)
    except AssertionError:
        return False
    return True


def main() -> int:
    if "--reorder" in sys.argv[1:]:
        return reorder_factory()
    factory_text = FACTORY.read_text(encoding="utf-8")
    existing = parse_existing(factory_text)
    assert len(existing) == 8, f"expected 8 existing levels, parsed {len(existing)}"
    keys: set = set()
    for level in existing:
        verify(level)
        key = canonical(level["n"], level["trees"], level["tents"])
        assert key not in keys, "existing levels already contain a symmetric duplicate"
        keys.add(key)
    print(f"existing levels 1..{len(existing)} re-verified: one tent set each", file=sys.stderr)

    total_new = sum(count for _, _, count in TIERS)
    assert len(existing) + total_new == TARGET_COUNT, "tier sizes do not reach the target"
    assert len(NAMES) == total_new, "one name per new level"
    names_seen = {level["name"] for level in existing}
    assert len(names_seen | set(NAMES)) == TARGET_COUNT, "level names must be unique"

    rng = random.Random(SEED)
    new_levels: list[dict] = []
    for n, k, count in TIERS:
        made = 0
        while made < count:
            level = random_level(rng, n, k, keys)
            if level is None:
                raise SystemExit(f"could not generate a unique {n}x{n} level with {k} trees")
            verify(level)
            new_levels.append(level)
            made += 1
        print(f"tier {n}x{n}, {k} trees: {count} levels", file=sys.stderr)

    entries = []
    for offset, level in enumerate(new_levels):
        number = len(existing) + offset + 1
        entries.append(gd_entry(NAMES[offset], level))
        print(f"level {number:2d} {NAMES[offset]!r}: {level['n']}x{level['n']}, "
              f"{len(level['trees'])} trees, solutions={level['solutions']}", file=sys.stderr)
    print(f"total levels after expansion: {len(existing) + len(new_levels)}", file=sys.stderr)
    print(",\n".join(entries))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
