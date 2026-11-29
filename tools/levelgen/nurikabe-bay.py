#!/usr/bin/env python3
"""Generate and verify the Nurikabe Bay boards (levels 1..60).

Stdlib only and deterministic: one fixed seed plus a per-level seed drive every
board, so the same command always prints the same GDScript. Levels 1..6 are the
original 4x4 boards and are copied verbatim; levels 7..60 are generated here.

Board model (matches games/nurikabe-bay/scripts/rules.gd):
  * square grid of side n (4..7), cell p = row * n + col
  * a clue is a land cell with a number; every land component holds exactly one
    clue and has exactly that many cells
  * sea (non-land) cells form one orthogonally connected region
  * no 2x2 block is entirely sea
  * "solution" in the factory is a bit mask: bit p set means land

Each board is accepted only when an exhaustive row-major backtracking solver
(stopping after two answers) finds exactly one answer and that answer is the
generated layout. Pruning only discards partial boards that can never be
completed (2x2 sea blocks, a sea cell cut off from the rest of the sea, a clue
whose possible island is too small, a land component with two clues or too
many cells, or a closed component with the wrong size). It never discards a
valid answer.

Breather order (QA checklist L6): board sizes stay in ascending bands (4x4, 5x5,
6x6); each band gets its breather boards (BREATHERS, 1-based) from its easiest
boards by solver effort, see difficulty() and breather_order().

Usage (from the worktree root):
  python3 tools/levelgen/nurikabe-bay.py > games/nurikabe-bay/scripts/level_factory.gd
  python3 tools/levelgen/nurikabe-bay.py --reorder
      rewrites only the FIXTURES list of scripts/level_factory.gd in place with the
      breather order, keeping every board's contents (checked before writing).
The summary (sizes, clue counts, solver effort) goes to stderr.
"""
import json
import random
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "nurikabe-bay" / "scripts" / "level_factory.gd"
FIXTURE_MARKER = "const FIXTURES: Array = ["
FIXTURE_END = "\n]\nstatic func make("

# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = [9, 18, 27, 36, 45, 54]

SEED = 20261129
TOTAL_LEVELS = 60
MIN_SIDE = 4
MAX_SIDE = 7
MAX_CLUES = 12
MAX_CLUE_NUMBER = 9

# Levels 1..6: original boards, kept exactly as they were in level_factory.gd.
# "solution" is a bit mask: bit p set means land (island), clear means sea.
EXISTING = [
    ("Shell Cove", [[2, 3], [4, 2], [12, 1]], 5205),
    ("Moss Shore", [[0, 1], [5, 1], [7, 4], [13, 1]], 43177),
    ("Stone Island", [[1, 2], [3, 1], [8, 4]], 5899),
    ("Twilight Bay", [[0, 3], [8, 2], [14, 2]], 21767),
    ("Quiet Inlet", [[4, 2], [7, 1], [13, 2], [15, 1]], 45232),
    ("Last Shore", [[0, 3], [9, 1], [12, 1], [15, 2]], 39431),
]

# Ramp: new boards per side, smallest first. 6 existing 4x4 + 8 + 34 + 12.
# Side 7 was tried and dropped: the exact solver needs about 1.5 million nodes
# per 7x7 candidate and random layouts almost never give a unique board.
PLAN = [(4, 8), (5, 34), (6, 12)]

# Islands per board, land share of all cells, and the largest single island.
ISLANDS = {4: (2, 3), 5: (3, 4), 6: (4, 6), 7: (5, 7)}
LAND_SHARE = {4: (0.33, 0.45), 5: (0.34, 0.45), 6: (0.34, 0.44), 7: (0.34, 0.43)}
MAX_ISLAND = {4: 6, 5: 7, 6: 8, 7: 9}

# Original names in the game's tone (shores, bays, islands, inlets). Checked for
# uniqueness against each other and against the existing names.
NAMES = {
    4: [
        "Pebble Isle", "Gull Point", "Reed Shore", "Sandbar Pocket",
        "Little Harbor", "Driftwood Cove", "Kelp Bend", "Tidy Lagoon",
    ],
    5: [
        "Lantern Inlet", "Salt Meadow", "Heron Bank", "Calm Lagoon",
        "Willow Spit", "Copper Shore", "Ferry Bay", "Anchor Reach",
        "Sunken Dune", "Bell Harbor", "Ember Cove", "Stilt Village",
        "Otter Bend", "Harbor Bar", "Fog Inlet", "Tern Island",
        "Shallow Mere", "Boathouse Reach", "Seal Rock", "Barley Shore",
        "Fern Hollow Bay", "Pier Tangle", "Ripple Ledge", "Sea Lantern Cove",
        "Drift Point", "Maple Strand", "Lamp Isle", "Foam Bank",
        "Quay Corner", "Mussel Creek", "Sailcloth Bay", "Tiller Inlet",
        "Glass Shoal", "Starling Spit",
    ],
    6: [
        "Long Lagoon", "Pearl Shallows", "Fishers Quay", "Crane Island",
        "Mist Harbor", "Amber Strand", "Still Waters", "Morning Reef",
        "Gull Crossing", "Cedar Shore", "Lighthouse Bay", "Wren Point",
        "Blue Channel", "Oyster Bank", "Rowboat Bay", "Silver Spit",
        "Estuary Walk",
    ],
}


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


