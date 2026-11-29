#!/usr/bin/env python3
"""Generate and verify Nonogram Canvas boards (stdlib only, deterministic).

Writes GDScript to stdout for games/nonogram-canvas/scripts/level_data.gd:
  - boards 1-6: the original 5x5 set, carried over unchanged;
  - boards 7-25: hand-designed 5x5 pictures (19);
  - boards 26-60: hand-designed 6x6 pictures (35).
Boards are capped at 6x6 so that 16 px clue text fits beside 44+ px squares
inside the 414 px phone width.

Design notes: each picture is written as ASCII art ('#' filled, '.' empty).
If a design has more than one solution, the generator flips the fewest
squares (one, then two) that make it unique while it still reads as the
object, and logs every flip to stderr so the result can be reviewed.

Board model (matches games/nonogram-canvas/scripts/rules.gd):
  - N x N squares, row-major. Mask value 1 = filled, 2 = empty.
  - rows[r] and cols[c] list consecutive filled runs.

Proof of uniqueness: an exhaustive row-by-row search over every row pattern
that matches its clue, with column-prefix pruning, stopping after two
solutions. A board is accepted only if exactly one solution exists.
Distinctness: no two boards may match under rotation or reflection
(8 symmetries), and names must be unique.

Usage (from the worktree root):
  python3 tools/levelgen/nonogram-canvas.py > games/nonogram-canvas/scripts/level_data.gd
"""
import os
import sys
from itertools import combinations, product

FILLED, EMPTY = 1, 2

ORIGINAL = [
    {"name": "Tiny Tree",
     "rows": [[1], [3], [5], [1], [1]], "cols": [[1], [2], [5], [2], [1]],
     "mask": [2, 2, 1, 2, 2, 2, 1, 1, 1, 2, 1, 1, 1, 1, 1, 2, 2, 1, 2, 2, 2, 2, 1, 2, 2]},
    {"name": "Little Cabin",
     "rows": [[1], [3], [5], [1, 1], [5]], "cols": [[3], [2, 1], [3, 1], [2, 1], [3]],
     "mask": [2, 2, 1, 2, 2, 2, 1, 1, 1, 2, 1, 1, 1, 1, 1, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1]},
    {"name": "Bloom",
     "rows": [[1, 1], [5], [3], [1], [1]], "cols": [[1], [3], [4], [3], [1]],
     "mask": [2, 1, 2, 1, 2, 1, 1, 1, 1, 1, 2, 1, 1, 1, 2, 2, 2, 1, 2, 2, 2, 2, 1, 2, 2]},
    {"name": "Lantern",
     "rows": [[3], [1, 1], [5], [1, 1], [3]], "cols": [[3], [1, 1, 1], [1, 1, 1], [1, 1, 1], [3]],
     "mask": [2, 1, 1, 1, 2, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 1, 2, 1, 1, 1, 2]},
    {"name": "Garden Path",
     "rows": [[1, 2], [3], [3], [1], [4]], "cols": [[1], [1, 1], [2, 1], [3, 1], [1, 3]],
     "mask": [1, 2, 2, 1, 1, 2, 1, 1, 1, 2, 2, 2, 1, 1, 1, 2, 2, 2, 2, 1, 2, 1, 1, 1, 1]},
    {"name": "Bright Star",
     "rows": [[1, 3], [2, 2], [5], [2, 1], [1, 1]], "cols": [[5], [3], [1, 1, 1], [3], [4]],
     "mask": [1, 2, 1, 1, 1, 1, 1, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 1, 1, 2, 1, 2, 2]},
]

