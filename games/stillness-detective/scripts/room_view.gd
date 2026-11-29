extends Control
## Draws the teahouse room and turns pointer input into rule input.
## The room is drawn in logical room units (Content.ROOM_SIZE) and scaled to fit.

const Content = preload("res://scripts/case_content.gd")
const Rules = preload("res://scripts/case_rules.gd")

const WALL: Color = Color("#E8DCC6")
const FLOOR: Color = Color("#C9A47A")
const BOARD: Color = Color("#B08C62")
const GLASS: Color = Color("#CFE0E3")
const FRAME: Color = Color("#6B5A4A")
const CLOCK_FACE: Color = Color("#FAF6EE")
const INK: Color = Color("#2B2A33")
const KETTLE: Color = Color("#4A4152")
const STEAM: Color = Color("#8A8294")
const CUSHION: Color = Color("#4E5D7A")
const BRASS: Color = Color("#B08D3E")
const ACCENT: Color = Color("#3D5A80")
const MARK: Color = Color("#4F7A5A")
const WAVE: Color = Color("#F2B873")
const NIGHT: Color = Color(0.05, 0.05, 0.07, 0.94)

var state: Dictionary = {}
var eyes_closed: bool = false
var _touching: bool = false
var _focus: Vector2 = Content.SETTLE_ANCHOR


func _ready() -> void:
	custom_minimum_size = Content.ROOM_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP


## Called once per frame by the controller. The rules work out any movement
## from the focus positions themselves.
func sample_input(eyes: bool) -> Dictionary:
	return {
		"touching": _touching,
		"focus": _focus,
		"eyes_closed": eyes,
	}


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_set_touch(button.pressed, button.position)
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_set_touch(touch.pressed, touch.position)
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_drag_to(motion.position)
	elif event is InputEventScreenDrag:
		_drag_to((event as InputEventScreenDrag).position)


func _set_touch(down: bool, position: Vector2) -> void:
	_touching = down
	_focus = _to_room(position)
	queue_redraw()


func _drag_to(position: Vector2) -> void:
	if not _touching:
		return
	_focus = _to_room(position)
	queue_redraw()


func _to_room(position: Vector2) -> Vector2:
	if size.x <= 0.0 or size.y <= 0.0:
		return position
	return position * Content.ROOM_SIZE / size


func _draw() -> void:
	if state.is_empty():
		return
	draw_set_transform(Vector2.ZERO, 0.0, size / Content.ROOM_SIZE)
	_draw_room()
	_draw_marks()
	if eyes_closed:
		draw_rect(Rect2(Vector2.ZERO, Content.ROOM_SIZE), NIGHT)
		_draw_waves()
	_draw_progress()
	_draw_focus()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_room() -> void:
	var width: float = Content.ROOM_SIZE.x
	var height: float = Content.ROOM_SIZE.y
	draw_rect(Rect2(0.0, 0.0, width, 300.0), WALL)
	draw_rect(Rect2(0.0, 300.0, width, height - 300.0), FLOOR)
	for y in range(300, int(height), 26):
		draw_line(Vector2(0.0, float(y)), Vector2(width, float(y)), BOARD, 2.0)
	_draw_window()
	_draw_clock()
	_draw_kettle()
	_draw_steam()
	_draw_table()
	draw_rect(Rect2(150.0, 352.0, 80.0, 22.0), CUSHION)


func _draw_window() -> void:
	draw_rect(Rect2(250.0, 190.0, 100.0, 100.0), FRAME)
	draw_rect(Rect2(256.0, 196.0, 88.0, 88.0), GLASS)
	draw_line(Vector2(300.0, 196.0), Vector2(300.0, 284.0), FRAME, 3.0)
	draw_line(Vector2(256.0, 240.0), Vector2(344.0, 240.0), FRAME, 3.0)
	draw_rect(Rect2(324.0, 234.0, 12.0, 12.0), BRASS)


func _draw_clock() -> void:
	var centre: Vector2 = Content.TARGETS["clock"]
	draw_circle(centre, 40.0, FRAME)
	draw_circle(centre, 34.0, CLOCK_FACE)
	draw_line(centre, centre + Vector2(0.0, -22.0), INK, 3.0)
	draw_line(centre, centre + Vector2(14.0, 0.0), INK, 3.0)


