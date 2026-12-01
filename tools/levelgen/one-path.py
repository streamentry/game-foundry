#!/usr/bin/env python3
"""One Path level generator and verifier: 190 authored Euler-trail boards (stdlib only, fixed seed).

Each board is a set of dots and lines with a reference trail that uses every line once.
Boards follow an idea schedule (INTRO): board 1 is the smallest board, and each later board
adds at most one idea the player has not met. Idea tags are computed from the board data by
ideas_of(); the GDScript mirror is games/one-path/scripts/level_plan.gd ideas_in(). Keep them
equal. Breathers (9, 18, ..., 189) are easier than the mean of the 4 boards before them with
the 4 boards before them, and easier than the board after.

Usage (from the repository root):
  python3 tools/levelgen/one-path.py                 # print the schedule, checks and runway
  python3 tools/levelgen/one-path.py --write         # rewrite games/one-path/scripts/graph_factory.gd

The checks here repeat tests/test_level_plan.gd, tests/test_breathers.gd,
tests/test_levels.gd and tests/test_level_symmetry.gd, so --write cannot ship a bad list.
"""
import argparse
import collections
import itertools
import json
import math
import random
import sys
import time
from pathlib import Path

SEED = 20261129
N = 190
MAX_GAP = 12
TEST_AFTER_INTRO = 2
BREATHER_STEP = 9
SCORE_PER_IDEA = 2
MIN_DOT_GAP = 0.19
EDGE_MIN, EDGE_MAX = 0.25, 0.80
DOT_CLEARANCE = 0.10
BOUNDS = (0.12, 0.88)
MIN_SPAN = 0.55
EDGE_TRIES = 300
CANDIDATES = 40

# Board 1 is fixed: the smallest board, a closed square (idea: "closed").
FIRST_BOARD = {"points": [[0.18, 0.22], [0.78, 0.22], [0.78, 0.78], [0.18, 0.78]],
               "trail": [0, 1, 2, 3, 0]}

# Board (1-based) -> the one idea it introduces.
INTRO = {
    2: "open",
    4: "dead_end",
    6: "dots5",
    8: "lines6",
    19: "crossing",
    31: "hub",
    42: "dots6",
    53: "lines7",
    65: "bridge",
    77: "lines8",
    88: "lines9",
    100: "lines10",
    111: "dots7",
    123: "lines11",
    134: "lines12",
    146: "dots8",
    157: "lines13",
    169: "lines14",
    179: "lines15",
}

IDEA_NAMES = {
    "closed": "a closed circuit: every dot has an even number of lines, so any dot can start",
    "open": "an open trail: two dots have an odd number of lines, so you start at one of them",
    "dead_end": "a dead end: a dot with one line, where the trail must start or finish",
    "hub": "a dot with four lines: the trail must pass through it twice",
    "bridge": "a bridge line between two loops: save it for last or a loop is left behind",
    "crossing": "two lines cross with no dot at the crossing, which is never a turn",
    "dots5": "five or more dots",
    "dots6": "six or more dots",
    "dots7": "seven or more dots",
    "dots8": "eight dots, the most the letter buttons allow",
}
for _k in range(6, 16):
    IDEA_NAMES["lines%d" % _k] = "%d or more lines" % _k

PREFIXES = ["Lantern", "Orchard", "Harbor", "Meadow", "Garden", "Willow", "Copper",
            "Pebble", "Thistle", "Juniper", "Harvest", "Bramble", "Fountain",
            "Lighthouse", "Kettle", "Cedar", "Silver", "Honey", "Sparrow"]
SUFFIXES = ["walk", "ring", "gate", "lane", "knot", "yard", "loop", "path", "bridge", "field"]

TIPS_ODD = [
    "Start at one of the highlighted end dots.",
    "Only the highlighted dots can begin this trail.",
    "Begin at a highlighted dot. The other one is where you finish.",
    "The highlighted dots mark where an open trail can start and end.",
]
TIPS_EVEN = [
    "Every dot has an even number of lines, so any dot can start.",
    "A loop can finish where it began.",
    "Trace carefully: a line can only be used once.",
    "You may revisit dots, but each line still gets exactly one trip.",
]


# ---------------------------------------------------------------- schedule

