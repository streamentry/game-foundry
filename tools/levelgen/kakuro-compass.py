#!/usr/bin/env python3
"""Generate and verify Kakuro Compass levels (stdlib only, deterministic).

Puzzle model (matches games/kakuro-compass/scripts/kakuro_rules.gd):
  - Square grid, n x n, with n in {5, 6, 7}. The outer border is always black,
    so every run starts at row >= 1 and column >= 1 and its clue cell lies
    inside the grid.
  - Mask rows use "#" for a black cell and "." for an open (playable) cell.
  - An across (A) or down (D) run is a maximal straight block of open cells of
    length 2 or more. Every open cell belongs to exactly one A run and one D run.
  - Each run has a target sum. Digits 1-9 never repeat inside one run.
  - A clue entry is ["A" or "D", row, col, target], where (row, col) is the first
    open cell of the run, exactly as level_factory.gd walks it.

Uniqueness: an exhaustive backtracking solver counts complete fillings of all
open cells, stopping at 2. It prunes only with sound checks (exact sum, no
repeats, subset-sum feasibility per run), so no solution can be skipped. A level
is accepted only when exactly one filling exists.

Ramp: the new levels use progressively larger boards and denser grids. Within a
tier, candidates are sorted by open-cell count, then by solver search nodes, and
picked at evenly spaced positions from easiest to hardest.

Usage:
  python3 tools/levelgen/kakuro-compass.py            # report to stderr, GDScript text to stdout
  python3 tools/levelgen/kakuro-compass.py --write    # also set COUNT and append the new
                                                      # FIXTURES to scripts/level_factory.gd
"""
from __future__ import annotations

import itertools
import json
import random
import re
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "kakuro-compass" / "scripts" / "level_factory.gd"
SEED = 20261129
TARGET_COUNT = 60
KEEP_EXISTING = 5  # levels 1-5 are kept verbatim; levels 6-60 are regenerated
DIGITS = frozenset(range(1, 10))
POOL_FACTOR = 4

# Each tier: board size, number of new levels, black-cell ratio range for the
# interior, and the open-cell range accepted for that tier.
TIERS = [
    {"size": 5, "levels": 3, "black": (0.3, 0.5), "open": (7, 8)},
    {"size": 6, "levels": 24, "black": (0.25, 0.45), "open": (8, 16)},
    {"size": 7, "levels": 28, "black": (0.25, 0.50), "open": (12, 22)},
]

# Names for levels 9..60, short and original, in the game's existing tone.
NEW_NAMES = [
    # 5x5 tier, levels 6-8
    "Dusk ferry", "Pale harbor", "Willow yard",
    # 6x6 tier, levels 9-32
    "Quiet sums", "Brass fence", "Tall reeds", "Paper lanterns", "Plum orchard",
    "Harbor lamps", "Tin roof", "Long shadow", "Maple sum", "Shell path",
    "Lantern row", "Hazel ridge", "Cedar steps", "Ivory wall", "Gilded gate",
    "Still water", "Autumn mill", "Sparrow lane", "Thread garden", "Copper bell",
    "Wide meadow", "River knot", "Velvet gate", "Night orchard",
    # 7x7 tier, levels 33-60
    "Open ledger", "Stone lantern", "Harvest road", "Clover field", "Granite steps",
    "Owl hollow", "Pearl crossing", "Morning ferry", "Glass garden", "Ember road",
    "Field of sums", "Deep forest", "Winter arch", "Golden hour", "Tidy square",
    "Far meadow", "Ashen tower", "Quiet harbor", "Cobalt market", "Wren landing",
    "Silver ferry", "Kiln yard", "Old lighthouse", "Marigold path", "Twilight arch",
    "Juniper hill", "Compass rose", "Dawn crossing",
]


def open_cell_set(mask: list[str]) -> set[tuple[int, int]]:
    return {(r, c) for r, row in enumerate(mask) for c, ch in enumerate(row) if ch == "."}


