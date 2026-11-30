#!/usr/bin/env python3
"""Deterministic level generator for Battleship Harbor (Python 3, stdlib only).

Board model (mirrors scripts/rules.gd):
  5x5 grid, cell id = row * 5 + col. One fleet of ships 3+2+1: each ship is a
  straight run of orthogonally adjacent cells, ships never touch (not even
  diagonally). Row and column ship totals are always shown as hints. Clues
  are pre-filled cells: value 1 = ship, value 2 = water.

Solver: every valid fleet is enumerated exhaustively once. A board's solution
set is the fleets that match its row/column totals and clues. A board is
accepted only when that set has exactly one member.

Level plan (mirrors scripts/level_plan.gd): a board's ideas are read from its
row totals, column totals and clues only. Boards are scheduled slot by slot:
  - board 1 has the fewest ideas (one: a shown water square);
  - each board adds at most one idea not seen on an earlier board;
  - a new idea arrives at least every MAX_GAP (12) boards, on the arrival board
    itself, and the next two boards use it again;
  - breathers (every 9th board) carry one more clue than the run around them.

Usage:
  python3 tools/levelgen/battleship-harbor.py            # print report
  python3 tools/levelgen/battleship-harbor.py --write FACTORY_PATH
      patches COUNT, the FIXTURES constant and the header comment in
      scripts/level_factory.gd; all other factory code is left untouched.
  python3 tools/levelgen/battleship-harbor.py --fresh SEED [--count N] [--out PATH]
      makes N new verified boards (default 20) from SEED, none sharing a fleet
      class with a shipped board. Writes nothing under games/; --out writes JSON
      only to the path given. Prints one final FRESH line; exit 0 only when
      made == verified == N.
"""
import os
import random
import re
import sys
import time
import json
from collections import defaultdict

SEED = 20261130
FRESH_COUNT = 20
SLUG = "battleship-harbor"
TRIES = 40
SAMPLE = 400
SIZE = 5
FLEET = (3, 2, 1)
COUNT = 150
BREATHER_STEP = 9
MAX_GAP = 12
CORNERS = {0, 4, 20, 24}
CENTRE = 12

# Ideas, in the order they are introduced (board number, tag). Every idea is a
# feature of the board data. Board 1 uses only "water_given" (no corner or centre
# water, no touching squares, no ship clue). Every fleet on 5x5 leaves an empty row
# or column (checked over all 3944 fleets), so an empty line is a core fact, not an idea.
ARRIVALS = [
    (1, "water_given"),      # a shown water square
    (2, "ship_inner"),       # a shown ship square away from the edge
    (14, "water_corner"),    # a shown water square in a corner
    (26, "ship_corner"),     # a shown ship square in a corner
    (38, "ship_edge"),       # a shown ship square on the outer edge, not a corner
    (50, "line_done"),       # a shown ship in a row or column whose total is one
    (62, "water_centre"),    # a shown water square in the centre
    (74, "ship_centre"),     # a shown ship square in the centre
    (86, "line4_row"),       # a row whose ship total is four
    (98, "line4_col"),       # a column whose ship total is four
    (110, "adjacent_water"), # two shown water squares touching side by side
    (122, "adjacent_ship"),  # two shown ship squares touching side by side
    (134, "mixed_touch"),    # a shown ship touching a shown water square side by side
    (146, "mixed_diag"),     # a shown ship and a shown water square touching only diagonally
]
ARRIVAL_AT = dict(ARRIVALS)

# Clues per run of eight boards (the ninth board is the breather of that run).
# Run b covers boards 9b+1..9b+8; the breather at board 9b+9 has one more clue.
BLOCK_BASE = [5, 5, 5, 4, 4, 4, 3, 3, 3, 2, 2, 2, 1, 1, 1, 1, 1]

# Original harbour-tone name parts; each board gets a distinct combination.
NAME_FIRST = [
    "Gull", "Salt", "Low", "Foghorn", "Copper", "Driftwood", "Moonlit", "Windward",
    "Kelp", "Tern", "Harbor", "Sailcloth", "Signal", "Lantern", "Eastern", "Morning",
    "Stone", "Fog", "Anchor", "Wren", "Tidewater", "Cable", "Rope", "Pilot",
    "Seaglass", "Ember", "Hollow", "Sandbar", "Crab", "North", "Gannet", "Coral",
    "Ferry", "Cormorant", "Smooth", "Patchwork", "Paper", "Shell", "Bell", "Cliffside",
    "Little", "Still", "Brass", "Oyster", "Tall", "Rain", "Heron", "Second",
]
NAME_SECOND = [
    "Point", "Pier", "Quay", "Bay", "Wharf", "Slip", "Cove", "Jetty", "Berth",
    "Mooring", "Reach", "Lane",
]

