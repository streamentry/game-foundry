#!/usr/bin/env python3
"""Generate, schedule and verify the Hitori Grove boards (levels 1..84).

Stdlib only and deterministic: fixed seeds build a candidate pool of unique,
uniquely solved boards per size; a fixed schedule then picks 84 of them in
order. The same command always prints the same GDScript.

Board model (matches games/hitori-grove/scripts/rules.gd):
  * square grid of size n (4..7), cells p = row * n + col
  * numbers 1..n; a shade set is an answer when no two shaded cells share a
    side, no row or column repeats a number among its unshaded cells, and the
    unshaded cells form one orthogonally connected region

Uniqueness is proven by an exhaustive row-major backtracking solver over every
shade set obeying the local rules. The solver stops only after two answers, so
a board is accepted only when it reports exactly one answer and that answer is
the generated shade set.

Ideas are solving techniques (games/hitori-grove/scripts/level_plan.gd mirrors
ideas_of(); keep the two in step). A deduction solver applies sound rules until
nothing changes. A board's ideas are the techniques it needs: remove one and the
deduction solver no longer decides every square. Plus its size tag and "dense"
(the solution shades at least 33% of the squares), or "sparse" (at most 30%). Rules, all sound:
  core     a shaded square has no shaded neighbour (its neighbours are white);
           a white number makes its other copies in its row and column shaded;
           an unshaded square whose shading would cut the known white squares
           apart is white (connectivity is part of the basic rules)
  sandwich x a x in a line: the middle a stays white
  pair     two adjacent equal numbers in a line: one of them is white, so every
           other copy of that number in the line is shaded

Usage:
  python3 tools/levelgen/hitori-grove.py > games/hitori-grove/scripts/level_factory.gd
      Builds the pool (slow: the 7x7 candidates dominate), prints the GDScript;
      schedule, breather and plan report go to stderr.
  python3 tools/levelgen/hitori-grove.py --write
      Same, and writes games/hitori-grove/scripts/level_factory.gd.
  python3 tools/levelgen/hitori-grove.py --fresh SEED [--count N] [--out PATH]
      N (default 20) new boards from SEED, sizes 4, 5 and 6 in turn, each with the
      shipped checks (one answer, deduction decides every square, no shipped board under
      rotation or reflection, unused names). Never writes games/; --out writes JSON only
      to the path given. Prints one FRESH line; exit 0 only when made == verified == N.

Breather difficulty is the solver effort of the uniqueness proof (search nodes of
solve(n, numbers, 2)), computed from the board alone, so tests/test_breathers.gd
recounts the same number in GDScript.
"""
import os
import random
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "hitori-grove" / "scripts" / "level_factory.gd"

SEED = 20261129
TOTAL_LEVELS = 84
MAX_GAP = 12
DENSE_PERCENT = 33
SPARSE_PERCENT = 30
TECHS = ("core", "sandwich", "pair")
# Breathers every 9 boards: 9, 18, ..., 81. A breather needs earlier boards of its own band.
BREATHERS = (9, 18, 27, 36, 45, 54, 63, 72, 81)
# Size bands, smallest first: (side, boards). Runway: 11*2 + 12*4 + 36*7 + 25*10 = 572 min.
BANDS = ((4, 11), (5, 12), (6, 36), (7, 25))
# Ideas by board (1-based); each board adds at most one idea not seen before.
ARRIVALS = {
    1: "core",
    2: "sandwich",
    12: "size5",
    24: "size6",
    36: "dense",
    48: "sparse",
    60: "size7",
    72: "pair",
}
# Candidate attempts per size and window (unique boards are kept).
POOL_PLAN = (
    (4, 1500, "default"), (4, 400, "dense"),
    (5, 600, "default"), (5, 300, "dense"),
    (6, 300, "default"), (6, 300, "dense"),
    (7, 120, "default"), (7, 120, "dense"),
)
# Breather aimed this far below the ramp, as a fraction of the band's score range.
BREATHER_DROP = 0.45
# A band climbs from the 0.1 quantile of its pool to 0.1 + RAMP_SPAN. Each band ends below the
# top of the pool so the first boards of the next (larger) band are not far easier than it:
# the ramp rule compares a board with the hardest of the next five, across size bands too.
RAMP_SPAN = 0.4