def is_breather(p: int) -> bool:
    return p % BREATHER_STEP == 0 and p <= N


def dots_of(p: int) -> int:
    return 4 + sum(1 for q, tag in INTRO.items() if q <= p and tag.startswith("dots"))


def line_base(p: int):
    """Line count the board band is built around, or None before the first line step."""
    base = None
    for q, tag in INTRO.items():
        if q <= p and tag.startswith("lines"):
            base = int(tag[5:])
    return base


def lines_range(p: int) -> tuple:
    if p == 1:
        return (4, 4)
    base = line_base(p)
    if base is None:
        return (4, 5)
    if is_breather(p):
        n = dots_of(p)
        return (max(base - 2, n), max(base - 1, n))
    return (base, base)


def follow_boards(q: int) -> list:
    """The two boards that must use an idea introduced on board q: the next two that are
    not breathers (a breather may drop back below a new line count on purpose)."""
    out = []
    p = q + 1
    while len(out) < TEST_AFTER_INTRO and p <= N:
        if not is_breather(p):
            out.append(p)
        p += 1
    return out


def required_tags(p: int) -> set:
    """Ideas introduced on earlier boards that board p must still use."""
    need = set()
    for q, tag in INTRO.items():
        if p in follow_boards(q):
            need.add(tag)
    return need


def allowed_tags(p: int) -> set:
    allowed = {"closed"}
    for q, tag in INTRO.items():
        if q <= p:
            allowed.add(tag)
    return allowed


def name_of(i: int) -> str:
    return "%s %s" % (PREFIXES[i % len(PREFIXES)], SUFFIXES[i % len(SUFFIXES)])


# ---------------------------------------------------------------- geometry

def seg_point_distance(a: tuple, b: tuple, p: tuple) -> float:
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    length_sq = dx * dx + dy * dy
    t = 0.0 if length_sq == 0 else max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - ay) * dy) / length_sq))
    return math.hypot(p[0] - (ax + t * dx), p[1] - (ay + t * dy))


def segments_cross(a: tuple, b: tuple, c: tuple, d: tuple) -> bool:
    def orient(p: tuple, q: tuple, r: tuple) -> float:
        return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    return (orient(c, d, a) * orient(c, d, b) < 0) and (orient(a, b, c) * orient(a, b, d) < 0)


def sample_layout(rng: random.Random, n: int) -> list:
    for _ in range(4000):
        pts = []
        tries = 0
        while len(pts) < n and tries < 2000:
            tries += 1
            p = (round(rng.uniform(*BOUNDS), 2), round(rng.uniform(*BOUNDS), 2))
            if all(math.dist(p, q) >= MIN_DOT_GAP for q in pts):
                pts.append(p)
        if len(pts) < n:
            continue
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        if max(xs) - min(xs) < MIN_SPAN or max(ys) - min(ys) < MIN_SPAN:
            continue
        return pts
    raise RuntimeError("could not sample a layout for %d dots" % n)


def candidate_edges(pts: list) -> list:
    n = len(pts)
    result = []
    for i, j in itertools.combinations(range(n), 2):
        if not EDGE_MIN <= math.dist(pts[i], pts[j]) <= EDGE_MAX:
            continue
        if all(seg_point_distance(pts[i], pts[j], pts[k]) >= DOT_CLEARANCE
               for k in range(n) if k not in (i, j)):
            result.append((i, j))
    return result


def _transform(p: tuple, t: int) -> tuple:
    x, y = p
    return [(x, y), (y, 1.0 - x), (1.0 - x, 1.0 - y), (1.0 - y, x),
            (1.0 - x, y), (x, 1.0 - y), (y, x), (1.0 - y, 1.0 - x)][t]


def _pkey(p: tuple) -> str:
    return "%.4f,%.4f" % (round(p[0], 4) + 0.0, round(p[1], 4) + 0.0)


def geo_key(pts: list, edges: list) -> tuple:
    """Smallest edge set over the eight symmetries of the unit square (as the GDScript test)."""
    best = None
    for t in range(8):
        moved = [_transform(p, t) for p in pts]
        form = tuple(sorted(tuple(sorted((_pkey(moved[a]), _pkey(moved[b])))) for a, b in edges))
        if best is None or form < best:
            best = form
    return best