def segments(mask: list[str]) -> dict[str, list[list[tuple[int, int]]]]:
    """Maximal straight blocks of open cells, length 1 or more, per direction."""
    n = len(mask)
    result = {"A": [], "D": []}
    for r in range(n):
        block = []
        for c in range(n + 1):
            if c < n and mask[r][c] == ".":
                block.append((r, c))
            else:
                if block:
                    result["A"].append(block)
                block = []
    for c in range(n):
        block = []
        for r in range(n + 1):
            if r < n and mask[r][c] == ".":
                block.append((r, c))
            else:
                if block:
                    result["D"].append(block)
                block = []
    return result


def valid_mask(mask: list[str]) -> bool:
    n = len(mask)
    if n < 5 or n > 7 or any(len(row) != n for row in mask):
        return False
    if any(ch != "#" for ch in mask[0] + mask[-1]):
        return False
    if any(row[0] != "#" or row[-1] != "#" for row in mask):
        return False
    segs = segments(mask)
    return all(len(block) >= 2 for d in "AD" for block in segs[d])


def repair(grid: list[list[str]]) -> list[str]:
    """Turn open cells black until every open cell has a neighbour in both axes."""
    n = len(grid)
    changed = True
    while changed:
        changed = False
        for r in range(n):
            for c in range(n):
                if grid[r][c] != ".":
                    continue
                across_ok = (c > 0 and grid[r][c - 1] == ".") or (c + 1 < n and grid[r][c + 1] == ".")
                down_ok = (r > 0 and grid[r - 1][c] == ".") or (r + 1 < n and grid[r + 1][c] == ".")
                if not (across_ok and down_ok):
                    grid[r][c] = "#"
                    changed = True
    return ["".join(row) for row in grid]


def random_mask(n: int, rng: random.Random, black_lo: float, black_hi: float) -> list[str]:
    ratio = rng.uniform(black_lo, black_hi)
    grid = [["#"] * n for _ in range(n)]
    for r in range(1, n - 1):
        for c in range(1, n - 1):
            if rng.random() >= ratio:
                grid[r][c] = "."
    return repair(grid)


def random_fill(cells: list[tuple[int, int]], cell_runs: dict[tuple[int, int], list[int]],
                rng: random.Random, budget: int = 20000) -> dict[tuple[int, int], int] | None:
    """Random digit fill with no repeats inside any run. Returns {cell: digit} or None."""
    order = list(cells)
    rng.shuffle(order)
    used = {}
    fill = {}
    calls = [0]

    def place(i: int) -> bool:
        calls[0] += 1
        if calls[0] > budget:
            return False
        if i == len(order):
            return True
        cell = order[i]
        digits = sorted(DIGITS)
        rng.shuffle(digits)
        for d in digits:
            if any(d in used.get(k, ()) for k in cell_runs[cell]):
                continue
            fill[cell] = d
            for k in cell_runs[cell]:
                used.setdefault(k, set()).add(d)
            if place(i + 1):
                return True
            for k in cell_runs[cell]:
                used[k].discard(d)
            del fill[cell]
        return False

    return dict(fill) if place(0) else None


