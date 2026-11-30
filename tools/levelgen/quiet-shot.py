#!/usr/bin/env python3
"""Quiet Shot level generator and verifier (stdlib only, deterministic).

Boards 1..200 are written to games/quiet-shot/scripts/board_factory.gd (TEMPLATES).
Each board is a unit square with a fixed launch point, 0..4 mirrors and 3 or 4
targets placed on the authored winning path. Every board is checked with a Python
port of scripts/ray_rules.gd and scripts/level_plan.gd:

  * the authored angle clears all targets, also at +/-0.5 and +/-0.6 degrees,
  * sweeping aim from -85 to -10 degrees (0.05 steps) gives one winning run,
  * the idea tags of the board (level_plan.gd ideas_in) are a subset of the ideas
    already introduced plus at most one new idea, which is the scheduled one,
  * the difficulty score sits in the band for its slot (gentle rise; breathers dip),
  * no board equals another under the left-right mirror (tests/test_level_symmetry.gd).

Usage (from the worktree root):
  python3 tools/levelgen/quiet-shot.py            write the factory and verify
  python3 tools/levelgen/quiet-shot.py --check    verify the factory as it stands
  python3 tools/levelgen/quiet-shot.py --fresh SEED [--count N] [--out PATH]
      makes N new boards (default 20) from SEED with generate() and the same board checks
      (winning run, reflections, targets, idea tags, no shipped board under the symmetry
      key). Fresh boards are not placed on the idea schedule or the breather slots; the
      ideas are all allowed. Nothing under games/ is written; --out writes JSON to that path.
      Prints one FRESH line and exits 0 only when made == verified == N.

Ideas (introduced one at a time, see IDEA_SLOTS): a board uses only ideas already
introduced plus at most the one scheduled for it.
"""
import json
import math
import os
import random
import re
import sys
import time

TOTAL = 200
SEED = 20261129
START = (0.12, 0.82)
EPS = 0.000001
STEP = 0.0003
MAX_REFLECTIONS = 4
RADIUS = 0.055
SWEEP_LO = -85.0
SWEEP_HI = -10.0
SWEEP_STEP = 0.05
SWEEP_N = int(round((SWEEP_HI - SWEEP_LO) / SWEEP_STEP))  # 1500 steps
TOL_STEPS = 12  # +/-0.6 degrees
ATTEMPTS = 1500000
LAYOUT_ANGLES = 40

# Idea schedule: (tag, board number where it is introduced). Introductions sit at
# 9k+3 or 9k+4, never on a breather (9k), spaced 9 to 10 boards apart.
IDEA_ORDER = [
    "bounce", "decoy", "mirror2", "targets4", "diagonal", "shallow", "long",
    "bounce2", "edge", "mirror3", "steep", "parallel", "bounce3", "narrow", "self_cross",
    "short", "two_decoys", "mirror4", "bounce4",
]


def _schedule():
    """Introductions at gaps of 9 to 12 boards, never on a breather (a multiple of 9),
    the first at board 3 and the last at or after board TOTAL - 12. Order matters: two
    mirrors need a decoy or a second bounce already introduced."""
    count = len(IDEA_ORDER)

    def search(slots):
        if len(slots) == count:
            return slots if TOTAL - 12 <= slots[-1] <= TOTAL else None
        for gap in (10, 11, 9, 12):
            nxt = slots[-1] + gap
            if nxt % 9 == 0 or nxt > TOTAL:
                continue
            found = search(slots + [nxt])
            if found:
                return found
        return None

    found = search([3])
    if not found:
        raise SystemExit("no schedule")
    return found


IDEA_SLOTS = list(zip(IDEA_ORDER, _schedule()))
INTRO = {slot: tag for tag, slot in IDEA_SLOTS}
BREATHERS = tuple(range(9, TOTAL + 1, 9))  # 9, 18, ..., 198

# Teaching boards 1..4 keep the authored geometry below when they pass; the rest is generated.
BASE_KEEP = (1, 2, 3, 4)

FIRST_WORDS = [
    "Pale", "Quiet", "Low", "Cedar", "Silver", "Still", "Far", "Hollow", "Wide", "Copper",
    "Glass", "Ivory", "Tin", "Velvet", "Plum", "Jade", "Iron", "Dove", "Maple", "Lamp",
    "Clock", "Feather", "Garden", "Harbor", "Lantern", "Moon", "Cloud", "Salt", "Ember", "Fern",
    "Owl", "Ribbon", "Thread", "Dial", "Kite", "North", "Bright", "Narrow", "Warm", "Sleeping",
    "Night", "Open", "Keel", "Half", "Dusk", "Wheat", "Bell", "Morning", "Paper", "Amber",
]
SECOND_WORDS = [
    "Glass", "Lane", "Shore", "Window", "Path", "Mirror", "Sky", "Bay", "Gate", "Ledge",
    "Pond", "Field", "Roof", "Tower", "Ridge", "Wall", "Hall", "Corner", "Bend", "Light",
    "Hour", "Stone", "Row", "Bridge", "Sun", "Arch", "Wind", "Reed", "Pool", "Sail",
    "Meadow", "Brook", "Hedge", "Pier", "Spire", "Crest", "Rill", "Vale",
]

