#!/usr/bin/env python3
"""Generate and verify the Hitori Grove boards (levels 1..60).

Stdlib only and deterministic: one fixed seed plus a per-level seed drive every
board, so the same command always prints the same GDScript. Levels 1..6 are the
original boards and are copied verbatim; levels 7..60 are generated here.

Board model (matches games/hitori-grove/scripts/rules.gd):
  * square grid of size n (4..7), cells p = row * n + col
  * numbers 1..n; a shade set is an answer when no two shaded cells share a
    side, no row or column repeats a number among its unshaded cells, and the
    unshaded cells form one orthogonally connected region

Uniqueness is proven by an exhaustive row-major backtracking solver over every
shade set obeying the local rules. The solver stops only after two answers, so
a board is accepted only when it reports exactly one answer and that answer is
the generated shade set.

Usage:
  python3 tools/levelgen/hitori-grove.py > games/hitori-grove/scripts/level_factory.gd
      Regenerates every board (slow) and prints the GDScript; summary to stderr.
  python3 tools/levelgen/hitori-grove.py --reorder
      Keeps every board's text unchanged and only permutes the 60 FIXTURES lines
      of games/hitori-grove/scripts/level_factory.gd into breather order.

Difficulty for breathers is the solver effort of the uniqueness proof (search
nodes of solve(n, numbers, 2)), computed from the board alone, so
tests/test_breathers.gd recounts the same number in GDScript.
"""
import itertools
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FACTORY = ROOT / "games" / "hitori-grove" / "scripts" / "level_factory.gd"

SEED = 20261129
TOTAL_LEVELS = 60
# Breather positions (1-based). Each sits inside a window 8-10, 17-19, 26-28,
# 35-37, 44-46 or 53-55, and may shift by one board when a size band needs it.
BREATHERS = (9, 18, 27, 36, 45, 54)

# Levels 1..6: original boards, kept exactly as they were in level_factory.gd.
EXISTING = [
    ("Simple Shade", [3, 4, 1, 3, 2, 4, 4, 3, 3, 2, 3, 1, 1, 3, 2, 3], [3, 5, 8, 15]),
    ("Corner Light", [1, 2, 2, 1, 1, 3, 2, 4, 1, 1, 1, 3, 3, 4, 1, 4], [0, 2, 8, 10, 15]),
    ("Autumn Rows", [3, 3, 1, 4, 1, 4, 3, 4, 3, 4, 4, 1, 1, 1, 4, 3], [0, 3, 5, 10, 12]),
    ("Quiet Ink", [2, 3, 2, 1, 1, 3, 3, 4, 4, 1, 2, 3, 3, 3, 1, 3], [2, 5, 13, 15]),
    ("Soft Contrast", [2, 1, 3, 2, 1, 4, 2, 2, 4, 3, 4, 4, 3, 2, 4, 1], [0, 7, 8, 10]),
    ("Final Page", [3, 2, 4, 4, 2, 2, 4, 1, 1, 4, 3, 2, 4, 2, 2, 1], [2, 5, 13, 15]),
]

# Ramp: new boards per size, smallest first. 10 + 14 + 16 + 14 = 54 new levels.
# Size 7 is the largest that keeps cells at or above 44 px on a 414-px screen
# (see main.gd: the cell side is computed from the grid size).
PLAN = [(4, 10), (5, 14), (6, 16), (7, 14)]

# Wall-free shading density window (fraction of cells shaded) per size.
DENSITY = {4: (0.31, 0.44), 5: (0.28, 0.38), 6: (0.25, 0.35), 7: (0.22, 0.32)}

# Original two-word names in the game's tone. Built from these pools, never
# from a copied title list; the generator checks each name is unique.
FIRST_WORDS = [
    "Amber", "Birch", "Brook", "Cedar", "Clover", "Dusk", "Ember", "Fern",
    "Glade", "Hollow", "Juniper", "Lantern", "Maple", "Mist", "Moss", "Oak",
    "Pearl", "Reed", "Sable", "Willow", "Thistle", "Velvet", "Winter", "Harbor",
    "Plum", "Sage", "Linden", "Orchard", "Quiet", "Silver",
]
SECOND_WORDS = [
    "Path", "Gate", "Lane", "Ridge", "Pond", "Meadow", "Bridge", "Glen",
    "Kettle", "Stile", "Garden", "Ferry", "Well", "Bend", "Hedge", "Trail",
    "Steps", "Terrace", "Arbor", "Ledger",
]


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


