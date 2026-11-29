#!/usr/bin/env python3
"""Generate and verify the Numberlink Paths boards (levels 1..110).

Stdlib only and deterministic: fixed seeds drive every board, so the same
command always prints the same GDScript. Levels 1..2 are the kept original boards,
copied verbatim; levels 3..110 are generated here.

Rules (match games/numberlink-paths/scripts/rules.gd):
  * square board of size n, cell p = row * n + col
  * k numbered pairs (2 to 5); each pair has two endpoints
  * every square is covered: a solution gives each square a colour 1..k
  * each colour is one route joining its two endpoints through orthogonal steps
  * a route is induced: it never touches itself except along its own steps,
    which keeps each route a plain path and makes boards uniquely solvable

Uniqueness is proven by an exhaustive route solver: routes are placed pair by
pair, every placement is a candidate solution, and the search prunes a branch
when a free square can no longer be covered or a pair can no longer connect.
A board is accepted only when the solver finds exactly one solution and that
solution is the generated colouring. Boards equal up to the eight square
symmetries and pair relabelling are rejected as duplicates.

Level plan (DESIGN.md, Level plan): the board list is a ladder of steps (board size,
pair count) that ascend, and ideas arrive one at a time. Each idea is a tag computed
from the board data (endpoints and the reference solution), see idea_tags() and
IDEA_NAMES in scripts/level_plan.gd, which mirrors it. INTRO gives the board where
each idea first appears; BREATHERS are the easier boards. plan_check() asserts the
schedule and the breather rule before anything is written.

Usage:
  python3 tools/levelgen/numberlink-paths.py > games/numberlink-paths/scripts/level_factory.gd
  python3 tools/levelgen/numberlink-paths.py --write
The summary (sizes, pair counts, solver effort, ideas, breathers) goes to stderr.
"""
import random
import sys
import os
import collections
import json
import re

SEED = 20261201
# Board 1 must be among the three easiest boards, so no generated board is easier.
BOARD1_EFFORT = 64
TOTAL_LEVELS = 110

# Levels 1..2: the original 4x4 two-pair boards, one per symmetry class, kept exactly as
# they were. The other four originals (Distant Shores, Quiet Corner, Tangled Garden,
# Homeward Lines) were rotations or reflections of Garden Crossing and were removed.
# Each entry: name, endpoints [[cell, colour], ...], solution colouring (cell order).
EXISTING = [
    ("Two Trails", [[9, 1], [15, 1], [0, 2], [6, 2]],
     [2, 1, 1, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 2, 2, 1]),
    ("Garden Crossing", [[3, 1], [10, 1], [9, 2], [15, 2]],
     [1, 1, 1, 1, 1, 2, 2, 2, 1, 2, 1, 2, 1, 1, 1, 2]),
]

# Ladder: (board size, pairs, new boards). Steps ascend by size, then by pair count, and
# each step changes at most one idea. The 4x4 two-pair boards are the two originals, so
# the 4x4 three-pair step follows at once. Sum of new boards: TOTAL_LEVELS - 2.
PLAN: list[tuple[int, int, int]] = [
    (4, 3, 5),
    (5, 3, 11), (5, 4, 44),
    (6, 3, 23), (6, 5, 12),
    (7, 4, 8), (7, 5, 5),
]

# Ideas: board (1-based) -> the idea first used there. Board 1 holds only the core
# (CORE below); board 2 is the original Garden Crossing, which already has adjacent
# ends of two pairs. Gaps between introductions are at most 12 and the last one is at
# board 98 (TOTAL_LEVELS - 12). Each introduced idea is used on the next two boards.
CORE = ("corner",)
INTRO: dict[int, str] = {
    2: "touch",     # adjacent ends of two different pairs (kept original, board 2)
    3: "pairs3",    # a third pair (first board of the 4x4 three-pair step)
    8: "big5",      # a 5x5 board
    19: "pairs4",   # a fourth pair (first board of the 5x5 four-pair step)
    30: "sameside", # a pair with both ends on one outer side (before hug, which implies it)
    41: "centre",   # a route end in the middle of a 5x5 or larger board
    52: "hug",      # a route covering a whole outer side with both ends on it
    63: "big6",     # a 6x6 board
    74: "long",     # a route of at least three squares per side
    86: "pairs5",   # a fifth pair
    98: "big7",     # a 7x7 board
}
# 1-based breather boards: one per 9 boards, nudged off step starts and intro boards.
BREATHERS = [9, 17, 27, 36, 45, 54, 64, 72, 81, 90, 99, 108]