# Hand-designed pictures, in rough order of complexity. Each is (title, ASCII art).
DESIGNS_5 = [
    ("Heart", [".#.#.", "#####", "#####", ".###.", "..#.."]),
    ("Crescent Moon", ["..###", ".##..", "##...", ".##..", "..###"]),
    ("Star", ["..#..", "#####", ".###.", ".#.#.", "#...#"]),
    ("Round Tree", [".###.", "#####", "#####", "..#..", "..#.."]),
    ("Little House", ["..#..", ".###.", "#####", ".#.#.", ".#.#."]),
    ("Bell", ["..#..", ".###.", ".###.", "#####", "..#.."]),
    ("Sun", ["#.#.#", ".###.", "#####", ".###.", "#.#.#"]),
    ("Mushroom", [".###.", "#####", ".###.", "..#..", ".###."]),
    ("Leaf", ["..##.", ".####", "#####", "###..", "##..."]),
    ("Sailboat", ["..##.", ".###.", "..###", "#####", ".###."]),
    ("Cat Face", ["#...#", "#####", "#.#.#", "#####", ".###."]),
    ("Anchor", ["..#..", "#####", "..#..", "#...#", ".###."]),
    ("Candle", ["..#..", "..#..", ".###.", ".###.", "#####"]),
    ("Apple", ["..#.#", ".###.", "#####", "#####", ".###."]),
    ("Umbrella", [".###.", "#####", "..#..", "#.#..", ".##.."]),
    ("Key", ["###..", "#.#..", "###..", "..#..", "..###"]),
    ("Flower", [".#.#.", "#####", ".#.#.", "..#..", "..#.."]),
    ("Cloud", [".##..", "#####", "#####", ".#.#.", "..#.."]),
    ("Crown", ["#.#.#", "#####", "#####", "#####", "#...#"]),
]

DESIGNS_6 = [
    ("Fish", ["...#..", "..####", ".#####", "#####.", "..####", "...#.."]),
    ("Teacup", [".####.", "######", "######", ".####.", "..##..", "######"]),
    ("Kite", ["..##..", ".####.", "######", ".####.", "..##..", "..#..."]),
    ("Snowflake", ["#.##.#", ".####.", "######", "######", ".####.", "#.##.#"]),
    ("Goblet", ["######", "#....#", ".#..#.", "..##..", "..##..", ".####."]),
    ("Raindrop", ["..##..", ".####.", ".####.", "######", "######", ".####."]),
    ("Top Hat", ["..##..", "..##..", "######", "######", "######", "######"]),
    ("Lighthouse", ["..##..", "#.##.#", ".####.", "..##..", ".####.", "######"]),
    ("Owl", ["######", "#.##.#", "######", ".####.", "#.##.#", "#....#"]),
    ("Oil Lamp", ["..##..", ".####.", "..##..", "..##..", ".####.", "######"]),
    ("Acorn", ["..##..", ".####.", "######", "..##..", ".####.", "..##.."]),
    ("Little Ship", ["..#...", "..##..", "..###.", "######", ".####.", "..##.."]),
    ("Robin", ["..##..", ".####.", "##.###", "######", ".####.", "..##.."]),
    ("Ghost", ["..####", "######", "#.##.#", "######", "######", "#.##.#"]),
    ("Butterfly", ["##..##", "######", "..##..", "..##..", "######", "##..##"]),
    ("Camp Tent", ["...##.", "..####", ".####.", "######", "#.##.#", "######"]),
    ("Snowman", ["..##..", "..##..", ".####.", "######", ".####.", "######"]),
    ("Teapot", ["..##..", "######", "######", "######", ".####.", "##..##"]),
    ("Bee", ["..##..", "######", "#.##.#", "######", "#.##.#", "..##.."]),
    ("Turtle", ["..##..", ".####.", "######", "######", ".#..#.", "#....#"]),
    ("Balloon", ["..##..", ".####.", "######", "######", ".####.", "..##.."]),
    ("Mitten", ["..###.", ".#####", "######", "######", "#####.", "#####."]),
    ("Cupcake", ["..##..", "######", "######", "######", ".####.", ".#..#."]),
    ("Cactus", ["..##..", "#.##.#", "######", "..##..", "..##..", "..##.."]),
    ("Pumpkin", ["..##..", "######", "######", "######", "######", ".####."]),
    ("Ladybug", ["..##..", "######", "#.##.#", "######", "#.##.#", "######"]),
    ("Snail", ["..#...", ".####.", "##.###", "######", "#.##.#", "######"]),
    ("Wagon", ["######", "#.##.#", "######", "##..##", "##..##", "##..##"]),
    ("Hot Cocoa", ["##..##", "######", "#....#", "#....#", "######", ".####."]),
    ("Rainbow", ["..##..", ".#..#.", "#....#", "#....#", "######", "#.##.#"]),
    ("Pear", ["...##.", "..##..", ".####.", "######", "######", ".####."]),
    ("Shell", ["..##..", ".####.", "######", "#.##.#", "#.##.#", "######"]),
    ("Bow", ["##..##", "######", "##..##", "##..##", "######", "##..##"]),
    ("Hourglass", ["######", ".####.", "..##..", "..##..", ".####.", "######"]),
    ("Sock", ["####..", "####..", "####..", "#####.", "######", "####.."]),
]