# ---------- Port of scripts/ray_rules.gd ----------


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


def mul(a, s):
    return (a[0] * s, a[1] * s)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1]


def cross(a, b):
    return a[0] * b[1] - a[1] * b[0]


def norm(a):
    length = math.hypot(a[0], a[1])
    return (a[0] / length, a[1] / length)


def direction(angle):
    r = math.radians(angle)
    return (math.cos(r), math.sin(r))


def boundary_distance(origin, ray):
    best = math.inf
    if ray[0] > EPS:
        best = min(best, (1.0 - origin[0]) / ray[0])
    elif ray[0] < -EPS:
        best = min(best, -origin[0] / ray[0])
    if ray[1] > EPS:
        best = min(best, (1.0 - origin[1]) / ray[1])
    elif ray[1] < -EPS:
        best = min(best, -origin[1] / ray[1])
    return best


def ray_segment_distance(origin, ray, a, b):
    segment = sub(b, a)
    denominator = cross(ray, segment)
    if abs(denominator) < EPS:
        return math.inf
    delta = sub(a, origin)
    travel = cross(delta, segment) / denominator
    location = cross(delta, ray) / denominator
    if travel <= STEP or location < -EPS or location > 1.0 + EPS:
        return math.inf
    return travel


def enter_circle(origin, ray, center, radius, limit):
    vector = sub(center, origin)
    projection = dot(vector, ray)
    squared = dot(vector, vector) - projection * projection
    radius_sq = radius * radius
    if squared > radius_sq + EPS:
        return math.inf
    half_chord = math.sqrt(max(0.0, radius_sq - squared))
    entry = max(0.0, projection - half_chord)
    if projection + half_chord < 0.0 or entry > limit + EPS:
        return math.inf
    return entry


def simulate(mirrors, targets, angle, stop_on_clear=True, radius=RADIUS):
    """mirrors: list of (a, b) tuples; targets: list of (x, y)."""
    hit = [False] * len(targets)
    path = [START]

    def result(reason, reflections):
        clear = sum(1 for v in hit if v)
        return {
            "path": path, "hit": hit, "cleared": clear, "total": len(hit),
            "won": len(hit) > 0 and clear == len(hit),
            "reflections": reflections, "reason": reason,
        }

    if not (math.isfinite(angle)) or angle < -89.0 or angle > -5.0:
        return result("invalid_angle", 0)
    origin = START
    ray = direction(angle)
    reflections = 0
    for _ in range(MAX_REFLECTIONS + 2):
        distance = boundary_distance(origin, ray)
        if not math.isfinite(distance) or distance <= EPS:
            return result("outside", reflections)
        mirror_index = -1
        for i, (a, b) in enumerate(mirrors):
            candidate = ray_segment_distance(origin, ray, a, b)
            if candidate < distance:
                distance = candidate
                mirror_index = i
        final_hit = -1.0
        for i, target in enumerate(targets):
            if hit[i]:
                continue
            first = enter_circle(origin, ray, target, radius, distance)
            if first < math.inf:
                hit[i] = True
                final_hit = max(final_hit, first)
        all_clear = len(hit) > 0 and all(hit)
        if stop_on_clear and all_clear:
            path.append(add(origin, mul(ray, max(0.0, final_hit))))
            return result("cleared", reflections)
        collision = add(origin, mul(ray, distance))
        path.append(collision)
        if mirror_index == -1:
            return result("boundary", reflections)
        if reflections >= MAX_REFLECTIONS:
            return result("reflection_limit", reflections)
        a, b = mirrors[mirror_index]
        surface = norm(sub(b, a))
        normal = (-surface[1], surface[0])
        ray = norm(sub(ray, mul(normal, 2.0 * dot(ray, normal))))
        origin = add(collision, mul(ray, STEP))
        reflections += 1
    return result("reflection_limit", reflections)


def position_on_route(path, fraction):
    total = sum(math.dist(path[j], path[j + 1]) for j in range(len(path) - 1))
    remaining = total * fraction
    for j in range(len(path) - 1):
        seg = math.dist(path[j], path[j + 1])
        if remaining <= seg:
            t = remaining / max(0.0001, seg)
            p, q = path[j], path[j + 1]
            return (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)
        remaining -= seg
    return path[-1]


def fractions_for(count):
    # Must match board_factory.gd make().
    return [0.17, 0.37, 0.60, 0.81] if count == 4 else [0.19, 0.45, 0.74]


