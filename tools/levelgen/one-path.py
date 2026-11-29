#!/usr/bin/env python3
"""One Path level generator: new levels as Euler-trail graphs.

Stdlib only, fixed seed, deterministic. For each new level it:
  1. samples dot positions and a simple graph that is connected, uses every
     dot, has 0 or 2 odd-degree dots (so an Euler trail exists), keeps every
     line clear of unrelated dots and keeps crossings few;
  2. rejects any graph isomorphic to an earlier level (the existing levels
     included), so no two levels are the same puzzle;
  3. enumerates the trails exhaustively and counts them (capped, flagged);
  4. replays a reference trail through a mirror of trail_rules.gd.

Usage:
  python3 tools/levelgen/one-path.py                  # print GDScript entries
  python3 tools/levelgen/one-path.py --write FILE     # splice into graph_factory.gd

--write only runs on the 8-level factory (COUNT = 8); it sets COUNT to 60.
"""
import itertools
import math
import random
import re
import sys
from pathlib import Path

SEED = 20261129
TOTAL = 60
MAX_DOTS = 8              # the UI has eight letter buttons, A-H
MIN_DOT_GAP = 0.19        # board units; about 60 px on a 314 px board
EDGE_MIN, EDGE_MAX = 0.25, 0.80
DOT_CLEARANCE = 0.10      # a line keeps this far from every unrelated dot
BOUNDS = (0.12, 0.88)
MIN_SPAN = 0.55           # layout must use at least this much of the board
TRAIL_LIMIT = 20000

# (first p, last p, dot range, edge range, crossing cap); p counts new levels.
TIERS = [
    (0, 7, (4, 5), (5, 7), 1),
    (8, 17, (5, 6), (6, 9), 2),
    (18, 31, (6, 7), (8, 12), 3),
    (32, 43, (7, 7), (10, 14), 4),
    (44, 51, (8, 8), (12, 17), 4),
]

NAMES = [
    "Lantern walk", "Shallow pond", "Two bridges", "Orchard rows", "Kite string",
    "Stone circle", "Quiet harbor", "Moth loop", "Old mill", "Wind chimes",
    "Tangled vines", "Market square", "Owl perch", "Hollow tree", "Garden gate",
    "River fork", "Snail trail", "Bell tower", "Painted fence", "Clover field",
    "Foggy pier", "Ferry route", "Teapot lane", "Juniper knot", "Sparrow yard",
    "Copper roofs", "Figure eight", "Cobbled spiral", "Lighthouse ring", "Hedge maze",
    "Lantern chain", "Starfish cove", "Winding stair", "Kettle hill", "Pine ridge",
    "Honey road", "Twin lanterns", "Mapmaker's loop", "Glasshouse", "Harvest ring",
    "Dovecote", "Thistle path", "Scarecrow field", "Long shadows", "Crossing tides",
    "Ribbon weave", "Fountain court", "Quilt border", "Orchid steps", "Forked lanterns",
    "Night market", "Grand tour",
]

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


def odd_nodes(n: int, edges: list) -> tuple[list, list]:
    deg = [0] * n
    for a, b in edges:
        deg[a] += 1
        deg[b] += 1
    return [i for i in range(n) if deg[i] % 2 == 1], deg


def connected(n: int, edges: list) -> bool:
    adj = [set() for _ in range(n)]
    for a, b in edges:
        adj[a].add(b)
        adj[b].add(a)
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
    odd, _ = odd_nodes(n, edges)
    return len(odd) in (0, 2)


def replay(n: int, edges: list, trail: list) -> bool:
    """Mirror of trail_rules.attempt/complete for a whole reference trail."""
    eset = {tuple(sorted(e)) for e in edges}
    odd, _ = odd_nodes(n, edges)
    if len(odd) == 2 and trail[0] not in odd:
        return False
    used = set()
    for a, b in zip(trail, trail[1:]):
        key = tuple(sorted((a, b)))
        if key not in eset or key in used:
            return False
        used.add(key)
    return used == eset


