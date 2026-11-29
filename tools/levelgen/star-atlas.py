#!/usr/bin/env python3
"""Star Atlas level generator and verifier (stdlib only, deterministic).

Rules (standard one-star Star Battle): an n x n grid split into n connected
regions of any size; place n stars so every row, column and region holds exactly
one and no two stars touch, even diagonally. Each shipped board has exactly one
solution.

Method (constructive repair, always makes progress):
  1. Plant a target solution S: one star per row and column, none touching.
  2. Seed one region at each star of S and grow all regions by random frontier
     growth until every cell is assigned.
  3. While the board has another solution T != S (never shrinking a region below
     2 cells, or 3 on 7x7 and 8x8, so no star is given away): pick a cell c that is a star
     of T but not of S, and move c into a neighbouring region R' (keeping c's old
     region connected). R' already holds T's star in that region, so T now has
     two stars in R' and is no longer a solution; S is untouched because c is not
     a star of S. Restart from step 1 if no legal move exists.
  4. Verify exactly one solution, reject duplicates under the 8 grid symmetries
     (with region relabelling).

Ideas (level plan, mirrored by scripts/level_plan.gd `ideas_in`): every board is
tagged with the shapes and sizes it uses. Board 1 uses only the core rule on the
5x5 board. Schedule (see schedule()):
  - each board adds at most one idea not seen on an earlier board;
  - a new idea arrives at least every MAX_GAP (12) boards, and the last one at or
    after board N - 12 (ideas keep arriving to the end);
  - the two boards after an idea's arrival use that idea again (test);
  - breathers at 9, 18, ..., 99 take the easiest eligible board of their size band;
  - other boards follow a difficulty ramp inside their size band.
Board 1 is the bare 5x5 board (no idea beyond its size). Generated boards score at least
as much as board 1, so it is among the three easiest; the two originals are the only
exception. Arrivals are fixed in INTRO_PLAN; schedule() fills in the rest.
Difficulty score: the number of search nodes the row-by-row solver visits on the
whole board (every legal star placement it tries, no early stop). It is a pure
function of the board, and tests/test_breathers.gd recomputes it in GDScript.

Usage (from the worktree root):
  python3 tools/levelgen/star-atlas.py --write   # rewrites the game's level_factory.gd
  python3 tools/levelgen/star-atlas.py           # prints it instead

Fresh boards (QA L8), never written into games/:
  python3 tools/levelgen/star-atlas.py --fresh SEED [--count N] [--out PATH]
  Makes N new boards (default 20), sizes 5, 6, 7, 8 in turn, with the same builder and
  checks as shipped boards, rejecting any board equal to a shipped one under symmetry.
  Prints one line: FRESH star-atlas seed=SEED made=N verified=N shipped_duplicates=0 seconds=T
  Exit 0 only when made == verified == N. --out writes the boards as JSON to PATH.
"""
from __future__ import annotations

import random
import re
import sys
import time
import json
from pathlib import Path

SEED = 20261129
FACTORY = Path(__file__).resolve().parents[2] / "games/star-atlas/scripts/level_factory.gd"

ORIGINALS = [
    {"title": "North Lights", "size": 5, "regions": [0, 0, 0, 4, 4, 0, 4, 4, 4, 3, 0, 3, 3, 3, 3, 1, 1, 1, 1, 2, 1, 2, 2, 2, 2], "stars": [0, 7, 14, 16, 23]},
    {"title": "Driftwood", "size": 5, "regions": [1, 1, 1, 3, 3, 1, 0, 0, 3, 2, 1, 0, 3, 3, 2, 0, 0, 4, 4, 2, 4, 4, 4, 2, 2], "stars": [0, 8, 11, 19, 22]},
]
# Boards per size band, in play order: 5x5 (the two originals are included), 6x6, 7x7, 8x8.
PLAN = [(5, 18), (6, 32), (7, 30), (8, 20)]
N = sum(count for _, count in PLAN)
# Candidate boards built per size before scheduling (originals not counted).
POOL = {5: 40000, 6: 800, 7: 400, 8: 300}
BAND = [n for n, count in PLAN for _ in range(count)]  # size of board k is BAND[k - 1]
BAND_START = {}
for _k, _n in enumerate(BAND, 1):
    BAND_START.setdefault(_n, _k)