def build(mirrors, angle, count):
    """Same as board_factory.gd make(): targets sit on the calibration route."""
    calibration = simulate(mirrors, [], angle, stop_on_clear=False)
    route = calibration["path"]
    targets = [position_on_route(route, f) for f in fractions_for(count)]
    return targets, calibration


# ---------- Geometry helpers ----------


def point_segment_distance(p, a, b):
    seg = sub(b, a)
    length_sq = dot(seg, seg)
    t = 0.0 if length_sq == 0 else max(0.0, min(1.0, dot(sub(p, a), seg) / length_sq))
    return math.dist(p, add(a, mul(seg, t)))


def segments_cross(p1, p2, p3, p4):
    def orient(a, b, c):
        return cross(sub(b, a), sub(c, a))
    d1 = orient(p3, p4, p1)
    d2 = orient(p3, p4, p2)
    d3 = orient(p1, p2, p3)
    d4 = orient(p1, p2, p4)
    return (d1 * d2 < 0) and (d3 * d4 < 0)


def r2(v):
    return round(v, 2)


def make_mirror(rng, kind, long=False, edge=False, short=False):
    """kind: 'diag', 'v' (vertical) or 'h' (horizontal)."""
    if kind == "diag":
        x0 = rng.uniform(0.1, 0.85)
        y0 = rng.uniform(0.08, 0.7)
        dx = rng.choice([-1, 1]) * rng.uniform(0.25, 0.5)
        dy = rng.choice([-1, 1]) * rng.uniform(0.25, 0.5)
        a = (r2(x0), r2(y0))
        b = (r2(min(0.94, max(0.06, x0 + dx))), r2(min(0.94, max(0.06, y0 + dy))))
        return (a, b)
    length = 0.72 if long else (rng.uniform(0.28, 0.36) if short else None)
    fixed = rng.uniform(0.14, 0.9)
    if long:
        start = rng.uniform(0.06, 0.2)
    elif edge:
        start = 0.06
    else:
        start = rng.uniform(0.06, 0.55)
    if length is None:
        length = rng.uniform(0.3, 0.8)
    end = min(0.94, start + length)
    if kind == "v":
        return ((r2(fixed), r2(start)), (r2(fixed), r2(end)))
    return ((r2(start), r2(fixed)), (r2(end), r2(fixed)))


def mirror_ok(m, others):
    a, b = m
    if math.dist(a, b) < 0.28:
        return False
    if point_segment_distance(START, a, b) < 0.16:
        return False
    for o in others:
        if segments_cross(a, b, o[0], o[1]):
            return False
        if min(point_segment_distance(o[0], a, b), point_segment_distance(o[1], a, b),
               point_segment_distance(a, o[0], o[1]), point_segment_distance(b, o[0], o[1])) < 0.1:
            return False
    return True


def targets_ok(targets, mirrors):
    for t in targets:
        if not (0.09 <= t[0] <= 0.91 and 0.09 <= t[1] <= 0.91):
            return False
        if math.dist(t, START) < 0.2:
            return False
        for m in mirrors:
            if point_segment_distance(t, m[0], m[1]) < 0.11:
                return False
    for i in range(len(targets)):
        for j in range(i + 1, len(targets)):
            if math.dist(targets[i], targets[j]) < 0.16:
                return False
    return True


def sweep_angles():
    return [round(SWEEP_LO + k * SWEEP_STEP, 2) for k in range(SWEEP_N + 1)]


ANGLES = sweep_angles()


def winning_runs(mirrors, targets):
    wins = [simulate(mirrors, targets, a)["won"] for a in ANGLES]
    runs = []
    k = 0
    while k < len(wins):
        if wins[k]:
            start = k
            while k < len(wins) and wins[k]:
                k += 1
            runs.append((start, k - 1))
        else:
            k += 1
    return wins, runs


# ---------- Idea tags (port of scripts/level_plan.gd ideas_in) ----------

IDEA_NAMES = {
    "bounce": "A mirror turns the shot once",
    "mirror2": "Two mirrors on the board",
    "decoy": "A mirror the shot never touches",
    "targets4": "A fourth target to clear",
    "diagonal": "Angled mirrors, not only straight ones",
    "shallow": "A flat aim, close to the right edge",
    "narrow": "A winning window under 3 degrees",
    "long": "A long mirror",
    "bounce2": "Two bounces on the winning path",
    "edge": "A mirror that reaches the board edge",
    "mirror3": "Three mirrors on the board",
    "steep": "A steep aim, close to straight up",
    "parallel": "Two mirrors that run parallel",
    "short": "A short mirror that is easy to miss",
    "self_cross": "A shot that crosses its own path",
    "bounce3": "Three bounces on the winning path",
    "two_decoys": "Two mirrors the shot never touches",
    "mirror4": "Four mirrors on the board",
    "bounce4": "Four bounces, up to the reflection limit",
}


