#!/usr/bin/env python3
"""Good Eye level generator: 200 fixed, original convex shapes with pass targets.

Deterministic (fixed seed), stdlib only. Without arguments the script builds the
levels, verifies the level plan and prints the report. With --write it also
rewrites games/good-eye/scripts/level_data.gd, which the game preloads.

Each level is a convex outline plus a target: a cut passes when it splits the
area within `target` percentage points of an even 50/50 split.

Passability mirrors scripts/split_geometry.gd (same clipping and scoring).
The search covers exactly the cuts the buttons can reach from a fresh round:
  * Turn buttons add or subtract 10 degrees, wrapped into [-90, 90).
  * Move buttons add or subtract 0.03, clamped to [-0.26, 0.26].
The reachable offsets are found by a breadth-first search, not assumed. Every
level must beat its target by MARGIN, so float noise cannot flip a verdict.

Level plan (mirrors scripts/level_plan.gd and tests/test_level_plan.gd):
  * Ideas are shape features computed from the board data by `tags_of()`:
    corners_3 .. corners_12 (vertex count), rect (four right angles), long
    (elongation at least LONG_AT) and tol_* (target 3.5 points or tighter). The
    tol ideas are accumulative: a board keeps every tolerance idea its target reaches.
  * Board 1 is a triangle at target 4.0, the smallest set of ideas. Each board adds
    at most one idea not seen earlier, a new idea arrives at least every 12 boards,
    and the last new idea falls at board 188 (INTRO). Each new idea is reused on the
    next two boards.
  * Breathers are boards 9, 18, ..., 198 (BREATHER_EVERY): triangles at the current
    target. Board 9 is the exception: it is at 4.5, because boards 5-8 are triangles
    at 4.0 and a breather must score below their mean.
  * Difficulty is `difficulty()`: corners + 2 * (TARGET_START - target). A breather
    scores below the mean of the four boards before it and below the board after.
"""

import json
import math
import pathlib
import random
import re
import sys

COUNT = 200
SEED = 20261129
EPS = 1e-6
MARGIN = 0.05
TARGET_START = 4.0
ANGLE_STEP = 10
MOVE_STEP = 3          # hundredths of a shape unit (0.03)
OFFSET_LIMIT = 26      # hundredths of a shape unit (0.26)
RADIUS_MAX = 0.45      # keeps every outline inside the board
LONG_AT = 2.0          # elongation (widest / narrowest width) at or above this is "long"
PLAIN_MAX = 1.5        # boards without the long idea stay below this elongation
LONG_STRETCH = 2.2     # x-stretch applied to long outlines before fitting
RECT_COS = 0.02        # adjacent-edge |cos| below this counts as a right angle
RECT_SPAN = 3          # boards that use a rectangle after its introduction
LONG_SPAN = 3          # boards that use a long outline after its introduction
BREATHER_EVERY = 9     # boards 9, 18, ... 198 (1-based) are breathers
MAX_GAP = 12
TRIES = 40000
ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT_PATH = pathlib.Path(__file__).resolve().parents[2] / "games" / "good-eye" / "scripts" / "level_data.gd"

# Tolerance ideas: target at or below each value. Keys match IDEA_NAMES and level_plan.gd.
TOL_STEPS = [("tol_3_5", 3.5), ("tol_3_0", 3.0), ("tol_2_5", 2.5),
             ("tol_2_0", 2.0), ("tol_1_75", 1.75), ("tol_1_5", 1.5)]

# (board, idea) for every introduction, 1-based. Each is the first board that shows
# the idea. tol_3_5 is the gentlest new idea: the same triangle with a target of 3.5 instead
# of 4.0, so it arrives on board 2. The rest were re-timed to keep every gap at most 12 and
# to keep corner and rect ideas off the board before a breather (their reuse boards must not
# be triangles). Found by a search over the schedule (see DESIGN.md § Level plan).
INTRO = [
    (1, "corners_3"), (2, "tol_3_5"), (12, "corners_4"), (24, "corners_5"),
    (35, "tol_3_0"), (47, "corners_6"), (59, "rect"), (69, "corners_7"),
    (80, "tol_2_5"), (92, "corners_8"), (104, "long"), (116, "tol_2_0"),
    (128, "corners_9"), (140, "corners_10"), (152, "tol_1_75"), (164, "corners_11"),
    (176, "corners_12"), (188, "tol_1_5"),
]

