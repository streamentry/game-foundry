extends Control
## A small original leaf drawn on the shaded squares of a solved board. It is a plain
## vector almond with a midrib and veins (no copied iconography), so the solved state
## is shown by shape as well as colour. The leaf sits slightly low so the digit above
## it stays readable.

const FILL := Color("#A6E05A")
const ACCENT_INK := Color("#0B1F16")
const TILT: float = -0.6108652381980153
const LENGTH_RATIO: float = 0.42
const HALF_WIDTH_RATIO: float = 0.32
const CENTRE_DROP: float = 0.21
const CURVE_STEPS: int = 12
const MIDRIB_WIDTH: float = 2.0
const VEIN_WIDTH: float = 1.5
const VEIN_STOPS := [0.3, 0.55]

func _init() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
    var f := _frame(size)
    var a: Vector2 = f["a"]
    var b: Vector2 = f["b"]
    var normal: Vector2 = f["n"]
    var dir: Vector2 = f["dir"]
    var half_width: float = f["w"]
    draw_colored_polygon(leaf_points(size), Color(FILL, 0.85))
    draw_polyline(PackedVector2Array([a, b]), Color(ACCENT_INK, 0.9), MIDRIB_WIDTH, true)
    for stop in VEIN_STOPS:
        var base := a.lerp(b, stop)
        var spread: float = 4.0 * half_width * stop * (1.0 - stop) * 0.45
        var reach: float = spread * 0.8
        for side in [-1.0, 1.0]:
            var vein_end: Vector2 = base + normal * side * spread + dir * reach
            draw_line(base, vein_end, Color(ACCENT_INK, 0.9), VEIN_WIDTH, true)

## Outline of the leaf as a closed polygon (24 points) inside a rect of the given size.
static func leaf_points(rect_size: Vector2) -> PackedVector2Array:
    var f := _frame(rect_size)
    var a: Vector2 = f["a"]
    var b: Vector2 = f["b"]
    var mid := (a + b) * 0.5
    var bulge: Vector2 = f["n"] * float(f["w"]) * 2.0
    var pts := PackedVector2Array()
    for i in range(CURVE_STEPS):
        pts.append(_curve(a, mid + bulge, b, float(i) / CURVE_STEPS))
    for i in range(CURVE_STEPS):
        pts.append(_curve(b, mid - bulge, a, float(i) / CURVE_STEPS))
    return pts

static func _frame(rect_size: Vector2) -> Dictionary:
    var m := minf(rect_size.x, rect_size.y)
    var length := m * LENGTH_RATIO
    var dir := Vector2(cos(TILT), sin(TILT))
    var centre := rect_size * 0.5 + Vector2(0.0, rect_size.y * CENTRE_DROP)
    return {
        "a": centre - dir * length * 0.5,
        "b": centre + dir * length * 0.5,
        "dir": dir,
        "n": Vector2(-dir.y, dir.x),
        "w": length * HALF_WIDTH_RATIO,
    }

static func _curve(p0: Vector2, control: Vector2, p1: Vector2, t: float) -> Vector2:
    var u := 1.0 - t
    return u * u * p0 + 2.0 * u * t * control + t * t * p1
