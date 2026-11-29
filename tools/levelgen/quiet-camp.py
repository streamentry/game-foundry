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


def main() -> int:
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
