#!/usr/bin/env python3
"""Generate, schedule and verify the Nurikabe Bay boards (levels 1..120).

Stdlib only and deterministic: fixed seeds build a candidate pool of uniquely solved
boards per size (4x4, 5x5, 6x6); a fixed schedule then picks 120 of them in order, so
the same command always prints the same GDScript.

Board model (matches games/nurikabe-bay/scripts/rules.gd):
  * square grid of side n (4..6), cell p = row * n + col
  * a clue is a land cell with a number; every land component holds exactly one
    clue and has exactly that many cells
  * sea (non-land) cells form one orthogonally connected region
  * no 2x2 block is entirely sea
  * "solution" in the factory is a bit mask: bit p set means land

Ideas are solving techniques (games/nurikabe-bay/scripts/level_plan.gd mirrors
deduce() and ideas_of(); keep the two in step). deduce() applies sound rules until
nothing changes; a board is accepted only when those rules decide every square, which
proves the layout is the only solution. A board's technique ideas are the rules it
needs: remove one and deduce() no longer decides every square. Rules, all sound:
  core     the basic island rule: a finished island's open neighbours are sea; an
           unfinished island with exactly one open neighbour grows into it; an
           unfinished island whose open region has exactly its missing size is island;
           when every island is finished, every open square is sea
  between  an open square touching two numbered islands is sea
  pool     an open square that completes a 2x2 block of sea is island
  reach    an open square no numbered island can reach within its size is sea
  connect  an open square whose island would cut the sea apart is sea
Clue and size ideas: ones (a clue of 1), size5, size6 (board side), big (a clue of
BIG_CLUE or more), many (MANY_CLUES or more clues), dense (at least DENSE_PERCENT of
squares are island), line4 (an island of LINE_LENGTH or more squares in one straight row
or column).

Ideas arrive one at a time: board 1 uses core only, size5 and size6 arrive with the
first board of their band (FORCED), and a search places the free ideas so that each
new idea is used again on the next two boards where the pool allows (a preference), and
no idea waits more than MAX_GAP boards. The 4x4 band is taught first; 6x6 comes last, so
the difficulty bands stay ascending (4x4, 5x5, 6x6).

Breathers (BREATHERS, 1-based): a board with a lower solver effort than the mean of
up to four earlier boards in its band and than the board after it. The solver effort
is the search-node count of the exhaustive search (difficulty()), which tests/
test_breathers.gd recounts in GDScript.

Usage (from the worktree root):
  python3 tools/levelgen/nurikabe-bay.py            prints the GDScript factory
  python3 tools/levelgen/nurikabe-bay.py --write    writes games/nurikabe-bay/scripts/level_factory.gd
  python3 tools/levelgen/nurikabe-bay.py --fresh 20261201 --count 20   new boards only (L8)
The schedule, breather, runway and plan report go to stderr.
"""
import json
import os
import random
import re
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "nurikabe-bay" / "scripts" / "level_factory.gd"

SEED = 20261129
TOTAL_LEVELS = 100
MAX_GAP = 12
MIN_SIDE = 4
MAX_SIDE = 6
MAX_CLUES = 12
MAX_CLUE_NUMBER = 9
LINE_LENGTH = 4  # line4 idea: an island of this many squares or more in one straight line

# (side, boards), smallest first. Runway: 20 x 2 + 50 x 5 + 30 x 10 = 590 minutes.
BANDS = ((4, 27), (5, 36), (6, 37))
MINUTES = {4: 2, 5: 5, 6: 10}
# Breathers every 9 boards: 9, 18, ..., 117 (117 is the last board of the 6x6 band's
# 4 earlier neighbours' window, and N - 3).
# Every ninth board, one earlier when the ninth is the last board of its size band
# (a breather is compared with the same-band board after it).
_BAND_ENDS = {27, 63}
BREATHERS = tuple(p - 1 if p in _BAND_ENDS else p for p in range(9, TOTAL_LEVELS, 9))

TECHS = ("core", "between", "reach")
BIG_CLUE = 6
MANY_CLUES = 5
DENSE_PERCENT = 42
# Unique boards to collect per side, and the most seeds tried for each (a side that
# runs out of unique boards stops there instead of looping forever).
POOL_TARGET = {4: 200, 5: 1200, 6: 240}
POOL_TRIES = {4: 20000, 5: 40000, 6: 20000}

# Levels 1..6 of the first shipped round: original 4x4 boards, kept as pool candidates.
# "solution" is a bit mask: bit p set means land (island), clear means sea.
EXISTING = [
    ("Shell Cove", [[2, 3], [4, 2], [12, 1]], 5205),
    ("Moss Shore", [[0, 1], [5, 1], [7, 4], [13, 1]], 43177),
    ("Stone Island", [[1, 2], [3, 1], [8, 4]], 5899),
    ("Twilight Bay", [[0, 3], [8, 2], [14, 2]], 21767),
    ("Quiet Inlet", [[4, 2], [7, 1], [13, 2], [15, 1]], 45232),
    ("Last Shore", [[0, 3], [9, 1], [12, 1], [15, 2]], 39431),
]

# Islands per board, land share of all cells, and the largest single island.
ISLANDS = {4: (2, 3), 5: (3, 5), 6: (4, 6)}
LAND_SHARE = {4: (0.33, 0.45), 5: (0.34, 0.45), 6: (0.34, 0.44)}
MAX_ISLAND = {4: 6, 5: 7, 6: 8}