def window_width(mirrors, targets):
    """Total width in degrees of the winning aims in the 0.05 degree sweep."""
    wins, _runs = winning_runs(mirrors, targets)
    return sum(wins) * SWEEP_STEP


def tags_of(mirrors, targets, angle, path, reflections, width):
    tags = set()
    m_count = len(mirrors)
    if reflections >= 1:
        tags.add("bounce")
    if reflections >= 2:
        tags.add("bounce2")
    if reflections >= 3:
        tags.add("bounce3")
    if reflections >= 4:
        tags.add("bounce4")
    if m_count >= 2:
        tags.add("mirror2")
    if m_count >= 3:
        tags.add("mirror3")
    if m_count >= 4:
        tags.add("mirror4")
    if len(targets) == 4:
        tags.add("targets4")
    collisions = path[1:-1]
    used = [any(point_segment_distance(p, m[0], m[1]) < 0.0001 for p in collisions) for m in mirrors]
    unused = used.count(False)
    if unused >= 1:
        tags.add("decoy")
    if unused >= 2:
        tags.add("two_decoys")
    for a, b in mirrors:
        dx, dy = abs(b[0] - a[0]), abs(b[1] - a[1])
        if dx > 0.02 and dy > 0.02:
            tags.add("diagonal")
        if math.dist(a, b) >= 0.7:
            tags.add("long")
        if min(a[0], a[1], b[0], b[1]) <= 0.07 or max(a[0], a[1], b[0], b[1]) >= 0.93:
            tags.add("edge")
    for i in range(m_count):
        for j in range(i + 1, m_count):
            ua = norm(sub(mirrors[i][1], mirrors[i][0]))
            ub = norm(sub(mirrors[j][1], mirrors[j][0]))
            if abs(cross(ua, ub)) < 0.05:
                tags.add("parallel")
    if angle >= -25.0:
        tags.add("shallow")
    if angle <= -65.0:
        tags.add("steep")
    if width < 3.0:
        tags.add("narrow")
    if any(math.dist(a, b) < 0.4 for a, b in mirrors):
        tags.add("short")
    for i in range(len(path) - 1):
        for j in range(i + 2, len(path) - 1):
            if segments_cross(path[i], path[i + 1], path[j], path[j + 1]):
                tags.add("self_cross")
    return tags


# ---------- Difficulty score and breathers ----------


def score_of(width, reflections, count):
    return 8.0 / width + reflections + (count - 3)


def band(index, breather, new=None, prev=None, prev_decoy_ok=False):
    """Accepted difficulty score for a slot: a gentle rise from about 2.5 to 5.0.
    Breathers sit below the band centre; a board that introduces a narrow window may
    run one point harder, because a window under 2 degrees costs about 4 to 6 points."""
    if index <= 2:
        return 0.0, 1.3  # the straight-shot teaching boards
    centre = 2.5 + 2.5 * (index - 3) / (TOTAL - 3)
    if breather and prev_decoy_ok and index < 102:
        # One-mirror era with an unhit mirror allowed: the easiest breathers are shots
        # that never touch their mirror, so they sit just above board 1's score.
        return 1.1, 1.5
    if breather:
        return centre - 0.9, centre - 0.4
    if new == "decoy" or prev == "decoy":
        # One mirror the shot misses is the only mirror board before a second mirror:
        # the introduction and the board after it are easy, but not easier than board 1
        # (score 1.03), so the board stays among the three easiest.
        return 1.1, centre + 0.5
    # Long bounce paths and narrow windows each cost about one point more.
    harder = ("narrow", "bounce3", "bounce4", "mirror4")
    extra = 1.0 if new in harder or prev in harder else 0.0
    return centre - 0.5, centre + 0.5 + extra


def check_breathers(scores, mirror_counts):
    """Each breather (p) is below the mean of up to 4 earlier boards with the same mirror
    count, and below the board after it. Board numbers are 1-based."""
    for p in BREATHERS:
        q = p - 1
        before = [scores[j] for j in range(max(0, q - 4), q) if mirror_counts[j] == mirror_counts[q]]
        ok = scores[q] < scores[q + 1] and (not before or scores[q] < sum(before) / len(before))
        if not ok:
            return p
    return None


# ---------- Generation ----------


def mirror_choices(index, new, breather):
    # A mirror-count idea is introduced with that many mirrors, and the board after
    # it uses the same count (the "test" step).
    for tag, count in (("mirror2", 2), ("mirror3", 3), ("mirror4", 4)):
        if new == tag or INTRO.get(index - 1) == tag:
            return [count]
    if index <= 2:
        choices = [0]
    elif index < 12:
        choices = [1]
    elif index < 102:
        choices = [1, 2]
    elif index < 175:
        choices = [2, 3]
    else:
        choices = [3, 4]
    if breather:
        return [min(choices)]
    return choices