# Wall-free shading density window (fraction of cells shaded) per size.
DENSITY = {
    "default": {4: (0.31, 0.44), 5: (0.28, 0.38), 6: (0.25, 0.35), 7: (0.22, 0.32)},
    "dense": {4: (0.33, 0.44), 5: (0.34, 0.42), 6: (0.34, 0.40), 7: (0.34, 0.42)},
}

IDEA_NAMES = {
    "core": "the basic rule: shaded squares never touch, a white number shades its other copies in its row and column, and the white squares stay connected",
    "sandwich": "a number between two matching numbers in a line stays white",
    "pair": "two matching numbers side by side in a line: every other copy in that line is shaded",
    "size5": "a 5 by 5 board",
    "size6": "a 6 by 6 board",
    "size7": "a 7 by 7 board",
    "dense": "the answer shades at least a third of the squares",
    "sparse": "the answer shades at most three squares in ten",
}

# Original two-word names in the game's tone. Built from these pools, never
# from a copied title list; the generator checks each name is unique.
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


def neighbors(p, n):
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


def whites_connected(n, marks):
    whites = [p for p in range(n * n) if marks[p] == 0]
    if not whites:
        return False
    seen = {whites[0]}
    stack = [whites[0]]
    while stack:
        p = stack.pop()
        for q in neighbors(p, n):
            if marks[q] == 0 and q not in seen:
                seen.add(q)
                stack.append(q)
    return len(seen) == len(whites)


def valid_answer(n, nums, marks):
    """Independent check of one shade set against the full Hitori rules."""
    for p in range(n * n):
        if marks[p] == 1 and any(marks[q] == 1 for q in neighbors(p, n)):
            return False
    for r in range(n):
        row = [nums[r * n + c] for c in range(n) if marks[r * n + c] == 0]
        col = [nums[k * n + r] for k in range(n) if marks[k * n + r] == 0]
        if len(set(row)) != len(row) or len(set(col)) != len(col):
            return False
    return whites_connected(n, marks)


def solve(n, nums, limit=2):
    """Exhaustive count of answers, stopping once `limit` answers are found.

    Row-major search. A cell is shaded only if its upper and left neighbours are
    not shaded; a white cell is allowed only if no earlier white in its row or
    column carries the same number. Both checks see only decided cells, so the
    pruning is exact. Connectivity is checked on complete assignments.
    Returns (answer_count, first_answer_or_None, search_nodes).
    """
    total = n * n
    marks = [0] * total
    found = []
    nodes = [0]

    def place(i):
        if len(found) >= limit:
            return
        nodes[0] += 1
        if i == total:
            if whites_connected(n, marks):
                found.append(marks[:])
            return
        r, c = divmod(i, n)
        if not (c > 0 and marks[i - 1] == 1) and not (r > 0 and marks[i - n] == 1):
            marks[i] = 1
            place(i + 1)
            marks[i] = 0
        value = nums[i]
        clash = any(marks[r * n + cc] == 0 and nums[r * n + cc] == value for cc in range(c)) or \
            any(marks[rr * n + c] == 0 and nums[rr * n + c] == value for rr in range(r))
        if not clash:
            place(i + 1)

    place(0)
    return len(found), (found[0] if found else None), nodes[0]


def random_shade_set(n, rng, window):
    low, high = DENSITY[window][n]
    total = n * n
    for _ in range(5000):
        marks = [0] * total
        target = round(total * rng.uniform(low, high))
        order = list(range(total))
        rng.shuffle(order)
        shaded = 0
        for p in order:
            if shaded >= target:
                break
            if any(marks[q] == 1 for q in neighbors(p, n)):
                continue
            marks[p] = 1
            if whites_connected(n, marks):
                shaded += 1
            else:
                marks[p] = 0
        if shaded >= target - 1:
            return marks
    raise RuntimeError("no shade set for size %d" % n)


def assign_numbers(n, marks, rng):
    """Random numbers: whites are row/column distinct; each shaded cell copies a
    white number from its row or column most of the time, so shading matters."""
    total = n * n
    nums = [0] * total
    for p in range(total):
        if marks[p]:
            continue
        r, c = divmod(p, n)
        used = {nums[r * n + cc] for cc in range(c) if not marks[r * n + cc]}
        used |= {nums[rr * n + c] for rr in range(r) if not marks[rr * n + c]}
        options = [v for v in range(1, n + 1) if v not in used]
        if not options:
            return None
        nums[p] = rng.choice(options)
    for p in range(total):
        if not marks[p]:
            continue
        r, c = divmod(p, n)
        partners = [nums[r * n + cc] for cc in range(n) if not marks[r * n + cc]]
        partners += [nums[rr * n + c] for rr in range(n) if not marks[rr * n + c]]
        if partners and rng.random() < 0.85:
            nums[p] = rng.choice(partners)
        else:
            nums[p] = rng.randint(1, n)
    return nums


