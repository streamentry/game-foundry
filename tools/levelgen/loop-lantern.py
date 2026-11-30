#!/usr/bin/env python3
"""Generate and verify Loop Lantern levels (stdlib only, deterministic).

Puzzle model (matches games/loop-lantern/scripts/rules.gd):
  - N x N cells (N = 3..7), indexed row-major 0..N*N-1.
  - Vertices are (N+1) x (N+1), row-major. Edges are listed per vertex in
    row-major order: the right edge (if not on the last column), then the
    down edge (if not on the last row). Edge ids follow that order.
  - Each cell's sides are ordered Top, Right, Bottom, Left.
  - clue: -1 for a blank square, otherwise how many of its four sides are in
    the loop.
  - The answer is one nonempty closed loop: every used vertex has degree 2 and
    all used edges form one connected component.

Uniqueness is proven with an exhaustive pruned edge search (the same algorithm
as Rules.count_solutions in GDScript). The search stops after two solutions.
A level is accepted only when exactly one loop satisfies every visible clue.

Level plan (DESIGN.md § Level plan, checked by tests/test_level_plan.gd):
  - Boards come in size bands (SIZE_BANDS), board 1 is the first 3 x 3 board.
  - Ideas are tags computed from the visible clues (tags_of). IDEA_INTRO lists
    the board where each tag first appears. Board k may use only tags that
    arrived at or before k, and an intro board must show its new tag.
  - Breather boards (BREATHER_POSITIONS) are the solver-easiest boards of their
    window, judged within their size band; the board after a breather is harder.
  - Every board is produced in its slot by seeded rejection sampling, so the
    output is deterministic and the plan holds by construction. --write writes
    the boards in planned order; --check verifies the stored file against a
    fresh build.

Usage:
  python3 tools/levelgen/loop-lantern.py            # build, verify, print the report
  python3 tools/levelgen/loop-lantern.py --write    # also rewrite COUNT and FIXTURES
                                                    # in scripts/level_factory.gd
  python3 tools/levelgen/loop-lantern.py --selftest # cross-check solver vs brute force
  python3 tools/levelgen/loop-lantern.py --fresh SEED [--count N] [--out PATH]
      # QA checklist L8: N new boards (default 20) from SEED, each checked with the
      # solver and the board checks; any board equal to a shipped one is skipped.
      # Writes nothing under games/; --out PATH writes JSON to that path only.
      # Fresh boards are not placed on the idea schedule.
"""
import argparse
import json
import random
import re
import sys
import time
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "loop-lantern" / "scripts" / "level_factory.gd"
SEED = 20261129
SEARCH_BUDGET = 3_000_000
ATTEMPTS = 400

# Board-size bands in board order: (side, number of boards). Sizes ascend.
SIZE_BANDS = [(3, 40), (4, 30), (5, 12), (6, 12), (7, 6)]
TARGET_COUNT = sum(count for _, count in SIZE_BANDS)
MINUTES = {3: 3, 4: 5, 5: 8, 6: 12, 7: 18}

# Ideas: (tag, first board). Board 1 uses none of them. Size tags arrive at the
# first board of their band.
IDEA_INTRO = [
    ("corner", 1), ("zero", 2), ("three", 10), ("three_zero", 16), ("sparse", 22),
    ("three_pair", 28), ("very_sparse", 34), ("corner2", 40), ("size4", 41),
    ("zero_pair", 48), ("corner3", 56), ("corner0", 64), ("size5", 71),
    ("size6", 83), ("size7", 95),
]
TAG_ORDER = [tag for tag, _ in IDEA_INTRO]
SIZE_TAG = {4: "size4", 5: "size5", 6: "size6", 7: "size7"}
SPARSE_PCT = 40
VERY_SPARSE_PCT = 30
DENSITY_TAGS = ("sparse", "very_sparse")
WITNESS_FREE = ("sparse", "very_sparse", "size4", "size5", "size6", "size7")
IDEA_NAMES = {
    "zero": "a clue of 0 (no side of that square is in the loop)",
    "corner": "a clue in a corner square",
    "three": "a clue of 3",
    "three_zero": "a 3 and a 0 side by side",
    "sparse": "few clues (40% or fewer of the squares)",
    "three_pair": "two 3s side by side",
    "very_sparse": "very few clues (30% or fewer of the squares)",
    "corner2": "a 2 in a corner",
    "size4": "the 4 by 4 board",
    "zero_pair": "two 0s side by side",
    "corner3": "a 3 in a corner",
    "corner0": "a 0 in a corner",
    "size5": "the 5 by 5 board",
    "size6": "the 6 by 6 board",
    "size7": "the 7 by 7 board",
}

# Breathers at boards 9, 18, ... 99 with a one-board window each side.
BREATHER_POSITIONS = [9, 18, 27, 36, 45, 54, 63, 72, 81, 90, 99]
WINDOWS = [(p - 1, p + 1) for p in BREATHER_POSITIONS]

# Share of squares showing a clue, from the first to the last board of a band.
VISIBLE_FRACTION = {3: (0.70, 0.50), 4: (0.60, 0.45), 5: (0.55, 0.42),
                    6: (0.50, 0.40), 7: (0.48, 0.38)}

