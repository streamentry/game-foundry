extends Control
## Small drawn examples for the help sheet and the result, using the board's own painters.

const Board = preload("res://scripts/board.gd")

var kind := ""
var pal: Dictionary = {}
var font: Font


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.36
	if kind in ["place", "mill", "move", "fly", "win"]:
		_scene()
		return
	if not kind in ["lime", "basalt"]:
		var tile := StyleBoxFlat.new()
		tile.bg_color = pal["slate"]
		tile.set_corner_radius_all(8)
		draw_style_box(tile, Rect2(Vector2.ZERO, size))
	match kind:
		"lime":
			Board.paint_stone(self, c, r, 0, pal)
		"basalt":
			Board.paint_stone(self, c, r, 1, pal)
		"ring":
			draw_arc(c, r * 0.6, 0.0, TAU, 32, pal["chalk"], 2.5, true)
		"halo":
			Board.paint_stone(self, c, r * 0.8, 0, pal)
			draw_arc(c, r * 0.8 + 4.5, 0.0, TAU, 40, pal["chalk"], 2.5, true)
		"take":
			Board.paint_stone(self, c, r * 0.8, 1, pal)
			Board.dashed_ring(self, c, r * 0.8 + 5.0, pal["chalk"], 3.0)
		"shield":
			Board.paint_stone(self, c - Vector2(3, -2), r * 0.8, 1, pal)
			Board.paint_shield(self, c + Vector2(r, -r) * 0.6, 7.0, pal)
		"wet":
			draw_line(Vector2(5, c.y), Vector2(size.x - 5, c.y), Color(pal["wet"], 0.34), 12.0, true)
			draw_line(Vector2(5, c.y), Vector2(size.x - 5, c.y), pal["wet"], 4.0, true)
		"trail":
			Board.paint_arrow(self, Vector2(8, c.y + 6), Vector2(size.x - 2, c.y + 6), 4.0, pal["ember"], 3.0)
			_badge(Vector2(size.x - 13, 12), "1")
		"hint":
			Board.dashed_ring(self, c, r * 0.75, pal["ember"], 3.5)
		"pips":
			for i in 3:
				var p := Vector2(size.x * (0.22 + 0.28 * i), c.y)
				if i == 0:
					draw_circle(p, 6.0, pal["lime"], true, -1.0, true)
				elif i == 1:
					draw_arc(p, 5.5, 0.0, TAU, 20, pal["chalk"], 2.0, true)
				else:
					draw_line(p - Vector2(4, 0), p + Vector2(4, 0), pal["chalk"], 2.0, true)


## A corner of the slate: one line of three points with a second line down from its end.
func _scene() -> void:
	var tile := StyleBoxFlat.new()
	tile.bg_color = pal["slate"]
	tile.set_corner_radius_all(10)
	draw_style_box(tile, Rect2(Vector2.ZERO, size))
	var step := minf((size.x - 28.0) / 2.0, size.y - 28.0)
	var o := Vector2((size.x - step * 2.0) / 2.0, (size.y - step) / 2.0)
	var pts: Array = [o, o + Vector2(step, 0), o + Vector2(step * 2.0, 0), o + Vector2(step * 2.0, step), o + Vector2(0, step)]
	draw_polyline(PackedVector2Array([pts[4], pts[0], pts[2], pts[3]]), pal["chalk"], 2.5, true)
	var r := step * 0.3
	var stones := {}
	match kind:
		"place":
			stones = {0: 0, 3: 1}
		"mill":
			stones = {0: 0, 1: 0, 2: 0, 3: 1}
			draw_line(pts[0], pts[2], Color(pal["wet"], 0.34), r * 0.9, true)
			draw_line(pts[0], pts[2], pal["wet"], 4.0, true)
		"move":
			stones = {0: 0, 3: 1}
		"fly":
			stones = {4: 0, 1: 1}
		"win":
			stones = {0: 0, 1: 0, 2: 0, 4: 1, 3: 1}
			draw_line(pts[0], pts[2], pal["wet"], 4.0, true)
	for i in pts.size():
		if not stones.has(i):
			draw_circle(pts[i], 3.5, pal["chalk_soft"], true, -1.0, true)
	if kind == "place":
		draw_arc(pts[1], r * 0.7, 0.0, TAU, 24, pal["chalk"], 2.5, true)
	if kind == "move":
		Board.paint_arrow(self, pts[0] + Vector2(r, 0), pts[1] + Vector2(r, 0), r * 0.2, pal["chalk"], 2.5)
	if kind == "fly":
		draw_dashed_line(pts[4], pts[2] + (pts[4] - pts[2]).normalized() * r, pal["chalk"], 2.5, 6.0, true, true)
		draw_arc(pts[2], r * 0.7, 0.0, TAU, 24, pal["chalk"], 2.5, true)
	for i in stones:
		Board.paint_stone(self, pts[i], r, stones[i], pal)
	if kind == "mill":
		Board.dashed_ring(self, pts[3], r + 4.0, pal["chalk"], 2.5)
	if kind == "win":
		var k := r * 0.7
		for i in [3, 4]:
			draw_line(pts[i] - Vector2(k, k), pts[i] + Vector2(k, k), pal["ember"], 3.0, true)


func _badge(at: Vector2, text: String) -> void:
	draw_circle(at, 10.0, pal["ember"], true, -1.0, true)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(font, at + Vector2(-w / 2.0, (font.get_ascent(16) - font.get_descent(16)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, pal["on_ember"])