def whites_connected(n, marks):
    whites = [p for p in range(n * n) if marks[p] == 0]
    if not whites:
        return False
    seen = {whites[0]}
    stack = [whites[0]]
    while stack:
        p = stack.pop()
        for q in neighbors(p, n):
            if marks[q] == 0 and q not in seen:
                seen.add(q)
                stack.append(q)
    return len(seen) == len(whites)


def valid_answer(n, nums, marks):
    """Independent check of one shade set against the full Hitori rules."""
    for p in range(n * n):
        if marks[p] == 1 and any(marks[q] == 1 for q in neighbors(p, n)):
            return False
    for r in range(n):
        row = [nums[r * n + c] for c in range(n) if marks[r * n + c] == 0]
        col = [nums[k * n + r] for k in range(n) if marks[k * n + r] == 0]
        if len(set(row)) != len(row) or len(set(col)) != len(col):
            return False
    return whites_connected(n, marks)


def solve(n, nums, limit=2):
    """Exhaustive count of answers, stopping once `limit` answers are found.

    Row-major search. A cell is shaded only if its upper and left neighbours are
    not shaded; a white cell is allowed only if no earlier white in its row or
    column carries the same number. Both checks see only decided cells, so the
    pruning is exact. Connectivity is checked on complete assignments.
    Returns (answer_count, first_answer_or_None, search_nodes).
    """
    total = n * n
    marks = [0] * total
    found = []
    nodes = [0]

    def place(i):
        if len(found) >= limit:
            return
        nodes[0] += 1
        if i == total:
            if whites_connected(n, marks):
                found.append(marks[:])
            return
        r, c = divmod(i, n)
        if not (c > 0 and marks[i - 1] == 1) and not (r > 0 and marks[i - n] == 1):
            marks[i] = 1
            place(i + 1)
            marks[i] = 0
        value = nums[i]
        clash = any(marks[r * n + cc] == 0 and nums[r * n + cc] == value for cc in range(c)) or \
            any(marks[rr * n + c] == 0 and nums[rr * n + c] == value for rr in range(r))
        if not clash:
            place(i + 1)

    place(0)
    return len(found), (found[0] if found else None), nodes[0]


def random_shade_set(n, rng):
    low, high = DENSITY[n]
    total = n * n
    for _ in range(5000):
        marks = [0] * total
        target = round(total * rng.uniform(low, high))
        order = list(range(total))
        rng.shuffle(order)
        shaded = 0
        for p in order:
            if shaded >= target:
                break
            if any(marks[q] == 1 for q in neighbors(p, n)):
                continue
            marks[p] = 1
            if whites_connected(n, marks):
                shaded += 1
            else:
                marks[p] = 0
        if shaded >= target - 1:
            return marks
    raise RuntimeError("no shade set for size %d" % n)


def assign_numbers(n, marks, rng):
    """Random numbers: whites are row/column distinct; each shaded cell copies a
    white number from its row or column most of the time, so shading matters."""
    total = n * n
    nums = [0] * total
    for p in range(total):
        if marks[p]:
            continue
        r, c = divmod(p, n)
        used = {nums[r * n + cc] for cc in range(c) if not marks[r * n + cc]}
        used |= {nums[rr * n + c] for rr in range(r) if not marks[rr * n + c]}
        options = [v for v in range(1, n + 1) if v not in used]
        if not options:
            return None
        nums[p] = rng.choice(options)
    for p in range(total):
        if not marks[p]:
            continue
        r, c = divmod(p, n)
        partners = [nums[r * n + cc] for cc in range(n) if not marks[r * n + cc]]
        partners += [nums[rr * n + c] for rr in range(n) if not marks[rr * n + c]]
        if partners and rng.random() < 0.85:
            nums[p] = rng.choice(partners)
        else:
            nums[p] = rng.randint(1, n)
    return nums