NAMES = [
    # 3 x 3 (40)
    "Morning Hook", "Little Lantern", "Tin Pathway", "Hedge Turn",
    "Lamp Post", "Quiet Corner", "Brass Ring", "Dusk Path",
    "Warming Up", "Copper Window", "Paper Trail", "Roundabout",
    "Garden Ring", "Last Light", "Pocket Watch", "Lantern Hook",
    "Tea Kettle", "Milk Path", "Soft Bend", "Wicker Gate",
    "Bluebell Way", "Candle Stub", "Apple Lane", "Stone Step",
    "Plum Bridge", "Hollow Oak", "Wool Loop", "Sugar Lane",
    "Pine Ring", "Bell Rope", "Rowan Gate", "Field Post",
    "Ferry Knot", "Orchard Bend", "Lilac Path", "Cider Turn",
    "Mill Stream", "Hazel Ring", "Pebble Loop", "Sunny Corner",
    # 4 x 4 (30)
    "Orchard Lane", "River Bend", "Mossy Stile", "Cedar Gate",
    "Foxglove", "Kettle Loop", "Pebble Ford", "Ivy Arch",
    "Harbor Knot", "Clover Ring", "Willow Walk", "Thistle Way",
    "Garden Latch", "Bramble Gate", "Juniper Lane", "Acorn Hill",
    "Meadow Run", "Barley Yard", "Fennel Gate", "Lark Field",
    "Quince Walk", "Heath Loop", "Sorrel Ford", "Tansy Path",
    "Wisteria Arch", "Basil Court", "Gentian Ring", "Pansy Knot",
    "Yarrow Mill", "Hawthorn Way",
    # 5 x 5 (12)
    "Stone Circle", "Night Market", "Lantern Row", "Wren Hollow",
    "Silver Thread", "Attic Stairs", "Bell Tower", "Juniper Court",
    "Kiln Yard", "Marsh Lights", "Old Mill", "Sparrow Bridge",
    # 6 x 6 (12)
    "Long Shadow", "Windmill Ridge", "Cobble Maze", "Pearl Causeway",
    "Hearth Ring", "Owl Meadow", "Fern Crossing", "Ember Court",
    "Velvet Moat", "Candle Fold", "Heron Reach", "Gilt Orchard",
    # 7 x 7 (6)
    "Starlit Quay", "Crown Garden", "Midnight Loom", "Rosewater Bend",
    "Beacon Keep", "Great Circuit",
]


# ---------------------------------------------------------------- geometry

def edge_list(n):
    stride = n + 1
    edges = []
    for row in range(n + 1):
        for col in range(n + 1):
            v = row * stride + col
            if col < n:
                edges.append((v, v + 1))
            if row < n:
                edges.append((v, v + stride))
    return edges


class Geometry:
    def __init__(self, n):
        self.n = n
        self.edges = edge_list(n)
        self.index = {e: i for i, e in enumerate(self.edges)}
        stride = n + 1
        self.cell_edges = []
        for c in range(n * n):
            row, col = divmod(c, n)
            v = row * stride + col
            self.cell_edges.append([
                self.index[(v, v + 1)],
                self.index[(v + 1, v + 1 + stride)],
                self.index[(v + stride, v + stride + 1)],
                self.index[(v, v + stride)],
            ])


def neighbor_across(n, c, side):
    row, col = divmod(c, n)
    if side == 0:
        return c - n if row > 0 else None
    if side == 1:
        return c + 1 if col < n - 1 else None
    if side == 2:
        return c + n if row < n - 1 else None
    return c - 1 if col > 0 else None


def cell_neighbors(n, c):
    return [x for x in (neighbor_across(n, c, s) for s in range(4)) if x is not None]


# ------------------------------------------------------------------ solver

class BudgetExceeded(Exception):
    pass


def count_loops(n, clues, limit=2, budget=SEARCH_BUDGET):
    """Return (solutions, nodes): up to `limit` loops satisfying the clues.

    Raises BudgetExceeded when the search is too large to finish. A caller must
    treat that as unproven, never as a count.
    """
    geo = Geometry(n)
    edges = geo.edges
    E = len(edges)
    V = (n + 1) * (n + 1)
    cells = n * n
    cell_of_edge = [[] for _ in range(E)]
    for c, es in enumerate(geo.cell_edges):
        for e in es:
            cell_of_edge[e].append(c)
    incident = [[] for _ in range(V)]
    for i, (a, b) in enumerate(edges):
        incident[a].append(i)
        incident[b].append(i)
    closing = [[] for _ in range(E)]
    for v in range(V):
        closing[max(incident[v])].append(v)

    marked = [0] * cells
    unknown = [4] * cells
    deg = [0] * V
    val = [0] * E
    found = []
    nodes = [0]

    def loop_is_single():
        used = [i for i in range(E) if val[i] == 1]
        if not used:
            return False
        parent = list(range(V))

        def find(x):
            while parent[x] != x:
                parent[x] = parent[parent[x]]
                x = parent[x]
            return x

        for i in used:
            a, b = edges[i]
            parent[find(a)] = find(b)
        root = find(edges[used[0]][0])
        return all(find(edges[i][0]) == root for i in used)

    def dfs(e):
        if len(found) >= limit:
            return
        nodes[0] += 1
        if budget is not None and nodes[0] > budget:
            raise BudgetExceeded()
        if e == E:
            if loop_is_single():
                found.append([i for i in range(E) if val[i] == 1])
            return
        a, b = edges[e]
        for x in (0, 1):
            val[e] = x
            for c in cell_of_edge[e]:
                unknown[c] -= 1
                marked[c] += x
            if x:
                deg[a] += 1
                deg[b] += 1
            ok = True
            for c in cell_of_edge[e]:
                clue = clues[c]
                if clue >= 0 and (marked[c] > clue or marked[c] + unknown[c] < clue):
                    ok = False
            if deg[a] > 2 or deg[b] > 2:
                ok = False
            for v in closing[e]:
                if deg[v] not in (0, 2):
                    ok = False
            if ok:
                dfs(e + 1)
            if x:
                deg[a] -= 1
                deg[b] -= 1
            for c in cell_of_edge[e]:
                unknown[c] += 1
                marked[c] -= x
            val[e] = 0
            if len(found) >= limit:
                return

    dfs(0)
    return len(found), nodes[0]