def forced_mirrors(rng, new):
    """Mirror specs that introduce a mirror idea. Returns a list of kwargs dicts."""
    if new == "diagonal":
        return [{"kind": "diag"}]
    if new == "long":
        return [{"kind": rng.choice(["v", "h"]), "long": True}]
    if new == "edge":
        return [{"kind": rng.choice(["v", "h"]), "edge": True}]
    if new == "short":
        return [{"kind": rng.choice(["v", "h"]), "short": True}]
    if new == "parallel":
        axis = rng.choice(["v", "h"])
        return [{"kind": axis}, {"kind": axis}]
    return []


def random_spec(rng):
    k = rng.random()
    kind = "diag" if k < 0.35 else ("v" if k < 0.67 else "h")
    return {"kind": kind}


def layout(rng, m, new):
    specs = forced_mirrors(rng, new)
    mirrors = []
    for k in range(m):
        spec = specs[k] if k < len(specs) else random_spec(rng)
        for _try in range(200):
            cand = make_mirror(rng, **spec)
            if mirror_ok(cand, mirrors):
                mirrors.append(cand)
                break
        else:
            return None
    return mirrors


def board_key(mirrors, targets):
    """Canonical key used by tests/test_level_symmetry.gd (identity or mirrored, with launch)."""
    def orientation(mirrored):
        def p(q):
            return (1.0 - q[0] if mirrored else q[0], q[1])

        def f(q):
            return "%.4f,%.4f" % p(q)
        segs = []
        for a, b in mirrors:
            pa, pb = f(a), f(b)
            if pb < pa:
                pa, pb = pb, pa
            segs.append(pa + ">" + pb)
        segs.sort()
        ts = sorted(f(t) for t in targets)
        launch = f(START)
        return "M:" + ";".join(segs) + "|T:" + ";".join(ts) + "|R:%.4f|L:" % RADIUS + launch
    plain = orientation(False)
    mirrored = orientation(True)
    return plain if plain < mirrored else mirrored


def generate(index, rng, seen, prev_new, keys, prev_mirrors):
    new = INTRO.get(index)
    breather = index in BREATHERS
    allowed = set(seen) | ({new} if new else set())
    lo, hi = band(index, breather, new, INTRO.get(index - 1), "decoy" in allowed)
    m_choices = mirror_choices(index, new, breather)
    mirrors = None
    count = 3
    m = 0
    for _attempt in range(ATTEMPTS):
        # Most random mirror layouts have no valid target placement at any angle, so one
        # layout is tried with LAYOUT_ANGLES aims before a new layout is drawn.
        if _attempt % LAYOUT_ANGLES == 0:
            m = rng.choice(m_choices)
            count = 3
            if not breather and "targets4" in allowed and (new == "targets4" or rng.random() < 0.35):
                count = 4
            mirrors = layout(rng, m, new)
        if mirrors is None:
            continue
        if new == "shallow":
            angle = round(rng.uniform(-24.5, -18.0), 1)
        elif new == "steep":
            angle = round(rng.uniform(-78.0, -66.0), 1)
        else:
            angle = round(rng.uniform(-78.0, -18.0), 1)
        targets, calib = build(mirrors, angle, count)
        if m > 0 and calib["reflections"] < 1 and "decoy" not in allowed:
            continue  # a mirror must be hit, unless a decoy (unhit mirror) is allowed
        if not targets_ok(targets, mirrors):
            continue
        at = simulate(mirrors, targets, angle)
        if not (at["won"] and at["reason"] == "cleared" and at["reflections"] <= MAX_REFLECTIONS):
            continue
        if any(simulate(mirrors, targets, round(angle + d, 2))["won"] is False for d in (-0.6, 0.6, -0.5, 0.5)):
            continue
        # Cheap tags first; the window sweep only runs for candidates that pass.
        cheap = tags_of(mirrors, targets, angle, at["path"], at["reflections"], 8.0)
        cheap -= {"narrow"}
        if not cheap <= allowed:
            continue
        if new and new not in cheap and new not in {"narrow"}:
            continue
        if index - 1 in INTRO and not breather and INTRO[index - 1] not in cheap:
            if INTRO[index - 1] not in {"narrow"}:
                continue
        wins, runs = winning_runs(mirrors, targets)
        if len(runs) != 1:
            continue
        s, e = runs[0]
        k_ideal = int(round((angle - SWEEP_LO) / SWEEP_STEP))
        if not (s <= k_ideal - TOL_STEPS and e >= k_ideal + TOL_STEPS):
            continue
        width = (e - s + 1) * SWEEP_STEP
        if width < 1.2:
            continue
        tags = tags_of(mirrors, targets, angle, at["path"], at["reflections"], width)
        if not tags <= allowed:
            continue
        if new and new not in tags:
            continue
        if index - 1 in INTRO and not breather and INTRO[index - 1] not in tags:
            continue
        score = score_of(width, at["reflections"], count)
        if not (lo <= score <= hi):
            continue
        key = board_key(mirrors, targets)
        if key in keys:
            continue
        if prev_mirrors is not None and [list(map(list, m)) for m in mirrors] == prev_mirrors:
            continue
        return {
            "angle": angle, "mirrors": mirrors, "targets": targets, "count": count,
            "width": width, "reflections": at["reflections"], "tags": tags,
            "score": score, "key": key,
        }
    raise SystemExit("board %d: no verified layout found" % index)


