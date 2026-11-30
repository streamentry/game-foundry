#!/usr/bin/env python3
"""Generate and verify the Quiet Camp (Tents & Trees) board list: 110 boards, 5x5 to 7x7.

Model (matches games/quiet-camp/scripts/tent_rules.gd):
  - Square board, n in {5, 6, 7}. Trees are fixed cells; each tree needs a tent on an
    orthogonal neighbour, tents are distinct and form a one-to-one pairing with the trees,
    no two tents touch (diagonals included), and row and column tent counts match the clues.
  - A solution is a DISTINCT set of tent cells (pairings are not counted).

Uniqueness: an exhaustive backtracking solver (mirror of tent_rules.gd count_solutions)
counts distinct tent sets and stops at 2. A board is accepted only when exactly one set
exists and it equals the generated answer.

Ideas (games/quiet-camp/scripts/level_plan.gd mirrors ideas_in()): a board's ideas are
the solving techniques its deduction solver cannot do without (ablation, the same test as
games/hitori-grove), plus data properties of the board: the size, the tree count, and a
row or column that must hold two tents ("double"). Technique rules, all sound:
  core     touch elimination around a tent, a tree with one open neighbour takes its
           tent, and a row or column whose count is met (or zero) is all grass
  fill     a row or column needing exactly as many tents as it has open squares
  reserve  a tree whose open squares all lie in one row (or column) that needs one more
           tent: the other open squares in that line are grass

Introduction schedule (ARRIVALS): board 1 is core only; the first idea arrives on board 2 and the
last on board 98, so every gap is 12 boards (the limit). A board may add at most one idea not seen before, and the two boards after
an arrival use that idea again. Sizes ascend: 5x5 to board 37, 6x6 to board 85, 7x7 after.
Tree counts follow the same ramp (trees4 from board 26, trees5 from 62, ...).

Difficulty: solver effort, the number of tent placements a tree-by-tree backtracking search
makes over the whole board (no early stop). Breathers (QA checklist L6) sit at 9, 18, ...,
108 (+-1) and score below the mean of up to four same-band boards before them and below the
board after. games/quiet-camp/tests/test_breathers.gd counts the same placements.

Usage:
  python3 tools/levelgen/quiet-camp.py
      report to stderr only (schedule, breathers, runway); nothing is written.
  python3 tools/levelgen/quiet-camp.py --write
      writes LEVELS and COUNT of games/quiet-camp/scripts/level_factory.gd after every check
      has passed. The output is deterministic (fixed seed).
  python3 tools/levelgen/quiet-camp.py --fresh SEED [--count N] [--out PATH]
      makes N new boards (default 20) from SEED with the same builder and the same
      uniqueness, rule and symmetry checks, rejecting any board equal to a shipped one.
      Nothing under games/ is written; --out PATH writes the boards as JSON to that path.
      Prints one FRESH line and exits 0 only when made == verified == N. Fresh boards do not
      follow the idea schedule or the breather rules.
"""
from __future__ import annotations

import json
import random
import re
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games/quiet-camp/scripts/level_factory.gd"
SEED = 20261129
TARGET_COUNT = 110
POOL_PER_TIER = 1500  # deducible candidates kept per (size, tree count)

# (size, tree count range) pools, inclusive.
TIERS = [(5, 3, 5), (6, 3, 6), (7, 4, 7)]

# (board number, idea tag): board numbers are 1-based. Each idea arrives on its board and is
# used again on the next two boards. Sizes switch at size6 and size7.
ARRIVALS = [
    (1, "core"), (2, "double"), (14, "reserve"), (26, "trees4"), (38, "size6"),
    (50, "fill"), (62, "trees5"), (74, "trees6"), (86, "size7"), (98, "trees7"),
]
TECHNIQUES = ["core", "fill", "reserve"]
IDEA_NAMES = {
    "core": "the basic rule: tents never touch, a tree with one open neighbour takes its tent, and a finished row or column is all grass",
    "fill": "a row or column needs as many tents as it has open squares, so every open square takes one",
    "reserve": "a tree whose open squares all lie in one row or column that needs one more tent, so the rest of that line is grass",
    "double": "a row or column that must hold two tents",
    "size6": "a 6 by 6 clearing",
    "size7": "a 7 by 7 clearing",
    "trees4": "four or more trees",
    "trees5": "five or more trees",
    "trees6": "six or more trees",
    "trees7": "seven trees",
}
MAX_GAP = 12
FRESH_POOL_PER_TIER = 400  # smaller pool for --fresh (kept under five minutes)
BREATHERS = [9, 18, 27, 36, 45, 54, 63, 72, 81, 90, 99, 108]

