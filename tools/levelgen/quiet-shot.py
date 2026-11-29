#!/usr/bin/env python3
"""Quiet Shot level generator and verifier (stdlib only, deterministic).

Reads the eight authored boards from games/quiet-shot/scripts/board_factory.gd,
generates boards 9..60 with mirror layouts and aim angles, and checks every
board with a Python port of scripts/ray_rules.gd and scripts/board_factory.gd:

  * the authored angle clears all targets (reason "cleared"),
  * the angle still clears with +/-0.6 degrees of aim error,
  * sweeping aim from -85 to -10 degrees (0.05 steps) gives exactly one
    contiguous winning run ("one good decision"), with a width in a tier band,
  * no two boards share the same mirrors and targets.

Usage (from the worktree root):
  python3 tools/levelgen/quiet-shot.py > /private/tmp/claude-501/quiet-shot-new.txt

stdout: GDScript template lines for boards 9..60 (paste into board_factory.gd)
stderr: one verification line per board and a summary.
"""
import math
import os
import random
import re
import sys

BASE_COUNT = 8
TOTAL = 60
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

NAMES = [
    "Morning Glass", "Low Lantern", "Paper Moon", "Harbor Bell", "Cedar Path",
    "Silver Lane", "Still Water", "Long Shadow", "Second Glance", "Far Shore",
    "Hollow Bell", "Wide Sky", "Pale Ember", "Keel Line", "Open Window",
    "Ferry Light", "Night Mirror", "Lantern Row", "Copper Sun", "Thin Thread",
    "Glass Garden", "Quiet Bay", "Tin Roof", "Warm Stone", "Owl Corner",
    "Plum Dusk", "Fern Gate", "Salt Wind", "Sleeping Pond", "Bright Angle",
    "Narrow Bridge", "Field Mirror", "Dove Feather", "Half Moon", "Ivory Hall",
    "North Wall", "Ribbon Bend", "Cloud Break", "Dial Sun", "Iron Arch",
    "Kite String", "Lamp Post", "Maple Turn", "Bell Tower", "Sand Ledge",
    "Wheat Field", "Jade Pool", "Clock Glass", "Feather Drop", "Garden Wall",
    "Velvet Hour", "Last Lantern",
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


# ---------- Geometry helpers for generation ----------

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


def random_mirror(rng, diagonal_ok):
    kind = rng.random()
    if diagonal_ok and kind < 0.35:
        x0 = rng.uniform(0.1, 0.85)
        y0 = rng.uniform(0.08, 0.7)
        dx = rng.choice([-1, 1]) * rng.uniform(0.25, 0.5)
        dy = rng.choice([-1, 1]) * rng.uniform(0.25, 0.5)
        a = (r2(x0), r2(y0))
        b = (r2(min(0.94, max(0.06, x0 + dx))), r2(min(0.94, max(0.06, y0 + dy))))
    elif kind < 0.6:
        x = rng.uniform(0.14, 0.9)
        y0 = rng.uniform(0.06, 0.55)
        y1 = min(0.94, y0 + rng.uniform(0.3, 0.8))
        a, b = (r2(x), r2(y0)), (r2(x), r2(y1))
    else:
        y = rng.uniform(0.14, 0.9)
        x0 = rng.uniform(0.06, 0.55)
        x1 = min(0.94, x0 + rng.uniform(0.3, 0.8))
        a, b = (r2(x0), r2(y)), (r2(x1), r2(y))
    return (a, b)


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


def winning_runs(mirrors, targets, angles):
    wins = [simulate(mirrors, targets, a)["won"] for a in angles]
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


# ---------- Existing boards (read from the factory, first BASE_COUNT only) ----------

def read_base_templates(path):
    text = open(path, encoding="utf-8").read()
    pattern = re.compile(
        r'\{"name": "([^"]+)", "angle": (-?[0-9.]+), "mirrors": (\[.*?\]), "count": (\d)\}')
    found = []
    import json
    for m in pattern.finditer(text):
        found.append({
            "name": m.group(1),
            "angle": float(m.group(2)),
            "mirrors": json.loads(m.group(3)),
            "count": int(m.group(4)),
        })
    if len(found) < BASE_COUNT:
        raise SystemExit("expected %d base templates, found %d" % (BASE_COUNT, len(found)))
    return found[:BASE_COUNT]


def mirrors_of(template):
    return [((c[0], c[1]), (c[2], c[3])) for c in template["mirrors"]]


def mirror_count_for(index):
    # Ramp: 1 mirror at board 9, 4 mirrors by board 60.
    return 1 + ((index - BASE_COUNT) * 4) // (TOTAL - BASE_COUNT)


def target_count_for(index):
    if index >= 34 or (index >= 20 and index % 3 == 0):
        return 4
    return 3


def width_band(index):
    # Maximum winning-window width (degrees): later boards must be tighter.
    if index < 24:
        return 8.0
    if index < 40:
        return 6.0
    return 4.5


def generate(index, rng, attempts_limit=20000):
    m_count = mirror_count_for(index)
    count = target_count_for(index)
    angles_grid = sweep_angles()
    tested = 0
    for _ in range(attempts_limit):
        mirrors = []
        ok = True
        for _k in range(m_count):
            placed = False
            for _try in range(200):
                cand = random_mirror(rng, diagonal_ok=(index >= 16))
                if mirror_ok(cand, mirrors):
                    mirrors.append(cand)
                    placed = True
                    break
            if not placed:
                ok = False
                break
        if not ok:
            continue
        ideal = round(rng.uniform(-78.0, -18.0), 1)
        targets, calib = build(mirrors, ideal, count)
        if m_count > 0 and calib["reflections"] < 1:
            continue
        if not targets_ok(targets, mirrors):
            continue
        tested += 1
        level = (mirrors, targets)
        at = simulate(mirrors, targets, ideal)
        if not (at["won"] and at["reason"] == "cleared" and at["reflections"] <= MAX_REFLECTIONS):
            continue
        k_ideal = int(round((ideal - SWEEP_LO) / SWEEP_STEP))
        near = [simulate(mirrors, targets, round(ideal + d, 2))["won"]
                for d in (-0.6, 0.6, -0.5, 0.5)]
        if not all(near):
            continue
        wins, runs = winning_runs(mirrors, targets, angles_grid)
        if len(runs) != 1:
            continue
        s, e = runs[0]
        if not (s <= k_ideal - TOL_STEPS and e >= k_ideal + TOL_STEPS):
            continue
        width = (e - s + 1) * SWEEP_STEP
        if width < 1.2 or width > width_band(index):
            continue
        return {
            "name": None,
            "angle": ideal,
            "mirrors": [[a[0], a[1], b[0], b[1]] for a, b in mirrors],
            "count": count,
            "width": width,
            "reflections": at["reflections"],
            "window": (round(angles_grid[s], 2), round(angles_grid[e], 2)),
            "tested": tested,
        }
    raise SystemExit("board %d: no verified layout found" % (index + 1))


def fmt(v):
    s = ("%.2f" % v).rstrip("0")
    return s + "0" if s.endswith(".") else s


def template_line(name, angle, mirrors, count):
    mirror_text = ", ".join(
        "[%s, %s, %s, %s]" % (fmt(m[0]), fmt(m[1]), fmt(m[2]), fmt(m[3])) for m in mirrors)
    return '    {"name": "%s", "angle": %.1f, "mirrors": [%s], "count": %d},' % (
        name, angle, mirror_text, count)


# ---------- Breathers (QA checklist L6) ----------

# 1-based board numbers of the breathers; each may sit one board either side.
BREATHERS = (9, 18, 27, 36, 45, 54)
TEMPLATE_LINE = re.compile(
    r'^    \{"name": "([^"]+)", "angle": (-?[0-9.]+), "mirrors": (\[.*\]), "count": (\d)\},$')


def difficulty(mirrors, targets, angle, count):
    """Breather score: higher is harder.

    score = 8.0 / window + reflections + (targets - 3)
      window      total width (deg) of winning aims in the 0.05 deg sweep -85..-10.
                  Narrower window means a larger first term.
      reflections mirror bounces on the authored winning path.
      targets     3 or 4 (adds 0 or 1).
    """
    _wins, runs = winning_runs(mirrors, targets, sweep_angles())
    window = sum(e - s + 1 for s, e in runs) * SWEEP_STEP
    reflections = simulate(mirrors, targets, angle)["reflections"]
    return 8.0 / window + reflections + (len(targets) - 3)


def breather_order(scores, mirror_counts, names):
    """Return order[slot] = source index for all boards (0-based).

    Teaching boards (slots 0..BASE_COUNT-1) keep their place. Mirror-count bands
    keep their slots. Inside a band the breather slots take the easiest boards
    first (in slot order); the remaining slots take the rest in score order.
    """
    total = len(scores)
    order = list(range(total))
    slot = BASE_COUNT
    while slot < total:
        end = slot
        while end < total and mirror_counts[end] == mirror_counts[slot]:
            end += 1
        queue = sorted(range(slot, end), key=lambda i: (round(scores[i], 6), names[i]))
        for s in range(slot, end):
            if s + 1 in BREATHERS:
                order[s] = queue.pop(0)
        for s in range(slot, end):
            if s + 1 not in BREATHERS:
                order[s] = queue.pop(0)
        assert not queue
        slot = end
    return order


def check_breathers(scores, mirror_counts):
    """Each window (p-1, p, p+1) needs a board below the same-band average of the
    up-to-4 boards before it (when any) and below the board right after it."""
    for p in BREATHERS:
        found = False
        for q in (p - 2, p - 1, p):  # 0-based candidate slots for board p-1..p+1
            if q <= 0 or q + 1 >= len(scores):
                continue
            before = [scores[j] for j in range(max(0, q - 4), q)
                      if mirror_counts[j] == mirror_counts[q]]
            ok = scores[q] < scores[q + 1] and (not before or scores[q] < sum(before) / len(before))
            found = found or ok
        assert found, "no breather in window %d" % p


def reorder(factory):
    """Reorder board_factory.gd TEMPLATES 9..60 in place. Content is not changed:
    each template line moves whole, so board names travel with their boards."""
    lines = open(factory, encoding="utf-8").read().split("\n")
    slots = []
    for n, line in enumerate(lines):
        m = TEMPLATE_LINE.match(line)
        if m:
            slots.append((n, line, {
                "name": m.group(1), "angle": float(m.group(2)),
                "mirrors": json_list(m.group(3)), "count": int(m.group(4))}))
    assert len(slots) == TOTAL, "expected %d template lines, found %d" % (TOTAL, len(slots))
    scores, counts = [], []
    for _n, _line, t in slots:
        mirrors = mirrors_of(t)
        targets, _ = build(mirrors, t["angle"], t["count"])
        scores.append(difficulty(mirrors, targets, t["angle"], t["count"]))
        counts.append(len(mirrors))
    names = [t["name"] for _n, _line, t in slots]
    order = breather_order(scores, counts, names)
    new_scores = [scores[i] for i in order]
    new_counts = [counts[i] for i in order]
    check_breathers(new_scores, new_counts)
    assert sorted(new_scores)[2] >= new_scores[0], "board 1 must be among the 3 easiest"
    originals = [line for _n, line, _t in slots]
    for k, (n, _line, _t) in enumerate(slots):
        lines[n] = originals[order[k]]
    open(factory, "w", encoding="utf-8").write("\n".join(lines))
    for k in range(TOTAL):
        sys.stderr.write("board %2d <- old %2d  score %.3f  mirrors %d  %s\n" % (
            k + 1, order[k] + 1, new_scores[k], new_counts[k], slots[order[k]][2]["name"]))


def json_list(text):
    import json
    return json.loads(text)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    factory = os.path.join(here, "..", "..", "games", "quiet-shot", "scripts", "board_factory.gd")
    if "--reorder" in sys.argv:
        reorder(factory)
        return
    base = read_base_templates(factory)
    assert len(NAMES) == TOTAL - BASE_COUNT, len(NAMES)

    boards = []
    for t in base:
        mirrors = mirrors_of(t)
        targets, _ = build(mirrors, t["angle"], t["count"])
        boards.append({"name": t["name"], "angle": t["angle"], "template": t,
                       "mirrors": mirrors, "targets": targets, "base": True})

    new_boards = []
    for index in range(BASE_COUNT, TOTAL):
        rng = random.Random(SEED * 1000 + index)
        for _attempt in range(50):
            result = generate(index, rng)
            mirrors = [((c[0], c[1]), (c[2], c[3])) for c in result["mirrors"]]
            targets, _ = build(mirrors, result["angle"], result["count"])
            signature = (tuple(result["mirrors"]), tuple((round(t[0], 4), round(t[1], 4)) for t in targets))
            seen = {(tuple(map(tuple, b["mirrors"])), tuple(b["targets"])) for b in boards}
            key = (tuple(tuple(m) for m in mirrors), tuple(targets))
            if key not in seen:
                break
        else:
            raise SystemExit("board %d: duplicate layouts only" % (index + 1))
        result["name"] = NAMES[index - BASE_COUNT]
        result["index"] = index
        boards.append({"name": result["name"], "angle": result["angle"], "mirrors": mirrors,
                       "targets": targets, "base": False})
        new_boards.append(result)

    # Final verification of all boards using only the data that will ship.
    names = [b["name"] for b in boards]
    assert len(names) == TOTAL, len(names)
    assert len(set(n.lower() for n in names)) == TOTAL, "duplicate names"
    keys = [(tuple(tuple(m) for m in b["mirrors"]), tuple(b["targets"])) for b in boards]
    assert len(set(keys)) == TOTAL, "duplicate boards"
    angles_grid = sweep_angles()
    for i, b in enumerate(boards):
        at = simulate(b["mirrors"], b["targets"], b["angle"])
        assert at["won"] and at["reason"] == "cleared", "board %d unsolved" % (i + 1)
        _wins, runs = winning_runs(b["mirrors"], b["targets"], angles_grid)
        if b["base"]:
            info = "base"
        else:
            info = "ok"
        width = sum(e - s + 1 for s, e in runs) * SWEEP_STEP
        sys.stderr.write("board %2d %-16s angle %6.1f mirrors %d targets %d refl %d runs %d width %.2f %s\n" % (
            i + 1, b["name"], b["angle"], len(b["mirrors"]), len(b["targets"]), at["reflections"],
            len(runs), width, info))
    for result in new_boards:
        sys.stdout.write(template_line(result["name"], result["angle"], result["mirrors"], result["count"]) + "\n")
    widths = [r["width"] for r in new_boards]
    sys.stderr.write("generated %d new boards (%d base); window widths %.2f..%.2f deg; all unique\n" % (
        len(new_boards), BASE_COUNT, min(widths), max(widths)))


if __name__ == "__main__":
    main()