def flood(val, n, start, ok):
    """Cells reachable from start through orthogonal steps onto values in ok."""
    seen = {start}
    stack = [start]
    while stack:
        p = stack.pop()
        for q in neighbors(p, n):
            if q not in seen and val[q] in ok:
                seen.add(q)
                stack.append(q)
    return seen


def has_sea_block(val, n):
    for r in range(n - 1):
        for c in range(n - 1):
            a = r * n + c
            if val[a] == val[a + 1] == val[a + n] == val[a + n + 1] == 1:
                return True
    return False


def sea_connected(val, n):
    sea = [p for p in range(n * n) if val[p] == 1]
    return bool(sea) and len(flood(val, n, sea[0], (1,))) == len(sea)


def valid_solution(n, clues, land):
    """Independent check of one land layout against the full rules."""
    val = [2 if land[p] else 1 for p in range(n * n)]
    if any(not land[p] for p in clues):
        return False
    if has_sea_block(val, n) or not sea_connected(val, n):
        return False
    seen = set()
    for p in range(n * n):
        if val[p] != 2 or p in seen:
            continue
        island = flood(val, n, p, (2,))
        seen |= island
        hits = [q for q in island if q in clues]
        if len(hits) != 1 or len(island) != clues[hits[0]]:
            return False
    return True


def count_solutions(n, clues, limit=2):
    """Exhaustive count of solutions, stopping once `limit` are found.

    val: 0 undecided, 1 sea, 2 land. Returns (solutions, search_nodes); each
    solution is a list of 1/2 entries in the same encoding as rules.gd.
    """
    total = n * n
    area = sum(clues.values())
    sea_total = total - area
    val = [0] * total
    for p in clues:
        val[p] = 2
    found = []
    nodes = [0]

    def consistent(i, value, sea_count):
        if value == 1:
            r, c = divmod(i, n)
            for r0 in (r - 1, r):
                for c0 in (c - 1, c):
                    if 0 <= r0 < n - 1 and 0 <= c0 < n - 1:
                        a = r0 * n + c0
                        if val[a] == val[a + 1] == val[a + n] == val[a + n + 1] == 1:
                            return False
            reach = flood(val, n, i, (0, 1))
            if sum(1 for q in reach if val[q] == 1) != sea_count:
                return False
            for clue_cell, number in clues.items():
                if len(flood(val, n, clue_cell, (0, 2))) < number:
                    return False
            return True
        comp = flood(val, n, i, (2,))
        hits = [q for q in comp if q in clues]
        if len(hits) > 1:
            return False
        closed = all(val[q] != 0 for cell in comp for q in neighbors(cell, n))
        if hits:
            number = clues[hits[0]]
            if len(comp) > number:
                return False
            if closed and len(comp) != number:
                return False
        elif closed:
            return False
        return True

    def search(start, sea_count, land_count):
        nodes[0] += 1
        if len(found) >= limit:
            return
        i = start
        while i < total and val[i] != 0:
            i += 1
        if i == total:
            if valid_solution(n, clues, [v == 2 for v in val]):
                found.append(val[:])
            return
        for value in (2, 1):
            if value == 2 and land_count + 1 > area:
                continue
            if value == 1 and sea_count + 1 > sea_total:
                continue
            val[i] = value
            sea_next = sea_count + (1 if value == 1 else 0)
            land_next = land_count + (1 if value == 2 else 0)
            if consistent(i, value, sea_next):
                search(i + 1, sea_next, land_next)
            val[i] = 0
            if len(found) >= limit:
                return

    search(0, 0, len(clues))
    return found, nodes[0]


def can_take(owner, n, p, i):
    return owner[p] == -1 and all(owner[q] in (-1, i) for q in neighbors(p, n))


