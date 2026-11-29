#!/usr/bin/env python3
"""Generate and verify the 60 fixed Ripple Rooms levels (stdlib only, deterministic).

Puzzle model (matches games/ripple-rooms/scripts/rules.gd):
  - 4x4 grid, cells indexed row-major 0..15.
  - Irregular rooms: 4..8 rooms, each a connected set of 2..4 cells, partitioning the grid.
  - Each room holds 1..its size exactly once.
  - Ripple: two equal digits k in the same row or column need |distance| > k.
  - givens: [cell, digit] pairs that are part of the puzzle.

Levels 1..6 are copied verbatim from the FIXTURES in
games/ripple-rooms/scripts/level_factory.gd. Levels 7..60 are generated here with a
fixed seed. Every level is checked by an exhaustive solver: the reference solution
must satisfy the rules, the clue set must admit exactly one solution, and no two
levels may match under the 8 grid symmetries.

Output: the GDScript source for games/ripple-rooms/scripts/level_data.gd on stdout.
A short report goes to stderr.

Breathers (QA checklist L6): boards 9, 18, 27, 36, 45, 54 are easier "breather" boards.
Difficulty is solver effort from `difficulty()`: the number of legal partial placements a
row-major backtracking search makes over the whole board (no early stop). `breather_order()`
is a fixed permutation of the 60 boards; names travel with their boards.

Usage (from the worktree root):
  python3 tools/levelgen/ripple-rooms.py > games/ripple-rooms/scripts/level_data.gd
  python3 tools/levelgen/ripple-rooms.py --reorder
                                                  # only reorder the 60 LEVELS already in
                                                  # scripts/level_data.gd; contents unchanged
"""
import json
import random
import re
import sys
from pathlib import Path

N = 4
CELLS = N * N
TOTAL_LEVELS = 60
SEED = 20261129
ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "ripple-rooms" / "scripts" / "level_factory.gd"
LEVEL_DATA = ROOT / "games" / "ripple-rooms" / "scripts" / "level_data.gd"
# One level per line in level_data.gd, each ending with "},".
LEVEL_LINE_RE = re.compile(r'^\{"name".*\},$', re.M)
# 1-based board numbers that must be breathers (QA checklist L6).
BREATHERS = [9, 18, 27, 36, 45, 54]

# Original names in the game's tone. Levels 1..6 keep their existing names.
NAMES = [
    "Still Water", "Lamp Lane", "Mossy Steps", "Pebble Row", "Willow Court",
    "Kettle House", "Reed Bank", "Heron Pond", "Cedar Yard", "Fern Gate",
    "Pine Hollow", "Clover Field", "Harbor Light", "Maple Lane", "Thistle Path",
    "Old Mill", "Sparrow Hill", "Linen Room", "Foxglove Walk", "Ivy Corner",
    "Lantern Row", "Milk Churn", "Quarry Edge", "Bramble Bend", "Cinder Hall",
    "Honey Cellar", "Plum Terrace", "Juniper Shelf", "Copper Weir", "Tallow Yard",
    "Moss Garden", "Dove Cottage", "Salt Marsh", "Wren Cove", "Stone Stairs",
    "Ember Court", "Bell Tower", "Hazel Wood", "Puddle Lane", "Quiet Wharf",
    "Cobble Square", "Lilac Gardens", "Bracken Hill", "Attic Rooms", "Orchid House",
    "Brass Pier", "Tern Island", "Lichen Wall", "Silver Brook", "Gull Terrace",
    "Marigold Lane", "Hearth Step", "Cloud Meadow", "Pearl Orchard",
]


def neighbors(p):
    r, c = divmod(p, N)
    out = []
    if r > 0:
        out.append(p - N)
    if r < N - 1:
        out.append(p + N)
    if c > 0:
        out.append(p - 1)
    if c < N - 1:
        out.append(p + 1)
    return out


def room_map(rooms):
    out = [-1] * CELLS
    for i, room in enumerate(rooms):
        for p in room:
            out[p] = i
    return out


def ripple_conflict(p, q, v):
    pr, pc = divmod(p, N)
    qr, qc = divmod(q, N)
    if pr == qr:
        return abs(pc - qc) <= v
    if pc == qc:
        return abs(pr - qr) <= v
    return False


