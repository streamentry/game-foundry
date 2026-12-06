extends RefCounted
## Deterministic ink-wash painting for Slowstep. Pure: the same seed and walk length
## always give the same landscape family and the same ordered pieces. Step k of a walk
## paints piece k. A piece has a pale wash fill and an ink line:
##   clean step: wash fill + dark ink line (3.5 px, full strength)
##   loose step: pale wash fill only, no line
##   smudge:     no piece; a grey blot with a caution ring at the piece's spot
## Every coordinate is normalised to the board, from 0.0 to 1.0.

const SEED_RANGE: int = 1000000
const MODULUS: int = 2147483647
const RIDGE_POINTS: int = 13
const CONTOUR_POINTS: int = 11
const RIVER_POINTS: int = 12
const FAMILIES: Array = ["hills", "river", "forest_edge", "coast", "village", "mountain_pass"]
const BLOT_RING: Array = [1.0, 0.8, 1.15, 0.9, 1.1, 0.85, 1.2, 0.95]
## Player-facing names for the landscape families. Names only: no generation uses them.
const FAMILY_NAMES: Dictionary = {
    "hills": "Hills",
    "river": "River",
    "forest_edge": "Forest edge",
    "coast": "Coast",
    "village": "Village",
    "mountain_pass": "Mountain pass",
}


## Stable hash of (seed, index, salt) mapped to 0.0 .. 1.0. Integer-only, so
## it is identical on every platform and does not touch any RNG state.
static func unit(seed_value: int, index: int, salt: int) -> float:
    var mixed: int = posmod(seed_value, SEED_RANGE) * 1103515245 + index * 12345 + salt * 2654435761 + 1
    var h: int = posmod(mixed, MODULUS)
    h = posmod(h * 48271 + 11, MODULUS)
    h = posmod(h * 48271 + 11, MODULUS)
    return float(h) / float(MODULUS)


static func family_name(seed_value: int) -> String:
    return str(FAMILIES[posmod(seed_value, FAMILIES.size())])


## The readable landscape name for a seed, for example "River".
static func display_name(seed_value: int) -> String:
    return str(FAMILY_NAMES[family_name(seed_value)])


static func path_point(seed_value: int, u: float) -> Vector2:
    var phase: float = unit(seed_value, 0, 1) * TAU
    var along: float = clampf(u, 0.0, 1.0)
    return Vector2(0.5 + 0.16 * sin(along * TAU * 0.75 + phase), lerpf(0.96, 0.46, along))


static func ridge(seed_value: int, layer: int) -> Array:
    var base: float = 0.36 + 0.13 * layer
    var amp: float = 0.06 + 0.05 * unit(seed_value, layer, 10)
    var freq: float = 0.9 + 1.4 * unit(seed_value, layer, 11)
    var phase: float = TAU * unit(seed_value, layer, 12)
    var points: Array = []
    for i in range(RIDGE_POINTS):
        var x: float = float(i) / float(RIDGE_POINTS - 1)
        points.append(Vector2(x, base - amp * (0.5 + 0.5 * sin(x * TAU * freq + phase))))
    return points


## Ordered pieces for a walk of `total` steps. Piece k belongs to step k.
static func landscape(seed_value: int, total: int = 40) -> Dictionary:
    var family: String = family_name(seed_value)
    var pieces: Array = []
    for k in range(maxi(total, 1)):
        pieces.append(piece(seed_value, k, total, family))
    return {"family": family, "total": total, "pieces": pieces}


## One painted piece: {kind, anchor, fill, line}. `fill` is a wash polygon (may be
## empty); `line` is an ink polyline (may be empty; closed shapes repeat their first point).
static func piece(seed_value: int, index: int, total: int, family: String) -> Dictionary:
    var fraction: float = (float(index) + 0.5) / float(maxi(total, 1))
    var kind: String = _kind(family, fraction, index)
    var made: Dictionary = {}
    match kind:
        "sea":
            made = _sea(index)
        "contour":
            made = _contour(seed_value, index)
        "tree":
            made = _tree(seed_value, index)
        "roof":
            made = _roof(seed_value, index)
        "river":
            made = _river(seed_value, fraction, total)
        "mist":
            made = _mist(seed_value, index)
        "peak":
            made = _peak(seed_value, index)
        _:
            made = _wash(seed_value, index)
    made["kind"] = kind
    made["anchor"] = _clamp_point(made["anchor"])
    return made