def random_layout(n, rng):
    """Random island layout: one island per clue, islands never share an edge."""
    total = n * n
    k_lo, k_hi = ISLANDS[n]
    k = rng.randint(k_lo, k_hi)
    f_lo, f_hi = LAND_SHARE[n]
    area = round(total * rng.uniform(f_lo, f_hi))
    sizes = None
    for _ in range(200):
        cuts = sorted(rng.sample(range(1, area), k - 1))
        parts = [b - a for a, b in zip([0] + cuts, cuts + [area])]
        if min(parts) >= 1 and max(parts) <= MAX_ISLAND[n]:
            sizes = parts
            break
    if sizes is None:
        return None
    for _ in range(60):
        owner = [-1] * total
        seeded = True
        for i in range(k):
            cands = [p for p in range(total) if can_take(owner, n, p, i)]
            if not cands:
                seeded = False
                break
            owner[rng.choice(cands)] = i
        if not seeded:
            continue
        counts = [1] * k
        stuck = False
        while sum(counts) < area:
            open_islands = [i for i in range(k) if counts[i] < sizes[i]]
            i = rng.choice(open_islands)
            cands = sorted({
                q
                for p in range(total) if owner[p] == i
                for q in neighbors(p, n) if can_take(owner, n, q, i)
            })
            if not cands:
                stuck = True
                break
            owner[rng.choice(cands)] = i
            counts[i] += 1
        if stuck:
            continue
        val = [2 if o != -1 else 1 for o in owner]
        if has_sea_block(val, n) or not sea_connected(val, n):
            continue
        return owner, sizes
    return None


def build_level(n, seed):
    """Random layout, then a random clue cell per island; keep only unique boards."""
    rng = random.Random(seed)
    total = n * n
    for _ in range(4000):
        layout = random_layout(n, rng)
        if layout is None:
            continue
        owner, sizes = layout
        truth = [2 if o != -1 else 1 for o in owner]
        for _ in range(3):
            clues = {}
            for i, size in enumerate(sizes):
                cells = [p for p in range(total) if owner[p] == i]
                clues[rng.choice(cells)] = size
            found, nodes = count_solutions(n, clues, 2)
            if len(found) == 1 and found[0] == truth:
                return clues, owner, nodes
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
            pairs.append((r * n + c, value))
        key = tuple(sorted(pairs))
        if best is None or key < best:
            best = key
    return (n, best)


def mask_of(land):
    return sum(1 << p for p, is_land in enumerate(land) if is_land)


def side_of(entry):
    return int(entry.get("size", 4))


def difficulty(n, clue_list):
    """Solver effort: search nodes of the full exhaustive search (no early stop).

    Same search as count_solutions(): row-major, land tried before sea, with the
    rules pruning each partial board. games/nurikabe-bay/tests/test_breathers.gd
    counts the same nodes in GDScript.
    """
    clues = {p: v for p, v in clue_list}
    return count_solutions(n, clues, sys.maxsize)[1]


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
    start = text.index(FIXTURE_MARKER) + len(FIXTURE_MARKER) - 1
    entries, _ = json.JSONDecoder().raw_decode(text, start)
    for entry in entries:
        entry["clues"] = sorted([p, v] for p, v in entry["clues"])
    return entries


def canonical_entry(entry):
    return json.dumps({k: entry[k] for k in sorted(entry)}, sort_keys=True)


def verify_entry(entry):
    n = side_of(entry)
    clues = {p: v for p, v in entry["clues"]}
    land = [bool((entry["solution"] >> p) & 1) for p in range(n * n)]
    found, _ = count_solutions(n, clues, 3)
    truth = [2 if b else 1 for b in land]
    return len(found) == 1 and found[0] == truth and valid_solution(n, clues, land)


def fixture_lines(entries):
    """One GDScript line per board, in the same format the generator has always written."""
    body = []
    for e in entries:
        clue_text = "[" + ",".join("[%d,%d]" % (p, v) for p, v in e["clues"]) + "]"
        if "size" in e:
            body.append('\t{"name":"%s","size":%d,"clues":%s,"solution":%d}' % (
                e["name"], e["size"], clue_text, e["solution"]))
        else:
            body.append('\t{"name":"%s","clues":%s,"solution":%d}' % (
                e["name"], clue_text, e["solution"]))
    return body


def splice_fixtures(text, entries):
    """Replace only the FIXTURES list; the header and static functions stay as they are."""
    start = text.index(FIXTURE_MARKER)
    end = text.index(FIXTURE_END)
    return text[:start] + FIXTURE_MARKER + "\n" + ",\n".join(fixture_lines(entries)) + text[end:]


