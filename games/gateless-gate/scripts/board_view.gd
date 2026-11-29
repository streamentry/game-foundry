extends Control
## Custom-drawn 5 by 5 board. Shapes and colour only; no image or sound assets.
## Colour is never the only cue: the screen text describes every state too.

signal cell_tapped(cell: Vector2i)

const RoomData = preload("res://scripts/room_data.gd")
const Rules = preload("res://scripts/rules.gd")

const STRIP: float = 64.0
const FLOOR: Color = Color("#FFFDF8")
const LINE: Color = Color("#C9BFAE")
const WALL: Color = Color("#3E4A46")
const GATE_OPEN: Color = Color("#E9C46A")
const GATE_SHUT: Color = Color("#8E2F2F")
const FIGURE: Color = Color("#1F5C55")
const GUARD: Color = Color("#8A4B2A")
const STAFF: Color = Color("#6B4A2B")
const CHEST: Color = Color("#7A5A3A")
const RING_TRACK: Color = Color("#D8CDBB")
const RING_FILL: Color = Color("#1F5C55")

var state: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func set_state(value: Dictionary) -> void:
	state = value
	queue_redraw()


func _side() -> float:
	return minf(size.x, size.y - STRIP)


func _origin() -> Vector2:
	return Vector2((size.x - _side()) * 0.5, 0.0)


func _cell_rect(cell: Vector2i) -> Rect2:
	var unit: float = _side() / float(RoomData.SIZE)
	return Rect2(_origin() + Vector2(cell) * unit, Vector2(unit, unit))


func _gui_input(event: InputEvent) -> void:
	var point: Vector2 = Vector2.ZERO
	var pressed: bool = false
	var mouse := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		point = mouse.position
		pressed = true
	elif touch != null and touch.pressed:
		point = touch.position
		pressed = true
	if not pressed:
		return
	var unit: float = _side() / float(RoomData.SIZE)
	var local: Vector2 = (point - _origin()) / unit
	var cell := Vector2i(floori(local.x), floori(local.y))
	if cell.x < 0 or cell.y < 0 or cell.x >= RoomData.SIZE or cell.y >= RoomData.SIZE:
		return
	accept_event()
	cell_tapped.emit(cell)


func _draw() -> void:
	if state.is_empty():
		return
	draw_rect(Rect2(_origin(), Vector2(_side(), _side())), LINE)
	for y in range(RoomData.SIZE):
		for x in range(RoomData.SIZE):
			draw_rect(_cell_rect(Vector2i(x, y)).grow(-2.0), FLOOR)
	for wall in state["walls"]:
		draw_rect(_cell_rect(wall).grow(-2.0), WALL)
	if Rules.mirror_active(state):
		_draw_reflected_walls()
	_draw_exit()
	_draw_chest()
	_draw_staff()
	_draw_guardian()
	_draw_figure()
	if state["mechanic"] == "stillness":
		_draw_ring()


func _center(cell: Vector2i) -> Vector2:
	return _cell_rect(cell).get_center()


func _draw_exit() -> void:
	var rect: Rect2 = _cell_rect(state["exit"]).grow(-6.0)
	if state["mechanic"] == "stillness" and not bool(state["revealed"]):
		draw_rect(rect, LINE, false, 2.0)
		return
	if Rules.exit_open(state):
		draw_rect(rect, GATE_OPEN)
		draw_rect(rect, WALL, false, 3.0)
		draw_rect(rect.grow(-10.0), FLOOR, false, 2.0)
		return
	draw_rect(rect, GATE_SHUT)
	draw_line(rect.position, rect.end, FLOOR, 4.0)
	draw_line(Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), FLOOR, 4.0)


func _draw_chest() -> void:
	if state["mechanic"] != "chest":
		return
	var box: Rect2 = _cell_rect(state["chest"]).grow(-14.0)
	draw_rect(box, CHEST)
	if bool(state["chest_open"]):
		draw_rect(Rect2(box.position + Vector2(0.0, -12.0), Vector2(box.size.x, 10.0)), CHEST)
		draw_rect(box.grow(-6.0), FLOOR)
	else:
		var mid: float = box.position.x + box.size.x * 0.5
		draw_line(Vector2(mid, box.position.y), Vector2(mid, box.end.y), FLOOR, 3.0)
		draw_rect(box, WALL, false, 2.0)


func _draw_reflected_walls() -> void:
	## Walls seen only in the glass: a faint translucent fill with an ink outline,
	## so they read as a reflection and still block the figure.
	for wall in state["mirror_walls"]:
		var rect: Rect2 = _cell_rect(wall).grow(-2.0)
		draw_rect(rect, Color(WALL, 0.28))
		draw_rect(rect, WALL, false, 2.0)


func _draw_staff() -> void:
	if state["staff"] == Rules.NONE:
		return
	var c: Vector2 = _center(state["staff"])
	draw_line(c + Vector2(0.0, -28.0), c + Vector2(0.0, 28.0), STAFF, 5.0)
	draw_circle(c + Vector2(0.0, -30.0), 7.0, STAFF)


func _draw_guardian() -> void:
	if state["guardian"] == Rules.NONE:
		return
	var c: Vector2 = _center(state["guardian"])
	var points := PackedVector2Array([
		c + Vector2(0.0, -30.0),
		c + Vector2(-24.0, 26.0),
		c + Vector2(24.0, 26.0),
	])
	draw_colored_polygon(points, GUARD)


func _draw_figure() -> void:
	var c: Vector2 = _center(state["pos"])
	if bool(state["seated"]):
		draw_rect(Rect2(c + Vector2(-22.0, 10.0), Vector2(44.0, 12.0)), FIGURE)
		draw_circle(c + Vector2(0.0, -6.0), 12.0, FIGURE)
	else:
		draw_circle(c, 20.0, FIGURE)
		draw_arc(c, 20.0, 0.0, TAU, 32, FLOOR, 3.0)


func _draw_ring() -> void:
	var side: float = _side()
	var c: Vector2 = _origin() + Vector2(34.0, side + 32.0)
	draw_arc(c, 22.0, 0.0, TAU, 48, RING_TRACK, 8.0)
	var fraction: float = Rules.still_fraction(state)
	if fraction > 0.0:
		draw_arc(c, 22.0, -PI * 0.5, -PI * 0.5 + TAU * fraction, 48, RING_FILL, 8.0)