# ---------- Factory I/O ----------

TEMPLATE_LINE = re.compile(
    r'^    \{"name": "([^"]+)", "angle": (-?[0-9.]+), "mirrors": (\[.*\]), "count": (\d)\},$')


def fmt(v):
    s = ("%.2f" % v).rstrip("0")
    return s + "0" if s.endswith(".") else s


def template_line(name, angle, mirrors, count):
    mirror_text = ", ".join(
        "[%s, %s, %s, %s]" % (fmt(a[0]), fmt(a[1]), fmt(b[0]), fmt(b[1])) for a, b in mirrors)
    return '    {"name": "%s", "angle": %.1f, "mirrors": [%s], "count": %d},' % (
        name, angle, mirror_text, count)


def read_templates(text):
    found = []
    for line in text.split("\n"):
        m = TEMPLATE_LINE.match(line)
        if m:
            found.append({
                "name": m.group(1), "angle": float(m.group(2)),
                "mirrors": [((c[0], c[1]), (c[2], c[3])) for c in json.loads(m.group(3))],
                "count": int(m.group(4))})
    return found


def base_templates(text):
    """Authored boards 1..4 from the factory as it stands (names and geometry kept)."""
    return read_templates(text)[:4]


def names_for(rng, taken):
    combos = [f + " " + s for f in FIRST_WORDS for s in SECOND_WORDS]
    rng.shuffle(combos)
    out = []
    lower = {t.lower() for t in taken}
    for c in combos:
        if len(c) <= 15 and c.lower() not in lower:
            out.append(c)
            lower.add(c.lower())
        if len(out) == TOTAL - len(taken):
            break
    if len(out) < TOTAL - len(taken):
        raise SystemExit("not enough names")
    return out


def verify_boards(boards, verbose=True):
    """boards: list of dicts with name, angle, mirrors, targets, count."""
    keys = set()
    seen = set()
    rows = []
    tag_counts = []
    schedule = []
    scores = []
    mcounts = []
    for i, b in enumerate(boards):
        n = i + 1
        at = simulate(b["mirrors"], b["targets"], b["angle"])
        assert at["won"] and at["reason"] == "cleared", "board %d unsolved" % n
        wins, runs = winning_runs(b["mirrors"], b["targets"])
        assert len(runs) == 1, "board %d has %d winning runs" % (n, len(runs))
        width = sum(wins) * SWEEP_STEP
        tags = tags_of(b["mirrors"], b["targets"], b["angle"], at["path"], at["reflections"], width)
        fresh = sorted(t for t in tags if t not in seen)
        assert len(fresh) <= 1, "board %d adds %s" % (n, fresh)
        if fresh:
            assert INTRO.get(n) == fresh[0], "board %d adds %s, schedule says %s" % (n, fresh, INTRO.get(n))
            schedule.append((n, fresh[0]))
            seen.add(fresh[0])
        if n in INTRO:
            assert INTRO[n] in tags, "board %d lacks its idea %s" % (n, INTRO[n])
        for t in tags:
            assert t in IDEA_NAMES, "untagged idea %s" % t
        key = board_key(b["mirrors"], b["targets"])
        assert key not in keys, "board %d duplicates an earlier board" % n
        keys.add(key)
        scores.append(score_of(width, at["reflections"], len(b["targets"])))
        mcounts.append(len(b["mirrors"]))
        tag_counts.append(len(tags))
        rows.append((n, b["name"], b["angle"], len(b["mirrors"]), len(b["targets"]),
                     at["reflections"], width, scores[-1]))
    assert len(set(b["name"].lower() for b in boards)) == len(boards), "duplicate names"
    assert tag_counts[0] <= min(tag_counts), "board 1 must have the fewest ideas"
    assert sorted(scores)[2] >= scores[0], "board 1 must be among the 3 easiest"
    bad = check_breathers(scores, mcounts)
    assert bad is None, "breather %s is not easier" % bad
    if verbose:
        for r in rows:
            sys.stderr.write("board %3d %-16s angle %6.1f mirrors %d targets %d refl %d width %5.2f score %5.2f\n"
                             % r)
        for n, tag in schedule:
            sys.stderr.write("idea board %3d  %s\n" % (n, tag))
        sys.stderr.write("verified %d boards, %d ideas, breathers ok\n" % (len(boards), len(schedule)))
    return schedule


