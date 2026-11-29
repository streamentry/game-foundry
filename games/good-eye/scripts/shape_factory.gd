extends RefCounted
## Reproducible original convex silhouettes; a seed recreates the same challenge.
## Levels are fixed outlines from level_data.gd, with a proven reachable reference cut.

const Geometry = preload("res://scripts/split_geometry.gd")
const LevelData = preload("res://scripts/level_data.gd")

const COUNT: int = LevelData.COUNT
## Button steps from a fresh round: Turn is 10 degrees, Move is 0.03, clamped to +/-0.26.
const TURN_STEP: float = 10.0
const MOVE_HUNDREDTHS: int = 3
const LIMIT_HUNDREDTHS: int = 26


static func make(seed: int) -> PackedVector2Array:
    var rng := RandomNumberGenerator.new()
    rng.seed = maxi(1, seed)
    var candidates := PackedVector2Array()
    for i in range(12):
        var radians: float = TAU * (float(i) + rng.randf_range(-0.11, 0.11)) / 12.0
        var radius: float = rng.randf_range(0.33, 0.49)
        candidates.append(Vector2(cos(radians), sin(radians)) * radius)

    # A hull, not an arbitrary star polygon: every straight cut creates two pieces.
    var hull: PackedVector2Array = Geometry2D.convex_hull(candidates)
    if hull.size() > 3 and hull[0].distance_squared_to(hull[hull.size() - 1]) < 0.00000001:
        hull.resize(hull.size() - 1)
    assert(hull.size() >= 3 and Geometry.area(hull) > 0.05)
    return hull


static func make_level(index: int) -> PackedVector2Array:
    var flat: Array = LevelData.LEVELS[clampi(index, 0, COUNT - 1)]["points"]
    var points := PackedVector2Array()
    for i in range(0, flat.size(), 2):
        points.append(Vector2(float(flat[i]), float(flat[i + 1])))
    return points


static func level_name(index: int) -> String:
    return str(LevelData.LEVELS[clampi(index, 0, COUNT - 1)]["name"])


static func level_target(index: int) -> float:
    return float(LevelData.LEVELS[clampi(index, 0, COUNT - 1)]["target"])


## Every [angle, offset] pair the buttons can reach from a fresh round, in ascending order.
## Turn: wrapf(angle + step + 90, 0, 180) - 90 gives all 18 angles from -90 to 80.
## Move: offsets are found by a breadth-first walk over the clamped steps.
static func control_cuts() -> Array:
    var angles: Array = []
    for k in range(18):
        angles.append(-90.0 + TURN_STEP * float(k))
    var reached: Dictionary = {0: true}
    var pending: Array = [0]
    while not pending.is_empty():
        var current: int = pending.pop_back()
        for neighbor in [clampi(current + MOVE_HUNDREDTHS, -LIMIT_HUNDREDTHS, LIMIT_HUNDREDTHS),
                clampi(current - MOVE_HUNDREDTHS, -LIMIT_HUNDREDTHS, LIMIT_HUNDREDTHS)]:
            if not reached.has(neighbor):
                reached[neighbor] = true
                pending.append(neighbor)
    var offsets: Array = reached.keys()
    offsets.sort()
    var cuts: Array = []
    for angle in angles:
        for hundredths in offsets:
            cuts.append([angle, float(hundredths) * 0.01])
    return cuts


## Lowest-error cut a player can reach with the buttons. error is points from an even split.
static func reference_solution(index: int) -> Dictionary:
    var shape: PackedVector2Array = make_level(index)
    var best: Dictionary = {"angle": 0.0, "offset": 0.0, "error": INF}
    for cut in control_cuts():
        var result: Dictionary = Geometry.evaluate(shape, cut[0], cut[1])
        if result.get("valid", false) and float(result["error"]) < float(best["error"]):
            best = {"angle": cut[0], "offset": cut[1], "error": float(result["error"])}
    return best
