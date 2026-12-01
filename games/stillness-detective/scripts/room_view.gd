extends Control
## Draws the room of the open case and turns pointer and touch input into rule
## input. Drawing happens in room units (Content.ROOM_SIZE), scaled uniformly and
## centred in whatever space the layout gives. Gestures are consumed here, so a
## drag on the room never scrolls the page behind it.

const Palette = preload("res://scripts/palette.gd")
const Content = preload("res://scripts/case_content.gd")
const Rules = preload("res://scripts/case_rules.gd")

var state: Dictionary = {}
var eyes_closed: bool = false
var reduce_motion: bool = false
var _spec: Dictionary = {}
var _touching: bool = false
var _focus: Vector2 = Content.SETTLE_ANCHOR


func _ready() -> void:
	add_to_group("board")
	mouse_filter = Control.MOUSE_FILTER_STOP


## Shows another case. Any touch in progress is dropped.
func set_case(spec: Dictionary) -> void:
	_spec = spec
	_touching = false
	_focus = Content.SETTLE_ANCHOR
	queue_redraw()


## Called once per frame by the controller. The rules work out any movement
## from the focus positions themselves.
func sample_input(eyes: bool) -> Dictionary:
	return {"touching": _touching, "focus": _focus, "eyes_closed": eyes}


func release_touch() -> void:
	_touching = false


## Global screen position of a point given in room units.
func screen_point(room_point: Vector2) -> Vector2:
	return get_global_rect().position + _offset() + room_point * _scale()


## The room drawn over the board area: uniform scale, centred.
func room_rect() -> Rect2:
	return Rect2(_offset(), Content.ROOM_SIZE * _scale())


func _input(event: InputEvent) -> void:
	## Releases count wherever they land, so a finger lifted over a panel
	## cannot leave the room thinking it is still held.
	if not _touching:
		return
	if event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed:
		_touching = false
	elif event is InputEventMouseButton and not (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_touching = false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_set_touch(button.pressed, button.position)
			accept_event()
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_set_touch(touch.pressed, touch.position)
		accept_event()
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_drag_to(motion.position)
			accept_event()
	elif event is InputEventScreenDrag:
		_drag_to((event as InputEventScreenDrag).position)
		accept_event()


func _set_touch(down: bool, at: Vector2) -> void:
	_touching = down
	_focus = _to_room(at)
	queue_redraw()


func _drag_to(at: Vector2) -> void:
	if not _touching:
		return
	_focus = _to_room(at)
	queue_redraw()


func _scale() -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 1.0
	return minf(size.x / Content.ROOM_SIZE.x, size.y / Content.ROOM_SIZE.y)


func _offset() -> Vector2:
	return (size - Content.ROOM_SIZE * _scale()) * 0.5


func _to_room(at: Vector2) -> Vector2:
	return (at - _offset()) / _scale()


func _draw() -> void:
	if state.is_empty() or _spec.is_empty():
		return
	var s: float = _scale()
	draw_set_transform(_offset(), 0.0, Vector2(s, s))
	draw_rect(Rect2(Vector2.ZERO, Content.ROOM_SIZE), Palette.WALL, true)
	for shape in _spec["shapes"]:
		_draw_shape(shape)
	_draw_marks()
	if eyes_closed:
		draw_rect(Rect2(Vector2.ZERO, Content.ROOM_SIZE), Palette.NIGHT, true)
		_draw_waves()
	_draw_rings()
	_draw_focus()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_shape(shape: Dictionary) -> void:
	var kind: String = String(shape["k"])
	if kind == "rect":
		var filled: bool = bool(shape["fill"])
		# Godot ignores width on filled rects and warns when one is passed, so pass -1 there.
		draw_rect(shape["r"], shape["c"], filled, -1.0 if filled else float(shape["w"]))
	elif kind == "disc":
		draw_circle(shape["at"], float(shape["r"]), shape["c"])
	elif kind == "arc":
		draw_arc(shape["at"], float(shape["r"]), float(shape["a0"]), float(shape["a1"]), 48, shape["c"], float(shape["w"]), true)
	elif kind == "line":
		draw_line(shape["a"], shape["b"], shape["c"], float(shape["w"]), true)
	elif kind == "poly":
		draw_polyline(shape["pts"], shape["c"], float(shape["w"]), true)
	elif kind == "steam":
		_draw_steam(shape)


## Three wisps rising from the base. They lean as the named clue fills and
## sway gently unless reduce motion is on.
func _draw_steam(shape: Dictionary) -> void:
	var at: Vector2 = shape["at"]
	var lean: float = float(shape["lean"]) * Rules.progress_ratio(state, String(shape["clue"]))
	var phase: float = 0.0 if reduce_motion else float(Time.get_ticks_msec()) / 500.0
	for i in range(3):
		var points := PackedVector2Array()
		for t in range(11):
			var fraction: float = float(t) / 10.0
			var sway: float = sin(phase + fraction * 3.0 + float(i)) * 5.0
			var x: float = at.x + float(i - 1) * 12.0 + sway + lean * fraction * fraction
			points.append(Vector2(x, at.y - fraction * 60.0))
		draw_polyline(points, shape["c"], 3.0, true)


## Evidence marks appear only after a clue is found. Each has its own shape.
func _draw_marks() -> void:
	var found: Array = Rules.revealed_clues(state)
	for clue in _spec["clues"]:
		if found.has(String(clue["id"])):
			for mark in clue["mark"]:
				_draw_shape(mark)


## Sound-wave rings around each dim target; they grow stronger as the focus
## nears the target, and only pulse when reduce motion is off.
func _draw_waves() -> void:
	var pulse: float = 1.0 if reduce_motion else 1.0 + 0.04 * sin(float(Time.get_ticks_msec()) / 200.0)
	for clue in _spec["clues"]:
		if String(clue["technique"]) != "dim":
			continue
		var target: String = String(clue["target"])
		var zone: Dictionary = _spec["targets"][target]
		var strength: float = Rules.focus_strength(state, _focus, target)
		for k in range(3):
			var alpha: float = clampf(0.12 + 0.8 * strength - 0.15 * float(k), 0.0, 1.0)
			draw_arc(zone["at"], (26.0 + float(k) * 18.0) * pulse, 0.0, TAU, 48,
				Color(Palette.WAVE, alpha), 3.0, true)


## Rings that fill as a hold progresses. Drawn last so they show over the dimming.
func _draw_rings() -> void:
	for clue in _spec["clues"]:
		var id: String = String(clue["id"])
		if Rules.revealed_clues(state).has(id):
			continue
		var ratio: float = Rules.progress_ratio(state, id)
		if ratio <= 0.0:
			continue
		var target: String = String(clue["target"])
		var centre: Vector2 = Content.SETTLE_ANCHOR
		var radius: float = 34.0
		if target != "":
			var zone: Dictionary = _spec["targets"][target]
			centre = zone["at"]
			radius = minf(34.0, float(zone["r"]) * 0.8)
		draw_arc(centre, radius, -PI * 0.5, -PI * 0.5 + ratio * TAU, 48, Palette.ACCENT, 6.0, true)


func _draw_focus() -> void:
	if not _touching and not eyes_closed:
		return
	var color: Color = Palette.WAVE if eyes_closed else Palette.INK
	draw_arc(_focus, 10.0, 0.0, TAU, 24, color, 2.0, true)
	draw_circle(_focus, 2.5, color)
