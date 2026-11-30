#!/usr/bin/env python3
"""Generate and verify Nonogram Canvas boards (stdlib only, deterministic).

Writes GDScript to stdout for games/nonogram-canvas/scripts/level_data.gd:
  - a pool of hand-designed pictures (5x5 and 6x6), each checked for a unique
    solution, line-logic solvability and symmetry-distinctness;
  - 130 boards in play order: boards 1-60 are 5x5, boards 61-130 are 6x6, chosen
    and ordered by schedule() so every board introduces at most one idea and
    ideas keep arriving (see IDEAS and BREATHERS).
Boards are capped at 6x6 so that 16 px clue text fits beside 44+ px squares
inside the 414 px phone width (7x7 would need a layout change; not done).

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
  python3 tools/levelgen/nonogram-canvas.py --fresh SEED [--count N] [--out PATH]
      (QA checklist L8) up to N new boards (default 20, 5x5 and 6x6) from SEED. Each board
      is a hand-drawn picture from RESERVE_PICTURES, taken in an order shuffled by the seed.
      It must pass the same checks as a shipped board (playable, unique solution, line-logic
      solvable, distinct under symmetry from shipped boards) and verify(). Writes nothing under
      games/; --out PATH writes JSON to that path only. The art is not reviewed: check the
      pictures before use.
"""
import argparse
import json
import os
import random
import re
import sys
import time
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
    assert solve_count(rows, cols, 2) == 1, "not unique: " + name