func _draw_kettle() -> void:
	var centre: Vector2 = Content.TARGETS["steam"] + Vector2(0.0, 60.0)
	draw_arc(centre + Vector2(0.0, -18.0), 14.0, PI, TAU, 16, KETTLE, 4.0)
	draw_circle(centre, 26.0, KETTLE)
	draw_line(centre + Vector2(22.0, -8.0), centre + Vector2(38.0, -22.0), KETTLE, 6.0)


func _draw_steam() -> void:
	var phase: float = float(Time.get_ticks_msec()) / 500.0
	var bend: float = 36.0 * (1.0 if Rules.revealed_clues(state).has("draft") \
		else Rules.progress_ratio(state, "draft"))
	for i in range(3):
		var points := PackedVector2Array()
		for t in range(11):
			var fraction: float = float(t) / 10.0
			var x: float = 110.0 + float(i - 1) * 12.0 \
				+ sin(phase + fraction * 3.0 + float(i)) * 5.0 + bend * fraction * fraction
			points.append(Vector2(x, 300.0 - fraction * 60.0))
		draw_polyline(points, STEAM, 3.0, true)


func _draw_table() -> void:
	draw_rect(Rect2(240.0, 332.0, 130.0, 12.0), FRAME)
	draw_rect(Rect2(246.0, 344.0, 10.0, 40.0), FRAME)
	draw_rect(Rect2(356.0, 344.0, 10.0, 40.0), FRAME)
	draw_rect(Rect2(270.0, 320.0, 60.0, 12.0), CLOCK_FACE)
	draw_circle(Vector2(270.0, 326.0), 6.0, CLOCK_FACE)
	draw_circle(Vector2(330.0, 326.0), 6.0, CLOCK_FACE)


## Evidence marks appear only after a clue is found. Each has its own shape.
func _draw_marks() -> void:
	var found: Array = Rules.revealed_clues(state)
	if found.has("floor_ring"):
		draw_arc(Vector2(190.0, 390.0), 20.0, 0.0, TAU, 48, MARK, 3.0)
	if found.has("ticking"):
		var centre: Vector2 = Content.TARGETS["clock"]
		draw_arc(centre, 48.0, -0.7, 0.7, 20, MARK, 3.0)
		draw_arc(centre, 62.0, -0.7, 0.7, 24, MARK, 3.0)
	if found.has("draft"):
		draw_line(Vector2(230.0, 240.0), Vector2(196.0, 252.0), MARK, 3.0)
		draw_line(Vector2(196.0, 252.0), Vector2(206.0, 244.0), MARK, 3.0)
		draw_line(Vector2(196.0, 252.0), Vector2(204.0, 260.0), MARK, 3.0)
	if found.has("latch_thread"):
		draw_polyline(PackedVector2Array([Vector2(334.0, 248.0), Vector2(342.0, 254.0),
			Vector2(338.0, 262.0), Vector2(350.0, 270.0), Vector2(356.0, 282.0)]),
			ACCENT, 3.0, true)
	if found.has("ledger"):
		draw_rect(Rect2(262.0, 298.0, 76.0, 22.0), MARK, false, 3.0)


## Sound-wave rings around the clock; they grow stronger as the dot nears it.
func _draw_waves() -> void:
	var strength: float = Rules.focus_strength(_focus, "clock")
	var centre: Vector2 = Content.TARGETS["clock"]
	var pulse: float = 1.0 + 0.04 * sin(float(Time.get_ticks_msec()) / 200.0)
	for k in range(3):
		var alpha: float = clampf(0.12 + 0.8 * strength - 0.15 * float(k), 0.0, 1.0)
		draw_arc(centre, (26.0 + float(k) * 18.0) * pulse, 0.0, TAU, 48,
			Color(WAVE, alpha), 3.0)


## Rings that fill as a hold progresses. Drawn last so they show over the dimming.
func _draw_progress() -> void:
	for id in Content.CLUE_IDS:
		if Rules.revealed_clues(state).has(id):
			continue
		var ratio: float = Rules.progress_ratio(state, String(id))
		if ratio <= 0.0:
			continue
		var spec: Dictionary = Content.CLUES[id]
		var target: String = spec["target"]
		var centre: Vector2 = Content.SETTLE_ANCHOR if target == "" else Content.TARGETS[target]
		draw_arc(centre, 34.0, -PI * 0.5, -PI * 0.5 + ratio * TAU, 48, ACCENT, 6.0)


func _draw_focus() -> void:
	if not _touching and not eyes_closed:
		return
	var color: Color = WAVE if eyes_closed else INK
	draw_arc(_focus, 10.0, 0.0, TAU, 24, color, 2.0)
	draw_circle(_focus, 2.5, color)
