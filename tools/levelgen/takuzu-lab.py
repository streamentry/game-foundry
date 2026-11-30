#!/usr/bin/env python3
"""Generate and verify the fixed Takuzu Lab levels (boards 1..120).

Stdlib only and deterministic: one fixed seed drives every board. Boards 1..12 are
4x4 and boards 13..120 are 6x6. The rules are the game's three rules, which the
player meets one at a time (see the idea schedule below).

Rules (match games/takuzu-lab/scripts/binary_rules.gd):
  * even square grid, each row and column holds n/2 zeros and n/2 ones
  * no three equal tokens in a row or column (no-three)
  * no two complete rows equal, and no two complete columns equal (no-identical)

Every board has exactly one solution under all three rules (exhaustive solver), and
the solution is the stored one. Boards equal under the eight square symmetries
(with the 0/1 swap) are rejected, as in tests/test_level_symmetry.gd.

Ideas (L5, G6): a board's ideas are computed from its data by idea_tags(), mirroring
games/takuzu-lab/scripts/level_plan.gd. An idea is a rule the board's unique solution
needs (checked by removing that rule from the solver) or a feature of its clues.
Each idea is introduced on one board (INTRO), used again on the next two boards, and
then mixed with earlier ideas. No board introduces more than one idea, and the gap
between introductions is at most 12 boards until the last idea (board 109, which is
at or after N - 12).

Ramp (L4): no board's effort is above max(1.25 x, x + 1) of the largest of the five boards
after it. Boards are reordered inside their size band (sizes never change) until this holds.

Breathers (L6): boards 9, 18, ..., 117 are the lowest-effort board of their pool. Effort
is solver nodes: the number of row placements a full, no-early-stop search makes
(the same search as level_plan.gd). A breather is below the mean of the 4 boards
before it and below the board after it. Board 1 is among the 3 easiest boards.

Usage (from the worktree root):
  python3 tools/levelgen/takuzu-lab.py                # verify, print the report
  python3 tools/levelgen/takuzu-lab.py --write        # also rewrite scripts/level_data.gd
  python3 tools/levelgen/takuzu-lab.py > out.gd       # GDScript constant file on stdout

Fresh boards (QA L8), never written into games/:
  python3 tools/levelgen/takuzu-lab.py --fresh SEED [--count N] [--out PATH]
  Makes N new boards (default 20; every fourth is 4x4, the rest 6x6) with the same
  solver and checks as shipped boards: the three rules, exactly one solution, no
  symmetric duplicate of a shipped board. Prints one line:
  FRESH takuzu-lab seed=SEED made=N verified=N shipped_duplicates=0 seconds=T
  Exit 0 only when made == verified == N. --out writes the boards as JSON to PATH.
"""
import json
import math
import os
import random
import re
import sys
import time
from typing import Dict, List, Optional, Set, Tuple

SEED = 20261129
COUNT = 120
FIRST_6X6 = 13
MAX_GAP = 12
BREATHER_STEP = 9
MINUTES = {4: 3, 6: 6}  # estimates per board, unmeasured (game DESIGN.md, Content runway)
RUNWAY_TARGET = 600
POOL = 6
BREATHER_POOL = 12
ATTEMPTS = 6000
OUTPUT_PATH = os.path.join(
    os.path.dirname(os.path.abspath(__file__)),
    "..", "..", "games", "takuzu-lab", "scripts", "level_data.gd",
)

IDEA_NAMES = {
    "identical": "two finished lines may not match",
    "size6": "the 6 by 6 board",
    "triple": "no three equal tokens in a row",
    "corner": "a clue in a corner square",
    "centre": "a clue in one of the four centre squares of a 6 by 6 board",
    "few_clues": "few starting clues (5 or fewer on 4 by 4, 10 or fewer on 6 by 6)",
    "many_clues": "twenty or more starting clues on a 6 by 6 board",
    "uniform": "every starting clue has the same token",
    "empty_line": "a row or column with no starting clue",
    "crowded_line": "five or more starting clues in one row or column of a 6 by 6 board",
}