def repair_numbers(n, marks, nums, rng, steps=600):
    """Hill-climb single-cell number changes until exactly one answer remains.

    Changes that would make the shade set break row/column uniqueness are
    refused, so the generated shade set always stays an answer. A change is kept
    when it does not increase the answer count (capped at 2).
    """
    total = n * n
    count, _, _ = solve(n, nums, 2)
    for _ in range(steps):
        if count == 1:
            return nums, 1
        p = rng.randrange(total)
        old = nums[p]
        nums[p] = rng.randint(1, n)
        if nums[p] == old:
            continue
        if not valid_answer(n, nums, marks):
            nums[p] = old
            continue
        new_count, _, _ = solve(n, nums, 2)
        if 1 <= new_count <= count:
            count = new_count
        else:
            nums[p] = old
    return nums, count


def canonical(n, nums):
    grid = [[nums[r * n + c] for c in range(n)] for r in range(n)]
    best = None
    for _ in range(4):
        for variant in (grid, [row[::-1] for row in grid]):
            flat = tuple(v for row in variant for v in row)
            if best is None or flat < best:
                best = flat
        grid = [list(row) for row in zip(*grid[::-1])]
    return (n, best)


def build_level(n, seed, window="default"):
    rng = random.Random(seed)
    for _ in range(400):
        marks = random_shade_set(n, rng, window)
        nums = assign_numbers(n, marks, rng)
        if nums is None or not valid_answer(n, nums, marks):
            continue
        nums, count = repair_numbers(n, marks, nums, rng)
        if count != 1:
            continue
        count, answer, nodes = solve(n, nums, 2)
        if count == 1 and answer == marks:
            return nums, marks, nodes
    raise RuntimeError("could not build a unique %dx%d board (seed %d)" % (n, n, seed))


def pick_names(count, taken, rng):
    pairs = [(a, b) for a in FIRST_WORDS for b in SECOND_WORDS]
    rng.shuffle(pairs)
    names = []
    for a, b in pairs:
        name = "%s %s" % (a, b)
        if name in taken or name in names:
            continue
        names.append(name)
        if len(names) == count:
            return names
    raise RuntimeError("not enough unique names")


def gd_list(values):
    return "[" + ",".join(str(v) for v in values) + "]"


def _size(numbers):
    return int(round(len(numbers) ** 0.5))


def difficulty(numbers):
    """Solver effort: search nodes of the uniqueness proof, from the board only."""
    n = _size(numbers)
    _, _, nodes = solve(n, numbers, 2)
    return nodes


def _lines(n):
    out = []
    for r in range(n):
        out.append([r * n + c for c in range(n)])
    for c in range(n):
        out.append([r * n + c for r in range(n)])
    return out


class _Contradiction(Exception):
    pass


def deduce(n, nums, techs):
    """Apply the sound rules named in `techs` until nothing changes.

    Returns the list of states (0 unknown, 1 shaded, 2 white), or None when the
    rules reach a contradiction. Every rule only adds facts, so the result does
    not depend on the order the rules run in.
    """
    total = n * n
    st = [0] * total
    lines = _lines(n)

    def put(p, v):
        if st[p] == v:
            return False
        if st[p] != 0:
            raise _Contradiction()
        st[p] = v
        return True

    try:
        changed = True
        while changed:
            changed = False
            if "core" in techs:
                for p in range(total):
                    if st[p] == 1:
                        for q in neighbors(p, n):
                            changed |= put(q, 2)
                    if st[p] == 2:
                        r, c = divmod(p, n)
                        for q in [r * n + k for k in range(n)] + [k * n + c for k in range(n)]:
                            if q != p and nums[q] == nums[p]:
                                changed |= put(q, 1)
            if "sandwich" in techs:
                for line in lines:
                    for i in range(len(line) - 2):
                        a, b, z = line[i], line[i + 1], line[i + 2]
                        if nums[a] == nums[z] and nums[b] != nums[a]:
                            changed |= put(b, 2)
            if "pair" in techs:
                for line in lines:
                    for i in range(len(line) - 1):
                        p, q = line[i], line[i + 1]
                        if nums[p] == nums[q]:
                            for x in line:
                                if x != p and x != q and nums[x] == nums[p]:
                                    changed |= put(x, 1)
            if "core" in techs:
                whites = [p for p in range(total) if st[p] == 2]
                if len(whites) >= 2:
                    for p in range(total):
                        if st[p] != 0:
                            continue
                        reach = _reach(n, st, whites[0], p)
                        if any(w not in reach for w in whites):
                            changed |= put(p, 2)
                            whites = [w for w in whites] + [p]
    except _Contradiction:
        return None
    return st


