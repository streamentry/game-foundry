#!/usr/bin/env python3
"""Generate and verify Futoshiki Terrace levels (stdlib only, deterministic).

Puzzle model (matches games/futoshiki-terrace/scripts/rules.gd):
  - 4x4 grid, cells indexed row-major 0..15.
  - givens: [cell, digit] pairs; digits 1..4.
  - inequalities: [a, b, sign] with a < b and b adjacent to a
    (b == a + 1 in the same row, or b == a + 4 in the same column);
    sign "<" means value[a] < value[b], ">" means value[a] > value[b].

Uniqueness is proven exhaustively: all 576 4x4 Latin squares are enumerated and
the puzzle is accepted only when exactly one of them satisfies every clue.

Usage:
  python3 tools/levelgen/futoshiki-terrace.py            # print report + constant text
  python3 tools/levelgen/futoshiki-terrace.py --write    # also rewrite COUNT and FIXTURES
                                                         # in scripts/level_factory.gd
"""
import itertools
import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "futoshiki-terrace" / "scripts" / "level_factory.gd"
SEED = 20261129
TARGET_COUNT = 60
N = 4

NAMES = [
    "Copper Arch", "Hollow Wren", "Saffron Lane", "Brook Gate", "Velvet Step",
    "Pine Terrace", "Ember Court", "Gull Harbor", "Thimble Yard", "Moss Stair",
    "Ridge Path", "Honey Wall", "Fern Pavilion", "Silver Weir", "Opal Steps",
    "Larkspur Row", "Cobble Hill", "Plum Garden", "Marble Quay", "Hearth Loop",
    "Rowan Gate", "Dune Terrace", "Linden Walk", "Crow Bridge", "Sable Field",
    "Tulip Stair", "Bell Tower", "Juniper Lane", "Attic Light", "Wicker Court",
    "Pewter Hall", "Maple Crossing", "Heron Pool", "Bramble Path", "Cinder Garden",
    "Iris Terrace", "Ferry Steps", "Lark Corner", "Mill Race", "Garnet Yard",
    "Harvest Arch", "Stillwater Court", "Thistle Gate", "Kestrel Walk", "Ochre Bridge",
    "Sundial Row", "Quarry Stair", "Plover Hall", "Cedar Quay", "Lantern Glade",
    "Nettle Terrace", "Pebble Lane", "Amber Ridge", "Orchard Crown", "Willow Court",
]


def latin_squares():
    """All 576 4x4 Latin squares as flat lists of 16 digits."""
    rows = list(itertools.permutations(range(1, N + 1)))
    out = []

    def extend(prefix):
        if len(prefix) == N:
            out.append([v for row in prefix for v in row])
            return
        for row in rows:
            if all(row[c] != prev[c] for prev in prefix for c in range(N)):
                extend(prefix + [row])

    extend([])
    return out


SQUARES = latin_squares()
assert len(SQUARES) == 576, len(SQUARES)

PAIRS = []  # every legal inequality slot: (a, b) with a < b adjacent
for r in range(N):
    for c in range(N):
        i = r * N + c
        if c + 1 < N:
            PAIRS.append((i, i + 1))
        if r + 1 < N:
            PAIRS.append((i, i + N))
assert len(PAIRS) == 24


def satisfies(square, givens, ineqs):
    for cell, digit in givens:
        if square[cell] != digit:
            return False
    for a, b, sign in ineqs:
        if (square[a] < square[b]) != (sign == "<"):
            return False
    return True


def solution_count(givens, ineqs, limit=2):
    found = 0
    for sq in SQUARES:
        if satisfies(sq, givens, ineqs):
            found += 1
            if found >= limit:
                break
    return found


def canon(givens, ineqs):
    """Smallest encoding over the 8 grid symmetries and the value complement.

    Complement (v -> 5 - v) reverses every inequality, which is the same puzzle
    seen from the other side, so it counts as a duplicate.
    """
    def cell_maps():
        maps = []
        for transpose in (False, True):
            for flip_r in (False, True):
                for flip_c in (False, True):
                    def f(i, transpose=transpose, flip_r=flip_r, flip_c=flip_c):
                        r, c = divmod(i, N)
                        if transpose:
                            r, c = c, r
                        if flip_r:
                            r = N - 1 - r
                        if flip_c:
                            c = N - 1 - c
                        return r * N + c
                    maps.append(f)
        return maps

    best = None
    for f in cell_maps():
        for complement in (False, True):
            g = sorted((f(c), (N + 1 - d) if complement else d) for c, d in givens)
            directed = []
            for a, b, sign in ineqs:
                lo, hi = (a, b) if sign == "<" else (b, a)  # lo < hi in value
                directed.append((f(lo), f(hi)) if not complement else (f(hi), f(lo)))
            key = (tuple(g), tuple(sorted(directed)))
            if best is None or key < best:
                best = key
    return best


