extends Control
## The board's own constellation: once a board is solved, thin gold lines join its
## stars in a deterministic chain, drawn one segment after another (or at once under
## reduced motion). Visual only; never part of the rules. `chain` is pure and static.

const SEGMENT_SECONDS: float = 0.12
const LINE_WIDTH: float = 2.0
const GLOW_WIDTH: float = 6.0
const DOT_RADIUS: float = 3.0
const ACCENT_LINE := Color("#F5D27A")
const LINE_COLOR := Color(Color("#F5D27A"), 0.7)
const GLOW_COLOR := Color(Color("#F5D27A"), 0.15)

## Centres of the stars in the overlay's local coordinates, in chain order.
var points: PackedVector2Array = PackedVector2Array()
## How many segments are visible: 0 to points.size() - 1, fractional while one draws.
var drawn: float = 0.0:
    set(value):
        drawn = value
        queue_redraw()

var _tween: Tween


func _init() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE


## Orders star cell indices (board size n, row-major) into one path. Starts at the
## smallest index, then always moves to the nearest unvisited star by distance between
## (row, col) centres, ties going to the smaller index. Every star appears exactly once.
static func chain(stars: Array, n: int) -> Array:
    var pool: Array[int] = []
    for star in stars:
        pool.append(int(star))
    pool.sort()
    var out: Array = []
    if pool.is_empty():
        return out
    var current: int = pool.pop_front()
    out.append(current)
    while not pool.is_empty():
        var best: int = 0
        var best_distance: float = INF
        # pool stays sorted ascending, so a strict "<" keeps the smaller index on ties.
        for j in range(pool.size()):
            var distance: float = _cell_position(current, n).distance_to(_cell_position(pool[j], n))
            if distance < best_distance:
                best_distance = distance
                best = j
        current = pool.pop_at(best)
        out.append(current)
    return out


static func _cell_position(index: int, n: int) -> Vector2:
    var row: int = floori(float(index) / float(n))
    return Vector2(row, index - row * n)


## Shows the chain through `centres`. Reduced motion (or no tree) draws it whole at once.
func show_chain(centres: PackedVector2Array, reduced: bool) -> void:
    _kill_tween()
    points = centres
    visible = true
    var segments: float = float(maxi(points.size() - 1, 0))
    if reduced or segments == 0.0 or not is_inside_tree():
        drawn = segments
        return
    drawn = 0.0
    _tween = create_tween()
    _tween.tween_property(self, "drawn", segments, segments * SEGMENT_SECONDS) \
        .set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func clear() -> void:
    _kill_tween()
    points = PackedVector2Array()
    drawn = 0.0
    queue_redraw()


func is_shown() -> bool:
    return points.size() >= 2 and visible


func _kill_tween() -> void:
    if _tween != null and _tween.is_valid():
        _tween.kill()
    _tween = null


func _draw() -> void:
    if points.size() < 2 or drawn <= 0.0:
        return
    var full: int = mini(floori(drawn), points.size() - 1)
    var partial: float = clampf(drawn - float(full), 0.0, 1.0)
    for i in range(full):
        _draw_segment(points[i], points[i + 1])
    if partial > 0.0 and full < points.size() - 1:
        _draw_segment(points[full], points[full].lerp(points[full + 1], partial))
    for k in range(points.size()):
        if float(k) <= drawn:
            draw_circle(points[k], DOT_RADIUS, ACCENT_LINE)


func _draw_segment(from: Vector2, to: Vector2) -> void:
    draw_line(from, to, GLOW_COLOR, GLOW_WIDTH, true)
    draw_line(from, to, LINE_COLOR, LINE_WIDTH, true)