# Board number (1-based) that introduces each idea. Gaps are 11 or 12 boards, and the
# last idea (board 109) is at or after board N - 12.
INTRO = {
    2: "identical",
    13: "size6",
    25: "triple",
    37: "corner",
    49: "centre",
    61: "few_clues",
    73: "many_clues",
    85: "uniform",
    97: "empty_line",
    109: "crowded_line",
}

NAMES = [
    "Small Start", "First Ripple", "Two Shores", "Pale Tide", "Open Field",
    "Warm Stone", "Clear Lane", "Soft Grid", "Blue Hour", "Kind Pair",
    "Quiet Lamp", "Harbor Dusk", "Long Shadow", "Iron Reed", "Morning Mesh",
    "Slate Bridge", "Cinder Path", "Cedar Row", "Still Orchard", "River Stitch",
    "Copper Field", "Fern Cross", "North Wind", "Glass Meadow", "Juniper Lane",
    "Lantern Hill", "Pebble Court", "Maple Turn", "Fogbell", "Thistle Gate",
    "Amber Wake", "Velvet Brook", "Hollow Clover", "Granite Moss", "Ember Yard",
    "Willow Step", "Sparrow Hall", "Ivory Sound", "Dusk Garden", "Silver Quay",
    "Orchid Bend", "Marrow Hill", "Nettle Ridge", "Cobalt Mill", "Harvest Moon",
    "Tallow Lane", "Quarry Light", "Paper Birch", "Salt Meadow", "Cloud Anchor",
    "Dove Path", "Umber Vale", "Coral Reach", "Lantern Tide", "Hazel Knoll",
    "Frost Lantern", "Plum Terrace", "Oakwind", "Moss Harbor", "Last Ember",
    "Alder Bend", "Brindle Cove", "Cotton Reach", "Dapple Mere", "Ember Dune",
    "Foxtail Rise", "Gravel Hush", "Hollin Way", "Icicle Bay", "Jolly Heath",
    "Kestrel Moor", "Larch Stile", "Mistle Wold", "Nutshell Lane", "Owlet Dale",
    "Pollen Walk", "Quill Meadow", "Rainy Bank", "Sedge Ford", "Thrush Croft",
    "Umbel Hill", "Verbena Yard", "Wicker Mill", "Yew Terrace", "Zephyr Shore",
    "Aster Field", "Bramble Dell", "Cinnamon Quay", "Dunlin Strand", "Elder Croft",
    "Fennel Court", "Gorse Lane", "Heather Gate", "Iris Cairn", "Kelpie Cove",
    "Lichen Ridge", "Moorhen Ford", "Nimbus Hill", "Pewter Bay", "Sable Pass",
    "Tidewater Row", "Bluff Orchard", "Sorrow Lake", "Clay Hollow", "Dewpond Way",
    "Eastmoor Gate", "Fiddler Cove", "Gannet Ledge", "Hushed Meadow", "Ironwood Lane",
    "Juniper Mere", "Knoll Barn", "Lapwing Field", "Mantle Rise", "Nether Brook",
    "Oriel Steps", "Parsnip Croft", "Quince Hollow", "Rudder Pier", "Spindle Lane",
]
assert len(NAMES) == COUNT and len(set(NAMES)) == COUNT, "need COUNT unique names"

# Names for fresh boards only, in order, skipping every shipped name (compared lower case).
FRESH_NAMES = [
    "Harbor Quilt", "Lantern Shoal", "Tidy Breakwater", "Pewter Mere", "Quiet Estuary",
    "Driftglass Bay", "Amber Causeway", "Starling Fold", "Gilt Reedbed", "Linnet Passage",
    "Cobble Weir", "Sable Inlet", "Tansy Quay", "Wicket Shallows", "Sundial Sound",
    "Ferry Lattice", "Hollyhock Mere", "Rowan Tideway", "Chalk Narrows", "Ember Causeway",
    "Juniper Wharf", "Thrush Lagoon", "Copper Sluice", "Kestrel Strand", "Velvet Dunes",
    "Anchor Wicket", "Pebble Spit", "Oyster Lattice", "Heron Sound", "Willow Tideway",
    "Muslin Harbor", "Cedar Passage", "Mallard Mere", "Fennel Shoal", "Lilac Narrows",
    "Pilgrim Strand", "Brine Lattice", "Foxtail Estuary", "Basket Quay", "Iron Causeway",
    "Garnet Wharf", "Mossy Sluice", "Parcel Shallows", "Snowdrop Fold", "Lark Tideway",
    "Coral Dunes", "Plover Lagoon", "Bellows Strand", "Harrow Passage", "Otter Weir",
    "Quarry Sound", "Pearl Narrows", "Tallow Lattice", "Alder Mere", "Cider Shoal",
    "Dapple Quay", "Sorrel Inlet", "Nettle Wharf", "Marram Causeway", "Cresset Bay",
]


