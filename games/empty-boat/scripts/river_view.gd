extends Control
## Draws the river from the rules state and turns a press, drag or touch into steer targets.
## It holds no game logic. Every gesture on the river is accepted, so the page never scrolls.

const Rules = preload("res://scripts/river_rules.gd")
const Palette = preload("res://scripts/palette.gd")

signal pointer_target(world_x: float)
signal pointer_released

const WATER_LEVEL: float = 0.8
const EDGE_MARGIN: float = 8.0
const BANK_WIDTH: float = 8.0
const RIPPLE_GAP: float = 36.0
const ROWS: int = 24
const LANTERN_SIZE: float = 10.0
const LANTERN_GAP: float = 22.0

var state: Dictionary = {}
var reduce_motion: bool = false
var dragging: bool = false


func _init() -> void:
	## Everything the river draws stays inside its own rect.
	clip_contents = true


func show_state(next: Dictionary) -> void:
	state = next
	queue_redraw()


func set_reduce_motion(on: bool) -> void:
	reduce_motion = on
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_press(touch.pressed, touch.position.x)
		accept_event()
	elif event is InputEventScreenDrag:
		if dragging:
			_emit_target((event as InputEventScreenDrag).position.x)
		accept_event()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_press(button.pressed, button.position.x)
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		_emit_target((event as InputEventMouseMotion).position.x)
		accept_event()


func _press(pressed: bool, local_x: float) -> void:
	dragging = pressed
	if pressed:
		_emit_target(local_x)
	else:
		pointer_released.emit()


func _emit_target(local_x: float) -> void:
	var fraction: float = clampf(local_x / maxf(size.x, 1.0), 0.0, 1.0)
	pointer_target.emit(fraction * Rules.WORLD_WIDTH)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.INK)
	if state.is_empty():
		return
	var cfg: Dictionary = Rules.stretch(state)
	var unit: float = size.x / Rules.WORLD_WIDTH
	var base_y: float = _water_y(unit)
	var dist: float = float(state["dist"])
	_draw_calm(cfg, unit, base_y, dist)
	_draw_banks(unit, base_y, dist)
	_draw_mouth(unit, base_y, dist)
	for boat in Rules.boats(state):
		_draw_ai_boat(boat, unit, base_y, dist)
	_draw_player(unit, base_y)
	if Rules.is_won(state):
		_draw_mouth_scene()


## Lantern centres for a won run: one per piece let go, in a gentle arc above the boat.
## Empty unless the run is won, so play never shows them.
func win_marks() -> Array:
	var marks: Array = []
	if state.is_empty() or not Rules.is_won(state):
		return marks
	var shed: Array = state["shed"]
	var unit: float = size.x / Rules.WORLD_WIDTH
	var boat := Vector2(float(state["x"]) * unit, _water_y(unit))
	var radius: float = Rules.hitbox_radius(state) * unit
	var low: Vector2 = Vector2.ONE * LANTERN_SIZE
	var high: Vector2 = size - Vector2.ONE * LANTERN_SIZE
	var count: int = shed.size()
	for i in range(count):
		var t: float = 0.0 if count == 1 else -1.0 + 2.0 * float(i) / float(count - 1)
		var x: float = boat.x + (float(i) - float(count - 1) * 0.5) * LANTERN_GAP
		var y: float = boat.y - radius - 28.0 - 6.0 * (1.0 - absf(t))
		marks.append(Vector2(clampf(x, low.x, maxf(low.x, high.x)), clampf(y, low.y, maxf(low.y, high.y))))
	return marks


## The mouth scene: static lanterns on the water, one for each piece let go, and a label.
func _draw_mouth_scene() -> void:
	var half: float = LANTERN_SIZE * 0.5
	for mark in win_marks():
		var centre: Vector2 = mark
		var rect := Rect2(centre - Vector2(half, half), Vector2(LANTERN_SIZE, LANTERN_SIZE))
		draw_rect(rect, Palette.LANTERN)
		draw_rect(rect, Palette.OUTLINE, false, 2.0)
		draw_line(Vector2(centre.x, rect.end.y), Vector2(centre.x, rect.end.y + 8.0), Palette.PAPER, 1.5)
	draw_string(Palette.body_font(), Vector2(BANK_WIDTH + 12.0, 28.0),
		"Mouth reached", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Palette.PAPER)


## The row where the player's boat sits: the usual water level, lifted if needed so the
## whole ring (at full cargo) and a margin fit inside the river.
func _water_y(unit: float) -> float:
	var ring: float = Rules.hitbox_radius(state) * unit + 6.0
	var low: float = size.y - ring - EDGE_MARGIN
	var high: float = ring + EDGE_MARGIN
	return clampf(size.y * WATER_LEVEL, high, maxf(high, low))