# The eight symmetries of the square board, used to detect mirrored layouts.
TRANSFORMS = [
    lambda r, c: (r, c),
    lambda r, c: (c, r),
    lambda r, c: (r, 4 - c),
    lambda r, c: (4 - r, c),
    lambda r, c: (4 - r, 4 - c),
    lambda r, c: (c, 4 - r),
    lambda r, c: (4 - c, r),
    lambda r, c: (4 - c, 4 - r),
]


def placements(length):
    out = []
    for r in range(SIZE):
        for c in range(SIZE):
            for horizontal in ([True, False] if length > 1 else [True]):
                if horizontal and c + length > SIZE:
                    continue
                if not horizontal and r + length > SIZE:
                    continue
                out.append(tuple(r * SIZE + c + k if horizontal else (r + k) * SIZE + c
                                 for k in range(length)))
    return out


def touching(a, b):
    """True when any cell of piece a is within one step (king move) of piece b."""
    for x in a:
        for y in b:
            if abs(x // SIZE - y // SIZE) <= 1 and abs(x % SIZE - y % SIZE) <= 1:
                return True
    return False


def enumerate_fleets():
    """Every valid 3+2+1 fleet, exhaustively."""
    fleets = []
    for a in placements(3):
        for b in placements(2):
            if touching(a, b):
                continue
            for c in placements(1):
                if touching(c, a) or touching(c, b):
                    continue
                fleets.append(frozenset(a) | frozenset(b) | frozenset(c))
    return fleets


def signature(fleet):
    rows = [0] * SIZE
    cols = [0] * SIZE
    for p in fleet:
        rows[p // SIZE] += 1
        cols[p % SIZE] += 1
    return (tuple(rows), tuple(cols))


def canonical(fleet):
    best = None
    for t in TRANSFORMS:
        key = tuple(sorted(t(p // SIZE, p % SIZE)[0] * SIZE + t(p // SIZE, p % SIZE)[1]
                           for p in fleet))
        if best is None or key < best:
            best = key
    return best


def components(fleet):
    seen = set()
    pieces = []
    for start in sorted(fleet):
        if start in seen:
            continue
        piece = []
        stack = [start]
        while stack:
            here = stack.pop()
            if here in seen:
                continue
            seen.add(here)
            piece.append(here)
            r, c = here // SIZE, here % SIZE
            for dr, dc in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                rr, cc = r + dr, c + dc
                if 0 <= rr < SIZE and 0 <= cc < SIZE and rr * SIZE + cc in fleet:
                    stack.append(rr * SIZE + cc)
        pieces.append(piece)
    return pieces


def is_straight(piece):
    if len(piece) == 1:
        return True
    rows = {p // SIZE for p in piece}
    cols = {p % SIZE for p in piece}
    if len(rows) == 1:
        axis = sorted(p % SIZE for p in piece)
    elif len(cols) == 1:
        axis = sorted(p // SIZE for p in piece)
    else:
        return False
    return axis[-1] - axis[0] + 1 == len(piece)


def rules_complete(rows, cols, clues, fleet):
    """Independent mirror of rules.gd complete() on a solution set."""
    if len(fleet) != 6:
        return False
    if signature(fleet) != (tuple(rows), tuple(cols)):
        return False
    for p, v in clues:
        if (v == 1) != (p in fleet):
            return False
    pieces = components(fleet)
    if len(pieces) != 3 or sorted(len(x) for x in pieces) != [1, 2, 3]:
        return False
    if not all(is_straight(x) for x in pieces):
        return False
    for i in range(len(pieces)):
        for j in range(i + 1, len(pieces)):
            for a in pieces[i]:
                for b in pieces[j]:
                    if abs(a // SIZE - b // SIZE) <= 1 and abs(a % SIZE - b % SIZE) <= 1:
                        return False
    return True


class Solver:
    def __init__(self, fleets):
        self.groups = defaultdict(list)
        for f in fleets:
            self.groups[signature(f)].append(f)

    def solutions(self, rows, cols, clues, limit=None):
        out = []
        for f in self.groups.get((tuple(rows), tuple(cols)), []):
            if all((v == 1) == (p in f) for p, v in clues):
                out.append(f)
                if limit is not None and len(out) >= limit:
                    break
        return out


def is_border(p):
    return p // SIZE in (0, SIZE - 1) or p % SIZE in (0, SIZE - 1)


def ideas_in(rows, cols, clues):
    """Idea tags of a board, from its row totals, column totals and clues only.
    Mirrors ideas_in() in scripts/level_plan.gd: keep the two definitions in step."""
    ship = {p for p, v in clues if v == 1}
    water = {p for p, v in clues if v == 2}
    tags = set()
    if water:
        tags.add("water_given")
    for i in range(SIZE):
        if rows[i] == 4:
            tags.add("line4_row")
        if cols[i] == 4:
            tags.add("line4_col")
    for p in water:
        if p in CORNERS:
            tags.add("water_corner")
        if p == CENTRE:
            tags.add("water_centre")
    for p in ship:
        if rows[p // SIZE] == 1 or cols[p % SIZE] == 1:
            tags.add("line_done")
        if p in CORNERS:
            tags.add("ship_corner")
        elif is_border(p):
            tags.add("ship_edge")
        else:
            tags.add("ship_inner")
        if p == CENTRE:
            tags.add("ship_centre")
    for p in range(SIZE * SIZE):
        r, c = p // SIZE, p % SIZE
        partners = []
        if c + 1 < SIZE:
            partners.append((p + 1, "side"))
        if r + 1 < SIZE:
            partners.append((p + SIZE, "side"))
        if r + 1 < SIZE and c + 1 < SIZE:
            partners.append((p + SIZE + 1, "diag"))
        if r + 1 < SIZE and c - 1 >= 0:
            partners.append((p + SIZE - 1, "diag"))
        for q, kind in partners:
            if kind == "side":
                if p in water and q in water:
                    tags.add("adjacent_water")
                if p in ship and q in ship:
                    tags.add("adjacent_ship")
                if (p in ship and q in water) or (p in water and q in ship):
                    tags.add("mixed_touch")
            elif (p in ship and q in water) or (p in water and q in ship):
                tags.add("mixed_diag")
    return tags


TWO_CLUE_IDEAS = {"adjacent_water", "adjacent_ship", "mixed_touch", "mixed_diag"}


def clue_targets():
    """Clue count per board, indexed by 1-based slot.

    A run of boards shares its base count. Breathers (every ninth board) sit one above
    their run and above the board after them. Boards where a two-clue idea arrives or
    is used again (arrival and the next two) show at least two clues. Board 1 sits one
    above its run, so it is among the three easiest boards.
    """
    t = [0] * (COUNT + 2)
    for slot in range(1, COUNT + 1):
        run = (slot - 1) // BREATHER_STEP
        t[slot] = BLOCK_BASE[run] + (1 if slot % BREATHER_STEP == 0 else 0)
    t[1] = BLOCK_BASE[0] + 1
    for arrival, tag in ARRIVALS:
        if tag in TWO_CLUE_IDEAS:
            for slot in (arrival, arrival + 1, arrival + 2):
                if slot <= COUNT:
                    t[slot] = max(t[slot], 2)
    for slot in range(BREATHER_STEP, COUNT + 1, BREATHER_STEP):
        if t[slot] <= t[slot + 1]:
            t[slot] = t[slot + 1] + 1
    return t


def add_candidate(pool, key, fleet, rows, cols, clues, solver):
    """Record a board if its clues give exactly one solution."""
    if len(solver.solutions(rows, cols, clues, limit=2)) != 1:
        return
    pool[len(clues)].append({
        "class": key, "rows": list(rows), "cols": list(cols),
        "clues": clues, "solution": sorted(fleet),
        "tags": frozenset(ideas_in(rows, cols, clues)),
    })


def build_candidates(fleets, rng, solver):
    """Unique boards per fleet class: pool[clue count] -> list of candidate boards."""
    classes = defaultdict(list)
    for f in fleets:
        classes[canonical(f)].append(f)
    pool = defaultdict(list)
    for key in sorted(classes):
        members = classes[key]
        for fleet in rng.sample(members, min(3, len(members))):
            rows, cols = signature(fleet)
            truth = {p: (1 if p in fleet else 2) for p in range(SIZE * SIZE)}
            water_cells = [p for p in range(SIZE * SIZE) if p not in fleet]
            for count in range(0, 8):
                if count > len(water_cells):
                    break
                for _ in range(TRIES):
                    if rng.random() < 0.5:
                        cells = rng.sample(water_cells, count)
                    else:
                        cells = rng.sample(range(SIZE * SIZE), count)
                    clues = sorted((p, truth[p]) for p in cells)
                    add_candidate(pool, key, fleet, rows, cols, clues, solver)
            # Ship and water squares touching only diagonally: the mixed_diag idea.
            for p in sorted(fleet):
                for q in water_cells:
                    if abs(p // SIZE - q // SIZE) == 1 and abs(p % SIZE - q % SIZE) == 1:
                        others = [x for x in range(SIZE * SIZE) if x not in (p, q)]
                        for extra_count in range(0, 4):
                            for _ in range(8):
                                cells = [p, q] + rng.sample(others, extra_count)
                                clues = sorted((x, truth[x]) for x in cells)
                                add_candidate(pool, key, fleet, rows, cols, clues, solver)
    return pool


def required_tags(slot):
    """Tags the board must carry because an idea arrived one or two boards earlier."""
    need = set()
    for arrival, tag in ARRIVALS:
        if slot in (arrival + 1, arrival + 2):
            need.add(tag)
    return need


def schedule(pool, rng):
    seen = set()
    used = set()
    boards = []
    targets = clue_targets()
    for slot in range(1, COUNT + 1):
        arrival_tag = ARRIVAL_AT.get(slot)
        allowed_new = {arrival_tag} if arrival_tag else set()
        need = required_tags(slot)
        if arrival_tag:
            need = need | {arrival_tag}
        allowed = seen | allowed_new
        options = []
        for cand in pool[targets[slot]]:
            if cand["class"] in used:
                continue
            if not cand["tags"] <= allowed:
                continue
            if not need <= cand["tags"]:
                continue
            options.append(cand)
            if len(options) >= SAMPLE:
                break
        if not options:
            raise RuntimeError("no board for slot %d (clues %d, new idea %s)"
                               % (slot, targets[slot], arrival_tag))
        pick = rng.choice(options)
        used.add(pick["class"])
        seen |= pick["tags"]
        boards.append(pick)
    return boards


def build():
    rng = random.Random(SEED)
    fleets = enumerate_fleets()
    solver = Solver(fleets)
    pool = build_candidates(fleets, rng, solver)
    counts = {k: len(v) for k, v in sorted(pool.items())}
    print("candidate boards by clue count: %s" % counts, file=sys.stderr)
    last = None
    last = None
    for attempt in range(300):
        sched_rng = random.Random(SEED + 1 + attempt)
        try:
            boards = schedule(pool, sched_rng)
        except RuntimeError as err:
            last = err
            continue
        names = name_boards(sched_rng)
        levels = []
        for board, name in zip(boards, names):
            levels.append((name, board["rows"], board["cols"],
                           [tuple(x) for x in board["clues"]], board["solution"]))
        return levels, len(fleets), attempt
    raise SystemExit("schedule failed after 300 attempts: %s" % last)


# Names for fresh boards only, in order, skipping every shipped name. Hand-written harbour
# names, not NAME_FIRST x NAME_SECOND recombinations.
FRESH_NAMES = [
    "Lighthouse Steps", "Gannet Landing", "Mussel Slip", "Brine Wharf", "Tallow Quay",
    "Dinghy Cove", "Pilot House Quay", "Ferry Jetty", "Shingle Berth", "Seal Reach",
    "Cormorant Pier", "Fishmarket Quay", "Net Loft Wharf", "Bollard Cove", "Heron Slip",
    "Kittiwake Reach", "Shearwater Quay", "Sailmaker Lane", "Cannery Pier", "Ebb Mooring",
    "Lobster Quay", "Oyster Jetty", "Sandy Berth", "Drift Reach", "Ropewalk Wharf",
    "Winch Cove", "Dogfish Slip", "Starboard Pier", "Mizzen Quay", "Anchorage Lane",
    "Puffin Jetty", "Limestone Wharf", "Murre Cove", "Marram Berth", "Compass Reach",
    "Breakwater Pier", "Shell Mooring", "Tideway Slip", "Herring Quay", "Harpoon Wharf",
    "Kestrel Bay", "Captains Berth", "Skerry Pier", "Eel Reach", "Sheltered Berth",
    "Quiet Mooring", "Sunken Wharf", "Pebble Slip", "Wrack Cove", "Rudder Quay",
    "Clipper Reach", "Schooner Pier", "Plover Berth", "Mooring Lane", "Limpet Bay",
    "Driftline Wharf", "Starling Jetty", "Moorhen Quay", "Curlew Cove", "Sea Thrift Slip",
    "Mariner Berth", "Tiller Reach", "Harbour Lantern", "Smuggler Cove",
]


def name_boards(rng):
    pool = ["%s %s" % (a, b) for a in NAME_FIRST for b in NAME_SECOND]
    rng.shuffle(pool)
    return pool[:COUNT]


def gd_level(entry):
    name, rows, cols, clues, solution = entry
    return ('{"name":"%s","rows":[%s],"cols":[%s],"clues":[%s],"solution":[%s]}'
            % (name,
               ",".join(str(x) for x in rows),
               ",".join(str(x) for x in cols),
               ",".join("[%d,%d]" % (p, v) for p, v in clues),
               ",".join(str(x) for x in solution)))


def verify(entry, solver):
    name, rows, cols, clues, solution = entry
    fleet = frozenset(solution)
    found = solver.solutions(rows, cols, sorted(map(tuple, clues)))
    if len(found) != 1:
        raise SystemExit("FAIL %s: %d solutions" % (name, len(found)))
    if found[0] != fleet:
        raise SystemExit("FAIL %s: stored solution is not the unique one" % name)
    if not rules_complete(rows, cols, sorted(map(tuple, clues)), fleet):
        raise SystemExit("FAIL %s: rules_complete rejects the solution" % name)


def factory_fixtures(levels):
    lines = ["const FIXTURES: Array = ["]
    for i, entry in enumerate(levels):
        comma = "," if i < len(levels) - 1 else ""
        lines.append(gd_level(entry) + comma)
    lines.append("]")
    return "\n".join(lines)


def patch_factory(path, levels):
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    text, n1 = re.subn(r"^const COUNT: int = \d+$",
                       "const COUNT: int = %d" % len(levels), text, flags=re.M)
    text, n2 = re.subn(r"^const FIXTURES: Array = \[.*?^\]$",
                       lambda _m: factory_fixtures(levels), text, flags=re.M | re.S)
    text, n3 = re.subn(r"^## .* original 5x5 exact-fleet boards.*$",
                       "## %d original 5x5 exact-fleet boards, ship lengths 3+2+1."
                       % len(levels), text, flags=re.M)
    if (n1, n2, n3) != (1, 1, 1):
        raise SystemExit("factory patch anchors not found: %r" % ((n1, n2, n3),))
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)


def difficulty(entry):
    """Open squares: 25 minus the clues shown. Fewer givens = harder."""
    return SIZE * SIZE - len(entry[3])


def check_plan(levels):
    """Mirror of tests/test_level_plan.gd and tests/test_breathers.gd."""
    tags = [ideas_in(e[1], e[2], e[3]) for e in levels]
    fewest = min(len(t) for t in tags)
    assert len(tags[0]) == fewest, "board 1 must have the fewest ideas"
    seen = set()
    arrivals = []
    for i, t in enumerate(tags):
        new = t - seen
        assert len(new) <= 1, "board %d adds %s" % (i + 1, sorted(new))
        if new:
            arrivals.append((i + 1, new.pop()))
        seen |= t
    assert arrivals[0][0] <= MAX_GAP
    assert arrivals[1][0] in (2, 3), "the first new idea must come on board 2 or 3"
    for (a, _), (b, _) in zip(arrivals, arrivals[1:]):
        assert b - a <= MAX_GAP, "gap %d-%d" % (a, b)
    assert arrivals[-1][0] >= COUNT - MAX_GAP, "last idea too early"
    for board, tag in arrivals:
        for later in (board + 1, board + 2):
            if later <= COUNT:
                assert tag in tags[later - 1], "%s not reused at %d" % (tag, later)
    scores = [difficulty(e) for e in levels]
    ascending = sorted(scores)
    assert scores[0] <= ascending[2], "board 1 must be among the 3 easiest"
    centre = BREATHER_STEP
    while centre <= COUNT:
        b = centre - 1
        before = sum(scores[b - 4:b])
        assert 4 * scores[b] < before and scores[b] < scores[b + 1], "no breather at %d" % centre
        centre += BREATHER_STEP
    return arrivals


def arg_value(argv, flag):
    position = argv.index(flag)
    if position + 1 >= len(argv):
        raise SystemExit("%s needs a value" % flag)
    return argv[position + 1]


def repo_games_dir():
    here = os.path.dirname(os.path.abspath(__file__))
    return os.path.normpath(os.path.join(here, "..", "..", "games"))


def is_verified(entry, solver):
    """verify() as a yes or no, so fresh mode can count instead of stopping."""
    try:
        verify(entry, solver)
    except SystemExit:
        return False
    return True


def fresh_pick(seed, count, shipped_keys):
    """Up to `count` boards from `seed`, built by the same candidate builder as the
    shipped set. A board is kept only when its fleet class is not shipped and not
    already picked (symmetry-aware). Idea schedule is not applied to fresh boards."""
    rng = random.Random(seed)
    fleets = enumerate_fleets()
    solver = Solver(fleets)
    pool = build_candidates(fleets, rng, solver)
    targets = clue_targets()
    taken = set(shipped_keys)
    picked = []
    for slot in range(1, count + 1):
        options = [c for c in pool[targets[slot]] if c["class"] not in taken]
        if not options:
            break
        choice = rng.choice(options)
        taken.add(choice["class"])
        picked.append(choice)
    return picked, solver


def write_fresh_json(path, entries):
    if os.path.abspath(path).startswith(repo_games_dir() + os.sep):
        raise SystemExit("--out must not point inside games/")
    boards = [{"name": name, "rows": rows, "cols": cols,
               "clues": [list(c) for c in clues], "solution": solution}
              for name, rows, cols, clues, solution in entries]
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(boards, handle, indent=1)


def fresh_main(argv):
    started = time.monotonic()
    if "--write" in argv:
        raise SystemExit("--fresh does not write the factory; drop --write")
    seed = int(arg_value(argv, "--fresh"))
    count = int(arg_value(argv, "--count")) if "--count" in argv else FRESH_COUNT
    if not 1 <= count <= COUNT:
        raise SystemExit("--count must be between 1 and %d" % COUNT)
    shipped, _, _ = build()
    shipped_keys = {canonical(frozenset(e[4])) for e in shipped}
    shipped_names = {e[0] for e in shipped}
    picked, solver = fresh_pick(seed, count, shipped_keys)
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    names = [n for n in FRESH_NAMES if n not in shipped_names]
    if len(names) < len(picked):
        raise SystemExit("not enough unused names")
    entries = [(name, c["rows"], c["cols"], [tuple(x) for x in c["clues"]], c["solution"])
               for name, c in zip(names, picked)]
    shipped_duplicates = sum(1 for e in entries if canonical(frozenset(e[4])) in shipped_keys)
    verified = [e for e in entries
                if is_verified(e, solver) and canonical(frozenset(e[4])) not in shipped_keys]
    if "--out" in argv:
        write_fresh_json(arg_value(argv, "--out"), entries)
    elapsed = time.monotonic() - started
    print("FRESH %s seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (SLUG, seed, len(entries), len(verified), shipped_duplicates, elapsed))
    ok = len(entries) == len(verified) == count
    sys.exit(0 if ok else 1)


def main(argv):
    if "--fresh" in argv:
        fresh_main(argv)
    levels, fleet_total, attempt = build()
    assert len(levels) == COUNT, len(levels)
    names = [e[0] for e in levels]
    assert len(set(names)) == len(names), "duplicate names"
    canon_keys = {canonical(frozenset(e[4])) for e in levels}
    boards = {(tuple(e[1]), tuple(e[2]), tuple(map(tuple, e[3]))) for e in levels}
    assert len(canon_keys) == len(levels), "mirrored or duplicate solutions"
    assert len(boards) == len(levels), "duplicate boards"
    final_solver = Solver(enumerate_fleets())
    for e in levels:
        verify(e, final_solver)
    arrivals = check_plan(levels)
    print("valid fleets enumerated: %d (attempt %d)" % (fleet_total, attempt), file=sys.stderr)
    print("boards: %d" % len(levels), file=sys.stderr)
    print("idea schedule (board:idea): %s" % ", ".join("%d:%s" % a for a in arrivals),
          file=sys.stderr)
    print("clue counts: %s" % [len(e[3]) for e in levels], file=sys.stderr)
    if "--write" in argv:
        patch_factory(argv[argv.index("--write") + 1], levels)
        print("factory written", file=sys.stderr)
    else:
        print(factory_fixtures(levels))


if __name__ == "__main__":
    main(sys.argv[1:])
