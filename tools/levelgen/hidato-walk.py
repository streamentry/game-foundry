#!/usr/bin/env python3
"""Hidato Walk level generator and verifier (Python 3 stdlib only, fixed seed).

Keeps the six shipped 4x4 boards verbatim as levels 1..6 and appends generated
boards: 4x4 for levels 7..15, 5x5 for levels 16..35, 6x6 for levels 36..60.
Every board is proven to have exactly one solution with an exhaustive search
that mirrors games/hidato-walk/scripts/rules.gd. Boards are also checked for
duplicates under rotation and reflection, and names must be unique.

Default: print the complete games/hidato-walk/scripts/level_factory.gd to stdout.
--write: rewrite that factory file in place. The summary goes to stderr.

Run from anywhere:  python3 tools/levelgen/hidato-walk.py [--write]
"""
import json
import random
import re
import sys
from pathlib import Path

SEED = 20261129
MARKER = "const FIXTURES: Array = "
FACTORY = Path(__file__).resolve().parents[2] / "games/hidato-walk/scripts/level_factory.gd"
SHIPPED = 6  # levels 1..6 are kept verbatim from the factory file

# (side, targets for each new level). Lower giveaway counts mean harder boards.
PLAN = [
    (4, [9, 9, 8, 8, 7, 7, 6, 6, 5]),                                              # levels 7..15
    (5, [round(11 - 4 * i / 19) for i in range(20)]),                              # levels 16..35
    (6, [round(14 - 5 * i / 24) for i in range(25)]),                              # levels 36..60
]

NAMES = [
    "Lantern Lane", "Quiet Bend", "Tin Roof", "Clover Step", "Plum Path",
    "River Rock", "Open Gate", "Little Loop", "Cedar Turn",
    "Orchard Run", "Stone Stairs", "Garden Wall", "Morning Bell", "Tall Grass",
    "Ferry Dock", "Copper Fields", "Winding Lake", "Hillside Path", "Brass Compass",
    "Teapot Corner", "Sparrow Road", "Willow Bridge", "Harbor Steps", "Velvet Trail",
    "Maple Hollow", "Pond Circle", "Window Seat", "Kite Meadow", "Thistle Way",
    "Grand Tour", "Long Shadow", "Sunday Loop", "Old Mill Road", "Silver Spiral",
    "Night Market", "Amber Valley", "Whistle Stop", "Cobblestone Mile", "Evening Rounds",
    "Paper Lanterns", "Snowfall Trail", "Spindle Yard", "Rainbow Ridge", "Hollow Oak",
    "Juniper Court", "Keepsake Road", "Foxglove Field", "Midsummer Walk", "Lighthouse Loop",
    "Tangled Orchard", "Copper Hills", "Fern Gate Way", "Twilight Crossing", "Homeward Stretch",
]

_NEIGHBORS: dict = {}


