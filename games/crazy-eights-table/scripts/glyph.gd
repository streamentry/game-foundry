extends Control
## Drawn icons: the four suits (C D H S) and a score star. Vector shapes, so they never
## depend on a font having the suit symbols and they scale with the control. Purely
## visual and mouse-transparent; the accessible name says what it shows.

const SUIT_WORD := {"C": "clubs", "D": "diamonds", "H": "hearts", "S": "spades"}

var kind := "S"
var tint := Color("#1F1630")


func setup(k: String, t: Color) -> void:
	kind = k
	tint = t
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	accessibility_name = "Star" if k == "star" else SUIT_WORD.get(k, k)
	queue_redraw()


static func heart_points(flip: bool = false) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 48:
		var t := TAU * i / 48.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		# screen y runs -12 (lobes) to 17 (tip): map into 0..1
		var nx := (x + 16.0) / 32.0
		var ny := (y + 12.0) / 29.0
		pts.append(Vector2(nx, (1.0 - ny) if flip else ny))
	return pts


func _fit(pts: PackedVector2Array, box: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(box.position + Vector2(p.x * box.size.x, p.y * box.size.y))
	return out


func _draw() -> void:
	var side := minf(size.x, size.y)
	var o := (size - Vector2(side, side)) / 2.0
	var box := Rect2(o, Vector2(side, side))
	match kind:
		"H":
			draw_colored_polygon(_fit(heart_points(), Rect2(o + Vector2(0, side * 0.04), Vector2(side, side * 0.9))), tint)
		"D":
			var c := box.get_center()
			draw_colored_polygon(PackedVector2Array([Vector2(c.x, o.y), Vector2(o.x + side * 0.88, c.y),
				Vector2(c.x, o.y + side), Vector2(o.x + side * 0.12, c.y)]), tint)
		"S":
			draw_colored_polygon(_fit(heart_points(true), Rect2(o + Vector2(0, side * 0.0), Vector2(side, side * 0.82))), tint)
			draw_colored_polygon(PackedVector2Array([o + Vector2(side * 0.5, side * 0.5), o + Vector2(side * 0.64, side * 0.98),
				o + Vector2(side * 0.36, side * 0.98)]), tint)
		"C":
			var r := side * 0.2
			draw_circle(o + Vector2(side * 0.5, side * 0.25), r, tint)
			draw_circle(o + Vector2(side * 0.27, side * 0.58), r, tint)
			draw_circle(o + Vector2(side * 0.73, side * 0.58), r, tint)
			draw_circle(o + Vector2(side * 0.5, side * 0.5), r * 0.8, tint)
			draw_colored_polygon(PackedVector2Array([o + Vector2(side * 0.5, side * 0.45), o + Vector2(side * 0.64, side * 0.98),
				o + Vector2(side * 0.36, side * 0.98)]), tint)
		"star":
			var pts := PackedVector2Array()
			var c2 := box.get_center()
			for i in 10:
				var a := -PI / 2.0 + i * PI / 5.0
				var rr := side * (0.5 if i % 2 == 0 else 0.22)
				pts.append(c2 + Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(pts, tint)