def count_solutions(runs: list[tuple[list[tuple[int, int]], int]], limit: int = 2) -> tuple[int, int]:
    """Exhaustive count of fillings of every open cell.

    runs: list of (cells, target). Returns (count, search_nodes), stopping at limit.
    Every pruning rule is sound, so the count is exact up to the limit.
    """
    cell_runs = {}
    for k, (cells, _) in enumerate(runs):
        for cell in cells:
            cell_runs.setdefault(cell, []).append(k)
    run_sum = [0] * len(runs)
    run_left = [len(cells) for cells, _ in runs]
    run_used = [set() for _ in runs]
    assigned = {}
    feasible_cache = {}
    stats = {"count": 0, "nodes": 0}

    def can_pick(avail: frozenset[int], k: int, total: int) -> bool:
        key = (avail, k, total)
        if key not in feasible_cache:
            feasible_cache[key] = any(
                sum(combo) == total for combo in itertools.combinations(sorted(avail), k))
        return feasible_cache[key]

    def options(cell: tuple[int, int]) -> list[int]:
        result = []
        for d in range(1, 10):
            ok = True
            for k in cell_runs[cell]:
                if d in run_used[k]:
                    ok = False
                    break
                left = run_left[k] - 1
                rest = runs[k][1] - run_sum[k] - d
                if left == 0:
                    if rest != 0:
                        ok = False
                        break
                else:
                    avail = frozenset(DIGITS - run_used[k] - {d})
                    if rest <= 0 or not can_pick(avail, left, rest):
                        ok = False
                        break
            if ok:
                result.append(d)
        return result

    def apply(cell: tuple[int, int], d: int, sign: int) -> None:
        for k in cell_runs[cell]:
            run_sum[k] += sign * d
            run_left[k] -= sign
            if sign > 0:
                run_used[k].add(d)
            else:
                run_used[k].discard(d)

    def search() -> None:
        stats["nodes"] += 1
        if stats["count"] >= limit:
            return
        best = None
        best_opts = None
        for cell in cell_runs:
            if cell in assigned:
                continue
            opts = options(cell)
            if not opts:
                return
            if best_opts is None or len(opts) < len(best_opts):
                best, best_opts = cell, opts
                if len(opts) == 1:
                    break
        if best is None:
            stats["count"] += 1
            return
        for d in best_opts:
            assigned[best] = d
            apply(best, d, 1)
            search()
            apply(best, d, -1)
            del assigned[best]
            if stats["count"] >= limit:
                return

    search()
    return stats["count"], stats["nodes"]


def runs_from_clues(mask: list[str], clues: list[list[Any]]) -> list[tuple[str, list[tuple[int, int]], int]]:
    """Mirror of level_factory.gd: walk each clue from its first open cell."""
    n = len(mask)
    runs = []
    for direction, r, c, target in clues:
        dr, dc = (0, 1) if direction == "A" else (1, 0)
        cells = []
        rr, cc = r, c
        while rr < n and cc < n and mask[rr][cc] == ".":
            cells.append((rr, cc))
            rr += dr
            cc += dc
        runs.append((direction, cells, target))
    return runs


def coverage_ok(mask: list[str], runs: list[tuple[str, list[tuple[int, int]], int]]) -> bool:
    segs = segments(mask)
    expected = {(d, tuple(block)) for d in "AD" for block in segs[d] if len(block) >= 2}
    got = {(d, tuple(cells)) for d, cells, _ in runs}
    return expected == got and len(got) == len(runs)


def signature(mask: list[str], runs: list[tuple[str, list[tuple[int, int]], int]]) -> tuple:
    """Canonical key under the 8 grid symmetries, so rotated or mirrored copies collide."""
    n = len(mask)
    blacks = [(r, c) for r in range(n) for c in range(n) if mask[r][c] == "#"]
    run_sets = [(tuple(cells), t) for _, cells, t in runs]
    best = None
    for swap in (False, True):
        for flip_r in (False, True):
            for flip_c in (False, True):
                def f(cell: tuple[int, int], swap: bool = swap, flip_r: bool = flip_r,
                      flip_c: bool = flip_c) -> tuple[int, int]:
                    r, c = cell
                    if flip_r:
                        r = n - 1 - r
                    if flip_c:
                        c = n - 1 - c
                    if swap:
                        r, c = c, r
                    return (r, c)
                key = (
                    tuple(sorted(f(b) for b in blacks)),
                    tuple(sorted((tuple(sorted(f(x) for x in cells)), t) for cells, t in run_sets)),
                )
                if best is None or key < best:
                    best = key
    return best


def verify_entry(entry: dict[str, Any]) -> tuple[list[str], int, int]:
    """Independent check of one emitted level. Returns (errors, count, nodes)."""
    mask = entry["mask"]
    errors = []
    if not valid_mask(mask):
        errors.append("mask invalid")
    runs = runs_from_clues(mask, entry["clues"])
    if not coverage_ok(mask, runs):
        errors.append("clue runs do not match the open runs of the mask")
    answer = {(r, c): d for r, c, d in entry["answer"]}
    if set(answer) != open_cell_set(mask):
        errors.append("answer does not cover exactly the open cells")
    for _, cells, target in runs:
        digits = [answer.get(cell, 0) for cell in cells]
        if any(d < 1 or d > 9 for d in digits):
            errors.append("answer digit out of range")
            break
        if len(set(digits)) != len(digits) or sum(digits) != target:
            errors.append("reference answer breaks a run")
            break
    count, nodes = count_solutions([(cells, t) for _, cells, t in runs], 2)
    if count != 1:
        errors.append("solution count is %d" % count)
    return errors, count, nodes