# Names in the game's tone (shores, bays, islands, inlets), checked for uniqueness.
NAMES = {
    4: [
        "Pebble Isle", "Gull Point", "Reed Shore", "Sandbar Pocket",
        "Little Harbor", "Driftwood Cove", "Kelp Bend", "Tidy Lagoon",
        "Gannet Point", "Mere Corner", "Kittiwake Bay", "Sunny Shallows",
        "Clam Hollow", "Quarry Pool", "Ember Spit", "Pilot Reach",
        "Rainy Lagoon", "Ash Harbor", "Snipe Bank", "Bluefin Cove",
        "Pebble Cove", "Minnow Pool", "Cockle Bay", "Shell Ledge",
        "Wader Point", "Skiff Cove", "Rope Landing", "Puffin Rock",
        "Tansy Inlet", "Low Tide Nook", "Oar Pocket", "Sprat Shoal",
        "Linnet Cove",
    ],
    5: [
        "Lantern Inlet", "Salt Meadow", "Heron Bank", "Calm Lagoon",
        "Willow Spit", "Copper Shore", "Ferry Bay", "Anchor Reach",
        "Sunken Dune", "Bell Harbor", "Ember Cove", "Stilt Village",
        "Otter Bend", "Harbor Bar", "Fog Inlet", "Tern Island",
        "Shallow Mere", "Boathouse Reach", "Seal Rock", "Barley Shore",
        "Fern Hollow Bay", "Pier Tangle", "Ripple Ledge", "Sea Lantern Cove",
        "Drift Point", "Maple Strand", "Lamp Isle", "Foam Bank",
        "Quay Corner", "Mussel Creek", "Sailcloth Bay", "Tiller Inlet",
        "Glass Shoal", "Starling Spit",
        "Lark Reach", "Mallow Bay", "Cairn Island", "Thistle Shore",
        "Driftglass Cove", "Halyard Quay", "Brook Mouth", "Juniper Bank",
        "Pelican Spit", "Ochre Lagoon", "Tallow Harbor", "Velvet Strand",
        "Gilded Inlet", "Hazel Shallows", "Marram Dune", "Saltire Pool",
        "Coral Lantern", "Plover Creek", "Heath Point", "Dory Cove",
        "Lichen Bay", "Mistral Reach", "Sedge Island", "Plank Harbor",
        "Ivy Landing", "Bramble Bend", "Otter Pool", "Cloud Shelf",
        "Sorrel Spit", "Tidewell Bay", "Anchor Lane", "Wicker Shore",
        "Cobalt Strand", "Oak Eddy", "Puffin Quay", "Thrush Mere",
        "Kestrel Bank", "Lantern Quay", "Muddy Inlet", "Copper Mere",
        "Starfish Lagoon", "Breakwater Bay", "Snowdrop Cove", "Wren Lagoon",
        "Fenland Point", "Tern Harbor", "Slate Shallows", "Gorse Bay",
        "Harbor Mouth", "Cinder Quay", "Pale Shingle", "Umber Lagoon",
        "Marlin Reach", "Crested Bay",
    ],
    6: [
        "Long Lagoon", "Pearl Shallows", "Fishers Quay", "Crane Island",
        "Mist Harbor", "Amber Strand", "Still Waters", "Morning Reef",
        "Gull Crossing", "Cedar Shore", "Lighthouse Bay", "Wren Point",
        "Blue Channel", "Oyster Bank", "Rowboat Bay", "Silver Spit",
        "Estuary Walk", "Frost Reach", "Lantern Rest", "Teal Harbor",
        "Copse Bay", "Juniper Quay", "Stormglass Cove", "Heron Walk",
        "Pewter Strand", "Mariner Bend", "Willowmere", "Brass Lagoon",
        "Sable Point", "Nautilus Bay", "Harrier Strand", "Kingfisher Quay",
        "Moonrise Lagoon", "Sandpiper Reach", "Saltmarsh Bay", "Lugger Harbor",
        "Whelk Point", "Garnet Shore", "Longboat Inlet", "Curlew Island",
        "Bracken Cove", "Tideline Walk",
    ],
}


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


# ---------------------------------------------------------------- deduction solver

class _Conflict(Exception):
    pass


def _set(st, p, v):
    """Set square p to v (1 sea, 2 land); a clash means the rules are broken."""
    if st[p] == 0:
        st[p] = v
    elif st[p] != v:
        raise _Conflict()


def _land_groups(n, st):
    total = n * n
    gid = [-1] * total
    groups = []
    for p in range(total):
        if st[p] != 2 or gid[p] != -1:
            continue
        cells = []
        stack = [p]
        gid[p] = len(groups)
        while stack:
            x = stack.pop()
            cells.append(x)
            for q in neighbors(x, n):
                if st[q] == 2 and gid[q] == -1:
                    gid[q] = len(groups)
                    stack.append(q)
        groups.append(cells)
    return groups, gid


def _rule_core(n, clues, st):
    """The basic island rule: finished islands, single exits, size completion, no 2x2 sea,
    and sea that stays connected (pool and connect are needed on most boards)."""
    _core_edges(n, clues, st)
    _rule_oneway(n, clues, st)
    _rule_fill(n, clues, st)
    _rule_pool(n, clues, st)
    _rule_connect(n, clues, st)


def _core_edges(n, clues, st):
    groups, _ = _land_groups(n, st)
    complete = len(groups) == len(clues)
    for cells in groups:
        hits = [c for c in cells if c in clues]
        if len(hits) != 1 or len(cells) != clues[hits[0]]:
            complete = False
            continue
        for c in cells:
            for q in neighbors(c, n):
                if st[q] == 0:
                    _set(st, q, 1)
    if complete:
        for p in range(n * n):
            if st[p] == 0:
                _set(st, p, 1)


def _rule_between(n, clues, st):
    _, gid = _land_groups(n, st)
    numbered = {gid[c] for c in clues}
    for q in range(n * n):
        if st[q] != 0:
            continue
        ids = {gid[x] for x in neighbors(q, n) if st[x] == 2 and gid[x] in numbered}
        if len(ids) >= 2:
            _set(st, q, 1)


def _rule_oneway(n, clues, st):
    groups, _ = _land_groups(n, st)
    for cells in groups:
        hits = [c for c in cells if c in clues]
        if len(hits) != 1 or len(cells) >= clues[hits[0]]:
            continue
        edge = {q for c in cells for q in neighbors(c, n) if st[q] == 0}
        if len(edge) == 1:
            _set(st, edge.pop(), 2)


def _rule_pool(n, clues, st):
    for r in range(n - 1):
        for c in range(n - 1):
            a = r * n + c
            block = [a, a + 1, a + n, a + n + 1]
            vals = [st[x] for x in block]
            if vals.count(1) == 3 and vals.count(0) == 1:
                _set(st, block[vals.index(0)], 2)