def brute_loops(n, clues):
    """Slow reference: enumerate every simple cycle, count those matching clues."""
    geo = Geometry(n)
    edges = geo.edges
    V = (n + 1) * (n + 1)
    adj = [[] for _ in range(V)]
    for i, (a, b) in enumerate(edges):
        adj[a].append((b, i))
        adj[b].append((a, i))
    cycles = set()

    def walk(start, at, seen, used):
        for nxt, ei in adj[at]:
            if nxt == start and len(used) >= 3:
                cycles.add(frozenset(used + [ei]))
            elif nxt > start and nxt not in seen:
                seen.add(nxt)
                walk(start, nxt, seen, used + [ei])
                seen.discard(nxt)

    for s in range(V):
        walk(s, s, {s}, [])
    matches = 0
    for cyc in cycles:
        ok = True
        for c, clue in enumerate(clues):
            if clue >= 0 and sum(1 for e in geo.cell_edges[c] if e in cyc) != clue:
                ok = False
                break
        if ok:
            matches += 1
    return matches


def selftest():
    rng = random.Random(7)
    checked = 0
    for n in (3, 4):
        geo = Geometry(n)
        for _ in range(40):
            region = set(rng.sample(range(n * n), rng.randint(1, n * n - 1)))
            clues = []
            for c in range(n * n):
                count = 0
                for s, e in enumerate(geo.cell_edges[c]):
                    nb = neighbor_across(n, c, s)
                    if (c in region) != (nb is not None and nb in region):
                        count += 1
                clues.append(count)
            for c in range(n * n):
                if rng.random() < 0.4:
                    clues[c] = -1
            solved, _ = count_loops(n, clues, limit=10_000)
            brute = brute_loops(n, clues)
            if solved != brute:
                print("SELFTEST FAIL n=%d clues=%s solver=%d brute=%d" % (n, clues, solved, brute))
                return False
            checked += 1
    print("selftest: %d random clue sets, solver agrees with brute-force cycle count" % checked)
    return True


# --------------------------------------------------------------- regions

def region_is_valid(n, region):
    # No pinch: a 2x2 block with a diagonal pattern would make a degree-4 vertex.
    for r in range(1, n):
        for c in range(1, n):
            a = (r - 1) * n + (c - 1)
            b = (r - 1) * n + c
            d = r * n + (c - 1)
            e = r * n + c
            if (a in region) == (e in region) and (b in region) == (d in region) \
                    and (a in region) != (b in region):
                return False
    # No holes: every outside cell must reach the grid border through outside cells.
    outside = [c for c in range(n * n) if c not in region]
    if not outside:
        return False
    seen = set()
    queue = deque()
    for c in outside:
        row, col = divmod(c, n)
        if row in (0, n - 1) or col in (0, n - 1):
            seen.add(c)
            queue.append(c)
    while queue:
        here = queue.popleft()
        for nxt in cell_neighbors(n, here):
            if nxt not in region and nxt not in seen:
                seen.add(nxt)
                queue.append(nxt)
    return len(seen) == len(outside)


def region_is_connected(n, region):
    start = next(iter(region))
    seen = {start}
    queue = deque([start])
    while queue:
        here = queue.popleft()
        for nxt in cell_neighbors(n, here):
            if nxt in region and nxt not in seen:
                seen.add(nxt)
                queue.append(nxt)
    return len(seen) == len(region)


def random_region(n, rng):
    area = rng.randint(max(3, int(n * n * 0.3)), max(4, int(n * n * 0.6)))
    for _ in range(5000):
        region = {rng.randrange(n * n)}
        while len(region) < area:
            frontier = sorted({x for c in region for x in cell_neighbors(n, c)} - region)
            region.add(rng.choice(frontier))
        if region_is_valid(n, region):
            return region
    raise RuntimeError("no valid region for n=%d" % n)


def region_clues(n, region):
    geo = Geometry(n)
    loop = set()
    for c in range(n * n):
        for s, e in enumerate(geo.cell_edges[c]):
            nb = neighbor_across(n, c, s)
            if (c in region) != (nb is not None and nb in region):
                loop.add(e)
    clues = [sum(1 for e in geo.cell_edges[c] if e in loop) for c in range(n * n)]
    return clues, loop


def symmetries(clues, n):
    grid = [clues[r * n:(r + 1) * n] for r in range(n)]
    out = []
    current = grid
    for _ in range(4):
        out.append(current)
        out.append([list(reversed(row)) for row in current])
        current = [[current[n - 1 - c][r] for c in range(n)] for r in range(n)]
    return [tuple(x for row in g for x in row) for g in out]


# ----------------------------------------------------------------- ideas

def corner_cells(n):
    return {0, n - 1, n * (n - 1), n * n - 1}


