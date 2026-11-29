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

Breather order (QA checklist L6): board sizes stay in ascending bands; each band
gets its breather boards (BREATHERS, 1-based) from its easiest boards by solver
effort, see difficulty() and breather_order().

Usage:
  python3 tools/levelgen/kuromasu-windows.py > games/kuromasu-windows/scripts/level_factory.gd
  python3 tools/levelgen/kuromasu-windows.py --reorder
      rewrites scripts/level_factory.gd in place with the breather order, keeping every
      board's contents (checked before writing); use it on an existing factory file.
The summary (scores, sizes) goes to stderr.
"""
import json
import random
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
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


# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = [9, 18, 27, 36, 45, 54]
FACTORY = ROOT / "games" / "kuromasu-windows" / "scripts" / "level_factory.gd"
FACTORY_MARKER = "const FIXTURES:Array="


def side_of(entry):
    return int(entry.get("size", 4))


def difficulty(n, clue_list):
    """Solver effort: legal partial placements in a row-major backtracking search.

    Cells 0..n*n-1 are filled in order. Clue cells are fixed white. An open cell is
    tried white, then black; black is refused next to a black square, and a placement
    counts when every clue sharing its row or column can still reach its count. The
    whole tree is searched (no early stop). games/kuromasu-windows/tests/
    test_breathers.gd counts the same placements.
    """
    total = n * n
    clue_map = {p: v for p, v in clue_list}
    state = [0] * total
    for p in clue_map:
        state[p] = 2
    lines = {
        p: [q for q in clue_map if q // n == p // n or q % n == p % n]
        for p in range(total)
    }
    nodes = [0]

    def place(i):
        while i < total and state[i] != 0:
            i += 1
        if i == total:
            return
        for value in (2, 1):
            if value == 1 and any(state[q] == 1 for q in neighbors(i, n)):
                continue
            state[i] = value
            if all(_clue_possible(state, n, clue_map, q) for q in lines[i]):
                nodes[0] += 1
                place(i + 1)
            state[i] = 0

    if all(_clue_possible(state, n, clue_map, q) for q in clue_map):
        place(0)
    return nodes[0]


def bands(entries):
    """Contiguous (start, end) slot ranges of equal board size. Sizes must ascend."""
    spans = []
    start = 0
    for i in range(1, len(entries) + 1):
        if i == len(entries) or side_of(entries[i]) != side_of(entries[start]):
            spans.append((start, i))
            start = i
    sizes = [side_of(entries[s]) for s, _ in spans]
    assert sizes == sorted(set(sizes)), "board sizes must ascend, one band per size"
    return spans


def breather_order(entries):
    """Fixed permutation that keeps every size band in place (ascending sizes).

    Board 1 stays first when it is among the three easiest boards; otherwise the
    easiest board of the first band becomes board 1. Inside each band the easiest
    remaining boards fill that band's breather slots, and the rest keep ascending
    score order in the free slots. Ties break by original index.
    """
    scores = [difficulty(side_of(e), e["clues"]) for e in entries]
    ordered = [None] * len(entries)
    spans = bands(entries)
    first = 0
    if scores[0] > sorted(scores)[2]:
        start, end = spans[0]
        first = min(range(start, end), key=lambda i: (scores[i], i))
    ordered[0] = entries[first]
    for start, end in spans:
        members = [i for i in range(start, end) if i != first]
        slots = [s for s in range(start, end) if s != 0]
        breather_slots = [p - 1 for p in BREATHERS if start <= p - 1 < end]
        members.sort(key=lambda i: (scores[i], i))
        for slot, idx in zip(breather_slots, members):
            ordered[slot] = entries[idx]
        free = [s for s in slots if s not in breather_slots]
        for slot, idx in zip(free, members[len(breather_slots):]):
            ordered[slot] = entries[idx]
    assert all(e is not None for e in ordered), "every slot filled"
    return ordered


def check_breathers(entries):
    """Board 1 is among the three easiest. Each breather scores below the mean of the
    up to four same-band boards before it and below the board after it."""
    scores = [difficulty(side_of(e), e["clues"]) for e in entries]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    spans = bands(entries)
    for p in BREATHERS:
        b = p - 1
        start, end = next(s for s in spans if s[0] <= b < s[1])
        assert b + 1 < end, "breather %d needs a same-band board after it" % p
        before = scores[max(start, b - 4):b]
        assert before and scores[b] * len(before) < sum(before), "no breather at board %d" % p
        assert scores[b] < scores[b + 1], "breather %d is not below board %d" % (p, p + 1)
    return scores


def parse_fixtures(text):
    start = text.index(FACTORY_MARKER) + len(FACTORY_MARKER)
    entries, _ = json.JSONDecoder().raw_decode(text, start)
    for entry in entries:
        entry["clues"] = sorted([p, v] for p, v in entry["clues"])
    return entries


def canonical_entry(entry):
    return json.dumps(
        {k: entry[k] for k in sorted(entry)}, sort_keys=True)


def verify_entry(entry):
    n = side_of(entry)
    clues = {p: v for p, v in entry["clues"]}
    black = [bool((entry["solution"] >> p) & 1) for p in range(n * n)]
    found, _ = count_solutions(n, clues, 3)
    truth = [1 if b else 2 for b in black]
    return len(found) == 1 and found[0] == truth and valid_solution(n, clues, black)


def factory_text(entries):
    body = []
    for e in entries:
        clue_text = "[" + ",".join("[%d,%d]" % (p, v) for p, v in e["clues"]) + "]"
        if "size" in e:
            body.append('\t{"name":"%s","size":%d,"clues":%s,"solution":%d}' % (
                e["name"], e["size"], clue_text, e["solution"]))
        else:
            body.append('\t{"name":"%s","clues":%s,"solution":%d}' % (
                e["name"], clue_text, e["solution"]))
    lines = [
        "extends RefCounted",
        "## Original Kuromasu Windows boards, 4x4 through 7x7, in ramp order. Each board's",
        "## solution was proven the only one by an exhaustive solver in",
        "## tools/levelgen/kuromasu-windows.py; tests re-check every board.",
        "const COUNT:int=%d" % len(entries),
        FACTORY_MARKER + "[",
        ",\n".join(body),
        "]",
        "static func make(index:int)->Dictionary:",
        "    var fixture:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]",
        '    return {"name":fixture["name"],"size":int(fixture.get("size",4)),',
        '        "clues":fixture["clues"].duplicate(true)}',
        "static func reference_solution(index:int)->Array:",
        "    var fixture:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]",
        '    var cells:int=int(fixture.get("size",4))*int(fixture.get("size",4))',
        '    var mask:int=int(fixture["solution"])',
        "    var entries:Array=[]",
        "    for p in range(cells):",
        "        entries.append(1 if (mask & (1<<p))!=0 else 2)",
        "    return entries",
    ]
    return "\n".join(lines) + "\n"


def reorder_factory():
    """Reorder the boards already in level_factory.gd. Board contents are not changed:
    the multiset of entries is compared before and after, and every board is re-solved."""
    text = FACTORY.read_text(encoding="utf-8")
    entries = parse_fixtures(text)
    before = sorted(canonical_entry(e) for e in entries)
    ordered = breather_order(entries)
    assert sorted(canonical_entry(e) for e in ordered) == before, "reorder changed contents"
    for index, e in enumerate(ordered, start=1):
        assert verify_entry(e), "board %d failed verification" % index
    scores = check_breathers(ordered)
    FACTORY.write_text(factory_text(ordered), encoding="utf-8")
    for index, (e, score) in enumerate(zip(ordered, scores), start=1):
        sys.stderr.write("board %2d  %dx%d  clues %2d  score %8d  %s\n" % (
            index, side_of(e), side_of(e), len(e["clues"]), score, e["name"]))
    sys.stderr.write("wrote %s\n" % FACTORY)
    return 0


def main():
    if "--reorder" in sys.argv[1:]:
        return reorder_factory()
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

    entries = []
    for index, (name, n, clues, mask, _, _) in enumerate(rows):
        entry = {"name": name, "clues": [[p, v] for p, v in sorted(clues.items())],
                 "solution": mask}
        if index >= len(EXISTING):
            entry["size"] = n
        entries.append(entry)
    entries = breather_order(entries)
    scores = check_breathers(entries)
    for index, (e, score) in enumerate(zip(entries, scores), start=1):
        sys.stderr.write("board %2d  %dx%d  clues %2d  score %8d  %s\n" % (
            index, side_of(e), side_of(e), len(e["clues"]), score, e["name"]))
    sizes = {}
    for e in entries:
        sizes[side_of(e)] = sizes.get(side_of(e), 0) + 1
    sys.stderr.write("levels %d; sizes %s; every level has exactly 1 solution (checked with limit 3); %.1f s\n" % (
        len(entries), ", ".join("%dx%d x%d" % (k, k, v) for k, v in sorted(sizes.items())),
        time.time() - started))
    sys.stdout.write(factory_text(entries))
    return 0


if __name__ == "__main__":
    sys.exit(main())
