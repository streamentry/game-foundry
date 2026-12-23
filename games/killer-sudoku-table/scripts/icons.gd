extends RefCounted
## Original drawn icons and little board illustrations, used on tool buttons, in the "?" key
## and in the how-to steps. Everything is drawn from shapes, so no art files are needed.

const P = preload("res://scripts/palette.gd")


static func _poly_arc(c: Vector2, r: float, a0: float, a1: float, n: int = 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / float(n))
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


static func _text(ci: CanvasItem, font: Font, s: String, center: Vector2, size: int, color: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(font, Vector2(center.x - w / 2.0, center.y + size * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Draws `kind` inside `r`. `font` is the number font for icons that carry digits.
static func draw(ci: CanvasItem, kind: String, r: Rect2, font: Font, ink: Color, accent: Color) -> void:
	var c := r.get_center()
	var u := minf(r.size.x, r.size.y)
	var lw := maxf(2.0, u * 0.09)
	match kind:
		"undo", "redo":
			var flip := -1.0 if kind == "redo" else 1.0
			var rad := u * 0.30
			var ctr := c + Vector2(0, u * 0.06)
			var pts := _poly_arc(ctr, rad, deg_to_rad(200 if flip > 0 else -20), deg_to_rad(20 if flip > 0 else 160))
			if flip < 0:
				pts.reverse()
			ci.draw_polyline(pts, ink, lw, true)
			var tip := pts[0]
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-flip * u * 0.17, -u * 0.04), tip + Vector2(flip * u * 0.15, -u * 0.12), tip + Vector2(flip * u * 0.15, u * 0.16)]), ink)
		"pencil":
			var a := c + Vector2(u * 0.30, -u * 0.30)
			var b := c + Vector2(-u * 0.22, u * 0.22)
			var d := (a - b).normalized()
			var n := Vector2(-d.y, d.x) * u * 0.11
			ci.draw_colored_polygon(PackedVector2Array([a + n, a - n, b - n, b + n]), ink)
			ci.draw_colored_polygon(PackedVector2Array([b + n, b - n, b - d * u * 0.2]), accent)
			ci.draw_line(a - d * u * 0.12 + n, a - d * u * 0.12 - n, accent, lw * 0.8)
		"bulb":
			ci.draw_arc(c + Vector2(0, -u * 0.08), u * 0.26, deg_to_rad(130), deg_to_rad(410), 24, ink, lw, true)
			ci.draw_line(c + Vector2(-u * 0.14, u * 0.2), c + Vector2(u * 0.14, u * 0.2), ink, lw)
			ci.draw_line(c + Vector2(-u * 0.10, u * 0.31), c + Vector2(u * 0.10, u * 0.31), ink, lw)
			ci.draw_line(c + Vector2(-u * 0.12, u * 0.08), c + Vector2(-u * 0.12, u * 0.2), ink, lw)
			ci.draw_line(c + Vector2(u * 0.12, u * 0.08), c + Vector2(u * 0.12, u * 0.2), ink, lw)
		"erase":
			var l := c.x - u * 0.34
			var rr := c.x + u * 0.34
			var h := u * 0.26
			ci.draw_polyline(PackedVector2Array([Vector2(l, c.y), Vector2(l + u * 0.2, c.y - h), Vector2(rr, c.y - h), Vector2(rr, c.y + h), Vector2(l + u * 0.2, c.y + h), Vector2(l, c.y)]), ink, lw, true)
			var k := u * 0.09
			var x0 := c.x + u * 0.06
			ci.draw_line(Vector2(x0 - k, c.y - k), Vector2(x0 + k, c.y + k), ink, lw)
			ci.draw_line(Vector2(x0 - k, c.y + k), Vector2(x0 + k, c.y - k), ink, lw)
		"cage":
			var box := Rect2(r.position + Vector2(u * 0.12, u * 0.14), Vector2(u * 0.76, u * 0.72))
			_dashed_rect(ci, box, accent, lw * 0.6)
			_text(ci, font, "9", box.position + Vector2(u * 0.13, u * 0.15), maxi(int(u * 0.30), 14), ink)
		"selected":
			var box2 := r.grow(-u * 0.12)
			ci.draw_rect(box2, P.HILITE)
			ci.draw_rect(box2, P.VIOLET_DEEP, false, lw * 1.2)
			_text(ci, font, "5", box2.get_center(), int(u * 0.36), P.VIOLET)
		"peers":
			var cell := u * 0.28
			var o := c - Vector2(cell * 1.5, cell * 1.5)
			for i in 9:
				var rc := Rect2(o + Vector2(i % 3, i / 3) * cell, Vector2(cell, cell))
				var tint := P.HILITE if i == 4 else (P.VIOLET_TINT if (i % 3 == 1 or i / 3 == 1) else P.CELL)
				ci.draw_rect(rc, tint)
				ci.draw_rect(rc, P.INK_SOFT, false, 1.0)
		"same":
			var box3 := r.grow(-u * 0.14)
			ci.draw_rect(box3, P.CELL)
			ci.draw_rect(box3, P.INK_SOFT, false, 1.0)
			_text(ci, font, "5", box3.get_center(), int(u * 0.36), P.VIOLET)
			ci.draw_arc(box3.get_center(), u * 0.27, 0.0, TAU, 28, P.INK, lw * 0.8, true)
		"notes":
			var box4 := r.grow(-u * 0.12)
			ci.draw_rect(box4, P.CELL)
			ci.draw_rect(box4, P.INK_SOFT, false, 1.0)
			var s := box4.size.x / 3.0
			for d in [1, 4, 5, 9]:
				var cc := box4.position + Vector2(((d - 1) % 3 + 0.5) * s, ((d - 1) / 3 + 0.5) * s)
				_text(ci, font, str(d), cc, maxi(int(s * 0.9), 11), P.INK_SOFT)
		"wrong":
			var box5 := r.grow(-u * 0.12)
			ci.draw_rect(box5, P.RED_TINT)
			ci.draw_rect(box5, P.INK_SOFT, false, 1.0)
			_text(ci, font, "7", box5.get_center(), int(u * 0.36), P.RED)
			ci.draw_line(box5.position + Vector2(u * 0.08, box5.size.y - u * 0.08), box5.position + Vector2(box5.size.x - u * 0.08, u * 0.08), P.RED, lw)
		"hint":
			var cell2 := u * 0.30
			var o2 := c - Vector2(cell2 * 1.5, cell2 * 0.5)
			for i in 3:
				var rc2 := Rect2(o2 + Vector2(i * cell2, 0), Vector2(cell2, cell2))
				ci.draw_rect(rc2, P.HILITE_SOFT if i != 1 else P.HILITE)
				ci.draw_rect(rc2, P.INK_SOFT, false, 1.0)
			var mid := Rect2(o2 + Vector2(cell2, 0), Vector2(cell2, cell2))
			ci.draw_rect(mid.grow(1.0), P.VIOLET_DEEP, false, lw * 1.3)
			ci.draw_rect(mid.grow(lw * 1.9), P.VIOLET, false, lw * 0.7)
		"seal":
			ci.draw_circle(c, u * 0.46, P.VIOLET)
			ci.draw_arc(c, u * 0.40, 0.0, TAU, 40, P.ON_VIOLET, maxf(2.0, u * 0.03), true)
			var k2 := u * 0.18
			ci.draw_polyline(PackedVector2Array([c + Vector2(-k2 * 1.4, 0), c + Vector2(-k2 * 0.4, k2 * 1.0), c + Vector2(k2 * 1.5, -k2 * 1.1)]), P.ON_VIOLET, u * 0.09, true)
		"badge":
			# A milestone seal: a violet rosette with an ink outline and two ribbon tails.
			var bc := c + Vector2(0, -u * 0.12)
			var br := u * 0.30
			ci.draw_colored_polygon(PackedVector2Array([bc + Vector2(-br * 0.5, br * 0.7), bc + Vector2(-br * 0.95, u * 0.46), bc + Vector2(-br * 0.35, u * 0.40), bc + Vector2(0, br * 0.9)]), ink)
			ci.draw_colored_polygon(PackedVector2Array([bc + Vector2(br * 0.5, br * 0.7), bc + Vector2(br * 0.95, u * 0.46), bc + Vector2(br * 0.35, u * 0.40), bc + Vector2(0, br * 0.9)]), ink)
			ci.draw_circle(bc, br, accent)
			ci.draw_arc(bc, br, 0.0, TAU, 40, ink, lw, true)
			ci.draw_arc(bc, br * 0.72, 0.0, TAU, 40, ink, maxf(1.0, lw * 0.5), true)
			var k4 := u * 0.12
			ci.draw_polyline(PackedVector2Array([bc + Vector2(-k4 * 1.3, 0), bc + Vector2(-k4 * 0.3, k4 * 0.9), bc + Vector2(k4 * 1.4, -k4 * 1.0)]), ink, maxf(2.0, u * 0.08), true)
		"done":
			var k3 := u * 0.2
			ci.draw_polyline(PackedVector2Array([c + Vector2(-k3, 0), c + Vector2(-k3 * 0.3, k3 * 0.8), c + Vector2(k3, -k3 * 0.8)]), ink, lw * 1.2, true)
		"tab_cages":
			_dashed_rect(ci, r.grow(-u * 0.08), ink, 2.0)
			_text(ci, font, "9", c + Vector2(0, -u * 0.02), int(u * 0.62), ink)
		"tab_dots":
			ci.draw_arc(c - Vector2(u * 0.25, 0), u * 0.2, 0.0, TAU, 24, ink, 2.0, true)
			ci.draw_circle(c + Vector2(u * 0.25, 0), u * 0.22, ink, true, -1.0, true)
		"tab_ops":
			var q := u * 0.24
			var h2 := u * 0.15
			for at in [Vector2(-q, -q), Vector2(q, -q)]:
				ci.draw_line(c + at - Vector2(h2, 0), c + at + Vector2(h2, 0), ink, 2.2, true)
			ci.draw_line(c + Vector2(-q, -q - h2), c + Vector2(-q, -q + h2), ink, 2.2, true)
			var d2 := h2 * 0.8
			ci.draw_line(c + Vector2(-q - d2, q - d2), c + Vector2(-q + d2, q + d2), ink, 2.2, true)
			ci.draw_line(c + Vector2(-q - d2, q + d2), c + Vector2(-q + d2, q - d2), ink, 2.2, true)
			ci.draw_line(c + Vector2(q - h2, q), c + Vector2(q + h2, q), ink, 2.0, true)
			ci.draw_circle(c + Vector2(q, q - h2), 1.6, ink)
			ci.draw_circle(c + Vector2(q, q + h2), 1.6, ink)
		"white_dot":
			_mini_pair(ci, r, font, [4, 5], 1)
		"black_dot":
			_mini_pair(ci, r, font, [3, 6], 2)
		"given":
			var box6 := r.grow(-u * 0.12)
			ci.draw_rect(box6, P.PAPER_DEEP)
			ci.draw_rect(box6, P.INK_SOFT, false, 1.0)
			_text(ci, font, "8", box6.get_center(), int(u * 0.42), P.INK)
			ci.draw_colored_polygon(PackedVector2Array([box6.position, box6.position + Vector2(u * 0.18, 0), box6.position + Vector2(0, u * 0.18)]), P.INK)
		"op_cage":
			var box7 := Rect2(r.position + Vector2(u * 0.06, u * 0.14), Vector2(u * 0.88, u * 0.72))
			_dashed_rect(ci, box7, accent, lw * 0.6)
			_text(ci, font, "24×", box7.position + Vector2(u * 0.30, u * 0.18), maxi(int(u * 0.28), 14), ink)
		"step_dots":
			var half := Vector2(r.size.x / 2.0 - 6.0, r.size.y)
			_mini_pair(ci, Rect2(r.position, half), font, [4, 5], 1)
			_mini_pair(ci, Rect2(r.position + Vector2(half.x + 12.0, 0), half), font, [3, 6], 2)
		"step_gap":
			_mini_pair(ci, r, font, [2, 7], 0)
		"step_ops":
			_mini_op(ci, Rect2(r.position, Vector2(r.size.x * 0.46, r.size.y)), font, [8, 3], "24×")
			_mini_op(ci, Rect2(r.position + Vector2(r.size.x * 0.54, 0), Vector2(r.size.x * 0.46, r.size.y)), font, [2, 7], "5−")
		"step_box":
			_mini_grid(ci, r, font, [5, 3, 0, 0, 8, 1, 7, 0, 2], true)
		"step_cage":
			_mini_cage(ci, r, font)
		"step_tap":
			_mini_tap(ci, r, font)