def tags_of(n, clues):
    """Idea tags a board shows, from its visible clues (mirrors level_plan.gd)."""
    tags = set()
    if n in SIZE_TAG:
        tags.add(SIZE_TAG[n])
    corners = corner_cells(n)
    shown = 0
    for i, v in enumerate(clues):
        if v < 0:
            continue
        shown += 1
        if v == 0:
            tags.add("zero")
        if v == 3:
            tags.add("three")
        if i in corners:
            tags.add("corner")
            if v == 0:
                tags.add("corner0")
            if v == 2:
                tags.add("corner2")
            if v == 3:
                tags.add("corner3")
        r, c = divmod(i, n)
        for j in ([i + 1] if c < n - 1 else []) + ([i + n] if r < n - 1 else []):
            w = clues[j]
            if w < 0:
                continue
            pair = {v, w}
            if pair == {0, 3}:
                tags.add("three_zero")
            elif pair == {3}:
                tags.add("three_pair")
            elif pair == {0}:
                tags.add("zero_pair")
    if shown * 100 <= SPARSE_PCT * n * n:
        tags.add("sparse")
    if shown * 100 <= VERY_SPARSE_PCT * n * n:
        tags.add("very_sparse")
    return tags


def witnesses(n, clues, tag):
    """Groups of visible cells that show a tag. A group is one cell or a pair."""
    corners = corner_cells(n)
    out = []
    for i, v in enumerate(clues):
        if v < 0:
            continue
        if tag == "zero" and v == 0:
            out.append((i,))
        elif tag == "three" and v == 3:
            out.append((i,))
        elif tag == "corner" and i in corners:
            out.append((i,))
        elif tag == "corner0" and i in corners and v == 0:
            out.append((i,))
        elif tag == "corner2" and i in corners and v == 2:
            out.append((i,))
        elif tag == "corner3" and i in corners and v == 3:
            out.append((i,))
        r, c = divmod(i, n)
        for j in ([i + 1] if c < n - 1 else []) + ([i + n] if r < n - 1 else []):
            w = clues[j]
            if w < 0:
                continue
            pair = {v, w}
            if tag == "three_zero" and pair == {0, 3}:
                out.append((i, j))
            elif tag == "three_pair" and pair == {3}:
                out.append((i, j))
            elif tag == "zero_pair" and pair == {0}:
                out.append((i, j))
    return out


def unique(n, clues):
    try:
        count, _ = count_loops(n, clues, limit=2)
    except BudgetExceeded:
        return False
    return count == 1


# ------------------------------------------------------------- generator

def want_visible(k, n, band_lo, band_len, intro):
    if intro == "sparse":
        return SPARSE_PCT * n * n // 100
    if intro == "very_sparse":
        return VERY_SPARSE_PCT * n * n // 100
    start, end = VISIBLE_FRACTION[n]
    t = (k - band_lo) / max(1, band_len - 1)
    return round((start + (end - start) * t) * n * n)


def propose(n, allowed, intro, want, rng):
    """One candidate (clues, solution), or None. Every clue set is checked."""
    try:
        region = random_region(n, rng)
    except RuntimeError:
        return None
    clues, loop = region_clues(n, region)
    if not unique(n, clues):
        return None
    clues = list(clues)
    # Forced hides: drop clues whose tags are not allowed yet.
    for _ in range(n * n):
        bad = sorted(tags_of(n, clues) - allowed)
        if not bad:
            break
        groups = witnesses(n, clues, bad[0])
        if not groups:
            return None
        clues[rng.choice(rng.choice(groups))] = -1
    else:
        return None
    if not unique(n, clues):
        return None
    protected = set()
    if intro is not None and intro not in WITNESS_FREE:
        groups = witnesses(n, clues, intro)
        if not groups:
            return None
        protected = set(rng.choice(groups))
    order = [i for i in range(n * n) if clues[i] >= 0 and i not in protected]
    rng.shuffle(order)
    shown = sum(1 for v in clues if v >= 0)
    for cell in order:
        if shown <= want:
            break
        trial = clues[:]
        trial[cell] = -1
        if not tags_of(n, trial) <= allowed:
            continue
        try:
            count, _ = count_loops(n, trial, limit=2)
        except BudgetExceeded:
            continue
        if count == 1:
            clues = trial
            shown -= 1
    if not tags_of(n, clues) <= allowed:
        return None
    if intro is not None and intro not in tags_of(n, clues):
        return None
    if not unique(n, clues):
        return None
    return clues, sorted(loop)


def difficulty(clues):
    """Solver effort: DFS nodes of the uniqueness search (count_loops, limit 2, no budget).

    Each call of the edge search counts one node, including the root and the leaf.
    tests/test_breathers.gd counts the same nodes.
    """
    n = size_of(clues)
    _, nodes = count_loops(n, clues, limit=2, budget=None)
    return nodes


def sizes_by_slot():
    out = []
    for side, count in SIZE_BANDS:
        out += [side] * count
    return out


def band_of(sizes, k):
    """(first, length) of the size band holding 0-based board k."""
    lo = k
    while lo > 0 and sizes[lo - 1] == sizes[k]:
        lo -= 1
    hi = k
    while hi + 1 < len(sizes) and sizes[hi + 1] == sizes[k]:
        hi += 1
    return lo, hi - lo + 1


_POOL3 = None