def size_for(board: int) -> int:
    return 4 if board < FIRST_6X6 else 6


def target_clues(n: int, rng: random.Random) -> int:
    return rng.randint(6, 11) if n == 4 else rng.randint(9, 22)


# ---------------------------------------------------------------- solver

def rows_for(n: int, triple: bool) -> List[Tuple[int, ...]]:
    out = []
    for mask in range(1 << n):
        row = tuple((mask >> (n - 1 - c)) & 1 for c in range(n))
        if row.count(0) != n // 2:
            continue
        if triple and any(row[c] == row[c + 1] == row[c + 2] for c in range(n - 2)):
            continue
        out.append(row)
    return out


def _line_ok(line: List[int], half: int, triple: bool) -> bool:
    if line.count(0) > half or line.count(1) > half:
        return False
    if triple and any(line[i] == line[i + 1] == line[i + 2] for i in range(len(line) - 2)):
        return False
    return True


def solve(givens: List[List[int]], triple: bool = True, identical: bool = True,
          limit: Optional[int] = None) -> Tuple[int, int, Optional[List[List[int]]]]:
    """Row-by-row backtracking. Returns (solutions, nodes, first solution).

    nodes counts every row placement that passes the checks. limit None searches the
    whole tree (no early stop); a limit stops once that many solutions are found.
    """
    n = len(givens)
    half = n // 2
    patterns = rows_for(n, triple)
    choices = []
    for r in range(n):
        allowed = [p for p in patterns if all(givens[r][c] in (-1, p[c]) for c in range(n))]
        if not allowed:
            return 0, 0, None
        choices.append(allowed)
    cols: List[List[int]] = [[] for _ in range(n)]
    used: Set[Tuple[int, ...]] = set()
    grid: List[Tuple[int, ...]] = []
    state = {"count": 0, "nodes": 0, "first": None}

    def dfs(r: int) -> None:
        if r == n:
            if identical and len({tuple(col) for col in cols}) != n:
                return
            state["count"] += 1
            if state["first"] is None:
                state["first"] = [list(row) for row in grid]
            return
        for pattern in choices[r]:
            if identical and pattern in used:
                continue
            if not all(_line_ok(cols[c] + [pattern[c]], half, triple) for c in range(n)):
                continue
            state["nodes"] += 1
            used.add(pattern)
            grid.append(pattern)
            for c in range(n):
                cols[c].append(pattern[c])
            dfs(r + 1)
            for c in range(n):
                cols[c].pop()
            grid.pop()
            used.discard(pattern)
            if limit is not None and state["count"] >= limit:
                return

    dfs(0)
    return state["count"], state["nodes"], state["first"]


def sample_solution(n: int, rng: random.Random) -> List[List[int]]:
    patterns = rows_for(n, True)
    cols: List[List[int]] = [[] for _ in range(n)]
    used: Set[Tuple[int, ...]] = set()
    grid: List[List[int]] = []
    half = n // 2

    def dfs(r: int) -> bool:
        if r == n:
            return len({tuple(col) for col in cols}) == n
        options = patterns[:]
        rng.shuffle(options)
        for pattern in options:
            if pattern in used or not all(_line_ok(cols[c] + [pattern[c]], half, True) for c in range(n)):
                continue
            used.add(pattern)
            grid.append(list(pattern))
            for c in range(n):
                cols[c].append(pattern[c])
            if dfs(r + 1):
                return True
            for c in range(n):
                cols[c].pop()
            grid.pop()
            used.discard(pattern)
        return False

    if not dfs(0):
        raise SystemExit("no solution for size %d" % n)
    return [list(row) for row in grid]


