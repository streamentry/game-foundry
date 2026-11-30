extends Control
const Feedback = preload("res://scripts/feedback.gd")
const Motion = preload("res://scripts/motion.gd")
## Single touch-first shape and cutting line. Scoring is delegated to pure geometry.

signal aim_changed

const Geometry = preload("res://scripts/split_geometry.gd")
## The board is a deep teal mat (the icon's ground). The shape is a piece of cut paper lying on it,
## with a soft shadow; the cut is a taut thread across it.
const MAT = Color("#2B4A43")
const MAT_GRAIN = Color("#34564E")
const MAT_GRAIN_DARK = Color("#223F39")
const SHADOW = Color("#0F221D")
const PAPER_LIGHT = Color("#F8F6EF")
const OUTLINE = Color("#27463D")
const SHAPE = Color("#DFC68F")
const PART_A = Color("#6FA99C")
const PART_B = Color("#DCA36D")
const CUT = Color("#203D36")
const INK_TEXT = Color("#223D35")
const GRAIN_COUNT := 260
const GRAIN_SEED := 20261201
const SHADOW_STEPS := [Vector2(1.5, 2.5), Vector2(3.0, 5.0), Vector2(4.5, 7.5)]

## Grain positions as fractions of the board, made once so the mat looks the same on every redraw.
var _grain_light := PackedVector2Array()
var _grain_dark := PackedVector2Array()

var shape: PackedVector2Array = PackedVector2Array()
var angle_degrees: float = 0.0
var offset: float = 0.0
var revealed: bool = false
## Visual separation between the two revealed parts, in pixels. Animated by reveal_split().
var reveal_gap: float = 7.0
var _mouse_dragging: bool = false


## Signature moment: the two parts slide apart from a single seam to their rest gap.
## duration 0 applies the rest gap at once (reduced motion). Visual only.
func reveal_split(duration: float) -> void:
    if duration <= 0.0 or not is_inside_tree():
        set_reveal_gap(7.0)
        return
    set_reveal_gap(0.0)
    var tw := create_tween()
    tw.tween_method(set_reveal_gap, 0.0, 7.0, duration) \
        .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_reveal_gap(value: float) -> void:
    reveal_gap = value
    queue_redraw()


func set_round(points: PackedVector2Array) -> void:
    shape = points
    angle_degrees = 0.0
    offset = 0.0
    revealed = false
    queue_redraw()


func rotate_line(by_degrees: float) -> void:
    if revealed:
        return
    angle_degrees = wrapf(angle_degrees + by_degrees + 90.0, 0.0, 180.0) - 90.0
    queue_redraw()
    aim_changed.emit()


func move_line(by_amount: float) -> void:
    if revealed:
        return
    offset = clampf(offset + by_amount, -0.26, 0.26)
    queue_redraw()
    aim_changed.emit()


func measure() -> Dictionary:
    return Geometry.evaluate(shape, angle_degrees, offset)


func _scale() -> float:
    return minf(size.x * 0.92, size.y * 0.93)


func _screen_points(points: PackedVector2Array, shift: Vector2 = Vector2.ZERO) -> PackedVector2Array:
    var converted := PackedVector2Array()
    for point in points:
        converted.append(size * 0.5 + point * _scale() + shift)
    return converted


## One piece of cut paper: a soft shadow (three faint offset copies), the fill, then its edge.
func _paint_shape(points: PackedVector2Array, fill: Color, shift: Vector2 = Vector2.ZERO) -> void:
    if points.size() < 3:
        return
    for step in SHADOW_STEPS:
        draw_colored_polygon(_screen_points(points, shift + step), Color(SHADOW, 0.16))
    var mapped: PackedVector2Array = _screen_points(points, shift)
    draw_colored_polygon(mapped, fill)
    for i in range(mapped.size()):
        draw_line(mapped[i], mapped[(i + 1) % mapped.size()], OUTLINE, 2.5, true)