def pool_3x3():
    """Every unique 3 x 3 board: each valid region with each subset of its clues.
    A unique board always comes from its own region, so this is the whole space.
    Computed once; 3 x 3 boards with no tags are too rare for random regions."""
    global _POOL3
    if _POOL3 is None:
        pool = []
        for mask in range(1, 2 ** 9 - 1):
            region = {i for i in range(9) if mask >> i & 1}
            if not region_is_valid(3, region) or not region_is_connected(3, region):
                continue
            full, loop = region_clues(3, region)
            for hidden in range(2 ** 9):
                clues = [-1 if hidden >> i & 1 else full[i] for i in range(9)]
                if unique(3, clues):
                    pool.append((clues, sorted(loop)))
        _POOL3 = pool
    return _POOL3


def candidates(n, allowed, intro, want, rng):
    """Candidate (clues, solution) pairs for one slot, in a seeded order.
    3 x 3 comes from the exhaustive pool, closest to the wanted clue count first."""
    if n == 3:
        pool = [c for c in pool_3x3()
                if tags_of(3, c[0]) <= allowed and (intro is None or intro in tags_of(3, c[0]))]
        rng.shuffle(pool)
        pool.sort(key=lambda c: abs(sum(1 for v in c[0] if v >= 0) - want))
        yield from pool
        return
    for _ in range(ATTEMPTS):
        cand = propose(n, allowed, intro, want, rng)
        if cand is not None:
            yield cand


def build_all():
    sizes = sizes_by_slot()
    fixtures = []
    scores = []
    seen = set()
    breather_slots = set(BREATHER_POSITIONS)
    intro_at = {board: tag for tag, board in IDEA_INTRO}
    for k in range(1, TARGET_COUNT + 1):
        b = k - 1
        n = sizes[b]
        band_lo, band_len = band_of(sizes, b)
        allowed = {tag for tag, at in IDEA_INTRO if at <= k}
        intro = intro_at.get(k)
        if intro is not None and intro.startswith("size"):
            assert int(intro[4:]) == n, "size idea %s must start its band" % intro
        want = want_visible(k, n, band_lo, band_len, intro)
        is_breather = k in breather_slots
        must_exceed = None
        if b > 0 and (b - 1) + 1 < len(sizes) and (k - 1) in breather_slots:
            must_exceed = scores[b - 1]
        rng = random.Random(SEED * 1000 + k)
        chosen = None
        best_first = None
        for cand in candidates(n, allowed, intro, want, rng):
            clues, solution = cand
            key = min(symmetries(clues, n))
            if (n, key) in seen:
                continue
            score = difficulty(clues)
            if k == 1:
                # Board 1 must be among the three easiest boards: take the easiest
                # candidate that meets the plan, not the first one drawn.
                if best_first is None or score < best_first[3]:
                    best_first = (clues, solution, key, score)
                continue
            if must_exceed is not None and score <= must_exceed:
                continue
            # Board 1 is the easiest board: later boards may not undercut it, and
            # every later board shows at least one idea (board 1 has the fewest).
            if score < scores[0] or not tags_of(n, clues):
                continue
            if is_breather:
                prior = scores[max(band_lo, b - 4):b]
                if not prior or len(prior) * score >= sum(prior):
                    continue
            chosen = (clues, solution, key, score)
            break
        if k == 1:
            chosen = best_first
        if chosen is None:
            raise RuntimeError("could not build board %d (%dx%d)" % (k, n, n))
        clues, solution, key, score = chosen
        seen.add((n, key))
        scores.append(score)
        fixtures.append({"name": NAMES[b], "clues": clues, "solution": solution})
        sys.stderr.write("board %3d %dx%d score %7d tags %s\n" % (
            k, n, n, score, ",".join(sorted(tags_of(n, clues)))))
    return fixtures, scores


# -------------------------------------------------------------- file I/O

FIXTURE_RE = re.compile(
    r'\{\s*"name"\s*:\s*"([^"]*)"\s*,\s*"clues"\s*:\s*(\[[^\]]*\])\s*,'
    r'\s*"solution"\s*:\s*(\[[^\]]*\])\s*\}')


def read_existing():
    text = FACTORY.read_text(encoding="utf-8")
    block = text[text.index("const FIXTURES"):]
    entries = []
    for m in FIXTURE_RE.finditer(block):
        clues = [int(x) for x in re.findall(r"-?\d+", m.group(2))]
        solution = [int(x) for x in re.findall(r"-?\d+", m.group(3))]
        entries.append({"name": m.group(1), "clues": clues, "solution": solution})
    return entries


def format_fixtures(fixtures):
    lines = ["const FIXTURES: Array = ["]
    for i, f in enumerate(fixtures):
        clues = "[" + ",".join(str(x) for x in f["clues"]) + "]"
        sol = "[" + ",".join(str(x) for x in f["solution"]) + "]"
        sep = "," if i < len(fixtures) - 1 else ""
        lines.append('{"name":"%s","clues":%s,"solution":%s}%s' % (f["name"], clues, sol, sep))
    lines.append("]")
    return "\n".join(lines)


def size_of(clues):
    n = int(round(len(clues) ** 0.5))
    assert n * n == len(clues)
    return n


