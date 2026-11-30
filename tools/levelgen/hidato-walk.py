#!/usr/bin/env python3
"""Hidato Walk level generator and verifier (Python 3 stdlib only, fixed seed).

Writes COUNT boards in planned order. Board sizes follow side_for(); the idea schedule
(IDEA_SCHEDULE) introduces the first idea on board 2 (QA H4), then one idea on each breather
board 9, 18, ..., 108 and the last one on board 120, so a new idea arrives at most 12 boards
after the last one and the last one lands within 12 boards of the end.

Ramp (QA L4): no board may score more than max(1.25 x next, next + 1), next = the hardest of
the five boards after it. build() picks each board from several verified candidates so that
the board five places back is covered, the boards before it are covered where possible, and a
board is at most CEILING_RATIO x the median of the last five boards of its size (so one hard
board does not lift the ceiling of the boards after it); fix_ramp() then repairs any
spike that is left.

Idea tags are computed from board data (size, givens, reference path) by ideas_of(). The
GDScript mirror is games/hidato-walk/scripts/level_plan.gd ideas_in(); keep them equal.
Each board is generated against the ideas allowed at its position (no idea before its
introduction, the introduced idea present), then re-checked from its data. Every board is
proven to have exactly one solution with an exhaustive search that mirrors
games/hidato-walk/scripts/rules.gd. Boards are checked for duplicates under rotation and
reflection, names must be unique, and the breather rule and idea schedule are verified.

Default: print the complete games/hidato-walk/scripts/level_factory.gd to stdout.
--write: rewrite that factory file in place. The summary goes to stderr.

--fresh SEED [--count N] [--out PATH]: N (default 20) new verified boards from SEED with the
same builder and checks, none equal to a shipped board (read from the factory file, never
written). Idea schedule and breather rule do not apply to them. Prints one FRESH line.

Run from anywhere:  python3 tools/levelgen/hidato-walk.py [--write]
                    python3 tools/levelgen/hidato-walk.py --fresh SEED [--count N] [--out PATH]
"""
import json
import random
import sys
import time
from pathlib import Path

SEED = 20261130
COUNT = 130
FACTORY = Path(__file__).resolve().parents[2] / "games/hidato-walk/scripts/level_factory.gd"
STEP = 9
BREATHERS = tuple(range(STEP, COUNT + 1, STEP))  # 1-based board numbers: 9, 18, ..., 126

# (board the idea is introduced on, tag). The gentlest idea, a diagonal step (the king move
# every later board relies on), comes first on board 2 (QA H4). Boards 9..108 introduce on
# breathers; the last idea comes on board 120 (gap 12, and 120 >= COUNT - 12). 14 ideas fit:
# 2 + 12 x 13 >= COUNT - 12, so no extra idea is needed.
IDEA_SCHEDULE = (
    (2, "diag"), (9, "gap2"), (18, "turnback"), (27, "corner"), (36, "size5"),
    (45, "clue_2"), (54, "corner_both"), (63, "size6"), (72, "sparse"), (81, "gap4"),
    (90, "gap6"), (99, "zigzag"), (108, "clue_4"), (120, "clue_nm1"),
)
INTRO = {tag: pos for pos, tag in IDEA_SCHEDULE}
IDEA_TAGS = tuple(tag for _, tag in IDEA_SCHEDULE)
CLUE_NUMBERS = {"clue_2": lambda total: 2, "clue_4": lambda total: 4,
               "clue_nm1": lambda total: total - 1}  # tag -> the number shown as a clue
GAP_RUN = {"gap2": 2, "gap4": 4, "gap6": 6}  # tag -> run of missing numbers it needs
PATH_TAGS = ("diag", "zigzag", "turnback", "corner", "corner_both")

ADJECTIVES = [
    "Quiet", "Tin", "Clover", "Plum", "River", "Open", "Little", "Cedar", "Orchard", "Stone",
    "Garden", "Morning", "Tall", "Copper", "Winding", "Hillside", "Brass", "Teapot", "Sparrow",
    "Willow", "Harbor", "Velvet", "Maple", "Pond", "Window", "Kite", "Thistle", "Grand", "Long",
    "Sunday", "Silver", "Night", "Amber", "Whistle", "Paper", "Snowfall", "Spindle", "Rainbow",
    "Hollow", "Juniper", "Keepsake", "Foxglove", "Midsummer", "Lighthouse", "Tangled", "Fern",
    "Twilight", "Homeward", "Lantern", "Ferry", "Bramble", "Pebble", "Linen", "Honey", "Meadow",
    "Bright", "Gentle", "Still",
]
NOUNS = [
    "Lane", "Path", "Trail", "Walk", "Loop", "Bend", "Gate", "Road", "Steps", "Crossing",
    "Circle", "Stretch", "Ridge", "Bridge", "Hill", "Yard", "Corner", "Way", "Run", "Field",
    "Turn", "Rounds", "Court", "Dock", "Spiral", "Mile", "Orchard",
]


