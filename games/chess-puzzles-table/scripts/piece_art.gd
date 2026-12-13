extends RefCounted
## The chess pieces, drawn in code from simple vector shapes on a 100 x 100 grid. The set is
## original to this game: bold silhouettes with a flat base, readable at 44 px. White pieces
## are cream with a dark outline, black pieces are near-black with a light outline, so the
## two sides differ by fill and not by hue alone.

const R = preload("res://scripts/rules.gd")

const WHITE_FILL := Color("#FBF4E2")
const WHITE_LINE := Color("#1B232C")
const BLACK_FILL := Color("#1B232C")
const BLACK_LINE := Color("#EDE6D3")

const _BASE := [Vector2(20, 91), Vector2(80, 91), Vector2(80, 83), Vector2(20, 83)]
const _SHAPES := {
	R.PAWN: [
		[Vector2(41, 46), Vector2(59, 46), Vector2(63, 58), Vector2(70, 82), Vector2(30, 82), Vector2(37, 58)],
	],
	R.ROOK: [
		[Vector2(25, 16), Vector2(38, 16), Vector2(38, 25), Vector2(44, 25), Vector2(44, 16), Vector2(56, 16),
			Vector2(56, 25), Vector2(62, 25), Vector2(62, 16), Vector2(75, 16), Vector2(75, 38), Vector2(67, 45),
			Vector2(69, 72), Vector2(76, 83), Vector2(24, 83), Vector2(31, 72), Vector2(33, 45), Vector2(25, 38)],
	],
	R.KNIGHT: [
		[Vector2(27, 83), Vector2(30, 70), Vector2(39, 57), Vector2(37, 49), Vector2(27, 52), Vector2(15, 47),
			Vector2(14, 39), Vector2(27, 26), Vector2(31, 14), Vector2(40, 21), Vector2(48, 13), Vector2(53, 23),
			Vector2(64, 30), Vector2(73, 46), Vector2(77, 66), Vector2(74, 83)],
	],
	R.BISHOP: [
		[Vector2(50, 20), Vector2(61, 31), Vector2(64, 44), Vector2(59, 55), Vector2(62, 62), Vector2(38, 62),
			Vector2(41, 55), Vector2(36, 44), Vector2(39, 31)],
		[Vector2(34, 62), Vector2(66, 62), Vector2(68, 69), Vector2(32, 69)],
		[Vector2(40, 69), Vector2(60, 69), Vector2(69, 83), Vector2(31, 83)],
	],
	R.QUEEN: [
		[Vector2(28, 83), Vector2(31, 66), Vector2(22, 32), Vector2(31, 52), Vector2(36, 24), Vector2(44, 50),
			Vector2(50, 18), Vector2(56, 50), Vector2(64, 24), Vector2(69, 52), Vector2(78, 32), Vector2(69, 66),
			Vector2(72, 83)],
	],
	R.KING: [
		[Vector2(28, 83), Vector2(31, 66), Vector2(25, 54), Vector2(29, 44), Vector2(39, 38), Vector2(61, 38),
			Vector2(71, 44), Vector2(75, 54), Vector2(69, 66), Vector2(72, 83)],
		[Vector2(45, 6), Vector2(55, 6), Vector2(55, 13), Vector2(62, 13), Vector2(62, 22), Vector2(55, 22),
			Vector2(55, 39), Vector2(45, 39), Vector2(45, 22), Vector2(38, 22), Vector2(38, 13), Vector2(45, 13)],
	],
}


static func _scaled(pts: Array, origin: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(origin + (p as Vector2) * s)
	return out


static func _poly(ci: CanvasItem, pts: Array, origin: Vector2, s: float, fill: Color, line: Color, width: float) -> void:
	var poly := _scaled(pts, origin, s)
	ci.draw_colored_polygon(poly, fill)
	var closed := poly.duplicate()
	closed.append(poly[0])
	ci.draw_polyline(closed, line, width, true)


static func _dot(ci: CanvasItem, c: Vector2, r: float, origin: Vector2, s: float, fill: Color, line: Color, width: float) -> void:
	ci.draw_circle(origin + c * s, r * s, fill)
	ci.draw_arc(origin + c * s, r * s, 0.0, TAU, 20, line, width, true)


## Draws a piece of `kind` (1..6) filling `rect` (use a square).
static func draw(ci: CanvasItem, kind: int, white: bool, rect: Rect2, alpha: float = 1.0) -> void:
	var s := rect.size.x / 100.0
	var o := rect.position
	var fill := WHITE_FILL if white else BLACK_FILL
	var line := WHITE_LINE if white else BLACK_LINE
	fill.a = alpha
	line.a = alpha
	var w := maxf(1.6, rect.size.x * 0.036)
	_poly(ci, _BASE, o, s, fill, line, w)
	if kind == R.PAWN:
		_poly(ci, _SHAPES[R.PAWN][0], o, s, fill, line, w)
		_dot(ci, Vector2(50, 33), 13.0, o, s, fill, line, w)
		return
	for shape in _SHAPES.get(kind, []):
		_poly(ci, shape, o, s, fill, line, w)
	match kind:
		R.KNIGHT:
			_dot(ci, Vector2(43, 33), 3.2, o, s, line, line, w * 0.5)
			ci.draw_line(o + Vector2(19, 41) * s, o + Vector2(23, 44) * s, line, w * 1.2, true)
			ci.draw_polyline(_scaled([Vector2(52, 25), Vector2(62, 40), Vector2(66, 60)], o, s), line, w * 0.9, true)
		R.BISHOP:
			_dot(ci, Vector2(50, 14), 5.0, o, s, fill, line, w)
			ci.draw_line(o + Vector2(46, 32) * s, o + Vector2(57, 45) * s, line, w * 1.6, true)
		R.ROOK:
			ci.draw_line(o + Vector2(33, 45) * s, o + Vector2(67, 45) * s, line, w * 0.9, true)
		R.QUEEN:
			for tip in [Vector2(22, 29), Vector2(36, 21), Vector2(50, 15), Vector2(64, 21), Vector2(78, 29)]:
				_dot(ci, tip, 4.2, o, s, fill, line, w)
		R.KING:
			ci.draw_line(o + Vector2(31, 60) * s, o + Vector2(69, 60) * s, line, w * 0.9, true)


## A king tipped on its side, the mate marker. `lean` is +1 to fall to the right, -1 to the left.
static func draw_tipped(ci: CanvasItem, white: bool, rect: Rect2, lean: int = 1) -> void:
	var small := Rect2(-rect.size * 0.42, rect.size * 0.84)
	ci.draw_set_transform(rect.get_center() + Vector2(0, rect.size.y * 0.06), deg_to_rad(82.0 * lean), Vector2.ONE)
	draw(ci, R.KING, white, small)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
