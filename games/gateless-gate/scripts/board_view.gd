extends Control
## Custom-drawn 5 by 5 board. Shapes and colour only; no image or sound assets.
## Every state has a shape or outline as well as a colour. The board takes all
## touches and drags on itself so a gesture here never scrolls the page.

signal cell_tapped(cell: Vector2i)

const RoomData = preload("res://scripts/room_data.gd")
const Rules = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")

const SLIDE_RATE: float = 14.0
const LIGHT_STEP: float = 0.15
const LIGHT_RISE: float = 0.3
const LIGHT_ALPHA: float = 0.25

var state: Dictionary = {}
var motion: bool = true
var shown: Vector2 = Vector2.ZERO
var light_t: float = -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)


func set_state(value: Dictionary) -> void:
	var first: bool = state.is_empty()
	state = value
	if first and not state.is_empty():
		shown = Vector2(state["pos"])
	var solved: bool = not state.is_empty() and Rules.is_solved(state)
	if not solved:
		light_t = -1.0
	elif light_t < 0.0:
		light_t = light_duration()
	queue_redraw()


func set_motion(on: bool) -> void:
	motion = on


## Call on a pass: the gate lights the room outward from the exit. With motion off the
## final wash appears at once.
func start_light() -> void:
	if motion:
		light_t = 0.0
	else:
		light_t = light_duration()
	queue_redraw()


## Light for one cell at time t: each Manhattan ring starts LIGHT_STEP later and rises
## over LIGHT_RISE. Monotonic in t, so it never flashes.
static func light_amount(cell: Vector2i, exit_cell: Vector2i, t: float) -> float:
	if t >= light_duration():
		return 1.0
	var d: int = absi(cell.x - exit_cell.x) + absi(cell.y - exit_cell.y)
	var start: float = float(d) * LIGHT_STEP
	return clampf((t - start) / LIGHT_RISE, 0.0, 1.0)


static func light_duration() -> float:
	return 8.0 * LIGHT_STEP + LIGHT_RISE


func light_level(cell: Vector2i) -> float:
	if light_t < 0.0:
		return 0.0
	return light_amount(cell, Vector2i(state["exit"]), light_t)


func _advance_light(delta: float) -> void:
	if light_t < 0.0 or light_t >= light_duration():
		return
	if motion:
		light_t = minf(light_t + delta, light_duration())
	else:
		light_t = light_duration()
	queue_redraw()


func _process(delta: float) -> void:
	if state.is_empty():
		return
	_advance_light(delta)
	var target: Vector2 = Vector2(state["pos"])
	if not motion:
		shown = target
	else:
		shown = shown.lerp(target, clampf(delta * SLIDE_RATE, 0.0, 1.0))
	if shown.distance_to(target) > 0.001 or Rules.has_kind(state, "stillness") or motion and Rules.has_kind(state, "rotate"):
		queue_redraw()


func _side() -> float:
	return minf(size.x, size.y)


func _origin() -> Vector2:
	return Vector2((size.x - _side()) * 0.5, (size.y - _side()) * 0.5)


func _unit() -> float:
	return _side() / float(RoomData.SIZE)


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(_origin() + Vector2(cell) * _unit(), Vector2(_unit(), _unit()))


func _center(cell: Vector2i) -> Vector2:
	return _cell_rect(cell).get_center()


func _gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	var motion_event := event as InputEventMouseMotion
	if drag != null or motion_event != null:
		accept_event()
		return
	var point: Vector2 = Vector2.ZERO
	var pressed: bool = false
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		point = mouse.position
		pressed = true
	elif touch != null and touch.pressed:
		point = touch.position
		pressed = true
	if mouse != null or touch != null:
		accept_event()
	if not pressed:
		return
	var local: Vector2 = (point - _origin()) / _unit()
	var cell := Vector2i(floori(local.x), floori(local.y))
	if cell.x < 0 or cell.y < 0 or cell.x >= RoomData.SIZE or cell.y >= RoomData.SIZE:
		return
	cell_tapped.emit(cell)


func _draw() -> void:
	if state.is_empty():
		return
	draw_rect(Rect2(_origin(), Vector2(_side(), _side())), Palette.LINE)
	for y in range(RoomData.SIZE):
		for x in range(RoomData.SIZE):
			draw_rect(_cell_rect(Vector2i(x, y)).grow(-2.0), Palette.FLOOR)
	if light_t >= 0.0:
		_draw_light()
	if state["pad"] != Rules.NONE:
		_draw_pad()
	for wall in state["walls"]:
		draw_rect(_cell_rect(wall).grow(-2.0), Palette.WALL)
	if Rules.mirror_active(state):
		_draw_glass()
	if bool(state["echo_loud"]) or Rules.has_kind(state, "echoes"):
		_draw_echoes()
	_draw_exit()
	_draw_chest()
	_draw_item(state["staff"], "staff")
	_draw_item(state["key"], "key")
	_draw_guardian()
	_draw_figure()
	if bool(state["rotating"]):
		_draw_turning()