func _draw_calm(cfg: Dictionary, unit: float, base_y: float, dist: float) -> void:
	var calm: Array = cfg["calm"]
	var top: float = base_y - (float(calm[1]) - dist) * unit
	var bottom: float = base_y - (float(calm[0]) - dist) * unit
	var band := Rect2(0.0, top, size.x, bottom - top).intersection(Rect2(Vector2.ZERO, size))
	if band.size.y <= 0.0:
		return
	draw_rect(band, Palette.CALM)
	if band.size.y > 40.0:
		draw_string(Palette.body_font(), Vector2(BANK_WIDTH + 12.0, band.position.y + 24.0),
			"Calm water", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Palette.PAPER)


func _draw_banks(unit: float, base_y: float, dist: float) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for row in range(ROWS + 1):
		var py: float = size.y * float(row) / float(ROWS)
		var edge: Vector2 = Rules.bank_at(state, dist + (base_y - py) / unit)
		left.append(Vector2(edge.x * unit, py))
		right.append(Vector2(edge.y * unit, py))
	var land_left := left.duplicate()
	land_left.append(Vector2(0.0, size.y))
	land_left.append(Vector2(0.0, 0.0))
	draw_colored_polygon(land_left, Palette.RIPPLE)
	var land_right := right.duplicate()
	land_right.append(Vector2(size.x, size.y))
	land_right.append(Vector2(size.x, 0.0))
	draw_colored_polygon(land_right, Palette.RIPPLE)
	draw_polyline(left, Palette.BANK, BANK_WIDTH)
	draw_polyline(right, Palette.BANK, BANK_WIDTH)
	_draw_ripples(unit, base_y, dist)


## Ripples scroll with the river unless reduce motion is on; then they stay still.
func _draw_ripples(unit: float, base_y: float, dist: float) -> void:
	var offset: float = 0.0 if reduce_motion else fmod(dist * unit, RIPPLE_GAP)
	var y: float = offset - RIPPLE_GAP
	while y < size.y:
		var edge: Vector2 = Rules.bank_at(state, dist + (base_y - y) / unit)
		var lo: float = edge.x * unit
		var hi: float = edge.y * unit
		draw_line(Vector2(lo + 16.0, y), Vector2(lo + 40.0, y), Palette.RIPPLE, 2.0)
		draw_line(Vector2(hi - 40.0, y), Vector2(hi - 16.0, y), Palette.RIPPLE, 2.0)
		y += RIPPLE_GAP


func _draw_mouth(unit: float, base_y: float, dist: float) -> void:
	var length: float = Rules.length(state)
	var y: float = base_y - (length - dist) * unit
	if y < -20.0 or y > size.y:
		return
	var edge: Vector2 = Rules.bank_at(state, length)
	draw_line(Vector2(edge.x * unit, y), Vector2(edge.y * unit, y), Palette.WARN, 3.0)
	draw_string(Palette.body_font(), Vector2(edge.x * unit + 6.0, y - 6.0),
		"River mouth", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Palette.PAPER)


func _draw_ai_boat(boat: Dictionary, unit: float, base_y: float, dist: float) -> void:
	var rel: float = float(boat["y"]) - dist
	if rel < -8.0 or rel * unit > base_y:
		return
	var radius: float = float(boat["r"]) * unit
	var center := Vector2(Rules.ai_x(state, boat) * unit, base_y - rel * unit)
	var rect := Rect2(center - Vector2(radius, radius * 1.4), Vector2(radius * 2.0, radius * 2.8))
	draw_rect(rect, Palette.OTHER_BOAT)
	draw_rect(rect, Palette.OUTLINE, false, 2.0)
	draw_line(Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y), Palette.OUTLINE, 2.0)


func _draw_player(unit: float, base_y: float) -> void:
	var radius: float = Rules.hitbox_radius(state) * unit
	var center := Vector2(float(state["x"]) * unit, base_y)
	draw_arc(center, radius, 0.0, TAU, 40, Palette.PAPER, 1.5)
	if float(state["bumped"]) > 0.0:
		## The pulse is decoration; reduce motion keeps the ring still.
		var pulse: float = 0.0 if reduce_motion else 4.0 * sin(float(state["bumped"]) * 18.0)
		draw_arc(center, radius + 6.0 + pulse, 0.0, TAU, 40, Palette.WARN, 3.0)
	var hull := PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(-radius * 0.8, radius * 0.7),
		center + Vector2(radius * 0.8, radius * 0.7),
	])
	draw_colored_polygon(hull, Palette.PAPER)
	var outline := hull.duplicate()
	outline.append(hull[0])
	draw_polyline(outline, Palette.OUTLINE, 2.0)
	_draw_cargo_tags(center, radius)


func _draw_cargo_tags(center: Vector2, radius: float) -> void:
	var count: int = Rules.carried_count(state)
	for i in range(count):
		var x: float = center.x - float(count) * 4.0 + float(i) * 8.0
		draw_rect(Rect2(x, center.y + radius * 0.1, 6.0, 6.0), Palette.OUTLINE)