def enumerate_trails(n: int, edges: list, limit: int = TRAIL_LIMIT) -> tuple[list, bool]:
    adj = [[] for _ in range(n)]
    for k, (a, b) in enumerate(edges):
        adj[a].append((b, k))
        adj[b].append((a, k))
    odd, _ = odd_nodes(n, edges)
    starts = odd if len(odd) == 2 else list(range(n))
    used = [False] * len(edges)
    path = []
    found = []

    def walk(node: int) -> bool:
        if len(path) == len(edges) + 1:
            found.append(list(path))
            return len(found) >= limit
        for nxt, k in adj[node]:
            if used[k]:
                continue
            used[k] = True
            path.append(nxt)
            stop = walk(nxt)
            path.pop()
            used[k] = False
            if stop:
                return True
        return False

    for s in starts:
        path[:] = [s]
        if walk(s):
            break
    return found, len(found) >= limit


def canonical(n: int, edges: list) -> tuple:
    """Isomorphism-invariant form: permutations only within equal-degree groups."""
    adj = [set() for _ in range(n)]
    for a, b in edges:
        adj[a].add(b)
        adj[b].add(a)
    deg = [len(s) for s in adj]
    groups = {}
    for v in range(n):
        groups.setdefault(deg[v], []).append(v)
    lists = [groups[k] for k in sorted(groups)]
    best = None
    for combo in itertools.product(*[itertools.permutations(g) for g in lists]):
        order = [v for g in combo for v in g]
        pos = {old: new for new, old in enumerate(order)}
        form = tuple(sorted(tuple(sorted((pos[a], pos[b]))) for a, b in edges))
        if best is None or form < best:
            best = form
    return (tuple(sorted(deg)), best)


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
    raise RuntimeError("could not sample a layout")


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


def crossing_count(pts: list, edges: list) -> int:
    return sum(1 for (a, b), (c, d) in itertools.combinations(edges, 2)
               if segments_cross(pts[a], pts[b], pts[c], pts[d]))


def sample_edges(rng: random.Random, n: int, pts: list, m: int, odd_target: int, cap: int) -> list | None:
    cands = candidate_edges(pts)
    if len(cands) < m:
        return None
    for _ in range(600):
        edges = sorted(rng.sample(cands, m))
        if not connected(n, edges):
            continue
        odd, _ = odd_nodes(n, edges)
        if len(odd) != odd_target:
            continue
        if crossing_count(pts, edges) > cap:
            continue
        return edges
    return None


def parse_existing(path: Path) -> list:
    text = path.read_text()
    if "const COUNT: int = 8" not in text:
        raise SystemExit("factory is not at the 8-level state; refusing to regenerate")
    names = re.findall(r'"name": "([^"]*)"', text)
    points = re.findall(r'"points": (\[\[.*?\]\]),', text, re.S)
    trails = re.findall(r'"trail": (\[[^\]]*\])', text)
    if not len(names) == len(points) == len(trails) == 8:
        raise SystemExit("could not parse the 8 existing levels")
    import json
    levels = []
    for name, p, t in zip(names, points, trails):
        pts = [tuple(xy) for xy in json.loads(p)]
        trail = json.loads(t)
        edges = sorted({tuple(sorted((trail[i], trail[i + 1]))) for i in range(len(trail) - 1)})
        levels.append({"name": name, "pts": pts, "trail": trail, "edges": edges})
    return levels


def tier_for(p: int) -> tuple:
    for lo, hi, dots, edge_range, cap in TIERS:
        if lo <= p <= hi:
            return dots, edge_range, cap
    raise ValueError(p)


def _find_level(rng: random.Random, dots: tuple, edge_range: tuple, cap: int, odd_target: int, seen: set) -> tuple | None:
    for _ in range(3000):
        n = rng.randint(*dots)
        m = rng.randint(*edge_range)
        pts = sample_layout(rng, n)
        edges = sample_edges(rng, n, pts, m, odd_target, cap)
        if edges is None or not graph_valid(n, edges):
            continue
        form = canonical(n, edges)
        if form in seen:
            continue
        trails, capped = enumerate_trails(n, edges)
        if not trails or not replay(n, edges, trails[0]):
            continue
        return form, trails, capped, n, edges, pts
    return None


