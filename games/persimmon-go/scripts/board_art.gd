extends RefCounted
## Drawing for board.gd: lacquer with depth, lines, star points, stones with weight, and the
## marks (last move, one breath, breaths of the ghost, hint, problem triangle, count).
## Every mark is a shape as well as a colour. Static only; `b` is the board Control.

const R = preload("res://scripts/rules.gd")

const SETTLE_S := 0.16
const FADE_S := 0.35
const FILL_S := 2.0
const STAR_POINTS := [[2, 2], [2, 6], [6, 2], [6, 6], [4, 4]]


static func paint(b, host) -> void:
	var pal: Dictionary = host.pal
	_lacquer(b, pal)
	_lines(b, pal)
	for rc in STAR_POINTS:
		b.draw_circle(b.at(rc[0] * R.N + rc[1]), b.unit * 0.09, pal["line"])
	var st: Dictionary = host.st
	var board: Array = st["board"]
	_stones(b, pal, board)
	_breath_marks(b, pal)
	_last_mark(b, pal, board, st)
	_count_marks(b, pal, board)
	_ghost(b, pal, st)
	_hint(b, pal)
	_problem_marks(b, pal, board)


static func _lacquer(b, pal: Dictionary) -> void:
	var w: float = b.size.x
	var h: float = b.size.y
	b.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), pal["lacquer_edge"])
	var top: Color = pal["lacquer"].lightened(0.07)
	var bottom: Color = pal["lacquer"].darkened(0.05)
	var body := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h - 6.0), Vector2(0, h - 6.0)])
	b.draw_polygon(body, PackedColorArray([top, top, bottom, bottom]))
	# A soft sheen across the upper third, fading out.
	var sheen_h := (h - 6.0) * 0.36
	var sheen := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, sheen_h), Vector2(0, sheen_h)])
	var clear := Color(1, 1, 1, 0.0)
	b.draw_polygon(sheen, PackedColorArray([Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.12), clear, clear]))
	if b.grain_tex != null:
		b.draw_texture_rect(b.grain_tex, Rect2(Vector2.ZERO, Vector2(w, h - 6.0)), true, Color(1, 1, 1, 0.8))


static func _lines(b, pal: Dictionary) -> void:
	var width: float = maxf(1.2, b.unit * 0.03)
	for i in R.N:
		b.draw_line(b.at(i * R.N), b.at(i * R.N + R.N - 1), pal["line"], width, true)
		b.draw_line(b.at(i), b.at((R.N - 1) * R.N + i), pal["line"], width, true)


## Stones, with a contact shadow. A stone settling from a move is drawn a little larger first.
static func _stones(b, pal: Dictionary, board: Array) -> void:
	for p in R.CELLS:
		var v: int = board[p]
		if v == R.EMPTY:
			continue
		var r: float = b.stone_r()
		if p == b.settle_point:
			r *= lerpf(1.12, 1.0, b.settle_t)
		var dead: bool = b.counting and p in b.dead
		if dead:
			r *= 0.72
		var alpha := 0.55 if dead else 1.0
		_stone(b, pal, b.at(p), r, v, alpha, p)
		if dead:
			_cross(b, pal, b.at(p), r * 0.5, v)
	for p in b.fade_points:
		var r: float = b.stone_r() * (1.0 - 0.3 * b.fade_t)
		_stone(b, pal, b.at(p), r, b.fade_colour, 1.0 - b.fade_t, p)


## One stone. `seed_p` turns its growth lines differently for each point.
static func _stone(b, pal: Dictionary, c: Vector2, r: float, v: int, alpha: float, seed_p: int = 0) -> void:
	# A soft contact shadow: three faint rings, the nearest the strongest.
	for k in 3:
		b.draw_circle(c + Vector2(r * 0.08, r * 0.12), r * (1.0 + 0.05 * (k + 1)), Color(0, 0, 0, 0.09 * alpha))
	if v == R.BLACK:
		b.draw_circle(c, r, Color(pal["black"], alpha))
		# Soft highlight, upper left, and nothing else.
		b.draw_circle(c + Vector2(-r * 0.30, -r * 0.32), r * 0.46, Color(1, 1, 1, 0.07 * alpha))
		b.draw_circle(c + Vector2(-r * 0.32, -r * 0.34), r * 0.22, Color(1, 1, 1, 0.14 * alpha))
	else:
		b.draw_circle(c, r, Color(pal["shell"], alpha))
		_growth(b, c, r, Color(pal["shell_mark"], 0.15 * alpha), seed_p)
		b.draw_arc(c + Vector2(r * 0.12, r * 0.14), r * 0.86, 0.1, PI * 0.5 - 0.1, 24, Color(pal["shell_mark"], 0.10 * alpha), 2.0, true)


## Three or four fine, slightly curved, nearly parallel growth lines across the stone, clipped to
## it (each line is pulled inside the circle), turned by a seed so no two stones match.
static func _growth(b, c: Vector2, r: float, col: Color, seed_p: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_p * 7919 + 13
	var ang := rng.randf() * PI
	var dir := Vector2(cos(ang), sin(ang))
	var perp := Vector2(-dir.y, dir.x)
	var lines := 3 + rng.randi() % 2
	for k in lines:
		var d := (float(k) - (lines - 1) / 2.0) * r * 0.36 + rng.randf_range(-0.04, 0.04) * r
		var pts := PackedVector2Array()
		for j in 13:
			var t := -0.9 + 1.8 * j / 12.0
			var local := dir * (t * r * 0.92) + perp * (d + 0.07 * r * (1.0 - t * t))
			if local.length() > r * 0.9:
				local = local.normalized() * r * 0.9
			pts.append(c + local)
		b.draw_polyline(pts, col, 1.0, true)


static func _cross(b, pal: Dictionary, c: Vector2, s: float, v: int) -> void:
	var col: Color = pal["shell"] if v == R.BLACK else pal["black"]
	b.draw_line(c + Vector2(-s, -s), c + Vector2(s, s), col, 2.5, true)
	b.draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, 2.5, true)