IDEA_NAMES = {
    "corners_3": "a triangle: three corners",
    "corners_4": "four corners",
    "corners_5": "five corners",
    "corners_6": "six corners",
    "corners_7": "seven corners",
    "corners_8": "eight corners",
    "corners_9": "nine corners",
    "corners_10": "ten corners",
    "corners_11": "eleven corners",
    "corners_12": "twelve corners",
    "rect": "a rectangle: four square corners",
    "long": "a long, thin shape",
    "tol_3_5": "a target of 3.5 points or tighter",
    "tol_3_0": "a target of 3.0 points or tighter",
    "tol_2_5": "a target of 2.5 points or tighter",
    "tol_2_0": "a target of 2.0 points or tighter",
    "tol_1_75": "a target of 1.75 points or tighter",
    "tol_1_5": "a target of 1.5 points, the tightest",
}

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
NAME_ADJECTIVES = ["Amber", "Birch", "Cobalt", "Dapple", "Eider", "Fallow", "Gilded",
                   "Hollow", "Ivory", "Juniper", "Kestrel", "Linden", "Marsh", "Nimble"]
NAME_NOUNS = ["Harbor", "Meadow", "Ridge", "Lantern", "Orchard", "Quay", "Thicket",
              "Garden", "Path", "Brook"]
NAMES_ALL = NAMES + ["%s %s" % (adj, noun) for adj in NAME_ADJECTIVES for noun in NAME_NOUNS]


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


# ---- Ideas: shape features read from the outline (mirrors level_plan.gd) -----

def is_rect(points):
    if len(points) != 4:
        return False
    for i in range(4):
        a = points[i - 1]
        b = points[i]
        c = points[(i + 1) % 4]
        e1 = (a[0] - b[0], a[1] - b[1])
        e2 = (c[0] - b[0], c[1] - b[1])
        cosine = (e1[0] * e2[0] + e1[1] * e2[1]) / (math.hypot(*e1) * math.hypot(*e2))
        if abs(cosine) >= RECT_COS:
            return False
    return True


def elongation(points):
    """Widest over narrowest projection, checked at 36 directions over a half turn."""
    widths = []
    for k in range(36):
        angle = math.pi * k / 36.0
        projected = [x * math.cos(angle) + y * math.sin(angle) for x, y in points]
        widths.append(max(projected) - min(projected))
    return max(widths) / min(widths)


def tags_of(level):
    """Sorted idea tags of one board, computed from its outline and target."""
    tags = {"corners_%d" % len(level["points"])}
    if is_rect(level["points"]):
        tags.add("rect")
    if elongation(level["points"]) >= LONG_AT:
        tags.add("long")
    for tag, tier in TOL_STEPS:
        if level["target"] <= tier + 1e-9:
            tags.add(tag)
    return sorted(tags)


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


def finish(points, vertices):
    """Hull, centre, round and validate. None when the outline is not a clean convex shape."""
    hull = convex_hull(points)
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


def candidate(rng, vertices, spread, stretch):
    """Points on a wobbly circle are in convex position, so the vertex count is exact."""
    points = []
    for i in range(vertices):
        t = 2.0 * math.pi * (i + rng.uniform(-0.3, 0.3)) / vertices
        r = 0.36 * (1.0 + rng.uniform(-spread, spread))
        points.append((r * math.cos(t) * stretch, r * math.sin(t)))
    # Free rotation: the outline must not line up with the 10 degree turn grid.
    turn = rng.uniform(0.0, 2.0 * math.pi)
    rotated = [(x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn))
               for x, y in points]
    return finish(rotated, vertices)


def rect_candidate(rng):
    """Four right angles, aspect 1.1 to 1.35, so the plain-shape elongation limit holds."""
    width = rng.uniform(0.5, 0.8)
    height = width / rng.uniform(1.1, 1.35)
    turn = rng.uniform(0.0, 2.0 * math.pi)
    corners = [(-width / 2, -height / 2), (width / 2, -height / 2),
               (width / 2, height / 2), (-width / 2, height / 2)]
    rotated = [(x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn))
               for x, y in corners]
    return finish(rotated, 4)


def make_shape(rng, spec, spread):
    if spec["rect"]:
        return rect_candidate(rng)
    points = candidate(rng, spec["corners"], spread, LONG_STRETCH if spec["long"] else 1.0)
    if points is None:
        return None
    if spec["long"]:
        return points if elongation(points) >= LONG_AT else None
    return points if elongation(points) < PLAIN_MAX else None


