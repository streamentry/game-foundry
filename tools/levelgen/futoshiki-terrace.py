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

Round rules (LEVEL_ROUND_BRIEF, N = 100):
  - Ideas are tags computed from board data by ideas_of(); IDEA_NAMES describes
    them. INTRO maps a board number to the one idea it introduces. Every board
    uses only ideas already introduced plus, at most, its own intro idea.
  - Breathers at 9, 18, ..., 99 are easier than the mean of the 4 boards before
    and easier than the board after. Board 1 is among the 3 easiest.
  - Boards are generated in play order directly (no reordering), so the idea
    schedule and the difficulty curve both follow the board numbers.

Usage:
  python3 tools/levelgen/futoshiki-terrace.py            # print report + constant text
  python3 tools/levelgen/futoshiki-terrace.py --write    # also rewrite COUNT and FIXTURES
                                                         # in scripts/level_factory.gd
"""
import itertools
import json
import math
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "futoshiki-terrace" / "scripts" / "level_factory.gd"
SEED = 20261129
TARGET_COUNT = 100
N = 4
CORNERS = (0, 3, 12, 15)
INTERIOR = (5, 6, 9, 10)
BREATHERS = tuple(range(9, TARGET_COUNT + 1, 9))  # 1-based: 9, 18, ..., 99
MINUTES = {0: 10, 1: 8, 2: 6, 3: 4, 4: 3}  # brief estimates per board, by givens

IDEA_NAMES = {
    "chevron_h": "a horizontal chevron (a < or > sign between two cells in a row)",
    "chevron_v": "a vertical chevron (a < or > sign between two cells in a column)",
    "corner_given": "a fixed number in a corner square",
    "few_chevrons": "five or fewer chevrons on the board",
    "chain": "two chevrons in a chain (x < m < z, or x > m > z)",
    "more_givens": "three or more fixed numbers",
    "forced_end": "a chevron that forces a 1 or a 4 from a neighbouring fixed number",
    "no_givens": "no fixed numbers at all",
    "boxed_cell": "a middle square with a chevron on all four sides",
    "many_chevrons": "ten or more chevrons on the board",
}

# Board number (1-based) -> the idea it introduces. Gaps are at most 12, and the
# last idea arrives at board 88 (N - 12), so ideas keep arriving to the end.
INTRO = {
    1: "chevron_h",
    8: "chevron_v",
    16: "corner_given",
    24: "few_chevrons",
    32: "chain",
    40: "more_givens",
    52: "forced_end",
    64: "no_givens",
    76: "boxed_cell",
    88: "many_chevrons",
}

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
    "First Steps", "Mint Terrace", "The Courtyard", "Last Lantern", "Stone Riddle",
    "Alder Row", "Briar Hall", "Cask Yard", "Dapple Lane", "Elm Quay",
    "Frost Terrace", "Gable Walk", "Heath Stair", "Inlet Court", "Jasper Gate",
    "Kiln Path", "Lilac Steps", "Marsh Hall", "Nutmeg Row", "Oriel Yard",
    "Pippin Lane", "Quill Walk", "Rush Court", "Shingle Quay", "Tern Terrace",
    "Umber Stair", "Vale Gate", "Wheat Hall", "Yew Path", "Clover Bank",
    "Dove Loft", "Fennel Way", "Hazel Rise", "Juniper Bend", "Kettle Green",
    "Sparrow Mill", "Heather Quay", "Tallow Lane", "Rook Terrace", "Lichen Walk",
    "Driftwood Hall", "Blossom Gate", "Copse Path", "Wagtail Steps", "Feather Court",
]
assert len(NAMES) >= TARGET_COUNT and len(set(NAMES)) == len(NAMES), "name pool"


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


def to_directed_ineq(square, a, b):
    return [a, b, "<" if square[a] < square[b] else ">"]


def ideas_of(level):
    """Idea tags a board uses, computed from its givens and chevrons only.

    Mirrored in games/futoshiki-terrace/scripts/level_plan.gd (ideas_in).
    """
    givens = {int(c): int(d) for c, d in level["givens"]}
    ineqs = [(int(a), int(b), str(s)) for a, b, s in level["inequalities"]]
    tags = set()
    if not givens:
        tags.add("no_givens")
    if len(givens) >= 3:
        tags.add("more_givens")
    if any(cell in CORNERS for cell in givens):
        tags.add("corner_given")
    if any(b == a + 1 for a, b, _ in ineqs):
        tags.add("chevron_h")
    if any(b == a + N for a, b, _ in ineqs):
        tags.add("chevron_v")
    if len(ineqs) <= 5:
        tags.add("few_chevrons")
    if len(ineqs) >= 10:
        tags.add("many_chevrons")
    succ, pred = {}, {}
    for a, b, s in ineqs:
        lo, hi = (a, b) if s == "<" else (b, a)
        succ.setdefault(lo, set()).add(hi)
        pred.setdefault(hi, set()).add(lo)
    if any(m in succ and m in pred for m in range(N * N)):
        tags.add("chain")
    for a, b, s in ineqs:
        lo, hi = (a, b) if s == "<" else (b, a)
        if givens.get(hi) == 2 or givens.get(lo) == 3:
            tags.add("forced_end")
    pairs = {(a, b) for a, b, _ in ineqs}
    for m in INTERIOR:
        sides = [(m - 1, m), (m, m + 1), (m - N, m), (m, m + N)]
        if all(p in pairs for p in sides):
            tags.add("boxed_cell")
    return tags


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


def base_effort(j):
    """Difficulty curve for 1-based board j: 200 at the start, about 3000 at the end."""
    return 200.0 * 15.0 ** ((j - 1) / (TARGET_COUNT - 1))


def target_effort(j):
    if j == 1:
        return 115.0  # the easiest of all boards: "board 1 is among the 3 easiest"
    if j in BREATHERS:
        return 0.65 * base_effort(j)
    return base_effort(j)


def givens_plan(j):
    """Allowed givens counts for board j (1-based). Keeps each intro idea in order."""
    if j == 1:
        return (2,)
    if j < 40:
        return (1, 2, 2) if j not in BREATHERS else (2,)  # more_givens comes at 40
    if j < 64:
        return (1, 2, 2, 3) if j not in BREATHERS else (2, 3)
    return (0, 1, 2, 2, 3) if j not in BREATHERS else (2, 3)


def chevron_range(j):
    """Allowed chevron counts for board j, before tags are checked."""
    if j < 24:
        return (6, 9)
    if j < 88:
        return (4, 9)
    return (4, 12)


def allowed_ideas(j, seen):
    """Ideas board j may use, and the ideas it must use.

    The intro board must use its new idea (introduce), and the next two boards must
    use it again (test). Later boards may use any idea already introduced.
    """
    intro = INTRO.get(j)
    allowed = set(seen) | ({intro} if intro else set())
    need = {INTRO[n] for n in INTRO if 0 <= j - n <= 2}
    return allowed, need


def propose(rng, j, givens_count, k_lo, k_hi, allowed, need):
    """One random unique board with the requested shape, or None."""
    square = rng.choice(SQUARES)
    cells = list(range(16))
    rng.shuffle(cells)
    givens = [[c, square[c]] for c in sorted(cells[:givens_count])]
    pool = []
    for a, b in PAIRS:
        if b == a + 1 and "chevron_h" in allowed:
            pool.append((a, b))
        elif b == a + N and "chevron_v" in allowed:
            pool.append((a, b))
    rng.shuffle(pool)
    k = rng.randint(k_lo, k_hi)
    sols = [s for s in SQUARES if all(s[c] == d for c, d in givens)]
    ineqs = []
    for a, b in pool:
        if len(sols) == 1:
            break
        if len(ineqs) >= k:
            return None
        sign = "<" if square[a] < square[b] else ">"
        cut = [s for s in sols if (s[a] < s[b]) == (sign == "<")]
        if len(cut) == len(sols):
            continue
        sols = cut
        ineqs.append([a, b, sign])
    if len(sols) != 1 or len(ineqs) > k:
        return None
    used = {(a, b) for a, b, _ in ineqs}
    spare = [p for p in pool if p not in used]
    rng.shuffle(spare)
    while len(ineqs) < k and spare:
        a, b = spare.pop()
        ineqs.append(to_directed_ineq(square, a, b))
    ineqs.sort()
    level = {"givens": givens, "inequalities": ineqs, "solution": square}
    tags = ideas_of(level)
    if not tags <= allowed or not need <= tags:
        return None
    return level


def choose(rng, j, seen_keys, allowed, need, tries):
    """Among candidates for board j, the unseen one whose effort is nearest the target."""
    target = target_effort(j)
    k_lo, k_hi = chevron_range(j)
    if "many_chevrons" in need:
        k_lo = 10
    if "few_chevrons" in need:
        k_hi = 5
    best = None
    for t in range(tries):
        g = rng.choice(givens_plan(j))
        if "more_givens" in need:
            g = max(g, 3)
        if "no_givens" in need:
            g = 0
        if "corner_given" in need and g == 0:
            continue
        cand = propose(rng, j, g, k_lo, k_hi, allowed, need)
        if cand is None:
            continue
        key = canon([tuple(x) for x in cand["givens"]], [tuple(q) for q in cand["inequalities"]])
        if key in seen_keys:
            continue
        e = effort(cand)
        score = abs(math.log(e / target))
        if best is None or score < best[0]:
            best = (score, cand, key, e)
        if score < 0.04:
            break
    return best


def generate(log=sys.stderr):
    rng = random.Random(SEED)
    levels = []
    keys = set()
    seen = set()
    for j in range(1, TARGET_COUNT + 1):
        allowed, need = allowed_ideas(j, seen)
        best = None
        for attempt in range(6):
            best = choose(rng, j, keys, allowed, need, tries=1500)
            if best is not None:
                break
        assert best is not None, "could not build board %d" % j
        _, cand, key, e = best
        cand["name"] = NAMES[j - 1]
        cand["effort"] = e
        levels.append(cand)
        keys.add(key)
        seen |= ideas_of(cand)
        print("board %3d %-18s givens=%d ineq=%2d effort=%5d target=%6.0f ideas=%s" % (
            j, cand["name"], len(cand["givens"]), len(cand["inequalities"]), e,
            target_effort(j), ",".join(sorted(ideas_of(cand)))), file=log)
    return levels


def verify(levels):
    """Independent checks over the whole set. Raises AssertionError on failure."""
    assert len(levels) == TARGET_COUNT
    names = [lv["name"] for lv in levels]
    assert len(set(names)) == len(names), "duplicate names"
    keys = set()
    seen = set()
    for j, lv in enumerate(levels, start=1):
        givens = [tuple(g) for g in lv["givens"]]
        ineqs = [tuple(q) for q in lv["inequalities"]]
        assert solution_count(givens, ineqs) == 1, "board %d is not unique" % j
        assert satisfies(lv["solution"], givens, ineqs), "board %d solution wrong" % j
        key = canon(givens, ineqs)
        assert key not in keys, "board %d duplicates an earlier board" % j
        keys.add(key)
        tags = ideas_of(lv)
        new = tags - seen
        assert len(new) <= 1, "board %d adds more than one idea: %s" % (j, sorted(new))
        intro = INTRO.get(j)
        assert (new == {intro}) if intro else (not new), "board %d idea schedule: %s" % (j, sorted(new))
        seen |= tags
    intro_boards = sorted(INTRO)
    assert intro_boards[0] == 1 and intro_boards[-1] >= TARGET_COUNT - 12, "last idea too early"
    for a, b in zip(intro_boards, intro_boards[1:]):
        assert b - a <= 12, "gap %d to %d is over 12" % (a, b)
    assert set(INTRO.values()) == set(IDEA_NAMES), "every idea needs a name and an intro"
    scores = [effort(lv) for lv in levels]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    for p in BREATHERS:
        i = p - 1
        assert i + 1 < TARGET_COUNT, "breather %d needs a following board" % p
        before = scores[i - 4:i]
        assert scores[i] < sum(before) / 4 and scores[i] < scores[i + 1], "no breather at %d" % p


def runway(levels):
    return sum(MINUTES[len(lv["givens"])] for lv in levels)


def main():
    write = "--write" in sys.argv
    levels = generate()
    verify(levels)

    print("ideas (board: idea)", file=sys.stderr)
    for n in sorted(INTRO):
        print("  %3d %-14s %s" % (n, INTRO[n], IDEA_NAMES[INTRO[n]]), file=sys.stderr)
    counts = {g: sum(1 for lv in levels if len(lv["givens"]) == g) for g in range(5)}
    print("givens counts %s, runway %d min" % (counts, runway(levels)), file=sys.stderr)

    entries = []
    for f in levels:
        entries.append("    " + json.dumps(
            {"name": f["name"], "givens": f["givens"],
             "inequalities": f["inequalities"], "solution": f["solution"]},
            separators=(",", ":")))
    fixtures_text = "\n".join(["const FIXTURES: Array = ["] + [",\n".join(entries), "]"])

    if write:
        text = FACTORY.read_text()
        text = re.sub(r"const COUNT: int = \d+", "const COUNT: int = %d" % TARGET_COUNT, text)
        text = re.sub(r"const FIXTURES: Array = \[.*?^\]\n",
                      lambda _m: fixtures_text + "\n", text, count=1, flags=re.S | re.M)
        FACTORY.write_text(text)
        print("wrote %s" % FACTORY, file=sys.stderr)
    else:
        print(fixtures_text)


def shipped_levels():
    """Boards as shipped in level_factory.gd (one JSON object per FIXTURES line)."""
    text = FACTORY.read_text()
    count = int(re.search(r"const COUNT: int = (\d+)", text).group(1))
    rows = re.findall(r'^\s*(\{"name".*\})\s*,?\s*$', text, flags=re.M)
    levels = [json.loads(row) for row in rows]
    assert len(levels) == count, "shipped boards: %d, COUNT %d" % (len(levels), count)
    return levels


def fresh_ok(level, shipped_keys):
    """Independent checks for one fresh board: rules, one solution, not a shipped board."""
    givens = [tuple(g) for g in level["givens"]]
    ineqs = [tuple(q) for q in level["inequalities"]]
    cells = [c for c, _ in givens]
    if len(set(cells)) != len(cells) or not all(0 <= c < N * N and 1 <= d <= N for c, d in givens):
        return False
    pairs = set(PAIRS)
    if not all((min(a, b), max(a, b)) in pairs and sign in ("<", ">") for a, b, sign in ineqs):
        return False
    sol = level["solution"]
    rows_ok = all(sorted(sol[r * N:(r + 1) * N]) == list(range(1, N + 1)) for r in range(N))
    cols_ok = all(sorted(sol[c::N]) == list(range(1, N + 1)) for c in range(N))
    if not (rows_ok and cols_ok and satisfies(sol, givens, ineqs)):
        return False
    if solution_count(givens, ineqs) != 1:
        return False
    return canon(givens, ineqs) not in shipped_keys


# Names for fresh boards only, in order, skipping every shipped name.
FRESH_NAMES = [
    "Wisteria Walk", "Quince Terrace", "Beacon Arch", "Glasshouse Walk", "Tallow Court",
    "Dovetail Stair", "Marigold Terrace", "Gilded Gate", "Heather Terrace", "Pearl Gallery",
    "Mulberry Walk", "Sundial Terrace", "Foxglove Court", "Canal Stair", "Orchard Gallery",
    "Ivy Pavilion", "Chapel Steps", "Lilac Gallery", "Hollow Court", "Nutmeg Terrace",
    "Brook Pavilion", "Maple Gallery", "Trellis Walk", "Pebble Terrace", "Cistern Court",
    "Juniper Gallery", "Bellflower Walk", "Rookery Stair", "Thistle Pavilion", "Kingfisher Court",
    "Cobble Arch", "Velvet Gallery", "Sparrow Terrace", "Pewter Walk", "Hazelnut Court",
    "Copse Gallery", "Larch Terrace", "Honeycomb Walk", "Lark Pavilion", "Abbey Court",
    "Clay Terrace", "Garnet Walk", "Iris Gallery", "Ferry Court", "Cider Terrace",
    "Mistletoe Walk", "Sable Pavilion", "Rosehip Court", "Iron Gallery", "Tidewater Walk",
    "Reed Terrace", "Plover Court", "Gentian Gallery", "Thyme Walk", "Peony Terrace",
    "Saffron Terrace", "Olive Pavilion", "Almond Walk", "Orchid Court", "Starling Gallery",
    "Quarry Arch", "Lichen Terrace", "Fallow Walk", "Wicker Gallery", "Linen Court",
    "Dapple Pavilion",
]


def fresh_main(argv):
    """`--fresh SEED [--count N] [--out PATH]`: new boards, never written into games/."""
    import argparse
    import time
    parser = argparse.ArgumentParser(description="Make fresh verified boards (not shipped).")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=20)
    parser.add_argument("--out", type=Path, default=None)
    args = parser.parse_args(argv[1:])
    start = time.time()
    shipped = shipped_levels()
    shipped_keys = {canon([tuple(g) for g in lv["givens"]], [tuple(q) for q in lv["inequalities"]])
                    for lv in shipped}
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates", file=sys.stderr)
        return 1
    shipped_names = {lv["name"] for lv in shipped} | set(NAMES[:TARGET_COUNT])
    name_pool = [name for name in FRESH_NAMES if name not in shipped_names]
    if len(name_pool) < args.count:
        print("not enough unused fresh names: need %d, have %d" % (args.count, len(name_pool)),
              file=sys.stderr)
        return 1
    rng = random.Random(args.fresh)
    keys = set(shipped_keys)
    boards = []
    for k in range(args.count):
        # Spread the new boards over the whole difficulty curve, first to last.
        j = 1 + round(k * (TARGET_COUNT - 1) / max(args.count - 1, 1))
        best = None
        for _attempt in range(6):
            best = choose(rng, j, keys, set(IDEA_NAMES), set(), tries=1500)
            if best is not None:
                break
        if best is None:
            continue
        _, cand, key, e = best
        cand["effort"] = e
        cand["name"] = name_pool[len(boards)]
        boards.append(cand)
        keys.add(key)
    verified = sum(1 for lv in boards if fresh_ok(lv, shipped_keys))
    duplicates = sum(1 for lv in boards
                     if canon([tuple(g) for g in lv["givens"]],
                              [tuple(q) for q in lv["inequalities"]]) in shipped_keys)
    if args.out is not None:
        out = args.out.resolve()
        if ROOT / "games" in out.parents:
            print("refusing to write under games/: %s" % out, file=sys.stderr)
            return 2
        out.write_text(json.dumps([{"name": lv["name"], "givens": lv["givens"], "inequalities": lv["inequalities"],
                                    "solution": lv["solution"], "effort": lv["effort"]}
                                   for lv in boards], separators=(",", ":")) + "\n")
    made = len(boards)
    print("FRESH futoshiki-terrace seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f" % (
        args.fresh, made, verified, duplicates, time.time() - start))
    return 0 if made == verified == args.count and duplicates == 0 else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv:
        sys.exit(fresh_main(sys.argv))
    main()
