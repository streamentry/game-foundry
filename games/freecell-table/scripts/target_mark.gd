extends Control
## A destination mark: a dashed rounded outline inside a target rect, with a small solid
## notch pointing down at its top edge. It is a shape, so it never relies on colour alone.
## The host places and hides a small pool of these; they never take taps.

const DASH := 6.0
const GAP := 4.0
const INSET := 3.0
const RADIUS := 6.0
const WIDTH := 2.0

var color := Color("#7FB3BC")


func _draw() -> void:
	var box := Rect2(Vector2.ONE * INSET, size - Vector2.ONE * INSET * 2.0)
	_dashed_rounded(box, RADIUS)
	var cx := size.x * 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 5.0, 1.0), Vector2(cx + 5.0, 1.0), Vector2(cx, 8.0)]), color)


func _dashed_rounded(r: Rect2, rad: float) -> void:
	var pts := _outline(r, rad)
	var on := true
	var left := DASH
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var seg: Vector2 = pts[i + 1] - a
		var total := seg.length()
		if total <= 0.0:
			continue
		var t := 0.0
		while t < total:
			var step := minf(left, total - t)
			if on:
				draw_line(a + seg * (t / total), a + seg * ((t + step) / total), color, WIDTH, true)
			t += step
			left -= step
			if left <= 0.0001:
				on = not on
				left = DASH if on else GAP


## Closed polyline around a rounded rectangle, clockwise from the top-left corner's end.
func _outline(r: Rect2, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var steps := 6
	var corners := [
		[Vector2(r.end.x - rad, r.position.y + rad), -PI * 0.5],
		[Vector2(r.end.x - rad, r.end.y - rad), 0.0],
		[Vector2(r.position.x + rad, r.end.y - rad), PI * 0.5],
		[Vector2(r.position.x + rad, r.position.y + rad), PI],
	]
	for corner in corners:
		var center: Vector2 = corner[0]
		var start: float = corner[1]
		for k in steps:
			var a := start + (PI * 0.5) * float(k) / float(steps)
			pts.append(center + Vector2(cos(a), sin(a)) * rad)
	pts.append(pts[0])
	return pts
