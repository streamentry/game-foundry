extends Control
## Draws the room of the open case and turns pointer and touch input into rule
## input. Drawing happens in room units (Content.ROOM_SIZE), scaled uniformly and
## centred in whatever space the layout gives. Gestures are consumed here, so a
## drag on the room never scrolls the page behind it.

const Palette = preload("res://scripts/palette.gd")
const Content = preload("res://scripts/case_content.gd")
const Rules = preload("res://scripts/case_rules.gd")
const Copy = preload("res://scripts/copy.gd")
const ThemeBuilder = preload("res://scripts/theme_builder.gd")

const SOLVE_SECONDS: float = 1.2
const STAMP_TEXT_SIZE: int = 30
const STAMP_PAD: float = 10.0
const STAMP_ANGLE_DEGREES: float = -6.0
const STAMP_CENTRE: Vector2 = Vector2(191.0, 340.0)

var state: Dictionary = {}
var eyes_closed: bool = false
var reduce_motion: bool = false
## High contrast draws thicker progress rings in the deeper accent and a heavier touch focus ring.
var high_contrast: bool = false
## 0 = the solved look is not shown, 1 = fully shown. Animated once on a solve.
var solve_t: float = 0.0
var _spec: Dictionary = {}
var _touching: bool = false
var _focus: Vector2 = Content.SETTLE_ANCHOR
var _solve_tween: Tween


func _ready() -> void:
	add_to_group("board")
	mouse_filter = Control.MOUSE_FILTER_STOP


## Shows another case. Any touch in progress is dropped.
func set_case(spec: Dictionary) -> void:
	_spec = spec
	_touching = false
	_focus = Content.SETTLE_ANCHOR
	_kill_solve_tween()
	solve_t = 0.0
	queue_redraw()


## Plays the solved look once after a correct answer. With instant (reduce
## motion) it is shown at once. Nothing flashes: the look only fades in.
func play_solve(instant: bool) -> void:
	_kill_solve_tween()
	if instant:
		solve_t = 1.0
		queue_redraw()
		return
	solve_t = 0.0
	_solve_tween = create_tween()
	_solve_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_solve_tween.tween_method(_set_solve_t, 0.0, 1.0, SOLVE_SECONDS)
	_solve_tween.tween_callback(_set_solve_t.bind(1.0))


## Shows or hides the solved look without animation, e.g. when a solved case opens.
func show_solved(solved: bool) -> void:
	_kill_solve_tween()
	solve_t = 1.0 if solved else 0.0
	queue_redraw()


func _set_solve_t(value: float) -> void:
	solve_t = value
	queue_redraw()


func _kill_solve_tween() -> void:
	if _solve_tween != null and _solve_tween.is_valid():
		_solve_tween.kill()
	_solve_tween = null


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
	_draw_solved()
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


## The solved look: a warm wash, one thread per found clue drawing in toward the
## room centre (staggered by clue order), a dot at the centre and a stamp.
func _draw_solved() -> void:
	if solve_t <= 0.0:
		return
	var found: Array = Rules.revealed_clues(state)
	draw_rect(Rect2(Vector2.ZERO, Content.ROOM_SIZE), Color(Palette.WAVE, 0.16 * solve_t), true)
	var clues: Array = _spec["clues"]
	for i in range(clues.size()):
		var clue: Dictionary = clues[i]
		if not found.has(String(clue["id"])):
			continue
		var anchor: Vector2 = Content.SETTLE_ANCHOR
		var target: String = String(clue["target"])
		if target != "":
			anchor = _spec["targets"][target]["at"]
		var reach: float = clampf(solve_t * 1.4 - 0.08 * float(i), 0.0, 1.0)
		draw_line(anchor, anchor.lerp(Content.SETTLE_ANCHOR, reach), Palette.ACCENT, 2.0, true)
	if solve_t >= 0.7:
		draw_circle(Content.SETTLE_ANCHOR, 4.0, Palette.ACCENT)
	if solve_t > 0.5:
		_draw_stamp()
	var s: float = _scale()
	draw_set_transform(_offset(), 0.0, Vector2(s, s))


## The CASE CLOSED stamp: a panel-coloured plate, an ink frame and bold text,
## tilted and drawn in its own transform. Fades in and settles from 1.15x.
func _draw_stamp() -> void:
	var alpha: float = clampf((solve_t - 0.5) * 2.0, 0.0, 1.0)
	var grow: float = lerpf(1.15, 1.0, alpha)
	var s: float = _scale()
	var room_xf := Transform2D(0.0, Vector2(s, s), 0.0, _offset())
	var stamp_xf := Transform2D(deg_to_rad(STAMP_ANGLE_DEGREES), Vector2(grow, grow), 0.0, STAMP_CENTRE)
	draw_set_transform_matrix(room_xf * stamp_xf)
	var font: Font = ThemeBuilder.bold_font()
	var text: String = Copy.CASE_CLOSED_STAMP
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, STAMP_TEXT_SIZE)
	var box: Vector2 = text_size + Vector2(2.0, 2.0) * STAMP_PAD
	var plate := Rect2(-box * 0.5, box)
	draw_rect(plate, Color(Palette.PANEL, alpha), true)
	draw_rect(plate, Color(Palette.INK, alpha), false, 3.0)
	var baseline := Vector2(plate.position.x + STAMP_PAD, plate.position.y + STAMP_PAD + font.get_ascent(STAMP_TEXT_SIZE))
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, STAMP_TEXT_SIZE, Color(Palette.INK, alpha))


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
		var ring_color: Color = Palette.ACCENT_HC if high_contrast else Palette.ACCENT
		var ring_width: float = 9.0 if high_contrast else 6.0
		draw_arc(centre, radius, -PI * 0.5, -PI * 0.5 + ratio * TAU, 48, ring_color, ring_width, true)


func _draw_focus() -> void:
	if not _touching and not eyes_closed:
		return
	var color: Color = Palette.WAVE if eyes_closed else Palette.INK
	var width: float = 2.0
	if high_contrast and not eyes_closed:
		color = Palette.INK_HC
		width = 3.0
	draw_arc(_focus, 10.0, 0.0, TAU, 24, color, width, true)
	draw_circle(_focus, 2.5, color)