## The mat: deep teal with a fine, fixed grain so it reads as a real surface, not a flat fill.
func _draw_mat() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), MAT, true)
    if _grain_light.is_empty():
        var rng := RandomNumberGenerator.new()
        rng.seed = GRAIN_SEED
        for i in GRAIN_COUNT:
            var point := Vector2(rng.randf(), rng.randf())
            if i % 2 == 0:
                _grain_light.append(point)
            else:
                _grain_dark.append(point)
    for point in _grain_light:
        draw_rect(Rect2(point * size, Vector2(2.0, 2.0)), MAT_GRAIN, true)
    for point in _grain_dark:
        draw_rect(Rect2(point * size, Vector2(2.0, 2.0)), MAT_GRAIN_DARK, true)


## Letter drawn at the vertex mean of a convex part (always inside it). 24 px, ink on the fill.
func _draw_side_letter(points: PackedVector2Array, letter: String, shift: Vector2) -> void:
    if points.size() < 3:
        return
    var mean := Vector2.ZERO
    for point in points:
        mean += point
    mean /= float(points.size())
    var centre: Vector2 = size * 0.5 + mean * _scale() + shift
    draw_string(get_theme_default_font(), Vector2(centre.x - 16.0, centre.y + 9.0), letter,
        HORIZONTAL_ALIGNMENT_CENTER, 32.0, 24, INK_TEXT)


func _draw() -> void:
    _draw_mat()
    if shape.size() < 3:
        return

    var evaluation: Dictionary = measure()
    if revealed and evaluation.get("valid", false):
        var normal: Vector2 = evaluation["normal"]
        var gap: Vector2 = normal * reveal_gap
        _paint_shape(evaluation["part_a"], PART_A, gap)
        _paint_shape(evaluation["part_b"], PART_B, -gap)
        # Side A and side B are also named by letter, so they never differ by colour alone.
        _draw_side_letter(evaluation["part_a"], "A", gap)
        _draw_side_letter(evaluation["part_b"], "B", -gap)
        return

    _paint_shape(shape, SHAPE)
    # Keep the guide visible without revealing the answer.
    var radians: float = deg_to_rad(angle_degrees)
    var direction := Vector2(cos(radians), sin(radians))
    var normal := Vector2(-sin(radians), cos(radians))
    var center: Vector2 = size * 0.5 + normal * offset * _scale()
    var extent: float = maxf(size.x, size.y) * 0.60
    var near: Vector2 = center - direction * extent
    var far: Vector2 = center + direction * extent
    # A taut thread: a dark core with a fine paper highlight beside it, so it shows on both the paper and the mat.
    draw_line(near, far, CUT, 3.0, true)
    draw_line(near - normal * 2.0, far - normal * 2.0, PAPER_LIGHT, 1.0, true)
    for end in [center - direction * extent * 0.72, center + direction * extent * 0.72]:
        draw_circle(end, 6.0, CUT)
        draw_circle(end, 2.5, PAPER_LIGHT)


func _set_from_pointer(position: Vector2) -> void:
    if revealed or _scale() < 1.0:
        return
    var radians: float = deg_to_rad(angle_degrees)
    var normal := Vector2(-sin(radians), cos(radians))
    var local_point: Vector2 = (position - size * 0.5) / _scale()
    offset = clampf(local_point.dot(normal), -0.26, 0.26)
    queue_redraw()
    aim_changed.emit()


func _gui_input(event: InputEvent) -> void:
    if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
        Feedback.arm()  # a finger landed: feedback may play (QA S2)
    if event is InputEventScreenTouch:
        var touch: InputEventScreenTouch = event
        if touch.pressed and not revealed:
            Motion.touch_ring(self, touch.position)
            _set_from_pointer(touch.position)
        accept_event()
        return
    if event is InputEventMouseButton:
        var mouse: InputEventMouseButton = event
        if mouse.button_index == MOUSE_BUTTON_LEFT:
            _mouse_dragging = mouse.pressed and not revealed
            if _mouse_dragging:
                Motion.touch_ring(self, mouse.position)
                _set_from_pointer(mouse.position)
            accept_event()
        return
    if revealed:
        _mouse_dragging = false
        return
    if event is InputEventMouseMotion and _mouse_dragging:
        _set_from_pointer(event.position)
        accept_event()