def shipped_boards(text):
    """The shipped boards as dicts with targets, built from the factory text."""
    return [{"name": t["name"], "angle": t["angle"], "mirrors": t["mirrors"],
             "targets": build(t["mirrors"], t["angle"], t["count"])[0], "count": t["count"]}
            for t in read_templates(text)]


def verify_fresh(board, shipped, picked):
    """The checks verify_boards applies to shipped boards, without the schedule and breather
    rules (fresh boards are not placed on them): a single winning run, the aim clears with
    reflections within the limit, targets are valid, the idea tags are known, and the board is
    not a shipped board or a repeat under the symmetry key."""
    at = simulate(board["mirrors"], board["targets"], board["angle"])
    if not (at["won"] and at["reason"] == "cleared" and at["reflections"] <= MAX_REFLECTIONS):
        return False
    if not targets_ok(board["targets"], board["mirrors"]):
        return False
    wins, runs = winning_runs(board["mirrors"], board["targets"])
    if len(runs) != 1:
        return False
    width = sum(wins) * SWEEP_STEP
    tags = tags_of(board["mirrors"], board["targets"], board["angle"], at["path"], at["reflections"], width)
    if not tags <= set(IDEA_NAMES):
        return False
    key = board_key(board["mirrors"], board["targets"])
    return key not in shipped and key not in picked


# Names for fresh boards only, given in order and skipping any shipped name (case-insensitive).
FRESH_NAMES = [
    "Gentle Harbor", "Quiet Orchard", "Soft Meadow", "Lamp Lantern", "Tidy Pasture",
    "Mellow Sunset", "Cloud Shelter", "Still Creek", "Velvet Hollow", "Honey Lodge",
    "Patient Ridge", "Fern Shelter", "Lark Hollow", "Dappled Path", "Cool Cistern",
    "Copper Ferry", "Hazel Fold", "Juniper Rest", "Sheltered Cove", "Tallow Lantern",
    "Thrush Glade", "Mossy Bridge", "Barley Hush", "Sunlit Stair", "Calm Quarry",
    "Pebble Sound", "Dove Meadow", "Warm Fjord", "Whisper Field", "Long Harbor",
    "Plover Bank", "Drift Lantern", "Still Orchard", "Heron Reach", "Sleepy Quay",
    "Amber Shade", "Maple Refuge", "Wicket Field", "Reed Shelter", "Linden Stair",
    "Kettle Hush", "Sable Glen", "Bright Spring", "Cedar Pool", "Rowan Quiet",
    "Chapel Shade", "Kindly Stile", "Ember Haven", "Wren Lodge", "Stonewall Cove",
    "Fallow Hush", "Nightjar Rest", "Gull Hollow", "Ivy Retreat", "Dusk Pasture",
    "Thistle Bay", "Oat Sheaf", "Milkwood Lane", "Snowdrop Vale", "Pearl Landing",
]


def fresh(seed, count, out):
    """Makes `count` new boards from `seed`. Board slots are spread over the journey, avoiding
    breather slots and the slot after an idea arrival, so generate() applies no schedule rule."""
    started = time.time()
    here = os.path.dirname(os.path.abspath(__file__))
    factory = os.path.normpath(os.path.join(here, "..", "..", "games", "quiet-shot", "scripts", "board_factory.gd"))
    text = open(factory, encoding="utf-8").read()
    shipped = {board_key(b["mirrors"], b["targets"]) for b in shipped_boards(text)}
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        sys.stderr.write("FRESH_NAMES contains duplicates\n")
        return 1
    shipped_names = {t["name"].lower() for t in read_templates(text)}
    name_pool = [name for name in FRESH_NAMES if name.lower() not in shipped_names]
    if len(name_pool) < count:
        sys.stderr.write("not enough unused fresh names: need %d, have %d\n" % (count, len(name_pool)))
        return 1
    rng = random.Random(seed)
    slots = [i for i in range(12, TOTAL) if i not in BREATHERS and i not in INTRO and (i - 1) not in INTRO]
    step = len(slots) / float(count)
    chosen_slots = [slots[int(k * step)] for k in range(count)]
    seen = set(IDEA_ORDER)
    keys = set(shipped)
    made: list[dict] = []
    for index in chosen_slots:
        try:
            result = generate(index, rng, seen, None, keys, None)
        except SystemExit as error:
            sys.stderr.write("slot %d not made: %s\n" % (index, error))
            continue
        keys.add(result["key"])
        made.append({"name": name_pool[len(made)], "angle": result["angle"],
                     "mirrors": result["mirrors"], "targets": result["targets"], "count": result["count"]})
    verified = []
    picked: set = set()
    for board in made:
        key = board_key(board["mirrors"], board["targets"])
        if verify_fresh(board, shipped, picked):
            verified.append(board)
            picked.add(key)
        else:
            sys.stderr.write("fresh board %s rejected\n" % board["name"])
    shipped_duplicates = sum(1 for b in made if board_key(b["mirrors"], b["targets"]) in shipped)
    if out is not None:
        boards = [{"name": b["name"], "angle": b["angle"], "count": b["count"],
                   "mirrors": [[list(a), list(c)] for a, c in b["mirrors"]],
                   "targets": [list(t) for t in b["targets"]]} for b in verified]
        out.write_text(json.dumps(boards), encoding="utf-8")
    seconds = round(time.time() - started, 1)
    print("FRESH quiet-shot seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%s" % (
        seed, len(made), len(verified), shipped_duplicates, seconds))
    ok = len(made) == count and len(verified) == count and shipped_duplicates == 0
    return 0 if ok else 1


