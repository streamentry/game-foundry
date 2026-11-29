#!/usr/bin/env python3
"""Generate and verify the Kuromasu Windows boards (levels 1..60).

Stdlib only and deterministic: one fixed seed plus a per-level seed drive every
board, so the same command always prints the same GDScript. Levels 1..6 are the
original boards and are copied verbatim; levels 7..60 are generated here.

Board model (matches games/kuromasu-windows/scripts/rules.gd):
  * square grid of side n (4..7), cells p = row * n + col
  * black squares never share a side; white squares form one orthogonally
    connected region
  * every numbered cell is white and sees exactly its clue: 1 + the white cells
    counted left, right, up and down until a black square or the edge

Uniqueness is proven by an exhaustive row-major backtracking solver over every
black/white assignment. Pruning only uses decided cells (adjacent blacks, and
the lower/upper bound of each sight line through a changed cell), so it never
discards a valid answer. The solver stops after two answers, so a board is
accepted only when it reports exactly one answer and that answer is the
generated solution.

Usage:
  python3 tools/levelgen/kuromasu-windows.py > games/kuromasu-windows/scripts/level_factory.gd
The summary (sizes, clue counts, solver effort) goes to stderr.
"""
import random
import sys
import time

SEED = 20261129
TOTAL_LEVELS = 60

# Levels 1..6: original boards, kept exactly as they were in level_factory.gd.
# "solution" is a bit mask: bit p set means black (shaded), clear means white.
EXISTING = [
    ("Quiet Sight", [[1, 7], [4, 3], [5, 5], [9, 6], [11, 5]], 33088),
    ("The White Garden", [[0, 4], [5, 3], [6, 5], [8, 2], [11, 3]], 656),
    ("Line of View", [[0, 4], [2, 2], [3, 5], [7, 4], [9, 5]], 8258),
    ("Window Watch", [[2, 6], [6, 7], [10, 4], [12, 6]], 2561),
    ("City Silence", [[0, 2], [2, 5], [3, 5], [4, 5], [6, 7]], 258),
    ("Evening Light", [[1, 2], [14, 4], [15, 2]], 10276),
]

# Ramp: new boards per side, smallest first. 6 existing 4x4 + 8 + 16 + 17 + 13.
# Side 7 is the largest that keeps cells at or above 44 px on a 414-px screen
# (main.gd computes the cell side from the board side).
PLAN = [(4, 8), (5, 16), (6, 17), (7, 13)]

# Clue density window (clued white squares as a fraction of all white squares),
# easing from generous to sparse across each side's block.
CLUE_DENSITY = {4: (0.72, 0.55), 5: (0.62, 0.46), 6: (0.56, 0.42), 7: (0.52, 0.38)}

# Black-square density window per side.
BLACK_DENSITY = {4: (0.25, 0.40), 5: (0.25, 0.38), 6: (0.25, 0.36), 7: (0.24, 0.34)}

# Original names in the game's tone (windows, light, sight, rooms). Checked for
# uniqueness against each other and against the existing names.
NAMES = {
    4: [
        "Pale Pane", "Afternoon Frame", "Corner Glass", "Half Shutter",
        "Hallway Light", "Open Ledge", "Sill and Shade", "Dusk Casement",
    ],
    5: [
        "Mirror Lane", "Blue Hour Pane", "Quiet Corridor", "Lamp Across Street",
        "Tall Windows", "Staircase Light", "Rain on Glass", "Garden Gate View",
        "Night Shutter", "Morning Sill", "Glass Alley", "Long Sightline",
        "Courtyard Window", "Stone Facade", "Lantern Terrace", "Shuttered Attic",
    ],
    6: [
        "Balcony Count", "Terrace Watch", "Hidden Lounge", "Second Floor",
        "Tiled Balcony", "Porch Lantern", "Study Window", "Market Facade",
        "Hall of Panes", "Slate Roof", "Neighbor Lights", "Carriage House",
        "Seaside Glazing", "Orchard Windows", "Brass Frame", "Attic Light",
        "Tower Room",
    ],
    7: [
        "Grand Hall Windows", "Cathedral Glass", "Long Gallery", "Observatory",
        "Watchtower", "Harbor Lights", "Panorama", "Lighthouse Keep",
        "Glasshouse", "Skylight Court", "Moonlit Facade", "Final Vista",
        "Window Garden",
    ],
}

DIRS = ((1, 0), (-1, 0), (0, 1), (0, -1))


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


def white_connected(n, black):
    """black: list of bools. True when the white squares form one region."""
    whites = [p for p in range(n * n) if not black[p]]
    if not whites:
        return False
    seen = {whites[0]}
    stack = [whites[0]]
    while stack:
        p = stack.pop()
        for q in neighbors(p, n):
            if not black[q] and q not in seen:
                seen.add(q)
                stack.append(q)
    return len(seen) == len(whites)


