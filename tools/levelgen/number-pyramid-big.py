#!/usr/bin/env python3
"""Makes the 60 Big pyramids of Number Pyramid (boards 1-30 size 5, 31-60 size 6).

Stdlib only and deterministic (seed 20261226). Three steps finish a board: add, take and
middle, the same rules as games/number-pyramid/scripts/big_rules.gd. Whether they do depends
only on where the clues stand, so every pattern of clue positions is graded once and each
board takes a pattern of its own near its target grade, with a random bottom row of 1-9. Each board is verified: solved by the steps, exactly one solution by an independent
backtracking count, no duplicate up to mirror image, no three equal bottom digits in a row.

Usage:
  python3 number-pyramid-big.py            verify and print the report only
  python3 number-pyramid-big.py --write    also rewrite scripts/big_factory.gd
"""
import argparse
import itertools
import json
import random
import sys
from pathlib import Path

SEED = 20261226
PER_SIZE = 30
SIZES = (5, 6)
FACTORY = Path(__file__).resolve().parents[2] / "games" / "number-pyramid" / "scripts" / "big_factory.gd"
STEP_WEIGHT = {"add": 0, "take": 2, "middle": 5}


def count(n):
    return n * (n + 1) // 2


def row_start(n, row):
    return sum(n - k for k in range(row))


def row_of(n, index):
    row = 0
    while index >= row_start(n, row) + (n - row):
        row += 1
    return row


def triangles(n):
    out = []
    for row in range(1, n):
        for j in range(n - row):
            left = row_start(n, row - 1) + j
            out.append((row_start(n, row) + j, left, left + 1))
    return out


def pyramid(n, bottom):
    vals = list(bottom) + [0] * (count(n) - n)
    for row in range(1, n):
        for j in range(n - row):
            left = row_start(n, row - 1) + j
            vals[row_start(n, row) + j] = vals[left] + vals[left + 1]
    return vals


