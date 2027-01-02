extends RefCounted
## The signs on the buttons and in the key, drawn by this file alone. Each fits a circle of radius r.

const Palette = preload("res://scripts/palette.gd")


static func draw(on: CanvasItem, sign_name: String, at: Vector2, r: float, ink: Color) -> void:
	var w := maxf(r * 0.17, 2.0)
	match sign_name:
		"undo":
			on.draw_arc(at + Vector2(0, r * 0.12), r * 0.66, -PI * 0.86, PI * 0.5, 28, ink, w, true)
			var tip := at + Vector2(0, r * 0.12) + Vector2.from_angle(-PI * 0.86) * r * 0.66
			on.draw_colored_polygon(PackedVector2Array([tip + Vector2(-r * 0.36, -r * 0.18), tip + Vector2(r * 0.34, -r * 0.16), tip + Vector2(-r * 0.10, r * 0.46)]), ink)
		"erase":
			var turn := Transform2D(-PI / 5.0, at + Vector2(0, -r * 0.08))
			on.draw_colored_polygon(turn * PackedVector2Array([Vector2(-r * 0.82, -r * 0.36), Vector2(-r * 0.12, -r * 0.36), Vector2(-r * 0.12, r * 0.36), Vector2(-r * 0.82, r * 0.36)]), ink)
			on.draw_polyline(turn * PackedVector2Array([Vector2(-r * 0.12, -r * 0.36), Vector2(r * 0.76, -r * 0.36), Vector2(r * 0.76, r * 0.36), Vector2(-r * 0.12, r * 0.36)]), ink, w, true)
			on.draw_line(at + Vector2(-r * 0.2, r * 0.84), at + Vector2(r * 0.84, r * 0.84), ink, w, true)
		"notes":
			var lean := Transform2D(PI / 4.0, at)
			on.draw_colored_polygon(lean * PackedVector2Array([Vector2(-r * 0.2, -r * 0.62), Vector2(r * 0.2, -r * 0.62), Vector2(r * 0.2, r * 0.5), Vector2(0, r * 0.95), Vector2(-r * 0.2, r * 0.5)]), ink)
			on.draw_colored_polygon(lean * PackedVector2Array([Vector2(-r * 0.2, -r * 0.95), Vector2(r * 0.2, -r * 0.95), Vector2(r * 0.2, -r * 0.74), Vector2(-r * 0.2, -r * 0.74)]), ink)
		"hint":
			on.draw_arc(at + Vector2(0, -r * 0.2), r * 0.56, PI * 0.72, PI * 2.28, 28, ink, w, true)
			for side in [-1.0, 1.0]:
				on.draw_line(at + Vector2(side * r * 0.36, r * 0.24), at + Vector2(side * r * 0.24, r * 0.5), ink, w, true)
			for k in 2:
				on.draw_line(at + Vector2(-r * 0.24, r * (0.58 + k * 0.28)), at + Vector2(r * 0.24, r * (0.58 + k * 0.28)), ink, w, true)
		"drawers":
			for k in 3:
				var y := at.y - r * 0.8 + k * r * 0.56
				on.draw_rect(Rect2(at.x - r * 0.8, y, r * 1.6, r * 0.46), ink, false, w)
				on.draw_line(Vector2(at.x - r * 0.16, y + r * 0.23), Vector2(at.x + r * 0.16, y + r * 0.23), ink, w, true)
		"close":
			for d in [Vector2(1, 1), Vector2(1, -1)]:
				on.draw_line(at - d * r * 0.5, at + d * r * 0.5, ink, w * 1.2, true)
		"tick":
			on.draw_polyline(PackedVector2Array([at + Vector2(-r * 0.6, 0), at + Vector2(-r * 0.15, r * 0.45), at + Vector2(r * 0.65, -r * 0.5)]), ink, w * 1.4, true)
		"help":
			on.draw_arc(at + Vector2(0, -r * 0.34), r * 0.36, -PI, PI * 0.42, 20, ink, w * 1.2, true)
			on.draw_line(at + Vector2(r * 0.1, r * 0.01), at + Vector2(0, r * 0.34), ink, w * 1.2, true)
			on.draw_circle(at + Vector2(0, r * 0.7), w * 0.8, ink, true, -1.0, true)


## A given digit's round boxwood inlay, without its digit.
static func inlay(on: CanvasItem, at: Vector2, r: float) -> void:
	on.draw_circle(at + Vector2(0, r * 0.07), r * 1.03, Color(Palette.WALNUT, 0.35), true, -1.0, true)
	on.draw_circle(at, r, Palette.BOXWOOD, true, -1.0, true)
	on.draw_arc(at, r, 0, TAU, 48, Palette.BOXWOOD_EDGE, maxf(r * 0.1, 1.5), true)


## The red zigzag under a digit that breaks a rule.
static func crack(on: CanvasItem, from: Vector2, width: float) -> void:
	var points := PackedVector2Array()
	for k in 7:
		points.append(from + Vector2(width * k / 6.0, 0.0 if k % 2 == 0 else width * 0.13))
	on.draw_polyline(points, Palette.PAPER, maxf(width * 0.17, 5.0), true)
	on.draw_polyline(points, Palette.RED, maxf(width * 0.09, 2.8), true)


static func dashes(on: CanvasItem, rect: Rect2, color: Color, width: float) -> void:
	var c := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for k in 4:
		on.draw_dashed_line(c[k], c[(k + 1) % 4], color, width, rect.size.x / 7.0, true, true)
