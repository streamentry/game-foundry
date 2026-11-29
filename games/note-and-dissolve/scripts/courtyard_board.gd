extends Control
## Custom-drawn courtyard. Reads the rules state and emits player intents only:
## tap a red thought to strike it, hold a gold thought to grab it.

signal strike_requested(id: int)
signal grab_requested(id: int)
signal hint_requested(text: String)

const Rules = preload("res://scripts/note_rules.gd")
const Catalog = preload("res://scripts/note_catalog.gd")

const HOLD_SECONDS: float = 0.45
const HIT_RADIUS: float = 34.0
const BASE_THOUGHT_RADIUS: float = 18.0
const SHRINK_PER_GENERATION: float = 0.78

const COLOR_GROUND: Color = Color("#E9E1CF")
const COLOR_RING_BAND: Color = Color("#DCD1B8")
const COLOR_RING_LINE: Color = Color("#3E4C55")
const COLOR_CENTRE: Color = Color("#2F3B42")
const COLOR_INK: Color = Color("#1D262B")
const COLOR_OUTLINE: Color = Color("#2A1E0C")
const COLOR_CRAVING: Color = Color("#E0A526")
const COLOR_AVERSION: Color = Color("#B8402F")
const COLOR_NEUTRAL: Color = Color("#4E6B82")

var state: Dictionary = {}
var _pressed_id: int = -1
var _press_time: float = 0.0


func set_state(next: Dictionary) -> void:
    state = next
    queue_redraw()


func thought_at(point: Vector2) -> int:
    var best_id: int = -1
    var best_distance: float = HIT_RADIUS
    var thoughts: Array = state.get("thoughts", [])
    for thought in thoughts:
        var distance: float = _to_screen(thought).distance_to(point)
        if distance <= best_distance:
            best_distance = distance
            best_id = int(thought["id"])
    return best_id


func _scale_factor() -> float:
    return (minf(size.x, size.y) * 0.5 - 8.0) / Rules.EDGE_RADIUS


func _to_screen(thought: Dictionary) -> Vector2:
    var radius: float = float(thought["radius"]) * _scale_factor()
    var angle: float = float(thought["angle"])
    return size * 0.5 + Vector2(cos(angle), sin(angle)) * radius


func _gui_input(event: InputEvent) -> void:
    var press: InputEventMouseButton = event as InputEventMouseButton
    if press == null or press.button_index != MOUSE_BUTTON_LEFT:
        return
    accept_event()
    if press.pressed:
        _on_press(press.position)
    elif _pressed_id >= 0:
        _pressed_id = -1
        hint_requested.emit("Hold a gold thought a little longer to grab it.")


func _on_press(point: Vector2) -> void:
    var id: int = thought_at(point)
    if id < 0:
        return
    var label: String = _label_of(id)
    var group: String = Catalog.group_of(label)
    if group == Catalog.GROUP_AVERSION:
        strike_requested.emit(id)
    elif group == Catalog.GROUP_CRAVING:
        _pressed_id = id
        _press_time = 0.0
    else:
        hint_requested.emit("Neutral thoughts cannot be grabbed or struck. Note them in the ring.")


func _process(delta: float) -> void:
    if _pressed_id < 0:
        return
    _press_time += delta
    queue_redraw()
    if _press_time >= HOLD_SECONDS:
        var id: int = _pressed_id
        _pressed_id = -1
        grab_requested.emit(id)


func _label_of(id: int) -> String:
    var thoughts: Array = state.get("thoughts", [])
    for thought in thoughts:
        if int(thought["id"]) == id:
            return String(thought["label"])
    return ""


func _draw() -> void:
    var centre: Vector2 = size * 0.5
    var k: float = _scale_factor()
    draw_circle(centre, Rules.EDGE_RADIUS * k + 4.0, COLOR_GROUND)
    draw_arc(centre, Rules.EDGE_RADIUS * k + 4.0, 0.0, TAU, 96, COLOR_RING_LINE, 1.5)
    draw_circle(centre, Rules.RING_RADIUS * k, COLOR_RING_BAND)
    draw_arc(centre, Rules.RING_RADIUS * k, 0.0, TAU, 96, COLOR_RING_LINE, 3.0)
    draw_circle(centre, Rules.CENTRE_RADIUS * k, COLOR_CENTRE)
    if state.is_empty():
        return
    var thoughts: Array = state["thoughts"]
    for thought in thoughts:
        _draw_thought(thought)
    _draw_hold_progress()
    _draw_held(centre)


func _draw_thought(thought: Dictionary) -> void:
    var label: String = String(thought["label"])
    var at: Vector2 = _to_screen(thought)
    var radius: float = BASE_THOUGHT_RADIUS * pow(SHRINK_PER_GENERATION, float(thought["gen"]))
    var fill: Color = _fill_for(Catalog.group_of(label))
    var shape: String = Catalog.shape_of(label)
    if shape == "circle":
        draw_circle(at, radius, fill)
        draw_arc(at, radius, 0.0, TAU, 32, COLOR_OUTLINE, 2.0)
        return
    var points: PackedVector2Array = _polygon_for(shape, at, radius)
    draw_colored_polygon(points, fill)
    var outline: PackedVector2Array = points.duplicate()
    outline.append(points[0])
    draw_polyline(outline, COLOR_OUTLINE, 2.0)


func _polygon_for(shape: String, at: Vector2, r: float) -> PackedVector2Array:
    var points := PackedVector2Array()
    if shape == "diamond":
        points = PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0),
            at + Vector2(0, r), at + Vector2(-r, 0)])
    elif shape == "star":
        for i in range(10):
            var angle: float = -PI * 0.5 + float(i) * TAU / 10.0
            var reach: float = r if i % 2 == 0 else r * 0.45
            points.append(at + Vector2(cos(angle), sin(angle)) * reach)
    elif shape == "jagged arrow":
        points = PackedVector2Array([at + Vector2(0, -r), at + Vector2(0.9 * r, 0.6 * r),
            at + Vector2(0.4 * r, 0.4 * r), at + Vector2(0, 0.8 * r),
            at + Vector2(-0.4 * r, 0.4 * r), at + Vector2(-0.9 * r, 0.6 * r)])
    else:
        points = PackedVector2Array([at + Vector2(-r, -r), at + Vector2(r, -r),
            at + Vector2(r, r), at + Vector2(-r, r)])
    return points


func _fill_for(group: String) -> Color:
    if group == Catalog.GROUP_CRAVING:
        return COLOR_CRAVING
    if group == Catalog.GROUP_AVERSION:
        return COLOR_AVERSION
    return COLOR_NEUTRAL


func _draw_hold_progress() -> void:
    if _pressed_id < 0:
        return
    for thought in state["thoughts"]:
        if int(thought["id"]) == _pressed_id:
            var progress: float = clampf(_press_time / HOLD_SECONDS, 0.0, 1.0)
            draw_arc(_to_screen(thought), 27.0, -PI * 0.5, -PI * 0.5 + TAU * progress,
                40, COLOR_INK, 3.0)
            return


func _draw_held(centre: Vector2) -> void:
    var held: float = float(state.get("held", 0.0))
    if held < 1.0:
        return
    var text: String = "+%d held (not a score)" % int(held)
    draw_string(ThemeDB.fallback_font, Vector2(centre.x - 140.0, 26.0), text,
        HORIZONTAL_ALIGNMENT_CENTER, 280.0, 22, COLOR_INK)