BANDS = [(5, DESIGNS_5), (6, DESIGNS_6)]


def runs(seq):
    """Lengths of consecutive FILLED blocks in seq."""
    out, active = [], 0
    for v in seq:
        if v == FILLED:
            active += 1
        elif active:
            out.append(active)
            active = 0
    if active:
        out.append(active)
    return out


def clues_of(grid):
    n = len(grid)
    rows = [runs([FILLED if grid[r][c] else EMPTY for c in range(n)]) for r in range(n)]
    cols = [runs([FILLED if grid[r][c] else EMPTY for r in range(n)]) for c in range(n)]
    return rows, cols


def solve_count(rows, cols, limit=2):
    """Exhaustive search for solutions, stopping at limit."""
    n = len(rows)
    patterns = {}
    for clue in {tuple(r) for r in rows}:
        patterns[clue] = [p for p in product((FILLED, EMPTY), repeat=n)
                          if runs(p) == list(clue)]
    placed = []
    found = 0

    def prefix_ok():
        for c in range(n):
            packed = runs([row[c] for row in placed])
            want = cols[c]
            if len(packed) > len(want):
                return False
            for j, v in enumerate(packed):
                if v > want[j]:
                    return False
        return True

    def dfs(r):
        nonlocal found
        if found >= limit:
            return
        if r == n:
            if all(runs([row[c] for row in placed]) == cols[c] for c in range(n)):
                found += 1
            return
        for p in patterns[tuple(rows[r])]:
            placed.append(p)
            if prefix_ok():
                dfs(r + 1)
            placed.pop()
            if found >= limit:
                return

    dfs(0)
    return found


def symmetries(grid):
    g = grid
    for _ in range(4):
        yield g
        yield [row[::-1] for row in g]
        g = [list(row) for row in zip(*g[::-1])]


def canonical(grid):
    return min(str(s) for s in symmetries(grid))


def to_grid(mask, n):
    return [[1 if mask[r * n + c] == FILLED else 0 for c in range(n)] for r in range(n)]


def to_mask(grid):
    return [FILLED if v else EMPTY for row in grid for v in row]


def playable(grid):
    n = len(grid)
    return all(any(row) for row in grid) and all(any(grid[r][c] for r in range(n)) for c in range(n))


def is_unique(grid):
    rows, cols = clues_of(grid)
    return solve_count(rows, cols, 2) == 1


def parse(art):
    return [[1 if ch == "#" else 0 for ch in row] for row in art]


def fix_unique(name, grid):
    """Return (grid, flipped_cells). Flips the fewest squares that make the design unique."""
    if playable(grid) and is_unique(grid):
        return grid, []
    n = len(grid)

    def filled_neighbours(r, c):
        return sum(1 for dr, dc in ((1, 0), (-1, 0), (0, 1), (0, -1))
                   if 0 <= r + dr < n and 0 <= c + dc < n and grid[r + dr][c + dc])

    # Prefer edits that read as part of the object: fill a notch next to it
    # (empty square with 2+ filled neighbours) or trim a tip (filled square
    # with at most one filled neighbour). Corner specks are tried last.
    def rank(cell):
        r, c = cell
        nb = filled_neighbours(r, c)
        if grid[r][c] == 0:
            return (0 if nb >= 2 else 2, -nb)
        return (1 if nb <= 1 else 2, nb)

    cells = sorted(((r, c) for r in range(n) for c in range(n)), key=rank)
    for k in (1, 2):
        for combo in combinations(cells, k):
            g = [row[:] for row in grid]
            for r, c in combo:
                g[r][c] = 1 - g[r][c]
            if playable(g) and is_unique(g):
                print("adjusted %s: flipped %s" % (name, list(combo)), file=sys.stderr)
                for row in g:
                    print("    " + "".join("#" if v else "." for v in row), file=sys.stderr)
                return g, list(combo)
    raise SystemExit("no unique variant within 2 flips: " + name)


