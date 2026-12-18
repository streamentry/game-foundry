extends Control
## A pair mark: a dashed rounded outline 3 px inside a free card, with a small saffron
## notch on its top edge. It says "makes 13 with your card" by shape as well as colour, so it
## never relies on colour alone. The host places one over each card that pairs with the
## selected card; it never takes taps.

const DASH := 8.0
const GAP := 5.0
const INSET := 3.0  # outer edge of the outline, measured from the card's edge
const WIDTH := 3.0
const RADIUS := 6.0
const NOTCH := Vector2(14.0, 6.0)
const LINE_COLOR := Color("#2A3472")
const NOTCH_FILL := Color("#F5A524")
const NOTCH_EDGE := Color("#7A4E06")
const FADE_S := 0.12


func _ready() -> void:
	add_to_group("pair_mark")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Fades the mark in over 0.12 s, or shows it at once. Without animation it ends at alpha 1.0.
func show_mark(animate: bool) -> void:
	if animate and is_inside_tree():
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, FADE_S)
	else:
		modulate.a = 1.0


func _draw() -> void:
	var half := WIDTH * 0.5
	var box := Rect2(Vector2.ONE * (INSET + half), size - Vector2.ONE * (INSET + half) * 2.0)
	_dashed_rounded(box, RADIUS)
	var sb := StyleBoxFlat.new()
	sb.bg_color = NOTCH_FILL
	sb.border_color = NOTCH_EDGE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	draw_style_box(sb, Rect2(size.x * 0.5 - NOTCH.x * 0.5, 0.0, NOTCH.x, NOTCH.y))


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
				draw_line(a + seg * (t / total), a + seg * ((t + step) / total), LINE_COLOR, WIDTH, true)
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