func _draw_light() -> void:
	## Square tints only, one per non-wall cell, drawn over the floor and under everything else.
	var exit_cell: Vector2i = Vector2i(state["exit"])
	for y in range(RoomData.SIZE):
		for x in range(RoomData.SIZE):
			var cell := Vector2i(x, y)
			if cell in state["walls"]:
				continue
			var amount: float = light_amount(cell, exit_cell, light_t)
			draw_rect(_cell_rect(cell).grow(-2.0), Color(Palette.GATE_OPEN, LIGHT_ALPHA * amount))


func _draw_pad() -> void:
	var rect: Rect2 = _cell_rect(state["pad"]).grow(-4.0)
	draw_rect(rect, Palette.PAD)
	draw_rect(rect, Palette.INK, false, 2.0)


func _draw_glass() -> void:
	## Reflected walls: a faint translucent fill with an ink outline. They block too.
	for wall in state["mirror_walls"]:
		var rect: Rect2 = _cell_rect(wall).grow(-2.0)
		draw_rect(rect, Color(Palette.WALL, 0.28))
		draw_rect(rect, Palette.WALL, false, 2.0)


func _draw_echoes() -> void:
	## Crowded squares: a solid ring while the room is loud, a dotted ring when quiet.
	var loud: bool = bool(state["echo_loud"])
	for cell in state["echoes"]:
		var c: Vector2 = _center(cell)
		var radius: float = _unit() * 0.32
		if loud:
			draw_arc(c, radius, 0.0, TAU, 32, Palette.MUTED, 3.0)
		else:
			for i in range(8):
				var angle: float = TAU * float(i) / 8.0
				draw_circle(c + Vector2(cos(angle), sin(angle)) * radius, 2.5, Palette.MUTED)


func _draw_exit() -> void:
	var rect: Rect2 = _cell_rect(state["exit"]).grow(-6.0)
	if Rules.has_kind(state, "stillness") and not bool(state["revealed"]):
		draw_rect(rect, Palette.LINE, false, 2.0)
		return
	if Rules.shut_reason(state) == "":
		draw_rect(rect, Palette.GATE_OPEN)
		draw_rect(rect, Palette.WALL, false, 3.0)
		draw_rect(rect.grow(-10.0), Palette.FLOOR, false, 2.0)
		return
	draw_rect(rect, Palette.GATE_SHUT)
	draw_line(rect.position, rect.end, Palette.FLOOR, 4.0)
	draw_line(Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), Palette.FLOOR, 4.0)


func _draw_chest() -> void:
	if not Rules.has_kind(state, "chest"):
		return
	var box: Rect2 = _cell_rect(state["chest"]).grow(-14.0)
	draw_rect(box, Palette.CHEST)
	if bool(state["chest_open"]):
		draw_rect(Rect2(box.position + Vector2(0.0, -12.0), Vector2(box.size.x, 10.0)), Palette.CHEST)
		draw_rect(box.grow(-6.0), Palette.FLOOR)
	else:
		var mid: float = box.position.x + box.size.x * 0.5
		draw_line(Vector2(mid, box.position.y), Vector2(mid, box.end.y), Palette.FLOOR, 3.0)
		draw_rect(box, Palette.WALL, false, 2.0)


func _draw_item(cell: Variant, kind: String) -> void:
	if cell == Rules.NONE:
		return
	var c: Vector2 = _center(cell)
	if kind == "staff":
		draw_line(c + Vector2(0.0, -28.0), c + Vector2(0.0, 28.0), Palette.STAFF, 5.0)
		draw_circle(c + Vector2(0.0, -30.0), 7.0, Palette.STAFF)
	else:
		draw_arc(c + Vector2(-8.0, 0.0), 10.0, 0.0, TAU, 24, Palette.INK, 3.0)
		draw_line(c + Vector2(2.0, 0.0), c + Vector2(24.0, 0.0), Palette.INK, 3.0)
		draw_line(c + Vector2(18.0, 0.0), c + Vector2(18.0, 8.0), Palette.INK, 3.0)


func _draw_guardian() -> void:
	if state["guardian"] == Rules.NONE:
		return
	var c: Vector2 = _center(state["guardian"])
	var points := PackedVector2Array([
		c + Vector2(0.0, -30.0),
		c + Vector2(-24.0, 26.0),
		c + Vector2(24.0, 26.0),
	])
	draw_colored_polygon(points, Palette.GUARD)


func _draw_figure() -> void:
	var c: Vector2 = _origin() + (shown + Vector2(0.5, 0.5)) * _unit()
	if bool(state["seated"]):
		draw_rect(Rect2(c + Vector2(-22.0, 10.0), Vector2(44.0, 12.0)), Palette.FIGURE)
		draw_circle(c + Vector2(0.0, -6.0), 12.0, Palette.FIGURE)
	else:
		draw_circle(c, 20.0, Palette.FIGURE)
		draw_arc(c, 20.0, 0.0, TAU, 32, Palette.FLOOR, 3.0)


func _draw_turning() -> void:
	## Two short arcs around the figure's square mark the floor as turning.
	var c: Vector2 = _origin() + (shown + Vector2(0.5, 0.5)) * _unit()
	var radius: float = _unit() * 0.5
	draw_arc(c, radius, 0.3, 1.9, 16, Palette.MUTED, 3.0)
	draw_arc(c, radius, 3.4, 5.0, 16, Palette.MUTED, 3.0)