IDEA_NAMES = {
    "corner": "a route end on a corner square",
    "touch": "ends of two different routes side by side",
    "pairs3": "a third pair",
    "pairs4": "a fourth pair",
    "pairs5": "a fifth pair",
    "big5": "a 5x5 board",
    "big6": "a 6x6 board",
    "big7": "a 7x7 board",
    "centre": "a route end in the middle of a 5x5 or larger board",
    "hug": "a route that covers a whole outer side with both its ends on that side",
    "long": "a long route: at least three squares per side of the board",
    "sameside": "a pair with both ends on one outer side",
}

# Names are built from these pools, never copied; the generator checks uniqueness.
FIRST_WORDS = [
    "Amber", "Birch", "Brook", "Cedar", "Clover", "Dusk", "Ember", "Fern",
    "Glade", "Hollow", "Juniper", "Lantern", "Maple", "Mist", "Moss", "Oak",
    "Pearl", "Reed", "Sable", "Willow", "Thistle", "Velvet", "Winter", "Harbor",
    "Plum", "Sage", "Linden", "Orchard", "Quiet", "Silver",
]
SECOND_WORDS = [
    "Path", "Gate", "Lane", "Ridge", "Pond", "Meadow", "Bridge", "Glen",
    "Kettle", "Stile", "Garden", "Ferry", "Well", "Bend", "Hedge", "Trail",
    "Steps", "Terrace", "Arbor", "Ledger",
]


def neighbors(p: int, n: int) -> list[int]:
    r, c = divmod(p, n)
    out = []
    if r > 0:
        out.append(p - n)
    if r < n - 1:
        out.append(p + n)
    if c > 0:
        out.append(p - 1)
    if c < n - 1:
        out.append(p + 1)
    return out


def solve(n: int, pairs: list[tuple[int, int]], limit: int = 2) -> tuple[int, list[int] | None, int]:
    """Exhaustive count of full-coverage induced route systems, stopping at `limit`.

    Returns (solution_count, first_solution_colouring_or_None, search_nodes).
    Pair i's route runs from pairs[i][0] to pairs[i][1]. Every endpoint is
    occupied from the start, so no route may pass another pair's endpoint.
    """
    k = len(pairs)
    total = n * n
    used = [False] * total
    for a, b in pairs:
        used[a] = True
        used[b] = True
    found: list[list[int]] = []
    nodes = [0]
    routes: list[list[int]] = []

    def prune_ok(next_i: int) -> bool:
        free = [p for p in range(total) if not used[p]]
        if not free:
            return next_i == k
        seeds = []
        for j in range(next_i, k):
            seeds.extend(pairs[j])
        seen: set[int] = set()
        stack: list[int] = []
        for s in seeds:
            for q in neighbors(s, n):
                if not used[q] and q not in seen:
                    seen.add(q)
                    stack.append(q)
        while stack:
            p = stack.pop()
            for q in neighbors(p, n):
                if not used[q] and q not in seen:
                    seen.add(q)
                    stack.append(q)
        if len(seen) != len(free):
            return False
        for j in range(next_i, k):
            a, b = pairs[j]
            if not any(q == b or (not used[q] and q in seen) for q in neighbors(a, n)):
                return False
        return True

    def route(i: int, head: int, path: list[int], inpath: set[int]) -> None:
        nodes[0] += 1
        if len(found) >= limit:
            return
        a, b = pairs[i]
        for q in neighbors(head, n):
            if len(found) >= limit:
                return
            if q == b:
                if any(x != head and x in inpath for x in neighbors(q, n)):
                    continue
                path.append(q)
                routes.append(list(path))
                if i + 1 == k:
                    if all(used):
                        found.append(paint(total, routes))
                elif prune_ok(i + 1):
                    route(i + 1, pairs[i + 1][0], [pairs[i + 1][0]], {pairs[i + 1][0]})
                routes.pop()
                path.pop()
                continue
            if used[q]:
                continue
            if any(x != head and x in inpath for x in neighbors(q, n)):
                continue
            path.append(q)
            inpath.add(q)
            used[q] = True
            route(i, q, path, inpath)
            path.pop()
            inpath.discard(q)
            used[q] = False

    if not prune_ok(0):
        return 0, None, 0
    route(0, pairs[0][0], [pairs[0][0]], {pairs[0][0]})
    return len(found), (found[0] if found else None), nodes[0]


