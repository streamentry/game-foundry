extends Control
## Draws the village square (MM-007) and reports taps on villagers.
## Shape carries mood; colour only reinforces it: circle = calm, square = irritated,
## triangle = upset. Snap rings are decorative and appear only when motion is on.

signal villager_chosen(villager_id: String)

const Rules = preload("res://scripts/karma_rules.gd")
const Grid = preload("res://scripts/karma_grid.gd")
const Palette = preload("res://scripts/palette.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

const RING_SECONDS: float = 0.6

var state: Dictionary = {}
var marked: String = ""
var motion: bool = true
var rings: Array = []
var seen_events: int = 0


func _ready() -> void:
	add_to_group("board")
	mouse_filter = Control.MOUSE_FILTER_STOP
	accessibility_name = "Village square with a well. Tap a villager to choose them."


func show_state(next: Dictionary, marked_id: String) -> void:
	if next.get("events", []).size() < seen_events:
		seen_events = 0
	state = next
	marked = marked_id
	_collect_rings()
	accessibility_name = "Village square with a well, %d villagers, %d upset. Tap a villager to choose them." % [
		state.get("villagers", []).size(), Rules.upset_count(state)] if not state.is_empty() else "Village square."
	queue_redraw()


## Forgets earlier events so a new run starts with no rings.
func forget_run() -> void:
	state = {}
	marked = ""
	rings.clear()
	seen_events = 0
	queue_redraw()


func set_motion(on: bool) -> void:
	motion = on
	if not on:
		rings.clear()
	queue_redraw()


func ring_count() -> int:
	return rings.size()


func _collect_rings() -> void:
	var events: Array = state.get("events", [])
	for i in range(seen_events, events.size()):
		var e: Dictionary = events[i]
		if motion and e["kind"] == "snap":
			var index: int = Rules.index_of(state, str(e["target"]))
			if index >= 0:
				rings.append({"index": index, "age": 0.0})
	seen_events = events.size()


func _process(delta: float) -> void:
	if rings.is_empty():
		return
	for ring in rings:
		ring["age"] = float(ring["age"]) + delta
	rings = rings.filter(func(ring: Dictionary) -> bool: return float(ring["age"]) < RING_SECONDS)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		accept_event()
		return
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not pressed:
		return
	accept_event()
	var index: int = _villager_at(event.position)
	if index >= 0:
		villager_chosen.emit(str(state["villagers"][index]["id"]))


func cell_size() -> float:
	return minf(size.x, size.y) / float(Grid.SIZE)


func _origin(cell: float) -> Vector2:
	return (size - Vector2(cell, cell) * Grid.SIZE) * 0.5


func _villager_at(point: Vector2) -> int:
	if state.is_empty():
		return -1
	var cell: float = cell_size()
	var local: Vector2 = (point - _origin(cell)) / cell
	var c := Vector2i(floori(local.x), floori(local.y))
	return Rules.index_of_cell(state, c)


func _draw() -> void:
	if state.is_empty():
		return
	var cell: float = cell_size()
	var origin: Vector2 = _origin(cell)
	draw_rect(Rect2(origin, Vector2(cell, cell) * Grid.SIZE), Palette.GROUND)
	for i in range(Grid.SIZE + 1):
		var offset: float = cell * i
		draw_line(origin + Vector2(offset, 0), origin + Vector2(offset, cell * Grid.SIZE), Palette.LINE, 1.0)
		draw_line(origin + Vector2(0, offset), origin + Vector2(cell * Grid.SIZE, offset), Palette.LINE, 1.0)
	_draw_well(origin, cell)
	_draw_rings(origin, cell)
	_draw_people(origin, cell)


func _draw_well(origin: Vector2, cell: float) -> void:
	for wall in state["walls"]:
		var centre: Vector2 = origin + (Vector2(float(wall[0]), float(wall[1])) + Vector2(0.5, 0.5)) * cell
		draw_circle(centre, cell * 0.42, Palette.WELL)
		_draw_well_word(centre, cell)


## Writes "Well" inside the well only when the word fits the circle; on very
## small boards the dark circle alone marks it (the board's accessible name says so).
func _draw_well_word(centre: Vector2, cell: float) -> void:
	var font: Font = UiTheme.body_font()
	var font_size: int = clampi(roundi(cell * 0.2 * 1.6), 14, 30)
	if font.get_string_size("Well", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > cell * 0.8:
		return
	_text("Well", centre, cell, Palette.PAPER, 0.2)


func _draw_rings(origin: Vector2, cell: float) -> void:
	for ring in rings:
		var p: Dictionary = state["villagers"][int(ring["index"])]
		var c: Vector2i = Grid.cell_of(p)
		var centre: Vector2 = origin + (Vector2(c.x, c.y) + Vector2(0.5, 0.5)) * cell
		var t: float = float(ring["age"]) / RING_SECONDS
		var colour := Color(Palette.UPSET, 1.0 - t)
		draw_arc(centre, cell * (0.4 + 0.6 * t), 0.0, TAU, 32, colour, 2.0)


func _draw_people(origin: Vector2, cell: float) -> void:
	for p in state["villagers"]:
		var c: Vector2i = Grid.cell_of(p)
		var centre: Vector2 = origin + (Vector2(c.x, c.y) + Vector2(0.5, 0.5)) * cell
		var mood: int = Rules.mood_of(state, Rules.index_of(state, p["id"]))
		var radius: float = cell * 0.36
		if p["id"] == marked:
			draw_arc(centre, radius + 6.0, 0.0, TAU, 32, Palette.INK, 3.0)
		var fill: Color = Palette.CALM
		match mood:
			Rules.MOOD_CALM:
				draw_circle(centre, radius, Palette.CALM)
			Rules.MOOD_IRRITATED:
				fill = Palette.IRRITATED
				draw_rect(Rect2(centre - Vector2(radius, radius), Vector2(radius, radius) * 2.0), fill)
			_:
				fill = Palette.UPSET
				draw_colored_polygon(PackedVector2Array([
					centre + Vector2(0, -radius * 1.15),
					centre + Vector2(radius * 1.05, radius * 0.85),
					centre + Vector2(-radius * 1.05, radius * 0.85),
				]), fill)
		_text(str(p["name"]).substr(0, 1), centre + Vector2(0, cell * 0.12), cell, Palette.PAPER, 0.62)


func _text(value: String, centre: Vector2, cell: float, color: Color, scale_factor: float) -> void:
	var font: Font = UiTheme.body_font()
	var font_size: int = clampi(roundi(cell * scale_factor * 1.6), 14, 30)
	var width: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, centre + Vector2(-width * 0.5, font_size * 0.35), value,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