# ---------------------------------------------------------------- graph facts

def degrees(n: int, edges: list) -> list:
    deg = [0] * n
    for a, b in edges:
        deg[a] += 1
        deg[b] += 1
    return deg


def connected(n: int, edges: list, skip: int = -1) -> bool:
    adj = [[] for _ in range(n)]
    for k, (a, b) in enumerate(edges):
        if k != skip:
            adj[a].append(b)
            adj[b].append(a)
    seen = {0}
    stack = [0]
    while stack:
        u = stack.pop()
        for v in adj[u]:
            if v not in seen:
                seen.add(v)
                stack.append(v)
    return len(seen) == n


def graph_valid(n: int, edges: list) -> bool:
    """Mirror of trail_rules.graph_valid."""
    if n < 2 or not edges:
        return False
    keys = {tuple(sorted(e)) for e in edges}
    if len(keys) != len(edges) or any(a == b for a, b in edges):
        return False
    if not connected(n, edges):
        return False
    odd = sum(1 for d in degrees(n, edges) if d % 2 == 1)
    return odd in (0, 2)


def bridges(n: int, edges: list) -> list:
    found = []
    for k, (a, b) in enumerate(edges):
        if not connected(n, edges, skip=k):
            found.append(k)
    return found


def has_crossing(pts: list, edges: list) -> bool:
    for (a, b), (c, d) in itertools.combinations(edges, 2):
        if len({a, b, c, d}) < 4:
            continue
        if segments_cross(pts[a], pts[b], pts[c], pts[d]):
            return True
    return False


def ideas_of(n: int, pts: list, edges: list) -> list:
    """Mirror of level_plan.gd ideas_in(): idea tags computed from the board data."""
    deg = degrees(n, edges)
    odd = sum(1 for d in deg if d % 2 == 1)
    tags = ["closed" if odd == 0 else "open"]
    if min(deg) == 1:
        tags.append("dead_end")
    if max(deg) >= 4:
        tags.append("hub")
    for k in bridges(n, edges):
        a, b = edges[k]
        if deg[a] >= 2 and deg[b] >= 2:
            tags.append("bridge")
            break
    if has_crossing(pts, edges):
        tags.append("crossing")
    for k in (5, 6, 7, 8):
        if n >= k:
            tags.append("dots%d" % k)
    for k in range(6, 16):
        if len(edges) >= k:
            tags.append("lines%d" % k)
    return tags


def score_of(n: int, pts: list, edges: list) -> int:
    """Difficulty: lines plus SCORE_PER_IDEA for each idea the board uses."""
    return len(edges) + SCORE_PER_IDEA * len(ideas_of(n, pts, edges))


def euler_trail(n: int, edges: list) -> list:
    adj = [[] for _ in range(n)]
    for k, (a, b) in enumerate(edges):
        adj[a].append((b, k))
        adj[b].append((a, k))
    odd = [i for i in range(n) if len(adj[i]) % 2 == 1]
    start = odd[0] if odd else 0
    ptr = [0] * n
    used = [False] * len(edges)
    stack = [start]
    circuit = []
    while stack:
        v = stack[-1]
        while ptr[v] < len(adj[v]) and used[adj[v][ptr[v]][1]]:
            ptr[v] += 1
        if ptr[v] == len(adj[v]):
            circuit.append(stack.pop())
        else:
            w, k = adj[v][ptr[v]]
            used[k] = True
            stack.append(w)
    circuit.reverse()
    return circuit


def replay(n: int, edges: list, trail: list) -> bool:
    """Mirror of trail_rules.attempt/complete for a whole reference trail."""
    eset = {tuple(sorted(e)) for e in edges}
    odd = sum(1 for d in degrees(n, edges) if d % 2 == 1)
    deg = degrees(n, edges)
    odd_nodes = [i for i in range(n) if deg[i] % 2 == 1]
    if odd == 2 and trail[0] not in odd_nodes:
        return False
    used = set()
    for a, b in zip(trail, trail[1:]):
        key = tuple(sorted((a, b)))
        if key not in eset or key in used:
            return False
        used.add(key)
    return used == eset