def connected(room):
    members = set(room)
    seen = {room[0]}
    stack = [room[0]]
    while stack:
        here = stack.pop()
        for nxt in neighbors(here):
            if nxt in members and nxt not in seen:
                seen.add(nxt)
                stack.append(nxt)
    return len(seen) == len(members)


def valid_rooms(rooms):
    if not 4 <= len(rooms) <= 8:
        return False
    flat = sorted(p for room in rooms for p in room)
    if flat != list(range(CELLS)):
        return False
    return all(2 <= len(room) <= 4 and connected(room) for room in rooms)


def local_ok(rooms, mp, entries, p):
    v = entries[p]
    for q in range(CELLS):
        if q == p or entries[q] == 0:
            continue
        if entries[q] == v and (mp[q] == mp[p] or ripple_conflict(p, q, v)):
            return False
    return True


def count_solutions(rooms, givens, limit=2):
    """Exhaustive count of complete legal fillings, stopping once `limit` are found."""
    mp = room_map(rooms)
    entries = [0] * CELLS
    for p, v in givens.items():
        entries[p] = v
    for p in givens:
        if not local_ok(rooms, mp, entries, p):
            return 0
    found = [0]

    def search():
        best, best_opts = None, None
        for p in range(CELLS):
            if entries[p]:
                continue
            opts = []
            for v in range(1, len(rooms[mp[p]]) + 1):
                entries[p] = v
                if local_ok(rooms, mp, entries, p):
                    opts.append(v)
                entries[p] = 0
            if not opts:
                return
            if best_opts is None or len(opts) < len(best_opts):
                best, best_opts = p, opts
        if best is None:
            found[0] += 1
            return
        for v in best_opts:
            entries[best] = v
            search()
            entries[best] = 0
            if found[0] >= limit:
                return

    search()
    return found[0]


def random_solution(rooms, rng):
    mp = room_map(rooms)
    entries = [0] * CELLS

    def search():
        best, best_opts = None, None
        for p in range(CELLS):
            if entries[p]:
                continue
            opts = []
            for v in range(1, len(rooms[mp[p]]) + 1):
                entries[p] = v
                if local_ok(rooms, mp, entries, p):
                    opts.append(v)
                entries[p] = 0
            if not opts:
                return False
            if best_opts is None or len(opts) < len(best_opts):
                best, best_opts = p, opts
        if best is None:
            return True
        rng.shuffle(best_opts)
        for v in best_opts:
            entries[best] = v
            if search():
                return True
            entries[best] = 0
        return False

    return list(entries) if search() else None


def random_rooms(rng, weights):
    sizes = [2, 3, 4]
    for _ in range(20000):
        unassigned = set(range(CELLS))
        rooms = []
        ok = True
        while unassigned:
            start = rng.choice(sorted(unassigned))
            size = rng.choices(sizes, weights)[0]
            room = [start]
            unassigned.discard(start)
            while len(room) < size:
                frontier = sorted({nxt for here in room for nxt in neighbors(here)
                                   if nxt in unassigned})
                if not frontier:
                    break
                nxt = rng.choice(frontier)
                room.append(nxt)
                unassigned.discard(nxt)
            if len(room) < 2:
                ok = False
                break
            rooms.append(room)
        if ok and valid_rooms(rooms):
            return rooms
    raise RuntimeError("could not sample a room layout")


def targets(level_number):
    """Givens aimed for at each level number (1-based). Fewer givens = harder."""
    if level_number <= 12:
        givens = 8
    elif level_number <= 20:
        givens = 7
    elif level_number <= 30:
        givens = 6
    elif level_number <= 40:
        givens = 5
    elif level_number <= 50:
        givens = 4
    else:
        givens = 3
    weights = [0.5, 0.4, 0.1] if level_number <= 20 else [0.2, 0.45, 0.35]
    return givens, weights


def make_generated(rng, level_number):
    givens_target, weights = targets(level_number)
    while True:
        rooms = random_rooms(rng, weights)
        solution = random_solution(rooms, rng)
        if solution is not None:
            break
    givens = {p: solution[p] for p in range(CELLS)}
    order = list(range(CELLS))
    rng.shuffle(order)
    for p in order:
        if len(givens) <= givens_target:
            break
        trial = dict(givens)
        del trial[p]
        if count_solutions(rooms, trial, 2) == 1:
            givens = trial
    return rooms, givens, solution