# ---------------------------------------------------------------------------
# Round 2 (130 boards): extra hand-designed pictures. Checked strictly: a new
# picture must have a unique solution as drawn (no flips) and be solvable by
# line logic, otherwise it is reported and left out of the pool.
NEW_DESIGNS_5 = [
    ("Arrow", ["..#..", ".###.", "#####", "..#..", "..#.."]),
    ("Ring", [".###.", "#...#", "#...#", "#...#", ".###."]),
    ("Window", ["#####", "#.#.#", "#####", "#.#.#", "#####"]),
    ("Chair", ["#....", "#....", "#####", "#.#.#", "#.#.#"]),
    ("Vase", ["#...#", ".###.", "..#..", ".###.", "#####"]),
    ("Plus", ["..#..", "..#..", "#####", "..#..", "..#.."]),
    ("Music Note", ["..##.", "..#.#", "..#..", ".##..", "##..."]),
    ("Top Hat 5", ["..#..", ".###.", ".###.", "#####", "....."]),
    ("Smiley", ["#...#", "#...#", ".....", "#...#", ".###."]),
    ("Rocket", ["..#..", ".###.", ".###.", "#.#.#", "#...#"]),
    ("Envelope", ["#####", "##.##", "#.#.#", "#...#", "#####"]),
    ("Lightning", ["...##", "..##.", ".####", "##...", "#...."]),
    ("Diamond", ["..#..", ".###.", "#####", ".###.", "..#.."]),
    ("Lock", [".###.", "#...#", "#####", "#.#.#", "#####"]),
    ("Tulip", ["#.#.#", "#.#.#", "#####", ".###.", "..#.."]),
    ("Glass", ["#####", "#...#", ".###.", "..#..", "..#.."]),
    ("Stairs", ["....#", "...##", "..###", ".####", "#####"]),
    ("Flag", ["#....", "#####", "#####", "#....", "#...."]),
    ("Trophy", ["#####", "#####", ".###.", "..#..", ".###."]),
    ("Little Ghost", [".###.", "#####", "#.#.#", "#####", "#.#.#"]),
    ("Gift", ["#####", "#.#.#", "#####", "#...#", "#####"]),
    ("Mountain", ["..#..", ".###.", "#####", "#####", "#.#.#"]),
    ("Bridge", [".....", "#####", "#.#.#", "#.#.#", "#.#.#"]),
    ("Frog", ["#.#.#", "#####", "#####", ".###.", "#...#"]),
    ("Duck", ["..##.", ".###.", "#####", ".###.", "....."]),
    ("Bird", ["..##.", ".####", "##.##", "..#..", ".#..."]),
    ("Cup", ["#####", ".###.", ".###.", "..#..", "....."]),
    ("Lamp", ["..#..", ".###.", "..#..", "..#..", "#####"]),
    ("Heart Two", ["##.##", "#####", "#####", ".###.", "..#.."]),
    ("Pot", ["#####", "#.#.#", "#####", ".###.", "..#.."]),
    ("Pawn", ["..#..", ".###.", "..#..", ".###.", "#####"]),
    ("Striped Bee", ["#.#.#", "#####", ".###.", "#####", "#.#.#"]),
    ("Tent", ["..#..", ".###.", "#.#.#", "#####", "#...#"]),
    ("Hourglass 5", ["#####", ".###.", "..#..", ".###.", "#####"]),
    ("Fence", ["#.#.#", "#####", "#.#.#", "#####", "#.#.#"]),
    ("Drop", ["..#..", ".###.", ".###.", "#####", ".###."]),
    ("Sailboat Two", ["..#..", "..##.", "..###", "#####", "....."]),
    ("Cross Tile", ["##.##", "##.##", ".....", "##.##", "##.##"]),
    ("Dog", ["##..#", "#####", "#.#.#", "#####", "#.#.#"]),
    ("Camera", [".###.", "#####", "#.#.#", "#####", "#####"]),
    ("Clock", ["#####", "#.#.#", "#.###", "#...#", "#####"]),
    ("Shell Five", ["#####", "#.#.#", "##.##", "#####", "#.#.#"]),
    ("Acorn Five", [".###.", "#####", "#####", ".#.#.", "..#.."]),
    ("Kite Five", ["..#..", ".###.", "..#..", "#####", "#...#"]),
    ("Hand Mirror", [".###.", "#...#", "#...#", ".###.", "..#.."]),
    ("Keyhole", [".###.", "#...#", "#.#.#", "#...#", ".###."]),
    ("Spade", ["..#..", ".###.", "#####", "#####", "..#.."]),
    ("Club", [".###.", "#.#.#", "#####", "..#..", ".###."]),
    ("Anchor Five", ["..#..", "#####", "..#..", "#...#", ".###."]),
    ("Ex Mark", ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"]),
    ("Stick Figure", ["..#..", "#.#.#", "..#..", ".#.#.", ".#.#."]),
    ("Hook", ["..###", "..#..", "..#..", "#.#..", ".#..."]),
    ("Small Tree", ["..#..", ".###.", "..#..", "..#..", "....."]),
    ("Frame", ["#####", "#...#", "#...#", "#...#", "#####"]),
    ("Crown Two", ["#.#.#", "#####", "#####", "#...#", "....."]),
    ("Cake", ["..#..", "#####", "#####", "#####", "#####"]),
    ("Leaf Small", ["..##.", ".####", "####.", "###..", "#...."]),
    ("Pyramid", ["..#..", ".###.", "#####", "#####", "....."]),
    ("Shield", ["#####", "#####", "#####", ".###.", "..#.."]),
    ("Moon Half", ["..###", ".##..", "##...", "##...", ".###."]),
    ("Dot Square", ["#####", "#...#", "#.#.#", "#...#", "#####"]),
    ("Cactus Small", ["..#..", "#.#.#", "#####", "..#..", "..#.."]),
    ("Hourglass Small", ["##.##", ".###.", "..#..", ".###.", "##.##"]),
    ("Tent Small", ["..#..", ".#.#.", "#...#", "#####", "#####"]),
    ("Question", ["###..", "..#..", ".#...", ".....", "..#.."]),
    ("Exclaim", ["..#..", "..#..", "..#..", ".....", "..#.."]),
    ("Cloud Small", [".##..", "#####", "#####", ".#.#.", "....."]),
    ("Sun Small", ["#.#.#", ".###.", "##.##", ".###.", "#.#.#"]),
    ("Flower Small", ["#.#.#", ".###.", "#####", ".###.", "..#.."]),
    ("Boat Small", ["..#..", "..#..", "#####", ".###.", "....."]),
    ("Pick", ["#####", "..#..", "..#..", "..#..", "..#.."]),
    ("Arch", ["..#..", ".#.#.", "#...#", "#...#", "#...#"]),
    ("Tower", ["#.#.#", "#####", "#.#.#", "#####", "#####"]),
    ("Ladder Five", ["#...#", "#####", "#...#", "#####", "#...#"]),
    ("Bow Tie", ["##.##", "#.#.#", "##.##", "#...#", "#...#"]),
    ("Flame", ["..#..", ".##..", ".###.", "##.#.", "#####"]),
    ("Sunset", ["#####", ".###.", "..#..", ".....", "#####"]),
    ("Eye Five", [".###.", "#.#.#", "#####", "#.#.#", ".###."]),
    ("Cross Hatch", ["#.#.#", "#####", "#.#.#", "#####", "#.#.#"]),
    ("Pot Small", ["#.#.#", "#####", "#####", ".###.", "....."]),
    ("Wave Small", ["##...", "#####", "...##", "#####", "##..."]),
    ("Fish Tail", ["#...#", ".###.", "#####", ".###.", "#...#"]),
    ("Pillow Five", ["#####", "##.##", "#####", "##.##", "#####"]),
]

NEW_DESIGNS_6 = [
    ("House Six", ["..##..", ".####.", "######", ".#..#.", ".#..#.", ".####."]),
    ("Tulip Six", [".#..#.", ".####.", ".####.", "..##..", "..##..", "..##.."]),
    ("Mountain Six", ["...#..", "..###.", ".#####", "#####.", "######", "######"]),
    ("Frog Six", ["##..##", "######", "######", ".####.", "#.##.#", "##..##"]),
    ("Penguin", [".####.", "######", "##..##", "######", "######", ".#..#."]),
    ("Candle Six", ["..##..", "..##..", "..##..", ".####.", ".####.", "######"]),
    ("Pawn Six", ["..##..", ".####.", "..##..", ".####.", "######", "######"]),
    ("Queen", ["..##..", "######", "..##..", "..##..", ".####.", "######"]),
    ("Crescent Six", ["..####", ".###..", "###...", "###...", ".###..", "..####"]),
    ("Staircase", ["....##", "...###", "..####", ".#####", "######", "######"]),
    ("Gift Six", ["##..##", "######", "##..##", "######", "######", "######"]),
    ("Dog Six", ["##..##", "######", "##..##", "######", ".####.", "#.##.#"]),
    ("Rabbit", ["#.##.#", "#.##.#", "######", "######", ".####.", ".#..#."]),
    ("Dolphin", ["...###", "..####", "######", ".#####", "##..##", "#....#"]),
    ("Ice Cream", [".####.", "######", ".#..#.", "..##..", "..##..", ".####."]),
    ("Car", ["..###.", ".#####", "######", "##..##", "######", "##..##"]),
    ("Pine", ["..##..", ".####.", "######", ".####.", "######", "..##.."]),
    ("Cross Six", ["..##..", "..##..", "######", "######", "..##..", "..##.."]),
    ("Heart Six", [".##.##", "######", "######", ".####.", "..##..", "......"]),
    ("Envelope Six", ["######", "#.##.#", "##..##", "#....#", "######", "......"]),
    ("Crab", ["#....#", ".####.", "######", "#.##.#", "#.##.#", "#....#"]),
    ("Sun Six", ["#.##.#", ".####.", "######", "######", ".####.", "#.##.#"]),
    ("Cloud Six", ["..##..", ".####.", "######", "######", "#.##.#", "......"]),
    ("Bottle", ["..##..", "..##..", ".####.", ".####.", ".####.", "######"]),
    ("Tree Six", ["..##..", ".####.", "######", "..##..", "..##..", "..##.."]),
    ("Fox", ["#....#", "##..##", "######", "#.##.#", "######", ".#..#."]),
    ("Pencil", ["....##", "...###", "..###.", ".###..", "###...", "##...."]),
    ("Anchor Six", ["..##..", "..##..", "######", "..##..", "#.##.#", ".####."]),
    ("Mushroom Six", [".####.", "######", "######", "..##..", "..##..", ".####."]),
    ("Rocket Six", ["..##..", ".####.", ".####.", "######", "#.##.#", "#.##.#"]),
    ("Turtle Two", ["..##..", ".####.", "######", "######", "#.##.#", "#....#"]),
    ("Shoe", ["..####", "..####", "######", "######", "######", "......"]),
    ("Kettle", ["..##..", "######", "#....#", "######", "######", ".####."]),
    ("Clover", [".##.##", "######", ".##.##", "..##..", "..##..", "......"]),
    ("Bowl", ["######", ".####.", "..##..", "......", "######", "..##.."]),
    ("Hat Six", ["..##..", "######", "######", "######", "######", "######"]),
    ("Cat Six", ["#.##.#", "######", "#.##.#", "######", "##..##", "######"]),
    ("Lamp Six", ["..##..", ".####.", "..##..", "..##..", "######", "######"]),
    ("Sprout", ["..##..", ".####.", "##..##", "..##..", "..##..", "..##.."]),
    ("Snowball", [".####.", "######", "######", ".####.", "..##..", "......"]),
    ("Wave", ["..##..", ".####.", "######", "##.###", "#.####", "######"]),
    ("Helmet", ["..####", ".#####", "######", "######", "##..##", "......"]),
    ("Bunny Bow", ["##..##", "######", "##..##", "..##..", "..##..", "......"]),
    ("Star Six", ["..##..", "..##..", "######", "######", ".#..#.", "##..##"]),
    ("Arrow Six", ["...##.", "..####", "######", "..####", "...##.", "...##."]),
    ("Diamond Six", ["..##..", ".####.", "######", "######", ".####.", "..##.."]),
    ("Frame Six", ["######", "#....#", "#....#", "#....#", "#....#", "######"]),
    ("Fern", ["..#..#", ".##.##", "######", ".####.", "..##..", "..##.."]),
    ("Bird Six", ["..##..", ".####.", "###.##", "######", "..##..", ".#..#."]),
    ("Kayak", ["..##..", ".####.", "######", "######", "######", ".####."]),
    ("Pillar", ["##..##", "##..##", "##..##", "######", "##..##", "######"]),
    ("Trophy Six", ["######", "######", ".####.", "..##..", "..##..", ".####."]),
    ("Potion", ["..##..", "..##..", ".####.", ".#..#.", ".#..#.", ".####."]),
    ("Igloo", ["..##..", ".####.", "######", "##..##", "##..##", "######"]),
    ("Feather", ["...#..", "..##..", ".###..", "..###.", "...###", "....##"]),
    ("Lantern Two", ["..##..", ".####.", "######", ".####.", ".####.", "######"]),
    ("Umbrella Six", ["..##..", "######", "######", "..##..", "..##..", ".#.#.."]),
    ("Acorn Two", ["..##..", ".####.", "######", "..##..", "######", ".####."]),
    ("Cupcake Two", ["..##..", "######", "######", "######", ".####.", ".####."]),
    ("Starfish", ["..##..", "..##..", "######", ".####.", "##..##", "#....#"]),
    ("Parasol", ["######", "######", "######", "..##..", "..##..", "..##.."]),
    ("Anvil", ["######", "######", ".####.", ".####.", "######", "######"]),
    ("Boot Six", ["..###.", "..###.", "..###.", "######", "######", "##...."]),
    ("Drum", ["######", "#.##.#", "######", "######", "#.##.#", "######"]),
    ("Mask", ["######", "##..##", "######", "#.##.#", "######", ".####."]),
    ("Ladybird Two", ["..##..", "######", "#.##.#", "######", "######", "#.##.#"]),
]


# Round 2: more recognisable pictures (checked strictly, as NEW_DESIGNS).
ROUND2_5 = [
    ("Cross Small", ["..#..", "..#..", "###..", "..#..", "..#.."]),
    ("Mountain Peak", ["..#..", ".###.", "#####", "#####", "....."]),
    ("Tall Tree", ["..#..", ".###.", "..#..", "..#..", "..#.."]),
    ("Spring Sprout", ["..#..", "..#..", ".#.#.", "#.#..", "..#.."]),
    ("Blossom", [".#.#.", "..#..", "#####", "..#..", ".#.#."]),
    ("Pinecone", ["..#..", ".###.", ".#.#.", "#####", "..#.."]),
    ("Rain Cloud", ["..#..", ".###.", "#####", "..#..", ".#.#."]),
    ("Snow Bird", ["..#..", ".###.", "..#..", "#.#.#", "....."]),
    ("Paper Plane", ["....#", "...##", "#####", "...##", "....#"]),
    ("Kite Small", ["..#..", ".###.", "..#..", "..#..", ".#..."]),
    ("Bucket", ["#...#", "#...#", "#####", ".###.", "....."]),
    ("Hammer Five", ["####.", "####.", "..#..", "..#..", "..#.."]),
    ("Wrench", ["##...", "#.#..", "##...", "..###", "..#.."]),
    ("Saucepan", ["..#..", ".###.", "#####", "#...#", ".###."]),
    ("Carrot Five", ["..#..", ".###.", "..##.", ".##..", "##..."]),
    ("Beetle", [".#.#.", "#####", "##.##", "#####", ".#.#."]),
    ("Rabbit Head", ["#.#.#", "#.#.#", ".###.", "#####", ".#.#."]),
    ("Owl Small", [".###.", "#.#.#", "#####", ".###.", "..#.."]),
    ("Fish Small", ["..##.", "#####", "..###", "#####", "..##."]),
    ("Snake", ["##...", "..##.", "..##.", ".##..", "##..."]),
    ("Lighthouse Small", ["..#..", ".###.", "..#..", ".###.", "#####"]),
    ("Pot Plant", [".#.#.", "#####", "#####", ".###.", "..#.."]),
    ("Bird Flying", ["##...", ".###.", "..###", "...##", "....."]),
    ("Acorn Small", ["..#..", ".###.", "#####", ".###.", "..#.."]),
    ("Ankle Sock", [".##..", ".##..", ".###.", "###..", "###.."]),
    ("Lamp Small", ["..#..", ".#.#.", "..#..", ".###.", ".###."]),
    ("Glove", [".#.#.", ".####", "#####", ".###.", ".###."]),
    ("Key Small", ["##...", "#.###", "##.#.", ".....", "##..."]),
    ("Ball", [".###.", "#####", "#####", "#####", ".###."]),
    ("Dice", ["#####", "#.#.#", "#...#", "#.#.#", "#####"]),
    ("Ladybird Small", [".#.#.", "#####", "#.#.#", "#####", "..#.."]),
    ("Hat Small", ["..#..", ".###.", "#####", ".....", "#####"]),
    ("Tulip Small", ["#...#", ".#.#.", "..#..", ".###.", "..#.."]),
    ("Drum Small", ["#####", "#...#", "#.#.#", "#...#", "#####"]),
    ("Bolt", ["..##.", ".##..", "#####", "..##.", ".##.."]),
    ("Anchor Small", ["..#..", "#####", "..#..", "#...#", ".###."]),
    ("Leaf Two", ["...##", "..###", ".###.", "###..", "##..."]),
    ("Star Small", ["..#..", "#####", ".###.", ".#.#.", "#...#"]),
    ("Ship Wheel", [".###.", "#.#.#", "#####", "#.#.#", ".###."]),
    ("Thumb Up", ["..#..", ".##..", "#####", "##...", "#...."]),
]

ROUND2_6 = [
    ("Tulip Bud", ["..##..", ".####.", ".####.", "..##..", "..##..", "..##.."]),
    ("Daisy", [".#..#.", "######", ".#..#.", "..##..", "..##..", "......"]),
    ("Pine Small", ["..##..", ".####.", "######", ".####.", "######", "..##.."]),
    ("Mushroom Cap", [".####.", "######", "######", "..##..", "..##..", "..##.."]),
    ("Cactus Tall", ["..##..", "..##..", "#.##.#", "######", "..##..", "..##.."]),
    ("Rose", [".####.", "######", "#.##.#", "######", ".####.", "..##.."]),
    ("Cat Sitting", [".#..#.", ".####.", "######", "#.##.#", "######", ".####."]),
    ("Chick", [".##...", ".####.", "######", "######", ".####.", "..##.."]),
    ("Hammer Head", ["..#...", ".####.", ".####.", "..#...", "..#...", "..#..."]),
    ("Shovel", ["..##..", "..##..", "..##..", ".####.", "..##..", "..##.."]),
    ("Spoon", [".####.", ".####.", "..##..", "..##..", "..##..", "..##.."]),
    ("Fork", ["..#.#.", "..#.#.", "######", "..##..", "..##..", "..##.."]),
    ("Lightbulb", ["..##..", ".####.", ".####.", ".####.", "..##..", "..##.."]),
    ("Tall Vase", [".####.", "..##..", "..##..", ".####.", "######", "......"]),
    ("Ring Six", [".####.", "##..##", "#....#", "#....#", "##..##", ".####."]),
    ("Mug", [".####.", "######", "#....#", "#....#", "######", ".####."]),
    ("Hut Round", ["..##..", ".####.", "######", ".#..#.", ".#..#.", ".####."]),
    ("Lemon", ["..##..", ".####.", "######", "######", "######", ".####."]),
    ("Bread Loaf", [".####.", "######", "######", "######", "######", ".####."]),
    ("Turtle Shell", [".####.", "######", "#.##.#", "######", ".####.", "......"]),
    ("Penguin Two", [".####.", "######", "##..##", "######", "######", ".#..#."]),
    ("Lamp Post", ["..##..", ".####.", "..##..", "..##..", "..##..", ".####."]),
    ("Barn Round", ["..##..", ".####.", "######", "#.##.#", "#.##.#", "######"]),
    ("Carrot Six", ["..##..", "..##..", ".####.", ".####.", "..##..", "..#..."]),
    ("Radish", ["..##..", ".####.", "######", ".####.", "..##..", "..#..."]),
    ("Strawberry", ["..##..", ".####.", "######", "######", ".####.", "..##.."]),
    ("Bell Ring", ["..##..", ".####.", ".####.", "######", "######", "..##.."]),
    ("Egg Cup", [".####.", "######", "######", "######", ".####.", "......"]),
    ("Frog Round", [".#..#.", "######", "######", "######", "#.##.#", "##..##"]),
    ("Snail Shell", ["..###.", ".#####", "######", "##.###", "######", ".####."]),
    ("Hedgehog", ["..#.#.", ".#####", "######", "######", "#.#.#.", "......"]),
    ("Chicken Head", [".##...", ".####.", "######", "######", ".####.", ".#.#.."]),
    ("Bird Perched", ["..##..", ".####.", "..##..", "..##..", ".####.", ".#..#."]),
    ("Acorn Six", ["..##..", ".####.", "######", "..##..", ".####.", "..##.."]),
    ("Wagon Round", ["..####", ".#####", "######", "######", ".#..#.", ".#..#."]),
    ("Kettle Round", ["..##..", "######", "#....#", "######", "######", ".####."]),
    ("Balloon Pair", ["..##..", ".####.", "######", ".####.", "..##..", "..##.."]),
    ("Snowman Hat", ["..##..", ".####.", "..##..", ".####.", "######", ".####."]),
    ("Pear Round", ["...##.", "..##..", ".####.", "######", "######", ".####."]),
    ("Apple Six", ["..#.#.", ".####.", "######", "######", ".####.", "..##.."]),
    ("Peach", ["...##.", "..####", ".#####", "######", ".####.", "..##.."]),
    ("Mouse Ear", [".####.", "######", "#.##.#", "######", "######", ".####."]),
    ("Dolphin Leap", ["...###", "..####", ".#####", "######", "##..##", "#....#"]),
    ("Crab Round", [".#..#.", ".####.", "######", "#.##.#", "######", "#.##.#"]),
    ("Beetle Six", ["..##..", ".####.", "######", "######", "#.##.#", ".####."]),
    ("Clam", [".####.", "######", "######", "##..##", "######", ".####."]),
    ("Pumpkin Tall", [".####.", "######", "######", "######", "######", ".####."]),
    ("Tree Round", ["..##..", ".####.", "######", ".####.", "..##..", "..##.."]),
    ("Bush", [".####.", "######", "######", "######", "######", "..##.."]),
    ("Cloud Round", [".###..", "######", "######", "######", ".####.", "......"]),
    ("Umbrella Round", ["..##..", ".####.", "######", "..##..", "..##..", ".#.#.."]),
    ("Anchor Round", ["..##..", "..##..", "######", "..##..", "#.##.#", ".####."]),
    ("Cupcake Round", ["..##..", "######", "######", "######", ".####.", ".#..#."]),
    ("Sailboat Six", ["...##.", "..###.", ".####.", "######", ".####.", "......"]),
    ("Glass Round", [".####.", "#....#", ".####.", "..##..", "..##..", ".####."]),
    ("Flower Pot", ["..##..", ".####.", "######", ".####.", "#.##.#", "######"]),
]


ROUND2_5B = [
    ("Shell Small", [".###.", "#####", "#.#.#", "#####", ".###."]),
    ("Clover Small", [".#.#.", "#####", ".#.#.", "#####", "..#.."]),
    ("Mitten Five", ["..##.", ".####", "#####", "#####", "#...."]),
    ("Turnip", ["..#..", ".###.", "#####", "#####", ".###."]),
    ("Cherry", ["...#.", "..#..", ".#.#.", "##.##", ".###."]),
    ("Bell Two", ["..#..", ".###.", "#####", "..#..", "....."]),
    ("Tulip Cup", ["#...#", "#...#", "#####", ".###.", "..#.."]),
    ("Watch", [".###.", "#.#.#", "#.###", "#...#", ".###."]),
    ("Ghost Small", ["##.##", "#####", "#.#.#", "#####", "#.#.#"]),
    ("Duckling", ["..##.", ".###.", "#####", ".###.", "..#.."]),
    ("Pie", ["#####", "#####", "#.#.#", "#####", "#####"]),
    ("Sunflower", [".#.#.", "#####", ".###.", "#####", ".#.#."]),
    ("Mushroom Small", [".###.", "#####", "..#..", "..#..", ".###."]),
    ("Pear Five", ["...#.", "..##.", ".###.", "#####", ".###."]),
    ("Bee Round", [".###.", "#####", "#.#.#", "#####", ".###."]),
    ("Pumpkin Five", [".###.", "#####", "#####", "#####", ".###."]),
    ("Hedge", ["#.#.#", "#####", "##.##", "#####", "#.#.#"]),
    ("Gate", ["#####", "#.#.#", "#####", "#.#.#", "#.#.#"]),
    ("Chimney", ["..##.", "..##.", "#####", "#.#.#", "#####"]),
    ("Cloud Dot", [".###.", "#####", "..#..", ".....", "..#.."]),
    ("Thimble", [".###.", "#.#.#", "#####", "#####", "#####"]),
    ("Cupcake Small", ["..#..", "#####", ".###.", ".###.", "#####"]),
    ("Moon Round", ["..###", ".###.", "###..", "###..", ".###."]),
    ("Heart Wide", [".##.#", "#####", "#####", ".###.", "..#.."]),
    ("Potted", ["..#..", "#####", ".###.", ".###.", "#.#.#"]),
    ("Seed", ["..#..", ".###.", "#####", ".###.", "..#.."]),
]


ROUND2_5C = [
    ("Thick Cross", ["..#..", "#####", "#####", "#####", "..#.."]),
    ("Heart Thick", [".#.#.", "#####", "#####", ".###.", "..#.."]),
    ("Kettle Five", [".###.", "#####", "#####", "#.#.#", "#####"]),
    ("Sun Thick", ["#.#.#", "#####", "#####", "#####", "#.#.#"]),
    ("Lamp Thick", ["..#..", ".###.", "#####", ".###.", ".###."]),
    ("Boat Thick", ["..#..", "#####", "#####", "#####", "#####"]),
    ("Biscuit", [".###.", "#####", "##.##", "#####", ".###."]),
    ("Snow Pile", ["..#..", ".###.", "#####", "#####", "#####"]),
    ("Bagel", [".###.", "#...#", "#####", "#...#", ".###."]),
    ("Dumpling", [".###.", "#####", "#####", ".###.", "..#.."]),
    ("Stone", ["..##.", ".####", "#####", "####.", ".##.."]),
    ("Mound", ["..#..", ".###.", "#####", "#####", "#####"]),
    ("Tomato", [".###.", "#####", "#####", "#####", ".###."]),
    ("Pebble Pair", [".#.#.", "#####", "#####", ".###.", "....."]),
    ("Hill Tree", ["..#..", ".###.", "#####", "..#..", "..#.."]),
    ("Plum", ["..#..", ".###.", "#####", "#####", ".###."]),
    ("Egg Five", [".###.", "#####", "#####", "#####", ".###."]),
    ("Fat Fish", ["..#..", ".####", "#####", ".####", "..#.."]),
    ("Pinwheel", ["#.###", "##.##", "#####", "##.##", "###.#"]),
    ("Beehive", [".###.", "#####", "#.#.#", "#####", "#####"]),
]


ROUND2_5F = [
    ("Plus Thin", ["..#..", "..#..", "#####", "..#..", "..#.."]),
    ("Pennant", ["#####", ".###.", "..#..", "..#..", "..#.."]),
    ("Lantern Thin", ["..#..", ".###.", "..#..", ".###.", "#####"]),
    ("Anchor Thin", ["..#..", "#####", "..#..", "..#..", ".###."]),
    ("Arrow Thin", ["..#..", ".###.", "#####", "..#..", "..#.."]),
    ("Sword", ["..#..", "..#..", "..#..", "#####", "..#.."]),
    ("Little Bell", ["..#..", ".###.", ".###.", "#####", "....."]),
    ("Tall Flame", ["..#..", ".###.", ".###.", "..#..", "....."]),
    ("Wedge", ["#....", "##...", "###..", "####.", "#####"]),
]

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


# Ideas (tags computed from the clues only, see tags_of). Each entry is
# (tag, earliest 1-based board that may introduce it). Ideas arrive in this order.
# Earliest board that may introduce each idea (late ideas are held back).
# Ideas. The core is line logic: "overlap" (a clue alone fixes some filled squares,
# full lines included) is board 1's only idea. Every other idea is introduced at a fixed
# board (INTRO), so boards between introductions carry only ideas already seen.
INTRO = {
    1: "overlap",
    2: "long_block",
    12: "dense",
    22: "edge_filled",
    32: "three_block",
    42: "zero_line",
    52: "sparse",
    61: "size6",
    73: "wide_block",
    85: "paired_blocks",
    97: "several_rounds",
    109: "corner",
    118: "hollow",
}
IDEA_NAMES = {
    "overlap": "a clue alone fixes some filled squares (core line logic)",
    "zero_line": "an empty line (clue 0)",
    "three_block": "a line with three blocks",
    "edge_filled": "an end square is fixed by a clue that is not a full line",
    "dense": "a dense picture (60 % or more filled)",
    "size6": "a 6x6 board",
    "long_block": "a block of four or more squares",
    "sparse": "a sparse picture (30 % or less filled)",
    "wide_block": "a block of five or more squares",
    "paired_blocks": "a line with two blocks of two or more",
    "hollow": "the centre squares are empty",
    "several_rounds": "line logic needs three passes",
    "corner": "a corner square is filled (6x6 only)",
}
N_BOARDS = 130
N_5X5 = 60
BREATHERS = [9 * k for k in range(1, 15)]   # 9, 18, ..., 126


def tags_of(grid, rows, cols, rounds):
    """Ideas a board uses, from its clues (and grid for the picture ideas and rounds).
    Mirrors scripts/level_plan.gd ideas_in()."""
    n = len(rows)
    tags = set()
    if n == 6:
        tags.add("size6")
    filled = sum(sum(r) for r in rows)
    if 10 * filled >= 6 * n * n:
        tags.add("dense")
    if 10 * filled <= 3 * n * n:
        tags.add("sparse")
    for clue in rows + cols:
        if not clue:
            tags.add("zero_line")
            continue
        full = clue == [n]
        if len(clue) >= 3:
            tags.add("three_block")
        if len(clue) == 2 and min(clue) >= 2:
            tags.add("paired_blocks")
        if not full and max(clue) >= 4:
            tags.add("long_block")
        if not full and max(clue) >= 5:
            tags.add("wide_block")
        forced = _forced_line(clue, [0] * n)
        if any(v == FILLED for v in forced):
            tags.add("overlap")
        if not full and (forced[0] == FILLED or forced[-1] == FILLED):
            tags.add("edge_filled")
    if n == 6 and any(grid[r][c] for r, c in ((0, 0), (0, n - 1), (n - 1, 0), (n - 1, n - 1))):
        tags.add("corner")
    mid = [n // 2 - 1, n // 2] if n % 2 == 0 else [n // 2]
    if all(not grid[r][c] for r in mid for c in mid):
        tags.add("hollow")
    if rounds >= 3:
        tags.add("several_rounds")
    return frozenset(tags)


def difficulty_of(n, rounds, rows, cols, tags):
    """Score per board (lower is easier): size band first, then line rounds, then clue runs,
    then 20 per idea the board uses. Score = n*1000 + rounds*100 + clue_runs + 20*ideas."""
    clue_runs = sum(len(c) for c in rows + cols)
    return n * 1000 + min(rounds, 9) * 100 + clue_runs + 20 * len(tags)


def build_pool():
    """Every candidate picture that is unique, line-solvable and distinct."""
    pool = []
    seen = set()
    rejected = []

    def add(name, grid, strict_note):
        n = len(grid)
        rows, cols = clues_of(grid)
        rounds = line_rounds(rows, cols)
        if rounds is None:
            rejected.append("%s: not solvable by line logic" % name)
            return
        if solve_count(rows, cols, 2) != 1:
            rejected.append("%s: not unique" % name)
            return
        key = canonical(grid)
        if key in seen:
            rejected.append("%s: duplicate picture under symmetry" % name)
            return
        seen.add(key)
        mask = to_mask(grid)
        verify(name, n, rows, cols, mask)
        tags = tags_of(grid, rows, cols, rounds)
        pool.append({"name": name, "n": n, "rows": rows, "cols": cols, "mask": mask,
                     "rounds": rounds, "tags": tags,
                     "score": difficulty_of(n, rounds, rows, cols, tags)})

    for item in ORIGINAL:
        n = len(item["rows"])
        grid = to_grid(item["mask"], n)
        rows, cols = clues_of(grid)
        verify(item["name"], n, rows, cols, item["mask"])
        rounds = line_rounds(rows, cols)
        if rounds is None:
            rejected.append("%s: not solvable by line logic" % item["name"])
            continue
        seen.add(canonical(grid))
        pool.append({"name": item["name"], "n": n, "rows": rows, "cols": cols,
                     "mask": item["mask"], "rounds": rounds,
                     "tags": tags_of(grid, rows, cols, rounds),
                     "score": difficulty_of(n, rounds, rows, cols, tags_of(grid, rows, cols, rounds))})

    for n, designs in BANDS:
        for name, art in designs:
            grid, _ = fix_unique(name, parse(art))
            add(name, grid, "flip")
    for n, designs in ((5, NEW_DESIGNS_5 + ROUND2_5 + ROUND2_5B + ROUND2_5C + ROUND2_5F), (6, NEW_DESIGNS_6 + ROUND2_6)):
        for name, art in designs:
            assert len(art) == n and all(len(row) == n for row in art), "bad shape: " + name
            grid = parse(art)
            if not any(any(row) for row in grid):
                rejected.append("%s: blank picture" % name)
                continue
            add(name, grid, "strict")
    names = [p["name"] for p in pool]
    assert len(set(names)) == len(names), "duplicate names"
    return pool, rejected


def breather_slots(n):
    return [p for p in BREATHERS if (p <= N_5X5) == (n == 5)]


def reserve_breathers(pool):
    """Each breather slot gets its own reserved board: the easiest board of its band whose
    ideas are all introduced by that slot (so it can sit there). Returns the reserved names."""
    reserved = set()
    stage = set()
    for p in range(1, N_BOARDS + 1):
        stage |= {INTRO[p]} if p in INTRO else set()
        if p not in BREATHERS:
            continue
        n = 5 if p <= N_5X5 else 6
        # Keep the plain overlap-only boards for the first stage: a later breather takes
        # an easy board that already carries a later idea (its score still dips).
        cands = sorted((c for c in pool if c["n"] == n and c["name"] not in reserved
                        and c["tags"] <= stage
                        and (p <= 9 or c["tags"] - {"overlap"})),
                       key=lambda c: (c["score"], c["name"]))
        if cands:
            reserved.add(cands[0]["name"])
    return reserved


def schedule_random(pool, rng, reserved):
    """One randomised pass. Board p may add only INTRO[p] (if any); every other tag must
    already be seen. Breather boards come from the reserved easiest boards of their band;
    other boards never use reserved ones. None if the pass gets stuck."""
    seen = set()
    used = set()
    order = []
    for p in range(1, N_BOARDS + 1):
        n = 5 if p <= N_5X5 else 6
        req = INTRO.get(p)
        eligible = []
        for c in pool:
            if c["name"] in used or c["n"] != n:
                continue
            if (p in BREATHERS) != (c["name"] in reserved):
                continue
            new = c["tags"] - seen
            if req is None:
                if new:
                    continue
            elif not (new <= {req}) or (req not in c["tags"] and p > 1):
                continue
            eligible.append((c, new))
        if not eligible:
            return None
        key = lambda x: x[0]["score"]
        if p == 1:
            pick = min(eligible, key=lambda x: (key(x), x[0]["name"]))
        else:
            pick = rng.choice(sorted(eligible, key=key)[: min(6, len(eligible))])
        board, new = pick
        used.add(board["name"])
        seen |= new
        order.append((board, sorted(new)))
    return order


def search_plan(pool, tries=4000, seed=7):
    """Randomised search over plans (deterministic for a fixed seed)."""
    import random
    rng = random.Random(seed)
    reserved = reserve_breathers(pool)
    best = None
    for _ in range(tries):
        order = schedule_random(pool, rng, reserved)
        if order is None:
            continue
        problems, _ = check_plan(order)
        if not problems:
            return order
        if best is None or len(problems) < len(best[0]):
            best = (problems, order)
    if best is None:
        raise SystemExit("no complete schedule found")
    print("best effort: " + "; ".join(best[0]), file=sys.stderr)
    return best[1]


def check_plan(order):
    """Mirror of tests/test_level_plan.gd and test_breathers.gd."""
    problems = []
    if not all(len(order[0][0]["tags"]) <= len(o[0]["tags"]) for o in order):
        problems.append("board 1 does not have the fewest ideas")
    seen = set()
    adds = []
    for i, (board, new) in enumerate(order):
        if len(new) > 1:
            problems.append("board %d adds %d ideas" % (i + 1, len(new)))
        if new:
            adds.append(i + 1)
        seen |= set(new)
    if not adds or adds[0] > 12:
        problems.append("first new idea after board 12")
    if len(adds) < 2 or adds[1] not in (2, 3):
        problems.append("the first new idea after board 1 must come on board 2 or 3")
    for a, b in zip(adds, adds[1:]):
        if b - a > 12:
            problems.append("gap %d -> %d" % (a, b))
    if adds and adds[-1] < N_BOARDS - 12:
        problems.append("last idea at board %d" % adds[-1])
    if len(seen) != len(IDEA_NAMES):
        problems.append("ideas used %d of %d" % (len(seen), len(IDEA_NAMES)))
    for p in BREATHERS:
        i = p - 1
        prior = [order[j][0]["score"] for j in range(max(0, i - 4), i)
                 if order[j][0]["n"] == order[i][0]["n"]]
        nxt = order[i + 1][0]["score"] if i + 1 < len(order) else None
        if not prior or not (order[i][0]["score"] < sum(prior) / len(prior)
                             and (nxt is None or order[i][0]["score"] < nxt)):
            problems.append("breather %d not easier" % p)
    if sum(1 for o in order if o[0]["score"] < order[0][0]["score"]) > 2:
        problems.append("board 1 not among the 3 easiest")
    return problems, adds


def main():
    pool, rejected = build_pool()
    for line in rejected:
        print("rejected " + line, file=sys.stderr)
    print("pool: %d 5x5, %d 6x6" % (sum(1 for p in pool if p["n"] == 5),
                                    sum(1 for p in pool if p["n"] == 6)), file=sys.stderr)
    order = search_plan(pool)
    problems, adds = check_plan(order)
    for (board, new), p in zip(order, range(1, N_BOARDS + 1)):
        if new or p in BREATHERS:
            print("board %3d %-14s %s %s" % (p, board["name"], "new: " + ",".join(new) if new else "",
                  "(breather score %d)" % board["score"] if p in BREATHERS else ""), file=sys.stderr)
    for p in BREATHERS:
        i = p - 1
        band = [order[j][0]["score"] for j in range(max(0, i - 4), i)
                if order[j][0]["n"] == order[i][0]["n"]]
        avg = sum(band) / len(band) if band else float("nan")
        nxt = order[i + 1][0]["score"] if i + 1 < len(order) else None
        print("breather %3d score=%d prior-same-band avg=%.0f next=%s" % (
            p, order[i][0]["score"], avg, nxt), file=sys.stderr)
    if problems:
        print("PLAN PROBLEMS: " + "; ".join(problems), file=sys.stderr)
    lines = [
        "extends RefCounted",
        "## Nonogram Canvas board data, 130 boards in play order.",
        "## GENERATED by tools/levelgen/nonogram-canvas.py. Do not hand-edit.",
        "## Boards 1-60 are 5x5; boards 61-130 are 6x6.",
        "## Order: schedule() in the generator (one new idea at a time).",
        "## mask is row-major: 1 = filled, 2 = empty.",
        "const FIXTURES:Array=[",
    ]
    for board, _ in order:
        lines.append('\t{"name":"%s","rows":%s,"cols":%s,"mask":%s},'
                     % (board["name"], gd_clues(board["rows"]), gd_clues(board["cols"]),
                        gd_ints(board["mask"])))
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
    print("verified boards=%d problems=%d" % (len(order), len(problems)), file=sys.stderr)


# ------------------------------------------------------------ fresh boards (L8)

FRESH_SIZES = (5, 6)
LEVEL_DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                          "games", "nonogram-canvas", "scripts", "level_data.gd")


def shipped_boards():
    """(n, mask) for every board in the shipped level data."""
    text = open(LEVEL_DATA, encoding="utf-8").read()
    out = []
    for m in re.finditer(r'"mask":\[([0-9,]+)\]', text):
        mask = [int(x) for x in m.group(1).split(",")]
        n = int(round(len(mask) ** 0.5))
        assert n * n == len(mask), "shipped mask is not square"
        out.append((n, mask))
    return out


# Hand-drawn reserve pictures for --fresh boards. Each entry is (name, ASCII art) in the same
# format as DESIGNS_5 and DESIGNS_6 ('#' filled, '.' empty). Every entry must pass the checks a
# shipped board passes (playable, unique solution, line-logic solvable, distinct under symmetry
# from every shipped picture); --fresh skips any that fail. Names are Title Case, 1 to 3 words,
# and must not repeat a shipped name.
RESERVE_PICTURES = [
    ("Envelope", ["#####", "##.##", "#.#.#", "#####", "#####"]),
    ("Wall Clock", [".###.", "#.#.#", "#..##", "#...#", ".###."]),
    ("Glasses", ["##.##", "##.##", "#####", "##.##", "##.##"]),
    ("Flower Pot", [".#.#.", "..#..", "#####", ".###.", ".###."]),
    ("Dinner Fork", ["#.#.#", "#.#.#", "#####", "..#..", "..#.."]),
    ("Light Bulb", [".###.", "#.#.#", "#.#.#", ".###.", "..#.."]),
    ("Tea Kettle", ["..##.", ".#.#.", "#####", "#####", ".###."]),
    ("Ice Cream", [".###.", "#####", "#.#.#", ".#.#.", "..#.."]),
    ("Bow Tie", ["#...#", "##.##", "#####", "##.##", "##.##"]),
    ("Watering Can", ["...##", "..###", "#####", "#####", "##.##"]),
    ("Wheel", ["..#..", "#.#.#", "#####", "#.#.#", "..#.."]),
    ("Boot", ["##...", "##...", "##...", "#####", "####."]),
    ("Hammer", ["#####", "#####", "..#..", "..#..", "..#.."]),
    ("Hat", [".###.", ".###.", "#####", "#####", "#####"]),
    ("T-Shirt", ["##.##", "#####", "#####", ".###.", ".###."]),
    ("Mug", ["###..", "####.", "###.#", "####.", "###.."]),
    ("Armchair", ["##....", "######", "######", "######", "##..##", "##..##"]),
    ("Padlock", ["..##..", ".#..#.", ".#..#.", "######", "######", "######"]),
    ("Rocket", ["..##..", ".####.", ".####.", "######", "#.##.#", "##..##"]),
    ("Gift Box", ["######", "#.##.#", "######", "##..##", "##..##", "######"]),
    ("Spider", ["#.##.#", ".####.", "######", "##..##", "#.##.#", "#.##.#"]),
    ("Puppy", ["##..##", "######", "#.##.#", "######", "######", ".#..#."]),
    ("Octopus", ["..##..", ".####.", "######", "######", "#.##.#", "#.##.#"]),
    ("Snow Hat", ["..####", "######", "..##..", "######", "######", "######"]),
    ("Crab", ["#....#", ".####.", "######", "#.##.#", "######", "#.##.#"]),
    ("Radish", [".#..#.", "..##..", ".####.", "######", ".####.", "..##.."]),
    ("Ice Cream Cone", ["..####", "######", "#.##.#", ".####.", "..##..", "..##.."]),
    ("Snow Boot", ["##....", "##....", "##....", "######", "######", "####.."]),
    ("Teddy Head", ["#.##.#", "######", "######", "######", "#.##.#", ".####."]),
    ("Chess Rook", ["#.##.#", "######", ".####.", ".####.", "######", "######"]),
    ("Fire Hydrant", ["..##..", "######", "######", "######", "#.##.#", "#.##.#"]),
    ("Fox Face", ["#....#", "######", "#.##.#", "######", "######", ".#..#."]),
]


def fresh_boards(seed, count):
    """Up to `count` new boards drawn from RESERVE_PICTURES (5x5 and 6x6), in an order shuffled
    by the seed. Returns (boards, duplicates_skipped, attempts)."""
    for name, art in RESERVE_PICTURES:
        n = len(art)
        if n not in FRESH_SIZES or any(len(row) != n for row in art):
            raise SystemExit("RESERVE_PICTURES entry is not a square 5x5 or 6x6: " + name)
    names = [name for name, _ in RESERVE_PICTURES]
    if len(set(names)) != len(names):
        raise SystemExit("RESERVE_PICTURES contains duplicate names")
    text = open(LEVEL_DATA, encoding="utf-8").read()
    shipped_names = set(re.findall(r'"name":\s*"([^"]*)"', text))
    shipped_names |= {item["name"] for item in ORIGINAL}
    clashes = sorted(set(names) & shipped_names)
    if clashes:
        raise SystemExit("RESERVE_PICTURES names clash with shipped boards: " + ", ".join(clashes))
    shipped = shipped_boards()
    seen = {(n, canonical(to_grid(mask, n))) for n, mask in shipped}
    wanted = {5: (count + 1) // 2, 6: count // 2}
    boards = []
    duplicates = 0
    attempts = 0
    for n in FRESH_SIZES:
        rng = random.Random(seed * 10 + n)
        pictures = [(name, art) for name, art in RESERVE_PICTURES if len(art) == n]
        rng.shuffle(pictures)
        made = 0
        for name, art in pictures:
            if made == wanted[n]:
                break
            attempts += 1
            grid = parse(art)
            if not playable(grid) or not is_unique(grid):
                continue
            rows, cols = clues_of(grid)
            if line_rounds(rows, cols) is None:
                continue
            key = (n, canonical(grid))
            if key in seen:
                duplicates += 1
                continue
            seen.add(key)
            boards.append({"name": name, "n": n,
                           "rows": rows, "cols": cols, "mask": to_mask(grid)})
            made += 1
    return boards, duplicates, attempts


def fresh_main(argv):
    started = time.time()
    parser = argparse.ArgumentParser(prog="nonogram-canvas.py --fresh")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=20)
    parser.add_argument("--out", default=None)
    args = parser.parse_args(argv)
    if args.count < 1:
        raise SystemExit("--count must be at least 1")
    if args.out is not None:
        target = os.path.abspath(args.out)
        games = os.path.abspath(os.path.join(os.path.dirname(LEVEL_DATA), "..", ".."))
        if target == games or target.startswith(games + os.sep):
            raise SystemExit("--out must not point inside games/")

    boards, duplicates, attempts = fresh_boards(args.fresh, args.count)
    made = len(boards)
    verified_boards = []
    for b in boards:
        try:
            verify(b["name"], b["n"], b["rows"], b["cols"], b["mask"])
        except AssertionError:
            continue
        verified_boards.append(b)
    verified = len(verified_boards)
    shipped = {(n, canonical(to_grid(mask, n))) for n, mask in shipped_boards()}
    shipped_duplicates = sum(1 for b in verified_boards
                             if (b["n"], canonical(to_grid(b["mask"], b["n"]))) in shipped)
    sys.stderr.write("fresh seed %d: %d attempts, %d shipped or repeated pictures skipped\n"
                     % (args.fresh, attempts, duplicates))
    if args.out is not None:
        with open(args.out, "w", encoding="utf-8") as handle:
            json.dump([{k: b[k] for k in ("name", "n", "rows", "cols", "mask")}
                       for b in verified_boards], handle, indent=1)
            handle.write("\n")
        sys.stderr.write("wrote %s\n" % args.out)
    print("FRESH nonogram-canvas seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f" % (
        args.fresh, made, verified, shipped_duplicates, time.time() - started))
    return 0 if made == verified == args.count and shipped_duplicates == 0 else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv[1:]:
        sys.exit(fresh_main(sys.argv[1:]))
    main()
