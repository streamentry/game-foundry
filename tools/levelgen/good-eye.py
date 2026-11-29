#!/usr/bin/env python3
"""Good Eye level generator: 60 fixed, original convex shapes with pass targets.

Deterministic (fixed seed), stdlib only. Writes
games/good-eye/scripts/level_data.gd, which the game preloads.

Each level is a convex outline plus a target: a cut passes when it splits the
area within `target` percentage points of an even 50/50 split.

Passability mirrors scripts/split_geometry.gd (same clipping and scoring).
The search covers exactly the cuts the buttons can reach from a fresh round:
  * Turn buttons add or subtract 10 degrees, wrapped into [-90, 90).
  * Move buttons add or subtract 0.03, clamped to [-0.26, 0.26].
The reachable offsets are found by a breadth-first search, not assumed. Every
level must beat its target by MARGIN, so float noise cannot flip a verdict.

Breathers: `breather_order` reorders the built levels so that every 9th board
(positions 9, 18, 27, 36, 45, 54, 1-based) is an easier "breather". Difficulty is
`difficulty()`: corners + 2 * (TARGET_START - target). Board 1 stays the easiest.
"""

import math
import pathlib
import random
import sys

COUNT = 60
SEED = 20261129
EPS = 1e-6
MARGIN = 0.05
TARGET_START = 4.0
TARGET_END = 1.5
ANGLE_STEP = 10
MOVE_STEP = 3          # hundredths of a shape unit (0.03)
OFFSET_LIMIT = 26      # hundredths of a shape unit (0.26)
RADIUS_MAX = 0.45      # keeps every outline inside the board
BREATHER_EVERY = 9        # board 9, 18, ... 54 (1-based) is a breather
OUT_PATH = pathlib.Path(__file__).resolve().parents[2] / "games" / "good-eye" / "scripts" / "level_data.gd"

NAMES = [
    "First Glance", "Warm Stone", "Tin Kettle", "Open Book", "Thumb Print",
    "Lily Pad", "Brass Button", "Paper Kite", "Quiet Loaf", "River Pebble",
    "Sugar Cube", "Old Quilt", "Harbor Sail", "Willow Leaf", "Clay Bowl",
    "Hill Ridge", "Copper Coin", "Blue Tile", "Fern Frond", "Cloud Patch",
    "Garden Bench", "Satchel", "Bent Bridge", "Canvas Wedge", "Turnip Field",
    "Cracked Slate", "Lantern Glass", "Trail Map", "Long Shadow", "Glazed Dish",
    "Tilted Roof", "Sea Glass", "Mossy Rock", "Pocket Watch", "Flint Blade",
    "Wind Chime", "Oak Shield", "Ferry Dock", "Harvest Moon", "Iron Gate",
    "Lean Arrow", "Sun Dial", "Cedar Chest", "Split Nettle", "Ember Cloak",
    "Salt Flat", "Wayfarer Coat", "Night Ferry", "Crooked Path", "Broad Anchor",
    "Thin Ridge", "Cobble Lane", "Thorn Hedge", "Drift Mill", "Gale Kite",
    "Shale Wing", "Velvet Hook", "Storm Wedge", "Last Harbor", "Evergreen Cut",
]


# ---- Controls: the cuts a player can reach with the buttons -------------------

def wrap_angle(value):
    # shape_board.gd: wrapf(angle + step + 90, 0, 180) - 90
    return (value + 90) % 180 - 90


def reachable_angles():
    seen = {0}
    pending = [0]
    while pending:
        current = pending.pop()
        for step in (ANGLE_STEP, -ANGLE_STEP):
            nxt = wrap_angle(current + step)
            if nxt not in seen:
                seen.add(nxt)
                pending.append(nxt)
    return sorted(seen)


def reachable_offsets():
    # shape_board.gd: clamp(offset + step, -0.26, 0.26), in hundredths.
    seen = {0}
    pending = [0]
    while pending:
        current = pending.pop()
        for step in (MOVE_STEP, -MOVE_STEP):
            nxt = max(-OFFSET_LIMIT, min(OFFSET_LIMIT, current + step))
            if nxt not in seen:
                seen.add(nxt)
                pending.append(nxt)
    return sorted(seen)


# ---- Geometry: port of scripts/split_geometry.gd ------------------------------

def area(points):
    if len(points) < 3:
        return 0.0
    double_area = 0.0
    for i, (px, py) in enumerate(points):
        qx, qy = points[(i + 1) % len(points)]
        double_area += px * qy - qx * py
    return abs(double_area) * 0.5