def signature(n: int, edges: list) -> tuple:
    deg = degrees(n, edges)
    return (tuple(sorted(deg)), tuple(sorted(tuple(sorted((deg[a], deg[b]))) for a, b in edges)))


# ---------------------------------------------------------------- generation

def candidates_for(rng: random.Random, p: int, seen: set, allowed: set, required: set,
                   new_tag, want: int, tries_per_layout: int = EDGE_TRIES) -> list:
    n = dots_of(p)
    lo, hi = lines_range(p)
    out = []
    layouts = 0
    while len(out) < want and layouts < 4000:
        layouts += 1
        try:
            pts = sample_layout(rng, n)
        except RuntimeError:
            continue
        cands = candidate_edges(pts)
        if len(cands) < lo:
            continue
        for _ in range(tries_per_layout):
            m = rng.randint(lo, min(hi, len(cands)))
            if m < lo:
                break
            edges = sorted(rng.sample(cands, m))
            if not graph_valid(n, edges):
                continue
            tags = set(ideas_of(n, pts, edges))
            if not tags <= allowed or not required <= tags:
                continue
            if new_tag is not None and new_tag not in tags:
                continue
            key = geo_key(pts, edges)
            if key in seen:
                continue
            out.append((pts, edges, key))
            if len(out) >= want:
                break
    return out


def build() -> list:
    rng = random.Random(SEED)
    boards = []
    seen = set()
    sigs = collections.Counter()
    # Board 1 is fixed.
    first_pts = [tuple(p) for p in FIRST_BOARD["points"]]
    first_trail = list(FIRST_BOARD["trail"])
    first_edges = sorted({tuple(sorted((first_trail[i], first_trail[i + 1])))
                          for i in range(len(first_trail) - 1)})
    assert graph_valid(4, first_edges) and replay(4, first_edges, first_trail)
    seen.add(geo_key(first_pts, first_edges))
    boards.append({"pts": first_pts, "edges": first_edges, "trail": first_trail, "n": 4})
    sigs[signature(4, first_edges)] += 1

    for p in range(2, N + 1):
        new_tag = INTRO.get(p)
        allowed = allowed_tags(p)
        required = required_tags(p)
        breather = is_breather(p)
        n = dots_of(p)
        prev = boards[-1]
        prev_score = None
        prev_sig = signature(prev["n"], prev["edges"])
        if p - 1 >= 1 and is_breather(p - 1):
            prev_score = score_of(prev["n"], prev["pts"], prev["edges"])
        last4 = []
        if breather:
            for q in range(p - 4, p):
                last4.append(score_of(boards[q - 1]["n"], boards[q - 1]["pts"], boards[q - 1]["edges"]))
        found = candidates_for(rng, p, seen, allowed, required, new_tag,
                               CANDIDATES * (60 if breather else 5),
                               EDGE_TRIES * (20 if breather else 1))
        scored = []
        for pts, edges, key in found:
            s = score_of(n, pts, edges)
            if prev_score is not None and s <= prev_score:
                continue
            if breather and not (4 * s < sum(last4)):
                continue
            sig = signature(n, edges)
            same_as_prev = prev_sig is not None and sig == prev_sig
            scored.append((s, same_as_prev, sigs[sig], rng.random(), pts, edges, key))
        if not scored:
            raise SystemExit("no board for %d (dots %d, lines %s, new %s, prior %s, found %d)"
                             % (p, n, lines_range(p), new_tag, last4, len(found)))
        # Breathers: easiest first. Other boards: a different topology from the board
        # before when the pool allows, then the hardest, then the least used topology.
        if breather:
            scored.sort(key=lambda t: (t[0], t[1], t[2], t[3]))
        else:
            scored.sort(key=lambda t: (t[1], -t[0], t[2], t[3]))
        _, _, _, _, pts, edges, key = scored[0]
        trail = euler_trail(n, edges)
        if not replay(n, edges, trail):
            raise SystemExit("reference trail failed for board %d" % p)
        seen.add(key)
        sigs[signature(n, edges)] += 1
        boards.append({"pts": pts, "edges": edges, "trail": trail, "n": n})
    return boards


# ---------------------------------------------------------------- verification