def loop_is_one_cycle(n, loop):
    geo = Geometry(n)
    deg = {}
    for e in loop:
        a, b = geo.edges[e]
        deg[a] = deg.get(a, 0) + 1
        deg[b] = deg.get(b, 0) + 1
    if any(d != 2 for d in deg.values()):
        return False
    start = geo.edges[next(iter(loop))][0]
    adj = {}
    for e in loop:
        a, b = geo.edges[e]
        adj.setdefault(a, []).append(b)
        adj.setdefault(b, []).append(a)
    seen = {start}
    stack = [start]
    while stack:
        here = stack.pop()
        for nxt in adj[here]:
            if nxt not in seen:
                seen.add(nxt)
                stack.append(nxt)
    return len(seen) == len(deg)


def verify(fixtures):
    seen_names = set()
    canonical = {}
    report = []
    for index, f in enumerate(fixtures):
        n = size_of(f["clues"])
        assert 3 <= n <= 7, index
        assert f["name"] not in seen_names, "duplicate name %s" % f["name"]
        seen_names.add(f["name"])
        solutions, nodes = count_loops(n, f["clues"], limit=2, budget=None)
        assert solutions == 1, "board %d has %d solutions" % (index + 1, solutions)
        geo = Geometry(n)
        loop = set(f["solution"])
        for c in range(n * n):
            count = sum(1 for e in geo.cell_edges[c] if e in loop)
            if f["clues"][c] >= 0:
                assert count == f["clues"][c], "board %d clue mismatch" % (index + 1)
        assert loop_is_one_cycle(n, loop), "board %d solution is not one loop" % (index + 1)
        sym_key = (n, min(symmetries(f["clues"], n)))
        assert sym_key not in canonical, "board %d duplicates board %d" % (index + 1, canonical[sym_key] + 1)
        canonical[sym_key] = index
        visible = sum(1 for x in f["clues"] if x >= 0)
        report.append((index + 1, n, visible, nodes))
    return report


def check_plan(fixtures):
    """Same rules as tests/test_level_plan.gd. Returns {board: new tag}."""
    count = len(fixtures)
    tags = [tags_of(size_of(f["clues"]), f["clues"]) for f in fixtures]
    fewest = min(len(t) for t in tags)
    assert len(tags[0]) == fewest, "board 1 must have the fewest ideas"
    seen = set()
    intro = {}
    for i, t in enumerate(tags, 1):
        fresh = sorted(t - seen, key=TAG_ORDER.index)
        assert len(fresh) <= 1, "board %d adds %s" % (i, fresh)
        if fresh:
            intro[i] = fresh[0]
        seen |= t
    boards = sorted(intro)
    gaps = [b - a for a, b in zip(boards, boards[1:])]
    assert max(gaps + [boards[0] - 1]) <= 12, "gap longer than 12 boards"
    assert boards[-1] >= count - 12, "ideas stop early"
    assert {v: k for k, v in intro.items()} == {t: b for t, b in IDEA_INTRO}, \
        "schedule differs from IDEA_INTRO"
    for t in tags:
        assert all(x in IDEA_NAMES for x in t)
    return intro


def check_breathers(fixtures):
    """Same rules as tests/test_breathers.gd. Returns scores."""
    sizes = [size_of(f["clues"]) for f in fixtures]
    scores = [difficulty(f["clues"]) for f in fixtures]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for lo, hi in WINDOWS:
        assert any(is_breather(scores, sizes, b - 1) for b in range(lo, hi + 1)), \
            "no breather in boards %d-%d" % (lo, hi)
    return scores


def is_breather(scores, sizes, b):
    """Board b (0-based) is easier than its band: below the mean of up to four earlier
    boards of the same band (at least one), and below the next board of its band if any.
    Compared as count * score < sum, so no rounding."""
    lo = b
    while lo > 0 and sizes[lo - 1] == sizes[b]:
        lo -= 1
    hi = b
    while hi + 1 < len(sizes) and sizes[hi + 1] == sizes[b]:
        hi += 1
    before = list(range(max(lo, b - 4), b))
    if not before:
        return False
    if len(before) * scores[b] >= sum(scores[k] for k in before):
        return False
    if b < hi and scores[b] >= scores[b + 1]:
        return False
    return True


def write_factory(fixtures):
    text = FACTORY.read_text(encoding="utf-8")
    text = re.sub(r"const COUNT: int = \d+", "const COUNT: int = %d" % len(fixtures), text)
    start = text.index("const FIXTURES")
    line_end = text.index("\n", start)
    if text[start:line_end].rstrip().endswith("]"):
        end = line_end
    else:
        end = text.index("\n]", start) + 2
    text = text[:start] + format_fixtures(fixtures) + text[end:]
    FACTORY.write_text(text, encoding="utf-8")


# ---------------------------------------------------------------- ramp (L4)

RAMP_RATIO = 1.25
REORDER_STEPS = 300_000
REPLACE_ROUNDS = 8


def ramp_spike_slots(scores):
    """0-based boards that are spikes: score > max(1.25 * next, next + 1), where next is
    the max of the five boards after. Same rule as tests/test_breathers.gd."""
    out = []
    for i in range(len(scores) - 5):
        nxt = max(scores[i + 1:i + 6])
        if scores[i] > max(RAMP_RATIO * float(nxt), float(nxt + 1)):
            out.append(i)
    return out


def breather_misses(scores, sizes):
    return [w for w in WINDOWS
            if not any(is_breather(scores, sizes, b - 1) for b in range(w[0], w[1] + 1))]


def ramp_cost(scores, sizes):
    spikes = len(ramp_spike_slots(scores))
    misses = len(breather_misses(scores, sizes))
    first_ok = 0 if scores[0] <= sorted(scores)[2] else 1
    return 10 * (spikes + misses + first_ok)