def _reach(n, st, start, blocked):
    """Cells reachable from `start` through cells that are not shaded and not `blocked`."""
    seen = {start}
    stack = [start]
    while stack:
        p = stack.pop()
        for q in neighbors(p, n):
            if q != blocked and st[q] != 1 and q not in seen:
                seen.add(q)
                stack.append(q)
    return seen


def solved_by(n, nums, techs):
    st = deduce(n, nums, techs)
    if st is None or any(s == 0 for s in st):
        return None
    return st


def ideas_of(n, nums):
    """Ideas of a board, or None when the deduction rules do not decide every square."""
    full = solved_by(n, nums, TECHS)
    if full is None:
        return None
    ideas = set()
    for t in TECHS:
        if solved_by(n, nums, [u for u in TECHS if u != t]) is None:
            ideas.add(t)
    if n in (5, 6, 7):
        ideas.add("size%d" % n)
    shaded = sum(1 for s in full if s == 1)
    if shaded * 100 >= DENSE_PERCENT * n * n:
        ideas.add("dense")
    if shaded * 100 <= SPARSE_PERCENT * n * n:
        ideas.add("sparse")
    return ideas


def _pool_task(task):
    n, k, window = task
    seed = SEED + n * 100003 + k * 9176 + (0 if window == "default" else 7919)
    try:
        nums, marks, nodes = build_level(n, seed, window)
    except RuntimeError:
        return None
    return (n, nums, marks, nodes)


def build_pool():
    """Unique, uniquely solved, deduction-solvable boards per size.

    Candidates are built in parallel but kept in task order, so the pool is deterministic."""
    tasks = [(n, k, window) for n, count, window in POOL_PLAN for k in range(count)]
    with ProcessPoolExecutor(max_workers=max(1, os.cpu_count() or 1)) as ex:
        results = list(ex.map(_pool_task, tasks, chunksize=2))
    pool = {n: [] for n, _, _ in POOL_PLAN}
    seen_canon = set()
    for res in results:
        if res is None:
            continue
        n, nums, marks, nodes = res
        key = canonical(n, nums)
        if key in seen_canon:
            continue
        seen_canon.add(key)
        ideas = ideas_of(n, nums)
        if ideas is None:
            continue
        pool[n].append({"nums": nums, "marks": marks, "nodes": nodes, "ideas": ideas})
    return pool


def band_table():
    """Slot -> (side, first board, last board) for the size bands."""
    table = {}
    lo = 1
    for n, count in BANDS:
        for slot in range(lo, lo + count):
            table[slot] = (n, lo, lo + count - 1)
        lo += count
    if lo - 1 != TOTAL_LEVELS:
        raise SystemExit("bands cover %d boards, expected %d" % (lo - 1, TOTAL_LEVELS))
    return table