def fixture_from_source():
    text = FACTORY.read_text()
    count_match = re.search(r"const COUNT: int = (\d+)", text)
    arr_match = re.search(r"const FIXTURES: Array = (\[.*?^\])\n", text, re.S | re.M)
    return json.loads(arr_match.group(1)), int(count_match.group(1))


def to_directed_ineq(square, a, b):
    return [a, b, "<" if square[a] < square[b] else ">"]


def build_candidate(rng, n_givens, n_ineqs):
    """Return a uniquely solvable candidate level, or None.

    Randomly picks a Latin square, reveals n_givens cells and n_ineqs true
    inequalities, then adds true inequalities until the puzzle has one solution.
    """
    square = rng.choice(SQUARES)
    cells = list(range(16))
    rng.shuffle(cells)
    givens = [[c, square[c]] for c in sorted(cells[:n_givens])]
    slots = PAIRS[:]
    rng.shuffle(slots)
    ineqs = [to_directed_ineq(square, a, b) for a, b in sorted(slots[:n_ineqs])]
    remaining = slots[n_ineqs:]
    while solution_count(
        [tuple(g) for g in givens], [tuple(q) for q in ineqs]) != 1:
        if not remaining:
            return None
        a, b = remaining.pop()
        ineqs.append(to_directed_ineq(square, a, b))
    ineqs.sort()
    return {"givens": givens, "inequalities": ineqs, "solution": square}


def build_level(rng, n_givens, n_ineqs, seen, tries=40):
    """Best of several unique candidates: fewest total clues, not seen before."""
    best = None
    for _ in range(tries):
        cand = build_candidate(rng, n_givens, n_ineqs)
        if cand is None:
            continue
        key = canon([tuple(g) for g in cand["givens"]], [tuple(q) for q in cand["inequalities"]])
        if key in seen:
            continue
        size = len(cand["givens"]) * 2 + len(cand["inequalities"])
        if best is None or size < best[0]:
            best = (size, key, cand)
    if best is None:
        return None
    seen.add(best[1])
    return best[2]


BREATHERS = (9, 18, 27, 36, 45, 54)  # 1-based board numbers


def effort(level):
    """Difficulty score: backtracking nodes over the whole board (no early stop).

    Cells are filled row-major. A node is one digit tried at the current cell
    (1..4 in order). A try is rejected by a given, a repeat in the row or column
    so far, or an inequality whose other end is already filled. Every node counts,
    so the score is the search effort, not a clue count. Mirrored in
    games/futoshiki-terrace/tests/test_breathers.gd.
    """
    givens = {c: d for c, d in level["givens"]}
    # inequality checked when its later cell (b) is placed: (a, sign)
    later = {}
    for a, b, sign in level["inequalities"]:
        later.setdefault(max(a, b), []).append((min(a, b), a, b, sign))
    grid = [0] * (N * N)
    count = 0

    def place(pos):
        nonlocal count
        if pos == N * N:
            return
        r, c = divmod(pos, N)
        for d in range(1, N + 1):
            count += 1
            if pos in givens and givens[pos] != d:
                continue
            if any(grid[r * N + k] == d for k in range(c)):
                continue
            if any(grid[k * N + c] == d for k in range(r)):
                continue
            grid[pos] = d
            ok = True
            for _, a, b, sign in later.get(pos, []):
                if (grid[a] < grid[b]) != (sign == "<"):
                    ok = False
                    break
            if ok:
                place(pos + 1)
            grid[pos] = 0

    place(0)
    return count


