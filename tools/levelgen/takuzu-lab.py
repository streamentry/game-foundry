#!/usr/bin/env python3
"""Generate and verify the fixed Takuzu Lab levels (levels 1..60).

Stdlib only and deterministic: one fixed seed drives every board, so the same
command always prints the same GDScript. Levels 1..12 are 4x4 and levels 13..60
are 6x6, with the clue count stepping down so each band is harder than the last.

Rules (match games/takuzu-lab/scripts/binary_rules.gd):
  * even square grid, each row and column holds n/2 zeros and n/2 ones
  * no three equal tokens in a row or column
  * no two complete rows equal, and no two complete columns equal

Every board is proven to have exactly one solution by an exhaustive row-based
backtracking solver (the same algorithm as puzzle_factory.gd count_solutions).
A board is accepted only when the solver reports exactly one solution and that
solution is the generated grid. Boards that match an earlier board under the
eight square symmetries are rejected as duplicates.

Usage (from the worktree root):
  python3 tools/levelgen/takuzu-lab.py > games/takuzu-lab/scripts/level_data.gd
Stdout is the GDScript constant file. The summary and checks go to stderr.
"""
import random
import sys

SEED = 20261129
COUNT = 60
FIRST_6X6 = 13  # levels 1..12 are 4x4, levels 13..60 are 6x6

# Names are original, short, and unique. The generator checks uniqueness.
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
]


def target_clues(level):
    """Clue count to thin down to (1-based level). Ramp: sparser as levels rise."""
    if level < FIRST_6X6:
        return [10, 10, 9, 9, 8, 8, 8, 7, 7, 6, 6, 6][level - 1]
    k = level - FIRST_6X6  # 0..47
    return round(20 - 8 * k / 47)


def size_for(level):
    return 4 if level < FIRST_6X6 else 6


def row_patterns(n):
    patterns = []
    for mask in range(1 << n):
        row = [(mask >> (n - 1 - c)) & 1 for c in range(n)]
        if row.count(0) != n // 2:
            continue
        if any(row[c] == row[c + 1] == row[c + 2] for c in range(n - 2)):
            continue
        patterns.append(tuple(row))
    return patterns


def line_ok(line, n):
    """Partial or complete line: no overfull value and no triple."""
    if line.count(0) > n // 2 or line.count(1) > n // 2:
        return False
    return not any(line[i] == line[i + 1] == line[i + 2] for i in range(len(line) - 2))


def search(n, choices, limit, rng=None):
    """Row-by-row backtracking. Returns (solutions_found, first_solution)."""
    cols = [[] for _ in range(n)]
    used = set()
    grid = []
    found = {"count": 0, "first": None}

    def dfs(r):
        if r == n:
            if len({tuple(col) for col in cols}) == n:
                found["count"] += 1
                if found["first"] is None:
                    found["first"] = [list(row) for row in grid]
            return
        options = choices[r]
        if rng is not None:
            options = options[:]
            rng.shuffle(options)
        for pattern in options:
            if pattern in used:
                continue
            if not all(line_ok(cols[c] + [pattern[c]], n) for c in range(n)):
                continue
            used.add(pattern)
            grid.append(pattern)
            for c in range(n):
                cols[c].append(pattern[c])
            dfs(r + 1)
            for c in range(n):
                cols[c].pop()
            grid.pop()
            used.discard(pattern)
            if found["count"] >= limit:
                return

    dfs(0)
    return found["count"], found["first"]


def count_solutions(givens, limit=2):
    n = len(givens)
    patterns = row_patterns(n)
    choices = []
    for r in range(n):
        allowed = [p for p in patterns if all(givens[r][c] in (-1, p[c]) for c in range(n))]
        if not allowed:
            return 0
        choices.append(allowed)
    return search(n, choices, limit)[0]


def random_solution(n, rng):
    patterns = row_patterns(n)
    choices = [patterns] * n
    count, grid = search(n, choices, 1, rng)
    if count == 0:
        raise SystemExit("no solution found for size %d" % n)
    return grid