def paint(total: int, routes: list[list[int]]) -> list[int]:
    col = [0] * total
    for colour, cells in enumerate(routes, start=1):
        for p in cells:
            col[p] = colour
    return col


def grow_layout(n: int, k: int, rng: random.Random) -> tuple[list[tuple[int, int]], list[int]] | None:
    """Random growth: k induced routes start on random squares and extend from either
    end until they cover the board. Returns (pairs, colouring) if the board is full."""
    total = n * n
    owner = [0] * total
    routes: list[list[int]] = []
    for c, s in enumerate(rng.sample(range(total), k), start=1):
        owner[s] = c
        routes.append([s])
    while True:
        cands: list[tuple[float, float, int, int, int]] = []
        for c, cells in enumerate(routes, start=1):
            for end_index in (0, -1):
                if len(cells) == 1 and end_index == -1:
                    continue
                e = cells[end_index]
                for q in neighbors(e, n):
                    if owner[q]:
                        continue
                    if any(x != e and owner[x] == c for x in neighbors(q, n)):
                        continue
                    free_nb = sum(1 for x in neighbors(q, n) if owner[x] == 0)
                    cands.append((free_nb + rng.random() * 1.5, rng.random(), c, end_index, q))
        if not cands:
            break
        cands.sort()
        _, _, c, end_index, q = cands[0] if rng.random() < 0.7 else rng.choice(cands)
        owner[q] = c
        if end_index == 0:
            routes[c - 1].insert(0, q)
        else:
            routes[c - 1].append(q)
    if not all(owner):
        return None
    pairs = [(cells[0], cells[-1]) for cells in routes]
    if any(a == b for a, b in pairs):
        return None
    return pairs, owner


def is_valid_colouring(n: int, pairs: list[tuple[int, int]], col: list[int]) -> bool:
    """Independent check of a colouring against the rules, one colour at a time."""
    for colour, (a, b) in enumerate(pairs, start=1):
        cells = [p for p in range(n * n) if col[p] == colour]
        if a not in cells or b not in cells:
            return False
        for p in cells:
            same = sum(1 for x in neighbors(p, n) if col[x] == colour)
            if same != (1 if p in (a, b) else 2):
                return False
        seen = {cells[0]}
        stack = [cells[0]]
        while stack:
            p = stack.pop()
            for x in neighbors(p, n):
                if col[x] == colour and x not in seen:
                    seen.add(x)
                    stack.append(x)
        if len(seen) != len(cells):
            return False
    return all(v != 0 for v in col)


def canonical(n: int, pairs: list[tuple[int, int]]) -> tuple[int, tuple]:
    """Smallest key over the eight square symmetries; pairs are unordered sets."""
    best = None
    for transform in range(8):
        mapping = []
        for p in range(n * n):
            r, c = divmod(p, n)
            if transform & 4:
                r, c = c, r
            if transform & 1:
                c = n - 1 - c
            if transform & 2:
                r = n - 1 - r
            mapping.append(r * n + c)
        key = tuple(sorted(tuple(sorted((mapping[a], mapping[b]))) for a, b in pairs))
        if best is None or key < best:
            best = key
    return (n, best)