def reorder_factory():
    """Reorder the boards already in level_factory.gd. Board contents are not changed:
    the multiset of entries is compared before and after, and every board is re-solved."""
    text = FACTORY.read_text(encoding="utf-8")
    entries = parse_fixtures(text)
    if splice_fixtures(text, entries) != text:
        raise SystemExit("could not reproduce the current factory file byte for byte")
    before = sorted(canonical_entry(e) for e in entries)
    ordered = breather_order(entries)
    if sorted(canonical_entry(e) for e in ordered) != before:
        raise SystemExit("reorder changed board contents")
    for index, e in enumerate(ordered, start=1):
        if not verify_entry(e):
            raise SystemExit("board %d failed verification" % index)
    scores = check_breathers(ordered)
    FACTORY.write_text(splice_fixtures(text, ordered), encoding="utf-8")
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
        land = [bool((mask >> p) & 1) for p in range(n * n)]
        found, _ = count_solutions(n, clues, 2)
        truth = [2 if b else 1 for b in land]
        if len(found) != 1 or found[0] != truth or not valid_solution(n, clues, land):
            raise SystemExit("existing board %r is not uniquely solved by its mask" % name)
        if canonical(n, clues) in seen:
            raise SystemExit("existing board %r duplicates another" % name)
        seen.add(canonical(n, clues))
        names_taken.add(name)
        rows.append((name, n, clues, mask, 0))

    level_index = len(EXISTING)
    report = []
    for n, how_many in PLAN:
        block = []
        for k in range(how_many):
            seed = SEED + (level_index + len(block) + 1) * 7919
            clues, owner, nodes = build_level(n, seed)
            key = canonical(n, clues)
            if key in seen:
                raise SystemExit("duplicate board generated at side %d index %d" % (n, k))
            seen.add(key)
            land = [o != -1 for o in owner]
            block.append((nodes, clues, land))
        # Ramp inside each side: boards that need less solver effort come first.
        block.sort(key=lambda item: item[0])
        for offset, (nodes, clues, land) in enumerate(block):
            name = NAMES[n][offset]
            if name in names_taken:
                raise SystemExit("duplicate level name %r" % name)
            names_taken.add(name)
            rows.append((name, n, clues, mask_of(land), nodes))
            level_index += 1
            report.append((level_index, n, len(clues), sum(land), nodes))

    if len(rows) != TOTAL_LEVELS:
        raise SystemExit("expected %d levels, built %d" % (TOTAL_LEVELS, len(rows)))

    # Re-verify every final board from scratch: exactly one solution, equal to the
    # stored mask, rule-valid, and within the size and clue limits.
    verified = set()
    for index, (name, n, clues, mask, _) in enumerate(rows, start=1):
        if not (MIN_SIDE <= n <= MAX_SIDE) or not (2 <= len(clues) <= MAX_CLUES):
            raise SystemExit("level %d has an unsupported shape" % index)
        if any(not (1 <= v <= MAX_CLUE_NUMBER) for v in clues.values()):
            raise SystemExit("level %d has a clue out of range" % index)
        land = [bool((mask >> p) & 1) for p in range(n * n)]
        found, _ = count_solutions(n, clues, 3)
        truth = [2 if b else 1 for b in land]
        if len(found) != 1 or found[0] != truth or not valid_solution(n, clues, land):
            raise SystemExit("level %d failed verification" % index)
        key = canonical(n, clues)
        if key in verified:
            raise SystemExit("level %d duplicates an earlier board" % index)
        verified.add(key)

    sizes = {}
    for _, n, _, _, _ in rows:
        sizes[n] = sizes.get(n, 0) + 1
    for index, (name, n, clues, mask, nodes) in enumerate(rows, start=1):
        if index <= len(EXISTING):
            sys.stderr.write("level %2d  %dx%d  clues %2d  existing  %s\n" % (
                index, n, n, len(clues), name))
    for level, n, clued, land_count, nodes in report:
        sys.stderr.write("level %2d  %dx%d  clues %2d  land %2d  solver nodes %9d\n" % (
            level, n, n, clued, land_count, nodes))
    sys.stderr.write("levels %d; sizes %s; every level has exactly 1 solution "
                     "(checked with limit 3); %.1f s\n" % (
                         len(rows),
                         ", ".join("%dx%d x%d" % (k, k, v) for k, v in sorted(sizes.items())),
                         time.time() - started))

    entries = []
    for index, (name, n, clues, mask, _) in enumerate(rows):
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
    body = fixture_lines(entries)

    print("extends RefCounted")
    print("## Original Nurikabe Bay boards, 4x4 through 7x7, in ramp order. Each board's")
    print("## solution was proven the only one by an exhaustive solver in")
    print("## tools/levelgen/nurikabe-bay.py; tests re-check every board.")
    print("const COUNT: int = %d" % TOTAL_LEVELS)
    print("const FIXTURES: Array = [")
    print(",\n".join(body))
    print("]")
    print("static func make(index: int) -> Dictionary:")
    print("    var source: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]")
    print('    return {"name": source["name"], "size": int(source.get("size", 4)),')
    print('        "clues": source["clues"].duplicate(true)}')
    print("static func reference_solution(index: int) -> Array:")
    print("    var source: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]")
    print('    var side: int = int(source.get("size", 4))')
    print('    var mask: int = int(source["solution"])')
    print("    var result: Array = []")
    print("    for id in range(side * side):")
    print("        result.append(2 if (mask & (1 << id)) != 0 else 1)")
    print("    return result")


if __name__ == "__main__":
    sys.exit(main())