def side_for(pos: int) -> int:
    """Board side for 1-based board number pos: 4x4 to 35, 5x5 from 36, 6x6 from 63.

    From 64 on, every board whose number is 3 mod 4 is 5x5 (16 boards), the rest 6x6."""
    if pos <= 35:
        return 4
    if pos <= 62:
        return 5
    if pos > 63 and pos % 4 == 3:
        return 5
    return 6


def target_for(pos: int, side: int) -> int:
    """Clue count the board aims for (fewer clues means harder). Breathers get one more."""
    if pos == 1:
        return 14  # the easiest opener: most clues, still the core rule only
    if side == 4:
        base = 11 - (pos - 1) // 12
    elif side == 5:
        base = 10 - max(0, pos - 36) // 30
    else:
        base = 13 - (pos - 63) // 20
    return base + (1 if pos in BREATHERS else 0)


def known(tag: str, pos: int) -> bool:
    """True when the tag may appear on board pos (introduced on or before it)."""
    return INTRO[tag] <= pos


_NEIGHBORS: dict = {}


def neighbors(n: int) -> list:
    if n not in _NEIGHBORS:
        def touch(a: int, b: int) -> bool:
            return a != b and abs(a // n - b // n) <= 1 and abs(a % n - b % n) <= 1
        _NEIGHBORS[n] = [[b for b in range(n * n) if touch(a, b)] for a in range(n * n)]
    return _NEIGHBORS[n]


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


def count_solutions(n: int, givens: dict, limit: int = 2, nodes: list | None = None,
                    node_limit: int | None = None) -> int:
    """Count Hamiltonian king paths 1..n*n that keep every given (number -> cell).

    When `nodes` is a one-item list, its item is raised by one for every search call,
    which is the solver-effort measure used by difficulty(). With `node_limit`, the search
    stops once nodes exceed it (the count is then not exact; nodes[0] shows it was cut)."""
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
        if nodes is not None:
            nodes[0] += 1
        if found[0] >= limit:
            return
        if node_limit is not None and nodes is not None and nodes[0] > node_limit:
            found[0] = limit  # cut: stop every branch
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
            if upcoming is not None and max(abs(c // n - givens[upcoming] // n),
                                            abs(c % n - givens[upcoming] % n)) > upcoming - k:
                continue
            if not can_finish(n, c, mask | bit):
                continue
            walk(k + 1, c, mask | bit)
            if found[0] >= limit:
                return

    walk(1, -1, 0)
    return found[0]


def difficulty_of(side: int, givens: dict) -> int:
    """Solver effort: search calls in the full, unstopped Hamiltonian search.

    tests/test_breathers.gd recomputes the same count in GDScript (same pruning and
    candidate order as rules.gd _count()), so a breather is really easier to solve."""
    nodes = [0]
    count_solutions(side, givens, 10 ** 9, nodes)
    return nodes[0]


def step_of(a: int, b: int, side: int) -> tuple:
    return (b // side - a // side, b % side - a % side)


def is_diag(step: tuple) -> bool:
    return abs(step[0]) == 1 and abs(step[1]) == 1


def flips(s1: tuple, s2: tuple) -> bool:
    """Two steps in a row that reverse direction along one axis (the path folds back)."""
    return s1[0] * s2[0] < 0 or s1[1] * s2[1] < 0


def is_corner(cell: int, side: int) -> bool:
    r, c = divmod(cell, side)
    return r in (0, side - 1) and c in (0, side - 1)


def ideas_of(side: int, givens: dict, path: list) -> set:
    """Idea tags a board uses, from its data: size, givens (number -> cell) and the
    reference path (path[k] = cell of number k + 1). Mirrors level_plan.gd ideas_in()."""
    total = side * side
    tags = set()
    if side == 5:
        tags.add("size5")
    if side == 6:
        tags.add("size6")
    nums = sorted(givens)
    longest = max((b - a - 1 for a, b in zip(nums, nums[1:])), default=0)
    for tag, length in GAP_RUN.items():
        if longest >= length:
            tags.add(tag)
    if 3 * len(givens) <= total:
        tags.add("sparse")
    if 2 in givens:
        tags.add("clue_2")
    if total - 1 in givens:
        tags.add("clue_nm1")
    if 4 in givens:
        tags.add("clue_4")
    if is_corner(givens[1], side):
        tags.add("corner")
        if is_corner(givens[total], side):
            tags.add("corner_both")
    if path:
        steps = [step_of(path[k], path[k + 1], side) for k in range(total - 1)]
        if any(is_diag(s) for s in steps):
            tags.add("diag")
        if any(is_diag(steps[k]) and is_diag(steps[k + 1]) for k in range(total - 2)):
            tags.add("zigzag")
        if any(flips(steps[k], steps[k + 1]) for k in range(total - 2)):
            tags.add("turnback")
    return tags


def violations(tags: set, pos: int) -> set:
    """Tags on a board that are not yet introduced at board pos."""
    return {t for t in tags if INTRO[t] > pos}


def random_path(side: int, pos: int, rng: random.Random) -> list | None:
    """Random Hamiltonian king path that respects the path ideas allowed at pos.

    Steps are filtered during the search (no diagonal before diag, no two diagonals in a
    row before zigzag, no fold before turnback). The start cell follows the corner rule.
    Returns None when no path with the required path ideas is found."""
    total = side * side
    nb = neighbors(side)
    allow_diag = known("diag", pos)
    allow_zigzag = known("zigzag", pos)
    allow_turn = known("turnback", pos)
    corners = [c for c in range(total) if is_corner(c, side)]
    others = [c for c in range(total) if not is_corner(c, side)]
    if INTRO["corner"] == pos:
        starts = corners
    elif INTRO["corner"] > pos:
        starts = others
    else:
        starts = list(range(total))
    for _ in range(300):
        budget = [20000]
        path = [rng.choice(starts)]

        def extend(mask: int) -> bool:
            if len(path) == total:
                return True
            budget[0] -= 1
            if budget[0] < 0:
                return False
            cur = path[-1]
            options = [c for c in nb[cur] if not (mask >> c) & 1]
            rng.shuffle(options)
            prev = step_of(path[-2], cur, side) if len(path) > 1 else None
            for c in options:
                s = step_of(cur, c, side)
                if is_diag(s) and not allow_diag:
                    continue
                if prev is not None:
                    if is_diag(s) and is_diag(prev) and not allow_zigzag:
                        continue
                    if flips(prev, s) and not allow_turn:
                        continue
                if not can_finish(side, c, mask | (1 << c)):
                    continue
                path.append(c)
                if extend(mask | (1 << c)):
                    return True
                path.pop()
            return False

        if extend(1 << path[0]):
            present = ideas_of(side, {1: path[0], total: path[-1]}, path) & set(PATH_TAGS)
            required = {t for t in PATH_TAGS if INTRO[t] == pos}
            if not violations(present, pos) and required <= present:
                return path
    return None


def try_board(pos: int, side: int, rng: random.Random, target: int | None = None,
              node_limit: int | None = None) -> tuple | None:
    """One candidate board for position pos: (reference path, givens) or None.

    Clue numbers not yet introduced and the gap run of a gap idea are removed first, one
    removal at a time, each checked like any other removal (no idea too early, still one
    solution). Then further clues are removed at random until the clue target is met.
    node_limit (used only by the spike repair) makes a removal whose uniqueness search is
    too long count as not unique, so it is skipped; None keeps the search unbounded."""
    total = side * side
    required = {t for t in IDEA_TAGS if INTRO[t] == pos}
    path = random_path(side, pos, rng)
    if path is None:
        return None
    protected = {1, total}
    for tag, number in CLUE_NUMBERS.items():
        if tag in required:
            protected.add(number(total))
    priority = {CLUE_NUMBERS[t](total) for t in CLUE_NUMBERS if INTRO[t] > pos}
    for tag in required & set(GAP_RUN):
        length = GAP_RUN[tag]
        start = rng.randint(3, total - length - 1)  # the run stays inside 3 .. total - 2
        priority.update(range(start, start + length))

    def givens_of(numbers: set) -> dict:
        return {n: path[n - 1] for n in sorted(numbers)}

    keep = set(range(1, total + 1))
    tags = ideas_of(side, givens_of(keep), path)
    if target is None:
        target = target_for(pos, side)
    order = sorted(priority - protected)
    rng.shuffle(order)
    rest = sorted(keep - protected - priority)
    rng.shuffle(rest)
    for k in order + rest:
        if not violations(tags, pos) and len(keep) <= target and required <= tags:
            break
        trial = keep - {k}
        trial_tags = ideas_of(side, givens_of(trial), path)
        if violations(trial_tags, pos) - violations(tags, pos):
            continue  # this removal would add an idea that is not introduced yet
        if count_solutions(side, givens_of(trial), 2, None, node_limit) != 1:
            continue
        keep, tags = trial, trial_tags
    if violations(tags, pos) or not required <= tags:
        return None
    return path, givens_of(keep)


def canonical(n: int, givens: dict) -> tuple:
    return min(tuple(sorted((num, transform(cell, n, k)) for num, cell in givens.items()))
               for k in range(8))


def transform(cell: int, n: int, k: int) -> int:
    r, c = divmod(cell, n)
    if k >= 4:
        c = n - 1 - c
    for _ in range(k % 4):
        r, c = c, n - 1 - r
    return r * n + c


def path_matches(n: int, path: list, givens: dict) -> bool:
    if sorted(path) != list(range(n * n)):
        return False
    if any(not (abs(path[i] // n - path[i + 1] // n) <= 1 and abs(path[i] % n - path[i + 1] % n) <= 1)
           for i in range(len(path) - 1)):
        return False
    return all(path[num - 1] == cell for num, cell in givens.items())


def name_pool(rng: random.Random) -> list:
    combos = list(dict.fromkeys(f"{a} {n}" for a in ADJECTIVES for n in NOUNS))
    combos = [c for c in combos if 8 <= len(c) <= 17]
    rng.shuffle(combos)
    if len(combos) < COUNT:
        raise SystemExit("not enough names for %d boards" % COUNT)
    return combos[:COUNT]


def prior_scores(side: int, scores: list, sides: list) -> list:
    """Scores of up to 4 most recent earlier boards of the same size, newest last."""
    out: list = []
    for j in range(len(scores) - 1, -1, -1):
        if sides[j] == side:
            out.append(scores[j])
            if len(out) == 4:
                break
    return out[::-1]


def breather_failures(scores: list, sides: list) -> list:
    """Breather rule failures (empty list means it passes).

    Board 1 must be among the 3 easiest. A breather board b (9, 18, ...) must score below
    the average of up to 4 earlier boards of its own size (vacuous when it is the first of
    its size), and below board b + 1. Strict, integer comparisons."""
    failures = []
    if sum(1 for s in scores if s < scores[0]) > 2:
        failures.append("board 1 is not among the 3 easiest")
    for b in BREATHERS:
        own = scores[b - 1]
        prior = prior_scores(sides[b - 1], scores[:b - 1], sides[:b - 1])
        if prior and own * len(prior) >= sum(prior):
            failures.append("board %d is not below the average of the boards before it" % b)
        if b < COUNT and own >= scores[b]:
            failures.append("board %d is not below board %d" % (b, b + 1))
    return failures


REPAIR_NODE_BUDGET = 200000  # spike repair only: uniqueness searches longer than this are skipped


def is_spike(scores: list, i: int) -> bool:
    """L4 ramp rule (0-based i, needs five boards after it): score > max(1.25 * next, next + 1)
    where next is the largest of the five boards after it. Mirrored in test_breathers.gd."""
    if i + 5 >= len(scores):
        return False
    nxt = max(scores[i + 1:i + 6])
    return scores[i] > max(1.25 * nxt, nxt + 1)


def givens_key(side: int, entry: dict) -> tuple:
    return (side, canonical(side, {int(n): int(c) for n, c in entry["givens"]}))


def ramp_cap(scores: list, index: int) -> float:
    """Largest score board index may have without being a spike (inf without five boards after)."""
    if index + 5 >= len(scores):
        return float("inf")
    nxt = max(scores[index + 1:index + 6])
    return max(1.25 * nxt, nxt + 1)


def ramp_need(score: int) -> float:
    """Least score some board among the five after a board of `score` must reach."""
    return min(score / 1.25, score - 1)


def fits_position(index: int, score: int, scores: list, sides: list) -> bool:
    """Breather rules around a replaced board: a breather stays below the average of the up to
    4 earlier boards of its size and below the next board; a board after a breather stays above it."""
    pos = index + 1
    if pos in BREATHERS:
        prior = prior_scores(sides[index], scores[:index], sides[:index])
        if prior and score * len(prior) >= sum(prior):
            return False
        if index + 1 < len(scores) and score >= scores[index + 1]:
            return False
    if pos - 1 in BREATHERS and score <= scores[index - 1]:
        return False
    return True


def regen_at(index: int, entries: list, scores: list, sides: list, lo: float, hi: float,
             prefer_high: bool, tag: str) -> tuple | None:
    """New board for the same position, size, ideas and name with lo <= score <= hi.

    Ideas come from the position (try_board), so the idea schedule holds. Candidates keep the
    breather rules around this position and are unique under rotation and reflection. The
    clue target starts at the position's normal one and moves one clue at a time: fewer clues
    (harder) when prefer_high, more clues (easier) otherwise. Of the candidates that fit, the
    hardest is kept when prefer_high, else the easiest."""
    pos = index + 1
    side = sides[index]
    total = side * side
    others = {givens_key(sides[j], entries[j]) for j in range(len(entries)) if j != index}
    rng = random.Random("%d-%d-%s" % (SEED, pos, tag))
    base = target_for(pos, side)
    targets = range(base, max(3, base - 4) - 1, -1) if prefer_high else range(base, total + 1)
    for target in targets:
        best = None
        for _ in range(40):
            made = try_board(pos, side, rng, target, REPAIR_NODE_BUDGET)
            if made is None:
                continue
            path, givens = made
            if (side, canonical(side, givens)) in others:
                continue
            # Bounded: a candidate above hi is cut early instead of counted in full.
            effort = [0]
            count_solutions(side, givens, 10 ** 9, effort, node_limit=int(hi))
            score = effort[0]
            if score > hi or score < lo or not fits_position(index, score, scores, sides):
                continue
            if best is None or (score > best[0] if prefer_high else score < best[0]):
                best = (score, path, givens)
        if best is not None:
            return best
    return None


def place(index: int, made: tuple, entries: list, scores: list, sides: list, why: str) -> None:
    score, path, givens = made
    old = scores[index]
    entries[index] = {"name": entries[index]["name"],
                      "givens": [[num, givens[num]] for num in sorted(givens)],
                      "solution": path,
                      **({"size": sides[index]} if sides[index] != 4 else {})}
    scores[index] = score
    print("ramp %-5s %3d %-18s score %d -> %d" % (why, index + 1, entries[index]["name"], old, score),
          file=sys.stderr)


def fix_spike(index: int, entries: list, scores: list, sides: list, round_no: int) -> bool:
    """Repair one spike: (1) an easier board at the spike under its cap; (2) a harder board
    among the five after it (not a breather), up to that board's own cap; (3) when the spike
    sits right after a breather, an easier breather, which lowers the spike's floor."""
    cap = ramp_cap(scores, index)
    lo = scores[index - 1] + 1 if index in BREATHERS else 0  # 1-based board index = the one before
    if lo <= cap:
        made = regen_at(index, entries, scores, sides, lo, cap, True, "low-%d" % round_no)
        if made is not None:
            place(index, made, entries, scores, sides, "lower")
            return True
    need = ramp_need(scores[index])
    for j in range(index + 1, min(index + 6, len(scores))):
        if j + 1 in BREATHERS:
            continue
        hi = ramp_cap(scores, j)
        if hi < need:
            continue
        made = regen_at(j, entries, scores, sides, need, min(hi, 4 * need), False,
                        "raise-%d-%d" % (index + 1, round_no))
        if made is not None:
            place(j, made, entries, scores, sides, "raise")
            return True
    if index in BREATHERS and index - 1 >= 0:  # board index (0-based) - 1 is breather index
        b = index - 1
        made = regen_at(b, entries, scores, sides, 0, max(1, int(cap) - 1), False,
                        "breathe-%d" % round_no)
        if made is not None:
            place(b, made, entries, scores, sides, "ease")
            return True
    return False


def fix_ramp(entries: list, scores: list, sides: list) -> None:
    """Repair spikes (same positions, sizes, ideas and names) until none is left."""
    for round_no in range(1, 41):
        spikes = [i for i in range(len(scores)) if is_spike(scores, i)]
        if not spikes:
            return
        for index in reversed(spikes):
            if is_spike(scores, index) and not fix_spike(index, entries, scores, sides, round_no):
                print("ramp no repair for board %d (round %d)" % (index + 1, round_no),
                      file=sys.stderr)
    left = [i + 1 for i in range(len(scores)) if is_spike(scores, i)]
    if left:
        raise SystemExit("ramp spikes remain at boards %s" % left)


CEILING_RATIO = 2.0     # build: a board scores at most 2x the median of the last 5 of its size
BUILD_NODE_BUDGET = REPAIR_NODE_BUDGET  # build: uniqueness searches longer than this are skipped
SCORE_LIMIT = 2000000   # build: a candidate whose full search exceeds this is never kept
RELAX_SOFT, RELAX_CEILING, RELAX_HARD = 12, 30, 80  # verified candidates before a rule eases


def ramp_floors(scores: list) -> tuple:
    """(hard, soft) least score for the next board. Hard: the board five places back is a
    spike unless the next board reaches it. Soft: every earlier board still waiting for a
    harder board within its five is covered by the next board."""
    idx = len(scores)
    hard = soft = 0.0
    for k in range(max(0, idx - 5), idx):
        if k + 5 >= COUNT:
            continue
        after = scores[k + 1:idx]
        top = max(after) if after else 0
        if scores[k] <= max(1.25 * top, top + 1):
            continue
        need = ramp_need(scores[k])
        soft = max(soft, need)
        if k == idx - 5:
            hard = need
    return hard, soft


def pick_board(pos: int, side: int, rng: random.Random, scores: list, sides: list,
               banned: set) -> tuple:
    """Draw verified candidates for board pos until one keeps the breather rules and the ramp:
    at least the hard and soft floors, at most the ceiling. The soft floor, then the ceiling,
    then the hard floor are dropped after RELAX_SOFT, RELAX_CEILING, RELAX_HARD candidates;
    fix_ramp() repairs what is left. Returns (score, path, givens, key)."""
    hard, soft = ramp_floors(scores)
    same = sorted([sc for sc, sd in zip(scores, sides) if sd == side][-5:])
    ceiling = max(CEILING_RATIO * same[len(same) // 2], soft, hard) if same else None
    prior = prior_scores(side, scores, sides)
    valid = 0
    for _ in range(3000):
        made = try_board(pos, side, rng, None, BUILD_NODE_BUDGET)
        if made is None:
            continue
        path, givens = made
        key = (side, canonical(side, givens))
        if key in banned:
            continue
        valid += 1
        limit = ceiling if ceiling is not None and valid <= RELAX_CEILING else SCORE_LIMIT
        effort = [0]
        count_solutions(side, givens, 10 ** 9, effort, node_limit=int(limit))
        score = effort[0]
        if score > limit:
            continue
        if pos in BREATHERS and prior and score * len(prior) >= sum(prior):
            continue
        if pos - 1 in BREATHERS and score <= scores[pos - 2]:
            continue
        if score < hard and valid <= RELAX_HARD:
            continue
        if score < soft and valid <= RELAX_SOFT:
            continue
        return score, path, givens, key
    raise SystemExit("could not build board %d (%dx%d)" % (pos, side, side))


def build() -> tuple:
    rng = random.Random(SEED)
    names = name_pool(rng)
    entries: list = []
    scores: list = []
    sides: list = []
    banned: set = set()
    for pos in range(1, COUNT + 1):
        side = side_for(pos)
        if pos == 1:
            best = None
            for _ in range(40):
                made = try_board(pos, side, rng)
                if made is not None:
                    trial = difficulty_of(side, made[1])
                    if best is None or trial < best[0]:
                        best = (trial, made)
            if best is None:
                raise SystemExit("could not build board 1")
            score, (path, givens) = best
            key = (side, canonical(side, givens))
        else:
            score, path, givens, key = pick_board(pos, side, rng, scores, sides, banned)
        banned.add(key)
        entry = {"name": names[pos - 1], "givens": [[num, givens[num]] for num in sorted(givens)],
                 "solution": path}
        if side != 4:
            entry["size"] = side
        entries.append(entry)
        scores.append(score)
        sides.append(side)
        print("built %3d %-18s %dx%d clues=%2d score=%d" % (
            pos, entry["name"], side, side, len(givens), score), file=sys.stderr)
    fix_ramp(entries, scores, sides)
    return entries, scores, sides


def verify(entries: list, scores: list, sides: list) -> None:
    """Every check the GDScript tests make, repeated here so --write cannot ship a bad list."""
    if len(entries) != COUNT:
        raise SystemExit("expected %d boards, got %d" % (COUNT, len(entries)))
    if len({e["name"] for e in entries}) != COUNT:
        raise SystemExit("names are not unique")
    keys = set()
    seen: set = set()
    schedule = []
    for pos, entry in enumerate(entries, start=1):
        side = int(entry.get("size", 4))
        givens = {int(num): int(cell) for num, cell in entry["givens"]}
        path = [int(c) for c in entry["solution"]]
        if count_solutions(side, givens, 2) != 1 or not path_matches(side, path, givens):
            raise SystemExit("board %d fails the unique-solution check" % pos)
        keys.add((side, canonical(side, givens)))
        tags = ideas_of(side, givens, path)
        if violations(tags, pos - 1 + 1):
            raise SystemExit("board %d uses an idea before its introduction: %s"
                             % (pos, sorted(violations(tags, pos))))
        new = tags - seen
        if len(new) > 1:
            raise SystemExit("board %d introduces %s" % (pos, sorted(new)))
        if new:
            schedule.append((pos, new.pop()))
        seen |= tags
        print("level %3d %-18s %dx%d clues=%2d tags=%s" % (
            pos, entry["name"], side, side, len(givens), ",".join(sorted(tags)) or "-"),
            file=sys.stderr)
    if len(keys) != COUNT:
        raise SystemExit("duplicate board under rotation or reflection")
    if ideas_of(4, {int(n): int(c) for n, c in entries[0]["givens"]},
                [int(c) for c in entries[0]["solution"]]):
        raise SystemExit("board 1 must use no idea")
    positions = [p for p, _ in schedule]
    if set(tag for _, tag in schedule) != set(IDEA_TAGS):
        raise SystemExit("not every idea is introduced")
    if any(b - a > 12 for a, b in zip(positions, positions[1:])) or positions[0] > 12:
        raise SystemExit("an idea gap is longer than 12 boards")
    if positions[0] not in (2, 3):
        raise SystemExit("the first new idea arrives on board %d, not 2 or 3" % positions[0])
    if positions[-1] < COUNT - 12:
        raise SystemExit("the last idea arrives before board %d" % (COUNT - 12))
    failures = breather_failures(scores, sides)
    if failures:
        raise SystemExit("breather rule not met: " + "; ".join(failures))
    spikes = [i + 1 for i in range(len(scores)) if is_spike(scores, i)]
    if spikes:
        raise SystemExit("ramp spikes at boards %s" % spikes)
    print("idea schedule (board -> new idea):", file=sys.stderr)
    for pos, tag in schedule:
        print("  %3d  %s" % (pos, tag), file=sys.stderr)
    minutes = {4: 2, 5: 4, 6: 7}
    total_minutes = sum(minutes[s] for s in sides)
    print("sizes: 4x4=%d 5x5=%d 6x6=%d  estimated minutes=%d"
          % (sides.count(4), sides.count(5), sides.count(6), total_minutes), file=sys.stderr)
    print("breathers: %s" % (", ".join(str(b) for b in BREATHERS)), file=sys.stderr)


def render(entries: list) -> str:
    body = ",\n".join(json.dumps(e, separators=(",", ":"), ensure_ascii=False) for e in entries)
    return (
        "extends RefCounted\n"
        "## %d original number-path puzzles, in idea order (see tools/levelgen/hidato-walk.py).\n"
        "## \"solution\" records number -> cell order, never used by gameplay.\n"
        "## Entries without \"size\" are 4x4.\n" % len(entries)
        + "const COUNT: int = %d\n" % len(entries)
        + "const FIXTURES: Array = [\n" + body + "\n]\n"
        "static func make(index: int) -> Dictionary:\n"
        "    var raw: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]\n"
        "    return {\"name\": raw[\"name\"], \"size\": int(raw.get(\"size\", 4)), "
        "\"givens\": raw[\"givens\"].duplicate(true), \"solution\": raw[\"solution\"].duplicate(true)}\n"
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


FRESH_DEFAULT = 20
FRESH_SIDES = (4, 5, 6)                 # sizes cycle so every band is represented
FRESH_TARGET = {4: 8, 5: 10, 6: 11}     # clue counts near the middle of the shipped schedule
FRESH_POS = COUNT + 1                   # every idea allowed, none required (no schedule)


def shipped_boards() -> tuple:
    """Canonical keys and names of the shipped boards, read from the factory file only."""
    keys: set = set()
    names: set = set()
    for line in FACTORY.read_text(encoding="utf-8").splitlines():
        if line.startswith('{"name"'):
            entry = json.loads(line.rstrip(","))
            side = int(entry.get("size", 4))
            givens = {int(num): int(cell) for num, cell in entry["givens"]}
            keys.add((side, canonical(side, givens)))
            names.add(entry["name"])
    if len(keys) != COUNT:
        raise SystemExit("could not read the %d shipped boards" % COUNT)
    return keys, names


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Ridgeway Stile", "Hushed Terrace", "Moss Stairway", "Foxglove Climb", "Kestrel Brow",
    "Blackthorn Lane", "Drovers Ridge", "Heath Crossing", "Turnstile Hill", "Scree Path",
    "Dew Pasture", "Upland Track", "Hollow Stile", "Larch Ascent", "Stony Brow",
    "Bracken Rise", "Winding Cairn", "Shepherd Stile", "Gate Spiral", "Chalk Ascent",
    "Summer Scarp", "Lark Brae", "Ferny Scarp", "Cliff Garden", "Harebell Bank",
    "Tor Lantern", "Coombe Path", "Dales Stair", "Moorland Loop", "Hilltop Gate",
    "Limestone Walk", "Hazel Brow", "Cairn Stair", "Nettle Brae", "Sundial Brow",
    "Juniper Scarp", "Pebble Crest", "Gentian Rise", "Ash Crest", "Thrush Brae",
    "Crow Scarp", "Barley Brow", "Plover Crest", "Old Packway", "Pilgrim Brae",
    "Corrie Walk", "Wether Hill", "Kestrel Scarp", "Kite Crest", "Oakwood Rise",
    "Scarlet Brae", "Quarry Brow", "Mistral Stair", "Glen Ascent", "Mossy Scarp",
    "Lantern Brae", "Gorse Crest", "Lilac Brow", "Otter Scarp", "Hazel Crest",
    "Rowan Brae", "Heather Rise", "Dove Brow", "Thistle Scarp", "Bell Crest",
    "Summit Lantern", "Foxhill Brae", "Cloud Stair", "Bilberry Walk", "Sparrow Brow",
]


def build_fresh(seed: int, count: int, shipped_keys: set, shipped_names: set) -> list:
    """Up to `count` new boards from `seed`, built with try_board() and the shipped checks.

    Stops early (fewer boards returned) when a board cannot be built in 3000 tries."""
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    rng = random.Random(seed)
    pool = [name for name in FRESH_NAMES if name not in shipped_names]
    if len(pool) < count:
        raise SystemExit("not enough unused fresh names: need %d, have %d" % (count, len(pool)))
    banned = set(shipped_keys)
    boards: list = []
    for k in range(count):
        side = FRESH_SIDES[k % len(FRESH_SIDES)]
        made = None
        for _ in range(3000):
            trial = try_board(FRESH_POS, side, rng, FRESH_TARGET[side])
            if trial is None:
                continue
            path, givens = trial
            key = (side, canonical(side, givens))
            if key in banned:
                continue
            made = (path, givens, key)
            break
        if made is None:
            print("could not build fresh board %d (%dx%d)" % (k + 1, side, side), file=sys.stderr)
            break
        path, givens, key = made
        banned.add(key)
        boards.append({"name": pool[k], "size": side,
                       "givens": [[num, givens[num]] for num in sorted(givens)],
                       "solution": path})
        print("fresh %3d %-18s %dx%d clues=%2d" % (k + 1, pool[k], side, side, len(givens)),
              file=sys.stderr)
    return boards


def verify_fresh(boards: list, shipped_keys: set, shipped_names: set) -> tuple:
    """(verified, shipped_duplicates): unique solution, real king path, not a shipped
    board under rotation or reflection, unique among the fresh boards, unused name."""
    verified = 0
    shipped_duplicates = 0
    keys: set = set()
    names: set = set()
    for entry in boards:
        side = int(entry["size"])
        givens = {int(num): int(cell) for num, cell in entry["givens"]}
        path = [int(c) for c in entry["solution"]]
        key = (side, canonical(side, givens))
        if key in shipped_keys:
            shipped_duplicates += 1
            continue
        if key in keys or entry["name"] in names or entry["name"] in shipped_names:
            continue
        if count_solutions(side, givens, 2) != 1 or not path_matches(side, path, givens):
            continue
        keys.add(key)
        names.add(entry["name"])
        verified += 1
    return verified, shipped_duplicates


def option(argv: list, flag: str, default: str | None = None) -> str | None:
    if flag not in argv:
        return default
    index = argv.index(flag)
    if index + 1 >= len(argv):
        raise SystemExit("%s needs a value" % flag)
    return argv[index + 1]


def fresh_main(argv: list) -> int:
    started = time.monotonic()
    seed = int(option(argv, "--fresh"))
    count = int(option(argv, "--count", str(FRESH_DEFAULT)))
    out = option(argv, "--out")
    shipped_keys, shipped_names = shipped_boards()
    boards = build_fresh(seed, count, shipped_keys, shipped_names)
    verified, shipped_duplicates = verify_fresh(boards, shipped_keys, shipped_names)
    if out is not None:
        Path(out).write_text(json.dumps(boards, ensure_ascii=False, indent=1), encoding="utf-8")
    seconds = time.monotonic() - started
    print("FRESH hidato-walk seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (seed, len(boards), verified, shipped_duplicates, seconds))
    return 0 if len(boards) == verified == count and shipped_duplicates == 0 else 1


def main() -> None:
    if "--fresh" in sys.argv:
        sys.exit(fresh_main(sys.argv))
    entries, scores, sides = build()
    verify(entries, scores, sides)
    output = render(entries)
    if "--write" in sys.argv:
        FACTORY.write_text(output, encoding="utf-8")
        print("wrote " + str(FACTORY), file=sys.stderr)
    else:
        sys.stdout.write(output)


if __name__ == "__main__":
    main()
