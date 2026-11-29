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
The stored reference solution is that loop.

New levels are built from random hole-free, pinch-free regions: the boundary
of such a region is a single loop. Clues are hidden greedily in a seeded
random order, keeping a hide only when the search still reports exactly one
solution.

Usage:
  python3 tools/levelgen/loop-lantern.py            # verify and print the report
  python3 tools/levelgen/loop-lantern.py --write    # also rewrite COUNT and FIXTURES
                                                    # in scripts/level_factory.gd
  python3 tools/levelgen/loop-lantern.py --selftest # cross-check solver vs brute force
  python3 tools/levelgen/loop-lantern.py --reorder  # reorder the 60 stored boards for
                                                    # breathers (no board content changes)

--write regenerates board contents from the seed in file order, so it does not
apply the breather order. Run --reorder after any --write.
"""
import random
import re
import sys
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "loop-lantern" / "scripts" / "level_factory.gd"
SEED = 20261129
TARGET_COUNT = 60
EXISTING_COUNT = 6
SEARCH_BUDGET = 3_000_000

# Breather boards (1-based board numbers). Windows per the QA L6 brief.
BREATHER_POSITIONS = (9, 18, 26, 36, 45, 55)
WINDOWS = ((8, 10), (17, 19), (26, 28), (35, 37), (44, 46), (53, 55))
# The six stored boards that predate generation (kept as data, found by name).
ORIGINAL_NAMES = ("Warming Up", "Copper Window", "Paper Trail", "Roundabout",
                  "Garden Ring", "Last Light")

# Board size per level index, low to high. Indexes below EXISTING_COUNT keep
# their stored data; everything after that is generated.
SIZE_BANDS = [(3, 8), (4, 12), (5, 14), (6, 12), (7, 8)]
# Visible-clue fraction at the start and end of each band (fewer clues = harder).
VISIBLE_RANGE = {3: (0.75, 0.6), 4: (0.62, 0.5), 5: (0.55, 0.45),
                 6: (0.5, 0.4), 7: (0.48, 0.38)}

NAMES = [
    # size 3
    "Morning Hook", "Little Lantern", "Tin Pathway", "Hedge Turn",
    "Lamp Post", "Quiet Corner", "Brass Ring", "Dusk Path",
    # size 4
    "Orchard Lane", "River Bend", "Mossy Stile", "Cedar Gate",
    "Foxglove", "Kettle Loop", "Pebble Ford", "Ivy Arch",
    "Harbor Knot", "Clover Ring", "Willow Walk", "Thistle Way",
    "Garden Latch", "Bramble Gate",
    # size 5
    "Stone Circle", "Night Market", "Lantern Row", "Wren Hollow",
    "Silver Thread", "Attic Stairs", "Bell Tower", "Juniper Court",
    "Kiln Yard", "Marsh Lights", "Old Mill", "Sparrow Bridge",
    "Tallow Road", "Copper Harbor",
    # size 6
    "Long Shadow", "Windmill Ridge", "Cobble Maze", "Pearl Causeway",
    "Hearth Ring", "Owl Meadow", "Fern Crossing", "Ember Court",
    "Velvet Moat", "Candle Fold", "Heron Reach", "Gilt Orchard",
    # size 7
    "Starlit Quay", "Crown Garden", "Midnight Loom", "Rosewater Bend",
    "Beacon Keep", "Great Circuit", "Lantern Crown", "Final Lantern",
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


# --------------------------------------------------------------- generator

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


def visible_target(size, index_in_band, band_len):
    start, end = VISIBLE_RANGE[size]
    t = index_in_band / max(1, band_len - 1)
    return round((start + (end - start) * t) * size * size)


def generate_level(n, target_visible, rng):
    for _ in range(200):
        region = random_region(n, rng)
        clues, loop = region_clues(n, region)
        solutions, _ = count_loops(n, clues, limit=2)
        if solutions != 1:
            continue
        order = list(range(n * n))
        rng.shuffle(order)
        visible = n * n
        for c in order:
            if visible <= target_visible:
                break
            trial = clues[:]
            trial[c] = -1
            try:
                count, _ = count_loops(n, trial, limit=2)
            except BudgetExceeded:
                continue
            if count == 1:
                clues = trial
                visible -= 1
        final, nodes = count_loops(n, clues, limit=2)
        assert final == 1
        solution = sorted(loop)
        return clues, solution
    raise RuntimeError("could not generate a unique level for n=%d" % n)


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


def size_for_index(index):
    if index < EXISTING_COUNT:
        return 3
    i = EXISTING_COUNT
    for size, count in SIZE_BANDS:
        if index < i + count:
            return size
        i += count
    raise IndexError(index)


def band_position(index):
    i = EXISTING_COUNT
    for size, count in SIZE_BANDS:
        if index < i + count:
            return size, index - i, count
        i += count
    raise IndexError(index)


def build_all(existing):
    fixtures = list(existing)
    for index in range(len(existing), TARGET_COUNT):
        n = size_for_index(index)
        size, pos, band_len = band_position(index)
        rng = random.Random(SEED * 1000 + index)
        clues, solution = generate_level(n, visible_target(size, pos, band_len), rng)
        fixtures.append({"name": NAMES[index - EXISTING_COUNT],
                         "clues": clues, "solution": solution})
    return fixtures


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
        assert solutions == 1, "level %d has %d solutions" % (index + 1, solutions)
        geo = Geometry(n)
        loop = set(f["solution"])
        for c in range(n * n):
            count = sum(1 for e in geo.cell_edges[c] if e in loop)
            if f["clues"][c] >= 0:
                assert count == f["clues"][c], "level %d clue mismatch" % (index + 1)
        assert loop_is_one_cycle(n, loop), "level %d solution is not one loop" % (index + 1)
        sym_key = min(symmetries(f["clues"], n))
        assert sym_key not in canonical, "level %d duplicates level %d" % (index + 1, canonical[sym_key] + 1)
        canonical[sym_key] = index
        visible = sum(1 for x in f["clues"] if x >= 0)
        report.append((index + 1, n, visible, nodes))
    return report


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


def difficulty(clues):
    """Solver effort: DFS nodes of the uniqueness search (count_loops, limit 2, no budget).

    Each call of the edge search counts one node, including the root and the leaf.
    games/loop-lantern/tests/test_breathers.gd counts the same nodes.
    """
    n = size_of(clues)
    _, nodes = count_loops(n, clues, limit=2, budget=None)
    return nodes


def bands(sizes):
    """(start, end) index ranges of equal board size, end exclusive, in board order."""
    out = []
    start = 0
    for i in range(1, len(sizes) + 1):
        if i == len(sizes) or sizes[i] != sizes[start]:
            out.append((start, i))
            start = i
    return out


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


def breather_order(levels):
    """Fixed permutation of the boards; contents and names are unchanged.

    Per board-size band (kept in ascending order): board 1 stays first when it is among
    the three easiest of its band, otherwise the easiest board goes first. The next
    easiest boards fill the breather slots of that band, and the rest keep ascending
    score order.
    """
    sizes = [size_of(f["clues"]) for f in levels]
    assert sizes == sorted(sizes), "board-size bands must ascend"
    scores = [difficulty(f["clues"]) for f in levels]
    ordered = [None] * len(levels)
    for start, end in bands(sizes):
        # Ties break by name, so the result does not depend on the input order.
        rank = sorted(range(start, end), key=lambda i: (scores[i], levels[i]["name"]))
        free = list(rank)
        slots = list(range(start, end))
        if start == 0:
            first = 0 if 0 in rank[:3] else rank[0]
            ordered[0] = levels[first]
            free.remove(first)
            slots.remove(0)
        for p in BREATHER_POSITIONS:
            slot = p - 1
            if start <= slot < end:
                ordered[slot] = levels[free.pop(0)]
                slots.remove(slot)
        for slot, idx in zip(slots, free):
            ordered[slot] = levels[idx]
    assert all(f is not None for f in ordered), "every slot filled"
    return ordered


def check_breathers(levels):
    """Same rules as games/loop-lantern/tests/test_breathers.gd. Returns scores."""
    sizes = [size_of(f["clues"]) for f in levels]
    scores = [difficulty(f["clues"]) for f in levels]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for lo, hi in WINDOWS:
        assert any(is_breather(scores, sizes, b - 1) for b in range(lo, hi + 1)), \
            "no breather in boards %d-%d" % (lo, hi)
    return scores


def reorder_file():
    stored = read_existing()
    assert len(stored) == TARGET_COUNT, "factory file must hold %d boards" % TARGET_COUNT
    verify(stored)
    old_number = {f["name"]: i + 1 for i, f in enumerate(stored)}
    ordered = breather_order(stored)
    scores = check_breathers(ordered)
    verify(ordered)
    write_factory(ordered)
    sizes = [size_of(f["clues"]) for f in ordered]
    for new, f in enumerate(ordered, 1):
        flag = " breather" if is_breather(scores, sizes, new - 1) else ""
        print("board %2d  was %2d  %dx%d  score %6d%s  %s" % (
            new, old_number[f["name"]], sizes[new - 1], sizes[new - 1],
            scores[new - 1], flag, f["name"]))
    print("wrote %s" % FACTORY)
    return 0


def main(argv):
    if "--selftest" in argv:
        return 0 if selftest() else 1
    if "--reorder" in argv:
        return reorder_file()
    stored = read_existing()
    assert len(stored) >= EXISTING_COUNT, "factory data not found"
    # The original six boards are kept by name, so the order of the stored file
    # (which --reorder may change) does not affect regeneration.
    existing = [f for f in stored if f["name"] in ORIGINAL_NAMES]
    assert len(existing) == EXISTING_COUNT, "original boards not found by name"
    existing.sort(key=lambda f: ORIGINAL_NAMES.index(f["name"]))
    fixtures = build_all(existing)
    report = verify(fixtures)
    if len(stored) == TARGET_COUNT:
        verify(stored)
        print("factory file: %d boards in file order verified" % TARGET_COUNT)
    if "--write" in argv:
        if len(stored) == TARGET_COUNT and stored != fixtures:
            raise SystemExit("refusing --write: the factory file is breather-ordered and "
                             "--write would regenerate boards unordered; use --reorder")
        write_factory(fixtures)
        print("wrote %s" % FACTORY)
    print("levels: %d" % len(fixtures))
    for num, n, visible, nodes in report:
        print("level %2d  size %dx%d  visible clues %2d  search nodes %d" % (num, n, n, visible, nodes))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
