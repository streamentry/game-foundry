#!/usr/bin/env python3
"""Generate and verify the Numberlink Paths boards (levels 1..60).

Stdlib only and deterministic: fixed seeds drive every board, so the same
command always prints the same GDScript. Levels 1..2 are the kept original boards,
copied verbatim; levels 3..60 are generated here.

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

Breather order (QA checklist L6): each plan step (board size, pair count) keeps its
place in the ascending ramp. Inside a step the boards at BREATHERS (1-based) are the
step's easiest boards by solver effort, see difficulty() and breather_order(). Only
the order changes; the boards and their names are the same.

Usage:
  python3 tools/levelgen/numberlink-paths.py > games/numberlink-paths/scripts/level_factory.gd
The summary (sizes, pair counts, solver effort, breathers) goes to stderr.
"""
import random
import sys

SEED = 20261201
TOTAL_LEVELS = 60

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

# Ramp: (board size, pairs, new boards). Smaller and fewer pairs first.
# 5x5 with two pairs has only three distinct layouts, so it takes all three.
# 2 kept originals + 58 new = 60.
PLAN: list[tuple[int, int, int]] = [(5, 2, 3), (5, 3, 17), (6, 3, 9), (6, 4, 9), (7, 4, 10), (7, 5, 10)]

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


# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = [9, 18, 27, 36, 45, 54]


def difficulty(n: int, pairs: list[tuple[int, int]]) -> int:
    """Solver effort: search nodes of the exhaustive route solver. Every accepted board
    has exactly one solution, so the search runs to the end of the tree and the count
    is the whole tree's size. tests/test_breathers.gd counts the same nodes."""
    return solve(n, pairs, 2)[2]


def band_key(row: tuple) -> tuple[int, int]:
    """A plan step: board size and pair count. Each step changes one of them."""
    _, pairs, _, n, _ = row
    return (n, len(pairs))


def bands(rows: list[tuple]) -> list[tuple[int, int]]:
    """Contiguous (start, end) slot ranges of equal plan step. Steps must ascend."""
    spans = []
    start = 0
    for i in range(1, len(rows) + 1):
        if i == len(rows) or band_key(rows[i]) != band_key(rows[start]):
            spans.append((start, i))
            start = i
    keys = [band_key(rows[s]) for s, _ in spans]
    assert keys == sorted(set(keys)), "plan steps must ascend by size, then pair count"
    return spans


def breather_order(rows: list[tuple]) -> tuple[list[tuple], list[int]]:
    """Fixed permutation that keeps every plan step in place. Board 1 stays first when it
    is among the three easiest boards; otherwise the easiest board of the first step
    becomes board 1. Inside each step the easiest remaining boards fill that step's
    breather slots, and the rest keep ascending score order in the free slots. Ties
    break by original index. Returns the reordered rows and their scores (in new order)."""
    scores = [difficulty(row[3], row[1]) for row in rows]
    spans = bands(rows)
    ordered: list = [None] * len(rows)
    first = 0
    if scores[0] > sorted(scores)[2]:
        start, end = spans[0]
        first = min(range(start, end), key=lambda i: (scores[i], i))
    ordered[0] = rows[first]
    for start, end in spans:
        members = [i for i in range(start, end) if i != first]
        slots = [s for s in range(start, end) if s != 0]
        breather_slots = [p - 1 for p in BREATHERS if start <= p - 1 < end]
        members.sort(key=lambda i: (scores[i], i))
        for slot, idx in zip(breather_slots, members):
            ordered[slot] = rows[idx]
        free = [s for s in slots if s not in breather_slots]
        for slot, idx in zip(free, members[len(breather_slots):]):
            ordered[slot] = rows[idx]
    assert all(row is not None for row in ordered), "every slot filled"
    new_scores = [difficulty(row[3], row[1]) for row in ordered]
    check_breathers(ordered, new_scores, spans)
    return ordered, new_scores


def check_breathers(rows: list[tuple], scores: list[int], spans: list[tuple[int, int]]) -> None:
    """Board 1 is among the three easiest. Each breather scores below the mean of the up
    to four same-step boards before it, and below the board after it."""
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        start, end = next(s for s in spans if s[0] <= b < s[1])
        assert b + 1 < end, "breather %d needs a same-step board after it" % p
        before = scores[max(start, b - 4):b]
        assert before and scores[b] * len(before) < sum(before), "no breather at board %d" % p
        assert scores[b] < scores[b + 1], "breather %d is not below board %d" % (p, p + 1)