def _rule_reach(n, clues, st):
    reach = set()
    for cell, number in clues.items():
        seen = {cell}
        frontier = [cell]
        for _ in range(number - 1):
            nxt = []
            for x in frontier:
                for q in neighbors(x, n):
                    if q not in seen and st[q] != 1:
                        seen.add(q)
                        nxt.append(q)
            frontier = nxt
        reach |= seen
    for p in range(n * n):
        if st[p] == 0 and p not in reach:
            _set(st, p, 1)


def _rule_connect(n, clues, st):
    total = n * n
    sea = [p for p in range(total) if st[p] == 1]
    if not sea:
        return
    for c in range(total):
        if st[c] != 0:
            continue
        seen = {sea[0]}
        stack = [sea[0]]
        while stack:
            x = stack.pop()
            for q in neighbors(x, n):
                if q != c and st[q] != 2 and q not in seen:
                    seen.add(q)
                    stack.append(q)
        if any(p not in seen for p in sea):
            _set(st, c, 1)


def _rule_fill(n, clues, st):
    groups, _ = _land_groups(n, st)
    for cells in groups:
        hits = [c for c in cells if c in clues]
        if len(hits) != 1:
            continue
        need = clues[hits[0]] - len(cells)
        if need <= 0:
            continue
        seen = set()
        stack = []
        for c in cells:
            for q in neighbors(c, n):
                if st[q] == 0 and q not in seen:
                    seen.add(q)
                    stack.append(q)
        while stack:
            x = stack.pop()
            for q in neighbors(x, n):
                if st[q] == 0 and q not in seen:
                    seen.add(q)
                    stack.append(q)
        if len(seen) == need:
            for q in seen:
                _set(st, q, 2)


RULE_FUNCTIONS = {
    "core": _rule_core,
    "between": _rule_between,
    "reach": _rule_reach,
}


def deduce(n, clues, techs):
    """Fixed point of the sound rules in `techs`: states 1 sea, 2 land. None unless every
    square is decided (no contradiction, no square left open)."""
    st = [0] * (n * n)
    for p in clues:
        st[p] = 2
    try:
        while True:
            before = list(st)
            for tech in TECHS:
                if tech in techs:
                    RULE_FUNCTIONS[tech](n, clues, st)
            if st == before:
                break
    except _Conflict:
        return None
    if 0 in st:
        return None
    return st


def ideas_of(n, clues):
    """Idea tags of a board, as a set; None when the rules do not decide the board."""
    full = deduce(n, clues, TECHS)
    if full is None:
        return None
    tags = set()
    for tech in TECHS:
        rest = [x for x in TECHS if x != tech]
        if deduce(n, clues, rest) is None:
            tags.add(tech)
    if n >= 5:
        tags.add("size%d" % n)
    if min(clues.values()) == 1:
        tags.add("ones")
    if max(clues.values()) >= BIG_CLUE:
        tags.add("big")
    if len(clues) >= MANY_CLUES:
        tags.add("many")
    land = sum(1 for v in full if v == 2)
    if land * 100 >= DENSE_PERCENT * n * n:
        tags.add("dense")
    if any(len(island) >= LINE_LENGTH and in_line(n, island) for island in land_islands(n, full)):
        tags.add("line%d" % LINE_LENGTH)
    return tags


def land_islands(n, st):
    """Connected land squares of a decided board, each island a list of cells."""
    seen = set()
    out = []
    for p in range(n * n):
        if st[p] != 2 or p in seen:
            continue
        island = []
        stack = [p]
        seen.add(p)
        while stack:
            x = stack.pop()
            island.append(x)
            for q in neighbors(x, n):
                if st[q] == 2 and q not in seen:
                    seen.add(q)
                    stack.append(q)
        out.append(island)
    return out