NAMES = [
    "Lantern path", "Pinecone hill", "River bend", "Quiet hollow", "Owl perch",
    "Stone well", "Fern gully", "Morning dew", "Birch row", "Hammock corner",
    "Wood smoke", "Kettle hill", "Blue hour", "Juniper bank", "Tin mug",
    "Field of clover", "Dusk ridge", "Warm embers", "Hidden spring", "Old fence",
    "Long shadows", "Trout pool", "Cedar bridge", "Quilt meadow", "Bramble lane",
    "Storm shelter", "Pebble shore", "Teal lake", "Chapel rock", "Maple bend",
    "Fox den", "Starlit glade", "Acorn ground", "Willow shade", "Hilltop camp",
    "Pine needles", "Frosty meadow", "Mossy log", "Lilypad inlet", "Hearthside",
    "Songbird wood", "Granite steps", "Sunny bank", "Tea by the tent", "Ridge walk",
    "Snowline", "Driftwood beach", "Old orchard", "Heather rise", "Quiet compass",
    "Harvest field", "Last light",
    "Juniper hollow", "Clover bend", "Pinecone path", "Sparrow glen", "Mossy stones",
    "Amber creek", "Fallen log", "Spruce knoll", "Reed bank", "Sleepy cove",
    "Hazel thicket", "Cricket field", "Lichen rock", "Moonrise bay", "Warm kettle",
    "Owl hollow", "Cobble lane", "Wild thyme", "Foxglove edge", "Cornfield",
    "Thimble hill", "Larch grove", "Dappled path", "Gentle slope", "Poplar row",
    "Sunflower rim", "Brook side", "Cozy hearth", "Lupine meadow", "Hemlock bend",
    "Plum orchard", "Rowan stand", "Bluebell dell", "Honey bee wood", "Stone stile",
    "Wren nook", "Puddle ford", "Thistle top", "Creek mouth", "Ivy wall",
    "Saddle back", "Ember ridge", "Tall grass", "Wheat ridge", "Willow weir",
    "Birch stand", "Aspen glade", "Marsh light", "Cairn hill", "Heron pond",
    "Quiet cove", "Lantern bay", "Hollow oak", "Sage field", "Otter bend",
    "Cedar lane", "Briar gate", "Shepherd rest", "Garden shed", "Fern hollow",
    "Stillwater", "Mist meadow", "Copper hill",
]

NAME_PAT = re.compile(r'\{"name": "(?P<name>[^"]+)", "n": (?P<n>\d+),\s*')


def neighbors(n: int, cell: int) -> list[int]:
    row, col = divmod(cell, n)
    result = []
    for dr, dc in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        r, c = row + dr, col + dc
        if 0 <= r < n and 0 <= c < n:
            result.append(r * n + c)
    return result