def select_boards(pool):
    """Greedy, in board order. A board must add no idea beyond the one its slot
    introduces, carry the idea introduced two or fewer boards before it, and sit
    near the score ramp of its band (a breather sits lower)."""
    bands = band_table()
    need = {}
    for b, idea in ARRIVALS.items():
        for k in (b + 1, b + 2):
            if k <= TOTAL_LEVELS and idea not in ("core",):
                need.setdefault(k, set()).add(idea)
    sorted_nodes = {n: sorted(c["nodes"] for c in pool[n]) for n in pool}
    seen = set()
    used = set()
    chosen = []
    for slot in range(1, TOTAL_LEVELS + 1):
        n, lo, hi = bands[slot]
        span = hi - lo
        j = slot - lo
        if slot == 1:
            q = 0.0
        else:
            q = 0.1 + RAMP_SPAN * j / span if span else 0.5
        if slot in BREATHERS:
            q = max(0.0, q - BREATHER_DROP)
        nodes_here = sorted_nodes[n]
        target = nodes_here[int(round(q * (len(nodes_here) - 1)))]
        arrival = ARRIVALS.get(slot)
        allowed = {arrival} if arrival else set()
        required = need.get(slot, set())
        best = None
        for idx, cand in enumerate(pool[n]):
            if (n, idx) in used:
                continue
            ideas = cand["ideas"]
            if slot == 1:
                if ideas != {"core"}:
                    continue
                key = (cand["nodes"], idx)
            else:
                if not (ideas - seen) <= allowed:
                    continue
                if arrival and arrival not in ideas:
                    continue
                if required - ideas:
                    continue
                key = (abs(cand["nodes"] - target), cand["nodes"], idx)
            if best is None or key < best[0]:
                best = (key, idx, cand)
        if best is None:
            raise SystemExit("no board fits slot %d (side %d, arrival %s)" % (slot, n, arrival))
        _, idx, cand = best
        used.add((n, idx))
        seen |= cand["ideas"]
        chosen.append((n, cand))
    return chosen


def check_plan(rows):
    """Plan checks, mirroring tests/test_level_plan.gd and tests/test_breathers.gd."""
    total = len(rows)
    ideas = []
    for n, nums, _, _ in rows:
        found = ideas_of(n, nums)
        if found is None:
            raise SystemExit("a board is not decided by the deduction rules")
        ideas.append(found)
    fewest = min(len(t) for t in ideas)
    if len(ideas[0]) != fewest:
        raise SystemExit("board 1 does not have the fewest ideas")
    seen = set()
    arrivals = []
    for i, t in enumerate(ideas):
        new = t - seen
        if len(new) > 1:
            raise SystemExit("board %d adds %d ideas" % (i + 1, len(new)))
        if new:
            arrivals.append((i + 1, new.pop()))
        seen |= t
    for tag in seen:
        if tag not in IDEA_NAMES:
            raise SystemExit("idea %s has no name" % tag)
    if arrivals[0][0] > MAX_GAP:
        raise SystemExit("first new idea later than %d" % MAX_GAP)
    for (a, _), (b, _) in zip(arrivals, arrivals[1:]):
        if b - a > MAX_GAP:
            raise SystemExit("ideas %d and %d are %d boards apart" % (a, b, b - a))
    if arrivals[-1][0] < total - MAX_GAP:
        raise SystemExit("last new idea before board %d" % (total - MAX_GAP))
    if dict(arrivals) != ARRIVALS:
        raise SystemExit("arrival schedule differs from ARRIVALS: %s" % (arrivals,))
    for b, idea in arrivals:
        for later in (b + 1, b + 2):
            if later <= total and idea not in ideas[later - 1]:
                raise SystemExit("idea %s from board %d is not used again at board %d" % (idea, b, later))
    scores = [difficulty(nums) for _, nums, _, _ in rows]
    sizes = [n for n, _, _, _ in rows]
    for b in BREATHERS:
        i = b - 1
        first = i
        while first > 0 and sizes[first - 1] == sizes[i] and b - first < 4:
            first -= 1
        prior = scores[first:i]
        if not prior or scores[i] * len(prior) >= sum(prior):
            raise SystemExit("board %d is not below its earlier band boards" % b)
        if i + 1 >= total or sizes[i + 1] != sizes[i] or scores[i] >= scores[i + 1]:
            raise SystemExit("board %d is not below the next board" % b)
    if scores[0] not in sorted(scores)[:3]:
        raise SystemExit("board 1 is not among the 3 easiest boards")
    return arrivals, scores, ideas


FRESH_DEFAULT = 20
FRESH_SIZES = (4, 5, 6)          # sizes cycle; 7x7 candidates are too slow for a quick run
FRESH_TRIES = 3                  # candidates per wanted board, taken in task order


def shipped_boards():
    """Canonical keys and names of the shipped boards, read from the factory file only."""
    import json
    keys = set()
    names = set()
    for line in FACTORY.read_text().splitlines():
        if line.startswith('\t{"name":'):
            entry = json.loads(line.strip().rstrip(","))
            keys.add(canonical(_size(entry["numbers"]), entry["numbers"]))
            names.add(entry["name"])
    if len(keys) != TOTAL_LEVELS:
        raise SystemExit("could not read the %d shipped boards" % TOTAL_LEVELS)
    return keys, names


