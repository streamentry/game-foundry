#!/usr/bin/env python3
"""Bridge Isles level generator and verifier (Python 3 stdlib only, fixed seed).

Keeps the six shipped boards verbatim as levels 1..6, appends generated boards,
proves every board has exactly one solution with an exhaustive search that
mirrors games/bridge-isles/scripts/rules.gd, checks that no two boards are the
same under rotation or reflection, then rewrites
games/bridge-isles/scripts/level_factory.gd with the full FIXTURES constant.

Run from anywhere:  python3 tools/levelgen/bridge-isles.py
"""
import json
import random
import sys
from pathlib import Path

SEED = 20261129
SIZE = 5  # rules.gd only accepts grid positions 0..4
P_TAKE = 0.55  # chance a visible pair is considered for the random solution
P_DOUBLE = 0.35  # chance a used bridge is a double
POOL_PER_TIER = 40
# (islands, new levels). Levels 1..6 are the shipped boards.
TIERS = [(5, 14), (6, 14), (7, 14), (8, 12)]
TOTAL = 60

FACTORY = Path(__file__).resolve().parents[2] / "games/bridge-isles/scripts/level_factory.gd"

EXISTING = [
    {"name": "Harbor Entry", "nodes": [[0, 0], [1, 0], [1, 2], [2, 2], [2, 3], [3, 0], [4, 0]],
     "clues": [1, 4, 3, 3, 2, 3, 2], "edges": [[0, 1], [1, 5], [1, 2], [2, 3], [3, 4], [5, 6]],
     "bridges": [1, 1, 2, 1, 2, 2]},
    {"name": "Still Waters", "nodes": [[0, 0], [1, 0], [1, 1], [2, 1], [2, 2], [2, 3], [4, 3]],
     "clues": [2, 3, 2, 2, 2, 2, 1], "edges": [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6]],
     "bridges": [2, 1, 1, 1, 1, 1]},
    {"name": "Twin Arches", "nodes": [[0, 2], [0, 3], [1, 2], [1, 4], [2, 2]],
     "clues": [3, 2, 5, 2, 2], "edges": [[0, 2], [0, 1], [2, 4], [2, 3]], "bridges": [1, 2, 2, 2]},
    {"name": "Evening Crossing", "nodes": [[0, 0], [2, 0], [2, 2], [3, 0], [3, 4]],
     "clues": [1, 4, 1, 4, 2], "edges": [[0, 1], [1, 3], [1, 2], [3, 4]], "bridges": [1, 2, 1, 2]},
    {"name": "Quiet Channel", "nodes": [[0, 2], [2, 1], [2, 2], [2, 4], [4, 4]],
     "clues": [1, 1, 4, 4, 2], "edges": [[0, 2], [1, 2], [2, 3], [3, 4]], "bridges": [1, 1, 2, 2]},
    {"name": "Last Island", "nodes": [[1, 4], [2, 2], [3, 1], [3, 2], [3, 3], [4, 2], [4, 4]],
     "clues": [1, 2, 1, 6, 2, 2, 2], "edges": [[0, 6], [1, 3], [2, 3], [3, 5], [3, 4], [5, 6]],
     "bridges": [1, 2, 1, 1, 2, 1]},
]

NAMES = [
    "Gull Reach", "Tern Steps", "Reed Walk", "Kelp Point", "Sable Ledge", "Driftwood Bank",
    "Lantern Row", "Copper Cove", "Pebble Rest", "Willow Haven", "Sailcloth Light",
    "Brine Hollow", "Marram Bend", "Fennel Shallows", "Heron Passage", "Otter Span",
    "Cormorant Quay", "Anchor Lane", "Salt Terrace", "Dune Mooring", "Moss Stones",
    "Shell Causeway", "Lark Meadow", "Pale Lagoon", "Silver Mere", "Amber Shoal",
    "Foam Reach", "Ferry Landing", "Rowan Inlet", "Beacon Walk", "Dusk Landing",
    "Halyard Point", "Sea Grass", "Tidewater Ring", "Linen Sail", "Bluebell Isle",
    "Gorse Ledge", "Thrush Hollow", "Juniper Cove", "Pier Lamp", "Ember Shoal",
    "Thistle Quay", "Mill Race", "Glass Shallows", "Ivy Steps", "Nightjar Reach",
    "Sparrow Bend", "Driftweed Rest", "Harrow Point", "Breeze Row", "Cobble Walk",
    "Heath Passage", "Hushed Water", "Paper Kite",
]


def visible(nodes, a, b):
    """Aligned, with no other island strictly between them (rules.gd valid_level)."""
    (ra, ca), (rb, cb) = nodes[a], nodes[b]
    if not (ra == rb or ca == cb):
        return False
    for i, (ri, ci) in enumerate(nodes):
        if i in (a, b):
            continue
        if ra == rb == ri and min(ca, cb) < ci < max(ca, cb):
            return False
        if ca == cb == ci and min(ra, rb) < ri < max(ra, rb):
            return False
    return True