def signature(points):
    """Invariant under rotation, reflection and translation: sorted pairwise distances."""
    distances = []
    for i in range(len(points)):
        for j in range(i + 1, len(points)):
            distances.append(int(round(math.dist(points[i], points[j]) * 100)))
    distances.sort()
    return (len(points), int(round(area(points) * 100)), tuple(distances))


# ---- Plan ---------------------------------------------------------------------

def plan():
    """Per-board specs (1-based order): corners, target, rect, long, breather."""
    intro = dict(INTRO)
    tolerance = dict(TOL_STEPS)
    specs = []
    corners = 3
    target = TARGET_START
    rect_until = 0
    long_until = 0
    for number in range(1, COUNT + 1):
        idea = intro.get(number)
        if idea and idea.startswith("corners_"):
            corners = int(idea.split("_")[1])
        elif idea and idea.startswith("tol_"):
            target = tolerance[idea]
        elif idea == "rect":
            rect_until = number + RECT_SPAN - 1
        elif idea == "long":
            long_until = number + LONG_SPAN - 1
        if number % BREATHER_EVERY == 0:
            assert not idea, "an idea may not land on a breather (board %d)" % number
            # Breather 9 sits one step looser than the triangles before it (boards 5-8 are at
            # 3.5 now that tol_3_5 arrives on board 2): 4.0 scores below their mean.
            breather_target = 4.5 if target == TARGET_START else target
            if number == BREATHER_EVERY and target == 3.5:
                breather_target = TARGET_START
            specs.append({"corners": 3, "target": breather_target, "rect": False,
                          "long": False, "breather": True})
        else:
            rect = number <= rect_until
            specs.append({"corners": 4 if rect else corners, "target": target, "rect": rect,
                          "long": number <= long_until, "breather": False})
    return specs


# ---- Build --------------------------------------------------------------------

def build():
    rng = random.Random(SEED)
    levels = []
    seen = set()
    for index, spec in enumerate(plan()):
        spread = 0.06 + 0.16 * (index / (COUNT - 1))
        found = None
        for _ in range(TRIES):
            points = make_shape(rng, spec, spread)
            if points is None:
                continue
            key = signature(points)
            if key in seen:
                continue
            best = best_reachable(points)
            if best is None or best[0] > spec["target"] - MARGIN:
                continue
            found = (points, best)
            break
        if found is None:
            sys.exit("no passable shape found for level %d (%s)" % (index + 1, spec))
        points, best = found
        seen.add(signature(points))
        levels.append({
            "name": NAMES_ALL[index],
            "target": spec["target"],
            "points": points,
            "best": best,
            "breather": spec["breather"],
        })
    return levels


def difficulty(level):
    """Corners plus a tightness term: a tighter target than TARGET_START adds 2 per point."""
    return len(level["points"]) + 2.0 * (TARGET_START - level["target"])


def breathers():
    return [number for number in range(BREATHER_EVERY, COUNT + 1, BREATHER_EVERY)]


def verify(levels):
    """Checks the level plan the same way tests/test_level_plan.gd and test_breathers.gd do."""
    failures = []
    if len(levels) != COUNT:
        failures.append("expected %d boards, got %d" % (COUNT, len(levels)))
    if len(set(level["name"] for level in levels)) != len(levels):
        failures.append("names must be unique")
    if any(len(level["name"]) > 24 for level in levels):
        failures.append("names must be at most 24 characters")

    seen = set()
    intro = []
    tags_by_board = []
    for number, level in enumerate(levels, 1):
        tags = tags_of(level)
        tags_by_board.append(tags)
        for tag in tags:
            if tag not in IDEA_NAMES:
                failures.append("board %d idea %s has no name" % (number, tag))
        new = [tag for tag in tags if tag not in seen]
        if len(new) > 1:
            failures.append("board %d adds more than one idea: %s" % (number, new))
        elif new:
            intro.append((number, new[0]))
        seen.update(tags)

    first = len(tags_by_board[0])
    for number, tags in enumerate(tags_by_board[1:], 2):
        if len(tags) < first:
            failures.append("board %d has fewer ideas than board 1" % number)

    for previous, current in zip(intro, intro[1:]):
        if current[0] - previous[0] > MAX_GAP:
            failures.append("idea %s (board %d) follows %s (board %d) by more than %d boards"
                            % (current[1], current[0], previous[1], previous[0], MAX_GAP))
    if not intro or intro[-1][0] < COUNT - MAX_GAP:
        failures.append("the last new idea must be at or after board %d" % (COUNT - MAX_GAP))
    if [(number, tag) for number, tag in intro] != INTRO:
        failures.append("the idea schedule differs from INTRO")

    for number, tag in intro:
        for follow in range(number + 1, min(number + 2, COUNT) + 1):
            if tag not in tags_by_board[follow - 1]:
                failures.append("idea %s from board %d is not reused on board %d" % (tag, number, follow))

    scores = [difficulty(level) for level in levels]
    ascending = sorted(scores)
    if scores[0] > ascending[2]:
        failures.append("board 1 is not among the 3 easiest")
    for board in breathers():
        index = board - 1
        if not (4 * scores[index] < sum(scores[index - 4:index]) and scores[index] < scores[index + 1]):
            failures.append("board %d is not a breather" % board)
    for k in range(1, len(breathers()) + 1):
        window = range(BREATHER_EVERY * k - 1, BREATHER_EVERY * k + 2)
        if not any(number in breathers() for number in window):
            failures.append("no breather in boards %d-%d" % (window[0], window[-1]))
    return intro, failures