def repair_numbers(n, marks, nums, rng, steps=600):
    """Hill-climb single-cell number changes until exactly one answer remains.

    Changes that would make the shade set break row/column uniqueness are
    refused, so the generated shade set always stays an answer. A change is kept
    when it does not increase the answer count (capped at 2).
    """
    total = n * n
    count, _, _ = solve(n, nums, 2)
    for _ in range(steps):
        if count == 1:
            return nums, 1
        p = rng.randrange(total)
        old = nums[p]
        nums[p] = rng.randint(1, n)
        if nums[p] == old:
            continue
        if not valid_answer(n, nums, marks):
            nums[p] = old
            continue
        new_count, _, _ = solve(n, nums, 2)
        if 1 <= new_count <= count:
            count = new_count
        else:
            nums[p] = old
    return nums, count


def canonical(n, nums):
    grid = [[nums[r * n + c] for c in range(n)] for r in range(n)]
    best = None
    for _ in range(4):
        for variant in (grid, [row[::-1] for row in grid]):
            flat = tuple(v for row in variant for v in row)
            if best is None or flat < best:
                best = flat
        grid = [list(row) for row in zip(*grid[::-1])]
    return (n, best)


def build_level(n, seed):
    rng = random.Random(seed)
    for _ in range(400):
        marks = random_shade_set(n, rng)
        nums = assign_numbers(n, marks, rng)
        if nums is None or not valid_answer(n, nums, marks):
            continue
        nums, count = repair_numbers(n, marks, nums, rng)
        if count != 1:
            continue
        count, answer, nodes = solve(n, nums, 2)
        if count == 1 and answer == marks:
            return nums, marks, nodes
    raise RuntimeError("could not build a unique %dx%d board (seed %d)" % (n, n, seed))


def pick_names(count, taken, rng):
    pairs = [(a, b) for a in FIRST_WORDS for b in SECOND_WORDS]
    rng.shuffle(pairs)
    names = []
    for a, b in pairs:
        name = "%s %s" % (a, b)
        if name in taken or name in names:
            continue
        names.append(name)
        if len(names) == count:
            return names
    raise RuntimeError("not enough unique names")


def gd_list(values):
    return "[" + ",".join(str(v) for v in values) + "]"


def difficulty(numbers):
    """Solver effort: search nodes of the uniqueness proof, from the board only."""
    n = int(round(len(numbers) ** 0.5))
    _, _, nodes = solve(n, numbers, 2)
    return nodes


def _size(numbers):
    return int(round(len(numbers) ** 0.5))


def _deal(members, caps, offset, flip, scores):
    """Snake-deal one size band into blocks of the given capacities, then sort each
    block ascending by score, so every block climbs from its easiest board."""
    count = len(caps)
    fwd = [(offset + j) % count for j in range(count)]
    bwd = list(reversed(fwd))
    snake = []
    for p in range(len(members)):
        snake.extend(bwd if ((p % 2 == 0) != flip) else fwd)
    blocks = [[] for _ in caps]
    pos = 0
    for i in members:
        while len(blocks[snake[pos]]) >= caps[snake[pos]]:
            pos += 1
        blocks[snake[pos]].append(i)
        pos += 1
    for block in blocks:
        block.sort(key=lambda i: (scores[i], i))
    return blocks


def _band_layouts(lo, hi, members, scores):
    """Candidate block layouts for one size band, in a fixed order. Each layout is a
    flat list of the band's board indices plus the breather positions it uses."""
    inner = [b for b in BREATHERS if lo < b <= hi]
    for shifts in itertools.product((0, -1, 1), repeat=len(inner)):
        starts = [b + s for b, s in zip(inner, shifts)]
        if any(not (lo < x <= hi) for x in starts) or len(set(starts)) != len(starts):
            continue
        all_starts = [lo] + starts
        ends = [s - 1 for s in all_starts[1:]] + [hi]
        caps = [e - s + 1 for s, e in zip(all_starts, ends)]
        for off in range(len(caps)):
            for flip in (False, True):
                blocks = _deal(members, caps, off, flip, scores)
                yield [i for block in blocks for i in block], starts


