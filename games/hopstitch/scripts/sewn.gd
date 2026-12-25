extends RefCounted
## Paints sewing buttons and running-stitch thread. Shared by the star, the tape, the name
## tags, the help sheet and the icon. Every side has its own outline and its own holes, so
## nothing depends on colour.

const Palette = preload("res://scripts/palette.gd")


## The outline of a kind of button, around the origin, radius 1.
static func outline(kind: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match kind:
		1:  # hexagon
			for i in 6:
				_corner(pts, i, 6, PI / 6.0, 0.12)
		2:  # scalloped edge
			for i in 48:
				var a := TAU * i / 48.0
				pts.append(Vector2.from_angle(a) * (0.93 + 0.085 * cos(a * 8.0)))
		3:  # rounded square
			for i in 4:
				_corner(pts, i, 4, PI / 4.0, 0.42)
		4:  # five petals
			for i in 60:
				var a := TAU * i / 60.0 - PI / 2.0
				pts.append(Vector2.from_angle(a) * (0.86 + 0.15 * cos((a + PI / 2.0) * 5.0)))
		5:  # rounded triangle
			for i in 3:
				_corner(pts, i, 3, -PI / 2.0, 0.75, 1.2)
			for i in pts.size():
				pts[i].y += 0.1
		_:
			for i in 72:
				pts.append(Vector2.from_angle(TAU * i / 72.0))
	return pts


static func _corner(pts: PackedVector2Array, i: int, n: int, turn: float, round_by: float, reach: float = 1.0) -> void:
	var here := Vector2.from_angle(turn + TAU * i / n) * reach
	var a := here.lerp(Vector2.from_angle(turn + TAU * (i - 1) / n) * reach, round_by / 2.0)
	var b := here.lerp(Vector2.from_angle(turn + TAU * (i + 1) / n) * reach, round_by / 2.0)
	for s in 7:
		var t := s / 6.0
		pts.append(a.lerp(here, t).lerp(here.lerp(b, t), t))


## Thread holes of each kind, radius 1.
const HOLES := [
	[Vector2(-0.3, -0.3), Vector2(0.3, -0.3), Vector2(-0.3, 0.3), Vector2(0.3, 0.3)],
	[Vector2(-0.32, 0), Vector2(0.32, 0)],
	[Vector2(0, 0)],
	[Vector2(0, -0.34), Vector2(0, 0.34)],
	[Vector2(0, -0.34), Vector2(0.31, 0.2), Vector2(-0.31, 0.2)],
	[],
]


static func button(ci: CanvasItem, at: Vector2, r: float, kind: int, alpha: float = 1.0, lift: float = 0.0) -> void:
	var face: Color = Palette.FACE[kind]
	var dark: Color = Palette.THREAD[kind]
	var shape := outline(kind)
	var put := func(k: float, off: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in shape:
			out.append(at + off + p * r * k)
		return out
	ci.draw_colored_polygon(put.call(1.0, Vector2(0, r * (0.16 + lift * 0.5))), Color(0.06, 0.01, 0.08, 0.5 * alpha))
	ci.draw_colored_polygon(put.call(1.0, Vector2.ZERO), Color(face.darkened(0.2), alpha))
	ci.draw_colored_polygon(put.call(0.9, Vector2(0, -r * 0.05)), Color(face, alpha))
	var rim: PackedVector2Array = put.call(0.68, Vector2.ZERO)
	rim.append(rim[0])
	ci.draw_polyline(rim, Color(dark, 0.4 * alpha), maxf(1.0, r * 0.07), true)
	var ink := Color(dark, alpha)
	var w := maxf(1.6, r * 0.17)
	var hs: Array = HOLES[kind]
	match kind:
		0:
			ci.draw_line(at + hs[0] * r, at + hs[3] * r, ink, w, true)
			ci.draw_line(at + hs[1] * r, at + hs[2] * r, ink, w, true)
		1, 3:
			ci.draw_line(at + hs[0] * r, at + hs[1] * r, ink, w, true)
		2:
			ci.draw_circle(at, r * 0.3, ink, true, -1.0, true)
		4:
			for h in hs:
				ci.draw_circle(at + h * r, maxf(1.5, r * 0.15), ink, true, -1.0, true)
		5:
			ci.draw_arc(at + Vector2(0, r * 0.08), r * 0.27, 0, TAU, 24, ink, w, true)
	if kind in [0, 1, 3]:
		for h in hs:
			ci.draw_circle(at + h * r, maxf(1.3, r * 0.13), ink, true, -1.0, true)


## Running stitch along a path: short dashes with a dark edge, so it shows on felt and buttons.
static func thread(ci: CanvasItem, pts: PackedVector2Array, colour: Color, w: float, edge: Color) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var n := maxi(2, roundi(a.distance_to(b) / (w * 3.2)))
		for pass_no in 2:
			for k in n:
				var from := a.lerp(b, (k + 0.14) / n)
				var to := a.lerp(b, (k + 0.86) / n)
				ci.draw_line(from, to, edge if pass_no == 0 else colour, w + 2.5 if pass_no == 0 else w, true)


static func badge(ci: CanvasItem, at: Vector2, text: String, fill: Color, ink: Color, r: float, font: Font, px: int = 14) -> void:
	ci.draw_circle(at, r + 1.2, ink, true, -1.0, true)
	ci.draw_circle(at, r, fill, true, -1.0, true)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	ci.draw_string(font, at + Vector2(-w / 2.0, (font.get_ascent(px) - font.get_descent(px)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