def verify(boards: list) -> dict:
    failures = []
    tags = []
    scores = []
    for index, b in enumerate(boards):
        p = index + 1
        n, pts, edges = b["n"], b["pts"], b["edges"]
        if not graph_valid(n, edges) or not replay(n, edges, b["trail"]):
            failures.append("board %d is not a valid trail" % p)
        if len(set(b["trail"])) != len(set(range(n))) and n != len(set(b["trail"])):
            failures.append("board %d does not use every dot" % p)
        t = ideas_of(n, pts, edges)
        tags.append(t)
        scores.append(score_of(n, pts, edges))
        for tag in t:
            if tag not in IDEA_NAMES:
                failures.append("board %d idea %s has no name" % (p, tag))
        if not set(t) <= allowed_tags(p):
            failures.append("board %d uses an idea before its introduction: %s"
                            % (p, sorted(set(t) - allowed_tags(p))))
        if p != 1 and not required_tags(p) <= set(t):
            failures.append("board %d drops an idea from board %d" % (p, p - 1))

    fewest = min(len(t) for t in tags)
    if len(tags[0]) != fewest:
        failures.append("board 1 does not have the fewest ideas")

    seen = set()
    intros = []
    for index, t in enumerate(tags):
        fresh = [tag for tag in t if tag not in seen]
        if len(fresh) > 1:
            failures.append("board %d adds %d ideas at once: %s" % (index + 1, len(fresh), fresh))
        if fresh:
            intros.append((index + 1, fresh[0]))
        seen.update(t)
    if [(b, tag) for b, tag in intros if b != 1] != sorted(INTRO.items()):
        failures.append("introduced ideas do not match INTRO")
    if intros and intros[0][0] > MAX_GAP:
        failures.append("first idea after board %d" % MAX_GAP)
    for (a, _), (b, _) in zip(intros, intros[1:]):
        if b - a > MAX_GAP:
            failures.append("idea gap before board %d is %d" % (b, b - a))
    if intros[-1][0] < N - MAX_GAP:
        failures.append("last idea at board %d, before board %d" % (intros[-1][0], N - MAX_GAP))
    for b, tag in intros:
        if b == 1:
            continue
        for follow in follow_boards(b):
            if tag not in tags[follow - 1]:
                failures.append("idea %s from board %d unused on board %d" % (tag, b, follow))

    # Breathers: below the mean of the 4 boards before them, and below the board after.
    breathers = []
    for p in range(BREATHER_STEP, N + 1, BREATHER_STEP):
        i = p - 1
        before = scores[max(0, i - 4):i]
        ok = len(before) == 4 and 4 * scores[i] < sum(before) and (i + 1 >= N or scores[i] < scores[i + 1])
        if not ok:
            failures.append("board %d is not a breather (score %d)" % (p, scores[i]))
        breathers.append("%d:%d" % (p, scores[i]))
    easier = sum(1 for s in scores if s < scores[0])
    if easier > 2:
        failures.append("board 1 is not among the 3 easiest")

    names = [name_of(i) for i in range(N)]
    if len(set(names)) != N:
        failures.append("names are not unique")
    keys = set()
    for index, b in enumerate(boards):
        k = geo_key(b["pts"], b["edges"])
        if k in keys:
            failures.append("board %d duplicates an earlier board" % (index + 1))
        keys.add(k)

    minutes = [minutes_of(len(b["edges"])) for b in boards]
    return {"failures": failures, "tags": tags, "intros": intros, "scores": scores,
            "breathers": breathers, "minutes": minutes, "names": names}


def minutes_of(lines: int) -> int:
    """Runway estimate per board (DESIGN.md, Content runway)."""
    if lines <= 6:
        return 2
    if lines <= 9:
        return 3
    if lines <= 12:
        return 4
    if lines <= 15:
        return 5
    if lines <= 18:
        return 6
    return 7


# ---------------------------------------------------------------- output

def gd_entry(b: dict, index: int) -> str:
    points = ",".join("[%.2f,%.2f]" % xy for xy in b["pts"])
    trail = ",".join(str(v) for v in b["trail"])
    odd = sum(1 for d in degrees(b["n"], b["edges"]) if d % 2 == 1)
    tips = TIPS_ODD if odd == 2 else TIPS_EVEN
    return ('    {"name": "%s", "tip": "%s",\n     "points": [%s], "trail": [%s]}'
            % (name_of(index), tips[index % len(tips)], points, trail))


