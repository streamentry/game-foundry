extends RefCounted
## Ideas a board uses, computed from the board data (DESIGN.md § Level plan).
## tools/levelgen/good-eye.py mirrors these rules in tags_of(); keep them in step.

const IDEA_NAMES := {
    "corners_3": "a triangle: three corners",  # z4: not ui
    "corners_4": "four corners",  # z4: not ui
    "corners_5": "five corners",  # z4: not ui
    "corners_6": "six corners",  # z4: not ui
    "corners_7": "seven corners",  # z4: not ui
    "corners_8": "eight corners",  # z4: not ui
    "corners_9": "nine corners",  # z4: not ui
    "corners_10": "ten corners",  # z4: not ui
    "corners_11": "eleven corners",  # z4: not ui
    "corners_12": "twelve corners",  # z4: not ui
    "rect": "a rectangle: four square corners",  # z4: not ui
    "long": "a long, thin shape",  # z4: not ui
    "tol_3_5": "a target of 3.5 points or tighter",  # z4: not ui
    "tol_3_0": "a target of 3.0 points or tighter",  # z4: not ui
    "tol_2_5": "a target of 2.5 points or tighter",  # z4: not ui
    "tol_2_0": "a target of 2.0 points or tighter",  # z4: not ui
    "tol_1_75": "a target of 1.75 points or tighter",  # z4: not ui
    "tol_1_5": "a target of 1.5 points, the tightest",  # z4: not ui
}

## Tolerance ideas: a board has each one whose target is at or below its value.
const TOL_STEPS := {
    "tol_3_5": 3.5,
    "tol_3_0": 3.0,
    "tol_2_5": 2.5,
    "tol_2_0": 2.0,
    "tol_1_75": 1.75,
    "tol_1_5": 1.5,
}
const LONG_AT: float = 2.0
const RECT_COS: float = 0.02


## Sorted idea tags used by one board. Each tag is a key of IDEA_NAMES.
static func ideas_in(level: Dictionary) -> Array:
    var tags: Dictionary = {}
    var flat: Array = level["points"]
    var points: Array = []
    for i in range(0, flat.size(), 2):
        points.append(Vector2(float(flat[i]), float(flat[i + 1])))
    tags["corners_%d" % points.size()] = true
    if _is_rect(points):
        tags["rect"] = true
    if _elongation(points) >= LONG_AT:
        tags["long"] = true
    var target: float = float(level["target"])
    for tag in TOL_STEPS:
        if target <= float(TOL_STEPS[tag]) + 0.0001:
            tags[tag] = true
    var out: Array = tags.keys()
    out.sort()
    return out


## Four right angles: every adjacent pair of edges is close to perpendicular.
static func _is_rect(points: Array) -> bool:
    if points.size() != 4:
        return false
    for i in range(4):
        var a: Vector2 = points[(i + 3) % 4]
        var b: Vector2 = points[i]
        var c: Vector2 = points[(i + 1) % 4]
        var e1: Vector2 = a - b
        var e2: Vector2 = c - b
        var cosine: float = e1.dot(e2) / (e1.length() * e2.length())
        if absf(cosine) >= RECT_COS:
            return false
    return true


## Widest over narrowest projection, checked at 36 directions over a half turn.
static func _elongation(points: Array) -> float:
    var least: float = INF
    var most: float = 0.0
    for k in range(36):
        var angle: float = PI * float(k) / 36.0
        var axis := Vector2(cos(angle), sin(angle))
        var low: float = INF
        var high: float = -INF
        for point in points:
            var projected: float = (point as Vector2).dot(axis)
            low = minf(low, projected)
            high = maxf(high, projected)
        least = minf(least, high - low)
        most = maxf(most, high - low)
    return most / least