def _fresh_task(task):
    n, seed = task
    try:
        nums, marks, nodes = build_level(n, seed)
    except RuntimeError:
        return None
    return (n, nums, marks)


# Names for fresh boards only, given in order and skipping any shipped name. Two words each,
# none starting with a FIRST_WORDS entry, so no fresh name is a recombination of shipped words.
FRESH_NAMES = [
    "Tarn Lane", "Heath Gate", "Bluebell Walk", "Fox Hollow", "Otter Bend",
    "Kestrel Ridge", "Badger Stile", "Thrush Meadow", "Heron Pond", "Pebble Bridge",
    "Larkspur Glen", "Yarrow Garden", "Crane Ferry", "Hawthorn Well", "Foxglove Hedge",
    "Gorse Trail", "Iron Kettle", "Copper Stile", "Ivory Gate", "Marigold Path",
    "Blue Hedge", "Lilac Bridge", "Tallow Well", "Nutmeg Garden", "Russet Lane",
    "Quarry Pond", "Snowdrop Ridge", "Ashen Meadow", "Brindle Glen", "Cobble Path",
    "Dove Ferry", "Scarlet Gate", "Tern Ferry", "Harebell Trail", "Rushy Pond",
    "Marl Lane", "Peat Bridge", "Moorland Path", "Beacon Hedge", "Cobweb Meadow",
    "Wicket Gate", "Fallow Trail", "Stonewall Lane", "Tinker Ford", "Chapel Stile",
    "Dapple Garden", "Otter Ferry", "Sorrel Well", "Pewter Bend", "Bramble Ridge",
    "Honey Glen", "Sparrow Pond", "Shingle Bend", "Cress Garden", "Hazel Ridge",
    "Moth Trail", "Tansy Meadow", "Plover Path", "Ash Hedge", "Hush Lane",
    "Gentian Gate", "Rowan Bridge", "Nettle Glen", "Foxhill Stile", "Teasel Well",
    "Robin Pond", "Mallow Ferry", "Cairn Bend", "Lark Meadow", "Heron Trail",
]


def build_fresh(seed, count, shipped_keys, shipped_names):
    """Up to `count` new boards from `seed`. Each must pass the shipped checks: exactly one
    answer, the answer is the generated shade set, the deduction rules decide every square
    to that answer, no shipped board under rotation or reflection, unique names."""
    tasks = []
    for k in range(count * FRESH_TRIES):
        n = FRESH_SIZES[k % len(FRESH_SIZES)]
        tasks.append((n, seed * 1000003 + k * 7919 + n))
    with ProcessPoolExecutor(max_workers=max(1, os.cpu_count() or 1)) as ex:
        results = list(ex.map(_fresh_task, tasks, chunksize=1))
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    name_pool = [name for name in FRESH_NAMES if name not in shipped_names]
    if len(name_pool) < count:
        raise SystemExit("not enough unused fresh names: need %d, have %d" % (count, len(name_pool)))
    names = iter(name_pool)
    banned = set(shipped_keys)
    boards = []
    for res in results:
        if len(boards) == count:
            break
        if res is None:
            continue
        n, nums, marks = res
        key = canonical(n, nums)
        if key in banned:
            continue
        shades = [p for p in range(n * n) if marks[p]]
        if solve(n, nums, 2)[0] != 1 or not valid_answer(n, nums, marks):
            continue
        deduced = solved_by(n, nums, TECHS)
        if deduced is None or any((deduced[p] == 1) != (marks[p] == 1) for p in range(n * n)):
            continue
        banned.add(key)
        boards.append({"name": next(names), "size": n, "numbers": nums, "shades": shades})
        sys.stderr.write("fresh %3d %-18s %dx%d\n" % (len(boards), boards[-1]["name"], n, n))
    return boards