BAND_LEN = dict(PLAN)
BREATHERS = tuple(range(9, N + 1, 9))  # 1-based: 9, 18, ..., 99
MAX_GAP = 12
# Idea arrivals (board -> idea). Board 1 is the core rule alone; sizes arrive at their band start.
INTRO_PLAN = {1: "size5", 2: "tiny", 10: "edge", 19: "size6", 29: "bar", 40: "l_shape",
              51: "size7", 60: "inland", 70: "large", 81: "size8", 90: "t_shape"}
MINUTES = {5: 3, 6: 5, 7: 7, 8: 9}  # estimated minutes per board (DESIGN.md content runway)

IDEA_NAMES = {
    "size5": "the 5x5 board, the core rule alone",
    "size6": "the 6x6 board",
    "size7": "the 7x7 board",
    "size8": "the 8x8 board",
    "tiny": "a region of two squares",
    "bar": "a straight region of three or more squares in one row or column",
    "l_shape": "an L-shaped region of three squares",
    "block": "a 2x2 square region",
    "t_shape": "a T-shaped region of four squares",
    "edge": "a region lying only along the outer border",
    "inland": "a region that does not touch the border",
    "large": "a region of at least twice the board's side in squares",
}

NAMES = [
    "Harbor Beacon", "Quiet Orbit", "Silver Reed", "Night Ferry", "Amber Drift", "Cedar Sky",
    "Still Water", "Morning Star", "Pale Comet", "Lantern Row", "Velvet Dusk", "Slow Tide",
    "Copper Moon", "Pine Ridge", "Salt Meadow", "Distant Bell", "Linen Cloud", "Owl Hollow",
    "Glass Harbor", "Rowan Light", "Shell Bay", "Winter Field", "Hazel Path", "Blue Hour",
    "Kite Hill", "Marsh Glow", "Garnet Arc", "Heron Point", "Ivy Gate", "Juniper Dawn",
    "Maple Crown", "Nettle Bank", "Opal Sound", "Plum Shadow", "Quill Lake", "Rain Lantern",
    "Sable Coast", "Thistle Rise", "Umber Vale", "Willow Sail", "Yarrow Glen", "Birch Echo",
    "Clover Mist", "Dune Spark", "Elder Watch", "Fern Halo", "Gull Rest", "Honey Drift",
    "Iris Cove", "Jasper Line", "Kelp Garden", "Lark Meadow", "Moss Compass", "Nectar Sky",
    "Oak Lantern", "Pebble Shore", "Reed Crossing", "Saffron Bay", "Tern Island",
    "Violet Pass", "Wren Orchard",
    "Juniper Ferry", "Harrow Bluff", "Mirror Cove", "Solace Field", "Thrush Light", "Opaline Hour",
    "Carrow Mere", "Elm Signal", "Lodestar Quay", "Pennant Hill", "Nightjar Ring", "Moth Harbor",
    "Ember Quarry", "Halcyon Reach", "Heather Bank", "Coral Lantern", "Alder Crest", "Foxglove Lane",
    "Crane Harbor", "Tidal Glass", "Frost Ember", "Sea Lantern", "Hollow Sky", "Dawn Ledger",
    "Moonwort Bay", "Sable Lamp", "Quartz Field", "Cobalt Reach", "Ash Meridian", "Wind Orchard",
    "Drift Anchor", "Lumen Shore", "Sparrow Bend", "Nimbus Gate", "Aurora Pier", "Cinder Lake",
    "Mistral Row", "Brook Lantern", "Starling Vale", "Tamarack Hill", "Vesper Path",
]


def neighbors(i: int, n: int) -> list[int]:
    r, c = divmod(i, n)
    out = []
    if r > 0:
        out.append(i - n)
    if r < n - 1:
        out.append(i + n)
    if c > 0:
        out.append(i - 1)
    if c < n - 1:
        out.append(i + 1)
    return out