def breather_order(levels):
    """Fixed permutation: easiest board first, breathers at BREATHERS, rest rising.

    Score ties break by name, so the order depends only on the set of boards.
    Board 1 keeps its current board if that board is among the 3 easiest.
    """
    scores = {lv["name"]: effort(lv) for lv in levels}
    rank = sorted(range(len(levels)), key=lambda i: (scores[levels[i]["name"]], levels[i]["name"]))
    easiest = rank[:3]
    first = 0 if 0 in easiest else rank[0]
    queue = [i for i in rank if i != first]
    slots = [None] * len(levels)
    slots[0] = first
    # breathers take the easiest remaining boards first, then the rest rise
    breather_slots = [p - 1 for p in BREATHERS if p - 1 < len(levels)]
    queue_iter = iter(queue)
    for s in breather_slots:
        slots[s] = next(queue_iter)
    rest = [i for i in queue if i not in {slots[s] for s in breather_slots}]
    free = [s for s in range(len(levels)) if slots[s] is None]
    for s, i in zip(free, rest):
        slots[s] = i
    ordered = [levels[i] for i in slots]
    assert len(ordered) == len(levels) and len(set(slots)) == len(levels)
    scored = [scores[lv["name"]] for lv in ordered]
    assert scored[0] <= sorted(scored)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        before = scored[p - 5:p - 1]
        assert scored[p - 1] < sum(before) / 4 and scored[p - 1] < scored[p], "no breather at %d" % p
    return ordered


def schedule(j, total):
    """Clue targets for generated level j (0-based) of total. Fewer givens later."""
    f = j / max(1, total - 1)
    if f < 0.15:
        g = 3
    elif f < 0.35:
        g = 2
    elif f < 0.65:
        g = 1
    else:
        g = 0
    k = round(11 - 4 * f)  # 11 easing toward 7 inequalities
    return g, k


def main():
    write = "--write" in sys.argv
    existing, old_count = fixture_from_source()
    assert old_count == len(existing), (old_count, len(existing))

    seen = set()
    rows = []
    for idx, fx in enumerate(existing):
        givens = [tuple(g) for g in fx["givens"]]
        ineqs = [tuple(q) for q in fx["inequalities"]]
        n = solution_count(givens, ineqs)
        assert n == 1, "existing level %d has %d solutions" % (idx + 1, n)
        assert satisfies(fx["solution"], givens, ineqs), "existing level %d solution wrong" % (idx + 1)
        seen.add(canon(givens, ineqs))
        rows.append((idx + 1, fx["name"], len(givens), len(ineqs), "kept"))

    rng = random.Random(SEED)
    new_levels = []
    generated = TARGET_COUNT - len(existing)
    names = [n for n in NAMES if n not in {f["name"] for f in existing}]
    assert len(names) >= generated and len(set(names)) == len(names), "name pool too small"
    for j in range(generated):
        g, k = schedule(j, generated)
        level = None
        attempts = 0
        while level is None:
            attempts += 1
            assert attempts < 5000, "could not build level %d" % (len(existing) + j + 1)
            level = build_level(rng, g, k, seen)
        name = names[j]
        new_levels.append({"name": name, **level})
        rows.append((len(existing) + j + 1, name, len(level["givens"]),
                     len(level["inequalities"]), "generated"))

    fixtures = breather_order(existing + new_levels)
    assert len(fixtures) == TARGET_COUNT

    # Final independent checks over the whole set.
    names_all = [f["name"] for f in fixtures]
    assert len(set(names_all)) == len(names_all), "duplicate names"
    keys = set()
    for f in fixtures:
        givens = [tuple(g) for g in f["givens"]]
        ineqs = [tuple(q) for q in f["inequalities"]]
        assert solution_count(givens, ineqs) == 1
        assert satisfies(f["solution"], givens, ineqs)
        keys.add(canon(givens, ineqs))
    assert len(keys) == TARGET_COUNT, "duplicate level under symmetry"

    print("levels: %d -> %d" % (len(existing), TARGET_COUNT), file=sys.stderr)
    for n, name, g, k, src in rows:
        print("  %2d %-18s givens=%d ineq=%2d %s" % (n, name, g, k, src), file=sys.stderr)

    const_lines = ["const FIXTURES: Array = ["]
    entries = []
    for f in fixtures:
        entries.append("    " + json.dumps(
            {"name": f["name"], "givens": f["givens"],
             "inequalities": f["inequalities"], "solution": f["solution"]},
            separators=(",", ":")))
    const_lines.append(",\n".join(entries))
    const_lines.append("]")
    fixtures_text = "\n".join(const_lines)

    if write:
        text = FACTORY.read_text()
        text = re.sub(r"const COUNT: int = \d+", "const COUNT: int = %d" % TARGET_COUNT, text)
        text = re.sub(r"const FIXTURES: Array = \[.*?^\]\n",
                      lambda _m: fixtures_text + "\n", text, count=1, flags=re.S | re.M)
        FACTORY.write_text(text)
        print("wrote %s" % FACTORY, file=sys.stderr)
    else:
        print(fixtures_text)


if __name__ == "__main__":
    main()