def fresh_main(argv):
    import json
    import time
    started = time.monotonic()
    seed = int(option(argv, "--fresh"))
    count = int(option(argv, "--count", str(FRESH_DEFAULT)))
    out = option(argv, "--out")
    shipped_keys, shipped_names = shipped_boards()
    boards = build_fresh(seed, count, shipped_keys, shipped_names)
    verified = 0
    shipped_duplicates = 0
    seen = set()
    for board in boards:
        n = board["size"]
        key = canonical(n, board["numbers"])
        if key in shipped_keys:
            shipped_duplicates += 1
            continue
        if key in seen:
            continue
        marks = [0] * (n * n)
        for p in board["shades"]:
            marks[p] = 1
        if solve(n, board["numbers"], 3)[0] != 1 or not valid_answer(n, board["numbers"], marks):
            continue
        seen.add(key)
        verified += 1
    if out is not None:
        Path(out).write_text(json.dumps(boards, ensure_ascii=False, indent=1))
    seconds = time.monotonic() - started
    print("FRESH hitori-grove seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (seed, len(boards), verified, shipped_duplicates, seconds))
    return 0 if len(boards) == verified == count and shipped_duplicates == 0 else 1


def option(argv, flag, default=None):
    if flag not in argv:
        return default
    index = argv.index(flag)
    if index + 1 >= len(argv):
        raise SystemExit("%s needs a value" % flag)
    return argv[index + 1]


def main():
    if "--fresh" in sys.argv:
        sys.exit(fresh_main(sys.argv))
    write = "--write" in sys.argv
    pool = build_pool()
    chosen = select_boards(pool)
    name_rng = random.Random(SEED)
    names = iter(pick_names(TOTAL_LEVELS, set(), name_rng))
    rows = []
    for n, cand in chosen:
        rows.append((next(names), cand["nums"], [p for p in range(n * n) if cand["marks"][p]], n))
    if len({r[0] for r in rows}) != len(rows):
        raise SystemExit("duplicate level names")
    for index, (name, nums, shades, n) in enumerate(rows, start=1):
        marks = [0] * (n * n)
        for p in shades:
            marks[p] = 1
        count, answer, _ = solve(n, nums, 3)
        if count != 1 or answer != marks or not valid_answer(n, nums, marks):
            raise SystemExit("level %d failed verification" % index)
        deduced = solved_by(n, nums, TECHS)
        if deduced is None or any((deduced[p] == 1) != (marks[p] == 1) for p in range(n * n)):
            raise SystemExit("level %d deduction disagrees with its answer" % index)
    arrivals, scores, ideas = check_plan([(r[3], r[1], r[2], r[0]) for r in rows])
    for b, idea in arrivals:
        sys.stderr.write("idea  board %3d  %-9s %s\n" % (b, idea, IDEA_NAMES[idea]))
    for b in BREATHERS:
        sys.stderr.write("breather %3d  effort %7d  next %7d\n" % (b, scores[b - 1], scores[b]))
    sizes = {}
    for _, _, _, n in rows:
        sizes[n] = sizes.get(n, 0) + 1
    minutes = sum(v * {4: 2, 5: 4, 6: 7, 7: 10}[k] for k, v in sizes.items())
    sys.stderr.write("levels %d; sizes %s; runway %d min; every level has exactly 1 answer\n" % (
        len(rows), ", ".join("%dx%d x%d" % (k, k, v) for k, v in sorted(sizes.items())), minutes))

    body = []
    for name, nums, shades, n in rows:
        body.append('\t{"name":"%s","numbers":%s,"shades":%s}' % (name, gd_list(nums), gd_list(shades)))
    text = "\n".join([
        'extends RefCounted',
        '## Hitori boards, 4x4 through 7x7, in ramp order. Each shade set',
        '## was proven to be the only answer by an exhaustive solver in',
        '## tools/levelgen/hitori-grove.py; tests recount every board.',
        'const COUNT: int = %d' % TOTAL_LEVELS,
        'const FIXTURES: Array = [',
        ",\n".join(body),
        ']',
        'static func make(index: int) -> Dictionary:',
        '    var data: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]',
        '    var size: int = int(round(sqrt(float(data["numbers"].size()))))',
        '    return {"name": data["name"], "size": size,',
        '        "numbers": data["numbers"].duplicate(true)}',
        'static func reference_shades(index: int) -> Array:',
        '    return FIXTURES[clampi(index, 0, COUNT - 1)]["shades"].duplicate()',
        '',
    ])
    if write:
        FACTORY.write_text(text)
        sys.stderr.write("wrote %s\n" % FACTORY)
    else:
        sys.stdout.write(text)


if __name__ == "__main__":
    main()