def candidates(n, entries):
    """All steps available now, by kind, as dicts. entries: 0 = empty, otherwise a value."""
    found = {"add": [], "take": [], "middle": []}
    tris = triangles(n)
    for top, left, right in tris:
        if entries[top] or not entries[left] or not entries[right]:
            continue
        total = entries[left] + entries[right]
        found["add"].append({"kind": "add", "cell": top, "value": total, "from": [left, right],
                             "numbers": [entries[left], entries[right], total]})
    for top, left, right in tris:
        if not entries[top] or bool(entries[left]) == bool(entries[right]):
            continue
        known = left if entries[left] else right
        cell = right if known == left else left
        diff = entries[top] - entries[known]
        if diff >= 1:
            found["take"].append({"kind": "take", "cell": cell, "value": diff, "from": [top, known],
                                  "numbers": [entries[top], entries[known], diff]})
    for row in range(0, n - 2):
        for p in range(n - row - 2):
            a = row_start(n, row) + p
            b, c = a + 1, a + 2
            top = row_start(n, row + 2) + p
            if entries[b] or not (entries[a] and entries[c] and entries[top]):
                continue
            rest = entries[top] - entries[a] - entries[c]
            if rest < 2 or rest % 2:
                continue
            found["middle"].append({"kind": "middle", "cell": b, "value": rest // 2, "from": [a, c, top],
                                    "numbers": [entries[top], entries[a], entries[c], rest, rest // 2]})
    return found


def next_step(n, entries):
    found = candidates(n, entries)
    for kind in ("add", "take", "middle"):
        if found[kind]:
            return found[kind][0], found
    return None, found


def solve(n, clues):
    """Runs the steps as big_rules.gd does. Returns (solved, steps, singles)."""
    entries = [0] * count(n)
    for pos, val in clues.items():
        entries[pos] = val
    steps, singles = [], 0
    while True:
        step, found = next_step(n, entries)
        if step is None:
            break
        cells = {c["cell"] for kind in found for c in found[kind]}
        if len(cells) == 1:
            singles += 1
        entries[step["cell"]] = step["value"]
        steps.append(step)
    solved = all(entries) and all(
        entries[top] == entries[l] + entries[r] for top, l, r in triangles(n)) and all(
        1 <= entries[i] <= 9 for i in range(n))
    return solved, steps, singles


def difficulty(steps, singles):
    takes = sum(1 for s in steps if s["kind"] == "take")
    middles = sum(1 for s in steps if s["kind"] == "middle")
    return len(steps) + 2 * takes + 5 * middles + singles, takes, middles


def count_solutions(n, clues, limit=2):
    """Independent count: bottom digits 1-9 left to right, each clue checked once its digits are placed."""
    due = {}
    for pos in clues:
        if pos < n:
            leaf = pos
        else:
            row = row_of(n, pos)
            leaf = pos - row_start(n, row) + row
        due.setdefault(leaf, []).append(pos)
    bottom = [0] * n

    def search(depth):
        if depth == n:
            return 1
        total = 0
        for digit in range(1, 10):
            bottom[depth] = digit
            ok = True
            if due.get(depth):
                vals = pyramid(n, bottom)
                ok = all(vals[p] == clues[p] for p in due[depth])
            if ok:
                total += search(depth + 1)
                if total >= limit:
                    break
        bottom[depth] = 0
        return min(total, limit)

    return search(0)


def random_bottom(n, rng):
    while True:
        bottom = [rng.randint(1, 9) for _ in range(n)]
        if not any(bottom[i] == bottom[i + 1] == bottom[i + 2] for i in range(n - 2)):
            return bottom


#: Clues on a board. Whether the three steps finish a board depends only on WHERE its clues are,
#: never on their values, so every pattern of positions can be graded once and picked by grade.
CLUE_COUNTS = {5: (5, 6, 7, 9), 6: (6, 7, 8)}
DIFF_RANGE = {5: (13.0, 38.0), 6: (34.0, 58.0)}
#: More subtractions than this and a board is the same step over and over.
MOST_TAKES = {5: 6, 6: 9}


def targets(size, index):
    """index is 1-based within the size: (difficulty, middle steps). It rises, with an easier rest
    board every tenth. The middle step comes alone on board 3, then often, then twice on a board."""
    lo, hi = DIFF_RANGE[size]
    diff = lo + (hi - lo) * (index - 1) / (PER_SIZE - 1)
    rest = index % 10 == 0 and index < PER_SIZE
    if size == 5:
        middles = 0 if index in (1, 2, 5) else (2 if index in (24, 27, 29, 30) else 1)
    else:
        middles = 0 if index in (1, 2, 4) else (1 if index < 12 or index % 3 == 0 and index < 25 else 2)
    if rest:
        return diff * 0.85, min(middles, 1)
    return diff, middles


def steps_of(n):
    """Each step as (stone it gives, stones it needs) in the order the solver tries them."""
    start = [row_start(n, r) for r in range(n)]
    tri = [(start[r] + j, start[r - 1] + j, start[r - 1] + j + 1) for r in range(1, n) for j in range(n - r)]
    add = [(t, 1 << a | 1 << b) for t, a, b in tri]
    take = [(a, 1 << t | 1 << b) for t, a, b in tri] + [(b, 1 << t | 1 << a) for t, a, b in tri]
    middle = [(start[r] + j + 1, 1 << start[r] + j | 1 << start[r] + j + 2 | 1 << start[r + 2] + j)
              for r in range(n - 2) for j in range(n - r - 2)]
    return [add, take, middle]


def solvable(known, rules, full):
    """Quick filter: do the steps reach every stone from these positions?"""
    moved = True
    while known != full and moved:
        moved = False
        for rule in rules:
            for cell, needs in rule:
                if needs & known == needs and not known >> cell & 1:
                    known |= 1 << cell
                    moved = True
    return known == full


def mirror_positions(n, positions):
    out = []
    for p in positions:
        r = row_of(n, p)
        out.append(2 * row_start(n, r) + n - r - 1 - p)
    return tuple(sorted(out))


def catalogue(n, rng, most):
    """Graded clue patterns, one of each mirror pair: {middles: [(difficulty, takes, positions)]}."""
    total = count(n)
    rules = steps_of(n)
    full = (1 << total) - 1
    sample = pyramid(n, [((3 * k) % 7) + 2 for k in range(n)])
    out = {}
    for size in CLUE_COUNTS[n]:
        patterns = list(itertools.combinations(range(total), size))
        rng.shuffle(patterns)
        kept = 0
        for positions in patterns:
            if positions > mirror_positions(n, positions) or not solvable(sum(1 << p for p in positions), rules, full):
                continue
            solved, steps, singles = solve(n, {p: sample[p] for p in positions})
            diff, takes, middles = difficulty(steps, singles)
            if solved and takes <= MOST_TAKES[n]:
                out.setdefault(middles, []).append((diff, takes, positions))
                kept += 1
            if kept >= most:
                break
    return out


def make_board(size, index, rng, patterns, used):
    diff_target, middles = targets(size, index)
    first = size == 5 and index == 1   # the first board prints nine of its fifteen stones
    fits = [p for p in patterns[middles] if (len(p[2]) >= 9) == first]
    diff, takes, positions = min(fits, key=lambda p: (abs(p[0] - diff_target), rng.random()))
    patterns[middles].remove((diff, takes, positions))
    while True:
        bottom = random_bottom(size, rng)
        if mirror_key(bottom) not in used:
            break
    if rng.random() < 0.5:
        positions = mirror_positions(size, positions)
    solution = pyramid(size, bottom)
    return solution, {p: solution[p] for p in positions}, diff, middles, takes


def mirror_key(bottom):
    bottom = tuple(bottom)
    return min(bottom, tuple(reversed(bottom)))


def in_order(group):
    """Boards 1 to 5 teach and every tenth is a rest; the others go from easy to hard."""
    fixed = lambda i: i < 5 or (i + 1) % 10 == 0 and i + 1 < PER_SIZE
    rising = iter(sorted((b for i, b in enumerate(group) if not fixed(i)), key=lambda b: b["difficulty"]))
    return [b if fixed(i) else next(rising) for i, b in enumerate(group)]


def generate(most):
    rng = random.Random(SEED)
    boards = []
    used = set()
    for size in SIZES:
        patterns = catalogue(size, rng, most)
        for index in range(1, PER_SIZE + 1):
            solution, clues, diff, middles, takes = make_board(size, index, rng, patterns, used)
            used.add(mirror_key(solution[:size]))
            boards.append({"size": size, "clues": sorted([p, solution[p]] for p in clues),
                           "solution": solution, "difficulty": diff, "middles": middles, "takes": takes,
                           "index": index})
        boards[-PER_SIZE:] = in_order(boards[-PER_SIZE:])
        for b in boards[-PER_SIZE:]:
            print(f"size {size} clues {len(b['clues'])} difficulty {b['difficulty']:3d} "
                  f"middle {b['middles']} take {b['takes']}", file=sys.stderr)
    return boards


def verify(boards):
    problems = []
    seen = {}
    for i, b in enumerate(boards):
        n = b["size"]
        clues = {int(p): int(v) for p, v in b["clues"]}
        solved, steps, _ = solve(n, clues)
        if not solved or pyramid(n, b["solution"][:n]) != b["solution"]:
            problems.append(f"board {i + 1}: not solved by the steps")
        if count_solutions(n, clues) != 1:
            problems.append(f"board {i + 1}: not exactly one solution")
        bottom = tuple(b["solution"][:n])
        key = min(bottom, tuple(reversed(bottom)))
        places = (n, min(tuple(sorted(clues)), mirror_positions(n, clues)))
        if places in seen:
            problems.append(f"board {i + 1}: clues stand where board {seen[places] + 1} has them")
        seen[places] = i
        if key in seen:
            problems.append(f"board {i + 1}: same as board {seen[key] + 1} up to mirror")
        seen[key] = i
        if any(bottom[k] == bottom[k + 1] == bottom[k + 2] for k in range(n - 2)):
            problems.append(f"board {i + 1}: three equal bottom digits in a row")
    for size in SIZES:
        group = [b for b in boards if b["size"] == size]
        for i, b in enumerate(group):
            if (i + 1) % PER_SIZE == 0:
                continue
            ahead = [g["difficulty"] for g in group[i + 1:i + 6]]
            if ahead and b["difficulty"] > 1.25 * max(ahead):
                problems.append(f"size {size} board {i + 1}: {b['difficulty']} is over 1.25 x the next five")
    first_middle = next((i + 1 for i, b in enumerate(boards) if b["middles"]), None)
    if first_middle != 3 or boards[2]["middles"] != 1:
        problems.append(f"first middle board is {first_middle}, expected 3 with exactly one")
    return problems


def write_factory(boards):
    lines = ["extends RefCounted",
             "## Generated by tools/levelgen/number-pyramid-big.py (seed 20261226). Do not edit by hand.",
             "## Each level: size (5 or 6), clues as [position, value], solution as every stone in index order.",
             "## Index: bottom row left to right, then each row up; the top stone is last.",
             "",
             "const COUNT := %d" % len(boards),
             "const LEVELS := ["]
    for b in boards:
        clues = json.dumps(b["clues"], separators=(",", ":"))
        solution = json.dumps(b["solution"], separators=(",", ":"))
        lines.append('    {"size": %d, "difficulty": %d, "clues": %s, "solution": %s},'
                     % (b["size"], b["difficulty"], clues, solution))
    lines += ["]",
              "",
              "",
              "static func make(index: int) -> Dictionary:",
              "    var level: Dictionary = LEVELS[index].duplicate(true)",
              '    level["id"] = "big-%d" % (index + 1)',
              "    return level",
              "",
              "",
              "static func reference_solution(index: int) -> Array:",
              '    return LEVELS[index]["solution"].duplicate(true)',
              ""]
    FACTORY.write_text("\n".join(lines))
    print(f"wrote {FACTORY}", file=sys.stderr)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--patterns", type=int, default=20000, help="graded patterns kept per clue count")
    args = parser.parse_args()
    boards = generate(args.patterns)
    problems = verify(boards)
    for p in problems:
        print("PROBLEM:", p, file=sys.stderr)
    print(json.dumps({"boards": len(boards), "problems": len(problems),
                      "difficulty": [b["difficulty"] for b in boards]}))
    if problems:
        return 1
    if args.write:
        write_factory(boards)
    return 0


if __name__ == "__main__":
    sys.exit(main())