def is_full_valid(grid):
    n = len(grid)
    if n % 2 or any(len(row) != n for row in grid):
        return False
    columns = [[grid[r][c] for r in range(n)] for c in range(n)]
    for line in grid + columns:
        if line.count(0) != n // 2 or line.count(1) != n // 2:
            return False
        if any(line[i] == line[i + 1] == line[i + 2] for i in range(n - 2)):
            return False
    if len({tuple(r) for r in grid}) != n or len({tuple(c) for c in columns}) != n:
        return False
    return True


def thin(solution, target, rng):
    """Remove clues in random order while the puzzle keeps exactly one solution."""
    n = len(solution)
    givens = [row[:] for row in solution]
    cells = [(r, c) for r in range(n) for c in range(n)]
    rng.shuffle(cells)
    clues = n * n
    for r, c in cells:
        if clues <= target:
            break
        kept = givens[r][c]
        givens[r][c] = -1
        if count_solutions(givens, 2) == 1:
            clues -= 1
        else:
            givens[r][c] = kept
    return givens, clues


def transforms(grid):
    out = []
    g = grid
    for _ in range(4):
        out.append(g)
        out.append([list(reversed(row)) for row in g])
        g = [list(row) for row in zip(*g[::-1])]
    return out


def canonical(givens):
    return min(tuple(tuple(row) for row in t) for t in transforms(givens))


def main():
    if len(NAMES) != COUNT or len(set(NAMES)) != COUNT:
        raise SystemExit("NAMES must hold COUNT unique names")
    rng = random.Random(SEED)
    levels = []
    seen = set()
    for level in range(1, COUNT + 1):
        n = size_for(level)
        target = target_clues(level)
        accepted = None
        for _attempt in range(200):
            solution = random_solution(n, rng)
            givens, clues = thin(solution, target, rng)
            key = canonical(givens)
            if key in seen:
                continue
            accepted = (solution, givens, clues)
            break
        if accepted is None:
            raise SystemExit("level %d: no distinct board found" % level)
        solution, givens, clues = accepted
        seen.add(canonical(givens))
        levels.append((NAMES[level - 1], n, givens, solution, clues, target))

    # Independent proof pass over the finished set.
    names = [entry[0] for entry in levels]
    assert len(set(names)) == COUNT, "duplicate names"
    for index, (name, n, givens, solution, clues, target) in enumerate(levels, start=1):
        assert is_full_valid(solution), "level %d solution breaks a rule" % index
        assert all(givens[r][c] in (-1, solution[r][c]) for r in range(n) for c in range(n)), \
            "level %d clue contradicts solution" % index
        solutions = count_solutions(givens, 3)
        assert solutions == 1, "level %d has %d solutions" % (index, solutions)
        assert sum(1 for row in givens for v in row if v != -1) == clues, "clue count drift"

    rows = []
    for index, (name, n, givens, solution, clues, target) in enumerate(levels, start=1):
        givens_text = "".join("." if v == -1 else str(v) for row in givens for v in row)
        solution_text = "".join(str(v) for row in solution for v in row)
        rows.append('    ["%s", %d, "%s", "%s"],' % (name, n, givens_text, solution_text))
        sys.stderr.write("L%02d %dx%d clues=%2d target=%2d  %s\n" % (index, n, n, clues, target, name))

    sys.stderr.write("PROOF: %d levels, each with exactly one solution (exhaustive solver), "
                     "all rules satisfied, no duplicates under the 8 symmetries, unique names\n" % COUNT)

    print("## Fixed Takuzu Lab levels, generated by tools/levelgen/takuzu-lab.py.")
    print("## Regenerate instead of hand-editing. Each entry: [name, size, givens, solution].")
    print("## Strings are row-major: '.' is a blank cell, '0' and '1' are tokens.")
    print("extends RefCounted")
    print("")
    print("const LEVELS: Array = [")
    print("\n".join(rows))
    print("]")


if __name__ == "__main__":
    main()