def build_candidate(size: int, mask: list[str], rng: random.Random) -> dict[str, Any] | None:
    segs = segments(mask)
    runs = [(d, block) for d in "AD" for block in segs[d] if len(block) >= 2]
    cell_runs = {}
    for k, (_, cells) in enumerate(runs):
        for cell in cells:
            cell_runs.setdefault(cell, []).append(k)
    fill = random_fill(sorted(cell_runs), cell_runs, rng)
    if fill is None:
        return None
    targets = [sum(fill[cell] for cell in cells) for _, cells in runs]
    count, nodes = count_solutions([(cells, t) for (_, cells), t in zip(runs, targets)], 2)
    if count != 1:
        return None
    clues = sorted(
        [[d, cells[0][0], cells[0][1], t] for (d, cells), t in zip(runs, targets)],
        key=lambda item: (item[0], item[1], item[2]))
    answer = sorted([[r, c, fill[(r, c)]] for (r, c) in fill])
    return {"mask": mask, "clues": clues, "answer": answer, "nodes": nodes,
            "open": len(fill)}


def generate_tier(size: int, rng: random.Random, tier: dict[str, Any],
                  seen: set[tuple]) -> tuple[list[dict[str, Any]], int, int]:
    want = tier["levels"]
    pool = []
    attempts = 0
    while len(pool) < want * POOL_FACTOR and attempts < 400000:
        attempts += 1
        mask = random_mask(size, rng, *tier["black"])
        if not valid_mask(mask):
            continue
        open_n = sum(row.count(".") for row in mask)
        if not tier["open"][0] <= open_n <= tier["open"][1]:
            continue
        candidate = build_candidate(size, mask, rng)
        if candidate is None:
            continue
        runs = runs_from_clues(mask, candidate["clues"])
        key = signature(mask, runs)
        if key in seen:
            continue
        seen.add(key)
        pool.append(candidate)
    if len(pool) < want:
        raise SystemExit("tier size %d: only %d unique levels found, need %d"
                         % (size, len(pool), want))
    pool.sort(key=lambda p: (p["open"], p["nodes"]))
    picks = [pool[round(i * (len(pool) - 1) / (want - 1))] for i in range(want)]
    return picks, attempts, len(pool)


def parse_existing(text: str) -> list[dict[str, Any]]:
    start = text.index("const FIXTURES: Array = [") + len("const FIXTURES: Array = ")
    end = text.index("\n]\n\n\nstatic func make")
    return json.loads(text[start:end + 2])


def entry_text(name: str, mask: list[str], clues: list[list[Any]], answer: list[list[int]]) -> str:
    lines = ['    {"name":%s,' % json.dumps(name)]
    lines.append('     "mask":[%s],' % ",".join(json.dumps(row) for row in mask))
    lines.append('     "clues":[%s],' % ",".join('["%s",%d,%d,%d]' % tuple(item) for item in clues))
    lines.append('     "answer":[%s]}' % ",".join("[%d,%d,%d]" % tuple(item) for item in answer))
    return "\n".join(lines)


def canonical_key(mask: list[str], runs: list[tuple[str, list[tuple[int, int]], int]]) -> tuple:
    return signature(mask, runs)