def _band_ok(band_scores, lo, starts):
    """Breather rule inside one size band. band_scores lists the band in its new order,
    position lo first. A breather at board b must be below the average of up to 4 earlier
    boards of the same band and below the board right after it."""
    for b in starts:
        local = b - lo
        if local <= 0 or local + 1 >= len(band_scores):
            return False
        prior = band_scores[max(0, local - 4):local]
        if band_scores[local] * len(prior) >= sum(prior):
            return False
        if band_scores[local] >= band_scores[local + 1]:
            return False
    return True


def breather_order(entries):
    """Fixed permutation: new position i holds entries[order[i]].

    Size bands stay ascending (4x4, 5x5, 6x6, 7x7). Each band is cut into blocks that
    start at a breather position; the band's boards are snake-dealt into the blocks in
    score order, then each block is sorted ascending, so every block starts low and climbs
    and the next block starts low again: a sawtooth. Layouts are tried in a fixed order
    (breather shift, deal offset, deal direction) and the first that meets the breather
    rule in its band is used. Board 1 must be among the 3 easiest boards overall.
    """
    if len(entries) != TOTAL_LEVELS:
        raise SystemExit("breather_order needs %d boards, got %d" % (TOTAL_LEVELS, len(entries)))
    scores = [difficulty(e[1]) for e in entries]
    order = []
    lo = 1
    for size in sorted({_size(e[1]) for e in entries}):
        members = [i for i, e in enumerate(entries) if _size(e[1]) == size]
        members.sort(key=lambda i: (scores[i], i))
        hi = lo + len(members) - 1
        chosen = None
        easiest3 = sorted(scores)[:3]
        for layout, starts in _band_layouts(lo, hi, members, scores):
            if lo == 1 and scores[layout[0]] not in easiest3:
                continue
            if _band_ok([scores[i] for i in layout], lo, starts):
                chosen = layout
                break
        if chosen is None:
            raise SystemExit("no layout meets the breather rule in the %dx%d band" % (size, size))
        order.extend(chosen)
        lo = hi + 1
    if sorted(order) != list(range(TOTAL_LEVELS)):
        raise SystemExit("breather_order did not produce a permutation")
    return order


def breather_report(ordered_scores):
    """Rows (board, nodes, average of up to 4 earlier same-band boards, next board)."""
    rows = []
    for b in BREATHERS:
        rows.append((b, ordered_scores[b - 1], ordered_scores[b] if b < len(ordered_scores) else -1))
    return rows


def reorder_factory():
    """Permute the committed FIXTURES lines into breather order. Board text is kept."""
    text = FACTORY.read_text()
    head_marker = "const FIXTURES: Array = [\n"
    tail_marker = "\n]\nstatic func make"
    start = text.index(head_marker) + len(head_marker)
    end = text.index(tail_marker)
    lines = text[start:end].split(",\n")
    entries = []
    for line in lines:
        m = re.match(r'^\t\{"name":"([^"]+)","numbers":\[([^\]]*)\],"shades":\[([^\]]*)\]\}$', line)
        if not m:
            raise SystemExit("unparsed fixture line: %r" % line)
        nums = [int(x) for x in m.group(2).split(",")]
        shades = [int(x) for x in m.group(3).split(",")]
        entries.append((m.group(1), nums, shades, line))
    for idx, (name, nums, shades, _) in enumerate(entries, start=1):
        n = _size(nums)
        count, answer, _ = solve(n, nums, 2)
        marks = [0] * (n * n)
        for p in shades:
            marks[p] = 1
        if count != 1 or answer != marks:
            raise SystemExit("board %d (%s) is not uniquely solved by its shades" % (idx, name))
    order = breather_order(entries)
    scores = [difficulty(e[1]) for e in entries]
    for new_no, old in enumerate(order, start=1):
        sys.stderr.write("new %2d <- old %2d  nodes %6d  %s\n"
                         % (new_no, old + 1, scores[old], entries[old][0]))
    for b, own, nxt in breather_report([scores[i] for i in order]):
        sys.stderr.write("breather %2d: nodes %6d  next board %6d\n" % (b, own, nxt))
    block = ",\n".join(entries[i][3] for i in order)
    FACTORY.write_text(text[:start] + block + text[end:])
    sys.stderr.write("reordered %s\n" % FACTORY)