def build_level(n: int, k: int, seen: set, rng: random.Random) -> tuple[list[tuple[int, int]], list[int], int]:
    for _ in range(100000):
        layout = grow_layout(n, k, rng)
        if layout is None:
            continue
        pairs, owner = layout
        key = canonical(n, pairs)
        if key in seen:
            continue
        count, answer, nodes = solve(n, pairs, 2)
        if count != 1 or answer != owner:
            continue
        seen.add(key)
        return pairs, owner, nodes
    raise SystemExit("could not build a unique %dx%d board with %d pairs" % (n, n, k))


def pick_names(count: int, taken: set[str], rng: random.Random) -> list[str]:
    pairs = [(a, b) for a in FIRST_WORDS for b in SECOND_WORDS]
    rng.shuffle(pairs)
    names: list[str] = []
    for a, b in pairs:
        name = "%s %s" % (a, b)
        if name in taken or name in names:
            continue
        names.append(name)
        if len(names) == count:
            return names
    raise SystemExit("not enough unique names")


def endpoints_list(pairs: list[tuple[int, int]]) -> list[list[int]]:
    out: list[list[int]] = []
    for colour, (a, b) in enumerate(pairs, start=1):
        out.append([a, colour])
        out.append([b, colour])
    return out


def gd_ints(values: list[int]) -> str:
    return "[" + ",".join(str(v) for v in values) + "]"


def difficulty(n: int, pairs: list[tuple[int, int]]) -> int:
    """Solver effort: search nodes of the exhaustive route solver. Every accepted board
    has exactly one solution, so the search runs to the end of the tree and the count
    is the whole tree's size. tests/test_breathers.gd counts the same nodes."""
    return solve(n, pairs, 2)[2]