def sight_count(n, black, p):
    r, c = divmod(p, n)
    count = 1
    for dr, dc in DIRS:
        rr, cc = r + dr, c + dc
        while 0 <= rr < n and 0 <= cc < n and not black[rr * n + cc]:
            count += 1
            rr += dr
            cc += dc
    return count


def valid_solution(n, clues, black):
    """Independent check of one black/white layout against the full rules."""
    for p in range(n * n):
        if black[p] and any(black[q] for q in neighbors(p, n)):
            return False
    if not white_connected(n, black):
        return False
    for p, value in clues.items():
        if black[p] or sight_count(n, black, p) != value:
            return False
    return True


def _line_bounds(state, n, p, dr, dc):
    """Lowest and highest white count a sight line from p can still reach."""
    r, c = divmod(p, n)
    low = high = 0
    open_low = True
    r += dr
    c += dc
    while 0 <= r < n and 0 <= c < n:
        s = state[r * n + c]
        if s == 1:
            break
        high += 1
        if s == 2:
            if open_low:
                low += 1
        else:
            open_low = False
        r += dr
        c += dc
    return low, high


def _clue_possible(state, n, clue_map, p):
    low = high = 1
    for dr, dc in DIRS:
        a, b = _line_bounds(state, n, p, dr, dc)
        low += a
        high += b
    return low <= clue_map[p] <= high


