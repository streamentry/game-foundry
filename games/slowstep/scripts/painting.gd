extends RefCounted
## Deterministic ink-wash geometry for Slowstep. Pure: the same seed always
## gives the same hills, path, trees, mist and brush positions.
## All coordinates are normalised to the board, from 0.0 to 1.0.

const SEED_RANGE: int = 1000000
const MODULUS: int = 2147483647
const RIDGE_LAYERS: int = 3
const RIDGE_POINTS: int = 13
const PATH_POINTS: int = 24
const TREE_COUNT: int = 7
const MIST_BANDS: int = 3


## Stable hash of (seed, index, salt) mapped to 0.0 .. 1.0. Integer-only, so
## it is identical on every platform and does not touch any RNG state.
static func unit(seed_value: int, index: int, salt: int) -> float:
    var mixed: int = posmod(seed_value, SEED_RANGE) * 1103515245 + index * 12345 + salt * 2654435761 + 1
    var h: int = posmod(mixed, MODULUS)
    h = posmod(h * 48271 + 11, MODULUS)
    h = posmod(h * 48271 + 11, MODULUS)
    return float(h) / float(MODULUS)


static func path_point(seed_value: int, u: float) -> Vector2:
    var phase: float = unit(seed_value, 0, 1) * TAU
    var along: float = clampf(u, 0.0, 1.0)
    return Vector2(0.5 + 0.16 * sin(along * TAU * 0.75 + phase), lerpf(0.96, 0.46, along))


static func path(seed_value: int) -> Array:
    var points: Array = []
    for i in range(PATH_POINTS):
        points.append(path_point(seed_value, float(i) / float(PATH_POINTS - 1)))
    return points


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


static func ridges(seed_value: int) -> Array:
    var layers: Array = []
    for layer in range(RIDGE_LAYERS):
        layers.append(ridge(seed_value, layer))
    return layers


static func trees(seed_value: int) -> Array:
    var items: Array = []
    for k in range(TREE_COUNT):
        items.append({
            "x": 0.1 + 0.8 * unit(seed_value, k, 20),
            "y": 0.42 + 0.12 * unit(seed_value, k, 21),
            "h": 0.05 + 0.05 * unit(seed_value, k, 22),
        })
    return items


static func mist(seed_value: int) -> Array:
    var bands: Array = []
    for k in range(MIST_BANDS):
        bands.append({
            "x": 0.2 * unit(seed_value, k, 50),
            "y": 0.5 + 0.13 * k,
            "w": 0.6 + 0.4 * unit(seed_value, k, 51),
            "a": 0.25 + 0.2 * unit(seed_value, k, 52),
        })
    return bands


## Full static landscape for a seed: ridges, path, trees and mist bands.
static func landscape(seed_value: int) -> Dictionary:
    return {
        "ridges": ridges(seed_value),
        "path": path(seed_value),
        "trees": trees(seed_value),
        "mist": mist(seed_value),
    }


## Where the brush mark for step `index` lands along the path.
static func stroke_at(seed_value: int, index: int, total: int) -> Dictionary:
    var u: float = (float(index) + 0.5) / float(maxi(total, 1))
    var centre: Vector2 = path_point(seed_value, u)
    return {
        "x": centre.x + (unit(seed_value, index, 31) - 0.5) * 0.09,
        "y": centre.y,
        "angle": (unit(seed_value, index, 32) - 0.5) * 0.7,
        "length": 0.035 + 0.03 * unit(seed_value, index, 33),
    }


## Where a smudge mark sits: close to the brush mark it blots.
static func smudge_at(seed_value: int, index: int, total: int) -> Dictionary:
    var spot: Dictionary = stroke_at(seed_value, index, total)
    return {
        "x": spot["x"] + (unit(seed_value, index, 40) - 0.5) * 0.08,
        "y": spot["y"] + (unit(seed_value, index, 41) - 0.5) * 0.05,
        "radius": 0.025 + 0.02 * unit(seed_value, index, 42),
    }
