extends Control
const Feedback = preload("res://scripts/feedback.gd")
## Custom vector board; precise aim can also be set by large textual controls.

signal angle_changed(degrees: float)

const Rules = preload("res://scripts/ray_rules.gd")
# Tokens from DESIGN.md section 2 (icon-derived playfield).
const SURFACE = Color("#2A3B63")      # playfield
const GRID = Color("#3A4D7A")         # playfield_grid
const INK = Color("#1C2A47")          # ink (target rings, launch outline)
const GUIDE = Color("#F2B45B")        # accent (launch guide)
const TARGET = Color("#F6EEDC")       # cream (unhit target disc)
const CLEARED = Color("#8FD9B6")      # mint (cleared target disc)
const MIRROR = Color("#F6EEDC")       # cream (mirror bars)
const TRAIL = Color("#F2B45B")        # trail (amber)
const EDGE_LIGHT = Color("#4A5E8C")   # playfield_edge (top and left inner light)
const EDGE_SHADE = Color("#22335A")   # playfield_shade (bottom and right inner shade)
const FELT = Color("#33497A")         # playfield_felt (faint dot texture)
const CORAL = Color("#E8674F")        # coral (launch ball)
const WHITE = Color("#F6EEDC")        # cream, used for the launch-dot highlight
const GHOST = Color(0.9647, 0.9333, 0.8627, 0.45)  # cream at 45%: last shot while re-aiming
const HALO = Color(0.949, 0.706, 0.357, 0.9)       # accent #F2B45B at 90%: lit target ring
const LIT_MIRROR = Color(0.949, 0.706, 0.357, 0.85) # accent #F2B45B at 85%: lit mirror underlay
const MIRROR_TOUCH_DISTANCE := 0.002

var level: Dictionary = {}
var angle: float = -45.0
var shot: Dictionary = {}
var ghost_path: PackedVector2Array = PackedVector2Array()


func set_board(new_level: Dictionary, new_angle: float) -> void:
    level = new_level
    angle = new_angle
    shot = {}
    ghost_path = PackedVector2Array()
    queue_redraw()


func show_result(result: Dictionary) -> void:
    shot = result
    queue_redraw()


func reset_result() -> void:
    if shot.has("path"):
        ghost_path = PackedVector2Array(shot["path"])
    shot = {}
    queue_redraw()


func set_aim(degrees: float) -> void:
    if not shot.is_empty():
        return
    angle = clampf(degrees, -85.0, -10.0)
    queue_redraw()
    angle_changed.emit(angle)


func is_lit() -> bool:
    return bool(shot.get("won", false))


## Sorted unique indices of mirrors that a bounce point (any path point except the
## first and last) lies on.
static func touched_mirrors(level: Dictionary, path: PackedVector2Array) -> Array[int]:
    var touched: Array[int] = []
    var mirrors: Array = level.get("mirrors", [])
    if mirrors.is_empty() or path.size() < 3:
        return touched
    for p_index in range(1, path.size() - 1):
        var point: Vector2 = path[p_index]
        for m_index in range(mirrors.size()):
            var mirror: Dictionary = mirrors[m_index]
            var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, mirror["a"], mirror["b"])
            if point.distance_to(closest) < MIRROR_TOUCH_DISTANCE and not touched.has(m_index):
                touched.append(m_index)
    touched.sort()
    return touched


func lit_mirrors() -> Array[int]:
    if not is_lit():
        return []
    return touched_mirrors(level, shot["path"])


func _square() -> float:
    return maxf(1.0, minf(size.x - 24.0, size.y - 24.0))


func _corner() -> Vector2:
    return (size - Vector2.ONE * _square()) * 0.5


func _point(v: Vector2) -> Vector2:
    return _corner() + v * _square()


func _world(p: Vector2) -> Vector2:
    return (p - _corner()) / _square()


## Depth on the navy field: a faint felt dot grid, and a light band on the top and left
## inner edges with a shade band on the bottom and right, as if lit from the upper left.
func _draw_depth(bounds: Rect2) -> void:
    var square: float = _square()
    var step: float = square / 28.0
    var x: float = step * 0.5
    while x < square:
        var y: float = step * 0.5
        while y < square:
            draw_rect(Rect2(bounds.position + Vector2(x, y), Vector2(1.5, 1.5)), FELT, true)
            y += step
        x += step
    for inset in [1.0, 3.0]:
        var o: Vector2 = bounds.position
        draw_line(o + Vector2(inset, inset), o + Vector2(square - inset, inset), EDGE_LIGHT, 2.0)
        draw_line(o + Vector2(inset, inset), o + Vector2(inset, square - inset), EDGE_LIGHT, 2.0)
        draw_line(o + Vector2(inset, square - inset), o + Vector2(square - inset, square - inset), EDGE_SHADE, 2.0)
        draw_line(o + Vector2(square - inset, inset), o + Vector2(square - inset, square - inset), EDGE_SHADE, 2.0)