# ---- Output -------------------------------------------------------------------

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
        lines.append('    {"name": "%s", "target": %.2f, "points": [%s]},' %
                     (level["name"], level["target"], flat))
    lines.append("]")
    return "\n".join(lines) + "\n"


def main():
    # Sanity: the button grid really is the 18 x 53 set the game can reach.
    angles = reachable_angles()
    offsets = reachable_offsets()
    assert len(angles) == 18 and angles[0] == -90 and angles[-1] == 80, angles
    assert len(offsets) == 53 and offsets[0] == -26 and offsets[-1] == 26, offsets
    assert len(NAMES_ALL) == COUNT and len(set(NAMES_ALL)) == COUNT, "names must be unique"

    levels = build()
    for index, level in enumerate(levels):
        assert len(convex_hull(level["points"])) == len(level["points"]), index
        assert level["best"][0] <= level["target"] - MARGIN, index
    intro, failures = verify(levels)
    if failures:
        sys.exit("level plan failed:\n  " + "\n  ".join(failures))

    if "--write" in sys.argv:
        OUT_PATH.write_text(render(levels), encoding="utf-8")
        print("wrote %s" % OUT_PATH)
    else:
        print("plan verified; not written (pass --write to rewrite level_data.gd)")

    print("levels=%d control angles=%d offsets=%d" % (len(levels), len(angles), len(offsets)))
    print("idea schedule (board: new idea): " + ", ".join("%d: %s" % (n, t) for n, t in intro))
    print("breathers: " + ", ".join(str(b) for b in breathers()))
    print("%-3s %-22s %2s %6s %6s %6s %7s  %s" % ("#", "name", "n", "target", "elong", "score", "best", "cut(angle, offset)"))
    for index, level in enumerate(levels, 1):
        error, angle, offset = level["best"]
        mark = " breather" if level["breather"] else ""
        print("%-3d %-22s %2d %6.2f %6.2f %6.2f %7.3f  (%g, %g)%s" % (
            index, level["name"], len(level["points"]), level["target"],
            elongation(level["points"]), difficulty(level), error, angle, offset, mark))


def shipped_signatures():
    """Shape signatures of the boards in level_data.gd (flat points, as shipped)."""
    text = OUT_PATH.read_text(encoding="utf-8")
    pattern = re.compile(r'\{"name": "([^"]*)", "target": ([0-9.]+), "points": \[([^\]]*)\]\}')
    keys = set()
    for _name, _target, flat in pattern.findall(text):
        values = [float(v) for v in flat.split(",")]
        points = [(values[i], values[i + 1]) for i in range(0, len(values), 2)]
        keys.add(signature(points))
    count = int(re.search(r"const COUNT: int = (\d+)", text).group(1))
    assert len(keys) == count, "shipped signatures %d, COUNT %d" % (len(keys), count)
    return keys


def fresh_ok(points, target, best, shipped, seen):
    """Independent checks for one fresh outline and its best reachable cut."""
    vertices = len(points)
    if len(convex_hull(points)) != vertices or not 0.12 <= area(points) <= 0.5:
        return False
    if best is None:
        return False
    error, angle, offset = best
    if angle not in reachable_angles() or round(offset * 100) not in reachable_offsets():
        return False
    recheck = evaluate_error(points, angle, offset)
    if recheck is None or abs(recheck - error) > 1e-9:
        return False
    if error > target - MARGIN:
        return False
    key = signature(points)
    return key not in shipped and key not in seen