def gd_ints(values):
    return "[" + ",".join(str(v) for v in values) + "]"


def gd_clues(clues):
    return "[" + ",".join(gd_ints(c) for c in clues) + "]"


def verify(name, n, rows, cols, mask):
    """Independent re-check of one stored board: clues, mask, exact uniqueness."""
    assert len(rows) == n and len(cols) == n, name
    assert all(v in (FILLED, EMPTY) for v in mask), name
    grid = to_grid(mask, n)
    assert clues_of(grid) == (rows, cols), "clues do not match mask: " + name
    assert all(rows) and all(cols), "empty clue: " + name
    assert solve_count(rows, cols, 2) == 1, "not unique: " + name


UNSOLVED_ROUNDS = 9          # sentinel: line logic alone does not finish the board
BREATHER_POS = (9, 18, 27, 36, 45, 54)   # 1-based play positions (brief: every 8-10)


def _forced_line(clue, known):
    """Mirror of hints.gd _forced: value each square takes in every arrangement
    of `clue` that agrees with the marks known so far (0 when not forced)."""
    n = len(known)
    can_fill = [False] * n
    can_cross = [False] * n
    for mask in range(1 << n):
        pattern = [FILLED if (mask >> j) & 1 else EMPTY for j in range(n)]
        if any(known[j] and known[j] != pattern[j] for j in range(n)):
            continue
        if runs(pattern) != list(clue):
            continue
        for j in range(n):
            if pattern[j] == FILLED:
                can_fill[j] = True
            else:
                can_cross[j] = True
    return [FILLED if can_fill[j] and not can_cross[j]
            else EMPTY if can_cross[j] and not can_fill[j] else 0 for j in range(n)]


def line_rounds(rows, cols):
    """Passes of line-by-line deduction (all rows, then all columns) from a blank
    board until every square is known. None if line logic stalls first."""
    n = len(rows)
    grid = [[0] * n for _ in range(n)]
    for rnd in range(1, 2 * n * n + 1):
        changed = False
        for r in range(n):
            forced = _forced_line(rows[r], grid[r][:])
            for c in range(n):
                if forced[c] and grid[r][c] != forced[c]:
                    grid[r][c] = forced[c]
                    changed = True
        for c in range(n):
            forced = _forced_line(cols[c], [grid[r][c] for r in range(n)])
            for r in range(n):
                if forced[r] and grid[r][c] != forced[r]:
                    grid[r][c] = forced[r]
                    changed = True
        if all(v for row in grid for v in row):
            return rnd
        if not changed:
            return None
    return None


def difficulty(entry):
    """Score per board: size band first, then line rounds, then clue runs.
    Score = n*1000 + rounds*100 + clue_runs (lower is easier)."""
    n, _, rows, cols, _ = entry
    rounds = line_rounds(rows, cols)
    rounds = UNSOLVED_ROUNDS if rounds is None else min(rounds, UNSOLVED_ROUNDS)
    clue_runs = sum(len(c) for c in rows + cols)
    return n * 1000 + rounds * 100 + clue_runs


def breather_order(entries):
    """Fixed permutation of the 60 boards. Board 1 is the easiest 5x5 board by score.
    Inside each size band, the easiest remaining boards are reserved for the
    breather slots; the rest are placed in ascending score. Boards are never
    changed, only moved."""
    scores = [difficulty(e) for e in entries]
    first = min((i for i, e in enumerate(entries) if e[0] == 5), key=lambda i: (scores[i], i))
    order = [first]
    for n in (5, 6):
        members = [i for i, e in enumerate(entries) if e[0] == n and i != first]
        members.sort(key=lambda i: (scores[i], i))
        band_pos = [p for p in range(len(entries)) if entries[p][0] == n]
        hi = band_pos[-1] + 1  # 1-based play position of the band's last board
        slots = [p for p in BREATHER_POS if len(order) < p <= hi]
        reserved = members[:len(slots)]
        pool = members[len(slots):]
        for p in range(len(order) + 1, hi + 1):
            if p in slots:
                order.append(reserved.pop(0))
            else:
                order.append(pool.pop(0))
    assert sorted(order) == list(range(len(entries))), "not a permutation"
    return [entries[i] for i in order], [scores[i] for i in order]