func _draw() -> void:
    var bounds := Rect2(_corner(), Vector2.ONE * _square())
    draw_rect(bounds, SURFACE, true)
    _draw_depth(bounds)
    draw_rect(bounds, GRID, false, 2.0)
    for step in range(1, 5):
        var x: float = float(step) * _square() / 5.0
        draw_line(bounds.position + Vector2(x, 0.0), bounds.position + Vector2(x, _square()), GRID, 1.0)
        draw_line(bounds.position + Vector2(0.0, x), bounds.position + Vector2(_square(), x), GRID, 1.0)
    if level.is_empty():
        return

    var lit: bool = is_lit()
    var lit_set: Array[int] = lit_mirrors()
    for i in range(level["mirrors"].size()):
        if lit and lit_set.has(i):
            var lit_mirror: Dictionary = level["mirrors"][i]
            draw_line(_point(lit_mirror["a"]), _point(lit_mirror["b"]), LIT_MIRROR, 15.0, true)
    for mirror in level["mirrors"]:
        draw_line(_point(mirror["a"]), _point(mirror["b"]), MIRROR, 9.0, true)

    var hit: Array = shot.get("hit", [])
    var radius: float = float(level["radius"]) * _square()
    for i in range(level["targets"].size()):
        var center: Vector2 = _point(level["targets"][i])
        var succeeded: bool = i < hit.size() and bool(hit[i])
        if lit and succeeded:
            draw_arc(center, radius + 8.0, 0.0, TAU, 48, HALO, 3.0, true)
        draw_circle(center, radius + 3.0, INK)
        draw_circle(center, radius, CLEARED if succeeded else TARGET)
        if succeeded:
            _draw_check(center)
        else:
            draw_arc(center, radius * 0.55, 0.0, TAU, 32, INK, 2.0, true)

    var launch: Vector2 = _point(Rules.START)
    if shot.is_empty():
        if ghost_path.size() > 1:
            for i in range(ghost_path.size() - 1):
                draw_dashed_line(_point(ghost_path[i]), _point(ghost_path[i + 1]), GHOST, 2.0, 7.0, true, true)
            draw_arc(_point(ghost_path[ghost_path.size() - 1]), 5.0, 0.0, TAU, 24, GHOST, 2.0, true)
        var direction: Vector2 = Rules.direction(angle)
        draw_line(launch, launch + direction * (_square() * 0.29), GUIDE, 4.0, true)
        draw_circle(launch + direction * (_square() * 0.29), 5.0, GUIDE)
    else:
        var path: PackedVector2Array = shot["path"]
        var trail_width: float = 6.0 if lit else 4.5
        for i in range(path.size() - 1):
            draw_line(_point(path[i]), _point(path[i + 1]), TRAIL, trail_width, true)
        if path.size() > 1:
            draw_circle(_point(path[path.size() - 1]), 6.0, TRAIL)
        if lit:
            # The wider lit trail must never hide a check mark (A2: shape, not colour).
            for i in range(level["targets"].size()):
                var c: Vector2 = _point(level["targets"][i])
                draw_circle(c, minf(radius - 1.0, 13.0), CLEARED)
                _draw_check(c)

    draw_circle(launch, 11.0, INK)
    draw_circle(launch, 9.0, CORAL)
    draw_circle(launch + Vector2(-3, -3), 2.5, WHITE)


func _draw_check(center: Vector2) -> void:
    draw_line(center + Vector2(-8, 0), center + Vector2(-2, 7), INK, 3.0, true)
    draw_line(center + Vector2(-2, 7), center + Vector2(10, -9), INK, 3.0, true)


func _from_pointer(pos: Vector2) -> void:
    if not shot.is_empty():
        return
    var delta: Vector2 = _world(pos) - Rules.START
    if delta.length_squared() < 0.001:
        return
    set_aim(rad_to_deg(atan2(delta.y, delta.x)))


func _gui_input(event: InputEvent) -> void:
    if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
        Feedback.arm()  # a finger landed: feedback may play (QA S2)
    if not shot.is_empty():
        return
    if event is InputEventScreenTouch:
        var e: InputEventScreenTouch = event
        if e.pressed:
            _from_pointer(e.position)
        accept_event()
    elif event is InputEventScreenDrag:
        _from_pointer(event.position)
        accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            _from_pointer(event.position)
        accept_event()
    elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
        _from_pointer(event.position)
        accept_event()
