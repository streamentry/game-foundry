extends RefCounted
## Pure placement of step-number discs on traced lines. No Node, no drawing:
## the board turns the returned centres into discs and digits.

const T_CANDIDATES: Array = [0.5, 0.38, 0.62, 0.3, 0.7, 0.44, 0.56]
## Used only when no primary candidate fits: a finer sweep, still deterministic,
## so short segments near shared dots can still keep their discs apart.
const T_FALLBACK: Array = [0.5, 0.38, 0.62, 0.3, 0.7, 0.44, 0.56, 0.025, 0.05, 0.075, 0.1, 0.125, 0.15, 0.175, 0.2, 0.225, 0.25, 0.275, 0.325, 0.35, 0.375, 0.4, 0.425, 0.45, 0.475, 0.525, 0.55, 0.575, 0.6, 0.625, 0.65, 0.675, 0.725, 0.75, 0.775, 0.8, 0.825, 0.85, 0.875, 0.9, 0.925, 0.95, 0.975]
## Sideways offsets (px) from the line, nearest first.
const OFFSETS: Array = [0.0, 10.0, -10.0, 14.0, -14.0]
const DOT_RADIUS: float = 20.0
const CLEARANCE: float = 2.0


## segments: Array of [from, to] Vector2 pairs in pixel space, in step order.
## dots: Array of Vector2 dot centres in pixel space.
## Returns one Vector2 disc centre per segment, in the same order.
static func place(segments: Array, dots: Array, radius: float) -> Array:
    var centres: Array = []
    for segment in segments:
        var a: Vector2 = segment[0]
        var b: Vector2 = segment[1]
        var chosen: Vector2 = Vector2.ZERO
        var found: bool = false
        for t in T_CANDIDATES:
            var candidate: Vector2 = a.lerp(b, float(t))
            if _fits(candidate, centres, dots, radius):
                chosen = candidate
                found = true
                break
        if not found:
            # Second pass: slide along the line, then step off it sideways a little,
            # so a number never sits under a dot on short or crowded lines.
            var normal: Vector2 = (b - a).orthogonal().normalized() if a != b else Vector2.UP
            for offset in OFFSETS:
                for t in T_FALLBACK:
                    var shifted: Vector2 = a.lerp(b, float(t)) + normal * float(offset)
                    if _fits(shifted, centres, dots, radius):
                        chosen = shifted
                        found = true
                        break
                if found:
                    break
        if not found:
            chosen = _most_clear(a, b, centres, dots)
        centres.append(chosen)
    return centres


static func _fits(point: Vector2, centres: Array, dots: Array, radius: float) -> bool:
    for centre in centres:
        if point.distance_to(centre) < 2.0 * radius + CLEARANCE:
            return false
    for dot in dots:
        if point.distance_to(dot) < DOT_RADIUS + radius + CLEARANCE:
            return false
    return true


## Fallback: the sweep position whose smallest distance to placed discs and dots is largest.
static func _most_clear(a: Vector2, b: Vector2, centres: Array, dots: Array) -> Vector2:
    var chosen: Vector2 = a.lerp(b, float(T_FALLBACK[0]))
    var best_clearance: float = -INF
    for t in T_FALLBACK:
        var candidate: Vector2 = a.lerp(b, float(t))
        var clearance: float = _clearance(candidate, centres, dots)
        if clearance > best_clearance:
            best_clearance = clearance
            chosen = candidate
    return chosen


## Smallest distance from point to any placed disc or dot centre.
static func _clearance(point: Vector2, centres: Array, dots: Array) -> float:
    var best: float = INF
    for centre in centres:
        best = minf(best, point.distance_to(centre))
    for dot in dots:
        best = minf(best, point.distance_to(dot))
    return best
