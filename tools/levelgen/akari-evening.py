#!/usr/bin/env python3
"""Generate and verify the new Akari Evening boards (levels 7..60).

Stdlib only and deterministic: every level uses its own seeded RNG, so the
same command always prints the same GDScript text.

Board model (matches games/akari-evening/scripts/rules.gd):
  * square grid of size n, cells numbered p = row * n + col
  * numbered walls: {cell: count}, count = lamps allowed in the 4 neighbours
  * a lamp lights its own cell plus unobstructed row/column cells up to a wall
  * no two lamps may see each other; every non-wall cell must be lit

Uniqueness is proven with an exhaustive backtracking solver that enumerates
every lamp set consistent with the clues (pruning only on rules that every
solution must satisfy). The solver is cross-checked against brute force on
small boards before it is trusted.

Usage:
  python3 tools/levelgen/akari-evening.py            # verify + report
  python3 tools/levelgen/akari-evening.py --gdscript # also print new fixtures
"""
import itertools
import random
import sys

SEED = 20261129
FIRST_NEW_LEVEL = 7
LAST_LEVEL = 60

# Existing six boards (levels 1..6) stay exactly as they are in level_factory.gd.
EXISTING = [
    ("First Light", 4, [[3, 0], [5, 1], [9, 0], [10, 3], [12, 0], [15, 2]], [0, 6, 11, 14]),
    ("Quiet Courtyard", 4, [[0, 0], [3, 1], [11, 0], [12, 1], [15, 0]], [2, 5, 8]),
    ("Lantern Path", 4, [[2, 1], [5, 1], [6, 2], [9, 2], [11, 3], [12, 1]], [1, 7, 8, 10, 15]),
    ("Golden Corner", 4, [[4, 1], [5, 0], [7, 0], [13, 1]], [0, 10, 12, 15]),
    ("Little Windows", 4, [[3, 1], [6, 2], [12, 1], [14, 2]], [0, 7, 10, 13]),
    ("After Dusk", 4, [[0, 2], [2, 2], [8, 1], [11, 0], [15, 1]], [1, 3, 4, 14]),
]

# Ramp: small and gentle first, larger boards later. Max 7 keeps cells >= 48 px
# on a 375-px-wide portrait screen (see main.gd cell sizing).
def size_for_level(level):
    if level <= 12:
        return 4
    if level <= 22:
        return 5
    if level <= 36:
        return 6
    return 7


# Density window of walls (fraction of cells) per size. Denser walls give more
# clues; the solver decides which random boards are accepted.
DENSITY = {4: (0.18, 0.32), 5: (0.16, 0.30), 6: (0.14, 0.28), 7: (0.12, 0.26)}

NAMES = [
    "Candle Row", "Paper Moon", "Porch Light", "Teacup Hour", "Reading Nook",
    "Kettle Corner", "Tallow Lane", "Window Seat", "Harbor Lamp", "Hearth Stones",
    "Violet Hour", "Evening Tide", "Fireside Quilt", "Late Letters", "Wick and Wax",
    "Moth Garden", "Night Stair", "Blue Hour Market", "Sunset Ledger", "Cedar Attic",
    "Brass Clock", "Dimmer Switch", "Honey Lamp", "Rainy Sill", "Stitch Room",
    "Wren Hollow", "Ember Gate", "Pearl Lantern", "Old Orchard", "Quiet Stove",
    "Slate Roof", "Velvet Stair", "Maple Lane", "Tin Teapot", "Saffron Steps",
    "Willow Bench", "Lamplighter", "Coal Dusk", "Ivy Courtyard", "Copper Kettle",
    "Thistle Path", "Moonrise Yard", "Feather Desk", "Cobble Glow", "Foxglove Lamp",
    "Shutter Light", "Juniper Night", "Stone Bridge Lamp", "Hushed Pantry",
    "Lilac Corner", "Pebble Shore", "Last Lantern", "Evening Ember", "Home Stretch",
]


# ---------------------------------------------------------------- geometry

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


def rays(p, n, walls):
    """Non-wall cells that p sees along its row and column (excluding p)."""
    r, c = divmod(p, n)
    out = []
    for dr, dc in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        rr, cc = r + dr, c + dc
        while 0 <= rr < n and 0 <= cc < n:
            q = rr * n + cc
            if q in walls:
                break
            out.append(q)
            rr += dr
            cc += dc
    return out