FACTORY_HEAD = """extends RefCounted
## %d original, authored Euler-trail graphs. All geometry is independent
## of screen size. Edges are obtained from reference trails (not scripted wins).
## Generated by tools/levelgen/one-path.py; the idea schedule is in DESIGN.md, Level plan.

const COUNT: int = %d
const SCHEMES: Array = [
"""

FACTORY_TAIL = """
]


static func make(index: int) -> Dictionary:
    var source: Dictionary = SCHEMES[clampi(index, 0, COUNT - 1)]
    var nodes := PackedVector2Array()
    for coords in source["points"]:
        nodes.append(Vector2(coords[0], coords[1]))
    var edges: Array = []
    var proof: Array = source["trail"]
    for i in range(proof.size() - 1):
        edges.append([int(proof[i]), int(proof[i + 1])])
    return {"name": source["name"], "tip": source["tip"], "nodes": nodes, "edges": edges}


static func reference_trail(index: int) -> Array:
    return SCHEMES[clampi(index, 0, COUNT - 1)]["trail"].duplicate()
"""


def render(boards: list) -> str:
    body = ",\n".join(gd_entry(b, i) for i, b in enumerate(boards))
    return FACTORY_HEAD % (N, N) + body + FACTORY_TAIL


def report(result: dict) -> None:
    lines = ["ideas (board: new idea):"]
    for b, tag in result["intros"]:
        lines.append("  %3d: %-10s %s" % (b, tag, IDEA_NAMES[tag]))
    lines.append("breathers (board:score): " + " ".join(result["breathers"]))
    lines.append("runway: %d boards, %d minutes (%.1f hours)"
                 % (N, sum(result["minutes"]), sum(result["minutes"]) / 60.0))
    for start in range(0, N, 10):
        block = result["minutes"][start:start + 10]
        lines.append("  boards %3d-%3d: %3d min" % (start + 1, min(start + 10, N), sum(block)))
    lines.append("checks: %s" % ("PASS" if not result["failures"] else "FAIL"))
    for f in result["failures"]:
        lines.append("  FAIL: " + f)
    sys.stderr.write("\n".join(lines) + "\n")


# ---------------------------------------------------------------- fresh boards

# Every tag ideas_of() can return, so a fresh board is not limited by the schedule.
ANY_TAG = {"closed", "open", "dead_end", "hub", "bridge", "crossing",
           "dots5", "dots6", "dots7", "dots8"} | {"lines%d" % k for k in range(6, 16)}


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Hedge Loop", "Stile Walk", "Wicket Path", "Mill Stream", "Rowan Ring",
    "Chapel Path", "Thatch Yard", "Clover Knot", "Otter Bridge", "Foxglove Field",
    "Mossy Gate", "Pilgrim Ring", "Ferry Knot", "Quarry Loop", "Beacon Walk",
    "Sundial Path", "Larkspur Field", "Lamplight Lane", "Bluebell Bridge", "Hazel Knot",
    "Dovecote Ring", "Ivy Gate", "Fern Loop", "Pond Bridge", "Heather Path",
    "Brook Yard", "Cobble Walk", "Trellis Gate", "Thrush Field", "Harrow Ring",
    "Nettle Bridge", "Almond Knot", "Plum Walk", "Quince Loop", "Chalk Path",
    "Shingle Yard", "Gull Gate", "Rowboat Field", "Anchor Ring", "Tidemill Bridge",
    "Driftwood Path", "Cairn Loop", "Sheep Gate", "Lavender Walk", "Beech Knot",
    "Tallow Field", "Walnut Yard", "Crocus Bridge", "Sedge Ring", "Kestrel Gate",
    "Marsh Loop", "Gull Ledge", "Cider Path", "Hollyhock Bridge", "Acorn Field",
    "Parsley Walk", "Cloister Ring", "Nutmeg Gate", "Heron Yard", "Teasel Loop",
    "Plover Bridge", "Oakum Path", "Rowan Stair", "Mistletoe Walk", "Wren Field",
]