def visible_pairs(nodes):
    n = len(nodes)
    return [[a, b] for a in range(n) for b in range(a + 1, n) if visible(nodes, a, b)]


def crosses(nodes, e, f):
    """Mirror of rules.gd edge_crosses."""
    if e == f or set(e) & set(f):
        return False
    (pr, pc), (qr, qc) = nodes[e[0]], nodes[e[1]]
    (sr, sc), (tr, tc) = nodes[f[0]], nodes[f[1]]
    if pr == qr and sc == tc:
        return min(pc, qc) < sc < max(pc, qc) and min(sr, tr) < pr < max(sr, tr)
    if pc == qc and sr == tr:
        return min(sc, tc) < pc < max(sc, tc) and min(pr, qr) < sr < max(pr, qr)
    return False


def degrees(n, edges, entries):
    deg = [0] * n
    for (a, b), s in zip(edges, entries):
        deg[a] += s
        deg[b] += s
    return deg


def connected(n, edges, entries):
    seen = set()
    stack = [0]
    while stack:
        cur = stack.pop()
        if cur in seen:
            continue
        seen.add(cur)
        for (a, b), s in zip(edges, entries):
            if s == 0:
                continue
            if a == cur and b not in seen:
                stack.append(b)
            if b == cur and a not in seen:
                stack.append(a)
    return len(seen) == n


def no_crossing(nodes, edges, entries):
    used = [i for i, s in enumerate(entries) if s > 0]
    for x in range(len(used)):
        for y in range(x + 1, len(used)):
            if crosses(nodes, edges[used[x]], edges[used[y]]):
                return False
    return True


def complete(nodes, clues, edges, entries):
    if not no_crossing(nodes, edges, entries):
        return False
    return degrees(len(nodes), edges, entries) == clues and connected(len(nodes), edges, entries)


def valid_level(nodes, clues, edges):
    if not (5 <= len(nodes) <= 8) or len(clues) != len(nodes) or not edges:
        return False
    if len({tuple(p) for p in nodes}) != len(nodes):
        return False
    if any(not (0 <= r < SIZE and 0 <= c < SIZE) for r, c in nodes):
        return False
    if any(not (1 <= k <= 8) for k in clues):
        return False
    seen = set()
    for a, b in edges:
        if not (0 <= a < b < len(nodes)) or (a, b) in seen:
            return False
        if not visible(nodes, a, b):
            return False
        seen.add((a, b))
    return True


def count_solutions(nodes, clues, edges, limit=2):
    """Mirror of rules.gd count_solutions / _search (exhaustive, strengths 0..2)."""
    n, m = len(nodes), len(edges)
    entries = [0] * m
    found = [0]

    def search(k):
        if found[0] >= limit:
            return
        deg = degrees(n, edges, entries)
        for node in range(n):
            if deg[node] > clues[node]:
                return
            remaining = sum(2 for j in range(k, m) if node in edges[j])
            if deg[node] + remaining < clues[node]:
                return
        if k == m:
            if complete(nodes, clues, edges, entries):
                found[0] += 1
            return
        for s in range(3):
            entries[k] = s
            if s == 0 or no_crossing(nodes, edges, entries):
                search(k + 1)
                if found[0] >= limit:
                    break
        entries[k] = 0

    if not valid_level(nodes, clues, edges):
        return 0
    search(0)
    return found[0]


SYMMETRIES = [
    lambda r, c: (r, c), lambda r, c: (SIZE - 1 - r, c), lambda r, c: (r, SIZE - 1 - c),
    lambda r, c: (SIZE - 1 - r, SIZE - 1 - c), lambda r, c: (c, r),
    lambda r, c: (SIZE - 1 - c, r), lambda r, c: (c, SIZE - 1 - r),
    lambda r, c: (SIZE - 1 - c, SIZE - 1 - r),
]


def canonical(nodes, clues):
    """Smallest encoding of the board over the eight grid symmetries."""
    best = None
    for f in SYMMETRIES:
        mapped = [f(r, c) for r, c in nodes]
        key = tuple(sorted((mapped[i], clues[i]) for i in range(len(nodes))))
        if best is None or key < best:
            best = key
    return best


def random_solution(rng, nodes, vis):
    """Random non-crossing bridge set where every island is used and all are connected."""
    for _ in range(60):
        strengths = [0] * len(vis)
        used = []
        for k in rng.sample(range(len(vis)), len(vis)):
            if rng.random() >= P_TAKE:
                continue
            if any(crosses(nodes, vis[k], vis[j]) for j in used):
                continue
            strengths[k] = 2 if rng.random() < P_DOUBLE else 1
            used.append(k)
        deg = degrees(len(nodes), vis, strengths)
        if min(deg) >= 1 and connected(len(nodes), vis, strengths):
            return strengths
    return None