def count_solutions(n, clue_map, limit=2):
    """Exhaustive count of solutions, stopping once `limit` are found.

    state: 0 undecided, 1 black, 2 white. Returns (solutions, search_nodes),
    solutions as lists of 1/2 entries in the same encoding as rules.gd.
    """
    total = n * n
    state = [0] * total
    for p in clue_map:
        state[p] = 2
    lines = {
        p: [q for q in clue_map if q // n == p // n or q % n == p % n]
        for p in range(total)
    }
    found = []
    nodes = [0]

    def place(i):
        if len(found) >= limit:
            return
        nodes[0] += 1
        while i < total and state[i] != 0:
            i += 1
        if i == total:
            black = [s == 1 for s in state]
            if white_connected(n, black):
                found.append(state[:])
            return
        for value in (2, 1):
            if value == 1 and any(state[q] == 1 for q in neighbors(i, n)):
                continue
            state[i] = value
            if all(_clue_possible(state, n, clue_map, q) for q in lines[i]):
                place(i + 1)
            state[i] = 0
            if len(found) >= limit:
                return

    if all(_clue_possible(state, n, clue_map, q) for q in clue_map):
        place(0)
    return found, nodes[0]


def random_black(n, rng):
    low, high = BLACK_DENSITY[n]
    total = n * n
    for _ in range(5000):
        black = [False] * total
        target = round(total * rng.uniform(low, high))
        order = list(range(total))
        rng.shuffle(order)
        placed = 0
        for p in order:
            if placed >= target:
                break
            if any(black[q] for q in neighbors(p, n)):
                continue
            black[p] = True
            if white_connected(n, black):
                placed += 1
            else:
                black[p] = False
        if placed >= target - 1:
            return black
    raise RuntimeError("no black layout for side %d" % n)


def build_level(n, seed, density):
    """Random layout, then drop clues in random order while the board stays unique."""
    rng = random.Random(seed)
    total = n * n
    for _ in range(200):
        black = random_black(n, rng)
        whites = [p for p in range(total) if not black[p]]
        full = {p: sight_count(n, black, p) for p in whites}
        target = round(len(whites) * rng.uniform(*density))
        order = whites[:]
        rng.shuffle(order)
        clues = dict(full)
        for p in order:
            if len(clues) <= target:
                break
            trial = dict(clues)
            del trial[p]
            if len(count_solutions(n, trial, 2)[0]) == 1:
                clues = trial
        if len(clues) < 3:
            continue
        found, nodes = count_solutions(n, clues, 2)
        truth = [2 if not black[p] else 1 for p in range(total)]
        if len(found) == 1 and found[0] == truth:
            return clues, black, nodes
    raise RuntimeError("could not build a unique %dx%d board (seed %d)" % (n, n, seed))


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
            pairs.append(r * n + c)
            pairs[-1] = (pairs[-1], value)
        key = tuple(sorted(pairs))
        if best is None or key < best:
            best = key
    return (n, best)


def gd_clues(clues):
    return "[" + ",".join("[%d,%d]" % (p, v) for p, v in sorted(clues.items())) + "]"


def mask_of(black):
    return sum(1 << p for p, is_black in enumerate(black) if is_black)


def main():
    started = time.time()
    rows = []
    seen = set()
    names_taken = set()

    for name, clue_list, mask in EXISTING:
        n = 4
        clues = {p: v for p, v in clue_list}
        black = [bool((mask >> p) & 1) for p in range(n * n)]
        found, _ = count_solutions(n, clues, 2)
        truth = [1 if b else 2 for b in black]
        if len(found) != 1 or found[0] != truth or not valid_solution(n, clues, black):
            raise SystemExit("existing board %r is not uniquely solved by its mask" % name)
        if canonical(n, clues) in seen:
            raise SystemExit("existing board %r duplicates another" % name)
        seen.add(canonical(n, clues))
        names_taken.add(name)
        rows.append((name, n, clues, mask, 0, 0))

    level_index = len(EXISTING)
    report = []
    for n, how_many in PLAN:
        lo, hi = CLUE_DENSITY[n]
        block = []
        for k in range(how_many):
            density = (lo + (hi - lo) * k / max(1, how_many - 1),
                       lo + (hi - lo) * k / max(1, how_many - 1))
            seed = SEED + (level_index + len(block) + 1) * 7919
            clues, black, nodes = build_level(n, seed, density)
            key = canonical(n, clues)
            if key in seen:
                raise SystemExit("duplicate board generated at side %d index %d" % (n, k))
            seen.add(key)
            block.append((nodes, clues, black))
        # Ramp inside each side: the boards that need less solver effort come first.
        block.sort(key=lambda item: item[0])
        for offset, (nodes, clues, black) in enumerate(block):
            name = NAMES[n][offset]
            if name in names_taken:
                raise SystemExit("duplicate level name %r" % name)
            names_taken.add(name)
            rows.append((name, n, clues, mask_of(black), nodes, len(black) - sum(black)))
            level_index += 1
            report.append((level_index, n, len(clues), sum(black), nodes))

    if len(rows) != TOTAL_LEVELS:
        raise SystemExit("expected %d levels, built %d" % (TOTAL_LEVELS, len(rows)))

    # Re-verify every final board from scratch: exactly one solution, equal to the
    # stored mask, and the stored layout satisfies every rule.
    for index, (name, n, clues, mask, _, _) in enumerate(rows, start=1):
        black = [bool((mask >> p) & 1) for p in range(n * n)]
        found, _ = count_solutions(n, clues, 3)
        truth = [1 if b else 2 for b in black]
        if len(found) != 1 or found[0] != truth or not valid_solution(n, clues, black):
            raise SystemExit("level %d failed verification" % index)

    for index, (name, n, clues, mask, nodes, whites) in enumerate(rows, start=1):
        if index <= len(EXISTING):
            sys.stderr.write("level %2d  %dx%d  clues %2d  existing  %s\n" % (index, n, n, len(clues), name))
    for level, n, clued, black_count, nodes in report:
        sys.stderr.write("level %2d  %dx%d  clues %2d  black %2d  solver nodes %8d\n" % (
            level, n, n, clued, black_count, nodes))
    sizes = {}
    for _, n, _, _, _, _ in rows:
        sizes[n] = sizes.get(n, 0) + 1
    sys.stderr.write("levels %d; sizes %s; every level has exactly 1 solution (checked with limit 3); %.1f s\n" % (
        len(rows), ", ".join("%dx%d x%d" % (k, k, v) for k, v in sorted(sizes.items())),
        time.time() - started))

    body = []
    for name, n, clues, mask, _, _ in rows:
        clue_text = ",".join("[%d,%d]" % (p, v) for p, v in sorted(clues.items()))
        clue_text = "[" + clue_text + "]"
        if n == 4 and name in [e[0] for e in EXISTING]:
            body.append('\t{"name":"%s","clues":%s,"solution":%d}' % (name, clue_text, mask))
        else:
            body.append('\t{"name":"%s","size":%d,"clues":%s,"solution":%d}' % (name, n, clue_text, mask))

    print("extends RefCounted")
    print("## Original Kuromasu Windows boards, 4x4 through 7x7, in ramp order. Each board's")
    print("## solution was proven the only one by an exhaustive solver in")
    print("## tools/levelgen/kuromasu-windows.py; tests re-check every board.")
    print("const COUNT:int=%d" % TOTAL_LEVELS)
    print("const FIXTURES:Array=[")
    print(",\n".join(body))
    print("]")
    print("static func make(index:int)->Dictionary:")
    print("    var fixture:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]")
    print('    return {"name":fixture["name"],"size":int(fixture.get("size",4)),')
    print('        "clues":fixture["clues"].duplicate(true)}')
    print("static func reference_solution(index:int)->Array:")
    print("    var fixture:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]")
    print('    var cells:int=int(fixture.get("size",4))*int(fixture.get("size",4))')
    print('    var mask:int=int(fixture["solution"])')
    print("    var entries:Array=[]")
    print("    for p in range(cells):")
    print("        entries.append(1 if (mask & (1<<p))!=0 else 2)")
    print("    return entries")


if __name__ == "__main__":
    main()