def verify(label, rooms, givens, solution):
    if not valid_rooms(rooms):
        raise AssertionError(label + ": invalid room layout")
    mp = room_map(rooms)
    entries = list(solution)
    for p in range(CELLS):
        if not 1 <= entries[p] <= len(rooms[mp[p]]):
            raise AssertionError(label + ": solution digit outside its room")
        if not local_ok(rooms, mp, entries, p):
            raise AssertionError(label + ": solution breaks a rule")
    for p, v in givens.items():
        if solution[p] != v:
            raise AssertionError(label + ": given disagrees with solution")
    found = count_solutions(rooms, givens, 3)
    if found != 1:
        raise AssertionError("%s: %d solutions found, need exactly 1" % (label, found))
    return found


def _transform(p, swap, flip_r, flip_c):
    r, c = divmod(p, N)
    if swap:
        r, c = c, r
    if flip_r:
        r = N - 1 - r
    if flip_c:
        c = N - 1 - c
    return r * N + c


SYMMETRIES = [(s, fr, fc) for s in (False, True) for fr in (False, True) for fc in (False, True)]


def canonical(rooms, givens):
    best = None
    for swap, fr, fc in SYMMETRIES:
        key = (
            tuple(sorted(tuple(sorted(_transform(p, swap, fr, fc) for p in room)) for room in rooms)),
            tuple(sorted((_transform(p, swap, fr, fc), v) for p, v in givens.items())),
        )
        if best is None or key < best:
            best = key
    return best


def gdscript_entry(level):
    return json.dumps(level, separators=(",", ":"), ensure_ascii=False)


def difficulty(entry):
    """Solver effort: legal partial placements in a row-major backtracking search.

    Cells are filled 0..15 in order; digit v is tried from 1 up to the size of the cell's
    room. A digit is legal when no earlier cell in the same room holds it, no earlier cell
    in the same row or column breaks the ripple rule, and it matches a given on its cell.
    Every legal placement counts one node. The search runs over the whole board (no early
    stop). games/ripple-rooms/tests/test_breathers.gd counts the same nodes.
    """
    room_of = [-1] * CELLS
    size_of = [0] * CELLS
    for ri, room in enumerate(entry["rooms"]):
        for p in room:
            room_of[int(p)] = ri
            size_of[int(p)] = len(room)
    givens = {int(p): int(v) for p, v in entry["givens"]}
    grid = [0] * CELLS
    nodes = 0

    def clash(i, v):
        for q in range(i):
            if grid[q] == v and (room_of[q] == room_of[i] or ripple_conflict(q, i, v)):
                return True
        return False

    def place(i):
        nonlocal nodes
        if i == CELLS:
            return
        for v in range(1, size_of[i] + 1):
            if clash(i, v):
                continue
            if i in givens and givens[i] != v:
                continue
            grid[i] = v
            nodes += 1
            place(i + 1)
            grid[i] = 0

    place(0)
    return nodes


def breather_order(entries):
    """Fixed permutation: board 1 is the easiest, breathers take the next easiest.

    The remaining boards keep their score order, so each breather drops below the
    boards before and after it. Board 1 keeps its place only when it is already among
    the three easiest boards.
    """
    count = len(entries)
    scores = [difficulty(e) for e in entries]
    rank = sorted(range(count), key=lambda i: (scores[i], i))
    first = 0 if 0 in rank[:3] else rank[0]
    rest = [i for i in rank if i != first]
    breather_slots = [p - 1 for p in BREATHERS]
    slot_of = {first: 0}
    for slot, idx in zip(breather_slots, rest):
        slot_of[idx] = slot
    free = [s for s in range(1, count) if s not in breather_slots]
    remaining = [i for i in rest if i not in slot_of]
    for slot, idx in zip(free, remaining):
        slot_of[idx] = slot
    ordered = [None] * count
    for idx, slot in slot_of.items():
        ordered[slot] = entries[idx]
    assert all(e is not None for e in ordered), "every slot filled"
    return ordered


def check_breathers(entries):
    """Board 1 is among the three easiest; each breather is below the mean of the four
    boards before it and below the board after it."""
    scores = [difficulty(e) for e in entries]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        b = p - 1
        before = sum(scores[b - 4:b]) / 4
        assert scores[b] < before and scores[b] < scores[b + 1], "no breather at board %d" % p
    return scores


