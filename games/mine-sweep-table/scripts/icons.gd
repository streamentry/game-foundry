extends RefCounted
## Original vector icons for Mine Sweep Table, drawn with canvas primitives so they stay crisp
## at every size and carry no copied artwork. Call `Icons.draw(self, kind, rect, ink, accent)` from
## a CanvasItem's _draw. Kinds: burr (a mine), pennant (a flag), trowel (reveal mode), undo,
## bulb (hint), clock, stamp, cross, flower (a mine cleared on a won board).


static func draw(ci: CanvasItem, kind: String, rect: Rect2, ink: Color, accent: Color) -> void:
	match kind:
		"burr":
			_burr(ci, rect, ink, accent)
		"flower":
			_flower(ci, rect, ink, accent)
		"pennant":
			_pennant(ci, rect, ink, accent)
		"trowel":
			_trowel(ci, rect, ink, accent)
		"undo":
			_undo(ci, rect, ink)
		"bulb":
			_bulb(ci, rect, ink, accent)
		"clock":
			_clock(ci, rect, ink)
		"stamp":
			_stamp(ci, rect, accent)
		"cross":
			_cross(ci, rect, accent)


static func _p(rect: Rect2, x: float, y: float) -> Vector2:
	return rect.position + Vector2(rect.size.x * x, rect.size.y * y)


static func _unit(rect: Rect2) -> float:
	return minf(rect.size.x, rect.size.y)


## A burr: a twelve-point star with a bright core. Reads as "mine" by shape alone.
static func _burr(ci: CanvasItem, rect: Rect2, ink: Color, accent: Color) -> void:
	var c := rect.get_center()
	var r := _unit(rect) * 0.5
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 24.0 - PI / 2.0
		var rad := r if k % 2 == 0 else r * 0.64
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	ci.draw_colored_polygon(pts, ink)
	ci.draw_circle(c, r * 0.46, ink)
	ci.draw_circle(c, r * 0.30, accent)
	ci.draw_circle(c + Vector2(-r * 0.10, -r * 0.10), r * 0.09, Color(1, 1, 1, 0.85))


## A paper flower: five rounded accent petals with an ink outline and an ink centre. The outline
## keeps the shape legible in greyscale. Drawn where a mine was on a swept board.
static func _flower(ci: CanvasItem, rect: Rect2, ink: Color, accent: Color) -> void:
	var u := _unit(rect)
	var c := rect.get_center()
	var reach := u * 0.25
	var pr := u * 0.20
	var w := maxf(1.5, u * 0.045)
	for k in 5:
		var a := TAU * k / 5.0 - PI / 2.0
		ci.draw_circle(c + Vector2(cos(a), sin(a)) * reach, pr, accent)
	for k in 5:
		var a := TAU * k / 5.0 - PI / 2.0
		ci.draw_arc(c + Vector2(cos(a), sin(a)) * reach, pr, 0.0, TAU, 20, ink, w, true)
	ci.draw_circle(c, u * 0.12, ink)


## A swallow-tail pennant on a pole with a foot.
static func _pennant(ci: CanvasItem, rect: Rect2, ink: Color, accent: Color) -> void:
	var u := _unit(rect)
	var banner := PackedVector2Array([_p(rect, 0.30, 0.12), _p(rect, 0.86, 0.12), _p(rect, 0.68, 0.31),
		_p(rect, 0.86, 0.50), _p(rect, 0.30, 0.50)])
	ci.draw_colored_polygon(banner, accent)
	ci.draw_polyline(PackedVector2Array([banner[0], banner[1], banner[2], banner[3], banner[4], banner[0]]), ink, maxf(1.5, u * 0.05), true)
	ci.draw_line(_p(rect, 0.30, 0.08), _p(rect, 0.30, 0.88), ink, maxf(2.0, u * 0.09), true)
	ci.draw_rect(Rect2(_p(rect, 0.14, 0.84), Vector2(rect.size.x * 0.44, rect.size.y * 0.09)), ink)
	ci.draw_circle(_p(rect, 0.30, 0.08), maxf(2.0, u * 0.06), ink)