def reorder(fixtures, seed):
    """Reorder boards inside each size band, keeping every board's content and name.

    Slots of the idea schedule keep their intro board. A board may only sit at a slot
    where all its ideas have arrived. Seeded annealing swaps two free slots of one band
    until no spike, no missing breather and board 1 among the three easiest remain.
    """
    rng = random.Random(seed)
    count = len(fixtures)
    sizes = sizes_by_slot()
    arrival = {tag: at for tag, at in IDEA_INTRO}
    pinned = set(arrival.values())
    tags = [tags_of(size_of(f["clues"]), f["clues"]) for f in fixtures]
    own = [difficulty(f["clues"]) for f in fixtures]

    def allowed(board, slot):
        return all(arrival[t] <= slot for t in tags[board])

    bands = {}
    for k in range(1, count + 1):
        if k not in pinned:
            bands.setdefault(sizes[k - 1], []).append(k)
    perm = list(range(count))

    def scores_of(p):
        return [own[p[k]] for k in range(count)]

    cur = ramp_cost(scores_of(perm), sizes)
    temp = 5.0
    movable = [slots for slots in bands.values() if len(slots) > 1]
    for step in range(REORDER_STEPS):
        if cur == 0:
            break
        slots = rng.choice(movable)
        a, b = rng.sample(slots, 2)
        ia, ib = a - 1, b - 1
        if not (allowed(perm[ia], b) and allowed(perm[ib], a)):
            continue
        perm[ia], perm[ib] = perm[ib], perm[ia]
        new = ramp_cost(scores_of(perm), sizes)
        if new <= cur or rng.random() < pow(2.718281828, -(new - cur) / temp):
            cur = new
        else:
            perm[ia], perm[ib] = perm[ib], perm[ia]
        temp = max(0.1, temp * 0.99997)
    sys.stderr.write("reorder: cost %d after %d steps\n" % (cur, step + 1))
    return [dict(fixtures[perm[k]]) for k in range(count)], scores_of(perm)


def replace_slot(fixtures, scores, slot, seed):
    """Regenerate the board at 1-based `slot` with the same size, ideas and name, scoring
    at most the ramp limit set by the five boards after it. Returns True when replaced."""
    i = slot - 1
    nxt = max(scores[i + 1:i + 6])
    limit = max(RAMP_RATIO * float(nxt), float(nxt + 1))
    sizes = sizes_by_slot()
    n = sizes[i]
    band_lo, band_len = band_of(sizes, i)
    allowed_tags = {tag for tag, at in IDEA_INTRO if at <= slot}
    intro_at = {board: tag for tag, board in IDEA_INTRO}
    intro = intro_at.get(slot)
    want = want_visible(slot, n, band_lo, band_len, intro)
    seen = {(size_of(f["clues"]), min(symmetries(f["clues"], size_of(f["clues"]))))
            for j, f in enumerate(fixtures) if j != i}
    best = None
    rng = random.Random(seed)
    for clues, solution in candidates(n, allowed_tags, intro, want, rng):
        key = min(symmetries(clues, n))
        if (n, key) in seen or not tags_of(n, clues):
            continue
        score = difficulty(clues)
        if score <= limit and (best is None or score > best[2]):
            best = (clues, solution, score)
    if best is None:
        return False
    clues, solution, score = best
    fixtures[i] = {"name": fixtures[i]["name"], "clues": clues, "solution": solution}
    scores[i] = score
    sys.stderr.write("replaced slot %d (%dx%d) with score %d (limit %.0f)\n" % (slot, n, n, score, limit))
    return True


def ramp_order(fixtures):
    """Reorder, then replace boards that still spike, until the ramp and breathers hold."""
    for round_no in range(REPLACE_ROUNDS):
        fixtures, scores = reorder(fixtures, SEED + round_no)
        sizes = [size_of(f["clues"]) for f in fixtures]
        spikes = ramp_spike_slots(scores)
        misses = breather_misses(scores, sizes)
        if not spikes and not misses and scores[0] <= sorted(scores)[2]:
            return fixtures
        sys.stderr.write("round %d: %d spikes, %d breather windows missing\n"
                         % (round_no, len(spikes), len(misses)))
        for i in spikes:
            replace_slot(fixtures, scores, i + 1, SEED * 7 + round_no * 1000 + i)
    raise RuntimeError("ramp could not be satisfied within %d rounds" % REPLACE_ROUNDS)


def main(argv):
    if "--selftest" in argv:
        return 0 if selftest() else 1
    started = time.time()
    fixtures, _ = build_all()
    fixtures = ramp_order(fixtures)
    report = verify(fixtures)
    intro = check_plan(fixtures)
    scores = check_breathers(fixtures)
    sizes = [size_of(f["clues"]) for f in fixtures]
    print("boards: %d" % len(fixtures))
    print("idea schedule (board: new idea):")
    for board in sorted(intro):
        print("  %3d  %-12s %s" % (board, intro[board], IDEA_NAMES[intro[board]]))
    print("breathers (board: score): " + ", ".join(
        "%d: %d" % (p, scores[p - 1]) for p in BREATHER_POSITIONS))
    minutes = sum(MINUTES[n] for n in sizes)
    print("runway estimate: %d min" % minutes)
    for num, n, visible, nodes in report:
        print("board %3d  size %dx%d  visible clues %2d  search nodes %d" % (num, n, n, visible, nodes))
    if "--write" in argv:
        write_factory(fixtures)
        print("wrote %s" % FACTORY)
    else:
        same = read_existing() == fixtures
        print("factory file matches this build: %s" % same)
    print("done in %.1f s" % (time.time() - started))
    return 0