def idea_tags(n: int, pairs: list[tuple[int, int]], owner: list[int]) -> set[str]:
    """Ideas one board uses, from its endpoints and reference solution. Mirrors
    idea_tags in scripts/level_plan.gd; the two must agree."""
    tags: set[str] = set()
    ends: dict[int, int] = {}
    ends_of: dict[int, list[int]] = {}
    for colour, (a, b) in enumerate(pairs, start=1):
        ends[a] = colour
        ends[b] = colour
        ends_of[colour] = [a, b]
    if {0, n - 1, n * (n - 1), n * n - 1} & set(ends):
        tags.add("corner")
    for p, colour in ends.items():
        if any(q in ends and ends[q] != colour for q in neighbors(p, n)):
            tags.add("touch")
            break
    k = len(pairs)
    if k >= 3:
        tags.add("pairs3")
    if k >= 4:
        tags.add("pairs4")
    if k >= 5:
        tags.add("pairs5")
    if n >= 5:
        tags.add("big5")
    if n >= 6:
        tags.add("big6")
    if n >= 7:
        tags.add("big7")
    if n >= 5:
        if n % 2:
            mid = (n // 2) * n + n // 2
            middle = {mid}
        else:
            h = n // 2
            middle = {(h - 1) * n + h - 1, (h - 1) * n + h, h * n + h - 1, h * n + h}
        if middle & set(ends):
            tags.add("centre")
        sides = [
            [c for c in range(n)],
            [(n - 1) * n + c for c in range(n)],
            [r * n for r in range(n)],
            [r * n + n - 1 for r in range(n)],
        ]
        for side in sides:
            colours = {owner[p] for p in side}
            if len(colours) == 1 and all(e in side for e in ends_of[owner[side[0]]]):
                tags.add("hug")
    if n >= 5:
        for side in sides:
            if any(a in side and b in side for a, b in pairs):
                tags.add("sameside")
                break
        counts = collections.Counter(owner)
        if counts and max(counts.values()) >= 3 * n:
            tags.add("long")
    return tags


def core_and_intro_at(p: int) -> set[str]:
    """Ideas a board at 1-based position p may use: the core plus every idea introduced
    at or before p."""
    allowed = set(CORE)
    for q, tag in INTRO.items():
        if q <= p:
            allowed.add(tag)
    return allowed


def required_at(p: int) -> set[str]:
    """Ideas that must appear on board p: the idea introduced one or two boards earlier."""
    need: set[str] = set()
    for q, tag in INTRO.items():
        if p in (q + 1, q + 2):
            need.add(tag)
    return need


def feasible(tags: set[str], p: int) -> bool:
    if not tags <= core_and_intro_at(p):
        return False
    if not required_at(p) <= tags:
        return False
    if p in INTRO and INTRO[p] not in tags:
        return False
    return True


def fill_plan(steps: list[tuple[int, int, int, list[dict]]], rng: random.Random) -> list[dict]:
    """Assign pool boards to positions. Breathers are filled first with the easiest
    feasible boards; the rest follow a rising ramp across each step's pool."""
    chosen_all: list[dict] = []
    position = 3  # board 1 and 2 are the originals
    for n, k, count, pool in steps:
        positions = list(range(position, position + count))
        position += count
        for _attempt in range(200):
            picks = _fill_step(pool, positions, rng)
            if picks is not None:
                break
        else:
            raise SystemExit("no feasible board order for %dx%d/%d pairs" % (n, n, k))
        chosen_all.extend(picks)
    return chosen_all


def _fill_step(pool: list[dict], positions: list[int], rng: random.Random) -> list[dict] | None:
    order = sorted(pool, key=lambda c: c["nodes"])
    used: set[int] = set()
    picks: dict[int, dict] = {}
    for p in positions:
        if p not in BREATHERS:
            continue
        for idx, cand in enumerate(order):
            if idx not in used and feasible(cand["tags"], p):
                used.add(idx)
                picks[p] = cand
                break
        else:
                return None
    ramp = [p for p in positions if p not in BREATHERS]
    lo, hi = int(0.1 * len(order)), int(0.9 * len(order))
    for j, p in enumerate(ramp):
        target = lo + (hi - lo) * j // max(1, len(ramp) - 1)
        best = None
        for idx, cand in enumerate(order):
            if idx in used or not feasible(cand["tags"], p):
                continue
            if best is None or abs(idx - target) < abs(best[0] - target):
                best = (idx, cand)
        if best is None:
            return None
        used.add(best[0])
        picks[p] = best[1]
    return [picks[p] for p in positions]


def plan_check(rows: list[tuple], scores: list[int]) -> None:
    """Asserts the idea schedule and the breather rule (QA checklist L5, L6, L7)."""
    count = len(rows)
    tags = [r["tags"] for r in rows]
    fewest = min(len(t) for t in tags)
    assert len(tags[0]) == fewest, "board 1 must have the fewest ideas"
    seen: set[str] = set(CORE)
    intro_boards = []
    for index, t in enumerate(tags, start=1):
        fresh = t - seen
        assert len(fresh) <= 1, "board %d adds more than one idea: %s" % (index, sorted(fresh))
        if fresh:
            intro_boards.append((index, fresh.pop()))
        seen |= t
    assert intro_boards[0][0] <= 12, "first idea must arrive by board 12"
    for a, b in zip(intro_boards, intro_boards[1:]):
        assert b[0] - a[0] <= 12, "ideas more than 12 boards apart before board %d" % b[0]
    assert intro_boards[-1][0] >= count - 12, "last new idea must fall at or after board %d" % (count - 12)
    for board, tag in intro_boards:
        for follow in range(board + 1, min(board + 2, count) + 1):
            assert tag in tags[follow - 1], "idea %s from board %d is missing on board %d" % (tag, board, follow)
    for t in tags:
        for tag in t:
            assert tag in IDEA_NAMES, "idea %s has no name" % tag
    assert [b for b, _ in intro_boards] == sorted(INTRO), "intro schedule differs from INTRO"
    check_breathers(rows, scores)


def check_breathers(rows: list[tuple], scores: list[int]) -> None:
    """Each breather scores below the mean of the up to four same-step boards before it,
    and below the board after it. Board 1 is among the three easiest."""
    keys = [(r["n"], len(r["pairs"])) for r in rows]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        assert b + 1 < len(rows) and keys[b + 1] == keys[b], "breather %d needs a same-step board after it" % p
        first = b
        while first > 0 and keys[first - 1] == keys[b] and b - first < 4:
            first -= 1
        before = scores[first:b]
        assert before and scores[b] * len(before) < sum(before), "no breather at board %d" % p
        assert scores[b] < scores[b + 1], "breather %d is not below board %d" % (p, p + 1)


def build_pool(n: int, k: int, want: int, seen: set, rng: random.Random) -> list[dict]:
    """Unique boards of one step, each with its solver effort and ideas."""
    pool: list[dict] = []
    tries = 0
    while len(pool) < want and tries < 400000:
        tries += 1
        layout = grow_layout(n, k, rng)
        if layout is None:
            continue
        pairs, owner = layout
        key = canonical(n, pairs)
        if key in seen:
            continue
        count, answer, nodes = solve(n, pairs, 2)
        if count != 1 or answer != owner or nodes <= BOARD1_EFFORT:
            continue
        seen.add(key)
        pool.append({"n": n, "pairs": pairs, "owner": owner, "nodes": nodes,
                     "tags": idea_tags(n, pairs, owner)})
    if len(pool) < want:
        raise SystemExit("pool for %dx%d/%d pairs has %d boards, needs %d" % (n, n, k, len(pool), want))
    return pool


def main() -> None:
    write = "--write" in sys.argv[1:]
    seen: set[tuple[int, tuple]] = set()
    originals: list[dict] = []
    for name, ends, solution in EXISTING:
        n = int(round(len(solution) ** 0.5))
        pairs = [(ends[0][0], ends[1][0]), (ends[2][0], ends[3][0])]
        if not is_valid_colouring(n, pairs, solution):
            raise SystemExit("existing board %r is not a valid colouring" % name)
        count, answer, nodes = solve(n, pairs, 2)
        if count != 1 or answer != solution:
            raise SystemExit("existing board %r does not have exactly one solution" % name)
        seen.add(canonical(n, pairs))
        originals.append({"name": name, "n": n, "pairs": pairs, "owner": list(solution),
                          "nodes": nodes, "tags": idea_tags(n, pairs, list(solution))})

    steps = []
    for n, k, how_many in PLAN:
        pool_rng = random.Random(SEED + n * 7919 + k * 131)
        want = {(4, 3): 5, (5, 3): 120, (5, 4): 400, (6, 3): 120, (6, 5): 120, (7, 4): 60, (7, 5): 60}[(n, k)]
        pool = build_pool(n, k, max(want, how_many), seen, pool_rng)
        steps.append((n, k, how_many, pool))
    if sum(s[2] for s in steps) + len(originals) != TOTAL_LEVELS:
        raise SystemExit("plan does not add up to %d levels" % TOTAL_LEVELS)

    plan_rng = random.Random(SEED + 17)
    new_rows = fill_plan(steps, plan_rng)
    rows = originals + new_rows

    name_rng = random.Random(SEED + 5)
    names = pick_names(len(new_rows), {o["name"] for o in originals}, name_rng)
    for row, name in zip(new_rows, names):
        row["name"] = name

    if len({r["name"] for r in rows}) != len(rows):
        raise SystemExit("duplicate level names")
    all_keys = [canonical(r["n"], r["pairs"]) for r in rows]
    if len(set(all_keys)) != len(all_keys):
        raise SystemExit("duplicate boards up to symmetry and pair relabelling")

    # Re-verify every final level from scratch, and the plan.
    for index, r in enumerate(rows, start=1):
        count, answer, _ = solve(r["n"], r["pairs"], 3)
        if count != 1 or answer != r["owner"] or not is_valid_colouring(r["n"], r["pairs"], r["owner"]):
            raise SystemExit("level %d (%s) failed verification" % (index, r["name"]))
        r["tags"] = idea_tags(r["n"], r["pairs"], r["owner"])
    scores = [difficulty(r["n"], r["pairs"]) for r in rows]
    plan_check(rows, scores)

    lines = []
    sizes: dict[str, int] = {}
    for index, (r, score) in enumerate(zip(rows, scores), start=1):
        key = "%dx%d/%d pairs" % (r["n"], r["n"], len(r["pairs"]))
        sizes[key] = sizes.get(key, 0) + 1
        mark = "  breather" if index in BREATHERS else ""
        new = INTRO.get(index, "")
        lines.append("level %3d  %dx%d  %d pairs  score %8d%s  %-8s %s" % (
            index, r["n"], r["n"], len(r["pairs"]), score, mark, new, r["name"]))
    sys.stderr.write("\n".join(lines) + "\n")
    sys.stderr.write("levels %d; boards %s; every level has exactly 1 solution\n" % (
        len(rows), ", ".join("%s x%d" % (k, v) for k, v in sorted(sizes.items()))))
    sys.stderr.write("idea schedule: %s\n" % ", ".join("%d %s" % (b, t) for b, t in sorted(INTRO.items())))

    body = []
    for r in rows:
        ends = endpoints_list(r["pairs"])
        body.append('\t{"name":"%s","endpoints":[%s],"solution":%s}' % (
            r["name"], ",".join("[%d,%d]" % (p, c) for p, c in ends), gd_ints(r["owner"])))
    text = "\n".join([
        'extends RefCounted',
        '## Numberlink Paths boards in ramp order: the original 4x4 boards, then 4x4 to 7x7',
        '## boards with 2 to 5 pairs. Each solution is the only one; tools/levelgen/numberlink-paths.py',
        '## proves it with an exhaustive route solver, and tests recount every board.',
        'const COUNT: int = %d' % TOTAL_LEVELS,
        'const FIXTURES: Array = [',
        ",\n".join(body),
        ']',
        'static func make(index: int) -> Dictionary:',
        '    var fixture: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]',
        '    var size: int = int(round(sqrt(float(fixture["solution"].size()))))',
        '    return {"name": fixture["name"], "size": size,',
        '        "endpoints": fixture["endpoints"].duplicate(true)}',
        'static func reference_solution(index: int) -> Array:',
        '    return FIXTURES[clampi(index, 0, COUNT - 1)]["solution"].duplicate()',
        '',
    ])
    if write:
        path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                            "games", "numberlink-paths", "scripts", "level_factory.gd")
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(text)
        sys.stderr.write("wrote %s\n" % os.path.normpath(path))
    else:
        sys.stdout.write(text)


