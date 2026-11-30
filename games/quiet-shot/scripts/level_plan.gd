extends RefCounted
## Idea tags of one Quiet Shot board, read from the board data: mirrors, targets and the
## authored angle (board_factory.gd make() puts it in `angle`). tools/levelgen/quiet-shot.py
## tags_of() mirrors these rules; tests/test_level_plan.gd checks the schedule.

const Rules = preload("res://scripts/ray_rules.gd")
const SWEEP_STEP: float = 0.05
const SWEEP_LAST: int = 1500
const SWEEP_LO: float = -85.0
const EDGE: float = 0.07
const PARALLEL_CROSS: float = 0.05
const COLLISION_EPS: float = 0.0001

const IDEA_NAMES := {
    "bounce": "A mirror turns the shot once", # z4: not ui
    "decoy": "A mirror the shot never touches", # z4: not ui
    "mirror2": "Two mirrors on the board", # z4: not ui
    "targets4": "A fourth target to clear", # z4: not ui
    "diagonal": "Angled mirrors, not only straight ones", # z4: not ui
    "shallow": "A flat aim, close to the right edge", # z4: not ui
    "long": "A long mirror", # z4: not ui
    "bounce2": "Two bounces on the winning path", # z4: not ui
    "edge": "A mirror that reaches the board edge", # z4: not ui
    "mirror3": "Three mirrors on the board", # z4: not ui
    "steep": "A steep aim, close to straight up", # z4: not ui
    "parallel": "Two mirrors that run parallel", # z4: not ui
    "bounce3": "Three bounces on the winning path", # z4: not ui
    "narrow": "A winning window under 3 degrees", # z4: not ui
    "self_cross": "A shot that crosses its own path", # z4: not ui
    "short": "A short mirror that is easy to miss", # z4: not ui
    "two_decoys": "Two mirrors the shot never touches", # z4: not ui
    "mirror4": "Four mirrors on the board", # z4: not ui
    "bounce4": "Four bounces, up to the reflection limit", # z4: not ui
}


## Idea tags for one board, in IDEA_NAMES order.
static func ideas_in(level: Dictionary) -> Array:
    var mirrors: Array = level.get("mirrors", [])
    var targets: Array = level.get("targets", [])
    var angle: float = float(level.get("angle", -45.0))
    var solved: Dictionary = Rules.simulate(level, angle)
    var reflections: int = int(solved["reflections"])
    var path: PackedVector2Array = solved["path"]
    var width: float = _window_width(level)
    var found: Dictionary = {}

    if reflections >= 1:
        found["bounce"] = true
    if reflections >= 2:
        found["bounce2"] = true
    if reflections >= 3:
        found["bounce3"] = true
    if reflections >= 4:
        found["bounce4"] = true
    if mirrors.size() >= 2:
        found["mirror2"] = true
    if mirrors.size() >= 3:
        found["mirror3"] = true
    if mirrors.size() >= 4:
        found["mirror4"] = true
    if targets.size() == 4:
        found["targets4"] = true

    var unused: int = 0
    for mirror in mirrors:
        var touched: bool = false
        for k in range(1, path.size() - 1):
            if _point_segment_distance(path[k], mirror["a"], mirror["b"]) < COLLISION_EPS:
                touched = true
                break
        if not touched:
            unused += 1
        var a: Vector2 = mirror["a"]
        var b: Vector2 = mirror["b"]
        if absf(b.x - a.x) > 0.02 and absf(b.y - a.y) > 0.02:
            found["diagonal"] = true
        if a.distance_to(b) >= 0.7:
            found["long"] = true
        if minf(minf(a.x, a.y), minf(b.x, b.y)) <= EDGE or maxf(maxf(a.x, a.y), maxf(b.x, b.y)) >= 1.0 - EDGE:
            found["edge"] = true
    if unused >= 1:
        found["decoy"] = true
    if unused >= 2:
        found["two_decoys"] = true
    for i in range(mirrors.size()):
        for j in range(i + 1, mirrors.size()):
            var ua: Vector2 = (mirrors[i]["b"] - mirrors[i]["a"]).normalized()
            var ub: Vector2 = (mirrors[j]["b"] - mirrors[j]["a"]).normalized()
            if absf(ua.cross(ub)) < PARALLEL_CROSS:
                found["parallel"] = true

    if angle >= -25.0:
        found["shallow"] = true
    if angle <= -65.0:
        found["steep"] = true
    if width < 3.0:
        found["narrow"] = true
    for mirror in mirrors:
        if mirror["a"].distance_to(mirror["b"]) < 0.4:
            found["short"] = true
    if _self_crosses(path):
        found["self_cross"] = true

    var tags: Array = []
    for tag in IDEA_NAMES.keys():
        if found.has(tag):
            tags.append(tag)
    return tags


## Total width in degrees of the winning aims in the 0.05 degree sweep from -85 to -10.
static func _window_width(level: Dictionary) -> float:
    var won: int = 0
    for k in range(SWEEP_LAST + 1):
        var angle: float = snappedf(SWEEP_LO + float(k) * SWEEP_STEP, 0.01)
        if bool(Rules.simulate(level, angle)["won"]):
            won += 1
    return float(won) * SWEEP_STEP


static func _point_segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
    var segment: Vector2 = b - a
    var length_sq: float = segment.length_squared()
    var t: float = 0.0 if length_sq == 0.0 else clampf((p - a).dot(segment) / length_sq, 0.0, 1.0)
    return p.distance_to(a + segment * t)


static func _cross_proper(p1: Vector2, p2: Vector2, p3: Vector2, p4: Vector2) -> bool:
    var d1: float = (p4 - p3).cross(p1 - p3)
    var d2: float = (p4 - p3).cross(p2 - p3)
    var d3: float = (p2 - p1).cross(p3 - p1)
    var d4: float = (p2 - p1).cross(p4 - p1)
    return d1 * d2 < 0.0 and d3 * d4 < 0.0


## True when two non-adjacent segments of the winning path cross.
static func _self_crosses(path: PackedVector2Array) -> bool:
    var segments: int = path.size() - 1
    for i in range(segments):
        for j in range(i + 2, segments):
            if _cross_proper(path[i], path[i + 1], path[j], path[j + 1]):
                return true
    return false
