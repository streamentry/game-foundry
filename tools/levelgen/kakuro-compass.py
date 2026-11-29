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

Pool and plan: unique layouts are generated per size (5x5, 6x6, 7x7) and each one
is tagged with its ideas (idea_tags, mirrored by scripts/level_plan.gd). plan()
then orders TARGET_COUNT boards: each idea enters on its scheduled board, no board
uses an idea before its introduction, and each breather sits below the difficulty
ramp. Nothing is random after the seed.

Usage:
  python3 tools/levelgen/kakuro-compass.py            # report to stderr, GDScript text to stdout
  python3 tools/levelgen/kakuro-compass.py --write    # also set COUNT and replace FIXTURES in
                                                      # scripts/level_factory.gd
"""
from __future__ import annotations

import functools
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
TARGET_COUNT = 120
DIGITS = frozenset(range(1, 10))
# Unique layouts generated per size. The pool comes from SEED alone, so the output does not
# depend on the factory file it replaces.
POOL_TIERS = [
    {"size": 5, "want": 160, "black": (0.3, 0.5), "open": (6, 10)},
    {"size": 6, "want": 420, "black": (0.25, 0.45), "open": (8, 20)},
    {"size": 7, "want": 420, "black": (0.25, 0.50), "open": (12, 26)},
]
# Estimated minutes per board (unmeasured), used for the runway in DESIGN.md.
MINUTES = {5: 3, 6: 5, 7: 7}
# 1-based board numbers that must be breathers: 9, 18, ..., 108.
BREATHERS = tuple(range(9, TARGET_COUNT, 9))
# plan() retries with seeded noise on the candidate costs if the first order fails a check.
# plan() retries with seeded noise on the candidate costs if the first order fails a check.
PLAN_TRIES = 300
PLAN_NOISE = 0.02
# Cost added to a board that does not reuse the idea introduced just before it (the test step).
TEST_PENALTY = 1.0
# Idea schedule: board that introduces the idea -> idea tag. Board 1 uses only the core idea.
# Gaps between introductions are at most 12 (MAX_IDEA_GAP) and the last one is board 108 or later.
# 5x5 boards can only use the core and the forced and cross ideas, so those come first.
# sparse comes before big_sum because nearly every big-sum layout is also sparse; otherwise
# big_sum could not be used again on the boards right after its introduction.
IDEA_SCHEDULE = [
    (1, "short"), (2, "forced_pair"), (4, "forced_long"), (11, "cross_force"),
    (22, "size6"), (33, "run4"), (44, "sparse"), (55, "big_sum"), (66, "dense"),
    (77, "size7"), (88, "run5"), (98, "crowded"), (108, "double_cross"),
]
MAX_IDEA_GAP = 12
NAME_HEADS = ["Amber", "Birch", "Coral", "Dune", "Fern", "Gale", "Heath", "Indigo", "Jade", "Kelp",
              "Larch", "Moss", "Opal", "Pine", "Quill", "Reed", "Sage", "Thistle", "Umber", "Violet"]
NAME_TAILS = ["gate", "lane", "path", "ridge", "hollow", "field", "lantern", "ferry", "orchard",
              "shore", "garden", "bridge", "mill", "yard", "arch", "steps", "pond", "wood", "brook", "bank"]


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


@functools.lru_cache(maxsize=None)
def subset_masks(k: int, total: int) -> tuple[int, ...]:
    """Bitmasks (bit d-1 set for digit d) of every k-set of distinct digits 1-9 summing to total."""
    found = []
    for m in range(1, 512):
        bits = [d for d in range(1, 10) if (m >> (d - 1)) & 1]
        if len(bits) == k and sum(bits) == total:
            found.append(m)
    return tuple(found)


def idea_tags(entry: dict[str, Any]) -> set[str]:
    """Ideas a board uses, from its mask and clue list only (mirror of level_plan.gd ideas_in).

    Two- and three-square runs are one idea (short): a 5x5 board can never use one without
    the other, so they cannot arrive one at a time.
    """
    mask = entry["mask"]
    n = len(mask)
    open_n = sum(row.count(".") for row in mask)
    runs = runs_from_clues(mask, entry["clues"])
    lengths = [len(cells) for _, cells, _ in runs]
    longest = max(lengths)
    interior = (n - 2) * (n - 2)
    tags: set[str] = set()
    if any(length in (2, 3) for length in lengths):
        tags.add("short")
    if longest >= 4:
        tags.add("run4")
    if longest >= 5:
        tags.add("run5")
    unions = []
    for _, cells, target in runs:
        found = subset_masks(len(cells), target)
        union = 0
        for m in found:
            union |= m
        unions.append(union)
        if len(found) == 1 and len(cells) == 2:
            tags.add("forced_pair")
        if len(found) == 1 and len(cells) >= 3:
            tags.add("forced_long")
    if any(target >= 30 for _, _, target in runs):
        tags.add("big_sum")
    if n == 6:
        tags.add("size6")
    if n == 7:
        tags.add("size7")
    if n >= 6 and open_n * 5 >= 3 * interior:
        tags.add("dense")
    if n >= 6 and open_n * 2 <= interior:
        tags.add("sparse")
    if len(runs) >= 11:
        tags.add("crowded")
    across: dict[tuple[int, int], int] = {}
    down: dict[tuple[int, int], int] = {}
    for k, (direction, cells, _) in enumerate(runs):
        for cell in cells:
            (across if direction == "A" else down)[cell] = k
    forced_cells = sum(
        1 for cell, a in across.items()
        if cell in down and bin(unions[a] & unions[down[cell]]).count("1") == 1)
    if forced_cells >= 1:
        tags.add("cross_force")
    if forced_cells >= 2:
        tags.add("double_cross")
    return tags


def gen_pool(size: int, want: int, rng: random.Random, tier: dict[str, Any],
             seen: set[tuple]) -> tuple[list[dict[str, Any]], int]:
    """Unique, uniquely solvable layouts of one size. Names are assigned later."""
    pool: list[dict[str, Any]] = []
    attempts = 0
    while len(pool) < want and attempts < 2000000:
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
        key = signature(mask, runs_from_clues(mask, candidate["clues"]))
        if key in seen:
            continue
        seen.add(key)
        pool.append(candidate)
    return pool, attempts


def _try_plan(pool: list[dict[str, Any]], tags: list[set[str]], scores: list[int],
              intro: dict[int, str], jitter: random.Random, noise: float) -> list[int] | None:
    """Greedy order. Every board uses only ideas introduced so far, and no board after board 1
    scores below board 1 (so board 1 stays among the 3 easiest).

    A normal board is the unused layout closest to a ramp that climbs from the board-1 score
    to the hardest pool score. A breather is the easiest unused layout that is still allowed,
    so it dips below its neighbours. An introduction board must use its new idea; the board
    after one should use it too (test) when a layout allows it. Ties and noise come from the
    seeded jitter, so retries explore nearby orders.
    """
    floor = min(scores[i] for i in range(len(pool)) if tags[i] == {"short"})
    span = max(scores) - floor
    used: set[int] = set()
    introduced: set[str] = set()
    order: list[int] = []
    for p in range(1, TARGET_COUNT + 1):
        new = intro.get(p)
        if new is not None:
            introduced.add(new)
        previous = intro.get(p - 1)
        breather = p in BREATHERS
        target = floor + span * (p - 1) / (TARGET_COUNT - 1)
        best: int | None = None
        best_cost: tuple[float, int] | None = None
        for i in range(len(pool)):
            if i in used:
                continue
            t = tags[i]
            if not t or not t <= introduced:
                continue
            if new is not None and new not in t:
                continue
            if p > 1 and scores[i] < floor:
                continue
            if breather:
                cost = (scores[i] - floor) / span
            else:
                cost = abs(scores[i] - target) / span
            cost += noise * jitter.random()
            if previous is not None and previous not in t:
                cost += TEST_PENALTY
            if best_cost is None or (cost, i) < best_cost:
                best, best_cost = i, (cost, i)
        if best is None:
            return None
        used.add(best)
        order.append(best)
    return order


def plan(pool: list[dict[str, Any]]) -> list[int]:
    """Pick and order TARGET_COUNT boards from the pool. Returns pool indices in play order."""
    tags = [idea_tags(e) for e in pool]
    scores = [difficulty(e) for e in pool]
    intro = dict(IDEA_SCHEDULE)
    for attempt in range(PLAN_TRIES):
        jitter = random.Random(SEED + attempt)
        noise = 0.0 if attempt == 0 else PLAN_NOISE
        order = _try_plan(pool, tags, scores, intro, jitter, noise)
        if order is None:
            continue
        entries = [pool[i] for i in order]
        if check_plan(entries)[0] or breather_report(entries)[0]:
            continue
        print("plan: attempt %d" % attempt, file=sys.stderr)
        return order
    raise SystemExit("no board order meets the idea schedule and the breather rule")


def check_plan(entries: list[dict[str, Any]]) -> tuple[list[str], list[int]]:
    """Mirror of tests/test_level_plan.gd. Returns (failures, board numbers that add an idea)."""
    failures: list[str] = []
    tags = [idea_tags(e) for e in entries]
    seen: set[str] = set()
    new_at: list[int] = []
    for p, t in enumerate(tags, start=1):
        new = t - seen
        if len(new) > 1:
            failures.append("board %d adds %d ideas" % (p, len(new)))
        if new:
            new_at.append(p)
        seen |= t
    if len(tags[0]) > min(len(t) for t in tags):
        failures.append("board 1 does not have the fewest ideas")
    for a, b in zip(new_at, new_at[1:]):
        if b - a > MAX_IDEA_GAP:
            failures.append("ideas arrive %d boards apart (boards %d and %d)" % (b - a, a, b))
    if new_at[-1] < TARGET_COUNT - MAX_IDEA_GAP:
        failures.append("last new idea at board %d, needs board %d or later"
                        % (new_at[-1], TARGET_COUNT - MAX_IDEA_GAP))
    return failures, new_at


# Names for fresh boards only, given in order and skipping any shipped name (14 characters max).
FRESH_NAMES = [
    "Heron Quay", "Tallow Yard", "Wicket Lane", "Bramble Row", "Chalk Hill",
    "Marsh Gate", "Oat Field", "Cinder Way", "Harbor Steps", "Pilgrim Way",
    "Tern Cove", "Linnet Lane", "Quarry Walk", "Mistle Wood", "Hazel Bank",
    "Otter Ford", "Juniper Hill", "Rook Hollow", "Cobble Quay", "Willow Weir",
    "Stonewall", "Kettle Row", "Sedge Cove", "Lark Way", "Drift Lane",
    "Snow Hollow", "Alder Dell", "Crow Field", "Nettle Path", "Pewter Mill",
    "Blue Dell", "Thrush Ford", "Gull Steps", "Rowan Gate", "Lichen Way",
    "Brine Lane", "Sorrel Hill", "Moth Croft", "Hop Garden", "Fallow Dell",
    "Chestnut Row", "Quince Path", "Mallow Cove", "Teasel Ford", "Nutmeg Yard",
    "Cider Lane", "Tansy Hill", "Dunnock Way", "Plover Ford", "Ivy Steps",
    "Marl Croft", "Ember Dell", "Cairn Walk", "Sandy Croft", "Lantern Dell",
    "Tin Harbor", "Shell Croft", "Peat Ford", "Larkspur Way", "Hawthorn Dell",
]


def fresh_names(entries: list[dict[str, Any]], used: set[str]) -> list[dict[str, Any]]:
    """Names for fresh boards in FRESH_NAMES order, skipping every shipped name."""
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    pool = [name for name in FRESH_NAMES if name not in used]
    if len(pool) < len(entries):
        raise SystemExit("not enough unused fresh names: need %d, have %d" % (len(entries), len(pool)))
    return [dict(e, name=name) for e, name in zip(entries, pool)]


def assign_names(entries: list[dict[str, Any]], used: set[str]) -> list[dict[str, Any]]:
    free = [h + " " + t for h in NAME_HEADS for t in NAME_TAILS]
    free = [name for name in free if len(name) <= 14 and name not in used]
    names = iter(free)
    named = []
    for e in entries:
        named.append(e if "name" in e else dict(e, name=next(names)))
    return named


def entry_text(name: str, mask: list[str], clues: list[list[Any]], answer: list[list[int]]) -> str:
    lines = ['    {"name":%s,' % json.dumps(name)]
    lines.append('     "mask":[%s],' % ",".join(json.dumps(row) for row in mask))
    lines.append('     "clues":[%s],' % ",".join('["%s",%d,%d,%d]' % tuple(item) for item in clues))
    lines.append('     "answer":[%s]}' % ",".join("[%d,%d,%d]" % tuple(item) for item in answer))
    return "\n".join(lines)


def canonical_key(mask: list[str], runs: list[tuple[str, list[tuple[int, int]], int]]) -> tuple:
    return signature(mask, runs)


def difficulty(entry: dict[str, Any]) -> int:
    """Deterministic score from the level data only.

    links  = sum over runs of (run length - 1): the cell pairs that share a run, i.e. the
             constraints that have to be satisfied together. Pair-only boards have few.
    score  = 1000 * (open squares + links) + 10 * longest run + total of clue targets.
    Open squares alone would rank every 6x6 board above every 5x5 board, so no 6x6 board
    could ever be a breather after 5x5 boards; the links term separates the two sizes.
    The longest run and the target total break ties, so "lower than the next board" is strict.
    Every term is countable in GDScript from the mask and the clue list, so
    tests/test_breathers.gd computes the same number.
    """
    runs = runs_from_clues(entry["mask"], entry["clues"])
    open_n = sum(row.count(".") for row in entry["mask"])
    links = sum(len(cells) - 1 for _, cells, _ in runs)
    longest = max(len(cells) for _, cells, _ in runs)
    total = sum(target for _, _, target in runs)
    # 10*longest + total is below 1000 for every board here, so the first term decides.
    return 1000 * (open_n + links) + 10 * longest + total


def breather_report(entries: list[dict[str, Any]]) -> tuple[list[str], list[tuple[int, int, float, int]]]:
    """Check the breather rule on an ordered list. Returns (failures, rows of breather checks)."""
    scores = [difficulty(e) for e in entries]
    failures = []
    if sum(1 for s in scores if s < scores[0]) > 2:
        failures.append("board 1 is not among the 3 easiest")
    rows = []
    for b in BREATHERS:
        prev_avg = sum(scores[b - 5:b - 1]) / 4
        rows.append((b, scores[b - 1], prev_avg, scores[b]))
        if not scores[b - 1] < prev_avg:
            failures.append("board %d is not below the average of the 4 boards before it" % b)
        if not scores[b - 1] < scores[b]:
            failures.append("board %d is not below board %d" % (b, b + 1))
    return failures, rows


FRESH_WANT = {5: 12, 6: 12, 7: 12}
FRESH_DEFAULT_COUNT = 20


def shipped_entries() -> list[dict[str, Any]]:
    """Shipped boards, read from the FIXTURES list in level_factory.gd (read only)."""
    text = FACTORY.read_text()
    start = text.index("const FIXTURES: Array = [")
    end = text.index("\n]\n\n\nstatic func make")
    body = text[start:end]
    entries: list[dict[str, Any]] = []
    pattern = re.compile(
        r'\{"name":"([^"]+)",\s*"mask":\[(.*?)\],\s*"clues":\[(.*?)\],\s*"answer":\[(.*?)\]\}', re.S)
    for match in pattern.finditer(body):
        mask = re.findall(r'"([#.]+)"', match.group(2))
        clues = [[a, int(b), int(c), int(d)]
                 for a, b, c, d in re.findall(r'\["([AD])",(\d+),(\d+),(\d+)\]', match.group(3))]
        answer = [[int(a), int(b), int(c)]
                  for a, b, c in re.findall(r'\[(\d+),(\d+),(\d+)\]', match.group(4))]
        entries.append({"name": match.group(1), "mask": mask, "clues": clues, "answer": answer})
    return entries


def fresh_main(argv: list[str]) -> None:
    """--fresh SEED [--count N] [--out PATH]: new verified boards that are not shipped boards.

    Uses the same pool builder and checks as shipped boards. Does not follow the idea schedule
    or breather rule (fresh boards need not). Writes nothing under games/.
    """
    import argparse
    import time

    parser = argparse.ArgumentParser(prog="kakuro-compass.py --fresh")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=FRESH_DEFAULT_COUNT)
    parser.add_argument("--out", type=Path, default=None)
    args = parser.parse_args(argv)
    if args.count < 1:
        raise SystemExit("--count must be at least 1")
    if args.out is not None:
        target = args.out.resolve()
        if (ROOT / "games").resolve() in target.parents or target == (ROOT / "games").resolve():
            raise SystemExit("--out must not point into games/")

    started = time.monotonic()
    shipped = shipped_entries()
    shipped_keys = {signature(e["mask"], runs_from_clues(e["mask"], e["clues"])) for e in shipped}
    shipped_names = {e["name"] for e in shipped}

    rng = random.Random(args.fresh)
    seen: set[tuple] = set(shipped_keys)   # shipped layouts are never generated again
    pools: list[list[dict[str, Any]]] = []
    for tier in POOL_TIERS:
        made_pool, attempts = gen_pool(tier["size"], FRESH_WANT[tier["size"]], rng, tier, seen)
        print("fresh pool %dx%d: %d attempts, %d new layouts"
              % (tier["size"], tier["size"], attempts, len(made_pool)), file=sys.stderr)
        pools.append(made_pool)

    # Round-robin over the size bands so the new set mixes 5x5, 6x6 and 7x7 boards.
    chosen: list[dict[str, Any]] = []
    position = [0] * len(pools)
    while len(chosen) < args.count and any(position[k] < len(pools[k]) for k in range(len(pools))):
        for k in range(len(pools)):
            if len(chosen) >= args.count:
                break
            if position[k] < len(pools[k]):
                chosen.append(pools[k][position[k]])
                position[k] += 1
    made = len(chosen)

    verified_entries: list[dict[str, Any]] = []
    chosen_keys: set[tuple] = set()
    for candidate in chosen:
        errors, _, _ = verify_entry(candidate)
        key = signature(candidate["mask"], runs_from_clues(candidate["mask"], candidate["clues"]))
        if errors:
            print("reject (verify): " + "; ".join(errors), file=sys.stderr)
            continue
        if key in shipped_keys or key in chosen_keys:
            print("reject (duplicate)", file=sys.stderr)
            continue
        chosen_keys.add(key)
        verified_entries.append(candidate)

    named = fresh_names(verified_entries, shipped_names)
    shipped_duplicates = sum(
        1 for e in named
        if signature(e["mask"], runs_from_clues(e["mask"], e["clues"])) in shipped_keys)
    verified = len(named)

    if args.out is not None:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        rows = [{"name": e["name"], "mask": e["mask"], "clues": e["clues"], "answer": e["answer"]}
                for e in named]
        args.out.write_text(json.dumps(rows, indent=1) + "\n")
        print("wrote %s" % args.out, file=sys.stderr)

    seconds = time.monotonic() - started
    print("FRESH kakuro-compass seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (args.fresh, made, verified, shipped_duplicates, seconds))
    raise SystemExit(0 if made == verified == args.count and shipped_duplicates == 0 else 1)


def main() -> None:
    if "--fresh" in sys.argv:
        fresh_main(sys.argv[1:])
        return
    write = "--write" in sys.argv
    text = FACTORY.read_text()
    failures: list[str] = []
    rng = random.Random(SEED)
    seen: set[tuple] = set()
    pool: list[dict[str, Any]] = []
    for tier in POOL_TIERS:
        made, attempts = gen_pool(tier["size"], tier["want"], rng, tier, seen)
        print("pool %dx%d: %d attempts, %d unique layouts"
              % (tier["size"], tier["size"], attempts, len(made)), file=sys.stderr)
        pool.extend(made)

    order = plan(pool)
    entries = assign_names([pool[i] for i in order], set())
    if len(entries) != TARGET_COUNT:
        raise SystemExit("plan built %d boards, need %d" % (len(entries), TARGET_COUNT))

    plan_failures, new_at = check_plan(entries)
    breather_failures, rows = breather_report(entries)
    failures += plan_failures + breather_failures
    tags = [idea_tags(e) for e in entries]

    print("%-6s %-18s %-5s %-5s %-6s %-7s %s" % ("board", "name", "size", "open", "runs",
          "score", "new idea"), file=sys.stderr)
    seen_tags: set[str] = set()
    for p, e in enumerate(entries, start=1):
        new = sorted(tags[p - 1] - seen_tags)
        seen_tags |= tags[p - 1]
        print("%-6d %-18s %-5s %-5d %-6d %-7d %s" % (
            p, e["name"], "%dx%d" % (len(e["mask"]), len(e["mask"])),
            sum(row.count(".") for row in e["mask"]), len(e["clues"]), difficulty(e),
            ", ".join(new)), file=sys.stderr)

    minutes = sum(MINUTES[len(e["mask"])] for e in entries)
    by_size: dict[int, int] = {}
    for e in entries:
        by_size[len(e["mask"])] = by_size.get(len(e["mask"]), 0) + 1
    print("breathers: " + ", ".join("%d (%d < %.0f)" % (b, score, avg)
          for b, score, avg, _ in [(r[0], r[1], r[2], r[3]) for r in rows]), file=sys.stderr)
    print("runway: %s = %d min (%.1f h)" % (
        " + ".join("%d x %dx%d at %d min" % (c, s, s, MINUTES[s]) for s, c in sorted(by_size.items())),
        minutes, minutes / 60), file=sys.stderr)

    for idx, entry in enumerate(entries, start=1):
        errors, _, _ = verify_entry(entry)
        if errors:
            failures.append("board %d (%s): %s" % (idx, entry["name"], "; ".join(errors)))
    names = [e["name"] for e in entries]
    if len(set(names)) != len(names):
        failures.append("duplicate board names")
    sigs = [signature(e["mask"], runs_from_clues(e["mask"], e["clues"])) for e in entries]
    if len(set(sigs)) != len(sigs):
        failures.append("duplicate board layouts (up to rotation and reflection)")
    if failures:
        for line in failures:
            print("FAIL: " + line, file=sys.stderr)
        raise SystemExit(1)
    print("all %d boards verified: unique solution, plan and breather checks, distinct names and "
          "layouts under the 8 symmetries" % len(entries), file=sys.stderr)

    block = ",\n".join(entry_text(e["name"], e["mask"], e["clues"], e["answer"]) for e in entries)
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