# ---------------------------------------------------------------- fresh boards (L8)
SLUG = "numberlink-paths"
FACTORY = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                       "games", "numberlink-paths", "scripts", "level_factory.gd")
GAMES_DIR = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "games"))
#: Board sizes and pair counts for fresh boards, cycled in order (ramp steps of the plan).
FRESH_STEPS = [(4, 3), (5, 3), (5, 4), (6, 3), (6, 5), (7, 4), (7, 5)]


def pairs_of(endpoints: list[list[int]]) -> list[tuple[int, int]]:
    by_colour: dict[int, list[int]] = {}
    for cell, colour in endpoints:
        by_colour.setdefault(int(colour), []).append(int(cell))
    return [(cells[0], cells[1]) for _, cells in sorted(by_colour.items())]


def shipped_rows() -> list[dict]:
    """The boards currently shipped in level_factory.gd, read from the file."""
    with open(FACTORY, encoding="utf-8") as handle:
        text = handle.read()
    rows = []
    for chunk in re.findall(r'\{"name":"[^"]*","endpoints":\[.*?\],"solution":\[[^\]]*\]\}', text):
        row = json.loads(chunk)
        n = int(round(len(row["solution"]) ** 0.5))
        rows.append({"name": row["name"], "n": n, "pairs": pairs_of(row["endpoints"]),
                     "owner": row["solution"]})
    if len(rows) != TOTAL_LEVELS:
        raise SystemExit("expected %d shipped boards, found %d" % (TOTAL_LEVELS, len(rows)))
    return rows


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Pebble Trail", "Lantern Walk", "Thatched Lane", "Stile Corner", "Copse Path",
    "Meadow Track", "Hedgerow Way", "Tangle Lane", "Bluebell Path", "Stepping Stones",
    "Footbridge", "Lych Path", "Drovers Road", "Ferry Track", "Quarry Path",
    "Shepherd Way", "Winding Lane", "Pilgrim Track", "Orchard Walk", "Hazel Lane",
    "Thrush Path", "Moss Track", "Clover Lane", "Snail Trail", "Ivy Path",
    "Hollow Lane", "Brook Path", "Ridge Track", "Wild Garden", "Sunken Lane",
    "Foxglove Path", "Gorse Track", "Bramble Way", "Cairn Path", "Hedge Gate",
    "Ferny Lane", "Honeysuckle Path", "Old Drove", "Otter Track", "Sedge Walk",
    "Reedbed Path", "Nettle Lane", "Juniper Track", "Larch Way", "Beech Walk",
    "Lavender Path", "Kestrel Lane", "Thyme Track", "Chalk Path", "Mill Lane",
    "Sheep Track", "Hawthorn Way", "Pond Path", "Iris Lane", "Acorn Walk",
    "Sparrow Track", "Cobble Path", "Wicket Lane", "Lark Track", "Rosemary Way",
    "Willow Path", "Tansy Lane", "Woodpecker Lane", "Dragonfly Path",
]