def touching(n: int, a: int, b: int) -> bool:
    return abs(a // n - b // n) <= 1 and abs(a % n - b % n) <= 1


def solve(n: int, trees: list[int], rows: list[int], cols: list[int], limit: int = 2) -> list[tuple[int, ...]]:
    """Distinct tent sets, mirroring tent_rules.gd _search (stops at `limit`)."""
    tree_set = set(trees)
    options = []
    for tree in trees:
        candidates = [c for c in neighbors(n, tree) if c not in tree_set]
        if not candidates:
            return []
        options.append(candidates)
    found: set[tuple[int, ...]] = set()
    row_used = [0] * n
    col_used = [0] * n
    placed: list[int] = []

    def search(i: int) -> None:
        if len(found) >= limit:
            return
        if i == len(options):
            if row_used == rows and col_used == cols:
                found.add(tuple(sorted(placed)))
            return
        for cand in options[i]:
            if any(touching(n, cand, p) for p in placed):
                continue
            r, c = divmod(cand, n)
            if row_used[r] >= rows[r] or col_used[c] >= cols[c]:
                continue
            row_used[r] += 1
            col_used[c] += 1
            placed.append(cand)
            search(i + 1)
            placed.pop()
            row_used[r] -= 1
            col_used[c] -= 1
            if len(found) >= limit:
                return

    search(0)
    return sorted(found)


def symmetries(n: int):
    maps = [
        lambda r, c: (r, c),
        lambda r, c: (c, n - 1 - r),
        lambda r, c: (n - 1 - r, n - 1 - c),
        lambda r, c: (n - 1 - c, r),
        lambda r, c: (r, n - 1 - c),
        lambda r, c: (n - 1 - r, c),
        lambda r, c: (c, r),
        lambda r, c: (n - 1 - c, n - 1 - r),
    ]

    def make(f):
        return lambda cell: f(*divmod(cell, n))[0] * n + f(*divmod(cell, n))[1]

    return [make(m) for m in maps]


def canonical(n: int, trees: list[int], tents: list[int]) -> tuple:
    best = None
    for tf in symmetries(n):
        t2 = tuple(sorted(tf(c) for c in trees))
        rows = [0] * n
        cols = [0] * n
        for e in tents:
            r, c = divmod(tf(e), n)
            rows[r] += 1
            cols[c] += 1
        key = (t2, tuple(rows), tuple(cols))
        if best is None or key < best:
            best = key
    return best


def line_counts(n: int, tents: list[int]) -> tuple[list[int], list[int]]:
    rows = [0] * n
    cols = [0] * n
    for e in tents:
        r, c = divmod(e, n)
        rows[r] += 1
        cols[c] += 1
    return rows, cols


def random_level(rng: random.Random, n: int, k: int, keys: set) -> dict | None:
    """One candidate: place k non-touching tents, give each a distinct tree neighbour."""
    for _ in range(4000):
        cells = list(range(n * n))
        rng.shuffle(cells)
        tents: list[int] = []
        for cell in cells:
            if len(tents) == k:
                break
            if all(not touching(n, cell, t) for t in tents):
                tents.append(cell)
        if len(tents) < k:
            continue
        trees: list[int] = []
        ok = True
        for tent in rng.sample(tents, len(tents)):
            options = [c for c in neighbors(n, tent) if c not in tents and c not in trees]
            if not options:
                ok = False
                break
            trees.append(rng.choice(options))
        if not ok:
            continue
        trees.sort()
        tents.sort()
        rows, cols = line_counts(n, tents)
        solutions = solve(n, trees, rows, cols)
        if solutions != [tuple(tents)]:
            continue
        key = canonical(n, trees, tents)
        if key in keys:
            continue
        keys.add(key)
        return {"n": n, "trees": trees, "tents": tents, "rows": rows, "cols": cols}
    return None


def gd_entry(name: str, level: dict) -> str:
    n = level["n"]
    trees = ",".join(f"[{t // n},{t % n}]" for t in level["trees"])
    answer = ",".join(f"[{t // n},{t % n}]" for t in level["tents"])
    rows = "[" + ",".join(str(x) for x in level["rows"]) + "]"
    cols = "[" + ",".join(str(x) for x in level["cols"]) + "]"
    return (f'    {{"name": "{name}", "n": {n},\n'
            f'     "trees": [{trees}], "rows":{rows}, "cols":{cols},\n'
            f'     "answer":[{answer}]}}')


def verify(level: dict) -> None:
    n, trees, tents = level["n"], level["trees"], level["tents"]
    k = len(trees)
    assert n in (5, 6, 7), "board size outside the UI's 5, 6 and 7"
    assert 3 <= k <= n, "tree count outside 3..n"
    assert len(set(trees)) == k and len(set(tents)) == k, "duplicate cells"
    assert not set(trees) & set(tents), "tent on a tree"
    assert sum(level["rows"]) == k and sum(level["cols"]) == k, "clue totals"
    assert all(not touching(n, a, b) for i, a in enumerate(tents) for b in tents[i + 1:]), "tents touch"
    rows, cols = line_counts(n, tents)
    assert rows == level["rows"] and cols == level["cols"], "clues disagree with answer"
    solutions = solve(n, trees, level["rows"], level["cols"])
    assert solutions == [tuple(tents)], f"expected exactly one tent set, found {len(solutions)}"


# ---------------------------------------------------------------- deduction (ideas)

def deduce(n: int, trees: list[int], rows: list[int], cols: list[int], techs: list[str]):
    """Sound deduction with the given techniques. Returns the cell states (1 tent, 2 grass,
    3 tree) when every open square is decided and the counts are met, else None. Mirrors
    games/quiet-camp/scripts/level_plan.gd _deduce; keep the two in step."""
    total = n * n
    tree_set = set(trees)
    st = [0] * total
    for t in tree_set:
        st[t] = 3
    need_r = list(rows)
    need_c = list(cols)

    def orth(i: int) -> list[int]:
        return neighbors(n, i)

    def all_nb(i: int) -> list[int]:
        r, c = divmod(i, n)
        out = []
        for dr in (-1, 0, 1):
            for dc in (-1, 0, 1):
                if (dr or dc) and 0 <= r + dr < n and 0 <= c + dc < n:
                    out.append((r + dr) * n + c + dc)
        return out

    def put(i: int, v: int) -> int:
        """1 when set, 0 when already v, -1 on a contradiction."""
        if st[i] == v:
            return 0
        if st[i] != 0:
            return -1
        r, c = divmod(i, n)
        if v == 1:
            if need_r[r] <= 0 or need_c[c] <= 0:
                return -1
            need_r[r] -= 1
            need_c[c] -= 1
        st[i] = v
        return 1

    def open_cands(t: int) -> list[int]:
        return [q for q in orth(t) if st[q] == 0 and need_r[q // n] > 0 and need_c[q % n] > 0]

    def covered(t: int) -> bool:
        return any(st[q] == 1 for q in orth(t))

    def lines() -> list[list[int]]:
        out = [[r * n + c for c in range(n)] for r in range(n)]
        out += [[r * n + c for r in range(n)] for c in range(n)]
        return out

    changed = True
    while changed:
        changed = False
        if "core" in techs:
            for i in range(total):
                if st[i] == 1:
                    for q in all_nb(i):
                        if st[q] == 3:
                            continue
                        if st[q] == 1:
                            return None
                        r = put(q, 2)
                        if r < 0:
                            return None
                        changed = changed or r == 1
            for t in sorted(tree_set):
                if covered(t):
                    continue
                cs = open_cands(t)
                if not cs:
                    return None
                if len(cs) == 1:
                    r = put(cs[0], 1)
                    if r < 0:
                        return None
                    changed = changed or r == 1
            for li, line in enumerate(lines()):
                need = need_r[li] if li < n else need_c[li - n]
                if need == 0:
                    for q in line:
                        if st[q] == 0:
                            changed = changed or put(q, 2) == 1
        if "fill" in techs:
            for li, line in enumerate(lines()):
                need = need_r[li] if li < n else need_c[li - n]
                unknown = [q for q in line if st[q] == 0]
                if need > 0 and need == len(unknown):
                    for q in unknown:
                        r = put(q, 1)
                        if r < 0:
                            return None
                        changed = changed or r == 1
        if "reserve" in techs:
            for t in sorted(tree_set):
                if covered(t):
                    continue
                cs = open_cands(t)
                if not cs:
                    continue
                cand_set = set(cs)
                if len({q // n for q in cs}) == 1:
                    r0 = cs[0] // n
                    if need_r[r0] == 1:
                        for q in range(r0 * n, r0 * n + n):
                            if st[q] == 0 and q not in cand_set:
                                changed = changed or put(q, 2) == 1
                if len({q % n for q in cs}) == 1:
                    c0 = cs[0] % n
                    if need_c[c0] == 1:
                        for q in range(c0, total, n):
                            if st[q] == 0 and q not in cand_set:
                                changed = changed or put(q, 2) == 1
    if any(st[i] == 0 for i in range(total)):
        return None
    if any(need_r) or any(need_c):
        return None
    return st


def tags_of(n: int, trees: list[int], rows: list[int], cols: list[int]) -> set[str] | None:
    """Ideas a board uses, or None when the techniques do not decide every square."""
    if deduce(n, trees, rows, cols, TECHNIQUES) is None:
        return None
    out: set[str] = set()
    for tech in TECHNIQUES:
        rest = [t for t in TECHNIQUES if t != tech]
        if deduce(n, trees, rows, cols, rest) is None:
            out.add(tech)
    if any(x >= 2 for x in rows + cols):
        out.add("double")
    if n >= 6:
        out.add("size%d" % n)
    for k in (4, 5, 6, 7):
        if len(trees) >= k:
            out.add("trees%d" % k)
    return out


# ---------------------------------------------------------------- difficulty and breathers

def difficulty(n: int, trees: list[int], rows: list[int], cols: list[int]) -> int:
    """Solver effort: tent placements a tree-by-tree backtracking search makes (no early stop).

    Same search as tent_rules.gd _search, in the same order: trees in the order the board
    lists them, candidates in neighbour order (up, down, left, right). games/quiet-camp/
    tests/test_breathers.gd counts the same placements.
    """
    tree_set = set(trees)
    options = []
    for tree in trees:
        candidates = [c for c in neighbors(n, tree) if c not in tree_set]
        if not candidates:
            return 0
        options.append(candidates)
    row_used = [0] * n
    col_used = [0] * n
    placed: list[int] = []
    nodes = [0]

    def search(i: int) -> None:
        if i == len(options):
            return
        for cand in options[i]:
            if any(touching(n, cand, p) for p in placed):
                continue
            r, c = divmod(cand, n)
            if row_used[r] >= rows[r] or col_used[c] >= cols[c]:
                continue
            nodes[0] += 1
            row_used[r] += 1
            col_used[c] += 1
            placed.append(cand)
            search(i + 1)
            placed.pop()
            row_used[r] -= 1
            col_used[c] -= 1

    search(0)
    return nodes[0]


def size_of_slot(number: int) -> int:
    """Board size for a 1-based board number, from the size arrivals."""
    size = 5
    for arrival, tag in ARRIVALS:
        if tag == "size6" and number >= arrival:
            size = 6
        if tag == "size7" and number >= arrival:
            size = 7
    return size


def bands(sizes: list[int]) -> list[tuple[int, int]]:
    """Contiguous (start, end) slot ranges of equal board size, in list order."""
    spans = []
    start = 0
    for i in range(1, len(sizes) + 1):
        if i == len(sizes) or sizes[i] != sizes[start]:
            spans.append((start, i))
            start = i
    return spans


def breather_slots(spans: list[tuple[int, int]]) -> list[int]:
    """0-based slots of the breathers. A breather that would be the first board of its size
    band moves one board later; one that would be the last moves one board earlier, so each
    keeps a same-band board on both sides for the comparison."""
    slots = []
    for p in BREATHERS:
        b = p - 1
        start, end = next(s for s in spans if s[0] <= b < s[1])
        if b == start:
            b += 1
        if b + 1 >= end:
            b -= 1
        assert b > start and b + 1 < end, "breather %d needs a same-band board on both sides" % p
        slots.append(b)
    return slots


def check_breathers(entries: list[dict]) -> list[int]:
    """Board 1 is among the three easiest. Each breather scores below the mean of the up to
    four same-band boards before it and below the board after it."""
    scores = [difficulty(e["n"], e["trees"], e["rows"], e["cols"]) for e in entries]
    assert scores[0] <= sorted(scores)[2], "board 1 must be among the 3 easiest"
    spans = bands([e["n"] for e in entries])
    for b in breather_slots(spans):
        start, _ = next(s for s in spans if s[0] <= b < s[1])
        before = scores[max(start, b - 4):b]
        assert before and scores[b] * len(before) < sum(before), "no breather at board %d" % (b + 1)
        assert scores[b] < scores[b + 1], "breather at board %d is not below board %d" % (b + 1, b + 2)
    return scores


# ---------------------------------------------------------------- pool and schedule

def build_pool(rng: random.Random, keys: set | None = None, per_tier: int = POOL_PER_TIER) -> list[dict]:
    keys = set() if keys is None else keys
    pool = []
    for n, kmin, kmax in TIERS:
        for k in range(kmin, kmax + 1):
            kept = 0
            tries = 0
            while kept < per_tier and tries < 20 * per_tier:
                tries += 1
                level = random_level(rng, n, k, keys)
                if level is None:
                    break
                tags = tags_of(n, level["trees"], level["rows"], level["cols"])
                if tags is None:
                    continue
                level["tags"] = tags
                level["score"] = difficulty(n, level["trees"], level["rows"], level["cols"])
                pool.append(level)
                kept += 1
            sys.stderr.write("pool %dx%d, %d trees: %d decidable boards from %d tries\n" % (n, n, k, kept, tries))
    return pool


def schedule(pool: list[dict]) -> list[dict]:
    """Pick one board per number, 1..TARGET_COUNT, under the idea and difficulty rules."""
    arrival_at = {number: tag for number, tag in ARRIVALS}
    arrival_slots = sorted(arrival_at)
    introduced: set[str] = set()
    chosen: list[dict] = []
    used: set[int] = set()
    scores_by_size: dict[int, list[int]] = {}
    for level in pool:
        scores_by_size.setdefault(level["n"], []).append(level["score"])
    lo_hi = {}
    for size, values in scores_by_size.items():
        values.sort()
        lo_hi[size] = (values[len(values) // 4], values[(len(values) * 9) // 10])
    spans = bands([size_of_slot(i) for i in range(1, TARGET_COUNT + 1)])
    breathers = set(breather_slots(spans))

    # The ramp never falls between boards: a size band starts at the score its predecessor
    # reached, not at its own low end, so no board is much harder than the five after it.
    # Breathers are exempt: they are forced low on purpose.
    ramp_floor = -1
    for number in range(1, TARGET_COUNT + 1):
        slot = number - 1
        size = size_of_slot(number)
        arrival = arrival_at.get(number)
        if arrival:
            introduced.add(arrival)
        reuse = {tag for a, tag in ARRIVALS if number in (a + 1, a + 2)}
        required = ({arrival} if arrival else set()) | reuse
        start, end = next(s for s in spans if s[0] <= slot < s[1])
        lo, hi = lo_hi[size]
        frac = (slot - start + 1) / (end - start + 1)
        target = max(lo + (hi - lo) * frac, ramp_floor)
        if slot in breathers:
            target = lo - 1
        else:
            ramp_floor = target
        if number == 1:
            target = -1
        best = None
        for idx, level in enumerate(pool):
            if idx in used or level["n"] != size:
                continue
            if not level["tags"] <= introduced or not required <= level["tags"]:
                continue
            if number == 1 and level["tags"] != {"core"}:
                continue
            key = (abs(level["score"] - target), level["score"], idx)
            if best is None or key < best[0]:
                best = (key, idx)
        if best is None:
            raise SystemExit("no board for number %d (size %d, required %s)" % (number, size, sorted(required)))
        used.add(best[1])
        chosen.append(pool[best[1]])
    return chosen


def schedule_report(entries: list[dict]) -> list[str]:
    seen: set[str] = set()
    lines = []
    for number, level in enumerate(entries, start=1):
        new = sorted(level["tags"] - seen)
        seen |= level["tags"]
        if new:
            lines.append("%d:%s" % (number, ",".join(new)))
    return lines


def check_plan(entries: list[dict]) -> None:
    """Board 1 uses the fewest ideas; each board adds at most one idea; the gap between idea
    arrivals is at most MAX_GAP until the last idea; the last one arrives at or after N-12;
    every idea has a name; the two boards after an arrival use it again."""
    count = len(entries)
    tags_by_board = [e["tags"] for e in entries]
    fewest = min(len(t) for t in tags_by_board)
    assert len(tags_by_board[0]) == fewest and tags_by_board[0] == {"core"}, "board 1 is core only"
    seen: set[str] = set()
    arrivals: list[tuple[int, str]] = []
    for index, tags in enumerate(tags_by_board, start=1):
        new = tags - seen
        assert len(new) <= 1, "board %d adds %d ideas" % (index, len(new))
        if new:
            arrivals.append((index, new.pop()))
        seen |= tags
    assert all(tag in IDEA_NAMES for tag in seen), "every idea has a name"
    assert arrivals[0][0] <= MAX_GAP, "first idea arrives within %d boards" % MAX_GAP
    for (a, _), (b, _) in zip(arrivals, arrivals[1:]):
        assert b - a <= MAX_GAP, "ideas arrive %d boards apart" % (b - a)
    assert arrivals[-1][0] >= count - MAX_GAP, "last idea arrives at or after board %d" % (count - MAX_GAP)
    for board, tag in arrivals:
        for later in (board + 1, board + 2):
            if later <= count:
                assert tag in tags_by_board[later - 1], "%s from board %d not used again at %d" % (tag, board, later)


def write_factory(entries: list[dict], names: list[str]) -> None:
    text = FACTORY.read_text(encoding="utf-8")
    body = ",\n".join(gd_entry(names[i], level) for i, level in enumerate(entries))
    open_mark = "const LEVELS: Array = [\n"
    close_mark = "\n]\n\n\nstatic func make("
    start = text.index(open_mark) + len(open_mark)
    stop = text.index(close_mark)
    text = text[:start] + body + text[stop:]
    text = re.sub(r"const COUNT: int = \d+", "const COUNT: int = %d" % len(entries), text, count=1)
    FACTORY.write_text(text, encoding="utf-8")


def shipped_keys() -> set:
    """Canonical keys of the boards in games/quiet-camp/scripts/level_factory.gd."""
    text = FACTORY.read_text(encoding="utf-8")
    keys = set()
    for chunk in text.split('{"name": "')[1:]:
        n = int(re.search(r'"n": (\d+)', chunk).group(1))
        trees_part = re.search(r'"trees": (\[\[.*?\]\])', chunk).group(1)
        answer_part = re.search(r'"answer":(\[\[.*?\]\])', chunk).group(1)
        trees = [int(r) * n + int(c) for r, c in re.findall(r"\[(\d+),(\d+)\]", trees_part)]
        tents = [int(r) * n + int(c) for r, c in re.findall(r"\[(\d+),(\d+)\]", answer_part)]
        keys.add(canonical(n, sorted(trees), sorted(tents)))
    return keys


# Names for fresh boards only, given in order and skipping any shipped name. Same tone as
# NAMES: first word capitalised, the rest lower case.
FRESH_NAMES = [
    "Chapel steps", "Mossy bridge", "Lantern lane", "Wild meadow", "Pebble beach",
    "Heron pond", "Cedar trail", "Quilt corner", "Oat field", "Rowan grove",
    "Still lake", "Thrush hill", "Candle nook", "Honey cottage", "Hazel glade",
    "Bramble lane", "Clover patch", "Fox trail", "Lamp post", "Tea garden",
    "Sleepy cove", "Snow lantern", "Maple shade", "Stone bench", "Pine lodge",
    "Willow gate", "Hollow bank", "Gentle slope", "Reed marsh", "Wool blanket",
    "Plum orchard", "Cosy hearth", "Twilight dell", "Sheltered glen", "Kettle lane",
    "Lark meadow", "Juniper knoll", "Mill pond", "Quiet clearing", "Dove cottage",
    "Ferny ledge", "Orchard path", "Sunlit gap", "Barley field", "Larch copse",
    "Valley spring", "Warm rock", "Moss hollow", "Chestnut grove", "Foxglove dell",
    "Holly corner", "Sparrow bank", "Harbour cove", "Nettle patch", "Snug bothy",
    "Ash hill", "Teasel lane", "Thatch barn", "Beech wood", "Lantern glade",
    "Creek bend",
]


def fresh(seed: int, count: int, out: Path | None) -> int:
    """Make `count` new boards from `seed`, each through verify() and the deduction check, and
    rejecting any board whose canonical key is a shipped board or already picked."""
    started = time.time()
    shipped = shipped_keys()
    rng = random.Random(seed)
    pool = build_pool(rng, set(shipped), FRESH_POOL_PER_TIER)
    picked = rng.sample(pool, count) if len(pool) >= count else list(pool)
    verified: list[dict] = []
    seen: set = set()
    shipped_duplicates = 0
    for level in picked:
        key = canonical(level["n"], level["trees"], level["tents"])
        if key in shipped:
            shipped_duplicates += 1
            continue
        if key in seen:
            continue
        try:
            verify(level)
            assert deduce(level["n"], level["trees"], level["rows"], level["cols"], TECHNIQUES) is not None
        except AssertionError as error:
            sys.stderr.write("fresh board rejected: %s\n" % error)
            continue
        seen.add(key)
        verified.append(level)
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates")
        return 1
    name_pool = [name for name in FRESH_NAMES if name not in set(NAMES)]
    if len(name_pool) < len(verified):
        print("not enough unused fresh names: need %d, have %d" % (len(verified), len(name_pool)))
        return 1
    for level, name in zip(verified, name_pool):
        level["name"] = name
    if out is not None:
        boards = [{
            "name": e["name"],
            "n": e["n"],
            "trees": [[t // e["n"], t % e["n"]] for t in e["trees"]],
            "tents": [[t // e["n"], t % e["n"]] for t in e["tents"]],
            "rows": e["rows"],
            "cols": e["cols"],
        } for e in verified]
        out.write_text(json.dumps(boards), encoding="utf-8")
    seconds = round(time.time() - started, 1)
    print("FRESH quiet-camp seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%s" % (
        seed, len(picked), len(verified), shipped_duplicates, seconds))
    return 0 if len(picked) == count and len(verified) == count and shipped_duplicates == 0 else 1


def _option(name: str, default: str | None) -> str | None:
    args = sys.argv[1:]
    if name not in args:
        return default
    index = args.index(name)
    if index + 1 >= len(args):
        raise SystemExit("%s needs a value" % name)
    return args[index + 1]


def main() -> int:
    if "--fresh" in sys.argv[1:]:
        seed = int(_option("--fresh", "0"))
        count = int(_option("--count", "20"))
        out_text = _option("--out", None)
        return fresh(seed, count, Path(out_text) if out_text else None)
    rng = random.Random(SEED)
    pool = build_pool(rng)
    entries = schedule(pool)
    for number, level in enumerate(entries, start=1):
        verify(level)
        assert deduce(level["n"], level["trees"], level["rows"], level["cols"], TECHNIQUES) is not None
    keys = [canonical(e["n"], e["trees"], e["tents"]) for e in entries]
    assert len(set(keys)) == len(keys), "two boards repeat under symmetry"
    check_plan(entries)
    scores = check_breathers(entries)
    names = NAMES[:TARGET_COUNT]
    assert len(set(names)) == TARGET_COUNT and all(7 <= len(x) <= 18 for x in names), "names"
    for number, (level, score) in enumerate(zip(entries, scores), start=1):
        sys.stderr.write("board %3d  %dx%d  trees %d  score %8d  ideas %s\n" % (
            number, level["n"], level["n"], len(level["trees"]), score, ",".join(sorted(level["tags"]))))
    sys.stderr.write("idea schedule: %s\n" % ", ".join(schedule_report(entries)))
    if "--write" in sys.argv[1:]:
        write_factory(entries, names)
        sys.stderr.write("wrote %s\n" % FACTORY)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