static func _dashed_rect(ci: CanvasItem, box: Rect2, color: Color, w: float) -> void:
	var tl := box.position
	var tr := tl + Vector2(box.size.x, 0)
	var br := box.end
	var bl := tl + Vector2(0, box.size.y)
	for seg in [[tl, tr], [tr, br], [br, bl], [bl, tl]]:
		ci.draw_dashed_line(seg[0], seg[1], color, w, 4.0, true)


static func _mini_grid(ci: CanvasItem, r: Rect2, font: Font, digits: Array, emphasise: bool) -> void:
	var s := minf(r.size.x, r.size.y) * 0.92
	var cell := s / 3.0
	var o := r.get_center() - Vector2(s, s) / 2.0
	ci.draw_rect(Rect2(o, Vector2(s, s)), P.CELL)
	for i in 9:
		var rc := Rect2(o + Vector2(i % 3, i / 3) * cell, Vector2(cell, cell))
		ci.draw_rect(rc, P.INK_SOFT, false, 1.0)
		if int(digits[i]) > 0:
			_text(ci, font, str(digits[i]), rc.get_center(), int(cell * 0.6), P.VIOLET)
	ci.draw_rect(Rect2(o, Vector2(s, s)), P.INK, false, 2.5)


static func _mini_cage(ci: CanvasItem, r: Rect2, font: Font) -> void:
	var cell := minf(r.size.x / 3.0, r.size.y / 2.0) * 0.92
	var o := r.get_center() - Vector2(cell * 1.5, cell)
	var cells := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]
	var digs := [2, 3, 4]
	for i in 3:
		var rc := Rect2(o + cells[i] * cell, Vector2(cell, cell))
		ci.draw_rect(rc, P.CELL)
		ci.draw_rect(rc, P.INK_SOFT, false, 1.0)
		_text(ci, font, str(digs[i]), rc.get_center() + Vector2(2, 4), int(cell * 0.55), P.VIOLET)
	var ins := 3.0
	var p0 := o + Vector2(ins, ins)
	var pts := [p0, o + Vector2(cell * 2 - ins, ins), o + Vector2(cell * 2 - ins, cell * 2 - ins), o + Vector2(cell - ins, cell * 2 - ins), o + Vector2(cell - ins, cell - ins), o + Vector2(ins, cell - ins), p0]
	for i in 6:
		ci.draw_dashed_line(pts[i], pts[i + 1], P.VIOLET, 1.8, 4.0, true)
	_text(ci, font, "9", p0 + Vector2(8, 8), 16, P.INK)
	_text(ci, font, "= 2+3+4", o + Vector2(cell * 2.9, cell * 0.5), 18, P.INK)