## A trowel: diamond blade and a handle. Reveal mode.
static func _trowel(ci: CanvasItem, rect: Rect2, ink: Color, accent: Color) -> void:
	var u := _unit(rect)
	var blade := PackedVector2Array([_p(rect, 0.12, 0.88), _p(rect, 0.26, 0.42), _p(rect, 0.44, 0.36), _p(rect, 0.62, 0.74)])
	ci.draw_colored_polygon(blade, accent)
	ci.draw_polyline(PackedVector2Array([blade[0], blade[1], blade[2], blade[3], blade[0]]), ink, maxf(1.5, u * 0.05), true)
	ci.draw_line(_p(rect, 0.50, 0.50), _p(rect, 0.88, 0.14), ink, maxf(2.5, u * 0.11), true)
	ci.draw_circle(_p(rect, 0.88, 0.14), maxf(2.0, u * 0.08), ink)


static func _undo(ci: CanvasItem, rect: Rect2, ink: Color) -> void:
	var u := _unit(rect)
	var c := _p(rect, 0.52, 0.58)
	var r := u * 0.30
	var w := maxf(2.5, u * 0.10)
	ci.draw_arc(c, r, PI, TAU + 0.5, 24, ink, w, true)
	var tip := c + Vector2(-r, 0)
	var head := PackedVector2Array([tip + Vector2(0, u * 0.22), tip + Vector2(-u * 0.17, -u * 0.02), tip + Vector2(u * 0.17, -u * 0.02)])
	ci.draw_colored_polygon(head, ink)


static func _bulb(ci: CanvasItem, rect: Rect2, ink: Color, accent: Color) -> void:
	var u := _unit(rect)
	var c := _p(rect, 0.5, 0.40)
	ci.draw_circle(c, u * 0.27, accent)
	ci.draw_arc(c, u * 0.27, 0, TAU, 28, ink, maxf(1.8, u * 0.07), true)
	ci.draw_rect(Rect2(_p(rect, 0.36, 0.70), Vector2(rect.size.x * 0.28, rect.size.y * 0.08)), ink)
	ci.draw_rect(Rect2(_p(rect, 0.41, 0.82), Vector2(rect.size.x * 0.18, rect.size.y * 0.07)), ink)
	for a in [-0.9, 0.0, 0.9]:
		var dir := Vector2(sin(a), -cos(a))
		ci.draw_line(c + dir * u * 0.38, c + dir * u * 0.50, ink, maxf(1.5, u * 0.06), true)


static func _clock(ci: CanvasItem, rect: Rect2, ink: Color) -> void:
	var u := _unit(rect)
	var c := rect.get_center()
	ci.draw_arc(c, u * 0.40, 0, TAU, 32, ink, maxf(2.0, u * 0.08), true)
	ci.draw_line(c, c + Vector2(0, -u * 0.26), ink, maxf(2.0, u * 0.08), true)
	ci.draw_line(c, c + Vector2(u * 0.18, u * 0.08), ink, maxf(2.0, u * 0.08), true)


## The "swept" stamp: a double ring with a check.
static func _stamp(ci: CanvasItem, rect: Rect2, accent: Color) -> void:
	var u := _unit(rect)
	var c := rect.get_center()
	ci.draw_arc(c, u * 0.46, 0, TAU, 48, accent, maxf(4.0, u * 0.045), true)
	ci.draw_arc(c, u * 0.38, 0, TAU, 48, accent, maxf(2.0, u * 0.02), true)
	ci.draw_polyline(PackedVector2Array([c + Vector2(-u * 0.20, u * 0.02), c + Vector2(-u * 0.05, u * 0.17), c + Vector2(u * 0.23, -u * 0.15)]),
		accent, maxf(6.0, u * 0.08), true)


static func _cross(ci: CanvasItem, rect: Rect2, col: Color) -> void:
	var u := _unit(rect)
	var w := maxf(2.5, u * 0.09)
	ci.draw_line(_p(rect, 0.10, 0.10), _p(rect, 0.90, 0.90), col, w, true)
	ci.draw_line(_p(rect, 0.90, 0.10), _p(rect, 0.10, 0.90), col, w, true)