def neighbors(n: int) -> list:
    if n not in _NEIGHBORS:
        def touch(a: int, b: int) -> bool:
            return a != b and abs(a // n - b // n) <= 1 and abs(a % n - b % n) <= 1
        _NEIGHBORS[n] = [[b for b in range(n * n) if touch(a, b)] for a in range(n * n)]
    return _NEIGHBORS[n]


def king_distance(a: int, b: int, n: int) -> int:
    return max(abs(a // n - b // n), abs(a % n - b % n))


def can_finish(n: int, head: int, mask: int) -> bool:
    """Every unused cell must be reachable from the head through unused cells."""
    free = ((1 << (n * n)) - 1) & ~mask
    if free == 0:
        return True
    reached = 0
    stack = [head]
    nb = neighbors(n)
    while stack:
        current = stack.pop()
        for c in nb[current]:
            bit = 1 << c
            if (free & bit) and not (reached & bit):
                reached |= bit
                stack.append(c)
    return reached == free


def count_solutions(n: int, givens: dict, limit: int = 2) -> int:
    """Count Hamiltonian king paths 1..n*n that keep every given (number -> cell)."""
    total = n * n
    if 1 not in givens or total not in givens:
        return 0
    pinned_cells = 0
    for cell in givens.values():
        pinned_cells |= 1 << cell
    pinned_numbers = sorted(givens)
    nb = neighbors(n)
    found = [0]

    def next_pin(k: int):
        for p in pinned_numbers:
            if p > k:
                return p
        return None

    def walk(k: int, last: int, mask: int) -> None:
        if found[0] >= limit:
            return
        if k > total:
            found[0] += 1
            return
        if k in givens:
            choices = [givens[k]]
        else:
            pool = range(total) if k == 1 else nb[last]
            choices = [c for c in pool if not (pinned_cells >> c) & 1]
        upcoming = next_pin(k)
        for c in choices:
            bit = 1 << c
            if mask & bit:
                continue
            if k > 1 and c not in nb[last]:
                continue
            if upcoming is not None and king_distance(c, givens[upcoming], n) > upcoming - k:
                continue
            if not can_finish(n, c, mask | bit):
                continue
            walk(k + 1, c, mask | bit)
            if found[0] >= limit:
                return

    walk(1, -1, 0)
    return found[0]


def random_path(n: int, rng: random.Random) -> list:
    """Random Hamiltonian king path, cell order; index 0 holds the number 1."""
    total = n * n
    nb = neighbors(n)
    while True:
        budget = [20000]
        start = rng.randrange(total)
        path = [start]

        def extend(current: int, mask: int) -> bool:
            if len(path) == total:
                return True
            budget[0] -= 1
            if budget[0] < 0:
                return False
            options = [c for c in nb[current] if not (mask >> c) & 1]
            rng.shuffle(options)
            for c in options:
                bit = 1 << c
                if not can_finish(n, c, mask | bit):
                    continue
                path.append(c)
                if extend(c, mask | bit):
                    return True
                path.pop()
            return False

        if extend(start, 1 << start):
            return path


def transform(cell: int, n: int, k: int) -> int:
    r, c = divmod(cell, n)
    if k >= 4:
        c = n - 1 - c
    for _ in range(k % 4):
        r, c = c, n - 1 - r
    return r * n + c


def canonical(n: int, givens: dict) -> tuple:
    return min(tuple(sorted((num, transform(cell, n, k)) for num, cell in givens.items()))
               for k in range(8))


def path_matches(n: int, path: list, givens: dict) -> bool:
    if sorted(path) != list(range(n * n)):
        return False
    if any(not (abs(path[i] // n - path[i + 1] // n) <= 1 and abs(path[i] % n - path[i + 1] % n) <= 1)
           for i in range(len(path) - 1)):
        return False
    return all(path[num - 1] == cell for num, cell in givens.items())


def generate_board(n: int, target: int, rng: random.Random, banned: set) -> tuple:
    """Remove givens while the board stays unique, aiming for `target` givens."""
    total = n * n
    best = None
    for _ in range(60):
        path = random_path(n, rng)
        keep = set(range(1, total + 1))
        order = list(range(2, total))
        rng.shuffle(order)
        for k in order:
            if len(keep) <= target:
                break
            trial = keep - {k}
            givens = {num: path[num - 1] for num in trial}
            if count_solutions(n, givens, 2) == 1:
                keep = trial
        givens = {num: path[num - 1] for num in sorted(keep)}
        if canonical(n, givens) in banned:
            continue
        if best is None or len(givens) < len(best[1]):
            best = (path, givens)
        if len(givens) <= target:
            break
    if best is None:
        raise SystemExit("could not generate a fresh %dx%d board" % (n, n))
    return best


def load_shipped(text: str) -> list:
    match = re.search(r"^const FIXTURES: Array = (\[.*?\])[ \t]*$", text, re.M | re.S)
    if match is None:
        raise SystemExit("could not find FIXTURES in " + str(FACTORY))
    return json.loads(match.group(1))[:SHIPPED]


def entry_line(entry: dict) -> str:
    return json.dumps(entry, separators=(",", ":"), ensure_ascii=False)


def render(entries: list) -> str:
    body = ",\n".join(entry_line(e) for e in entries)
    return (
        "extends RefCounted\n"
        "## Sixty original number-path puzzles. Levels 1-15 are 4x4, 16-35 are 5x5, 36-60 are 6x6.\n"
        "## \"solution\" records number -> cell order, never used by gameplay.\n"
        "## Entries without \"size\" are 4x4.\n"
        "const COUNT: int = %d\n" % len(entries)
        + "const FIXTURES: Array = [\n" + body + "\n]\n"
        "static func make(index: int) -> Dictionary:\n"
        "    var raw: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]\n"
        "    return {\"name\": raw[\"name\"], \"size\": int(raw.get(\"size\", 4)), \"givens\": raw[\"givens\"].duplicate(true)}\n"
        "static func reference_solution(index: int) -> Array:\n"
        "    var raw: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]\n"
        "    var order: Array = raw[\"solution\"]\n"
        "    var total: int = int(raw.get(\"size\", 4)) * int(raw.get(\"size\", 4))\n"
        "    var entries: Array = []\n"
        "    entries.resize(total)\n"
        "    entries.fill(0)\n"
        "    for i in range(total):\n"
        "        entries[int(order[i])] = i + 1\n"
        "    return entries\n"
    )


def main() -> None:
    text = FACTORY.read_text(encoding="utf-8")
    shipped = load_shipped(text)
    rng = random.Random(SEED)
    entries = []
    banned: set = set()
    names: set = set()
    for entry in shipped:
        givens = {int(num): int(cell) for num, cell in entry["givens"]}
        banned.add(canonical(4, givens))
        names.add(entry["name"])
        entries.append(entry)
    name_pool = list(NAMES)
    index = len(entries)
    for side, targets in PLAN:
        for target in targets:
            path, givens = generate_board(side, target, rng, banned)
            if not path_matches(side, path, givens):
                raise SystemExit("internal error: reference path breaks its own givens")
            banned.add(canonical(side, givens))
            name = name_pool.pop(0)
            if name in names:
                raise SystemExit("duplicate name " + name)
            names.add(name)
            entry = {"name": name, "size": side,
                     "givens": [[num, givens[num]] for num in sorted(givens)],
                     "solution": path}
            entries.append(entry)
            index += 1
    # Full verification of every board, including the shipped ones.
    for i, entry in enumerate(entries, start=1):
        side = int(entry.get("size", 4))
        givens = {int(num): int(cell) for num, cell in entry["givens"]}
        solutions = count_solutions(side, givens, 2)
        if solutions != 1:
            raise SystemExit("level %d has %d solutions" % (i, solutions))
        if not path_matches(side, entry["solution"], givens):
            raise SystemExit("level %d reference path is invalid" % i)
        print("level %2d %-18s %dx%d givens=%2d solutions=%d" % (
            i, entry["name"], side, side, len(givens), solutions), file=sys.stderr)
    if len(entries) != 60 or len({e["name"] for e in entries}) != 60:
        raise SystemExit("expected 60 uniquely named levels")
    if len({canonical(int(e.get("size", 4)), {int(n): int(c) for n, c in e["givens"]})
            for e in entries}) != 60:
        raise SystemExit("duplicate board under rotation or reflection")
    output = render(entries)
    if "--write" in sys.argv:
        FACTORY.write_text(output, encoding="utf-8")
        print("wrote " + str(FACTORY), file=sys.stderr)
    else:
        sys.stdout.write(output)


if __name__ == "__main__":
    main()