# Names for fresh boards only, in order, skipping every shipped name (24 characters max).
FRESH_NAMES = [
    "Spoon Handle", "Church Bell", "Bread Knife", "Sunny Pebble", "Milk Jug", "Hat Pin",
    "Garden Gate", "Mended Teacup", "Lost Glove", "Rocking Chair", "Pocket Watch",
    "Red Umbrella", "Button Tin", "Garden Snail", "Coat Hook", "Fishing Float", "Sailor Knot",
    "Kitchen Spoon", "Garden Trowel", "Tea Cosy", "Brass Key", "Old Lantern", "Pear Slice",
    "Teapot Lid", "Stone Step", "Wool Ball", "Window Latch", "Bicycle Bell", "Clock Hands",
    "Acorn Cap", "Bee Hive", "Cup Handle", "Wooden Spoon", "Pine Cone", "Apple Core",
    "Tulip Bud", "Quill Pen", "Wrench Head", "Hedge Shears", "Cricket Bat", "Egg Timer",
    "Iron Anchor", "Compass Needle", "Glass Marble", "Bobbin Spool", "Pill Box", "Beach Pebble",
    "Kite Tail", "Thimble Cap", "Spinning Top", "Hair Ribbon", "Slate Board", "Sewing Needle",
    "Mug Ring", "Porch Swing", "Doorbell Chime", "Letter Slot", "Bird Feeder", "Watering Can",
    "Picnic Blanket", "Lemon Peel", "Cabbage Leaf", "Chess Knight", "Fern Frond", "Weathervane",
]


def fresh_main(argv):
    """`--fresh SEED [--count N] [--out PATH]`: new outlines, never written into games/."""
    import argparse
    import time
    parser = argparse.ArgumentParser(description="Make fresh verified Good Eye outlines (not shipped).")
    parser.add_argument("--fresh", type=int, required=True, metavar="SEED")
    parser.add_argument("--count", type=int, default=20)
    parser.add_argument("--out", type=pathlib.Path, default=None)
    args = parser.parse_args(argv[1:])
    start = time.time()
    shipped = shipped_signatures()
    rng = random.Random(args.fresh)
    seen = set()
    boards = []
    targets = [TARGET_START, 3.5, 3.0, 2.5, 2.0]
    for k in range(args.count):
        found = None
        for _ in range(TRIES):
            spec = {"corners": rng.randint(3, 8), "rect": False, "long": False}
            target = rng.choice(targets)
            points = make_shape(rng, spec, rng.uniform(0.06, 0.22))
            if points is None:
                continue
            key = signature(points)
            if key in shipped or key in seen:
                continue
            best = best_reachable(points)
            if best is None or best[0] > target - MARGIN:
                continue
            found = (points, target, best)
            break
        if found is None:
            continue
        points, target, best = found
        seen.add(signature(points))
        boards.append({"points": [[round(x, 3), round(y, 3)] for x, y in points],
                       "target": target, "best": list(best)})
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        print("FRESH_NAMES contains duplicates")
        return 1
    name_pool = [name for name in FRESH_NAMES if name not in set(NAMES_ALL) and len(name) <= 24]
    if len(name_pool) < len(boards):
        print("not enough unused fresh names: need %d, have %d" % (len(boards), len(name_pool)))
        return 1
    for board, name in zip(boards, name_pool):
        board["name"] = name
    verified = 0
    for board in boards:
        pts = [tuple(p) for p in board["points"]]
        if fresh_ok(pts, board["target"], tuple(board["best"]), shipped, set()):
            verified += 1
    duplicates = sum(1 for board in boards if signature([tuple(p) for p in board["points"]]) in shipped)
    if args.out is not None:
        out = args.out.resolve()
        if ROOT / "games" in out.parents:
            print("refusing to write under games/: %s" % out, file=sys.stderr)
            return 2
        out.write_text(json.dumps(boards, separators=(",", ":")) + "\n", encoding="utf-8")
    made = len(boards)
    print("FRESH good-eye seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f" % (
        args.fresh, made, verified, duplicates, time.time() - start))
    return 0 if made == verified == args.count and duplicates == 0 else 1


if __name__ == "__main__":
    if "--fresh" in sys.argv:
        sys.exit(fresh_main(sys.argv))
    main()