def fresh_boards(seed: int, count: int) -> tuple:
    """New boards from `seed` with the same candidate builder. Returns (boards, attempts).
    Fresh boards do not follow the shipped schedule (INTRO, breathers), so only the per-board
    checks of verify_fresh() apply to them."""
    rng = random.Random(seed)
    seen = {geo_key(b["pts"], b["edges"]) for b in build()}
    out = []
    attempts = 0
    while len(out) < count and attempts < count * 40:
        attempts += 1
        p = rng.randint(2, N)
        found = candidates_for(rng, p, seen, ANY_TAG, set(), None, 1)
        if not found:
            continue
        pts, edges, key = found[0]
        seen.add(key)
        n = dots_of(p)
        out.append({"pts": pts, "edges": edges, "trail": euler_trail(n, edges), "n": n})
    return out, attempts


def verify_fresh(boards: list, shipped: set) -> list:
    """Per-board problems as (board number, text). A board with no problem is verified."""
    problems = []
    keys = set()
    for index, b in enumerate(boards, start=1):
        n, pts, edges, trail = b["n"], b["pts"], b["edges"], b["trail"]
        if not graph_valid(n, edges) or not replay(n, edges, trail):
            problems.append((index, "not a valid trail"))
        if set(trail) != set(range(n)):
            problems.append((index, "does not use every dot"))
        k = geo_key(pts, edges)
        if k in shipped:
            problems.append((index, "equals a shipped board"))
        if k in keys:
            problems.append((index, "duplicates an earlier fresh board"))
        keys.add(k)
    return problems


def fresh_main(seed: int, count: int, out) -> int:
    started = time.perf_counter()
    if seed == SEED:
        raise SystemExit("--fresh seed must differ from the shipped seed %d" % SEED)
    if out is not None and (Path(__file__).resolve().parents[2] / "games") in Path(out).resolve().parents:
        raise SystemExit("--out must not point into games/")
    shipped = {geo_key(b["pts"], b["edges"]) for b in build()}
    boards, _ = fresh_boards(seed, count)
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates")
        return 1
    shipped_names = {name_of(i) for i in range(N)}
    name_pool = [name for name in FRESH_NAMES if name not in shipped_names]
    if len(name_pool) < len(boards):
        print("not enough unused fresh names: need %d, have %d" % (len(boards), len(name_pool)))
        return 1
    for board, name in zip(boards, name_pool):
        board["name"] = name
    problems = verify_fresh(boards, shipped)
    verified = len(boards) - len({number for number, _ in problems})
    shipped_duplicates = sum(1 for b in boards if geo_key(b["pts"], b["edges"]) in shipped)
    seconds = time.perf_counter() - started
    if out is not None and not problems and len(boards) == count:
        payload = [{"name": b["name"], "n": b["n"], "points": [list(p) for p in b["pts"]],
                    "edges": [list(e) for e in b["edges"]], "trail": b["trail"]} for b in boards]
        Path(out).write_text(json.dumps({"slug": "one-path", "seed": seed, "boards": payload},
                                        indent=1), encoding="utf-8")
    print("FRESH one-path seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f" % (
        seed, len(boards), verified, shipped_duplicates, seconds))
    return 0 if len(boards) == verified == count and shipped_duplicates == 0 else 1


def main(argv: list) -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true",
                        help="rewrite games/one-path/scripts/graph_factory.gd")
    parser.add_argument("--fresh", type=int, metavar="SEED",
                        help="make new boards from SEED instead of the shipped plan")
    parser.add_argument("--count", type=int, default=20, help="boards for --fresh (default 20)")
    parser.add_argument("--out", metavar="PATH", help="--fresh only: write the boards as JSON here")
    args = parser.parse_args(argv)
    if args.fresh is not None:
        if args.write:
            parser.error("--fresh does not write graph_factory.gd")
        raise SystemExit(fresh_main(args.fresh, args.count, args.out))

    boards = build()
    result = verify(boards)
    report(result)
    if result["failures"]:
        raise SystemExit(1)
    if args.write:
        target = Path(__file__).resolve().parents[2] / "games/one-path/scripts/graph_factory.gd"
        target.write_text(render(boards))
        sys.stderr.write("wrote %s\n" % target)
    else:
        sys.stderr.write("dry run: add --write to rewrite graph_factory.gd\n")


if __name__ == "__main__":
    main(sys.argv[1:])