## Where the blot for step `index` lands: on the piece that step would have painted.
static func smudge_at(seed_value: int, index: int, total: int) -> Dictionary:
    var spot: Vector2 = piece(seed_value, index, total, family_name(seed_value))["anchor"]
    return {
        "x": spot.x,
        "y": spot.y,
        "radius": 0.045 + 0.02 * unit(seed_value, index, 42),
    }


## Where a brush mark for step `index` is recorded. Kept for the rules' stroke record.
static func stroke_at(seed_value: int, index: int, total: int) -> Dictionary:
    var u: float = (float(index) + 0.5) / float(maxi(total, 1))
    var centre: Vector2 = path_point(seed_value, u)
    return {
        "x": centre.x + (unit(seed_value, index, 31) - 0.5) * 0.09,
        "y": centre.y,
        "angle": (unit(seed_value, index, 32) - 0.5) * 0.7,
        "length": 0.035 + 0.03 * unit(seed_value, index, 33),
    }


## Blot outline for the board: eight points around the centre, with fixed proportions.
static func blot_points(mark: Dictionary) -> Array:
    var out: Array = []
    for k in range(BLOT_RING.size()):
        var angle: float = TAU * float(k) / float(BLOT_RING.size())
        var r: float = float(mark["radius"]) * float(BLOT_RING[k])
        out.append(Vector2(float(mark["x"]) + cos(angle) * r, float(mark["y"]) + sin(angle) * r))
    return out


static func _kind(family: String, fraction: float, index: int) -> String:
    var base: bool = fraction < 0.2
    var top: bool = fraction >= 0.6
    match family:
        "hills":
            if base:
                return "wash"
            if top:
                return "mist" if index % 5 == 4 else "tree"
            return "contour"
        "river":
            if base:
                return "wash"
            if top:
                return "tree"
            return "river"
        "forest_edge":
            if base:
                return "wash"
            if top:
                return "tree"
            return "contour"
        "coast":
            if base:
                return "sea"
            if top:
                return "wash" if index % 2 == 0 else "tree"
            return "contour"
        "village":
            if base:
                return "wash"
            if top:
                return "roof"
            return "contour"
    if base:
        return "peak"
    if top:
        return "contour" if index % 3 == 2 else "tree"
    return "wash"


static func _wash(seed_value: int, index: int) -> Dictionary:
    var layer: int = index % 3
    var outline: Array = ridge(seed_value, layer)
    var fill: Array = outline.duplicate()
    fill.append(Vector2(1.0, 1.0))
    fill.append(Vector2(0.0, 1.0))
    return {"anchor": Vector2(0.5, 0.36 + 0.13 * layer - 0.03), "fill": fill, "line": outline}


static func _sea(index: int) -> Dictionary:
    var top: float = minf(0.02 + 0.03 * float(index), 0.28)
    var fill: Array = [Vector2(0.0, top), Vector2(1.0, top), Vector2(1.0, top + 0.035), Vector2(0.0, top + 0.035)]
    var line: Array = []
    for i in range(11):
        var x: float = float(i) / 10.0
        line.append(Vector2(x, top + 0.017 + (0.012 if i % 2 == 0 else -0.012)))
    return {"anchor": Vector2(0.5, top + 0.017), "fill": fill, "line": line}


static func _contour(seed_value: int, index: int) -> Dictionary:
    var yc: float = 0.3 + 0.55 * unit(seed_value, index, 70)
    var amp: float = 0.015 + 0.03 * unit(seed_value, index, 71)
    var freq: float = 1.0 + 2.0 * unit(seed_value, index, 72)
    var phase: float = TAU * unit(seed_value, index, 73)
    var line: Array = []
    for i in range(CONTOUR_POINTS):
        var x: float = float(i) / float(CONTOUR_POINTS - 1)
        line.append(Vector2(x, yc + amp * sin(x * TAU * freq + phase)))
    return {"anchor": Vector2(0.5, yc), "fill": [], "line": line}


