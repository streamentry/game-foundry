extends Control
## Small drawings for the "?" sheet: each board mark of the key, and the three illustrated steps.
## Drawn with the same shapes as the board (board_art.gd), so the key matches the play screen.

const Art = preload("res://scripts/board_art.gd")
const R = preload("res://scripts/rules.gd")

## Kinds: black, white, last, one_breath, breaths, dead, owner_black, owner_white, hint, target,
## ring, step_take, step_count, step_repeat.
var kind := "black"
var pal: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if pal.is_empty():
		return
	var s := minf(size.x, size.y)
	var c := size / 2.0
	var r := s * 0.34
	match kind:
		"black":
			Art._stone(self, pal, c, r, R.BLACK, 1.0)
		"white":
			Art._stone(self, pal, c, r, R.WHITE, 1.0)
		"last":
			Art._stone(self, pal, c, r, R.BLACK, 1.0)
			var q := r * 0.5
			draw_rect(Rect2(c - Vector2(q, q), Vector2(q * 2.0, q * 2.0)), pal["black_mark"])
		"one_breath":
			Art._stone(self, pal, c + Vector2(-s * 0.12, 0), r, R.WHITE, 1.0)
			draw_arc(c + Vector2(-s * 0.12, 0), r + 3.0, 0.5, TAU - 0.5, 32, pal["on_breath"], 2.0, true)
			_dot(c + Vector2(s * 0.42, 0), s)
		"breaths":
			_dot(c + Vector2(-s * 0.36, 0), s)
			_dot(c + Vector2(0, -s * 0.36), s)
			Art._stone(self, pal, c + Vector2(s * 0.12, s * 0.12), r * 0.9, R.BLACK, 0.55)
		"dead":
			Art._stone(self, pal, c, r * 0.62, R.WHITE, 0.42)
			var k := r * 0.32
			draw_line(c + Vector2(-k, -k), c + Vector2(k, k), pal["black"], 2.0, true)
			draw_line(c + Vector2(-k, k), c + Vector2(k, -k), pal["black"], 2.0, true)
		"owner_black", "owner_white":
			var q2 := s * 0.13
			var fill: Color = pal["black"] if kind == "owner_black" else pal["shell"]
			draw_rect(Rect2(c - Vector2(q2, q2), Vector2(q2 * 2.0, q2 * 2.0)), fill)
		"hint":
			for i in 10:
				var a := TAU * i / 10.0 + 0.08
				draw_arc(c, r, a, a + TAU / 10.0 - 0.22, 8, pal["on_breath"], 4.5, true)
				draw_arc(c, r, a, a + TAU / 10.0 - 0.22, 8, pal["breath"], 2.4, true)
		"target":
			Art._stone(self, pal, c, r, R.WHITE, 1.0)
			var h := r * 0.5
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h * 1.1), c + Vector2(h, h * 0.7), c + Vector2(-h, h * 0.7)]), pal["black"])
		"ring":
			draw_arc(c, r * 0.8, 0.0, TAU, 40, pal["ink"], 2.0, true)
		"step_take":
			# The white stone's last breath is on its right; the arrow is your next stone.
			var u := _patch(c, 3, 3)
			Art._stone(self, pal, c, u * 0.45, R.WHITE, 1.0)
			for d in [Vector2(0, -u), Vector2(-u, 0), Vector2(0, u)]:
				Art._stone(self, pal, c + d, u * 0.45, R.BLACK, 1.0)
			Art._stone(self, pal, c + Vector2(u, 0), u * 0.45, R.BLACK, 0.5)
			draw_arc(c + Vector2(u, 0), u * 0.45, 0.0, TAU, 24, pal["on_breath"], 1.5, true)
		"step_count":
			# A wall of each colour, and the points each side alone surrounds.
			var u := _patch(c, 4, 3)
			for row in 3:
				var y := (row - 1) * u
				Art._stone(self, pal, c + Vector2(-0.5 * u, y), u * 0.45, R.BLACK, 1.0)
				Art._stone(self, pal, c + Vector2(0.5 * u, y), u * 0.45, R.WHITE, 1.0)
				_square(c + Vector2(-1.5 * u, y), u * 0.17, pal["black"])
				_square(c + Vector2(1.5 * u, y), u * 0.17, pal["shell"])
		"step_repeat":
			# A ko: one stone has just been taken; taking straight back is not allowed.
			var u := _patch(c, 4, 3)
			for d in [Vector2(-0.5, -1), Vector2(-1.5, 0), Vector2(-0.5, 1)]:
				Art._stone(self, pal, c + d * u, u * 0.45, R.BLACK, 1.0)
			for d in [Vector2(0.5, -1), Vector2(1.5, 0), Vector2(0.5, 1)]:
				Art._stone(self, pal, c + d * u, u * 0.45, R.WHITE, 1.0)
			Art._stone(self, pal, c + Vector2(0.5 * u, 0), u * 0.45, R.BLACK, 1.0)
			var k2 := u * 0.26
			for z in [1.0, -1.0]:
				draw_line(c + Vector2(-0.5 * u - k2, -k2 * z), c + Vector2(-0.5 * u + k2, k2 * z), pal["breath"], 3.0, true)


## A small piece of the board, cols x rows points, centred. Returns the spacing.
func _patch(c: Vector2, cols: int, rows: int) -> float:
	var u := minf(size.x / (cols + 0.1), size.y / (rows + 0.1))
	var half := Vector2(cols, rows) * u / 2.0
	draw_rect(Rect2(c - half, half * 2.0), pal["lacquer"])
	for i in cols:
		var x := c.x + (i - (cols - 1) / 2.0) * u
		draw_line(Vector2(x, c.y - half.y), Vector2(x, c.y + half.y), pal["line"], 1.2, true)
	for i in rows:
		var y := c.y + (i - (rows - 1) / 2.0) * u
		draw_line(Vector2(c.x - half.x, y), Vector2(c.x + half.x, y), pal["line"], 1.2, true)
	return u


func _square(c: Vector2, half: float, fill: Color) -> void:
	draw_rect(Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), fill)


func _dot(at: Vector2, s: float) -> void:
	var rr := s * 0.09
	draw_circle(at, rr, pal["breath"])
	draw_arc(at, rr, 0.0, TAU, 24, pal["on_breath"], 1.5, true)
