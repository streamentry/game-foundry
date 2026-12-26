extends Control
## Small drawn illustrations for the help sheet: the key to every mark on the board and the
## pictures for the three rule steps. They draw with the same pieces and marks as the board.

const R = preload("res://scripts/rules.gd")
const Art = preload("res://scripts/piece_art.gd")
const BoardView = preload("res://scripts/board_view.gd")
const Strip = preload("res://scripts/strip.gd")

const INK := Color("#1B232C")
const CREAM := Color("#FBF4E2")

var kind := "dot"


func setup(k: String) -> Control:
	kind = k
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	match k:
		"step_pick", "step_move", "step_goal":
			custom_minimum_size = Vector2(176, 52)
		"pips":
			custom_minimum_size = Vector2(64, 48)
		_:
			custom_minimum_size = Vector2(48, 48)
	return self


func _sq(r: Rect2, dark: bool) -> void:
	draw_rect(r, BoardView.DARK if dark else BoardView.LIGHT)


func _dot(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color(INK, 0.78))
	draw_arc(c, r, 0.0, TAU, 20, Color(1, 1, 1, 0.5), 1.5, true)


func _ring(c: Vector2, r: float) -> void:
	draw_arc(c, r, 0.0, TAU, 32, Color(INK, 0.9), 4.0, true)
	draw_arc(c, r, 0.0, TAU, 32, Color(1, 1, 1, 0.55), 1.5, true)


func _piece(r: Rect2, k: int, white: bool) -> void:
	Art.draw(self, k, white, r.grow(-2.0))


func _draw() -> void:
	var s := Rect2(0, 0, 48, 48)
	match kind:
		"selected":
			_sq(s, false)
			draw_rect(s, Color(BoardView.EMBER, 0.55))
			draw_rect(s.grow(-2.0), BoardView.EMBER, false, 4.0)
			_piece(s, R.KNIGHT, true)
		"dot":
			_sq(s, true)
			_dot(s.get_center(), 7.0)
		"ring":
			_sq(s, false)
			_piece(s, R.ROOK, false)
			_ring(s.get_center(), 21.0)
		"last":
			_sq(s, true)
			draw_rect(s, Color(BoardView.GOLD, 0.5))
			_piece(s, R.BISHOP, true)
		"check":
			_sq(s, false)
			_piece(s, R.KING, false)
			var tl := Vector2(s.end.x - 17, 2)
			var tri := PackedVector2Array([tl + Vector2(8, 0), tl + Vector2(16, 14), tl + Vector2(0, 14)])
			draw_colored_polygon(tri, BoardView.DANGER)
			draw_line(tl + Vector2(8, 4), tl + Vector2(8, 9), CREAM, 2.0, true)
			draw_circle(tl + Vector2(8, 11.5), 1.3, CREAM)
		"hint":
			_sq(s, true)
			draw_rect(s.grow(-1.5), BoardView.EMBER, false, 4.0)
			draw_rect(s.grow(-6.0), BoardView.EMBER, false, 2.0)
			_piece(s, R.QUEEN, true)
		"pips":
			for i in 2:
				var c := Vector2(16 + i * 32, 24)
				var pts := PackedVector2Array([c + Vector2(0, -12), c + Vector2(12, 0), c + Vector2(0, 12), c + Vector2(-12, 0)])
				if i == 0:
					draw_colored_polygon(pts, BoardView.EMBER)
					draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(6, -4)]), INK, 2.5, true)
				var closed := pts.duplicate()
				closed.append(pts[0])
				draw_polyline(closed, INK if i == 0 else Color("#5A6B7A"), 2.5, true)
		"climb":
			_sq(s, true)
			Strip.draw_goal(self, "promote", s, true)
		"hold":
			_sq(s, false)
			Strip.draw_goal(self, "hold", s)
		"facing":
			_sq(s, false)
			BoardView.draw_facing(self, s)
		"tick":
			draw_circle(Vector2(24, 24), 15.0, BoardView.EMBER)
			draw_polyline(PackedVector2Array([Vector2(16, 24), Vector2(22, 30), Vector2(33, 17)]), INK, 4.0, true)
		"step_pick":
			_sq(Rect2(0, 0, 52, 52), false)
			_sq(Rect2(52, 0, 52, 52), true)
			_sq(Rect2(104, 0, 52, 52), false)
			draw_rect(Rect2(0, 0, 52, 52), Color(BoardView.EMBER, 0.55))
			draw_rect(Rect2(2, 2, 48, 48), BoardView.EMBER, false, 4.0)
			_piece(Rect2(0, 0, 52, 52), R.KNIGHT, true)
			_dot(Vector2(78, 26), 7.0)
			_dot(Vector2(130, 26), 7.0)
		"step_move":
			_sq(Rect2(0, 0, 52, 52), true)
			_sq(Rect2(52, 0, 52, 52), false)
			_sq(Rect2(104, 0, 52, 52), true)
			_piece(Rect2(0, 0, 52, 52), R.ROOK, true)
			draw_rect(Rect2(0, 0, 52, 52), Color(BoardView.GOLD, 0.5))
			draw_rect(Rect2(104, 0, 52, 52), Color(BoardView.GOLD, 0.5))
			_piece(Rect2(104, 0, 52, 52), R.ROOK, true)
			draw_line(Vector2(58, 26), Vector2(94, 26), INK, 4.0, true)
			draw_polyline(PackedVector2Array([Vector2(84, 16), Vector2(96, 26), Vector2(84, 36)]), INK, 4.0, true)
		"step_goal":
			_sq(Rect2(0, 0, 52, 52), false)
			Art.draw_tipped(self, false, Rect2(0, 0, 52, 52), 1)
			var tl := Vector2(32, 2)
			var tri := PackedVector2Array([tl + Vector2(8, 0), tl + Vector2(16, 14), tl + Vector2(0, 14)])
			draw_colored_polygon(tri, BoardView.DANGER)
			draw_line(tl + Vector2(8, 4), tl + Vector2(8, 9), CREAM, 2.0, true)
			draw_circle(tl + Vector2(8, 11.5), 1.3, CREAM)
			_sq(Rect2(76, 0, 100, 52), true)
			_piece(Rect2(78, 6, 44, 44), R.KNIGHT, true)
			_piece(Rect2(140, 0, 30, 30), R.QUEEN, false)
			_piece(Rect2(140, 22, 30, 30), R.ROOK, false)
			draw_line(Vector2(122, 22), Vector2(138, 15), CREAM, 3.0, true)
			draw_line(Vector2(122, 32), Vector2(138, 38), CREAM, 3.0, true)