def _clip(points, origin, normal, positive):
    output = []

    def append_unique(point):
        if not output or math.dist(output[-1], point) ** 2 > EPS * EPS:
            output.append(point)

    count = len(points)
    for i in range(count):
        start = points[i]
        finish = points[(i + 1) % count]
        start_d = (start[0] - origin[0]) * normal[0] + (start[1] - origin[1]) * normal[1]
        end_d = (finish[0] - origin[0]) * normal[0] + (finish[1] - origin[1]) * normal[1]
        if positive:
            start_in = start_d >= -EPS
            end_in = end_d >= -EPS
        else:
            start_in = start_d <= EPS
            end_in = end_d <= EPS
        if start_in != end_in:
            denominator = start_d - end_d
            if abs(denominator) > EPS:
                fraction = min(1.0, max(0.0, start_d / denominator))
                append_unique((start[0] + (finish[0] - start[0]) * fraction,
                               start[1] + (finish[1] - start[1]) * fraction))
        if end_in:
            append_unique(finish)
    if len(output) > 1 and math.dist(output[0], output[-1]) ** 2 <= EPS * EPS:
        output.pop()
    return output


def evaluate_error(points, angle_degrees, offset):
    """Points from perfect (|50 - percent A|), or None when the cut is invalid."""
    total = area(points)
    if total <= EPS:
        return None
    radians = math.radians(angle_degrees)
    normal = (-math.sin(radians), math.cos(radians))
    origin = (normal[0] * offset, normal[1] * offset)
    part_a = _clip(points, origin, normal, True)
    part_b = _clip(points, origin, normal, False)
    a = area(part_a)
    b = area(part_b)
    if a <= EPS or b <= EPS:
        return None
    if abs(a + b - total) > max(EPS * 2.0, total * 0.00001):
        return None
    percent_a = min(100.0, max(0.0, 100.0 * a / total))
    return abs(50.0 - percent_a)


def best_reachable(points):
    """(error, angle, offset) with the lowest error among the button-reachable cuts."""
    best = None
    for angle in reachable_angles():
        for hundredths in reachable_offsets():
            error = evaluate_error(points, float(angle), hundredths / 100.0)
            if error is None:
                continue
            if best is None or error < best[0]:
                best = (error, float(angle), hundredths / 100.0)
    return best


# ---- Shapes -------------------------------------------------------------------

def convex_hull(points):
    pts = sorted(set(points))
    if len(pts) <= 2:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower = []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    upper = []
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def centre_and_fit(points):
    total = area(points)
    cx = sum((points[i][0] + points[(i + 1) % len(points)][0]) *
             (points[i][0] * points[(i + 1) % len(points)][1] - points[(i + 1) % len(points)][0] * points[i][1])
             for i in range(len(points))) / (6.0 * total)
    cy = sum((points[i][1] + points[(i + 1) % len(points)][1]) *
             (points[i][0] * points[(i + 1) % len(points)][1] - points[(i + 1) % len(points)][0] * points[i][1])
             for i in range(len(points))) / (6.0 * total)
    shifted = [(x - cx, y - cy) for x, y in points]
    extent = max(max(abs(x), abs(y)) for x, y in shifted)
    scale = min(1.0, RADIUS_MAX / extent)
    return [(x * scale, y * scale) for x, y in shifted]


def candidate(rng, vertices, spread, symmetric):
    """Points on a wobbly circle are in convex position, so the vertex count is exact."""
    points = []
    if symmetric:
        upper = vertices // 2
        for k in range(upper):
            t = math.pi * (k + 1 + rng.uniform(-0.25, 0.25)) / (upper + 1)
            r = 0.36 * (1.0 + rng.uniform(-spread, spread))
            x, y = r * math.cos(t), r * math.sin(t)
            points.append((x, y))
            # Near-symmetric: the mirror image is slightly off, so the axis is not exact.
            points.append((x, -y * (1.0 + rng.uniform(-0.03, 0.03))))
        if vertices % 2:
            points.append((0.36 * (1.0 + rng.uniform(-spread, spread)), 0.0))
    else:
        for i in range(vertices):
            t = 2.0 * math.pi * (i + rng.uniform(-0.3, 0.3)) / vertices
            r = 0.36 * (1.0 + rng.uniform(-spread, spread))
            points.append((r * math.cos(t), r * math.sin(t)))
    # Free rotation: the symmetry axis must not line up with the 10 degree turn grid.
    turn = rng.uniform(0.0, 2.0 * math.pi)
    rotated = [(x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn))
               for x, y in points]
    hull = convex_hull(rotated)
    if len(hull) != vertices:
        return None
    fitted = [(round(x, 3), round(y, 3)) for x, y in centre_and_fit(hull)]
    if len(convex_hull(fitted)) != vertices:
        return None
    if not 0.12 <= area(fitted) <= 0.5:
        return None
    for i in range(vertices):
        a = fitted[i - 1]
        b = fitted[i]
        c = fitted[(i + 1) % vertices]
        cross = (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])
        if abs(cross) < 0.002 or math.dist(a, b) < 0.06:
            return None
    return fitted


def signature(points):
    """Invariant under rotation, reflection and translation: sorted pairwise distances."""
    distances = []
    for i in range(len(points)):
        for j in range(i + 1, len(points)):
            distances.append(int(round(math.dist(points[i], points[j]) * 100)))
    distances.sort()
    return (len(points), int(round(area(points) * 100)), tuple(distances))