def generate(existing: list) -> list:
    assert len(NAMES) == TOTAL - len(existing) == len(set(NAMES))
    used_names = {lvl["name"] for lvl in existing}
    if used_names & set(NAMES):
        raise SystemExit("a new name collides with an existing level")
    seen = set()
    for lvl in existing:
        n = len(lvl["pts"])
        assert graph_valid(n, lvl["edges"]) and replay(n, lvl["edges"], lvl["trail"])
        seen.add(canonical(n, lvl["edges"]))

    rng = random.Random(SEED)
    created = []
    for p, name in enumerate(NAMES):
        dots, edge_range, cap = tier_for(p)
        preferred = 2 if p % 2 == 0 else 0
        # Small even-degree graphs run out of distinct shapes, so fall back to
        # the other parity rather than repeating a puzzle.
        for odd_target in (preferred, 2 if preferred == 0 else 0):
            found = _find_level(rng, dots, edge_range, cap, odd_target, seen)
            if found is not None:
                break
        else:
            raise RuntimeError("no level found for p=%d" % p)
        form, trails, capped, n, edges, pts = found
        seen.add(form)
        tips = TIPS_ODD if odd_target == 2 else TIPS_EVEN
        created.append({
            "name": name,
            "tip": tips[p % len(tips)],
            "pts": pts,
            "trail": trails[0],
            "edges": edges,
            "trails": len(trails),
            "capped": capped,
            "p": p,
        })
    return created


def gd_entry(lvl: dict) -> str:
    points = ",".join("[%.2f,%.2f]" % xy for xy in lvl["pts"])
    trail = ",".join(str(v) for v in lvl["trail"])
    return ('    {"name": "%s", "tip": "%s",\n     "points": [%s], "trail": [%s]}'
            % (lvl["name"], lvl["tip"], points, trail))


def report(existing: list, created: list) -> None:
    lines = []
    for lvl in created:
        odd, _ = odd_nodes(len(lvl["pts"]), lvl["edges"])
        revisit = len(lvl["trail"]) > len(lvl["pts"])
        lines.append("L%02d %-18s dots=%d lines=%2d odd=%d trails=%s%s revisit=%s" % (
            len(existing) + lvl["p"] + 1, lvl["name"], len(lvl["pts"]), len(lvl["edges"]),
            len(odd), lvl["trails"], "+" if lvl["capped"] else "", revisit))
    sys.stderr.write("\n".join(lines) + "\n")
    sys.stderr.write("verified: %d levels, all graph_valid, reference trails replayed, "
                     "no isomorphic pair (existing included)\n" % (len(existing) + len(created)))


def write_factory(path: Path, created: list) -> None:
    text = path.read_text()
    if "const COUNT: int = 8" not in text:
        raise SystemExit("factory is not at the 8-level state; refusing to write")
    text = text.replace("const COUNT: int = 8", "const COUNT: int = %d" % TOTAL, 1)
    text = text.replace("## Eight original", "## Sixty original", 1)
    closing = "}\n]\n\n\nstatic func make"
    if text.count(closing) != 1:
        raise SystemExit("could not find the end of SCHEMES")
    body = ",\n".join(gd_entry(lvl) for lvl in created)
    text = text.replace(closing, "},\n" + body + "\n]\n\n\nstatic func make", 1)
    path.write_text(text)


def main(argv: list) -> None:
    factory = None
    if "--write" in argv:
        factory = Path(argv[argv.index("--write") + 1])
    default = Path(__file__).resolve().parents[2] / "games/one-path/scripts/graph_factory.gd"
    source = factory if factory else default
    existing = parse_existing(source)
    created = generate(existing)
    report(existing, created)
    if factory:
        write_factory(factory, created)
        sys.stderr.write("wrote %s\n" % factory)
    else:
        print(",\n".join(gd_entry(lvl) for lvl in created))


if __name__ == "__main__":
    main(sys.argv[1:])