def main() -> None:
    write = "--write" in sys.argv
    text = FACTORY.read_text()
    existing = parse_existing(text)
    if len(existing) < KEEP_EXISTING:
        raise SystemExit("factory has fewer than %d levels to keep" % KEEP_EXISTING)
    kept = existing[:KEEP_EXISTING]
    failures: list[str] = []
    report: list[tuple] = []

    for idx, entry in enumerate(kept):
        errors, count, nodes = verify_entry(entry)
        if errors:
            failures.append("level %d (%s): %s" % (idx + 1, entry["name"], "; ".join(errors)))
        report.append((idx + 1, entry["name"], len(entry["mask"]),
                       sum(row.count(".") for row in entry["mask"]), len(entry["clues"]), nodes))

    if len(kept) + sum(t["levels"] for t in TIERS) != TARGET_COUNT:
        raise SystemExit("tier plan does not add up to %d levels" % TARGET_COUNT)
    if len(NEW_NAMES) != TARGET_COUNT - KEEP_EXISTING:
        raise SystemExit("need %d new names, have %d" % (TARGET_COUNT - KEEP_EXISTING, len(NEW_NAMES)))

    rng = random.Random(SEED)
    seen = {signature(e["mask"], runs_from_clues(e["mask"], e["clues"])) for e in kept}
    emitted: list[dict] = []
    for tier in TIERS:
        picks, attempts, pool_size = generate_tier(tier["size"], rng, tier, seen)
        print("tier %dx%d: %d attempts, %d unique candidates, %d picked"
              % (tier["size"], tier["size"], attempts, pool_size, len(picks)), file=sys.stderr)
        for pick in picks:
            k = KEEP_EXISTING + len(emitted)
            emitted.append({"name": NEW_NAMES[k - KEEP_EXISTING], "mask": pick["mask"],
                            "clues": pick["clues"], "answer": pick["answer"]})

    all_entries = kept + emitted
    for entry in emitted:
        errors, count, nodes = verify_entry(entry)
        level_no = len(report) + 1
        if errors:
            failures.append("level %d (%s): %s" % (level_no, entry["name"], "; ".join(errors)))
        report.append((level_no, entry["name"], len(entry["mask"]),
                       sum(row.count(".") for row in entry["mask"]), len(entry["clues"]), nodes))

    if len(all_entries) != TARGET_COUNT:
        failures.append("expected %d levels, built %d" % (TARGET_COUNT, len(all_entries)))
    names = [e["name"] for e in all_entries]
    if len(set(names)) != len(names):
        failures.append("duplicate level names")
    sigs = [signature(e["mask"], runs_from_clues(e["mask"], e["clues"])) for e in all_entries]
    if len(set(sigs)) != len(sigs):
        failures.append("duplicate level layouts (up to rotation and reflection)")

    print("%-6s %-18s %-5s %-5s %-6s %s" % ("level", "name", "size", "open", "runs", "nodes"),
          file=sys.stderr)
    for level_no, name, size, open_n, runs_n, nodes in report:
        print("%-6d %-18s %-5s %-5d %-6d %d" % (level_no, name, "%dx%d" % (size, size),
                                              open_n, runs_n, nodes), file=sys.stderr)
    by_size: dict[int, int] = {}
    for _, _, size, _, _, _ in report:
        by_size[size] = by_size.get(size, 0) + 1
    print("levels: %d  sizes: %s" % (len(all_entries),
          ", ".join("%dx%d=%d" % (s_, s_, c) for s_, c in sorted(by_size.items()))), file=sys.stderr)

    if failures:
        for line in failures:
            print("FAIL: " + line, file=sys.stderr)
        raise SystemExit(1)
    print("all %d levels verified: unique solution, distinct names and layouts "
          "under the 8 symmetries" % len(all_entries), file=sys.stderr)

    block = ",\n".join(entry_text(e["name"], e["mask"], e["clues"], e["answer"]) for e in all_entries)
    print(block)
    if write:
        new_text = re.sub(r"const COUNT: int = \d+", "const COUNT: int = %d" % TARGET_COUNT, text, count=1)
        start_marker = "const FIXTURES: Array = ["
        end_marker = "\n]\n\n\nstatic func make"
        head = new_text[:new_text.index(start_marker) + len(start_marker)]
        tail = new_text[new_text.index(end_marker):]
        FACTORY.write_text(head + "\n" + block + tail)
        print("wrote %s" % FACTORY, file=sys.stderr)


if __name__ == "__main__":
    main()