def main():
    if "--reorder" in sys.argv:
        reorder_factory()
        return
    report = []
    seen_canon = set()
    names_taken = set()
    for name, numbers, shades in EXISTING:
        n = int(round(len(numbers) ** 0.5))
        count, answer, nodes = solve(n, numbers, 2)
        marks = [0] * (n * n)
        for p in shades:
            marks[p] = 1
        if count != 1 or answer != marks:
            raise SystemExit("existing board %r is not uniquely solved by its shades" % name)
        seen_canon.add(canonical(n, numbers))
        names_taken.add(name)

    rows = [(name, numbers, shades, 4) for name, numbers, shades in EXISTING]
    level_index = len(EXISTING)
    for n, how_many in PLAN:
        block = []
        name_rng = random.Random(SEED + n * 7919)
        names = pick_names(how_many, names_taken, name_rng)
        for k in range(how_many):
            seed = SEED + n * 100003 + k * 9176
            nums, marks, nodes = build_level(n, seed)
            key = canonical(n, nums)
            if key in seen_canon:
                raise SystemExit("duplicate board generated at size %d index %d" % (n, k))
            seen_canon.add(key)
            shades = [p for p in range(n * n) if marks[p]]
            block.append((nodes, names[k], nums, shades, n))
        # Ramp inside each size: less solver effort first, i.e. easier boards first.
        block.sort(key=lambda item: item[0])
        for nodes, name, nums, shades, n in block:
            names_taken.add(name)
            rows.append((name, nums, shades, n))
            report.append((level_index + 1, n, len(shades), nodes))
            level_index += 1

    if len(rows) != TOTAL_LEVELS:
        raise SystemExit("expected %d levels, built %d" % (TOTAL_LEVELS, len(rows)))
    if len({r[0] for r in rows}) != len(rows):
        raise SystemExit("duplicate level names")

    # Breather order is the published order, so regenerating keeps it.
    order = breather_order([(r[0], r[1], r[2], None) for r in rows])
    rows = [rows[i] for i in order]

    # Re-verify every final level from scratch, independent of the generator path.
    for index, (name, nums, shades, n) in enumerate(rows, start=1):
        marks = [0] * (n * n)
        for p in shades:
            marks[p] = 1
        count, answer, _ = solve(n, nums, 3)
        if count != 1 or answer != marks or not valid_answer(n, nums, marks):
            raise SystemExit("level %d failed verification" % index)

    for index, (name, nums, shades, n) in enumerate(rows, start=1):
        if index <= len(EXISTING):
            sys.stderr.write("level %2d  %dx%d  existing  %s\n" % (index, n, n, name))
    for level, n, shaded, nodes in report:
        sys.stderr.write("level %2d  %dx%d  shaded %2d  solver nodes %6d\n" % (level, n, n, shaded, nodes))
    sizes = {}
    for _, _, _, n in rows:
        sizes[n] = sizes.get(n, 0) + 1
    sys.stderr.write("levels %d; sizes %s; every level has exactly 1 answer\n" % (
        len(rows), ", ".join("%dx%d x%d" % (k, k, v) for k, v in sorted(sizes.items()))))

    body = []
    for name, nums, shades, n in rows:
        body.append('\t{"name":"%s","numbers":%s,"shades":%s}' % (name, gd_list(nums), gd_list(shades)))
    print('extends RefCounted')
    print('## Original Hitori boards, 4x4 through 7x7, in ramp order. Each shade set')
    print('## was proven to be the only answer by an exhaustive solver in')
    print('## tools/levelgen/hitori-grove.py; tests recount every board.')
    print('const COUNT: int = %d' % TOTAL_LEVELS)
    print('const FIXTURES: Array = [')
    print(",\n".join(body))
    print(']')
    print('static func make(index: int) -> Dictionary:')
    print('    var data: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]')
    print('    var size: int = int(round(sqrt(float(data["numbers"].size()))))')
    print('    return {"name": data["name"], "size": size,')
    print('        "numbers": data["numbers"].duplicate(true)}')
    print('static func reference_shades(index: int) -> Array:')
    print('    return FIXTURES[clampi(index, 0, COUNT - 1)]["shades"].duplicate()')


if __name__ == "__main__":
    main()