def solve(regions: list[int], n: int, cap: int) -> tuple[list[list[int]], int]:
    """All solutions up to cap, plus the number of search nodes (effort)."""
    sols: list[list[int]] = []
    nodes = 0
    chosen: list[int] = []

    def search(row: int, cols: int, regs: int, prev: int) -> None:
        nonlocal nodes
        if len(sols) >= cap:
            return
        if row == n:
            sols.append(chosen.copy())
            return
        for c in range(n):
            if cols >> c & 1:
                continue
            if prev >= 0 and abs(prev - c) <= 1:
                continue
            reg = regions[row * n + c]
            if regs >> reg & 1:
                continue
            nodes += 1
            chosen.append(row * n + c)
            search(row + 1, cols | 1 << c, regs | 1 << reg, c)
            chosen.pop()
            if len(sols) >= cap:
                return

    search(0, 0, 0, -1)
    return sols, nodes


def plant(rng: random.Random, n: int) -> list[int]:
    while True:
        cols: list[int] = []
        ok = True
        for _ in range(n):
            options = [c for c in range(n) if c not in cols and (not cols or abs(cols[-1] - c) > 1)]
            if not options:
                ok = False
                break
            cols.append(rng.choice(options))
        if ok:
            return [r * n + c for r, c in enumerate(cols)]


def grow(rng: random.Random, n: int, seeds: list[int]) -> list[int]:
    regions = [-1] * (n * n)
    for rid, s in enumerate(seeds):
        regions[s] = rid
    left = n * n - n
    while left:
        cell = rng.randrange(n * n)
        if regions[cell] != -1:
            continue
        owners = [regions[x] for x in neighbors(cell, n) if regions[x] != -1]
        if owners:
            regions[cell] = rng.choice(owners)
            left -= 1
    return regions


def connected_without(regions: list[int], n: int, cell: int) -> bool:
    rid = regions[cell]
    members = [i for i in range(n * n) if regions[i] == rid and i != cell]
    if not members:
        return False
    seen = {members[0]}
    stack = [members[0]]
    while stack:
        x = stack.pop()
        for y in neighbors(x, n):
            if y != cell and regions[y] == rid and y not in seen:
                seen.add(y)
                stack.append(y)
    return len(seen) == len(members)


def min_region(n: int) -> int:
    """Smallest region allowed: a one-cell region would give its star away."""
    return 3 if n >= 7 else 2


def build_one(rng: random.Random, n: int) -> tuple[list[int], list[int], int] | None:
    target = plant(rng, n)
    tset = set(target)
    regions = grow(rng, n, target)
    if min(regions.count(r) for r in range(n)) < min_region(n):
        return None
    for _ in range(400):
        sols, _ = solve(regions, n, 2)
        others = [s for s in sols if set(s) != tset]
        if not others:
            sols, nodes = solve(regions, n, 2)
            if len(sols) == 1 and set(sols[0]) == tset:
                return regions, sorted(target), nodes
            return None
        alt = others[0]
        moves = []
        floor = min_region(n)
        for c in alt:
            if c in tset or not connected_without(regions, n, c):
                continue
            if regions.count(regions[c]) - 1 < floor:
                continue
            for nb in neighbors(c, n):
                if regions[nb] != regions[c]:
                    moves.append((c, regions[nb]))
        if not moves:
            return None
        c, new_region = rng.choice(moves)
        regions[c] = new_region
    return None


def transform(i: int, n: int, t: int) -> int:
    r, c = divmod(i, n)
    for _ in range(t % 4):
        r, c = c, n - 1 - r
    if t >= 4:
        c = n - 1 - c
    return r * n + c


def canonical(regions: list[int], n: int) -> tuple[int, ...]:
    best = None
    for t in range(8):
        moved = [0] * (n * n)
        for i in range(n * n):
            moved[transform(i, n, t)] = regions[i]
        mapping: dict[int, int] = {}
        key = tuple(mapping.setdefault(v, len(mapping)) for v in moved)
        if best is None or key < best:
            best = key
    return best


def relabel(regions: list[int], stars: list[int]) -> list[int]:
    """Number regions by the row of their star, so letters read top to bottom."""
    order = {regions[s]: k for k, s in enumerate(sorted(stars))}
    return [order[r] for r in regions]




def difficulty(level: dict) -> int:
    """Solver search nodes over the whole board (no early stop)."""
    return solve(level["regions"], level["size"], 10**9)[1]