def main() -> None:
    rows: list[tuple[str, list[tuple[int, int]], list[int], int, int | None]] = []
    seen: set[tuple[int, tuple]] = set()
    taken: set[str] = set()
    for name, ends, solution in EXISTING:
        n = int(round(len(solution) ** 0.5))
        pairs = [(ends[0][0], ends[1][0]), (ends[2][0], ends[3][0])]
        if not is_valid_colouring(n, pairs, solution):
            raise SystemExit("existing board %r is not a valid colouring" % name)
        count, answer, _ = solve(n, pairs, 2)
        if count != 1 or answer != solution:
            raise SystemExit("existing board %r does not have exactly one solution" % name)
        seen.add(canonical(n, pairs))
        taken.add(name)
        rows.append((name, pairs, list(solution), n, None))

    for n, k, how_many in PLAN:
        name_rng = random.Random(SEED + n * 7919 + k)
        names = pick_names(how_many, taken, name_rng)
        block = []
        for index in range(how_many):
            rng = random.Random(SEED + n * 100003 + k * 9176 + index * 31)
            pairs, owner, nodes = build_level(n, k, seen, rng)
            block.append((nodes, names[index], pairs, owner, n))
        block.sort(key=lambda item: item[0])  # within a block: less solver effort first
        for nodes, name, pairs, owner, size in block:
            taken.add(name)
            rows.append((name, pairs, owner, size, nodes))

    if len(rows) != TOTAL_LEVELS:
        raise SystemExit("expected %d levels, built %d" % (TOTAL_LEVELS, len(rows)))
    if len({r[0] for r in rows}) != len(rows):
        raise SystemExit("duplicate level names")
    # Every board, original or new, must be distinct under symmetry and pair relabelling.
    all_keys = [canonical(r[3], r[1]) for r in rows]
    if len(set(all_keys)) != len(all_keys):
        raise SystemExit("duplicate boards up to symmetry and pair relabelling")

    # Re-verify every final level from scratch.
    for index, (name, pairs, col, n, _) in enumerate(rows, start=1):
        count, answer, _ = solve(n, pairs, 3)
        if count != 1 or answer != col or not is_valid_colouring(n, pairs, col):
            raise SystemExit("level %d (%s) failed verification" % (index, name))

    # Breather order (QA checklist L6): reorders boards only, never their contents.
    before = sorted((r[0], tuple(r[1]), tuple(r[2]), r[3]) for r in rows)
    rows, scores = breather_order(rows)
    assert sorted((r[0], tuple(r[1]), tuple(r[2]), r[3]) for r in rows) == before, "reorder changed contents"

    lines = []
    sizes: dict[str, int] = {}
    for index, ((name, pairs, col, n, _), score) in enumerate(zip(rows, scores), start=1):
        key = "%dx%d/%d pairs" % (n, n, len(pairs))
        sizes[key] = sizes.get(key, 0) + 1
        breather = "  breather" if index in BREATHERS else ""
        lines.append("level %2d  %dx%d  %d pairs  score %8d%s  %s" % (
            index, n, n, len(pairs), score, breather, name))
    sys.stderr.write("\n".join(lines) + "\n")
    sys.stderr.write("levels %d; boards %s; every level has exactly 1 solution\n" % (
        len(rows), ", ".join("%s x%d" % (k, v) for k, v in sorted(sizes.items()))))

    body = []
    for name, pairs, col, n, _ in rows:
        ends = endpoints_list(pairs)
        body.append('\t{"name":"%s","endpoints":[%s],"solution":%s}' % (
            name, ",".join("[%d,%d]" % (p, c) for p, c in ends), gd_ints(col)))
    print('extends RefCounted')
    print('## Numberlink Paths boards in ramp order: the original 4x4 boards, then 5x5 to 7x7')
    print('## boards with 2 to 5 pairs. Each solution is the only one; tools/levelgen/numberlink-paths.py')
    print('## proves it with an exhaustive route solver, and tests recount every board.')
    print('const COUNT: int = %d' % TOTAL_LEVELS)
    print('const FIXTURES: Array = [')
    print(",\n".join(body))
    print(']')
    print('static func make(index: int) -> Dictionary:')
    print('    var fixture: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]')
    print('    var size: int = int(round(sqrt(float(fixture["solution"].size()))))')
    print('    return {"name": fixture["name"], "size": size,')
    print('        "endpoints": fixture["endpoints"].duplicate(true)}')
    print('static func reference_solution(index: int) -> Array:')
    print('    return FIXTURES[clampi(index, 0, COUNT - 1)]["solution"].duplicate()')


if __name__ == "__main__":
    main()