## A small open dot on each breath of a group with one breath left, and a notch in the ring.
static func _breath_marks(b, pal: Dictionary) -> void:
	for g in b.breath_groups:
		var at: Vector2 = b.at(g["breath"])
		_breath_dot(b, pal, at)
		for s in g["stones"]:
			if s in b.ghost_takes:
				continue  # its cross says more
			var c: Vector2 = b.at(s)
			b.draw_arc(c, b.stone_r() + 3.0, 0.5, TAU - 0.5, 32, pal["on_breath"], 2.0, true)  # the notch faces right


static func _breath_dot(b, pal: Dictionary, at: Vector2) -> void:
	var r: float = maxf(b.unit * 0.12, 4.5)  # at least 9 px across
	b.draw_circle(at, r, pal["breath"])
	b.draw_arc(at, r, 0.0, TAU, 24, pal["on_breath"], 1.5, true)


## The last move: a small square on the stone, light on black and dark on white.
static func _last_mark(b, pal: Dictionary, board: Array, st: Dictionary) -> void:
	var p: int = b.last_point
	if p < 0 or b.counting or board[p] == R.EMPTY or p in b.marked or p in b.ghost_takes:
		return
	var c: Vector2 = b.at(p)
	var s: float = b.stone_r() * 0.36
	var col: Color = pal["black_mark"] if board[p] == R.BLACK else pal["shell_mark"]
	b.draw_rect(Rect2(c - Vector2(s, s), Vector2(s * 2.0, s * 2.0)), col)


static func _ghost(b, pal: Dictionary, st: Dictionary) -> void:
	if b.ghost < 0 or b.counting:
		return
	for p in b.ghost_breaths:
		if p != b.ghost:
			_breath_dot(b, pal, b.at(p))
	for p in b.ghost_takes:
		_stone(b, pal, b.at(p), b.stone_r() * 0.9, _other(st["turn"]) + 1, 0.35, p)
		_cross(b, pal, b.at(p), b.stone_r() * 0.45, _other(st["turn"]) + 1)
	var side: int = st["turn"]
	_stone(b, pal, b.at(b.ghost), b.stone_r(), side + 1, 0.6, b.ghost)
	_ghost_ring(b, pal)


## The ghost's own breaths are dots; the ghost point itself gets a plain ring.
static func _ghost_ring(b, pal: Dictionary) -> void:
	b.draw_arc(b.at(b.ghost), b.stone_r() + 1.5, 0.0, TAU, 40, pal["on_breath"], 2.5, true)


static func _other(side: int) -> int:
	return 1 - side


## Hint: a dashed ring round the point.
static func _hint(b, pal: Dictionary) -> void:
	if b.hint_point < 0 or b.counting:
		return
	var c: Vector2 = b.at(b.hint_point)
	var rad: float = b.unit * 0.47
	for i in 10:
		var a := TAU * i / 10.0 + 0.08
		var z := a + TAU / 10.0 - 0.22
		b.draw_arc(c, rad, a, z, 8, pal["on_breath"], 4.5, true)
		b.draw_arc(c, rad, a, z, 8, pal["breath"], 2.4, true)


## Problem targets: a triangle on each marked stone, in the colour that contrasts with it.
static func _problem_marks(b, pal: Dictionary, board: Array) -> void:
	for p in b.marked:
		if board[p] == R.EMPTY:
			continue
		var c: Vector2 = b.at(p)
		var s: float = b.stone_r() * 0.5
		var fill: Color = pal["shell"] if board[p] == R.BLACK else pal["black"]
		var tri := PackedVector2Array([c + Vector2(0, -s * 1.1), c + Vector2(s, s * 0.7), c + Vector2(-s, s * 0.7)])
		b.draw_colored_polygon(tri, fill)


## Count: owned empty points get a small square in the owner's colour; the animation fills
## them from the corners outwards, nearest corner first.
static func _count_marks(b, pal: Dictionary, board: Array) -> void:
	if not b.counting or b.owners.is_empty():
		return
	var order := fill_order()
	var limit: float = 81.0 if b.fill_t < 0.0 else b.fill_t * 81.0
	for i in order.size():
		var p: int = order[i]
		if float(i) >= limit:
			break
		var owner: int = b.owners[p]
		if owner == 0 or (board[p] != R.EMPTY and not p in b.dead):
			continue
		var c: Vector2 = b.at(p)
		var s: float = b.unit * 0.13
		var fill: Color = pal["black"] if owner == R.BLACK else pal["shell"]
		b.draw_rect(Rect2(c - Vector2(s, s), Vector2(s * 2.0, s * 2.0)), fill)
		if owner == R.WHITE:
			b.draw_rect(Rect2(c - Vector2(s, s), Vector2(s * 2.0, s * 2.0)), pal["shell_mark"], false, 1.0)


## Points ordered by their distance from the nearest corner, then by index.
static func fill_order() -> Array:
	var order: Array = []
	for p in R.CELLS:
		order.append(p)
	order.sort_custom(func(a: int, c: int) -> bool:
		var da := _corner_distance(a)
		var dc := _corner_distance(c)
		return da < dc or (da == dc and a < c))
	return order


static func _corner_distance(p: int) -> int:
	@warning_ignore("integer_division")
	var row: int = p / R.N
	var col: int = p % R.N
	return mini(row, R.N - 1 - row) + mini(col, R.N - 1 - col)
