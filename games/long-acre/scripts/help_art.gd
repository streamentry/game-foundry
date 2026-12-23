extends Control
## Small drawn examples for the help sheet, using the board's own crop painter.

const Field = preload("res://scripts/field.gd")

var kind := ""
var pal: Dictionary = {}
var font: Font


func _draw() -> void:
	match kind:
		"wheat", "flax":
			var s := minf(size.x, size.y)
			Field.paint_crop(self, Rect2((size - Vector2(s, s)) / 2.0, Vector2(s, s)), 1 if kind == "wheat" else 2, pal)
		"plant", "close", "win":
			_scene()
		"trail":
			_line(Vector2(4, size.y / 2), Vector2(size.x - 4, size.y / 2), pal["hedge"], 8.0)
			_line(Vector2(8, size.y / 2), Vector2(size.x - 8, size.y / 2), pal["rust"], 3.0)
			_badge(size / 2.0, "1", pal["rust"], pal["on_rust"], 11.0)
		"hint":
			draw_dashed_line(Vector2(4, size.y / 2), Vector2(size.x - 4, size.y / 2), pal["rust"], 5.0, 9.0, true, true)
		"gift":
			draw_arc(size / 2.0, 14.0, 0.0, TAU, 40, pal["rust"], 3.0, true)
		"lane":
			draw_rect(Rect2(2, size.y / 2 - 15, size.x - 4, 30), Color(pal["hedge"], 0.24))
			_badge(size / 2.0, "4", pal["hedge"], pal["on_hedge"], 14.0)
		"bar":
			var y := size.y / 2
			draw_rect(Rect2(2, y - 4, size.x - 4, 8), pal["panel"])
			draw_rect(Rect2(2, y - 4, size.x * 0.4, 8), pal["wheat"])
			draw_line(Vector2(size.x / 2, y - 9), Vector2(size.x / 2, y + 9), pal["ink"], 3.0)


## Two fields side by side: open, one closing, or both sown.
func _scene() -> void:
	var s := minf(size.y - 12.0, (size.x - 12.0) / 2.0)
	var o := (size - Vector2(s * 2.0, s)) / 2.0
	var at := func(x: int, y: int) -> Vector2: return o + Vector2(x, y) * s
	var lines: Array = [[0, 0, 1, 0], [0, 0, 0, 1]]
	if kind != "plant":
		lines += [[0, 1, 1, 1], [1, 0, 2, 0]]
		Field.paint_crop(self, Rect2(o, Vector2(s, s)), 1, pal)
	if kind == "win":
		lines += [[1, 0, 1, 1], [2, 0, 2, 1], [1, 1, 2, 1]]
		Field.paint_crop(self, Rect2(o + Vector2(s, 0), Vector2(s, s)), 1, pal)
	for l in lines:
		_line(at.call(l[0], l[1]), at.call(l[2], l[3]), pal["hedge"], 6.0)
	if kind == "plant":
		draw_dashed_line(at.call(0, 1), at.call(1, 1), pal["rust"], 5.0, 8.0, true, true)
	elif kind == "close":
		_line(at.call(1, 0), at.call(1, 1), pal["rust"], 6.0)
	for y in 2:
		for x in 3:
			draw_circle(at.call(x, y), 4.5, pal["ink"], true, -1.0, true)


func _line(a: Vector2, b: Vector2, colour: Color, w: float) -> void:
	draw_line(a, b, colour, w, true)


func _badge(at: Vector2, text: String, fill: Color, ink: Color, r: float) -> void:
	draw_circle(at, r, fill, true, -1.0, true)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(font, at + Vector2(-w / 2.0, (font.get_ascent(16) - font.get_descent(16)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