# ---- Build --------------------------------------------------------------------

def level_plan(index):
    """Ramp: 4 -> 12 vertices, symmetry early, wider irregularity later, target 4.0 -> 1.5."""
    t = index / (COUNT - 1)
    vertices = 4 + (index * 9) // COUNT
    target = round(TARGET_START - (TARGET_START - TARGET_END) * t, 1)
    spread = 0.06 + 0.16 * t
    return vertices, target, spread


def build():
    rng = random.Random(SEED)
    levels = []
    seen = set()
    for index in range(COUNT):
        vertices, target, spread = level_plan(index)
        symmetric = index < 10 or (index < 20 and rng.random() < 0.3)
        found = None
        for _ in range(40000):
            points = candidate(rng, vertices, spread, symmetric)
            if points is None:
                continue
            key = signature(points)
            if key in seen:
                continue
            best = best_reachable(points)
            if best is None or best[0] > target - MARGIN:
                continue
            found = (points, best)
            break
        if found is None:
            sys.exit("no passable shape found for level %d" % (index + 1))
        points, best = found
        seen.add(signature(points))
        levels.append({
            "name": NAMES[index],
            "target": target,
            "points": points,
            "best": best,
            "symmetric": symmetric,
        })
    return breather_order(levels)


def difficulty(level):
    """Corners plus a tightness term: a tighter target than TARGET_START adds 2 per point."""
    return len(level["points"]) + 2.0 * (TARGET_START - level["target"])


def breather_order(levels):
    """Fixed permutation of the levels with a breather every BREATHER_EVERY boards.

    Ranked by difficulty (ties by build index), the boards are cut into groups of
    BREATHER_EVERY. Each group plays its non-breathers in ascending order and ends
    with its easiest board as the breather, so a breather is below the four boards
    before it and below the board after it. The first group is the exception:
    board 1 is the easiest board and stays first, so its breather is the easiest of
    the rest. The last group has no breather at the end of the list.
    """
    ranked = sorted(range(len(levels)), key=lambda i: (difficulty(levels[i]), i))
    order = []
    full_groups = len(levels) // BREATHER_EVERY
    for group in range(full_groups):
        members = ranked[group * BREATHER_EVERY:(group + 1) * BREATHER_EVERY]
        if group == 0:
            breather = members[1]
            order += [members[0]] + members[2:] + [breather]
        else:
            order += members[1:] + [members[0]]
    order += ranked[full_groups * BREATHER_EVERY:]
    assert sorted(order) == list(range(len(levels)))
    return [levels[i] for i in order]


def render(levels):
    lines = [
        "extends RefCounted",
        "## Fixed Good Eye levels. GENERATED by tools/levelgen/good-eye.py; do not edit by hand.",
        "## target: largest allowed distance from an even split, in percentage points.",
        "## points: convex outline as flat [x, y, x, y, ...] in shape units (about -0.5 .. 0.5).",
        "",
        "const COUNT: int = %d" % len(levels),
        "",
        "const LEVELS: Array = [",
    ]
    for level in levels:
        flat = ", ".join("%.3f" % coordinate for point in level["points"] for coordinate in point)
        lines.append('    {"name": "%s", "target": %.1f, "points": [%s]},' %
                     (level["name"], level["target"], flat))
    lines.append("]")
    return "\n".join(lines) + "\n"


def main():
    # Sanity: the button grid really is the 18 x 53 set the game can reach.
    angles = reachable_angles()
    offsets = reachable_offsets()
    assert len(angles) == 18 and angles[0] == -90 and angles[-1] == 80, angles
    assert len(offsets) == 53 and offsets[0] == -26 and offsets[-1] == 26, offsets

    assert len(NAMES) == COUNT and len(set(NAMES)) == COUNT, "names must be unique"
    levels = build()
    for index, level in enumerate(levels):
        assert len(convex_hull(level["points"])) == len(level["points"]), index
        assert level["best"][0] <= level["target"] - MARGIN, index
    OUT_PATH.write_text(render(levels), encoding="utf-8")

    print("wrote %s" % OUT_PATH)
    print("levels=%d control angles=%d offsets=%d" % (len(levels), len(angles), len(offsets)))
    print("%-3s %-16s %2s %6s %6s %7s  %s" % ("#", "name", "n", "target", "score", "best", "cut(angle, offset)"))
    for index, level in enumerate(levels, 1):
        error, angle, offset = level["best"]
        mark = " breather" if index % BREATHER_EVERY == 0 and index < COUNT else ""
        print("%-3d %-16s %2d %6.1f %6.2f %7.3f  (%g, %g)%s" % (
            index, level["name"], len(level["points"]), level["target"], difficulty(level),
            error, angle, offset, mark))


if __name__ == "__main__":
    main()
