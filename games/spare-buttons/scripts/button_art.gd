extends RefCounted
## Draws the seven buttons. Each kind has its own outline and its own holes, so that the kinds can
## be told apart without color.

const Palette = preload("res://scripts/palette.gd")

const ROUND := 0
const SQUARE := 1
const FLOWER := 2
const HEXAGON := 3
const TOGGLE := 4
const TRIANGLE := 5
const HEART := 6


## The outline of a kind around the origin, fitting a circle of radius `r`.
static func outline(kind: int, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match kind:
		ROUND:
			for i in 32:
				pts.append(Vector2.from_angle(TAU * i / 32.0) * r)
		SQUARE:
			var h := r * 0.86
			var c := r * 0.28
			for corner in [[Vector2(h - c, -h + c), -PI / 2.0], [Vector2(h - c, h - c), 0.0], [Vector2(-h + c, h - c), PI / 2.0], [Vector2(-h + c, -h + c), PI]]:
				for i in 5:
					pts.append(corner[0] + Vector2.from_angle(corner[1] + PI / 2.0 * i / 4.0) * c)
		FLOWER:
			for i in 60:
				var a := TAU * i / 60.0
				pts.append(Vector2.from_angle(a) * r * (0.84 + 0.17 * cos(6.0 * a)))
		HEXAGON:
			for i in 6:
				pts.append(Vector2.from_angle(TAU * i / 6.0) * r * 1.02)
		TOGGLE:
			var half := r * 0.58
			var reach := r * 1.05 - half
			for i in 13:
				pts.append(Vector2(reach, 0) + Vector2.from_angle(-PI / 2.0 + PI * i / 12.0) * half)
			for i in 13:
				pts.append(Vector2(-reach, 0) + Vector2.from_angle(PI / 2.0 + PI * i / 12.0) * half)
		TRIANGLE:
			var tip := [Vector2(0, -r * 0.95), Vector2(r * 0.98, r * 0.72), Vector2(-r * 0.98, r * 0.72)]
			for i in 3:
				var v: Vector2 = tip[i]
				var before: Vector2 = tip[(i + 2) % 3]
				var after: Vector2 = tip[(i + 1) % 3]
				var a := v.lerp(before, 0.14)
				var b := v.lerp(after, 0.14)
				for k in 5:
					var t := k / 4.0
					pts.append(a.lerp(v, t).lerp(v.lerp(b, t), t))
		HEART:
			for i in 40:
				var t := TAU * i / 40.0
				var x := 16.0 * pow(sin(t), 3.0)
				var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
				pts.append(Vector2(x, y + 1.5) * r / 16.5)
	return pts


## Where the thread goes through, as offsets from the middle.
static func holes(kind: int, r: float) -> Array:
	var d := r * 0.22
	match kind:
		ROUND, SQUARE:
			return [Vector2(-d, -d), Vector2(d, -d), Vector2(-d, d), Vector2(d, d)]
		HEXAGON, TRIANGLE:
			var low := r * 0.08 if kind == TRIANGLE else 0.0
			return [Vector2(0, -d * 1.15 + low), Vector2(d, d * 0.65 + low), Vector2(-d, d * 0.65 + low)]
		_:
			return [Vector2(-d, 0), Vector2(d, 0)]


static func draw(on: CanvasItem, kind: int, at: Vector2, r: float, alpha: float = 1.0) -> void:
	var fill: Color = Palette.BUTTONS[kind]
	var edge := fill.darkened(0.45)
	var pts := outline(kind, r)
	var shadow := Color(0, 0, 0, 0.22 * alpha)
	on.draw_colored_polygon(_moved(pts, at + Vector2(r * 0.07, r * 0.14)), shadow)
	on.draw_colored_polygon(_moved(pts, at), Color(fill, alpha))
	var closed := _moved(pts, at)
	closed.append(closed[0])
	on.draw_polyline(closed, Color(edge, alpha), maxf(1.0, r * 0.09), true)
	# The raised rim: a smaller copy of the outline.
	var rim := _moved(outline(kind, r * 0.68), at + (Vector2(0, r * 0.03) if kind == TRIANGLE or kind == HEART else Vector2.ZERO))
	rim.append(rim[0])
	on.draw_polyline(rim, Color(fill.lightened(0.35), 0.85 * alpha), maxf(1.0, r * 0.09), true)
	var spots := holes(kind, r)
	for h in spots:
		on.draw_circle(at + h, maxf(1.2, r * 0.115), Color(edge.darkened(0.3), alpha), true, -1.0, true)
	var thread := Color(Palette.CHALK, 0.95 * alpha)
	var width := maxf(1.0, r * 0.085)
	if spots.size() == 4:
		on.draw_line(at + spots[0], at + spots[3], thread, width, true)
		on.draw_line(at + spots[1], at + spots[2], thread, width, true)
	elif spots.size() == 3:
		for i in 3:
			on.draw_line(at + spots[i], at + spots[(i + 1) % 3], thread, width, true)
	else:
		on.draw_line(at + spots[0], at + spots[1], thread, width, true)


static func _moved(pts: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + by)
	return out