def breather_report(scores):
    """(position, score, prior-4 average, next score, ok) for each breather slot.
    Across the 5x5 to 6x6 boundary the prior-4 window contains 5x5 boards, so
    size-first scores cannot pass there; those rows report ok=False."""
    out = []
    for p in BREATHER_POS:
        i = p - 1
        prior = scores[max(0, i - 4):i]
        avg = sum(prior) / len(prior)
        nxt = scores[i + 1] if i + 1 < len(scores) else None
        ok = scores[i] < avg and (nxt is None or scores[i] < nxt)
        out.append((p, scores[i], avg, nxt, ok))
    return out


def main():
    entries = []
    seen = set()
    for item in ORIGINAL:
        n = len(item["rows"])
        verify(item["name"], n, item["rows"], item["cols"], item["mask"])
        seen.add(canonical(to_grid(item["mask"], n)))
        entries.append((n, item["name"], item["rows"], item["cols"], item["mask"]))

    for n, designs in BANDS:
        band = []
        for name, art in designs:
            assert len(art) == n and all(len(row) == n for row in art), "bad shape: " + name
            grid, _ = fix_unique(name, parse(art))
            key = canonical(grid)
            assert key not in seen, "duplicate picture under symmetry: " + name
            seen.add(key)
            rows, cols = clues_of(grid)
            band.append((sum(len(c) for c in rows + cols), name, rows, cols, to_mask(grid)))
        # Easier pictures first inside each size band: fewer clue runs.
        band.sort(key=lambda e: e[0])
        for _, name, rows, cols, mask in band:
            entries.append((n, name, rows, cols, mask))

    names = [e[1] for e in entries]
    assert len(set(names)) == len(names), "duplicate names"
    for n, name, rows, cols, mask in entries:
        verify(name, n, rows, cols, mask)
    assert len(entries) == 60, "expected 60 boards"
    assert all(e[0] == 5 for e in entries[:25]) and all(e[0] == 6 for e in entries[25:]), "ramp"

    entries, scores = breather_order(entries)
    for p, score, avg, nxt, ok in breather_report(scores):
        print("breather %2d score=%d prior4_avg=%.0f next=%s ok=%s"
              % (p, score, avg, nxt, ok), file=sys.stderr)
    assert all(e[0] == 5 for e in entries[:25]) and all(e[0] == 6 for e in entries[25:]), "ramp after order"

    lines = [
        "extends RefCounted",
        "## Nonogram Canvas board data, 60 boards in play order.",
        "## GENERATED by tools/levelgen/nonogram-canvas.py. Do not hand-edit.",
        "## Boards 1-25 are 5x5 (1-6 original); boards 26-60 are 6x6.",
        "## Order: breather_order() in the generator (size band, then line rounds).",
        "## mask is row-major: 1 = filled, 2 = empty.",
        "const FIXTURES:Array=[",
    ]
    for n, name, rows, cols, mask in entries:
        lines.append('\t{"name":"%s","rows":%s,"cols":%s,"mask":%s},'
                     % (name, gd_clues(rows), gd_clues(cols), gd_ints(mask)))
    lines.append("]")
    text = "\n".join(lines) + "\n"
    if "--write" in sys.argv[1:]:
        target = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                              "games", "nonogram-canvas", "scripts", "level_data.gd")
        with open(target, "w", encoding="utf-8") as handle:
            handle.write(text)
        print("wrote %s" % os.path.normpath(target), file=sys.stderr)
    else:
        sys.stdout.write(text)
    print("verified boards=%d" % len(entries), file=sys.stderr)


if __name__ == "__main__":
    main()