def lit_by(lamps, n, walls):
    lit = set()
    for lamp in lamps:
        lit.add(lamp)
        lit.update(rays(lamp, n, walls))
    return lit


def check_solution(n, walls, lamps):
    """Independent rule check of one lamp set. Used by the brute-force cross-check."""
    lamps = set(lamps)
    for lamp in lamps:
        if lamp in walls:
            return False
        if any(q in lamps for q in rays(lamp, n, walls)):
            return False
    lit = lit_by(lamps, n, walls)
    for p in range(n * n):
        if p not in walls and p not in lit:
            return False
    for w, value in walls.items():
        if sum(1 for q in neighbors(w, n) if q in lamps) != value:
            return False
    return True


# ------------------------------------------------------------------ solver

def count_solutions(n, walls, limit=2):
    """Exhaustive backtracking. Returns (count capped at limit, first solution).

    Each open cell is decided lamp or not-lamp in row-major order. Pruning only
    removes branches that cannot satisfy a rule: a lamp that sees another lamp,
    a wall with more lamps than its number, a wall that can no longer reach its
    number, and a cell whose every possible lighting cell is decided and dark.
    """
    open_cells = [p for p in range(n * n) if p not in walls]
    m = len(open_cells)
    idx = {p: i for i, p in enumerate(open_cells)}
    for w, value in walls.items():
        if value < 0 or value > 4:
            return 0, None
        if not any(q not in walls for q in neighbors(w, n)) and value > 0:
            return 0, None
    vis = {p: [q for q in rays(p, n, walls)] for p in open_cells}
    cand = {p: [p] + vis[p] for p in open_cells}
    last_cand = {p: max(idx[q] for q in cand[p]) for p in open_cells}
    cell_walls = {p: [w for w in neighbors(p, n) if w in walls] for p in open_cells}
    rem = {w: sum(1 for q in neighbors(w, n) if q not in walls) for w in walls}
    cnt = {w: 0 for w in walls}
    by_light_step = [[] for _ in range(m)]
    for p in open_cells:
        by_light_step[last_cand[p]].append(p)
    lamp = [False] * m
    found = []

    def dfs(i):
        if i == m:
            found.append([open_cells[j] for j in range(m) if lamp[j]])
            return len(found) >= limit
        p = open_cells[i]
        for take in (True, False):
            if take:
                if any(lamp[idx[q]] for q in vis[p]):
                    continue
                if any(cnt[w] + 1 > walls[w] for w in cell_walls[p]):
                    continue
            lamp[i] = take
            for w in cell_walls[p]:
                rem[w] -= 1
                if take:
                    cnt[w] += 1
            ok = all(cnt[w] + rem[w] >= walls[w] for w in cell_walls[p])
            if ok:
                ok = all(any(lamp[idx[x]] for x in cand[q]) for q in by_light_step[i])
            stop = dfs(i + 1) if ok else False
            for w in cell_walls[p]:
                rem[w] += 1
                if take:
                    cnt[w] -= 1
            lamp[i] = False
            if stop:
                return True
        return False

    sys.setrecursionlimit(10000)
    dfs(0)
    return len(found), (found[0] if found else None)


def brute_count(n, walls, limit=2):
    open_cells = [p for p in range(n * n) if p not in walls]
    found = 0
    for mask in range(1 << len(open_cells)):
        lamps = [open_cells[i] for i in range(len(open_cells)) if mask >> i & 1]
        if check_solution(n, walls, lamps):
            found += 1
            if found >= limit:
                return found
    return found


def cross_check_solver(rng, trials=300):
    """Solver vs brute force on random small boards (n = 3 or 4)."""
    agreed = 0
    for _ in range(trials):
        n = rng.choice([3, 4])
        walls = {}
        for p in range(n * n):
            if rng.random() < 0.3:
                walls[p] = rng.randint(0, 2)
        if len(walls) >= n * n:
            continue
        fast, _ = count_solutions(n, walls, limit=3)
        slow = brute_count(n, walls, limit=3)
        if fast != slow:
            raise SystemExit("solver disagrees with brute force: n=%d walls=%s fast=%d slow=%d"
                             % (n, walls, fast, slow))
        agreed += 1
    return agreed


# --------------------------------------------------------------- generator