def in_line(n, island):
    """True when every square of the island is in one row or one column."""
    return len({p // n for p in island}) == 1 or len({p % n for p in island}) == 1


# ---------------------------------------------------------------- board checks

def flood(val, n, start, ok):
    """Cells reachable from start through orthogonal steps onto values in ok."""
    seen = {start}
    stack = [start]
    while stack:
        p = stack.pop()
        for q in neighbors(p, n):
            if q not in seen and val[q] in ok:
                seen.add(q)
                stack.append(q)
    return seen


def has_sea_block(val, n):
    for r in range(n - 1):
        for c in range(n - 1):
            a = r * n + c
            if val[a] == val[a + 1] == val[a + n] == val[a + n + 1] == 1:
                return True
    return False


def sea_connected(val, n):
    sea = [p for p in range(n * n) if val[p] == 1]
    return bool(sea) and len(flood(val, n, sea[0], (1,))) == len(sea)


def valid_solution(n, clues, land):
    """Independent check of one land layout against the full rules."""
    val = [2 if land[p] else 1 for p in range(n * n)]
    if any(not land[p] for p in clues):
        return False
    if has_sea_block(val, n) or not sea_connected(val, n):
        return False
    seen = set()
    for p in range(n * n):
        if val[p] != 2 or p in seen:
            continue
        island = flood(val, n, p, (2,))
        seen |= island
        hits = [q for q in island if q in clues]
        if len(hits) != 1 or len(island) != clues[hits[0]]:
            return False
    return True


def count_solutions(n, clues, limit=2):
    """Exhaustive count of solutions, stopping once `limit` are found.

    val: 0 undecided, 1 sea, 2 land. Returns (solutions, search_nodes); each
    solution is a list of 1/2 entries in the same encoding as rules.gd.
    """
    total = n * n
    area = sum(clues.values())
    sea_total = total - area
    val = [0] * total
    for p in clues:
        val[p] = 2
    found = []
    nodes = [0]

    def consistent(i, value, sea_count):
        if value == 1:
            r, c = divmod(i, n)
            for r0 in (r - 1, r):
                for c0 in (c - 1, c):
                    if 0 <= r0 < n - 1 and 0 <= c0 < n - 1:
                        a = r0 * n + c0
                        if val[a] == val[a + 1] == val[a + n] == val[a + n + 1] == 1:
                            return False
            reach = flood(val, n, i, (0, 1))
            if sum(1 for q in reach if val[q] == 1) != sea_count:
                return False
            for clue_cell, number in clues.items():
                if len(flood(val, n, clue_cell, (0, 2))) < number:
                    return False
            return True
        comp = flood(val, n, i, (2,))
        hits = [q for q in comp if q in clues]
        if len(hits) > 1:
            return False
        closed = all(val[q] != 0 for cell in comp for q in neighbors(cell, n))
        if hits:
            number = clues[hits[0]]
            if len(comp) > number:
                return False
            if closed and len(comp) != number:
                return False
        elif closed:
            return False
        return True

    def search(start, sea_count, land_count):
        nodes[0] += 1
        if len(found) >= limit:
            return
        i = start
        while i < total and val[i] != 0:
            i += 1
        if i == total:
            if valid_solution(n, clues, [v == 2 for v in val]):
                found.append(val[:])
            return
        for value in (2, 1):
            if value == 2 and land_count + 1 > area:
                continue
            if value == 1 and sea_count + 1 > sea_total:
                continue
            val[i] = value
            sea_next = sea_count + (1 if value == 1 else 0)
            land_next = land_count + (1 if value == 2 else 0)
            if consistent(i, value, sea_next):
                search(i + 1, sea_next, land_next)
            val[i] = 0
            if len(found) >= limit:
                return

    search(0, 0, len(clues))
    return found, nodes[0]


def can_take(owner, n, p, i):
    return owner[p] == -1 and all(owner[q] in (-1, i) for q in neighbors(p, n))


def random_layout(n, rng):
    """Random island layout: one island per clue, islands never share an edge."""
    total = n * n
    k_lo, k_hi = ISLANDS[n]
    k = rng.randint(k_lo, k_hi)
    f_lo, f_hi = LAND_SHARE[n]
    area = round(total * rng.uniform(f_lo, f_hi))
    sizes = None
    for _ in range(200):
        cuts = sorted(rng.sample(range(1, area), k - 1))
        parts = [b - a for a, b in zip([0] + cuts, cuts + [area])]
        if min(parts) >= 1 and max(parts) <= MAX_ISLAND[n]:
            sizes = parts
            break
    if sizes is None:
        return None
    for _ in range(60):
        owner = [-1] * total
        seeded = True
        for i in range(k):
            cands = [p for p in range(total) if can_take(owner, n, p, i)]
            if not cands:
                seeded = False
                break
            owner[rng.choice(cands)] = i
        if not seeded:
            continue
        counts = [1] * k
        stuck = False
        while sum(counts) < area:
            open_islands = [i for i in range(k) if counts[i] < sizes[i]]
            i = rng.choice(open_islands)
            cands = sorted({
                q
                for p in range(total) if owner[p] == i
                for q in neighbors(p, n) if can_take(owner, n, q, i)
            })
            if not cands:
                stuck = True
                break
            owner[rng.choice(cands)] = i
            counts[i] += 1
        if stuck:
            continue
        val = [2 if o != -1 else 1 for o in owner]
        if has_sea_block(val, n) or not sea_connected(val, n):
            continue
        return owner, sizes
    return None


def build_candidate(n, seed):
    """A random layout with one clue per island, kept when the rules alone decide it.
    Returns (clues, truth) or None."""
    rng = random.Random(seed)
    total = n * n
    for _ in range(4000):
        layout = random_layout(n, rng)
        if layout is None:
            continue
        owner, sizes = layout
        truth = [2 if o != -1 else 1 for o in owner]
        for _ in range(3):
            clues = {}
            for i, size in enumerate(sizes):
                cells = [p for p in range(total) if owner[p] == i]
                clues[rng.choice(cells)] = size
            if deduce(n, clues, TECHS) == truth:
                return clues, truth
    return None


def canonical(n, clues):
    """Smallest clue layout over the 8 square symmetries (rotations, reflections)."""
    best = None
    for transform in range(8):
        pairs = []
        for p, value in clues.items():
            r, c = divmod(p, n)
            if transform & 4:
                r, c = c, r
            if transform & 1:
                c = n - 1 - c
            if transform & 2:
                r = n - 1 - r
            pairs.append((r * n + c, value))
        key = tuple(sorted(pairs))
        if best is None or key < best:
            best = key
    return (n, best)


def mask_of(land):
    return sum(1 << p for p, is_land in enumerate(land) if is_land)


def difficulty(n, clues):
    """Solver effort: search nodes of the full exhaustive search (no early stop)."""
    return count_solutions(n, clues, sys.maxsize)[1]


# ---------------------------------------------------------------- candidate pool

def make_candidate(n, clues, truth, name=None):
    tags = ideas_of(n, clues)
    if not tags:
        return None
    return {"side": n, "clues": clues, "truth": truth, "name": name,
            "tags": frozenset(tags), "nodes": difficulty(n, clues),
            "key": canonical(n, clues)}


def candidate_worker(task):
    n, seed = task
    found = build_candidate(n, seed)
    if found is None:
        return None
    clues, truth = found
    return make_candidate(n, clues, truth)


def existing_candidates():
    out = []
    for name, clue_list, mask in EXISTING:
        n = 4
        clues = {p: v for p, v in clue_list}
        land = [bool((mask >> p) & 1) for p in range(n * n)]
        truth = [2 if b else 1 for b in land]
        found, _ = count_solutions(n, clues, 2)
        if len(found) != 1 or found[0] != truth or not valid_solution(n, clues, land):
            raise SystemExit("existing board %r is not uniquely solved by its mask" % name)
        cand = make_candidate(n, clues, truth, name)
        if cand is not None:
            out.append(cand)
    return out


def build_pool(n, target, known, tries=None, seed=SEED):
    """Unique boards of side n with at least one idea, in seed order (deterministic).
    Stops at `target` boards or after POOL_TRIES[n] seeds (or `tries`), whichever comes first."""
    out = []
    keys = set(known)
    index = 0
    limit = POOL_TRIES[n] if tries is None else tries
    with ProcessPoolExecutor(max_workers=os.cpu_count()) as executor:
        while len(out) < target and index < limit:
            tasks = [(n, seed + n * 1000003 + (index + k) * 7919) for k in range(256)]
            index += 256
            for cand in executor.map(candidate_worker, tasks):
                if cand is None or cand["key"] in keys:
                    continue
                keys.add(cand["key"])
                out.append(cand)
                if len(out) >= target:
                    break
    sys.stderr.write("side %d: %d seeds tried\n" % (n, index))
    return out


# ---------------------------------------------------------------- schedule

def band_slots():
    """(side, first board, count) for each size band, in board order."""
    out = []
    start = 1
    for side, count in BANDS:
        out.append((side, start, count))
        start += count
    if start - 1 != TOTAL_LEVELS:
        raise SystemExit("bands must add up to %d boards" % TOTAL_LEVELS)
    return out


def band_of(slot):
    for side, start, count in band_slots():
        if start <= slot < start + count:
            return side, start, count
    raise SystemExit("no band for board %d" % slot)


def target_for(slot):
    """Target solver-effort percentile within the size's pool: a gentle rise across the
    band, and a dip at each breather."""
    _, start, count = band_of(slot)
    if slot == 1:
        return 0.0
    base = 0.1 + 0.8 * (slot - start) / max(1, count - 1)
    if slot in BREATHERS:
        return max(0.0, base - 0.3)
    return base


# A fixed idea schedule: one new idea every 12 boards (board 4, then 16, 28, ... 88), so
# ideas keep arriving to the end. A size idea opens its band; "many" (five or more
# islands) follows the 5x5 bay because most 5x5 and 6x6 boards have it.
FORCED = {1: "core", 2: "ones", 11: "reach", 23: "line4", 28: "size5", 40: "many",
          52: "between", 64: "size6", 76: "dense", 88: "big"}
# Ideas the search may place anywhere (none: the schedule above is complete).
FREE_IDEAS = ()
MIN_GAP = 3
MIN_SPACING = 8
SEARCH_BUDGET = 40000


def pick_board(ranked, side, slot, allowed, need, used, floor=None):
    """The unused board of this side whose ideas fit `allowed`, nearest the slot's target.
    With `floor`, boards below that solver effort are not allowed (board 1 rule)."""
    pool = ranked[side]
    target = target_for(slot)
    best = None
    for rank, cand in enumerate(pool):
        if cand["key"] in used or not cand["tags"] <= allowed or not need <= cand["tags"]:
            continue
        if floor is not None and cand["nodes"] < floor:
            continue
        pct = rank / max(1, len(pool) - 1)
        score = (abs(pct - target), cand["nodes"], cand["key"])
        if best is None or score < best[0]:
            best = (score, cand)
    return best[1] if best else None


def schedule(pools):
    """Depth-first search over where the free ideas arrive; boards are filled greedily.
    Forced arrivals sit at FORCED slots, each free idea arrives at most once, and no idea
    arrives later than MAX_GAP boards after the previous one."""
    ranked = {side: sorted(boards, key=lambda c: (c["nodes"], c["key"]))
              for side, boards in pools.items()}
    budget = [SEARCH_BUDGET]
    # Common ideas first (on most boards of a size, e.g. many on 5x5 and 6x6): they must be
    # in hand before the bigger bands start, so the search tries them first.
    frequency = {idea: sum(1 for boards in pools.values() for b in boards if idea in b["tags"])
                 for idea in FREE_IDEAS}

    def dfs(slot, used, seen, last, last_tag, remaining, chosen):
        budget[0] -= 1
        if budget[0] < 0:
            return None
        # Board 1 must stay among the three easiest: at most two boards below its effort.
        low_floor = None
        if chosen and sum(1 for c in chosen if c["nodes"] < chosen[0]["nodes"]) >= 2:
            low_floor = chosen[0]["nodes"]
        if slot > TOTAL_LEVELS:
            return chosen if not remaining else None
        side, _, _ = band_of(slot)
        gap = slot - last
        # After the last idea has arrived, no more arrivals are owed.
        if gap > MAX_GAP and remaining:
            return None
        if slot in FORCED:
            options = [("arrive", FORCED[slot])]
        else:
            free_left = sorted((idea for idea in remaining if idea not in FORCED.values()),
                               key=lambda idea: (-frequency.get(idea, 0), idea))
            first_free = len(free_left) == len(FREE_IDEAS)
            floor = MIN_GAP if first_free else MIN_SPACING
            arrivals = [("arrive", idea) for idea in free_left]
            if gap >= MAX_GAP and remaining:
                if not arrivals:
                    return None
                options = arrivals
            elif gap >= 9:
                options = arrivals + [("plain", None)]
            else:
                options = [("plain", None)] + arrivals
            options = [o for o in options if o[0] == "plain" or gap >= floor]
        for kind, idea in options:
            if kind == "arrive":
                allowed = seen | {idea}
                need = {idea}
                next_last, next_tag = slot, idea
                next_remaining = remaining - {idea}
            else:
                allowed = set(seen)
                need = set()
                next_last, next_tag = last, last_tag
                next_remaining = remaining
            cand = pick_board(ranked, side, slot, allowed, need, used, low_floor)
            if cand is None:
                continue
            found = dfs(slot + 1, used | {cand["key"]}, seen | cand["tags"],
                        next_last, next_tag, next_remaining, chosen + [cand])
            if found is not None:
                return found
        return None

    remaining = frozenset(FREE_IDEAS) | frozenset(
        tag for slot, tag in FORCED.items() if slot != 1)
    chosen = dfs(1, frozenset(), frozenset(), 0, None, remaining, [])
    if chosen is None:
        raise SystemExit("no schedule found within %d search steps" % SEARCH_BUDGET)
    return chosen


def assign_names(chosen, pools):
    taken = {c["name"] for c in pools[4] if c["name"]}
    taken |= {c["name"] for c in chosen if c["name"]}
    for side in NAMES:
        free = [name for name in NAMES[side] if name not in taken]
        for cand in chosen:
            if cand["side"] == side and not cand["name"]:
                if not free:
                    raise SystemExit("not enough %dx%d names" % (side, side))
                cand["name"] = free.pop(0)
                taken.add(cand["name"])
    names = [c["name"] for c in chosen]
    if len(set(names)) != len(names):
        raise SystemExit("duplicate level names")


def check_plan(chosen):
    """The level-plan checks of tests/test_level_plan.gd, on the generator's data."""
    tags_by = [set(c["tags"]) for c in chosen]
    fewest = min(len(t) for t in tags_by)
    if len(tags_by[0]) != fewest or tags_by[0] != {"core"}:
        raise SystemExit("board 1 must use only the core idea")
    seen = set()
    arrivals = []
    for number, tags in enumerate(tags_by, start=1):
        new = tags - seen
        if len(new) > 1:
            raise SystemExit("board %d adds %d ideas" % (number, len(new)))
        if new:
            arrivals.append((number, new.pop()))
        seen |= tags
    arrived = dict(arrivals)
    for slot, tag in FORCED.items():
        if arrived.get(slot) != tag:
            raise SystemExit("board %d should bring %s" % (slot, tag))
    if len(arrivals) != len(FREE_IDEAS) + len(FORCED):
        raise SystemExit("expected %d idea arrivals, got %d" % (len(FREE_IDEAS) + len(FORCED), len(arrivals)))
    numbers = [a for a, _ in arrivals]
    for prev, nxt in zip(numbers, numbers[1:]):
        if nxt - prev > MAX_GAP:
            raise SystemExit("idea gap %d -> %d is over %d" % (prev, nxt, MAX_GAP))
    if numbers[-1] < TOTAL_LEVELS - MAX_GAP:
        raise SystemExit("last idea arrives before board %d" % (TOTAL_LEVELS - MAX_GAP))
    reused = sum(1 for arrival, tag in arrivals
                 if all(tag in tags_by[later - 1] for later in (arrival + 1, arrival + 2)
                        if later <= TOTAL_LEVELS))
    sys.stderr.write("preference: %d of %d ideas are used again on the next two boards\n"
                     % (reused, len(arrivals)))
    listed = ", ".join("%d:%s" % (a, t) for a, t in arrivals)
    sys.stderr.write("idea schedule (board:idea): %s\n" % listed)
    return arrivals


def check_breathers(chosen):
    """Board 1 is among the 3 easiest. Each breather scores below the mean of the up to
    four same-band boards before it and below the board after it."""
    scores = [c["nodes"] for c in chosen]
    if scores[0] > sorted(scores)[2]:
        raise SystemExit("board 1 must be among the 3 easiest (score %d)" % scores[0])
    spans = band_slots()
    for p in BREATHERS:
        b = p - 1
        start, end = next((s, s + c) for _, s, c in spans if s <= p <= s + c - 1)
        if b + 1 >= end:
            raise SystemExit("breather %d needs a same-band board after it" % p)
        before = scores[max(start - 1, b - 4):b]
        if not before or scores[b] * len(before) >= sum(before):
            raise SystemExit("breather %d is not below the mean of earlier boards" % p)
        if scores[b] >= scores[b + 1]:
            raise SystemExit("breather %d is not below board %d" % (p, p + 1))
    return scores


# ------------------------------------------------------------ ramp order (L4)

RAMP_RATIO = 1.25
REORDER_STEPS = 300_000


def ramp_spike_count(scores):
    """Boards that are spikes: score > max(1.25 * next, next + 1), next = max of the five
    after. Same rule as tests/test_breathers.gd."""
    spikes = 0
    for i in range(len(scores) - 5):
        nxt = max(scores[i + 1:i + 6])
        if scores[i] > max(RAMP_RATIO * float(nxt), float(nxt + 1)):
            spikes += 1
    return spikes


def breather_fails(scores):
    """Breather positions (1-based) that fail check_breathers' rule."""
    spans = band_slots()
    bad = 0
    for p in BREATHERS:
        b = p - 1
        start, end = next((s, s + c) for _, s, c in spans if s <= p <= s + c - 1)
        if b + 1 >= end:
            bad += 1
            continue
        before = scores[max(start - 1, b - 4):b]
        if not before or scores[b] * len(before) >= sum(before) or scores[b] >= scores[b + 1]:
            bad += 1
    return bad


def ramp_cost(scores):
    first = 1 if scores[0] > sorted(scores)[2] else 0
    return 10 * (ramp_spike_count(scores) + breather_fails(scores) + first)


def arrival_of(chosen):
    """1-based board index where each idea first appears, in the given order."""
    arrival = {}
    for number, cand in enumerate(chosen, start=1):
        for tag in cand["tags"]:
            arrival.setdefault(tag, number)
    return arrival


def anneal(chosen):
    """Reorder boards inside each size band; boards keep their content and names.

    FORCED slots keep their intro board. A board may only move to a slot where all its
    ideas have arrived (FORCED arrivals). Seeded annealing swaps two free slots of one band
    until no spike, every breather holds and board 1 stays among the three easiest.
    """
    count = len(chosen)
    arrival = arrival_of(chosen)
    pinned = set(arrival.values())
    sizes = [c["side"] for c in chosen]
    scores_by = [c["nodes"] for c in chosen]
    rng = random.Random(SEED)
    bands = {}
    for k in range(1, count + 1):
        if k not in pinned:
            bands.setdefault(sizes[k - 1], []).append(k)
    movable = [slots for slots in bands.values() if len(slots) > 1]

    def allowed(item, slot):
        return all(t in arrival and arrival[t] <= slot for t in item["tags"])

    perm = list(range(count))

    def scores_of(p):
        return [scores_by[p[k]] for k in range(count)]

    cur = ramp_cost(scores_of(perm))
    temp = 5.0
    step = 0
    for step in range(REORDER_STEPS):
        if cur == 0:
            break
        slots = rng.choice(movable)
        a, b = rng.sample(slots, 2)
        ia, ib = a - 1, b - 1
        if not (allowed(chosen[perm[ia]], b) and allowed(chosen[perm[ib]], a)):
            continue
        perm[ia], perm[ib] = perm[ib], perm[ia]
        new = ramp_cost(scores_of(perm))
        if new <= cur or rng.random() < pow(2.718281828, -(new - cur) / temp):
            cur = new
        else:
            perm[ia], perm[ib] = perm[ib], perm[ia]
        temp = max(0.1, temp * 0.99997)
    sys.stderr.write("reorder: cost %d after %d steps\n" % (cur, step + 1))
    return cur, [chosen[perm[k]] for k in range(count)]


def reorder_chosen(chosen):
    cur, arranged = anneal(chosen)
    if cur != 0:
        raise SystemExit("could not order boards: ramp or breather cost %d" % cur)
    return arranged


def min_next_for(score):
    """Smallest next-five maximum that keeps a board of `score` from being a spike."""
    n = 0
    while max(RAMP_RATIO * float(n), float(n + 1)) < score:
        n += 1
    return n


ORDER_ROUNDS = 12


def hard_board_after(chosen, spare, spike):
    """Cover the spike at 1-based board `spike`: put a board hard enough for it (score at
    least min_next_for) into one of the five boards after it. The donor comes from `spare`,
    the unused part of the pools, has the same size as its slot, and uses only ideas that
    have arrived before that slot. Pinned slots (idea arrivals) and breathers are skipped.
    The displaced board moves to `spare` and gives its name to the donor."""
    need = min_next_for(chosen[spike - 1]["nodes"])
    arrival = arrival_of(chosen)
    pinned = set(arrival.values())
    best = None
    for k in range(spike + 1, min(spike + 5, len(chosen)) + 1):
        if k in pinned or k in BREATHERS:
            continue
        side = band_of(k)[0]
        arrived = {tag for tag, first in arrival.items() if first < k}
        for index, donor in enumerate(spare):
            if donor["side"] != side or donor["nodes"] < need or not donor["tags"] <= arrived:
                continue
            cand = (donor["nodes"], k, index)
            if best is None or cand < best:
                best = cand
    if best is None:
        return False
    score, k, index = best
    donor = spare.pop(index)
    old = chosen[k - 1]
    donor["name"] = old["name"]
    old["name"] = ""
    chosen[k - 1] = donor
    spare.append(old)
    sys.stderr.write("hard board: slot %d gets a score %d board (need %d) to cover the spike at %d\n"
                     % (k, score, need, spike))
    return True


def order_boards(chosen, spare):
    """Anneal the order; while a ramp spike remains, bring a hard spare board into the five
    slots after it and anneal again (the breathers and board 1 are checked by anneal)."""
    for _ in range(ORDER_ROUNDS):
        cur, arranged = anneal(chosen)
        if cur == 0:
            return arranged
        scores = [c["nodes"] for c in arranged]
        spikes = [i + 1 for i in range(len(scores) - 5)
                  if scores[i] > max(RAMP_RATIO * float(max(scores[i + 1:i + 6])), float(max(scores[i + 1:i + 6]) + 1))]
        sys.stderr.write("order round: cost %d, spikes at %s\n" % (cur, spikes))
        if not spikes or not hard_board_after(arranged, spare, spikes[0]):
            raise SystemExit("could not order boards: cost %d, spikes %s" % (cur, spikes))
        chosen = arranged
    raise SystemExit("could not order boards within %d rounds" % ORDER_ROUNDS)


def verify(chosen):
    for number, cand in enumerate(chosen, start=1):
        n = cand["side"]
        clues = cand["clues"]
        truth = cand["truth"]
        land = [v == 2 for v in truth]
        found, _ = count_solutions(n, clues, 3)
        if len(found) != 1 or found[0] != truth or not valid_solution(n, clues, land):
            raise SystemExit("board %d failed verification" % number)


# ---------------------------------------------------------------- output

def fixture_lines(chosen):
    body = []
    for cand in chosen:
        clue_text = "[" + ",".join("[%d,%d]" % (p, v) for p, v in sorted(cand["clues"].items())) + "]"
        body.append('\t{"name":"%s","size":%d,"clues":%s,"solution":%d}' % (
            cand["name"], cand["side"], clue_text, mask_of([v == 2 for v in cand["truth"]])))
    return body


def factory_text(chosen):
    return "\n".join([
        "extends RefCounted",
        "## Nurikabe Bay boards, 4x4 through 6x6, in idea order. Each board's solution was",
        "## proven the only one by the deduction rules in tools/levelgen/nurikabe-bay.py;",
        "## tests re-check every board.",
        "const COUNT: int = %d" % TOTAL_LEVELS,
        "const FIXTURES: Array = [",
        ",\n".join(fixture_lines(chosen)),
        "]",
        "static func make(index: int) -> Dictionary:",
        "    var source: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]",
        '    return {"name": source["name"], "size": int(source.get("size", 4)),',
        '        "clues": source["clues"].duplicate(true)}',
        "static func reference_solution(index: int) -> Array:",
        "    var source: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]",
        '    var side: int = int(source.get("size", 4))',
        '    var mask: int = int(source["solution"])',
        "    var result: Array = []",
        "    for id in range(side * side):",
        "        result.append(2 if (mask & (1 << id)) != 0 else 1)",
        "    return result",
        "",
    ])


def main():
    started = time.time()
    pools = {}
    for side in (4, 5, 6):
        known = []
        if side == 4:
            known = existing_candidates()
        boards = build_pool(side, POOL_TARGET[side], [c["key"] for c in known])
        pools[side] = known + boards
        sys.stderr.write("pool %dx%d: %d boards with ideas; %.1f s\n" % (
            side, side, len(pools[side]), time.time() - started))
    chosen = schedule(pools)
    assign_names(chosen, pools)
    chosen_ids = {id(c) for c in chosen}
    spare = [c for side in pools for c in pools[side] if id(c) not in chosen_ids]
    chosen = order_boards(chosen, spare)
    verify(chosen)
    if len({canonical(c["side"], c["clues"]) for c in chosen}) != TOTAL_LEVELS:
        raise SystemExit("two boards are the same under the symmetries")
    check_plan(chosen)
    scores = check_breathers(chosen)
    for number, (cand, score) in enumerate(zip(chosen, scores), start=1):
        sys.stderr.write("board %3d  %dx%d  clues %2d  land %2d  score %8d  %s  %s\n" % (
            number, cand["side"], cand["side"], len(cand["clues"]),
            sum(1 for v in cand["truth"] if v == 2), score, cand["name"],
            ",".join(sorted(cand["tags"]))))
    minutes = sum(MINUTES[c["side"]] for c in chosen)
    sys.stderr.write("runway: %d boards, %d minutes (about %.1f hours)\n" % (
        TOTAL_LEVELS, minutes, minutes / 60.0))
    sys.stderr.write("done in %.1f s\n" % (time.time() - started))
    text = factory_text(chosen)
    if "--write" in sys.argv[1:]:
        FACTORY.write_text(text, encoding="utf-8")
        sys.stderr.write("wrote %s\n" % FACTORY)
    else:
        sys.stdout.write(text)
    return 0


# ---------------------------------------------------------------- fresh boards (L8)

SLUG = "nurikabe-bay"
GAMES_DIR = os.path.normpath(str(ROOT / "games"))
FRESH_TRIES = 4000        # seeds per side for --fresh (a small pool, well under 5 minutes)
SHIPPED_RE = r'\{"name":"[^"]*","size":\d+,"clues":\[.*?\],"solution":\d+\}'


def shipped_boards():
    """The boards currently shipped in level_factory.gd, read from the file."""
    rows = []
    for chunk in re.findall(SHIPPED_RE, FACTORY.read_text(encoding="utf-8")):
        row = json.loads(chunk)
        rows.append({"name": row["name"], "side": int(row["size"]),
                     "clues": {int(p): int(v) for p, v in row["clues"]}})
    if len(rows) != TOTAL_LEVELS:
        raise SystemExit("expected %d shipped boards, found %d" % (TOTAL_LEVELS, len(rows)))
    return rows


# Names for fresh boards only, given in order and skipping any shipped name (20 characters max).
FRESH_NAMES = [
    "Tern Shoal", "Harbour Mouth", "Salt Cove", "Eel Lagoon", "Cormorant Bay",
    "Kelp Inlet", "Shingle Spit", "Mussel Reef", "Brine Pool", "Tidal Ledge",
    "Driftwood Shore", "Ferry Narrows", "Lantern Reach", "Sedge Island", "Heron Inlet",
    "Oyster Bank", "Anchor Cove", "Sandy Hollow", "Wrack Bay", "Ebb Channel",
    "Marram Isle", "Limpet Spit", "Quay Pocket", "Tangle Shore", "Dune Bay",
    "Gannet Ledge", "Otter Cove", "Puffin Point", "Stone Lagoon", "Rush Inlet",
    "Mooring Bay", "Cockle Shore", "Pilot Isle", "Wader Point", "Silt Pocket",
    "Shell Narrows", "Glassy Cove", "Driftline Shore", "Cable Bay", "Sand Hollow",
    "Dinghy Pool", "Sailcloth Isle", "Halyard Shore", "Breakwater Bay", "Starling Spit",
    "Lichen Cove", "Dulse Pocket", "Foam Lagoon", "Plover Shoal", "Curlew Reach",
    "Razor Bank", "Sheltered Creek", "Thrush Shoal", "Sluice Pool", "Kittiwake Cove",
    "Sunken Ledge", "Quiet Lagoon", "Moorhen Bay",
    "Mariner Lagoon", "Gull Hollow", "Dinghy Inlet"
]


def fresh_main(argv):
    """`--fresh SEED [--count N] [--out PATH]`: new boards only, never written to games/."""
    import argparse
    parser = argparse.ArgumentParser(prog="nurikabe-bay.py --fresh")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=20)
    parser.add_argument("--out", default=None)
    args = parser.parse_args(argv)
    if args.out is not None and GAMES_DIR in os.path.normpath(os.path.abspath(args.out)):
        parser.error("--out must not point inside games/")
    started = time.time()
    shipped = shipped_boards()
    shipped_keys = {canonical(r["side"], r["clues"]) for r in shipped}
    shipped_names = {r["name"] for r in shipped}
    pools = [build_pool(side, args.count, sorted(shipped_keys), tries=FRESH_TRIES, seed=args.fresh)
             for side in (4, 5, 6)]
    ordered = []
    for i in range(max(len(pool) for pool in pools)):
        for pool in pools:
            if i < len(pool):
                ordered.append(pool[i])
    chosen = ordered[:args.count]
    # Names: FRESH_NAMES in order, skipping every shipped name. Fails rather than leave a board unnamed.
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates")
        return 1
    free = [name for name in FRESH_NAMES if name not in shipped_names]
    if len(free) < len(chosen):
        print("not enough unused fresh names: need %d, have %d" % (len(chosen), len(free)))
        return 1
    made = []
    for cand, name in zip(chosen, free):
        cand["name"] = name
        made.append(cand)
    verified = 0
    keys: set = set()
    for cand in made:
        n = cand["side"]
        truth = cand["truth"]
        found, _ = count_solutions(n, cand["clues"], 3)
        ok = (len(found) == 1 and found[0] == truth
              and valid_solution(n, cand["clues"], [v == 2 for v in truth])
              and cand["key"] not in shipped_keys and cand["key"] not in keys)
        keys.add(cand["key"])
        verified += ok
    shipped_duplicates = sum(1 for cand in made if cand["key"] in shipped_keys)
    if args.out is not None:
        out_rows = [{"name": c["name"], "size": c["side"],
                     "clues": [[p, v] for p, v in sorted(c["clues"].items())],
                     "solution": mask_of([v == 2 for v in c["truth"]])} for c in made]
        with open(args.out, "w", encoding="utf-8") as handle:
            handle.write(json.dumps(out_rows, indent=1, ensure_ascii=False) + "\n")
    seconds = round(time.time() - started, 1)
    print(f"FRESH {SLUG} seed={args.fresh} made={len(made)} verified={verified} "
          f"shipped_duplicates={shipped_duplicates} seconds={seconds}")
    return 0 if len(made) == verified == args.count else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv[1:]:
        sys.exit(fresh_main(sys.argv[1:]))
    sys.exit(main())