def fresh_main(argv: list[str]) -> int:
    """`--fresh SEED [--count N] [--out PATH]`: new boards only, never written to games/."""
    import argparse
    import json
    import time
    parser = argparse.ArgumentParser(prog="numberlink-paths.py --fresh")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=20)
    parser.add_argument("--out", default=None)
    args = parser.parse_args(argv)
    if args.out is not None and GAMES_DIR in os.path.normpath(os.path.abspath(args.out)):
        parser.error("--out must not point inside games/")
    started = time.time()
    shipped = shipped_rows()
    shipped_keys = {canonical(r["n"], r["pairs"]) for r in shipped}
    shipped_names = {r["name"] for r in shipped}
    seen = set(shipped_keys)
    made: list[dict] = []
    steps = list(FRESH_STEPS)
    turn = 0
    while len(made) < args.count and steps:
        n, k = steps[turn % len(steps)]
        try:
            pool = build_pool(n, k, 1, seen, random.Random(args.fresh * 1009 + len(made)))
        except SystemExit:
            # This size/pair step has no unused boards left: drop it and use the rest.
            steps.remove((n, k))
            continue
        made.append(pool[0])
        turn += 1
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates")
        return 1
    name_pool = [name for name in FRESH_NAMES if name not in shipped_names]
    if len(name_pool) < len(made):
        print("not enough unused fresh names: need %d, have %d" % (len(made), len(name_pool)))
        return 1
    names = name_pool[:len(made)]
    verified = 0
    keys: set = set()
    for row, name in zip(made, names):
        row["name"] = name
        key = canonical(row["n"], row["pairs"])
        count, answer, _ = solve(row["n"], row["pairs"], 3)
        ok = (count == 1 and answer == row["owner"]
              and is_valid_colouring(row["n"], row["pairs"], row["owner"])
              and key not in shipped_keys and key not in keys)
        keys.add(key)
        verified += ok
    shipped_duplicates = sum(1 for r in made if canonical(r["n"], r["pairs"]) in shipped_keys)
    if args.out is not None:
        out_rows = [{"name": r["name"], "size": r["n"],
                     "endpoints": endpoints_list(r["pairs"]), "solution": r["owner"]}
                    for r in made]
        with open(args.out, "w", encoding="utf-8") as handle:
            handle.write(json.dumps(out_rows, indent=1, ensure_ascii=False) + "\n")
    seconds = round(time.time() - started, 1)
    print(f"FRESH {SLUG} seed={args.fresh} made={len(made)} verified={verified} "
          f"shipped_duplicates={shipped_duplicates} seconds={seconds}")
    return 0 if len(made) == verified == args.count else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv[1:]:
        sys.exit(fresh_main(sys.argv[1:]))
    main()