def _option(name, default):
    args = sys.argv[1:]
    if name not in args:
        return default
    index = args.index(name)
    if index + 1 >= len(args):
        raise SystemExit("%s needs a value" % name)
    return args[index + 1]


def main():
    if "--fresh" in sys.argv[1:]:
        seed = int(_option("--fresh", "0"))
        if seed == SEED:
            raise SystemExit("--fresh needs a seed different from the shipped seed %d" % SEED)
        count = int(_option("--count", "20"))
        out_text = _option("--out", None)
        from pathlib import Path
        raise SystemExit(fresh(seed, count, Path(out_text) if out_text else None))
    here = os.path.dirname(os.path.abspath(__file__))
    factory = os.path.join(here, "..", "..", "games", "quiet-shot", "scripts", "board_factory.gd")
    factory = os.path.normpath(factory)
    text = open(factory, encoding="utf-8").read()
    if "--check" in sys.argv:
        found = read_templates(text)
        boards = [{"name": t["name"], "angle": t["angle"], "mirrors": t["mirrors"],
                   "targets": build(t["mirrors"], t["angle"], t["count"])[0], "count": t["count"]}
                  for t in found]
        verify_boards(boards)
        return

    base = base_templates(text)
    rng = random.Random(SEED)
    boards = []
    seen = set()
    keys = set()
    prev_new = None
    prev_mirrors = None
    names_rng = random.Random(SEED + 1)
    fixed_names = [t["name"] for t in base]
    name_pool = names_for(names_rng, fixed_names)
    name_iter = iter(name_pool)
    for index in range(1, TOTAL + 1):
        if index <= 4 and index in BASE_KEEP:
            t = base[index - 1]
            targets, _ = build(t["mirrors"], t["angle"], t["count"])
            at = simulate(t["mirrors"], targets, t["angle"])
            wins, runs = winning_runs(t["mirrors"], targets)
            width = sum(wins) * SWEEP_STEP
            tags = tags_of(t["mirrors"], targets, t["angle"], at["path"], at["reflections"], width)
            if tags <= seen | ({INTRO[index]} if index in INTRO else set()) and at["won"]:
                if index in INTRO:
                    assert INTRO[index] in tags
                board = {"name": t["name"], "angle": t["angle"], "mirrors": t["mirrors"],
                         "targets": targets, "count": t["count"]}
                boards.append(board)
                seen |= tags
                keys.add(board_key(t["mirrors"], targets))
                prev_mirrors = [list(map(list, m)) for m in t["mirrors"]]
                continue
        result = generate(index, rng, seen, prev_new, keys, prev_mirrors)
        targets = result["targets"]
        name = fixed_names[index - 1] if index <= 4 else next(name_iter)
        boards.append({"name": name, "angle": result["angle"], "mirrors": result["mirrors"],
                       "targets": targets, "count": result["count"]})
        seen |= result["tags"]
        keys.add(result["key"])
        prev_mirrors = [list(map(list, m)) for m in result["mirrors"]]
        sys.stderr.write("generated %3d (score %.2f, width %.2f)\n" % (index, result["score"], result["width"]))
    verify_boards(boards)
    lines = [template_line(b["name"], b["angle"], b["mirrors"], b["count"]) for b in boards]
    start = text.index("const TEMPLATES: Array = [\n") + len("const TEMPLATES: Array = [\n")
    end = text.index("\n]\n", start)
    text = text[:start] + "\n".join(lines) + text[end:]
    text = re.sub(r"const COUNT: int = \d+", "const COUNT: int = %d" % TOTAL, text)
    open(factory, "w", encoding="utf-8").write(text)
    sys.stderr.write("wrote %s\n" % factory)


if __name__ == "__main__":
    main()