# ------------------------------------------------------------ fresh boards (L8)

FRESH_SIDES = (3, 4, 5, 6, 7)


def shipped_keys():
    """(side, canonical clue key) for every shipped board."""
    keys = set()
    for f in read_existing():
        n = size_of(f["clues"])
        keys.add((n, min(symmetries(f["clues"], n))))
    return keys


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Lamp Loop", "Ribbon Turn", "Garden Loop", "Snail Turn", "Looping Lane",
    "Tangle Ring", "Brass Hoop", "Wicker Ring", "Looped Ribbon", "Coil Lantern",
    "Kettle Loop", "Hedge Hoop", "Tidy Circuit", "Spiral Lane", "Quiet Turn",
    "Ribbon Hook", "Hollow Ring", "Orchard Coil", "Ferry Loop", "Wrap Lantern",
    "Thread Loop", "Chain Lantern", "Curl Path", "Halfway Hoop", "Bend Lantern",
    "Wind Ring", "Nettle Loop", "Hearth Coil", "Tin Hoop", "Winding Lamp",
    "Twist Lane", "Loop Garden", "Latch Hook", "Lantern Ring", "Lacing Path",
    "Rolling Hoop", "Garland Turn", "Pulley Loop", "Bracket Lane", "Hitch Lantern",
    "Cord Lantern", "Rope Lantern", "Lasso Lane", "Ring Garden", "Tether Turn",
    "Cradle Loop", "Gentle Hook", "Plait Lane", "Hitched Ring", "Marsh Loop",
    "Stile Hook", "Gate Coil", "Spool Lantern", "Quoit Lane", "Bell Loop",
    "Thimble Ring", "Dapple Coil", "Lamp Hoop", "Tassel Lane", "Mooring Ring",
    "Orbit Lamp", "Wren Loop", "Sparrow Coil",
]


def fresh_boards(seed, count):
    """Up to `count` boards for new seeds, spread over the sides. Each candidate comes
    from the generator's own candidate search (unique by solver), is skipped when its
    symmetry key matches a shipped or earlier fresh board, and must pass verify().
    Returns (boards, duplicates_skipped, attempts)."""
    seen = shipped_keys()
    wanted = {n: count // len(FRESH_SIDES) + (1 if i < count % len(FRESH_SIDES) else 0)
              for i, n in enumerate(FRESH_SIDES)}
    allowed = set(TAG_ORDER)
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    shipped_names = set(NAMES) | {f["name"] for f in read_existing()}
    name_pool = [name for name in FRESH_NAMES if name not in shipped_names]
    if len(name_pool) < count:
        raise SystemExit("not enough unused fresh names: need %d, have %d" % (count, len(name_pool)))
    boards = []
    duplicates = 0
    attempts = 0
    for n in FRESH_SIDES:
        start, end = VISIBLE_FRACTION[n]
        want = round((start + end) / 2 * n * n)
        made = 0
        rng = random.Random(seed * 1000 + n)
        for cand in candidates(n, allowed, None, want, rng):
            if made == wanted[n]:
                break
            attempts += 1
            clues, solution = cand
            if not tags_of(n, clues):
                continue
            key = (n, min(symmetries(clues, n)))
            if key in seen:
                duplicates += 1
                continue
            seen.add(key)
            boards.append({"name": name_pool[len(boards)],
                           "clues": list(clues), "solution": list(solution)})
            made += 1
    return boards, duplicates, attempts


def board_verifies(board):
    try:
        verify([board])
    except AssertionError:
        return False
    return True


def fresh_main(argv):
    started = time.time()
    parser = argparse.ArgumentParser(prog="loop-lantern.py --fresh")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=20)
    parser.add_argument("--out", type=Path, default=None)
    args = parser.parse_args(argv)
    if args.count < 1:
        raise SystemExit("--count must be at least 1")
    if args.out is not None:
        target = args.out.resolve()
        games = (ROOT / "games").resolve()
        if games in target.parents or target.parent == games:
            raise SystemExit("--out must not point inside games/")

    boards, duplicates, attempts = fresh_boards(args.fresh, args.count)
    made = len(boards)
    verified_boards = [b for b in boards if board_verifies(b)]
    verified = len(verified_boards)
    shipped = shipped_keys()
    shipped_duplicates = sum(
        1 for b in verified_boards
        if (size_of(b["clues"]), min(symmetries(b["clues"], size_of(b["clues"])))) in shipped)
    sys.stderr.write("fresh seed %d: %d attempts, %d shipped or repeated layouts skipped\n"
                     % (args.fresh, attempts, duplicates))
    if args.out is not None:
        args.out.write_text(json.dumps([{"name": b["name"], "size": size_of(b["clues"]),
                                         "clues": b["clues"], "solution": b["solution"]}
                                        for b in verified_boards], indent=1) + "\n", encoding="utf-8")
        sys.stderr.write("wrote %s\n" % args.out)
    print("FRESH loop-lantern seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f" % (
        args.fresh, made, verified, shipped_duplicates, time.time() - started))
    return 0 if made == verified == args.count and shipped_duplicates == 0 else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv[1:]:
        sys.exit(fresh_main(sys.argv[1:]))
    sys.exit(main(sys.argv[1:]))