static func _mini_tap(ci: CanvasItem, r: Rect2, font: Font) -> void:
	var cell := minf(r.size.y * 0.8, r.size.x / 3.0)
	var o := Vector2(r.position.x + 4, r.get_center().y - cell / 2.0)
	var rc := Rect2(o, Vector2(cell, cell))
	ci.draw_rect(rc, P.HILITE)
	ci.draw_rect(rc, P.VIOLET_DEEP, false, 3.0)
	_text(ci, font, "?", rc.get_center(), int(cell * 0.55), P.INK_SOFT)
	var ar := o + Vector2(cell + 10, cell / 2.0)
	ci.draw_line(ar, ar + Vector2(18, 0), P.INK, 2.5)
	ci.draw_colored_polygon(PackedVector2Array([ar + Vector2(24, 0), ar + Vector2(15, -6), ar + Vector2(15, 6)]), P.INK)
	var key := Rect2(ar + Vector2(30, -cell / 2.0), Vector2(cell, cell))
	ci.draw_rect(key, P.CELL)
	ci.draw_rect(key, P.INK_SOFT, false, 2.0)
	_text(ci, font, "6", key.get_center(), int(cell * 0.6), P.INK)


## Two squares side by side with a white dot (1), a black dot (2) or none (0) between them.
static func _mini_pair(ci: CanvasItem, r: Rect2, font: Font, digits: Array, dot: int) -> void:
	var cell := minf(r.size.x / 2.0, r.size.y) * 0.92
	var o := r.get_center() - Vector2(cell, cell / 2.0)
	for i in 2:
		var rc := Rect2(o + Vector2(i * cell, 0), Vector2(cell, cell))
		ci.draw_rect(rc, P.CELL)
		ci.draw_rect(rc, P.INK_SOFT, false, 1.5)
		_text(ci, font, str(digits[i]), rc.get_center(), int(cell * 0.55), P.VIOLET)
	if dot == 0:
		return
	var at := r.get_center()
	ci.draw_circle(at, cell * 0.17, P.CELL, true, -1.0, true)
	if dot == 2:
		ci.draw_circle(at, cell * 0.15, P.INK, true, -1.0, true)
	else:
		ci.draw_arc(at, cell * 0.14, 0.0, TAU, 24, P.INK, 2.0, true)


static func _mini_op(ci: CanvasItem, r: Rect2, font: Font, digits: Array, corner: String) -> void:
	var cell := minf(r.size.x / 2.0, r.size.y) * 0.94
	var o := r.get_center() - Vector2(cell, cell / 2.0)
	for i in 2:
		var rc := Rect2(o + Vector2(i * cell, 0), Vector2(cell, cell))
		ci.draw_rect(rc, P.CELL)
		ci.draw_rect(rc, P.INK_SOFT, false, 1.0)
		_text(ci, font, str(digits[i]), rc.get_center() + Vector2(3, 7), int(cell * 0.5), P.VIOLET)
	_dashed_rect(ci, Rect2(o, Vector2(cell * 2.0, cell)).grow(-3.0), P.VIOLET, 1.8)
	var w := font.get_string_size(corner, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	ci.draw_string(font, o + Vector2(6, 18), corner, HORIZONTAL_ALIGNMENT_LEFT, w + 2.0, 16, P.INK)
