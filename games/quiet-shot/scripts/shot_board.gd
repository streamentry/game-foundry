extends Control
const Feedback = preload("res://scripts/feedback.gd")
## Custom vector board; precise aim can also be set by large textual controls.

signal angle_changed(degrees: float)
## The drawn ball has reached the end of its path (at once without animation).
signal arrived

const Rules = preload("res://scripts/ray_rules.gd")
# Tokens from DESIGN.md section 2 (lanterns on harbour water).
const Look = preload("res://scripts/harbor_look.gd")
const LANTERN_OFF = preload("res://assets/art/lantern-off.png")
const LANTERN_ON = preload("res://assets/art/lantern-on.png")
const INK = Color("#1A1230")          # check mark and outlines on lanterns
const FRAME = Color("#C9974A")        # brass frame
const BRASS_DARK = Color("#3B2412")   # mirror outline
const BRASS = Color("#E0AC58")        # mirror body
const BRASS_LIGHT = Color("#FFF1CC")  # mirror polish
const TRAIL = Color("#FFC163")        # trail (amber)
const LIGHT_CORE = Color("#FFF6DE")   # ball and trail core
const GHOST = Color(1.0, 0.965, 0.871, 0.55)  # last shot while re-aiming
const SHADOW = Color(0.02, 0.03, 0.09, 0.45)
const CORNER := 22.0
## Seconds the ball takes to cross the board.
const TRAVEL_SECONDS := 0.75
const MIRROR_TOUCH_DISTANCE := 0.002

var level: Dictionary = {}
var angle: float = -45.0
var shot: Dictionary = {}
var ghost_path: PackedVector2Array = PackedVector2Array()
## Which of the painted waters is under the board (harbor_look.gd).
var phase: int = -1
var _water: Texture2D = null
## How much of the shot has been drawn, 0 to 1. The result itself is final at once.
var travel: float = 1.0
var _travel_tween: Tween = null
static var _glow: GradientTexture2D = null


func set_board(new_level: Dictionary, new_angle: float) -> void:
    level = new_level
    angle = new_angle
    _stop_travel()
    shot = {}
    ghost_path = PackedVector2Array()
    queue_redraw()


## Loads only the water that is needed; the previous one is let go.
func set_phase(new_phase: int) -> void:
    phase = new_phase
    _water = Look.water(phase)
    queue_redraw()


func show_result(result: Dictionary, animated: bool = false) -> void:
    _stop_travel()
    shot = result
    if animated and is_inside_tree():
        _set_travel(0.0)
        _travel_tween = create_tween()
        _travel_tween.tween_method(_set_travel, 0.0, 1.0, TRAVEL_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
        _travel_tween.tween_callback(arrived.emit)
    else:
        arrived.emit()
    queue_redraw()


func _set_travel(value: float) -> void:
    travel = value
    queue_redraw()


func _stop_travel() -> void:
    if _travel_tween != null and _travel_tween.is_valid():
        _travel_tween.kill()
    _travel_tween = null
    travel = 1.0


func reset_result() -> void:
    _stop_travel()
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
    return maxf(1.0, minf(size.x - 8.0, size.y - 8.0))


func _corner() -> Vector2:
    return (size - Vector2.ONE * _square()) * 0.5


func _point(v: Vector2) -> Vector2:
    return _corner() + v * _square()


func _world(p: Vector2) -> Vector2:
    return (p - _corner()) / _square()


## Soft round light, made once and tinted wherever something glows.
static func _glow_texture() -> GradientTexture2D:
    if _glow == null:
        var ramp := Gradient.new()
        ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
        ramp.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.32), Color(1, 1, 1, 0.0)])
        _glow = GradientTexture2D.new()
        _glow.gradient = ramp
        _glow.fill = GradientTexture2D.FILL_RADIAL
        _glow.fill_from = Vector2(0.5, 0.5)
        _glow.fill_to = Vector2(1.0, 0.5)
        _glow.width = 128
        _glow.height = 128
    return _glow


func _draw_glow(center: Vector2, reach: float, tint: Color) -> void:
    draw_texture_rect(_glow_texture(), Rect2(center - Vector2.ONE * reach, Vector2.ONE * reach * 2.0), false, tint)


## The painted water, clipped to rounded corners, inside a thin brass frame.
func _draw_water(bounds: Rect2) -> void:
    var points := PackedVector2Array()
    var uvs := PackedVector2Array()
    var corners: Array = [
        [bounds.position + Vector2(CORNER, CORNER), PI],
        [Vector2(bounds.end.x - CORNER, bounds.position.y + CORNER), PI * 1.5],
        [bounds.end - Vector2(CORNER, CORNER), 0.0],
        [Vector2(bounds.position.x + CORNER, bounds.end.y - CORNER), PI * 0.5],
    ]
    for corner in corners:
        for i in range(9):
            var turn: float = float(corner[1]) + PI * 0.5 * float(i) / 8.0
            var point: Vector2 = corner[0] + Vector2(cos(turn), sin(turn)) * CORNER
            points.append(point)
            uvs.append((point - bounds.position) / bounds.size)
    if _water != null:
        draw_colored_polygon(points, Color.WHITE, uvs, _water)
    else:
        draw_colored_polygon(points, INK)
    points.append(points[0])
    draw_polyline(points, BRASS_DARK, 5.0, true)
    draw_polyline(points, FRAME, 2.5, true)


