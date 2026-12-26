extends Control
## Small drawn examples for the help sheet and the result, using the star's own painters.

const Sewn = preload("res://scripts/sewn.gd")
const Palette = preload("res://scripts/palette.gd")

var kind := ""
var pal: Dictionary = {}
var font: Font


func _draw() -> void:
	var c := size / 2.0
	if kind.begins_with("side"):
		Sewn.button(self, c, minf(size.x, size.y) * 0.42, int(kind.trim_prefix("side")))
		return
	var box := StyleBoxFlat.new()
	box.bg_color = pal["felt"]
	box.set_corner_radius_all(8)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	match kind:
		"hop":
			var p := _row(3, c.y + 4)
			Sewn.button(self, p[1], 11, 1)
			Sewn.button(self, p[0], 11, 0, 0.5)
			_ring(p[2], 14)
			Sewn.button(self, p[2], 11, 0)
			draw_arc(p[1], p[1].x - p[0].x, PI * 1.12, PI * 1.88, 20, pal["lit"], 3.0, true)
		"chain":
			var a := Vector2(12, size.y - 13)
			var b := a + Vector2(36, 0)
			var d := b + Vector2(18, -36)
			for q in [a, b, d]:
				_hole(q)
			Sewn.button(self, (a + b) / 2.0, 9, 1)
			Sewn.button(self, (b + d) / 2.0, 9, 2)
			Sewn.thread(self, PackedVector2Array([a, b, d]), pal["lit"], 3.0, pal["hole"])
			Sewn.badge(self, b, "1", pal["lit"], pal["on_lit"], 8.0, font)
			Sewn.button(self, d, 10, 0)
			_ring(d, 13)
		"goal":
			for r in 3:
				for i in r + 1:
					Sewn.button(self, Vector2(c.x + (i - r / 2.0) * 19.0, 14.0 + r * 17.0), 8.5, 0)
		"pearl":
			Sewn.button(self, c, 14, 0)
		"others":
			Sewn.button(self, c + Vector2(-12, 0), 10, 1)
			Sewn.button(self, c + Vector2(12, 0), 10, 2)
		"lit":
			_hole(c)
			_ring(c, 11)
		"number":
			Sewn.thread(self, PackedVector2Array([Vector2(4, c.y), Vector2(size.x - 4, c.y)]), pal["lit"], 3.0, pal["hole"])
			Sewn.badge(self, c, "1", pal["lit"], pal["on_lit"], 9.0, font)
		"left":
			_hole(Vector2(13, c.y))
			draw_arc(Vector2(13, c.y), 8.0, 0, TAU, 28, Palette.FACE[4], 2.5, true)
			Sewn.thread(self, PackedVector2Array([Vector2(13, c.y), Vector2(size.x - 13, c.y)]), Palette.FACE[4], 2.6, pal["hole"])
			Sewn.button(self, Vector2(size.x - 13, c.y), 9, 4)
		"look":  # two threads from one hole: yours in pearl, the longer one in gold
			var from := Vector2(9, size.y - 10)
			Sewn.thread(self, PackedVector2Array([from, Vector2(c.x - 2, 11), Vector2(size.x - 9, 11)]), pal["lit"], 3.0, pal["hole"])
			Sewn.thread(self, PackedVector2Array([from, Vector2(size.x - 14, size.y - 10)]), Palette.FACE[0], 2.6, pal["hole"])
			_ring(Vector2(size.x - 9, 11), 6)
			draw_arc(Vector2(size.x - 14, size.y - 10), 6.0, 0, TAU, 28, Palette.FACE[0], 2.4, true)
		"hem":
			for s in [[Vector2(6, size.y - 6), Vector2(c.x, 6)], [Vector2(c.x, 6), Vector2(size.x - 6, size.y - 6)]]:
				for i in 4:
					draw_line(s[0].lerp(s[1], (i + 0.15) / 4.0), s[0].lerp(s[1], (i + 0.75) / 4.0), Palette.FACE[0], 3.2, true)
		"tape":
			var bar := Rect2(5, size.y - 17, size.x - 10, 10)
			draw_rect(bar, pal["tape"])
			for i in 5:
				draw_line(Vector2(bar.position.x + 4 + i * (bar.size.x - 8) / 4.0, bar.end.y), Vector2(bar.position.x + 4 + i * (bar.size.x - 8) / 4.0, bar.end.y - 5), pal["on_tape"], 1.5)
			Sewn.button(self, Vector2(c.x + 4, bar.position.y - 9), 8, 0)


func _row(n: int, y: float) -> Array:
	var out: Array = []
	for i in n:
		var p := Vector2(size.x * (i + 0.5) / n, y)
		_hole(p)
		out.append(p)
	return out


func _hole(p: Vector2) -> void:
	draw_circle(p, 5.0, pal["hole"], true, -1.0, true)
	draw_arc(p, 5.8, 0, TAU, 20, pal["eyelet"], 1.4, true)


func _ring(p: Vector2, r: float) -> void:
	draw_arc(p, r, 0, TAU, 28, pal["lit"], 2.8, true)
