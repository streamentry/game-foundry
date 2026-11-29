extends Control
## Draws the village square from a Ripples state. Shape carries mood, colour
## only reinforces it: circle = calm, square = irritated, triangle = upset.

const Rules = preload("res://scripts/karma_rules.gd")
const Grid = preload("res://scripts/karma_grid.gd")

const GROUND: Color = Color("#E8DDCB")
const LINE: Color = Color("#B9AA94")
const WELL: Color = Color("#3B4F56")
const INK: Color = Color("#1F2A30")
const PAPER: Color = Color("#FFFBF3")
const CALM_FILL: Color = Color("#2A6F61")
const IRRITATED_FILL: Color = Color("#8A5A08")
const UPSET_FILL: Color = Color("#A8402A")
const INTENT_RING: Color = Color("#1F2A30")

var state: Dictionary = {}
var marked: String = ""


func show_state(next: Dictionary, marked_id: String) -> void:
	state = next
	marked = marked_id
	queue_redraw()


func _draw() -> void:
	if state.is_empty():
		return
	var cell: float = minf(size.x, size.y) / float(Grid.SIZE)
	var origin: Vector2 = (size - Vector2(cell, cell) * Grid.SIZE) * 0.5
	draw_rect(Rect2(origin, Vector2(cell, cell) * Grid.SIZE), GROUND)
	_draw_grid_lines(origin, cell)
	_draw_well(origin, cell)
	_draw_people(origin, cell)


func _draw_grid_lines(origin: Vector2, cell: float) -> void:
	for i in range(Grid.SIZE + 1):
		var offset: float = cell * i
		draw_line(origin + Vector2(offset, 0), origin + Vector2(offset, cell * Grid.SIZE), LINE, 1.0)
		draw_line(origin + Vector2(0, offset), origin + Vector2(cell * Grid.SIZE, offset), LINE, 1.0)


func _draw_well(origin: Vector2, cell: float) -> void:
	for wall in state["walls"]:
		var centre: Vector2 = origin + (Vector2(float(wall[0]), float(wall[1])) + Vector2(0.5, 0.5)) * cell
		draw_circle(centre, cell * 0.42, WELL)
		draw_arc(centre, cell * 0.3, 0.0, TAU, 24, PAPER, 3.0)
		_text("Well", centre + Vector2(0, cell * 0.62), cell, INK)


func _draw_people(origin: Vector2, cell: float) -> void:
	for p in state["villagers"]:
		var c: Vector2i = Grid.cell_of(p)
		var centre: Vector2 = origin + (Vector2(c.x, c.y) + Vector2(0.5, 0.5)) * cell
		var mood: int = Rules.mood_of(state, Rules.index_of(state, p["id"]))
		var radius: float = cell * 0.36
		if p["id"] == marked:
			draw_arc(centre, radius + 6.0, 0.0, TAU, 32, INTENT_RING, 3.0)
		match mood:
			Rules.MOOD_CALM:
				draw_circle(centre, radius, CALM_FILL)
			Rules.MOOD_IRRITATED:
				draw_rect(Rect2(centre - Vector2(radius, radius), Vector2(radius, radius) * 2.0), IRRITATED_FILL)
			_:
				draw_colored_polygon(PackedVector2Array([
					centre + Vector2(0, -radius * 1.15),
					centre + Vector2(radius * 1.05, radius * 0.85),
					centre + Vector2(-radius * 1.05, radius * 0.85),
				]), UPSET_FILL)
		_text(str(p["name"]).substr(0, 1), centre + Vector2(0, cell * 0.12), cell, PAPER)


func _text(value: String, centre: Vector2, cell: float, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var font_size: int = 22
	var width: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, centre + Vector2(-width * 0.5, font_size * 0.35), value,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
