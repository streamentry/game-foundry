extends Control
## Adds left, drawn: a filled circle per add you still have, a hollow ring per add used, then
## a diamond for the spare add that is free once when no pair is left (filled while unused).
## Shape and fill carry the meaning, never colour alone. Mouse-transparent.

const STEP := 21.0

var total := 4
var left := 4
var spare_unused := true
var fill := Color("#F0B13A")
var line := Color("#CDBFAE")
var edge := Color("#2B2623")


func setup(t: int, fill_c: Color, line_c: Color, edge_c: Color) -> void:
	total = t
	fill = fill_c
	line = line_c
	edge = edge_c
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2((t + 1) * STEP + 6.0, 28)
	set_state(t, true)


func set_state(adds_left: int, spare_free: bool) -> void:
	left = adds_left
	spare_unused = spare_free
	accessibility_name = "Adds left: %d of %d. Spare add %s." % [left, total, "unused" if spare_unused else "used"]
	queue_redraw()


func _draw() -> void:
	var y := size.y / 2.0
	var x0 := (size.x - (total + 1) * STEP) / 2.0 + STEP / 2.0
	for i in total:
		var c := Vector2(x0 + i * STEP, y)
		if i < left:
			draw_circle(c, 7.5, fill)
			draw_arc(c, 7.5, 0, TAU, 20, edge, 1.5, true)
		else:
			draw_arc(c, 6.5, 0, TAU, 20, line, 2.5, true)
	var d := Vector2(x0 + total * STEP, y)
	var pts := PackedVector2Array([d + Vector2(0, -9), d + Vector2(8, 0), d + Vector2(0, 9), d + Vector2(-8, 0)])
	if spare_unused:
		draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, edge if spare_unused else line, 1.5 if spare_unused else 2.5, true)