def random_board(n, rng):
    lo, hi = DENSITY[n]
    density = rng.uniform(lo, hi)
    wall_cells = {p for p in range(n * n) if rng.random() < density}
    lamps = set()
    while True:
        lit = lit_by(lamps, n, wall_cells)
        dark = [p for p in range(n * n) if p not in wall_cells and p not in lit]
        if not dark:
            break
        lamps.add(rng.choice(dark))
    numbers = {w: sum(1 for q in neighbors(w, n) if q in lamps) for w in wall_cells}
    return numbers, lamps


def symmetric_forms(n, walls):
    forms = []
    for t in range(8):
        out = []
        for p, v in walls.items():
            r, c = divmod(p, n)
            if t & 1:
                r, c = c, r
            if t & 2:
                r = n - 1 - r
            if t & 4:
                c = n - 1 - c
            out.append((r * n + c, v))
        forms.append(tuple(sorted(out)))
    return forms


def generate_level(level, seen):
    n = size_for_level(level)
    rng = random.Random(SEED * 1000 + level)
    for attempt in range(1, 200001):
        walls, lamps = random_board(n, rng)
        if len(walls) < 3 or len(lamps) < 2:
            continue
        if any(f in seen for f in symmetric_forms(n, walls)):
            continue
        count, solution = count_solutions(n, walls, limit=2)
        if count != 1 or sorted(solution) != sorted(lamps):
            continue
        return n, walls, sorted(lamps), attempt
    raise SystemExit("no unique board found for level %d (n=%d)" % (level, n))


def gd_line(name, n, walls, lamps):
    wall_list = ",".join("[%d,%d]" % (p, v) for p, v in sorted(walls.items()))
    lamp_list = ",".join(str(p) for p in lamps)
    return '{"name":"%s","size":%d,"walls":[%s],"lamps":[%s]}' % (name, n, wall_list, lamp_list)


def main():
    emit = "--gdscript" in sys.argv
    if len(set(NAMES)) != len(NAMES):
        raise SystemExit("duplicate names in NAMES")
    if len(NAMES) != LAST_LEVEL - FIRST_NEW_LEVEL + 1:
        raise SystemExit("need %d names, have %d" % (LAST_LEVEL - FIRST_NEW_LEVEL + 1, len(NAMES)))
    names_seen = {name for name, _, _, _ in EXISTING}
    if names_seen & set(NAMES):
        raise SystemExit("new name collides with an existing level name")

    cross = cross_check_solver(random.Random(SEED))
    print("solver cross-check vs brute force: %d random small boards agree" % cross, file=sys.stderr)

    seen = set()
    report = []
    for name, n, wall_pairs, lamps in EXISTING:
        walls = {p: v for p, v in wall_pairs}
        count, solution = count_solutions(n, walls, limit=2)
        ok = count == 1 and check_solution(n, walls, lamps) and sorted(solution) == sorted(lamps)
        if not ok:
            raise SystemExit("existing level %s failed verification (count=%d)" % (name, count))
        seen.update(symmetric_forms(n, walls))
        report.append((1 + len(report), name, n, len(walls), len(lamps), count))

    lines = []
    for index, level in enumerate(range(FIRST_NEW_LEVEL, LAST_LEVEL + 1)):
        name = NAMES[index]
        n, walls, lamps, attempts = generate_level(level, seen)
        if not check_solution(n, walls, lamps):
            raise SystemExit("generated level %d fails the rule check" % level)
        count, _ = count_solutions(n, walls, limit=2)
        if count != 1:
            raise SystemExit("generated level %d has %d solutions" % (level, count))
        seen.update(symmetric_forms(n, walls))
        report.append((level, name, n, len(walls), len(lamps), count))
        lines.append(gd_line(name, n, walls, lamps))

    print("level  name                   size walls lamps solutions", file=sys.stderr)
    for level, name, n, wall_count, lamp_count, count in report:
        print("%5d  %-22s %2dx%-2d %5d %5d %9d" % (level, name, n, n, wall_count, lamp_count, count),
              file=sys.stderr)
    print("verified %d levels: %d existing + %d new, all unique under the 8 board symmetries"
          % (len(report), len(EXISTING), len(lines)), file=sys.stderr)

    if emit:
        print(",\n".join(lines))


if __name__ == "__main__":
    main()