def _degree(regions: list[int], n: int, i: int) -> int:
    """Orthogonal neighbours of cell i that share its region."""
    r, c = divmod(i, n)
    total = 0
    for rr, cc in ((r - 1, c), (r + 1, c), (r, c - 1), (r, c + 1)):
        if 0 <= rr < n and 0 <= cc < n and regions[rr * n + cc] == regions[i]:
            total += 1
    return total


def ideas(level: dict) -> frozenset[str]:
    """Idea tags a board uses, from its data alone (mirrors scripts/level_plan.gd)."""
    n = int(level["size"])
    regions = level["regions"]
    last = n - 1
    out = {f"size{n}"}
    for rid in range(n):
        cells = [i for i in range(n * n) if regions[i] == rid]
        size = len(cells)
        rows = {i // n for i in cells}
        cols = {i % n for i in cells}
        ring = [i // n in (0, last) or i % n in (0, last) for i in cells]
        if size == 2:
            out.add("tiny")
        if size >= 3 and (len(rows) == 1 or len(cols) == 1):
            out.add("bar")
        if size == 3 and len(rows) == 2 and len(cols) == 2:
            out.add("l_shape")
        if size == 4 and len(rows) == 2 and len(cols) == 2:
            out.add("block")
        if size == 4 and any(_degree(regions, n, i) == 3 for i in cells):
            out.add("t_shape")
        if all(ring):
            out.add("edge")
        if not any(ring):
            out.add("inland")
        if size >= 2 * n:
            out.add("large")
    return frozenset(out)


def build_pool(rng: random.Random, n: int, count: int, seen: set, extra: list[dict]) -> list[dict]:
    """Unique boards of one size, plus any fixed boards, ranked by difficulty within the size."""
    band = list(extra)
    for lv in extra:
        seen.add(canonical(lv["regions"], n))
    while len(band) < count + len(extra):
        built = build_one(rng, n)
        if built is None:
            continue
        regions, stars, _ = built
        key = canonical(regions, n)
        if key in seen:
            continue
        seen.add(key)
        level = {"size": n, "regions": relabel(regions, stars), "stars": sorted(stars)}
        band.append(level)
    for lv in band:
        lv.setdefault("score", difficulty(lv))
        lv.setdefault("tags", ideas(lv))
        lv.setdefault("must", False)
    return band


def rank_pool(band: list[dict]) -> list[dict]:
    """Sort a size band by difficulty and give each board its rank as `pct` (0 easiest, 1 hardest)."""
    band.sort(key=lambda lv: (lv["score"], lv["stars"]))
    for rank, lv in enumerate(band):
        lv["pct"] = rank / max(1, len(band) - 1)
    return band


def schedule(pools: dict, rng: random.Random) -> tuple[list[dict], list[tuple[int, str]]] | None:
    """Place boards 1..N. Returns (boards in play order, idea arrivals) or None if stuck.

    At an arrival board the candidate must add exactly the planned idea; every other board
    may use only ideas already seen. The two boards after an arrival must use that idea.
    Breathers take the easiest candidate of their band; other boards follow a ramp."""
    left = {n: list(pool) for n, pool in pools.items()}
    for n in left:
        rng.shuffle(left[n])
    first = min(pools[5], key=lambda lv: (len(lv["tags"]), lv["score"]))
    left[5].remove(first)
    placed = [first]
    seen = set(first["tags"])
    intros = [(1, INTRO_PLAN[1])]
    if seen != {INTRO_PLAN[1]}:
        return None
    need: dict[int, str] = {}
    for p in range(2, N + 1):
        n = BAND[p - 1]
        bpos = p - BAND_START[n]
        target = 0.0 if p in BREATHERS else 0.1 + 0.8 * bpos / (BAND_LEN[n] - 1)
        arrival = INTRO_PLAN.get(p)
        if arrival is not None and arrival in seen:
            return None
        req = need.get(p)
        cands = []
        for e in left[n]:
            new = e["tags"] - seen
            if arrival is None:
                if new:
                    continue
            elif new != {arrival}:
                continue
            if req is not None and req not in e["tags"]:
                continue
            cands.append(e)
        if n == 5 and p >= 15:
            urgent = [e for e in cands if e["must"]]
            cands = urgent or cands
        if not cands:
            return None
        pick = min(cands, key=lambda e: (abs(e["pct"] - target), e["score"]))
        left[n].remove(pick)
        placed.append(pick)
        if arrival is not None:
            seen.add(arrival)
            intros.append((p, arrival))
            for q in (p + 1, p + 2):
                if q <= N and BAND[q - 1] == n:
                    need[q] = arrival
    if any(e["must"] for e in left[5]):
        return None
    return placed, intros


def generate() -> tuple[list[dict], list[tuple[int, str]]]:
    rng = random.Random(SEED)
    seen: set = set()
    fixed = []
    for o in ORIGINALS:
        fixed.append({"size": 5, "regions": list(o["regions"]), "stars": sorted(o["stars"]),
                      "title": o["title"], "must": True})
    pools = {}
    for n, _ in PLAN:
        pools[n] = build_pool(rng, n, POOL[n], seen, fixed if n == 5 else [])
    # Board 1 is the bare 5x5 board (the only board with no idea beyond its size). It must
    # also be among the three easiest, so no generated board may score below it.
    first = min(pools[5], key=lambda lv: (len(lv["tags"]), lv["score"]))
    assert len(first["tags"]) == 1, "the bare 5x5 board is needed for board 1"
    floor = first["score"]
    for n in pools:
        pools[n] = rank_pool([lv for lv in pools[n] if lv["must"] or lv["score"] >= floor])
    for attempt in range(2000):
        result = schedule(pools, random.Random(SEED + attempt))
        if result is not None:
            break
    else:
        raise SystemExit("no schedule found; widen POOL or change INTRO_PLAN")
    placed, intros = result
    names = iter(NAMES)
    levels = []
    for lv in placed:
        if "title" not in lv:
            lv["title"] = next(names)
        levels.append({"size": lv["size"], "regions": lv["regions"], "stars": lv["stars"], "title": lv["title"]})
    print(f"schedule found on attempt {attempt + 1}", file=sys.stderr)
    return levels, intros


def breather_checks(levels: list[dict]) -> None:
    scored = [difficulty(lv) for lv in levels]
    assert scored[0] <= sorted(scored)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        before = scored[p - 5:p - 1]
        assert scored[p - 1] < sum(before) / 4 and scored[p - 1] < scored[p], f"no breather at {p}"


def plan_checks(levels: list[dict]) -> list[tuple[int, str]]:
    """Mirror of tests/test_level_plan.gd: returns the idea arrivals."""
    tagged = [ideas(lv) for lv in levels]
    assert len(tagged[0]) == min(len(t) for t in tagged), "board 1 must have the fewest ideas"
    seen: set = set()
    arrivals = []
    for k, tags in enumerate(tagged, 1):
        new = tags - seen
        assert len(new) <= 1, f"board {k} adds {len(new)} ideas"
        if new:
            arrivals.append((k, next(iter(new))))
        seen |= tags
    assert all(t in IDEA_NAMES for t in seen), "every idea needs a name"
    for (a, _), (b, _) in zip(arrivals, arrivals[1:]):
        assert b - a <= MAX_GAP, f"ideas {a} and {b} are more than {MAX_GAP} boards apart"
    assert arrivals[-1][0] >= N - MAX_GAP, "the last idea arrives too early"
    for k, tag in arrivals:
        for q in (k + 1, k + 2):
            if q <= N and BAND[q - 1] == BAND[k - 1]:
                assert tag in tagged[q - 1], f"idea {tag} from board {k} is not used again at board {q}"
    return arrivals


def verify(levels: list[dict]) -> list[tuple[int, str]]:
    titles = set()
    keys = set()
    assert len(levels) == N, f"expected {N} boards, got {len(levels)}"
    for k, lv in enumerate(levels, 1):
        n, regions = lv["size"], lv["regions"]
        assert BAND[k - 1] == n, f"board {k} is in the wrong size band"
        assert sorted(set(regions)) == list(range(n)), f"level {k} regions"
        for rid in range(n):
            cells = [i for i in range(n * n) if regions[i] == rid]
            seen = {cells[0]}
            stack = [cells[0]]
            while stack:
                x = stack.pop()
                for y in neighbors(x, n):
                    if regions[y] == rid and y not in seen:
                        seen.add(y)
                        stack.append(y)
            assert len(seen) == len(cells), f"level {k} region {rid} not connected"
        if lv["title"] not in {o["title"] for o in ORIGINALS}:  # originals predate the region-size floor
            assert min(regions.count(r) for r in range(n)) >= min_region(n), f"level {k} has a tiny region"
        sols, _ = solve(regions, n, 3)
        assert len(sols) == 1 and sorted(sols[0]) == sorted(lv["stars"]), f"level {k} not unique"
        assert lv["title"] not in titles, f"level {k} title repeats"
        titles.add(lv["title"])
        key = canonical(regions, n)
        assert key not in keys, f"level {k} repeats an earlier board under symmetry"
        keys.add(key)
    arrivals = plan_checks(levels)
    breather_checks(levels)
    print(f"verified {len(levels)} levels, each with exactly one solution", file=sys.stderr)
    return arrivals


def render(levels: list[dict]) -> str:
    rows = ",\n".join(
        '\t{"title":"%s","size":%d,"regions":%s,"stars":%s}'
        % (lv["title"], lv["size"], str(lv["regions"]).replace(" ", ""), str(sorted(lv["stars"])).replace(" ", ""))
        for lv in levels)
    return (
        "extends RefCounted\n"
        f"## {N} original one-star Star Battle boards, 5x5 to 8x8, each with exactly one\n"
        "## solution. Generated by tools/levelgen/star-atlas.py; do not edit by hand.\n\n"
        f"const COUNT: int = {len(levels)}\n\n"
        f"const LEVELS: Array = [\n{rows}\n]\n\n\n"
        "static func make(index: int) -> Dictionary:\n"
        "\tvar lv: Dictionary = LEVELS[clampi(index, 0, COUNT - 1)]\n"
        '\treturn {"size": int(lv["size"]), "name": str(lv["title"]), "regions": lv["regions"].duplicate()}\n\n\n'
        "static func reference_stars(index: int) -> Array:\n"
        '\tvar stars: Array = LEVELS[clampi(index, 0, COUNT - 1)]["stars"].duplicate()\n'
        "\tstars.sort()\n"
        "\treturn stars\n")


def shipped_levels() -> list[dict]:
    """Shipped boards, read (never written) from the game's level file."""
    text = FACTORY.read_text(encoding="utf-8")
    pattern = r'\{"title":"([^"]+)","size":(\d+),"regions":\[([0-9,]+)\],"stars":\[([0-9,]+)\]\}'
    return [{"title": t, "size": int(n), "regions": [int(v) for v in r.split(",")],
             "stars": [int(v) for v in st.split(",")]}
            for t, n, r, st in re.findall(pattern, text)]


# Titles for fresh boards only, given in order and skipping any shipped title.
FRESH_NAMES = [
    "Lunar Ferry", "Comet Harbor", "Starlit Causeway", "Meteor Garden", "Nebula Shore",
    "Orbit Lantern", "Zenith Field", "Polar Lantern", "Eclipse Hollow", "Azure Bell",
    "Quiet Lantern", "Atlas Meadow", "Lunar Quay", "Vesper Lamp", "Cassia Sky",
    "Tidewater Star", "Evening Ledger", "Pearl Comet", "Harbor Lamp", "Fallow Moon",
    "Gilded Sail", "Moonwake Bay", "Ferrous Dusk", "Brass Compass", "Sextant Bay",
    "Chart Room", "Northwind Pier", "Tallow Moon", "Sky Ledger", "Fjord Lantern",
    "Starboard Hour", "Sleeping Bell", "Glimmer Cove", "Whisper Reef", "Cairn Light",
    "Tern Lantern", "Harbor Atlas", "Dew Meridian", "Amber Orbit", "Ringwood Pass",
    "Hearth Star", "Ivory Lantern", "Pilot House", "Snowdrift Bay", "Starling Light",
    "Hollow Compass", "Lodge Meadow", "Carnelian Bay", "Mariner Rest", "Lamplit Shore",
    "Ocean Lantern", "Sable Meridian", "Driftglass Cove", "Cedar Compass", "Lighthouse Hill",
    "Ferry Meridian", "Wisteria Sky", "Opal Harbor", "Milkweed Dusk", "Starfield Quay",
    "Rowboat Light", "Evening Compass", "Heron Meridian", "Gilt Horizon", "Feather Bay",
    "Quarry Star",
]


def fresh_main(argv: list[str]) -> int:
    started = time.monotonic()
    seed = int(argv[argv.index("--fresh") + 1])
    count = int(argv[argv.index("--count") + 1]) if "--count" in argv else 20
    shipped = shipped_levels()
    shipped_keys = {canonical(lv["regions"], lv["size"]) for lv in shipped}
    shipped_titles = {lv["title"].lower() for lv in shipped} | {name.lower() for name in NAMES}
    lowered = [name.lower() for name in FRESH_NAMES]
    if len(set(lowered)) != len(lowered):
        print("FRESH_NAMES contains duplicates")
        return 1
    titles = [name for name in FRESH_NAMES if name.lower() not in shipped_titles]
    if len(titles) < count:
        print("FRESH star-atlas needs %d unused titles, has %d" % (count, len(titles)))
        return 1
    rng = random.Random(seed)
    sizes = [5, 6, 7, 8]
    seen = set(shipped_keys)
    boards = []
    for k in range(count):
        n = sizes[k % len(sizes)]
        for _ in range(2000):
            built = build_one(rng, n)
            if built is None:
                continue
            regions, stars, _ = built
            key = canonical(regions, n)
            if key in seen:
                continue
            seen.add(key)
            boards.append({"size": n, "regions": relabel(regions, stars), "stars": sorted(stars),
                           "title": titles[k]})
            break
    made = len(boards)
    verified = 0
    fresh_keys: set = set()
    fresh_titles: set = set()
    for lv in boards:
        n, regions = lv["size"], lv["regions"]
        ok = sorted(set(regions)) == list(range(n))
        for rid in range(n):
            cells = [i for i in range(n * n) if regions[i] == rid]
            ok = ok and len(cells) >= min_region(n)
            reached, stack = {cells[0]}, [cells[0]]
            while stack:
                x = stack.pop()
                for y in neighbors(x, n):
                    if regions[y] == rid and y not in reached:
                        reached.add(y)
                        stack.append(y)
            ok = ok and len(reached) == len(cells)
        sols, _ = solve(regions, n, 3)
        ok = ok and len(sols) == 1 and sorted(sols[0]) == sorted(lv["stars"])
        key = canonical(regions, n)
        ok = ok and key not in fresh_keys and key not in shipped_keys
        ok = ok and lv["title"].lower() not in fresh_titles and lv["title"].lower() not in shipped_titles
        fresh_keys.add(key)
        fresh_titles.add(lv["title"].lower())
        verified += 1 if ok else 0
    shipped_duplicates = sum(1 for lv in boards if canonical(lv["regions"], lv["size"]) in shipped_keys)
    if "--out" in argv:
        out_path = argv[argv.index("--out") + 1]
        with open(out_path, "w", encoding="utf-8") as handle:
            json.dump({"slug": "star-atlas", "seed": seed, "boards": boards}, handle, indent=1)
    print("FRESH star-atlas seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f" % (
        seed, made, verified, shipped_duplicates, time.monotonic() - started))
    return 0 if made == verified == count else 1


def main(argv: list[str]) -> int:
    if "--fresh" in argv:
        return fresh_main(argv)
    levels, _ = generate()
    arrivals = verify(levels)
    for k, tag in arrivals:
        print(f"  board {k:3d}  {tag:8s}  {IDEA_NAMES[tag]}", file=sys.stderr)
    print("  breathers:", ", ".join(str(p) for p in BREATHERS), file=sys.stderr)
    runway = sum(MINUTES[n] for n in BAND)
    print(f"  runway: {N} boards, {runway} minutes (estimate)", file=sys.stderr)
    text = render(levels)
    if "--write" in argv:
        FACTORY.write_text(text)
        print(f"wrote {FACTORY}", file=sys.stderr)
    else:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