func _draw_mirror(a: Vector2, b: Vector2, lit: bool) -> void:
    var along: Vector2 = (b - a).normalized()
    var side := Vector2(-along.y, along.x)
    if side.y > 0.0 or (is_zero_approx(side.y) and side.x > 0.0):
        side = -side  # the polish always faces the light from the upper left
    draw_line(a + Vector2(3, 5), b + Vector2(3, 5), SHADOW, 13.0, true)
    if lit:
        for width in [34.0, 27.0, 20.0]:
            draw_line(a, b, Color(TRAIL, 0.14), width, true)
            draw_circle(a, width * 0.5, Color(TRAIL, 0.07))
            draw_circle(b, width * 0.5, Color(TRAIL, 0.07))
    draw_line(a - along * 3.0, b + along * 3.0, BRASS_DARK, 13.0, true)
    draw_line(a, b, BRASS, 9.0, true)
    draw_line(a + side * 1.5, b + side * 1.5, BRASS_LIGHT, 3.0, true)
    for end in [a, b]:
        draw_circle(end, 8.0, BRASS_DARK)
        draw_circle(end, 6.0, FRAME)
        draw_circle(end + Vector2(-1.5, -1.5), 2.2, BRASS_LIGHT)


func _draw_lantern(center: Vector2, radius: float, lit: bool) -> void:
    draw_circle(center + Vector2(3, 6), radius, SHADOW)
    draw_arc(center, radius + 9.0, 0.0, TAU, 48, Color(1, 1, 1, 0.13), 1.5, true)
    if lit:
        _draw_glow(center, radius * 2.7, TRAIL)
    # The lantern fills 99% of its picture, so its rim is exactly the circle the rules test.
    var reach: float = radius / 0.99
    draw_texture_rect(LANTERN_ON if lit else LANTERN_OFF, Rect2(center - Vector2.ONE * reach, Vector2.ONE * reach * 2.0), false)


func _draw_ball(center: Vector2) -> void:
    _draw_glow(center, 30.0, TRAIL)
    draw_circle(center, 10.0, INK)
    draw_circle(center, 8.5, TRAIL)
    draw_circle(center, 5.5, LIGHT_CORE)


## The part of the shot drawn so far, in board units.
func travelled_path() -> PackedVector2Array:
    var path := PackedVector2Array(shot.get("path", PackedVector2Array()))
    if travel >= 1.0 or path.size() < 2:
        return path
    var left: float = 0.0
    for i in range(path.size() - 1):
        left += path[i].distance_to(path[i + 1])
    left *= travel
    var shown := PackedVector2Array([path[0]])
    for i in range(path.size() - 1):
        var step: float = path[i].distance_to(path[i + 1])
        if left <= step:
            shown.append(path[i].lerp(path[i + 1], left / maxf(step, 0.000001)))
            break
        shown.append(path[i + 1])
        left -= step
    return shown


## A lantern lights when the ball reaches it, never before.
func reached(target: Vector2, path: PackedVector2Array) -> bool:
    if travel >= 1.0:
        return true
    for i in range(path.size() - 1):
        var closest: Vector2 = Geometry2D.get_closest_point_to_segment(target, path[i], path[i + 1])
        if target.distance_to(closest) <= float(level["radius"]) + 0.001:
            return true
    return false


func _draw() -> void:
    _draw_water(Rect2(_corner(), Vector2.ONE * _square()))
    if level.is_empty():
        return

    var lit_set: Array[int] = []
    if travel >= 1.0:
        lit_set = lit_mirrors()
    for i in range(level["mirrors"].size()):
        var mirror: Dictionary = level["mirrors"][i]
        _draw_mirror(_point(mirror["a"]), _point(mirror["b"]), lit_set.has(i))

    var path: PackedVector2Array = travelled_path()
    var hit: Array = shot.get("hit", [])
    var radius: float = float(level["radius"]) * _square()
    var lit_centers: Array[Vector2] = []
    for i in range(level["targets"].size()):
        var lit: bool = i < hit.size() and bool(hit[i]) and reached(level["targets"][i], path)
        var center: Vector2 = _point(level["targets"][i])
        _draw_lantern(center, radius, lit)
        if lit:
            lit_centers.append(center)

    var launch: Vector2 = _point(Rules.START)
    if shot.is_empty():
        _draw_ghost()
        _draw_guide(launch)
        _draw_ball(launch)
        return
    for layer in [[13.0, Color(TRAIL, 0.28)], [5.0, TRAIL], [2.0, LIGHT_CORE]]:
        for i in range(path.size() - 1):
            draw_line(_point(path[i]), _point(path[i + 1]), layer[1], layer[0], true)
    # The trail must never hide a check mark (A2: shape, not colour).
    for center in lit_centers:
        _draw_check(center)
    draw_circle(launch, 5.0, TRAIL)
    if path.size() > 0:
        _draw_ball(_point(path[path.size() - 1]))


func _draw_ghost() -> void:
    if ghost_path.size() < 2:
        return
    for i in range(ghost_path.size() - 1):
        draw_dashed_line(_point(ghost_path[i]), _point(ghost_path[i + 1]), GHOST, 2.0, 7.0, true, true)
    draw_arc(_point(ghost_path[ghost_path.size() - 1]), 5.0, 0.0, TAU, 24, GHOST, 2.0, true)


## Launch direction: beads of light that shrink away from the ball.
func _draw_guide(launch: Vector2) -> void:
    var direction: Vector2 = Rules.direction(angle)
    var reach: float = _square() * 0.29
    for i in range(1, 8):
        var at: float = float(i) / 7.0
        var bead: Vector2 = launch + direction * lerpf(18.0, reach, at)
        draw_circle(bead, lerpf(5.0, 3.6, at), INK)
        draw_circle(bead, lerpf(3.6, 2.4, at), LIGHT_CORE)


func _draw_check(center: Vector2) -> void:
    var mark := PackedVector2Array([center + Vector2(-8, 0), center + Vector2(-2, 7), center + Vector2(10, -8)])
    draw_polyline(mark, LIGHT_CORE, 7.5, true)
    draw_polyline(mark, INK, 3.5, true)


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