def stats(nodes, vis, strengths):
    total = sum(strengths)
    doubles = sum(1 for s in strengths if s == 2)
    return total, doubles


def difficulty(vis, strengths):
    total, doubles = stats(None, vis, strengths)
    return total + doubles + 0.5 * len(vis)


def generate_tier(rng, islands, need, seen_keys):
    pool = []
    attempts = 0
    while len(pool) < POOL_PER_TIER:
        attempts += 1
        if attempts > 200000:
            raise SystemExit("could not build a pool for %d islands" % islands)
        cells = [(r, c) for r in range(SIZE) for c in range(SIZE)]
        nodes = [list(p) for p in sorted(rng.sample(cells, islands))]
        vis = visible_pairs(nodes)
        if len(vis) < islands - 1:
            continue
        strengths = random_solution(rng, nodes, vis)
        if strengths is None:
            continue
        clues = degrees(islands, vis, strengths)
        if any(not (1 <= k <= 8) for k in clues):
            continue
        key = canonical(nodes, clues)
        if key in seen_keys:
            continue
        if count_solutions(nodes, clues, vis, limit=2) != 1:
            continue
        seen_keys.add(key)
        pool.append({"nodes": nodes, "clues": clues, "edges": vis, "bridges": strengths})
    pool.sort(key=lambda b: difficulty(b["edges"], b["bridges"]))
    # Spread picks across the sorted pool so each tier ramps from easy to hard.
    picks = [round(i * (len(pool) - 1) / (need - 1)) for i in range(need)]
    return [pool[i] for i in picks]


def verify(levels):
    names = set()
    fingerprints = set()
    keys = set()
    for index, level in enumerate(levels):
        nodes, clues, edges, bridges = level["nodes"], level["clues"], level["edges"], level["bridges"]
        assert valid_level(nodes, clues, edges), "level %d invalid" % (index + 1)
        assert complete(nodes, clues, edges, bridges), "level %d reference fails" % (index + 1)
        solutions = count_solutions(nodes, clues, edges, limit=2)
        assert solutions == 1, "level %d has %d solutions" % (index + 1, solutions)
        assert level["name"] not in names, "duplicate name %s" % level["name"]
        names.add(level["name"])
        fp = json.dumps([nodes, clues, edges], separators=(",", ":"))
        assert fp not in fingerprints, "level %d identical to an earlier level" % (index + 1)
        fingerprints.add(fp)
        key = canonical(nodes, clues)
        assert key not in keys, "level %d is a rotation or reflection of an earlier level" % (index + 1)
        keys.add(key)
    return True


def gd_literal(value):
    return json.dumps(value, separators=(",", ":"))


def factory_text(levels):
    lines = []
    for level in levels:
        lines.append('    {"name": %s, "nodes": %s, "clues": %s, "edges": %s, "bridges": %s}'
                     % (json.dumps(level["name"]), gd_literal(level["nodes"]),
                        gd_literal(level["clues"]), gd_literal(level["edges"]),
                        gd_literal(level["bridges"])))
    body = ",\n".join(lines)
    return (
        "extends RefCounted\n"
        "## Sixty independently authored, uniquely solved small island bridge maps.\n"
        "## Generated and verified by tools/levelgen/bridge-isles.py; edit that tool, not FIXTURES.\n"
        "const COUNT: int = %d\n"
        "const FIXTURES: Array = [\n%s\n]\n"
        "static func make(index: int) -> Dictionary:\n"
        "    var board: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]\n"
        "    return {\"name\": board[\"name\"], \"size\": 5, \"nodes\": board[\"nodes\"].duplicate(true),\n"
        "        \"clues\": board[\"clues\"].duplicate(true), \"edges\": board[\"edges\"].duplicate(true)}\n"
        "static func reference_bridges(index: int) -> Array:\n"
        "    return FIXTURES[clampi(index, 0, COUNT - 1)][\"bridges\"].duplicate()\n"
    ) % (len(levels), body)


def main():
    rng = random.Random(SEED)
    levels = [dict(level) for level in EXISTING]
    seen_keys = {canonical(l["nodes"], l["clues"]) for l in levels}
    names = iter(NAMES)
    for islands, need in TIERS:
        for level in generate_tier(rng, islands, need, seen_keys):
            level["name"] = next(names)
            levels.append(level)
    assert len(levels) == TOTAL, len(levels)
    assert len(list(names)) == 0, "unused names"
    verify(levels)
    FACTORY.write_text(factory_text(levels))
    for index, level in enumerate(levels, 1):
        total, doubles = stats(None, level["edges"], level["bridges"])
        print("%2d %-18s islands=%d edges=%2d bridge_total=%2d doubles=%d solutions=1"
              % (index, level["name"], len(level["nodes"]), len(level["edges"]), total, doubles))
    print("wrote %s with COUNT = %d" % (FACTORY, len(levels)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