static func _tree(seed_value: int, index: int) -> Dictionary:
    var x: float = 0.08 + 0.84 * unit(seed_value, index, 74)
    var base: float = 0.5 + 0.42 * unit(seed_value, index, 75)
    var h: float = 0.05 + 0.06 * unit(seed_value, index, 76)
    var tri: Array = [Vector2(x, base - h), Vector2(x - h * 0.35, base), Vector2(x + h * 0.35, base)]
    var line: Array = tri.duplicate()
    line.append(tri[0])
    return {"anchor": Vector2(x, base - h * 0.5), "fill": tri, "line": line}


static func _roof(seed_value: int, index: int) -> Dictionary:
    var x: float = 0.1 + 0.8 * unit(seed_value, index, 77)
    var y: float = 0.5 + 0.4 * unit(seed_value, index, 78)
    var body: Array = [Vector2(x - 0.045, y), Vector2(x + 0.045, y), Vector2(x + 0.045, y + 0.04), Vector2(x - 0.045, y + 0.04)]
    var roof: Array = [Vector2(x - 0.05, y), Vector2(x, y - 0.05), Vector2(x + 0.05, y), Vector2(x - 0.05, y)]
    return {"anchor": Vector2(x, y - 0.02), "fill": body, "line": roof}


## One segment of the river. Its span follows the step's share of the river section.
static func _river(seed_value: int, fraction: float, total: int) -> Dictionary:
    var share: float = 0.5 / float(maxi(total, 1))
    var va: float = clampf((fraction - share - 0.2) / 0.4, 0.0, 1.0)
    var vb: float = clampf((fraction + share - 0.2) / 0.4, 0.0, 1.0)
    var phase: float = TAU * unit(seed_value, 0, 60)
    var left: Array = []
    var right: Array = []
    var centres: Array = []
    for edge in [va, vb]:
        var y: float = lerpf(0.36, 1.0, float(edge))
        var centre: float = _river_centre(y, phase)
        var half: float = 0.03 + 0.025 * (y - 0.36) / 0.64
        left.append(Vector2(centre - half, y))
        right.append(Vector2(centre + half, y))
        centres.append(Vector2(centre, y))
    right.reverse()
    var mid_y: float = lerpf(0.36, 1.0, (va + vb) * 0.5)
    return {"anchor": Vector2(_river_centre(mid_y, phase), mid_y), "fill": left + right, "line": centres}


static func _river_centre(y: float, phase: float) -> float:
    var v: float = (y - 0.36) / 0.64
    return 0.5 + 0.22 * sin(v * TAU * 0.9 + phase)


static func _mist(seed_value: int, index: int) -> Dictionary:
    var x: float = 0.1 * unit(seed_value, index, 79)
    var y: float = 0.45 + 0.4 * unit(seed_value, index, 80)
    var w: float = 0.6 + 0.3 * unit(seed_value, index, 81)
    var fill: Array = [Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + 0.05), Vector2(x, y + 0.05)]
    return {"anchor": Vector2(x + w * 0.5, y + 0.025), "fill": fill, "line": []}


static func _peak(seed_value: int, index: int) -> Dictionary:
    var apex: float = 0.2 + 0.08 * unit(seed_value, index, 65)
    var tri: Array = [Vector2(0.0, 0.66), Vector2(0.28, apex), Vector2(0.52, 0.66)]
    if index % 2 == 1:
        tri = [Vector2(0.46, 0.66), Vector2(0.74, apex), Vector2(1.0, 0.66)]
    var line: Array = tri.duplicate()
    line.append(tri[0])
    return {"anchor": Vector2(tri[1].x, apex + 0.1), "fill": tri, "line": line}


static func _clamp_point(p: Vector2) -> Vector2:
    return Vector2(clampf(p.x, 0.02, 0.98), clampf(p.y, 0.02, 0.98))