def reorder_only():
    """Reorder the 60 LEVELS already in level_data.gd. Each level line is kept byte-for-byte
    except for its position; every board is re-verified before the file is written."""
    text = LEVEL_DATA.read_text(encoding="utf-8")
    matches = list(LEVEL_LINE_RE.finditer(text))
    if len(matches) != TOTAL_LEVELS:
        raise SystemExit("expected %d level lines, found %d" % (TOTAL_LEVELS, len(matches)))
    entries = [json.loads(m.group(0)[:-1]) for m in matches]
    for entry, m in zip(entries, matches):
        if gdscript_entry(entry) + "," != m.group(0):
            raise SystemExit("level line is not in generator format: " + entry["name"])
    for entry in entries:
        verify(entry["name"], entry["rooms"],
               {int(p): int(v) for p, v in entry["givens"]}, entry["solution"])
    ordered = breather_order(entries)
    before = sorted(gdscript_entry(e) for e in entries)
    assert before == sorted(gdscript_entry(e) for e in ordered), "contents changed"
    scores = check_breathers(ordered)
    print("difficulty (board: nodes): " + ", ".join(f"{i + 1}: {s}" for i, s in enumerate(scores)))
    print("breathers at: " + ", ".join(f"{p}({scores[p - 1]})" for p in BREATHERS))
    lines = iter([gdscript_entry(e) + "," for e in ordered])
    new_text = LEVEL_LINE_RE.sub(lambda _: next(lines), text)
    LEVEL_DATA.write_text(new_text, encoding="utf-8")
    print(f"reordered {LEVEL_DATA}")


def main():
    if "--reorder" in sys.argv:
        return reorder_only()
    factory_text = FACTORY.read_text(encoding="utf-8")
    match = re.search(r"^const FIXTURES: Array = (.*)$", factory_text, re.M)
    if match is None:
        raise SystemExit("FIXTURES constant not found in " + str(FACTORY))
    existing = json.loads(match.group(1))
    if len(existing) != 6:
        raise SystemExit("expected the 6 existing levels, found %d" % len(existing))

    levels = []
    for fx in existing:
        givens = {int(p): int(v) for p, v in fx["givens"]}
        verify(fx["name"], fx["rooms"], givens, fx["solution"])
        levels.append({"name": fx["name"], "rooms": fx["rooms"],
                       "givens": [[int(p), int(v)] for p, v in fx["givens"]],
                       "solution": fx["solution"]})

    if len(NAMES) != TOTAL_LEVELS - len(existing) or len(set(NAMES)) != len(NAMES):
        raise SystemExit("name list must hold %d unique names" % (TOTAL_LEVELS - len(existing)))
    used_names = {lv["name"] for lv in levels}
    if used_names & set(NAMES):
        raise SystemExit("generated names clash with existing levels")

    seen = {canonical(lv["rooms"], {p: v for p, v in lv["givens"]}) for lv in levels}
    rng = random.Random(SEED)
    report = []
    for number in range(len(levels) + 1, TOTAL_LEVELS + 1):
        while True:
            rooms, givens, solution = make_generated(rng, number)
            key = canonical(rooms, givens)
            if key not in seen:
                break
        seen.add(key)
        verify("level %d" % number, rooms, givens, solution)
        name = NAMES[number - 7]
        levels.append({"name": name, "rooms": rooms,
                       "givens": [[p, givens[p]] for p in sorted(givens)],
                       "solution": solution})
        sizes = sorted(len(r) for r in rooms)
        report.append("%2d %-16s givens=%d rooms=%d sizes=%s" % (
            number, name, len(givens), len(rooms), "".join(str(s) for s in sizes)))

    if len(levels) != TOTAL_LEVELS:
        raise SystemExit("expected %d levels, built %d" % (TOTAL_LEVELS, len(levels)))

    print("## Generated by tools/levelgen/ripple-rooms.py. Do not edit by hand.")
    print("## Each entry: name, rooms (cell lists), givens ([cell, digit]), solution (16 digits).")
    print("extends RefCounted")
    print("const LEVELS: Array = [")
    for level in levels:
        print(gdscript_entry(level) + ",")
    print("]")

    givens_counts = [len(lv["givens"]) for lv in levels]
    print("levels=%d" % len(levels), file=sys.stderr)
    print("\n".join(report), file=sys.stderr)
    print("givens per level: %s" % givens_counts, file=sys.stderr)
    print("all %d levels: rules satisfied, exactly one solution (exhaustive), "
          "no duplicates under symmetry" % len(levels), file=sys.stderr)


if __name__ == "__main__":
    main()