def is_full_valid(grid: List[List[int]]) -> bool:
    n = len(grid)
    if n % 2 or any(len(row) != n for row in grid):
        return False
    columns = [[grid[r][c] for r in range(n)] for c in range(n)]
    for line in grid + columns:
        if not _line_ok(line, n // 2, True) or line.count(0) != n // 2:
            return False
    return len({tuple(r) for r in grid}) == n and len({tuple(c) for c in columns}) == n


# ---------------------------------------------------------------- ideas

def idea_tags(givens: List[List[int]]) -> Set[str]:
    """Ideas a board uses, from its clues. Mirrors scripts/level_plan.gd ideas_in()."""
    n = len(givens)
    clues = [(r, c, givens[r][c]) for r in range(n) for c in range(n) if givens[r][c] != -1]
    total = len(clues)
    tags: Set[str] = set()
    if solve(givens, triple=True, identical=False, limit=2)[0] != 1:
        tags.add("identical")
    if n == 6:
        tags.add("size6")
        if solve(givens, triple=False, identical=True, limit=2)[0] != 1:
            tags.add("triple")
    last = n - 1
    if any((r in (0, last)) and (c in (0, last)) for r, c, _ in clues):
        tags.add("corner")
    if n == 6 and any(r in (2, 3) and c in (2, 3) for r, c, _ in clues):
        tags.add("centre")
    if total <= (5 if n == 4 else 10):
        tags.add("few_clues")
    if n == 6 and total >= 20:
        tags.add("many_clues")
    if total >= 2 and len({v for _, _, v in clues}) == 1:
        tags.add("uniform")
    row_counts = [sum(1 for c in range(n) if givens[r][c] != -1) for r in range(n)]
    col_counts = [sum(1 for r in range(n) if givens[r][c] != -1) for c in range(n)]
    if total > 0 and (0 in row_counts or 0 in col_counts):
        tags.add("empty_line")
    if n == 6 and max(row_counts + col_counts) >= 5:
        tags.add("crowded_line")
    return tags


def allowed_before(board: int) -> Set[str]:
    return {idea for start, idea in INTRO.items() if start < board}


def required_on(board: int) -> Set[str]:
    """Ideas introduced one or two boards earlier must appear again here (the test step)."""
    return {INTRO[j] for j in (board - 1, board - 2) if j in INTRO}


# ---------------------------------------------------------------- candidates

def canonical(givens: List[List[int]]) -> Tuple:
    """Smallest encoding over the eight symmetries, each with and without the 0/1 swap."""
    n = len(givens)
    best = None
    current = givens
    for _ in range(4):
        for base in (current, [list(reversed(row)) for row in current]):
            for variant in (base, [[v if v == -1 else 1 - v for v in row] for row in base]):
                key = tuple(tuple(row) for row in variant)
                if best is None or key < best:
                    best = key
        current = [list(row) for row in zip(*current[::-1])]
    return best


def thin(solution: List[List[int]], n: int, target: int, rng: random.Random,
         remove_first: Set[Tuple[int, int]]) -> Tuple[List[List[int]], int]:
    """Remove clues while the puzzle keeps one solution. Cells in remove_first are tried first
    and removed whenever possible; the rest stop at the target clue count."""
    givens = [row[:] for row in solution]
    cells = [(r, c) for r in range(n) for c in range(n)]
    rng.shuffle(cells)
    first = [cell for cell in cells if cell in remove_first]
    rest = [cell for cell in cells if cell not in remove_first]
    clues = n * n
    for r, c in first:
        kept = givens[r][c]
        givens[r][c] = -1
        if solve(givens, limit=2)[0] == 1:
            clues -= 1
        else:
            givens[r][c] = kept
    for r, c in rest:
        if clues <= target:
            break
        kept = givens[r][c]
        givens[r][c] = -1
        if solve(givens, limit=2)[0] == 1:
            clues -= 1
        else:
            givens[r][c] = kept
    return givens, clues


def remove_bias(board: int, n: int, wanted: Set[str], forbidden: Set[str],
                rng: random.Random, solution: List[List[int]]) -> Set[Tuple[int, int]]:
    """Cells to try removing first: positions that would add a forbidden idea, and the
    cells that a wanted idea needs gone (other token for uniform, one line for empty_line)."""
    cells: Set[Tuple[int, int]] = set()
    last = n - 1
    if "corner" in forbidden:
        cells |= {(0, 0), (0, last), (last, 0), (last, last)}
    if "centre" in forbidden and n == 6:
        cells |= {(r, c) for r in (2, 3) for c in (2, 3)}
    if "uniform" in wanted:
        keep = rng.randint(0, 1)
        cells |= {(r, c) for r in range(n) for c in range(n) if solution[r][c] != keep}
    if "empty_line" in wanted:
        line = rng.randrange(n)
        if rng.random() < 0.5:
            cells |= {(line, c) for c in range(n)}
        else:
            cells |= {(r, line) for r in range(n)}
    return cells


def accept(board: int, n: int, givens: List[List[int]], seen_keys: Set[Tuple]) -> Optional[Set[str]]:
    """Return the board's tags if it may stand at this board number, else None."""
    tags = idea_tags(givens)
    introduced_now = INTRO.get(board)
    allowed = allowed_before(board) | ({introduced_now} if introduced_now else set())
    if not tags <= allowed:
        return None
    if not required_on(board) <= tags:
        return None
    if introduced_now and introduced_now not in tags:
        return None
    if canonical(givens) in seen_keys:
        return None
    return tags


def pool_for(board: int, n: int, size: int, rng: random.Random, seen_keys: Set[Tuple]) -> List[dict]:
    """Accepted candidates for one board number, distinct under the symmetries."""
    wanted = required_on(board) | ({INTRO[board]} if board in INTRO else set())
    forbidden = {idea for idea in IDEA_NAMES if idea not in allowed_before(board)}
    forbidden -= wanted
    found: List[dict] = []
    for _ in range(ATTEMPTS):
        if len(found) >= size:
            break
        solution = sample_solution(n, rng)
        bias = remove_bias(board, n, wanted, forbidden, rng, solution)
        givens, clues = thin(solution, n, target_clues(n, rng), rng, bias)
        tags = accept(board, n, givens, seen_keys)
        if tags is None:
            continue
        if solve(givens, limit=2)[0] != 1:
            continue
        seen_keys.add(canonical(givens))
        _, nodes, first = solve(givens, limit=None)
        if first != solution:
            raise SystemExit("board %d: stored solution differs from the solver's" % board)
        found.append({"givens": givens, "solution": solution, "clues": clues,
                      "tags": tags, "nodes": nodes})
    if len(found) < size:
        raise SystemExit("board %d: only %d of %d candidates found; intro %s"
                         % (board, len(found), size, INTRO.get(board)))
    return found


def build(rng: random.Random) -> List[dict]:
    seen_keys: Set[Tuple] = set()
    boards: List[dict] = []
    for board in range(1, COUNT + 1):
        n = size_for(board)
        if board == 1 or board % BREATHER_STEP == 0:
            size = BREATHER_POOL
        else:
            size = POOL
        pool = pool_for(board, n, size, rng, seen_keys)
        pool.sort(key=lambda entry: (entry["nodes"], canonical(entry["givens"])))
        if board == 1 or board % BREATHER_STEP == 0:
            chosen = pool[0]
        else:
            chosen = pool[len(pool) // 2]
        chosen["n"] = n
        chosen["name"] = NAMES[board - 1]
        boards.append(chosen)
        sys.stderr.write("built %3d/%d\r" % (board, COUNT))
    sys.stderr.write("\n")
    return boards


# ---------------------------------------------------------------- checks

def plan_report(boards: List[dict]) -> List[str]:
    """Idea schedule (new tag per board) and the plan checks. Raises on failure."""
    seen: Set[str] = set()
    schedule: List[Tuple[int, str]] = []
    tag_sets = [entry["tags"] for entry in boards]
    for index, tags in enumerate(tag_sets, start=1):
        new = tags - seen
        if len(new) > 1:
            raise SystemExit("board %d adds %s" % (index, sorted(new)))
        if new:
            schedule.append((index, new.pop()))
        seen |= tags
    counts = [len(t) for t in tag_sets]
    if counts[0] != min(counts):
        raise SystemExit("board 1 has %d ideas, the minimum is %d" % (counts[0], min(counts)))
    intro_boards = [b for b, _ in schedule]
    gaps = [b - a for a, b in zip(intro_boards, intro_boards[1:])]
    if any(g > MAX_GAP for g in gaps):
        raise SystemExit("gap of %d boards between new ideas" % max(gaps))
    if intro_boards[-1] < COUNT - MAX_GAP:
        raise SystemExit("last new idea at board %d, needs >= %d" % (intro_boards[-1], COUNT - MAX_GAP))
    for board, idea in schedule:
        if INTRO.get(board) != idea:
            raise SystemExit("board %d introduces %s, INTRO says %s" % (board, idea, INTRO.get(board)))
        for later in (board + 1, board + 2):
            if later <= COUNT and idea not in tag_sets[later - 1]:
                raise SystemExit("idea %s not used again on board %d" % (idea, later))
    unknown = {tag for tags in tag_sets for tag in tags} - set(IDEA_NAMES)
    if unknown:
        raise SystemExit("ideas without names: %s" % sorted(unknown))
    lines = ["idea schedule (board: idea, the plain description):"]
    for board, idea in schedule:
        lines.append("  %3d  %-13s %s" % (board, idea, IDEA_NAMES[idea]))
    lines.append("gaps between introductions: max %d (limit %d); last at %d (>= %d)"
                 % (max(gaps), MAX_GAP, intro_boards[-1], COUNT - MAX_GAP))
    return lines


def ramp_spikes(scores: List[int]) -> List[Tuple[int, float]]:
    """Ramp spikes (QA checklist L4): (index, excess) for each board whose effort is above
    max(1.25 * next, next + 1), where next is the largest of the five boards after it."""
    spikes = []
    for i in range(len(scores) - 5):
        next_max = max(scores[i + 1:i + 6])
        limit = max(1.25 * next_max, next_max + 1)
        if scores[i] > limit:
            spikes.append((i, scores[i] - limit))
    return spikes


def ramp_report(boards: List[dict]) -> List[str]:
    spikes = ramp_spikes([entry["nodes"] for entry in boards])
    if spikes:
        raise SystemExit("ramp spikes at boards %s" % [i + 1 for i, _ in spikes])
    return ["ramp: no board is a spike against the next five (score above max(1.25 x, x + 1))"]


def order_is_valid(boards: List[dict]) -> bool:
    """The idea schedule, the board 1 rule and the breathers, as plan_report and breather_report check them."""
    try:
        plan_report(boards)
        breather_report(boards)
    except SystemExit:
        return False
    return True


def ramp_order(boards: List[dict]) -> List[dict]:
    """Reorder boards inside each size band by a seeded annealing search until no ramp spike
    remains. A move swaps or moves two boards of one band; it is kept only when the idea
    schedule, the board 1 rule and the breathers still hold. Boards are never changed, only
    placed. Sizes never change, so no band shrinks."""
    rng = random.Random(SEED + 31)
    bands: Dict[int, List[int]] = {}
    for index in range(COUNT):
        bands.setdefault(size_for(index + 1), []).append(index)

    def cost(seq: List[dict]) -> float:
        spikes = ramp_spikes([entry["nodes"] for entry in seq])
        return 100.0 * len(spikes) + sum(excess for _, excess in spikes) / 10.0

    order = list(boards)
    current = cost(order)
    steps, start_temp, end_temp = 150000, 30.0, 0.5
    members = list(bands.values())
    for step in range(steps):
        if current == 0:
            break
        temp = start_temp * (end_temp / start_temp) ** (step / steps)
        band = members[0] if rng.random() < 0.1 else members[1]
        i, j = rng.choice(band), rng.choice(band)
        if i == j:
            continue
        trial = list(order)
        if rng.random() < 0.5:
            trial[i], trial[j] = trial[j], trial[i]
        else:
            trial.insert(j, trial.pop(i))
        if not order_is_valid(trial):
            continue
        trial_cost = cost(trial)
        delta = trial_cost - current
        if delta <= 0 or rng.random() < math.exp(-delta / temp):
            order, current = trial, trial_cost
    return order


def breather_report(boards: List[dict]) -> List[str]:
    scores = [entry["nodes"] for entry in boards]
    lines = ["effort (solver nodes) per board:"]
    lines.append("  " + " ".join(str(s) for s in scores))
    ranked = sorted(range(COUNT), key=lambda i: (scores[i], i))
    if ranked.index(0) >= 3:
        raise SystemExit("board 1 is not among the 3 easiest (rank %d)" % (ranked.index(0) + 1))
    positions = list(range(BREATHER_STEP, COUNT + 1, BREATHER_STEP))
    for p in positions:
        i = p - 1
        before = sum(scores[i - 4:i]) / 4.0
        if not (scores[i] < before and scores[i] < scores[i + 1]):
            raise SystemExit("breather %d: score %d, prior mean %.2f, next %d"
                             % (p, scores[i], before, scores[i + 1]))
        lines.append("  breather %3d: score %5d, mean of 4 before %9.2f, next %5d"
                     % (p, scores[i], before, scores[i + 1]))
    lines.append("board 1 rank among all %d boards: %d (score %d)" % (COUNT, ranked.index(0) + 1, scores[0]))
    return lines


def runway(boards: List[dict]) -> List[str]:
    fours = sum(1 for entry in boards if entry["n"] == 4)
    sixes = COUNT - fours
    total = fours * MINUTES[4] + sixes * MINUTES[6]
    return ["runway: %d 4x4 x %d min + %d 6x6 x %d min = %d min (target about %d)"
            % (fours, MINUTES[4], sixes, MINUTES[6], total, RUNWAY_TARGET)]


def proof(boards: List[dict]) -> None:
    names = [entry["name"] for entry in boards]
    assert len(set(names)) == COUNT, "duplicate names"
    seen_keys: Set[Tuple] = set()
    for index, entry in enumerate(boards, start=1):
        givens, solution, n = entry["givens"], entry["solution"], entry["n"]
        assert is_full_valid(solution), "board %d solution breaks a rule" % index
        assert all(givens[r][c] in (-1, solution[r][c]) for r in range(n) for c in range(n)), \
            "board %d clue contradicts solution" % index
        assert solve(givens, limit=3)[0] == 1, "board %d is not unique" % index
        key = canonical(givens)
        assert key not in seen_keys, "board %d is a symmetric copy" % index
        seen_keys.add(key)


def render(boards: List[dict]) -> str:
    rows = []
    for entry in boards:
        n = entry["n"]
        givens_text = "".join("." if v == -1 else str(v) for row in entry["givens"] for v in row)
        solution_text = "".join(str(v) for row in entry["solution"] for v in row)
        rows.append('    ["%s", %d, "%s", "%s"],' % (entry["name"], n, givens_text, solution_text))
    lines = [
        "## Fixed Takuzu Lab levels, generated by tools/levelgen/takuzu-lab.py.",
        "## Regenerate instead of hand-editing. Each entry: [name, size, givens, solution].",
        "## Strings are row-major: '.' is a blank cell, '0' and '1' are tokens.",
        "## Order: the idea schedule and breather positions in the generator (level_plan.gd).",
        "extends RefCounted",
        "",
        "const LEVELS: Array = [",
        "\n".join(rows),
        "]",
    ]
    return "\n".join(lines) + "\n"


def shipped_levels() -> List[dict]:
    """Shipped boards, read (never written) from the game's level data file."""
    with open(OUTPUT_PATH, encoding="utf-8") as handle:
        text = handle.read()
    found = []
    for name, n_text, givens_text, solution_text in re.findall(
            r'\["([^"]+)", (\d+), "([.01]+)", "([01]+)"\]', text):
        n = int(n_text)
        givens = [[-1 if ch == "." else int(ch) for ch in givens_text[r * n:(r + 1) * n]] for r in range(n)]
        solution = [[int(ch) for ch in solution_text[r * n:(r + 1) * n]] for r in range(n)]
        found.append({"name": name, "n": n, "givens": givens, "solution": solution})
    return found


def fresh_main(argv: List[str]) -> int:
    started = time.monotonic()
    seed = int(argv[argv.index("--fresh") + 1])
    count = int(argv[argv.index("--count") + 1]) if "--count" in argv else 20
    shipped = shipped_levels()
    shipped_keys = {canonical(lv["givens"]) for lv in shipped}
    shipped_names = {lv["name"].lower() for lv in shipped}
    rng = random.Random(seed)
    if len({name.lower() for name in FRESH_NAMES}) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    names = [name for name in FRESH_NAMES if name.lower() not in shipped_names]
    if len(names) < count:
        raise SystemExit("not enough unused fresh names: need %d, have %d" % (count, len(names)))
    boards: List[dict] = []
    seen = set(shipped_keys)
    for k in range(count):
        n = 4 if k % 4 == 0 else 6
        for _ in range(2000):
            solution = sample_solution(n, rng)
            givens, _ = thin(solution, n, target_clues(n, rng), rng, set())
            if solve(givens, limit=2)[0] != 1:
                continue
            key = canonical(givens)
            if key in seen:
                continue
            seen.add(key)
            boards.append({"name": names[k], "n": n, "givens": givens, "solution": solution})
            break
    made = len(boards)
    verified = 0
    fresh_keys: Set[Tuple] = set()
    fresh_names: Set[str] = set()
    for entry in boards:
        n, givens, solution = entry["n"], entry["givens"], entry["solution"]
        key = canonical(givens)
        ok = is_full_valid(solution) and all(
            givens[r][c] in (-1, solution[r][c]) for r in range(n) for c in range(n))
        ok = ok and solve(givens, limit=3)[0] == 1
        ok = ok and key not in fresh_keys and key not in shipped_keys
        ok = ok and entry["name"].lower() not in fresh_names and entry["name"].lower() not in shipped_names
        fresh_keys.add(key)
        fresh_names.add(entry["name"].lower())
        verified += 1 if ok else 0
    shipped_duplicates = sum(1 for entry in boards if canonical(entry["givens"]) in shipped_keys)
    if "--out" in argv:
        out_path = argv[argv.index("--out") + 1]
        with open(out_path, "w", encoding="utf-8") as handle:
            json.dump({"slug": "takuzu-lab", "seed": seed, "boards": boards}, handle, indent=1)
    sys.stdout.write("FRESH takuzu-lab seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f\n" % (
        seed, made, verified, shipped_duplicates, time.monotonic() - started))
    return 0 if made == verified == count else 1


def main() -> None:
    if "--fresh" in sys.argv[1:]:
        sys.exit(fresh_main(sys.argv[1:]))
    rng = random.Random(SEED)
    boards = ramp_order(build(rng))
    proof(boards)
    report = plan_report(boards) + breather_report(boards) + ramp_report(boards) + runway(boards)
    report.append("PROOF: %d boards, each with exactly one solution under all three rules "
                  "(exhaustive solver), no duplicates under the 8 symmetries with the 0/1 swap, "
                  "unique names" % COUNT)
    sys.stderr.write("\n".join(report) + "\n")
    text = render(boards)
    if "--write" in sys.argv[1:]:
        with open(OUTPUT_PATH, "w", encoding="utf-8") as handle:
            handle.write(text)
        sys.stderr.write("wrote %s\n" % os.path.normpath(OUTPUT_PATH))
    else:
        sys.stdout.write(text)


if __name__ == "__main__":
    main()
